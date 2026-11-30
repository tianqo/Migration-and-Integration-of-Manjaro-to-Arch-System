#!/usr/bin/env bash
# Run from Manjaro (not from Arch):
#   sudo bash ~/Documents/arch-migration/scripts/fix-grub-nonested.sh
#
# Goal: the Arch GRUB menu should boot Manjaro and Windows directly instead
# of chainloading Manjaro's own GRUB. This removes the "nested GRUB" effect.
#
# It edits only @arch:
#   - /etc/default/grub          (disable os-prober / EFI BootNext)
#   - /etc/grub.d/11_manual_entries (new: Manjaro + Windows entries)
#   - /boot/grub/grub.cfg        (regenerated)
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
ESP_UUID=<ESP-UUID>
MANJARO_KERNEL=/@/boot/vmlinuz-6.18-x86_64
MANJARO_INITRD=/@/boot/initramfs-6.18-x86_64.img

BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"

M=/mnt/arch-grub
mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"
mkdir -p "$M"
mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" "$M"
cleanup() {
  set +e
  umount -R "$M/run" 2>/dev/null
  umount -R "$M/sys" 2>/dev/null
  umount -R "$M/proc" 2>/dev/null
  umount -R "$M/dev" 2>/dev/null
  umount "$M" 2>/dev/null
}
trap cleanup EXIT

mount --bind /dev "$M/dev"
mount --bind /dev/pts "$M/dev/pts"
mount --bind /proc "$M/proc"
mount --bind /sys "$M/sys"
mount --bind /run "$M/run"

STAMP=$(date +%Y%m%d-%H%M%S)
for f in /etc/default/grub /etc/grub.d/11_manual_entries /boot/grub/grub.cfg; do
  [ -e "$M$f" ] && cp -a "$M$f" "$M$f.bak.$STAMP"
done

say 'Update /etc/default/grub'
if grep -q '^GRUB_DISABLE_OS_PROBER=' "$M/etc/default/grub"; then
  sed -i 's/^GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=true/' "$M/etc/default/grub"
else
  echo 'GRUB_DISABLE_OS_PROBER=true' >> "$M/etc/default/grub"
fi
if grep -q '^GRUB_DISABLE_BOOTNEXT=' "$M/etc/default/grub"; then
  sed -i 's/^GRUB_DISABLE_BOOTNEXT=.*/GRUB_DISABLE_BOOTNEXT=true/' "$M/etc/default/grub"
else
  echo 'GRUB_DISABLE_BOOTNEXT=true' >> "$M/etc/default/grub"
fi
sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=5/' "$M/etc/default/grub"
echo '--- /etc/default/grub (relevant) ---'
grep -E '^GRUB_(DEFAULT|TIMEOUT|DISTRIBUTOR|DISABLE_OS_PROBER|DISABLE_BOOTNEXT|CMDLINE_LINUX_DEFAULT)' "$M/etc/default/grub"

say 'Write /etc/grub.d/11_manual_entries'
cat > "$M/etc/grub.d/11_manual_entries" <<'EOF'
#!/bin/sh
exec tail -n +3 "$0"
# Manual entries: direct Manjaro kernel and Windows EFI.
# The Manjaro kernel filenames are current as of 2026-11-30. If Manjaro
# updates its kernel, re-run fix-grub-nonested.sh or use the fallback entry.
menuentry 'Manjaro Linux' --class manjaro --class gnu-linux --class os $menuentry_id_option 'manjaro-direct' {
    insmod btrfs
    search --no-floppy --fs-uuid --set=root <BTRFS-UUID>
    linux /@/boot/vmlinuz-6.18-x86_64 root=UUID=<BTRFS-UUID> rw rootflags=subvol=@ quiet splash resume=UUID=<SWAP-UUID> udev.log_priority=3
    initrd /@/boot/initramfs-6.18-x86_64.img
}
menuentry 'Manjaro GRUB (fallback, nested)' --class manjaro --class gnu-linux --class os $menuentry_id_option 'manjaro-fallback' {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root <ESP-UUID>
    chainloader /EFI/manjaro/grubx64.efi
}
menuentry 'Windows Boot Manager' --class windows --class os $menuentry_id_option 'windows-efi' {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root <ESP-UUID>
    chainloader /EFI/Microsoft/Boot/bootmgfw.efi
}
EOF
chmod +x "$M/etc/grub.d/11_manual_entries"

say 'Regenerate /boot/grub/grub.cfg'
chroot "$M" grub-mkconfig -o /boot/grub/grub.cfg

say 'Verify menu entries'
grep -n '^menuentry' "$M/boot/grub/grub.cfg" || true
echo '--- checks ---'
if grep -q 'osprober-efi' "$M/boot/grub/grub.cfg"; then
  echo 'WARNING: os-prober entries still present'
else
  echo 'OK: no os-prober entries'
fi
if grep -q 'EFI BootNext' "$M/boot/grub/grub.cfg"; then
  echo 'WARNING: EFI BootNext entries still present'
else
  echo 'OK: no EFI BootNext entries'
fi
if grep -q 'Manjaro Linux' "$M/boot/grub/grub.cfg" && grep -q 'Windows Boot Manager' "$M/boot/grub/grub.cfg"; then
  echo 'OK: Manjaro and Windows entries present'
else
  echo 'WARNING: missing Manjaro or Windows entry'
fi

say 'DONE'
echo 'Reboot and choose "Manjaro Linux" from the Arch GRUB menu; it should boot directly.'
echo 'Use "Manjaro GRUB (fallback, nested)" only if the direct entry stops working.'
