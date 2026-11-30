#!/usr/bin/env bash
# Run this in the Arch Live USB environment.
#
#   # Optional once, from Manjaro, to avoid typing the UUID in the Live ISO:
#   #   sudo btrfs filesystem label / ARCHROOT
#   mkdir -p /mnt/btrfs
#   mount -o subvolid=5 LABEL=ARCHROOT /mnt/btrfs
#   bash /mnt/btrfs/@home/user/Documents/arch-migration/scripts/live-install.sh
# Device names change inside the Live ISO; a short label (or the UUID below)
# is the reliable way to find the disk:
#   DEV=$(blkid -U <BTRFS-UUID>)
#
# NOTE: all messages are ASCII on purpose - the Linux console in the Live ISO
# cannot render CJK glyphs. See LIVE-QUICKREF.txt.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }

# Device names can change in the Live ISO (the Ventoy stick may take nvme0n1).
# Always resolve devices by their real UUID instead of hard-coded paths.
resolve_by_uuid() {
  local uuid="$1" dev
  dev="$(blkid -U "$uuid" 2>/dev/null || true)"
  if [ -z "$dev" ] && [ -e "/dev/disk/by-uuid/$uuid" ]; then
    dev="$(readlink -f "/dev/disk/by-uuid/$uuid")"
  fi
  if [ -z "$dev" ] || [ ! -e "$dev" ]; then
    echo "Cannot find any partition with UUID $uuid"
    echo "Run 'lsblk -f' and check that the disks are detected."
    exit 1
  fi
  echo "$dev"
}

ESP=$(resolve_by_uuid <ESP-UUID>)
BTRFS=$(resolve_by_uuid <BTRFS-UUID>)
SWAP=$(resolve_by_uuid <SWAP-UUID>)
DATA=$(resolve_by_uuid <DATA-UUID>)

# Make sure the top-level btrfs is mounted, then log everything to disk so
# errors can be brought back to Manjaro after a reboot.
mkdir -p /mnt/btrfs
if ! findmnt -rn -S "$BTRFS" -T /mnt/btrfs >/dev/null 2>&1; then
  mount -o subvolid=5 "$BTRFS" /mnt/btrfs
fi

LOG=/tmp/live-install.log
if [ -d /mnt/btrfs/@home/user/Documents/arch-migration ]; then
  LOG=/mnt/btrfs/@home/user/Documents/arch-migration/live-install.log
fi
exec > >(tee -a "$LOG" /tmp/live-install.log) 2>&1
trap 'echo "!!! ERROR at line $LINENO, exit code $? !!! Log: $LOG"' ERR

echo "Install log: $LOG"

say '0. Preflight'
[ "$(id -u)" -eq 0 ] || { echo "Must run as root"; exit 1; }
[ -d /sys/firmware/efi ] || { echo "Not booted in UEFI mode. Reboot and select the UEFI: USB entry."; exit 1; }
echo "ESP=$ESP  btrfs=$BTRFS  swap=$SWAP  data=$DATA"

if ! ping -c1 -W2 archlinux.org >/dev/null 2>&1; then
  echo "Network seems down. Connect first:"
  echo "  Wired: dhcpcd"
  echo "  Wi-Fi: iwctl -> station wlan0 connect <SSID>"
fi
read -rp "Network ready? Type YES to continue: " ans
[ "$ans" = YES ] || { echo "Cancelled"; exit 0; }
timedatectl set-ntp true || true

read -rsp "New system root password: " ROOTPW; echo
read -rsp "Password for user user: " USERPW; echo
[ -n "$ROOTPW" ] && [ -n "$USERPW" ] || { echo "Password cannot be empty"; exit 1; }

read -rp "Create @arch and @arch-home and start install? Type YES: " ans
[ "$ans" = YES ] || { echo "Cancelled"; exit 0; }

