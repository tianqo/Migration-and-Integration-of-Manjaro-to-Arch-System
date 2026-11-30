#!/usr/bin/env bash
# Run from Manjaro before rebooting into Arch:
#   sudo bash ~/Documents/arch-migration/scripts/remove-sddm-backups.sh
#
# SDDM loads every file in /etc/sddm.conf.d, not only *.conf. The backup files
# 99-arch.conf.bak.* still contain Current=sugar-dark and were overriding the
# fixed 99-arch.conf. Move them out of the directory.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || { echo "cannot find btrfs"; exit 1; }

M=/mnt/arch-sddm-backups
BK=/home/user/Documents/arch-migration/sddm-config-backups
mountpoint -q "$M" && { echo "$M already mounted"; exit 1; }
mkdir -p "$M" "$BK"
mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

echo "=== before ==="
ls -l "$M/etc/sddm.conf.d"

shopt -s nullglob
files=("$M"/etc/sddm.conf.d/*.bak.*)
if [ ${#files[@]} -gt 0 ]; then
  mv "${files[@]}" "$BK"/
  echo "moved ${#files[@]} backup file(s) to $BK"
else
  echo "no backup files found"
fi

echo "=== after ==="
ls -l "$M/etc/sddm.conf.d"
echo "=== effective Current= ==="
grep -R '^Current=' "$M/etc/sddm.conf.d" 2>/dev/null || true
chown -R 1000:1000 "$BK" 2>/dev/null || true
echo
echo "Now reboot into Arch."
