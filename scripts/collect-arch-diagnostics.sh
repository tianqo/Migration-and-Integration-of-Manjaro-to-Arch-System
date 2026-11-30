#!/usr/bin/env bash
# Run from Manjaro:
#   sudo bash ~/Documents/arch-migration/scripts/collect-arch-diagnostics.sh
#
# Mounts @arch and @arch-home read-only and collects logs/configs into
# ~/Documents/arch-migration/arch-diagnostics.txt
set -uo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || { echo "cannot find btrfs"; exit 1; }

M=/mnt/arch-diag
H=/mnt/arch-diag-home
OUT=/home/user/Documents/arch-migration/arch-diagnostics.txt

mountpoint -q "$M" && { echo "$M already mounted"; exit 1; }
mountpoint -q "$H" && { echo "$H already mounted"; exit 1; }
mkdir -p "$M" "$H"
mount -o subvol=@arch,compress=zstd:1,ssd,ro "$BTRFS" "$M"
mount -o subvol=@arch-home,compress=zstd:1,ssd,ro "$BTRFS" "$H"
cleanup() {
  umount "$H" 2>/dev/null || true
  umount "$M" 2>/dev/null || true
}
trap cleanup EXIT

: > "$OUT"
exec > >(tee -a "$OUT") 2>&1

echo "===== date ====="
date
echo

echo "===== sddm config ====="
ls -l "$M/etc/sddm.conf.d" 2>&1
for f in "$M"/etc/sddm.conf.d/*.conf; do
  [ -f "$f" ] || continue
  echo "--- $f ---"
  cat "$f"
done
echo

echo "===== systemd symlinks ====="
ls -l "$M/etc/systemd/system/display-manager.service" 2>&1
ls -l "$M/etc/systemd/system/default.target" 2>&1
ls -l "$M/usr/lib/systemd/system/sddm.service" 2>&1
ls -l "$M/usr/bin/Xorg" 2>&1
echo

echo "===== pacman lock / multilib ====="
ls -l "$M/var/lib/pacman/db.lck" 2>&1 || true
grep -n -A2 '^\[multilib\]' "$M/etc/pacman.conf" 2>&1 || true
echo

echo "===== package db entries ====="
for p in cups cups-pdf linux nvidia-open nvidia-utils sddm sddm-kcm \
         plasma-desktop plasma-workspace xorg-server; do
  echo "--- $p ---"
  ls -d "$M/var/lib/pacman/local/$p"* 2>/dev/null || echo "(not installed)"
done
echo

echo "===== kernels and nvidia modules ====="
ls -1 "$M/usr/lib/modules" 2>&1 || true
for k in "$M"/usr/lib/modules/*; do
  [ -d "$k" ] || continue
  echo "--- $(basename "$k") ---"
  find "$k" \( -name 'nvidia*.ko*' -o -name 'nvidia_uvm*' -o -name 'nvidia_drm*' \) 2>/dev/null | head -20
done
echo

echo "===== mkinitcpio / grub cmdline ====="
grep -E '^(MODULES|HOOKS)=' "$M/etc/mkinitcpio.conf" 2>&1 || true
grep -E '^GRUB_CMDLINE_LINUX_DEFAULT=' "$M/etc/default/grub" 2>&1 || true
grep -n 'linux.*root=UUID' "$M/boot/grub/grub.cfg" 2>/dev/null | head -5 || true
echo

echo "===== pacman log (tail) ====="
tail -300 "$M/var/log/pacman.log" 2>&1 || true
echo

echo "===== install-packages.log (Arch home) ====="
tail -300 "$H/user/Documents/arch-migration/install-packages.log" 2>&1 || true
echo

echo "===== SDDM session logs (Arch home) ====="
for f in \
  "$H/user/.local/share/sddm/wayland-session.log" \
  "$H/user/.local/share/sddm/xorg-session.log" \
  "$H/user/.local/share/xorg/Xorg.0.log" \
  "$M/var/log/Xorg.0.log"; do
  [ -f "$f" ] || continue
  echo "--- $f ---"
  tail -200 "$f"
done
echo

echo "===== journal: list boots ====="
journalctl --directory="$M/var/log/journal" --list-boots --no-pager 2>&1 | tail -20 || true
echo

echo "===== journal: sddm (all, tail) ====="
journalctl --directory="$M/var/log/journal" -u sddm --no-pager 2>&1 | tail -300 || true
echo

echo "===== journal: errors (tail) ====="
journalctl --directory="$M/var/log/journal" -p err --no-pager 2>&1 | tail -300 || true
echo

echo "===== journal: kernel nvidia/drm/errors ====="
journalctl --directory="$M/var/log/journal" -k --no-pager 2>&1 \
  | grep -iE 'nvidia|nouveau|drm|i915|xe |error|fail|firmware' | tail -300 || true
echo

echo "===== DONE ====="
chown 1000:1000 "$OUT" 2>/dev/null || true
echo "Report: $OUT"
