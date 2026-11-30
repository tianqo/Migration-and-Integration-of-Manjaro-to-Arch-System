#!/usr/bin/env bash
# Run from Manjaro (not from Arch):
#   sudo bash ~/Documents/arch-migration/scripts/fix-bigscreen-config.sh
#
# The first Arch boot logged into Plasma Bigscreen, which wrote its shell
# settings into the Arch home. This script restores the clean Plasma config
# from the live Manjaro home and removes the Bigscreen-only files.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"

M=/mnt/archhome
mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"
mkdir -p "$M"
mount -o subvol=@arch-home,compress=zstd:1,ssd "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

AH="$M/user"          # Arch home (snapshot)
MH=/home/user         # live Manjaro home (clean)
STAMP=$(date +%Y%m%d-%H%M%S)
BK="$AH/arch-migration-bigscreen-backup-$STAMP"
mkdir -p "$BK"

restore_file() {
  local rel="$1"
  if [ -e "$AH/$rel" ] || [ -L "$AH/$rel" ]; then
    mkdir -p "$BK/$(dirname "$rel")"
    cp -a "$AH/$rel" "$BK/$rel"
  fi
  if [ -e "$MH/$rel" ] || [ -L "$MH/$rel" ]; then
    mkdir -p "$AH/$(dirname "$rel")"
    rm -f "$AH/$rel"
    cp -a "$MH/$rel" "$AH/$rel"
    chown -h 1000:1000 "$AH/$rel" 2>/dev/null || true
  fi
}

say 'Restore Bigscreen-modified config from Manjaro home'
for rel in \
  .config/plasmashellrc \
  .config/ksplashrc \
  .config/kglobalshortcutsrc \
  .config/kdeglobals \
  .config/plasmarc \
  .config/kwinrc \
  .config/kwinoutputconfig.json \
  .config/kcminputrc \
  .config/kdedefaults/package \
  .config/kdedefaults/ksplashrc \
  .config/kdedefaults/kdeglobals \
  .config/kdedefaults/kwinrc \
  .config/kdedefaults/plasmarc \
  .config/kdedefaults/kcminputrc; do
  restore_file "$rel"
done

say 'Remove Bigscreen-only files'
if [ -d "$AH/.config/plasma-bigscreen" ]; then
  cp -a "$AH/.config/plasma-bigscreen" "$BK/plasma-bigscreen"
  rm -rf "$AH/.config/plasma-bigscreen"
fi
if [ -e "$AH/.config/plasma-org.kde.plasma.bigscreen-appletsrc" ]; then
  cp -a "$AH/.config/plasma-org.kde.plasma.bigscreen-appletsrc" "$BK/"
  rm -f "$AH/.config/plasma-org.kde.plasma.bigscreen-appletsrc"
fi

say 'Fix ownership of backup'
chown -R 1000:1000 "$BK" 2>/dev/null || true

say 'Remaining bigscreen references in Arch home'
grep -Ril bigscreen "$AH/.config" 2>/dev/null | head -30 || true

say 'Key files now'
echo '--- plasmashellrc shell= ---'
grep -n 'shell=' "$AH/.config/plasmashellrc" 2>/dev/null | head || true
echo '--- kdedefaults/package ---'
cat "$AH/.config/kdedefaults/package" 2>/dev/null || true
echo
echo '--- kdedefaults/ksplashrc ---'
cat "$AH/.config/kdedefaults/ksplashrc" 2>/dev/null || true

say 'DONE'
echo "Backup of the old Arch home config: $BK"
