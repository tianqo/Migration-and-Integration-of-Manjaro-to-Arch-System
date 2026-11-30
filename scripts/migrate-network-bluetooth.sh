#!/usr/bin/env bash
# Run from Manjaro:
#   sudo bash ~/Documents/arch-migration/scripts/migrate-network-bluetooth.sh
#
# Copies NetworkManager connections (Wi-Fi/VPN) and Bluetooth pairing keys
# from the running Manjaro system into @arch. Manjaro is only read from.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"

M=/mnt/arch-net
mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"
mkdir -p "$M"
mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

STAMP=$(date +%Y%m%d-%H%M%S)

copy_dir() {
  local src="$1" dst="$2" name="$3"
  [ -e "$src" ] || { echo "skip (not present): $src"; return 0; }
  if [ -e "$dst" ]; then
    cp -a "$dst" "$dst.bak.$STAMP"
    echo "backup: $dst.bak.$STAMP"
  fi
  mkdir -p "$dst"
  cp -a "$src/." "$dst/"
  echo "copied: $src -> $dst"
}

say 'NetworkManager connections'
copy_dir /etc/NetworkManager/system-connections \
         "$M/etc/NetworkManager/system-connections" \
         'system-connections'

say 'NetworkManager extra config'
copy_dir /etc/NetworkManager/conf.d \
         "$M/etc/NetworkManager/conf.d" \
         'nm-conf.d'

say 'Bluetooth pairing keys'
copy_dir /var/lib/bluetooth \
         "$M/var/lib/bluetooth" \
         'bluetooth'

say 'Fix permissions'
chown -R root:root "$M/etc/NetworkManager" "$M/var/lib/bluetooth" 2>/dev/null || true
chmod 700 "$M/etc/NetworkManager/system-connections" 2>/dev/null || true
find "$M/etc/NetworkManager/system-connections" -type f -exec chmod 600 {} + 2>/dev/null || true

say 'DONE'
echo 'NetworkManager and Bluetooth data copied into Arch.'
echo 'On the next Arch boot, NetworkManager should show the same Wi-Fi/VPN entries.'
