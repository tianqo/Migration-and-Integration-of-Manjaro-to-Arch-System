#!/usr/bin/env bash
# Run INSIDE Arch with sudo:
#   sudo bash ~/Documents/arch-migration/scripts/backup-manjaro-from-arch.sh
#
# Mounts Manjaro's @ and @home read-only and backs up:
#   - /etc, /root, /var/lib/bluetooth, /var/spool/cron
#   - ~/.config and ~/.local (excluding games/caches)
#   - GRUB / Plymouth / SDDM theme directories
# to /mnt/data/arch-migration/manjaro-final-backup-<time>/
#
# Timeshift snapshots are NOT copied here; they are btrfs subvolumes and will
# be listed for you to decide whether to keep/discard.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs"

ROOT=/mnt/mj-root
HOME=/mnt/mj-home
STAMP=$(date +%Y%m%d-%H%M%S)
DST=/mnt/data/arch-migration/manjaro-final-backup-$STAMP

mountpoint -q "$ROOT" && die "$ROOT already mounted"
mountpoint -q "$HOME" && die "$HOME already mounted"
mkdir -p "$ROOT" "$HOME" "$DST"

mount -o subvol=@,compress=zstd:1,ssd,ro "$BTRFS" "$ROOT"
mount -o subvol=@home,compress=zstd:1,ssd,ro "$BTRFS" "$HOME"
cleanup() {
  umount "$HOME" 2>/dev/null || true
  umount "$ROOT" 2>/dev/null || true
}
trap cleanup EXIT

say 'Backup /etc, /root, bluetooth, cron'
tar -I zstd -cpf "$DST/manjaro-etc-root.tar.zst" \
  -C "$ROOT" etc root var/lib/bluetooth var/spool/cron 2>/dev/null || \
  tar -I zstd -cpf "$DST/manjaro-etc-root.tar.zst" \
    -C "$ROOT" etc root

say 'Backup ~/.config and ~/.local (excluding games/caches)'
tar -I zstd -cpf "$DST/manjaro-home-config-local.tar.zst" \
  -C "$HOME/user" \
  --exclude='.cache' \
  --exclude='.local/share/Steam' \
  --exclude='.local/share/BeamNG' \
  --exclude='.local/share/Trash' \
  --exclude='.local/share/baloo' \
  --exclude='.local/share/pnpm' \
  --exclude='.local/share/NuGet' \
  .config .local

say 'Copy theme directories'
for pair in \
  "usr/share/grub/themes:grub-themes" \
  "usr/share/plymouth/themes:plymouth-themes" \
  "usr/share/sddm/themes:sddm-themes"; do
  src="$ROOT/${pair%%:*}"
  dst="$DST/${pair##*:}"
  [ -d "$src" ] && cp -a "$src" "$dst" && echo "copied: ${pair%%:*}"
done

say 'Record Timeshift and default subvolume state'
{
  echo "=== btrfs subvolumes ==="
  btrfs subvolume list "$ROOT" 2>&1 || true
  echo
  echo "=== default subvolume ==="
  btrfs subvolume get-default / 2>&1 || true
  echo
  echo "=== timeshift package ==="
  pacman -Q timeshift 2>&1 || true
  echo
  echo "=== timeshift snapshot dirs ==="
  find "$ROOT/timeshift-btrfs" -maxdepth 4 -type d 2>/dev/null | head -50 || true
} > "$DST/summary.txt" 2>&1

chown -R 1000:1000 "$DST" 2>/dev/null || true
chmod 700 "$DST" 2>/dev/null || true

say 'DONE'
du -sh "$DST"
ls -lh "$DST"
echo
echo "Backup directory: $DST"
echo "Review $DST/summary.txt for Timeshift/default-subvolume details."
