#!/usr/bin/env bash
# Run from Manjaro:
#   sudo bash ~/Documents/arch-migration/scripts/collect-install-results.sh
#
# Copies the install logs from @arch-home back into the Manjaro home and
# prints a short summary.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || { echo "cannot find btrfs"; exit 1; }

M=/mnt/arch-install-results
DST=/home/user/Documents/arch-migration
mountpoint -q "$M" && { echo "$M already mounted"; exit 1; }
mkdir -p "$M"
mount -o subvol=@arch-home,compress=zstd:1,ssd,ro "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

SRC="$M/user/Documents/arch-migration"

for f in install-packages.log install-packages-not-in-repos.txt install-packages-failed.txt; do
  if [ -f "$SRC/$f" ]; then
    cp -a "$SRC/$f" "$DST/$f"
    chown 1000:1000 "$DST/$f" 2>/dev/null || true
    echo "copied: $f"
  else
    echo "missing: $f"
  fi
done

echo
echo "===== not in official repos ====="
cat "$DST/install-packages-not-in-repos.txt" 2>/dev/null || true
echo
echo "===== failed one-by-one ====="
cat "$DST/install-packages-failed.txt" 2>/dev/null || true
echo
echo "===== install log tail ====="
tail -60 "$DST/install-packages.log" 2>/dev/null || true
