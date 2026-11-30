#!/usr/bin/env bash
# Run from Manjaro, shortly before rebooting into Arch:
#   sudo bash ~/Documents/arch-migration/scripts/copy-opencode-to-arch.sh
#
# Copies the current OpenCode session database and config from the live
# Manjaro home into the Arch home (@arch-home), so that after booting Arch
# you can run `opencode --continue` and resume this conversation.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"

M=/mnt/arch-home-copy
mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"
mkdir -p "$M"
mount -o subvol=@arch-home,compress=zstd:1,ssd "$BTRFS" "$M"
trap 'umount "$M" 2>/dev/null || true' EXIT

SRC_DATA=/home/user/.local/share/opencode
SRC_CONF=/home/user/.config/opencode
DST_DATA="$M/user/.local/share/opencode"
DST_CONF="$M/user/.config/opencode"

[ -f "$SRC_DATA/opencode.db" ] || die "no opencode.db found in $SRC_DATA"
mkdir -p "$DST_DATA" "$DST_CONF"

say 'Copy session database (consistent SQLite backup)'
rm -f "$DST_DATA/opencode.db" "$DST_DATA/opencode.db-wal" "$DST_DATA/opencode.db-shm"
COPIED=0
if command -v sqlite3 >/dev/null 2>&1; then
  if sqlite3 "$SRC_DATA/opencode.db" ".backup '$DST_DATA/opencode.db'"; then
    COPIED=1
  fi
fi
if [ "$COPIED" -eq 0 ]; then
  echo "sqlite backup unavailable/failed; copying db + wal + shm"
  cp -a "$SRC_DATA/opencode.db" "$DST_DATA/opencode.db"
  [ -e "$SRC_DATA/opencode.db-wal" ] && cp -a "$SRC_DATA/opencode.db-wal" "$DST_DATA/"
  [ -e "$SRC_DATA/opencode.db-shm" ] && cp -a "$SRC_DATA/opencode.db-shm" "$DST_DATA/"
fi

say 'Copy tool output, shell history and logs'
for d in log tool-output shell repos; do
  if [ -e "$SRC_DATA/$d" ]; then
    rm -rf "$DST_DATA/$d"
    cp -a "$SRC_DATA/$d" "$DST_DATA/$d"
  fi
done

say 'Copy OpenCode config and local auth files'
cp -a "$SRC_CONF/." "$DST_CONF/"

say 'Fix ownership'
chown -R 1000:1000 "$DST_DATA" "$DST_CONF"

say 'Result'
ls -lh "$DST_DATA/opencode.db"
ls -ld "$DST_DATA" "$DST_CONF"
echo
echo 'Done. After booting Arch, run:'
echo '  sudo pacman -S --needed opencode wl-clipboard'
echo '  cd ~ && opencode --continue'
echo
echo 'If OpenCode complains about the local service, remove ~/.config/opencode/service.json'
echo 'and let it regenerate; then run opencode --continue again.'
