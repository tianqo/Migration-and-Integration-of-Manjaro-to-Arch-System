#!/usr/bin/env bash
# Run from Manjaro:
#   sudo bash ~/Documents/arch-migration/scripts/migrate-personalization.sh
#
# Copies system-wide personalization that is not in the home directory:
#   - CUPS printer configuration (/etc/cups)
#   - Custom SDDM themes (sugar-dark, sugar-candy, Sweet, ...)
#   - Sets the Arch SDDM theme to sugar-dark (the theme used in Manjaro)
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"

M=/mnt/arch-personal
mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"
mkdir -p "$M"
mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

STAMP=$(date +%Y%m%d-%H%M%S)

say 'CUPS printer configuration'
if [ -d /etc/cups ]; then
  [ -e "$M/etc/cups" ] && cp -a "$M/etc/cups" "$M/etc/cups.bak.$STAMP"
  mkdir -p "$M/etc/cups"
  cp -a /etc/cups/. "$M/etc/cups/"
  chown -R root:root "$M/etc/cups" 2>/dev/null || true
  echo 'copied /etc/cups'
else
  echo 'no /etc/cups, skipped'
fi

say 'Custom SDDM themes'
mkdir -p "$M/usr/share/sddm/themes"
for t in sugar-dark sugar-candy Sweet Sweet-Mars plasma-chili; do
  if [ -d "/usr/share/sddm/themes/$t" ]; then
    rm -rf "$M/usr/share/sddm/themes/$t"
    cp -a "/usr/share/sddm/themes/$t" "$M/usr/share/sddm/themes/"
    echo "copied SDDM theme: $t"
  fi
done

say 'Set Arch SDDM theme to sugar-dark'
CONF="$M/etc/sddm.conf.d/99-arch.conf"
mkdir -p "$(dirname "$CONF")"
if ! grep -q '^\[Theme\]' "$CONF" 2>/dev/null; then
  printf '\n[Theme]\nCurrent=sugar-dark\nCursorTheme=breeze_cursors\n' >> "$CONF"
else
  sed -i 's/^Current=.*/Current=sugar-dark/' "$CONF"
  grep -q '^CursorTheme=' "$CONF" || sed -i '/^\[Theme\]/a CursorTheme=breeze_cursors' "$CONF"
fi
echo '--- SDDM theme section ---'
awk '/^\[Theme\]/{f=1} f&&/^\[/{if($0!="[Theme]"){exit}} f{print}' "$CONF" 2>/dev/null || tail -5 "$CONF"

say 'DONE'
echo 'CUPS config and SDDM themes copied into Arch.'
echo 'After the Arch package install, cups.socket/cups.service will be enabled.'