say '1. Create subvolumes and mount'
# Re-runnable. A previous run may have been interrupted during pacstrap:
# in that case @arch holds only partial files (keyring etc.) and is safe to
# recreate. A finished install always has both /etc/fstab and grub.cfg, so
# we refuse to touch that.
if btrfs subvolume list /mnt/btrfs | grep -qE ' path @arch$'; then
  echo "@arch already exists"
  if [ -f /mnt/btrfs/@arch/etc/fstab ] && [ -f /mnt/btrfs/@arch/boot/grub/grub.cfg ]; then
    echo "It looks like a completed Arch install; aborting to avoid data loss."
    exit 1
  fi
  echo "It looks like an interrupted install; deleting and recreating it."
  btrfs subvolume delete /mnt/btrfs/@arch
  btrfs subvolume create /mnt/btrfs/@arch
else
  btrfs subvolume create /mnt/btrfs/@arch
fi
if btrfs subvolume list /mnt/btrfs | grep -qE ' path @arch-home$'; then
  echo "@arch-home already exists; reusing"
else
  btrfs subvolume snapshot /mnt/btrfs/@home /mnt/btrfs/@arch-home
fi
# NOTE: keep /mnt/btrfs mounted. The log fd lives on that filesystem, so
# unmounting it here would fail with "target is busy". genfstab output for
# this mount is removed in step 3 below.

mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" /mnt
mkdir -p /mnt/home /mnt/boot/efi /mnt/mnt/data
mount -o subvol=@arch-home,compress=zstd:1,ssd "$BTRFS" /mnt/home
mount "$ESP" /mnt/boot/efi
mount -o noatime "$DATA" /mnt/mnt/data
swapon "$SWAP" || true

C=/mnt/home/user/Documents/arch-migration/configs
[ -f "$C/nvidia.conf" ] || { echo "Config template not found: $C/nvidia.conf"; exit 1; }
findmnt -R /mnt | grep -E 'nvme|subvol'

say '2a. Use fast mirrors in the Live environment'
cat > /etc/pacman.d/mirrorlist <<'MIRRORS'
Server = https://mirrors.ustc.edu.cn/archlinux/$repo/os/$arch
Server = https://mirrors.tuna.tsinghua.edu.cn/archlinux/$repo/os/$arch
Server = https://mirrors.bfsu.edu.cn/archlinux/$repo/os/$arch
Server = https://mirrors.aliyun.com/archlinux/$repo/os/$arch
Server = https://mirror.sjtu.edu.cn/archlinux/$repo/os/$arch
MIRRORS
if grep -q '^ParallelDownloads' /etc/pacman.conf; then
  sed -i -E 's/^ParallelDownloads.*/ParallelDownloads = 10/' /etc/pacman.conf
else
  sed -i '/^\[options\]/a ParallelDownloads = 10' /etc/pacman.conf
fi
pacman -Syy --noconfirm 2>/dev/null || true

say '2b. pacstrap base system'
grep -q '^\[multilib\]' /etc/pacman.conf || \
  printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> /etc/pacman.conf
# pacstrap already adds --noconfirm unless -i is given; passing it as an
# option here makes getopts fail with "invalid option -- '-'".
# Providers are spelled out explicitly so no selection prompt appears.
pacstrap -K /mnt base linux linux-firmware nvidia-open nvidia-utils \
  lib32-nvidia-utils nvidia-settings sof-firmware btrfs-progs zsh sudo \
  vim nano grub efibootmgr os-prober networkmanager bluez bluez-utils \
  pipewire pipewire-pulse wireplumber plasma sddm konsole dolphin \
  iptables mkinitcpio qt6-multimedia-ffmpeg jack2 gnu-free-fonts \
  noto-fonts-emoji tesseract-data-eng tesseract-data-chi_sim

say '3. Generate fstab'
genfstab -U /mnt > /mnt/etc/fstab
sed -i -E '/[[:space:]]\/mnt\/btrfs[[:space:]]/d; /subvolid=5/d' /mnt/etc/fstab
cat /mnt/etc/fstab

