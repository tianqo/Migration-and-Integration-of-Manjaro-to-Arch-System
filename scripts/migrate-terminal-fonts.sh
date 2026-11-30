#!/usr/bin/env bash
# Run from Manjaro:
#   sudo bash ~/Documents/arch-migration/scripts/migrate-terminal-fonts.sh
#
# Konsole uses "Hack Nerd Font Mono" (ttf-hack-nerd) and Kitty uses
# "Maple Mono NF CN" (ttf-maplemono-nf-cn-unhinted). Both are AUR/Manjaro
# packages and are missing in Arch. Copy the font files directly and refresh
# the font cache in @arch.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || { echo "cannot find btrfs"; exit 1; }

M=/mnt/arch-fonts
mountpoint -q "$M" && { echo "$M already mounted"; exit 1; }
mkdir -p "$M"
mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

echo '=== Hack Nerd Font ==='
mkdir -p "$M/usr/share/fonts/TTF"
cp -a /usr/share/fonts/TTF/HackNerdFont-*.ttf "$M/usr/share/fonts/TTF/"
cp -a /usr/share/fonts/TTF/HackNerdFontMono-*.ttf "$M/usr/share/fonts/TTF/"
cp -a /usr/share/fonts/TTF/HackNerdFontPropo-*.ttf "$M/usr/share/fonts/TTF/" 2>/dev/null || true
ls -1 "$M/usr/share/fonts/TTF" | grep -i HackNerd | head

echo '=== Maple Mono NF CN ==='
mkdir -p "$M/usr/share/fonts/maple"
cp -a /usr/share/fonts/maple/. "$M/usr/share/fonts/maple/"
ls -1 "$M/usr/share/fonts/maple" | head

echo '=== font cache in @arch ==='
if chroot "$M" /usr/bin/fc-cache -f >/dev/null 2>&1; then
  echo 'fc-cache OK'
else
  echo 'fc-cache in chroot failed; after boot run: fc-cache -f'
fi

echo
echo 'DONE. After booting Arch, if Konsole/Kitty still look wrong, run:'
echo '  fc-cache -f && killall konsole kitty 2>/dev/null || true'
