#!/usr/bin/env bash
# Run INSIDE Arch with sudo, ONLY after the Manjaro backup exists:
#   sudo bash ~/Documents/arch-migration/scripts/remove-manjaro-final.sh
#
# Deletes ONLY Manjaro:
#   - Timeshift snapshot subvolumes
#   - @, @home, @cache, @log
#   - /EFI/Manjaro and the "manjaro" EFI boot entry
#   - Manjaro menu entries from Arch GRUB
#
# Keeps: @arch, @arch-home, /mnt/data, Windows, /EFI/ARCH, /EFI/Microsoft.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs"

# Must be running Arch
ROOT_SRC=$(findmnt -n -o SOURCE /)
case "$ROOT_SRC" in
  *'[/@arch]') : ;;
  *) die "current root is not @arch: $ROOT_SRC" ;;
esac

# Backup must exist
BACKUP=$(ls -dt /mnt/data/arch-migration/manjaro-final-backup-* 2>/dev/null | head -1 || true)
[ -n "$BACKUP" ] || die "no manjaro-final-backup-* found in /mnt/data/arch-migration"
[ -s "$BACKUP/manjaro-etc-root.tar.zst" ] || die "backup missing manjaro-etc-root.tar.zst"
[ -s "$BACKUP/manjaro-home-config-local.tar.zst" ] || die "backup missing manjaro-home-config-local.tar.zst"
echo "Using backup: $BACKUP"

M=/mnt/btrfs-cleanup
mountpoint -q "$M" && die "$M is already mounted"
mkdir -p "$M"
mount -o subvolid=5 "$BTRFS" "$M"
cleanup_mount() { umount "$M" 2>/dev/null || true; }
trap cleanup_mount EXIT

say 'Subvolumes found'
btrfs subvolume list "$M" | sed 's/^/  /'

# sanity checks
for keep in '@arch' '@arch-home'; do
  btrfs subvolume list "$M" | awk '{print $NF}' | grep -qx "$keep" \
    || die "refusing to continue: $keep is missing"
done

say 'The following will be DELETED'
echo '  - all timeshift-btrfs/snapshots/*/@'
echo '  - @cache'
echo '  - @log'
echo '  - @home'
echo '  - @'
echo '  - /EFI/Manjaro'
echo '  - EFI boot entry containing "manjaro"'
echo '  - Manjaro entries in /etc/grub.d/11_manual_entries'
echo
echo 'The following will be KEPT'
echo '  - @arch, @arch-home'
echo '  - /mnt/data'
echo '  - Windows partitions and /EFI/Microsoft'
echo '  - /EFI/ARCH and /EFI/boot'
echo
read -rp 'Type DELETE-MANJARO to continue: ' ans
[ "$ans" = "DELETE-MANJARO" ] || die "cancelled"

say 'Delete Timeshift snapshots'
mapfile -t TS < <(btrfs subvolume list "$M" \
  | awk '$NF ~ /^timeshift-btrfs\/snapshots\// {print $NF}' | sort -r)
if [ ${#TS[@]} -gt 0 ]; then
  for p in "${TS[@]}"; do
    echo "delete: $p"
    btrfs subvolume delete "$M/$p"
  done
else
  echo 'none'
fi
find "$M/timeshift-btrfs" -depth -type d -empty -delete 2>/dev/null || true

say 'Delete Manjaro subvolumes'
for sv in @cache @log @home @; do
  if btrfs subvolume list "$M" | awk '{print $NF}' | grep -qx "$sv"; then
    echo "delete: $sv"
    btrfs subvolume delete "$M/$sv"
  else
    echo "skip (not found): $sv"
  fi
done

say 'Remaining subvolumes'
btrfs subvolume list "$M" | sed 's/^/  /'

umount "$M"
trap - EXIT

say 'Remove Manjaro EFI directory'
rm -rf /boot/efi/EFI/Manjaro /boot/efi/EFI/manjaro
ls -1 /boot/efi/EFI

say 'Remove manjaro EFI boot entry'
NUM=$(efibootmgr | awk 'tolower($0) ~ /manjaro/ {gsub(/^Boot/,"",$1); gsub(/\*/,"",$1); print $1; exit}')
if [ -n "${NUM:-}" ]; then
  echo "removing Boot$NUM"
  efibootmgr -b "$NUM" -B
else
  echo 'no manjaro EFI entry found'
fi
efibootmgr

say 'Rewrite Arch GRUB manual entries (Windows only)'
mkdir -p /root/grub-backups
[ -f /etc/grub.d/11_manual_entries ] && \
  cp -a /etc/grub.d/11_manual_entries "/root/grub-backups/11_manual_entries.$(date +%Y%m%d-%H%M%S)"
cat > /etc/grub.d/11_manual_entries <<'EOF'
#!/bin/sh
exec tail -n +3 "$0"
# Manual entry: Windows EFI only.
menuentry 'Windows Boot Manager' --class windows --class os $menuentry_id_option 'windows-efi' {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root <ESP-UUID>
    chainloader /EFI/Microsoft/Boot/bootmgfw.efi
}
EOF
chmod +x /etc/grub.d/11_manual_entries

# Make sure os-prober and EFI BootNext entries stay disabled
grep -q '^GRUB_DISABLE_OS_PROBER=true' /etc/default/grub || \
  sed -i 's/^GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=true/' /etc/default/grub
grep -q '^GRUB_DISABLE_BOOTNEXT=true' /etc/default/grub || \
  echo 'GRUB_DISABLE_BOOTNEXT=true' >> /etc/default/grub

say 'Regenerate GRUB'
cp -a /boot/grub/grub.cfg "/root/grub-backups/grub.cfg.$(date +%Y%m%d-%H%M%S)" 2>/dev/null || true
grub-mkconfig -o /boot/grub/grub.cfg

say 'Verify'
echo '--- menu entries ---'
grep -n '^menuentry' /boot/grub/grub.cfg || true
echo '--- manjaro leftovers in grub.cfg ---'
grep -in 'manjaro' /boot/grub/grub.cfg || echo 'none'
echo '--- EFI entries ---'
efibootmgr
echo '--- ESP ---'
ls -1 /boot/efi/EFI

say 'DONE'
echo "Backup kept at: $BACKUP"
echo 'Reboot and verify Arch + Windows. Manjaro is gone; keep the backup for a while.'
