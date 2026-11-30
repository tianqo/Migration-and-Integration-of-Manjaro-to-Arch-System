#!/usr/bin/env bash
# Run from Manjaro:
#   sudo bash ~/Documents/arch-migration/scripts/fix-cups-sddm-offline.sh
#
# Fixes two concrete problems found in the diagnostics:
#   1. /etc/cups/*.default were copied from Manjaro, so pacman refuses to
#      install the real cups package. Remove only the *.default files.
#   2. SDDM still loaded sugar-dark in the last boot. Force the embedded
#      theme and disable any /etc/sddm.conf override.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"

M=/mnt/arch-fix
REPORT=/home/user/Documents/arch-migration/fix-cups-sddm-report.txt
STAMP=$(date +%Y%m%d-%H%M%S)

mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"
mkdir -p "$M"
mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

: > "$REPORT"
exec > >(tee -a "$REPORT") 2>&1

say 'SDDM files before'
ls -l "$M/etc/sddm.conf" 2>/dev/null || echo '(no /etc/sddm.conf)'
ls -l "$M/etc/sddm.conf.d" 2>/dev/null || true
grep -R '^Current=' "$M/etc/sddm.conf" "$M/etc/sddm.conf.d" \
  "$M/usr/lib/sddm/sddm.conf.d" 2>/dev/null || true
echo '--- state.conf ---'
cat "$M/var/lib/sddm/state.conf" 2>/dev/null || echo '(no state.conf)'

say 'Disable /etc/sddm.conf if it exists'
if [ -e "$M/etc/sddm.conf" ]; then
  mv "$M/etc/sddm.conf" "$M/etc/sddm.conf.disabled.$STAMP"
  echo "moved to /etc/sddm.conf.disabled.$STAMP"
else
  echo 'nothing to do'
fi

say 'Force embedded SDDM theme'
CONF="$M/etc/sddm.conf.d/99-arch.conf"
[ -f "$CONF" ] || die "missing $CONF"
mkdir -p "$M/root/sddm-config-backups"
cp -a "$CONF" "$M/root/sddm-config-backups/99-arch.conf.$STAMP"
if grep -q '^\[Theme\]' "$CONF"; then
  sed -i 's/^Current=.*/Current=/' "$CONF"
  grep -q '^CursorTheme=' "$CONF" || sed -i '/^\[Theme\]/a CursorTheme=breeze_cursors' "$CONF"
else
  printf '\n[Theme]\nCurrent=\nCursorTheme=breeze_cursors\n' >> "$CONF"
fi
echo '--- 99-arch.conf theme section ---'
awk '/^\[Theme\]/{f=1} f&&/^\[/{if($0!="[Theme]"){exit}} f{print}' "$CONF"

say 'Clean any Theme= key from SDDM state'
STATE="$M/var/lib/sddm/state.conf"
if [ -f "$STATE" ]; then
  cp -a "$STATE" "$STATE.bak.$STAMP"
  sed -i '/^Theme=/d' "$STATE"
  echo '--- state.conf after ---'
  cat "$STATE"
else
  echo '(no state.conf)'
fi

say 'Remove cups *.default conflicts'
ls -l "$M/etc/cups"/*.default 2>/dev/null || echo '(none)'
rm -f "$M/etc/cups"/*.default
echo 'remaining /etc/cups:'
ls -l "$M/etc/cups" 2>/dev/null | head -30 || true

say 'Check greeter binaries'
ls -l "$M/usr/bin/sddm-greeter" "$M/usr/bin/sddm-greeter-qt6" 2>/dev/null || true

say 'DONE'
chown 1000:1000 "$REPORT" 2>/dev/null || true
echo "Report: $REPORT"
echo 'Next: reboot Arch, then run: sudo pacman -S --needed cups cups-pdf'
