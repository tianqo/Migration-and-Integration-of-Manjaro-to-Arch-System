#!/usr/bin/env bash
# Run from Manjaro, with sudo:
#   sudo bash ~/Documents/arch-migration/scripts/sync-home-to-arch.sh
#
# Copies the live Manjaro home into @arch-home with rsync. Safe to re-run.
# It never deletes files in @arch-home unless SYNC_DELETE=1 is set.
#
# Excludes live in ~/Documents/arch-migration/configs/rsync-home-exclude.txt
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"

M=/mnt/arch-home-sync
SRC=/home/user/
DST="$M/user/"
EXCL=/home/user/Documents/arch-migration/configs/rsync-home-exclude.txt
LOG=/tmp/sync-home-to-arch.log

[ -f "$EXCL" ] || die "missing exclude file $EXCL"
mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"

mkdir -p "$M"
mount -o subvol=@arch-home,compress=zstd:1,ssd "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

say 'Space check'
df -h "$M" | sed -n '1,2p'

say 'Dry-run summary (no files changed yet)'
rsync -aHAX --numeric-ids -S --stats --dry-run \
  --exclude-from="$EXCL" \
  "$SRC" "$DST" | tee "$LOG" | tail -25

echo
echo 'The numbers above show how much would be transferred.'
read -rp 'Start the real sync? Type YES: ' ans
[ "$ans" = YES ] || { echo 'Cancelled'; exit 0; }

say 'Syncing home'
DELETE_ARG=()
if [ "${SYNC_DELETE:-0}" = "1" ]; then
  DELETE_ARG=(--delete)
  echo 'SYNC_DELETE=1: files deleted in Manjaro will also be deleted in Arch home.'
fi

rc=0
rsync -aHAX --numeric-ids -S --info=progress2 "${DELETE_ARG[@]}" \
  --exclude-from="$EXCL" \
  "$SRC" "$DST" | tee -a "$LOG" || rc=$?
if [ "$rc" -ne 0 ] && [ "$rc" -ne 24 ]; then
  die "rsync failed with exit code $rc; see $LOG"
fi

say 'DONE'
cp -a "$LOG" /home/user/Documents/arch-migration/sync-home.log 2>/dev/null || true
chown 1000:1000 /home/user/Documents/arch-migration/sync-home.log 2>/dev/null || true
echo "Log: $LOG (copy: ~/Documents/arch-migration/sync-home.log)"
echo 'Re-run this script any time to sync newer Manjaro files.'
echo 'For the final cutover you can use SYNC_DELETE=1 to make it an exact mirror,'
echo 'or take a fresh btrfs snapshot of @home instead.'