say '4. Write chroot config script'
cat > /mnt/root/arch-post.sh <<'INNER'
#!/usr/bin/env bash
set -euo pipefail
C=/home/user/Documents/arch-migration/configs

ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime
hwclock --systohc --utc

echo "archbox" > /etc/hostname
printf '127.0.0.1\tlocalhost\n::1\tlocalhost\n127.0.1.1\tarchbox\n' > /etc/hosts

sed -i 's/^#zh_CN.UTF-8/zh_CN.UTF-8/' /etc/locale.gen
locale-gen
cat > /etc/locale.conf <<'LOCALE'
LANG=zh_CN.UTF-8
LC_ADDRESS=zh_CN.UTF-8
LC_IDENTIFICATION=zh_CN.UTF-8
LC_MEASUREMENT=zh_CN.UTF-8
LC_MONETARY=zh_CN.UTF-8
LC_NAME=zh_CN.UTF-8
LC_NUMERIC=zh_CN.UTF-8
LC_PAPER=zh_CN.UTF-8
LC_TELEPHONE=zh_CN.UTF-8
LC_TIME=zh_CN.UTF-8
LOCALE
echo "KEYMAP=cn" > /etc/vconsole.conf

for g in wheel lp sys network power; do
  getent group "$g" >/dev/null || groupadd "$g"
done
groupadd -g 1000 user
useradd -M -u 1000 -g 1000 -d /home/user -s /usr/bin/zsh \
  -G wheel,lp,sys,network,power user
chown 1000:1000 /home/user
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
chmod 440 /etc/sudoers.d/wheel

install -Dm644 "$C/nvidia.conf" /etc/modprobe.d/nvidia.conf
install -Dm644 "$C/90-mhwd-prime-powermanagement.rules" /etc/udev/rules.d/90-mhwd-prime-powermanagement.rules
cp "$C/mkinitcpio.conf" /etc/mkinitcpio.conf
mkinitcpio -P

cp "$C/grub.default" /etc/default/grub
grub-install --target=x86_64-efi --efi-directory=/boot/efi \
  --bootloader-id=ARCH --recheck
grub-mkconfig -o /boot/grub/grub.cfg

mkdir -p /etc/sddm.conf.d
install -Dm644 "$C/sddm-arch.conf" /etc/sddm.conf.d/99-arch.conf
install -Dm644 "$C/00-keyboard.conf" /etc/X11/xorg.conf.d/00-keyboard.conf
install -Dm644 "$C/30-touchpad.conf" /etc/X11/xorg.conf.d/30-touchpad.conf

systemctl enable sddm NetworkManager bluetooth
INNER
chmod +x /mnt/root/arch-post.sh

say '5. chroot configuration'
arch-chroot /mnt /bin/bash /root/arch-post.sh
echo "root:$ROOTPW"   | arch-chroot /mnt chpasswd
echo "user:$USERPW" | arch-chroot /mnt chpasswd

say '6. Verify GRUB entries'
grep -i -A2 'Windows Boot Manager' /mnt/boot/grub/grub.cfg || echo 'WARNING: no Windows entry found'
grep -n 'subvol=@arch' /mnt/boot/grub/grub.cfg | head -3 || echo 'WARNING: root subvol parameter missing'

{
  echo "Install time: $(date)"
  echo "EFI boot entries:"; efibootmgr 2>/dev/null || true
  echo "GRUB Windows entry:"; grep -i 'Windows Boot Manager' /mnt/boot/grub/grub.cfg || true
  echo "fstab:"; cat /mnt/etc/fstab
} > /mnt/home/user/Documents/arch-migration/live-install-summary.txt
cp /tmp/live-install.log /mnt/home/user/Documents/arch-migration/live-install-arch-home.log 2>/dev/null || true

say 'DONE'
echo 'Reboot now and select the new "Arch" entry in the firmware boot menu.'
echo 'Do not change BootOrder until everything is verified.'
