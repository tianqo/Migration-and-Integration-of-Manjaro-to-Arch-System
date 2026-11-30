#!/usr/bin/env bash
# Run from Manjaro:
#   sudo bash ~/Documents/arch-migration/scripts/fix-sddm-offline.sh
#
# No SDDM login screen after the personalization step. This puts SDDM back on
# the built-in embedded theme (no QML theme can crash the greeter), and makes
# sure the display-manager and graphical.target symlinks are correct.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"

M=/mnt/arch-sddm
REPORT=/home/user/Documents/arch-migration/sddm-offline-report.txt
STAMP=$(date +%Y%m%d-%H%M%S)

mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"
mkdir -p "$M"
mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

CONF="$M/etc/sddm.conf.d/99-arch.conf"
[ -f "$CONF" ] || die "missing $CONF"

mkdir -p "$M/root/sddm-config-backups"
cp -a "$CONF" "$M/root/sddm-config-backups/99-arch.conf.$STAMP"

say 'Before'
{
  echo "=== sddm.conf.d ==="
  ls -l "$M/etc/sddm.conf.d" 2>/dev/null || true
  echo "=== 99-arch.conf ==="
  cat "$CONF"
  echo "=== display-manager.service ==="
  ls -l "$M/etc/systemd/system/display-manager.service" 2>/dev/null || echo '(missing)'
  echo "=== default.target ==="
  ls -l "$M/etc/systemd/system/default.target" 2>/dev/null || echo '(missing)'
  echo "=== Xorg present? ==="
  ls -l "$M/usr/bin/Xorg" 2>/dev/null || echo '(missing)'
  echo "=== SDDM themes ==="
  ls -1 "$M/usr/share/sddm/themes" 2>/dev/null || true
  echo "=== journal dir ==="
  ls -ld "$M/var/log/journal" 2>/dev/null || echo '(no persistent journal)'
} > "$REPORT" 2>&1

say 'Use the embedded SDDM theme (Current= empty)'
if grep -q '^\[Theme\]' "$CONF"; then
  sed -i 's/^Current=.*/Current=/' "$CONF"
  grep -q '^CursorTheme=' "$CONF" || sed -i '/^\[Theme\]/a CursorTheme=breeze_cursors' "$CONF"
else
  printf '\n[Theme]\nCurrent=\nCursorTheme=breeze_cursors\n' >> "$CONF"
fi

say 'Fix display-manager.service'
mkdir -p "$M/etc/systemd/system"
ln -sf /usr/lib/systemd/system/sddm.service \
       "$M/etc/systemd/system/display-manager.service"

say 'Fix default.target'
ln -sf /usr/lib/systemd/system/graphical.target \
       "$M/etc/systemd/system/default.target"

say 'After'
{
  echo "=== 99-arch.conf ==="
  cat "$CONF"
  echo "=== display-manager.service ==="
  ls -l "$M/etc/systemd/system/display-manager.service"
  echo "=== default.target ==="
  ls -l "$M/etc/systemd/system/default.target"
  echo "=== sddm.service exists? ==="
  ls -l "$M/usr/lib/systemd/system/sddm.service"
} >> "$REPORT" 2>&1

chown 1000:1000 "$REPORT" 2>/dev/null || true

say 'DONE'
echo "Report: $REPORT"
echo 'Reboot and select Arch. SDDM should now appear with the built-in theme.'
echo 'If it still does not appear, boot Manjaro and send me the report file.'
