#!/usr/bin/env bash
# 迁移前备份：只需输入一次 sudo 密码
set -euo pipefail

MIG="$HOME/Documents/arch-migration"
STAMP="$(date +%Y%m%d-%H%M%S)"

echo "== 1/7 刷新包清单 =="
pacman -Qqe > "$MIG/pkglists/native.txt"
pacman -Qqm > "$MIG/pkglists/aur.txt"

echo "== 2/7 请求 sudo（只弹一次） =="
sudo -v

echo "== 3/7 备份 EFI 分区全部启动项 =="
sudo cp -a /boot/efi/EFI "$MIG/snapshots/EFI-backup-$STAMP"

echo "== 4/7 备份 root 分区里的关键配置 =="
sudo cp /etc/fstab            "$MIG/configs/fstab.manjaro"
sudo cp /etc/default/grub     "$MIG/configs/grub.manjaro"
sudo cp /etc/mkinitcpio.conf  "$MIG/configs/mkinitcpio.manjaro"
sudo cp /etc/udev/rules.d/90-mhwd-prime-powermanagement.rules "$MIG/configs/90-mhwd-prime-powermanagement.rules"
sudo cp /etc/X11/xorg.conf.d/00-keyboard.conf "$MIG/configs/00-keyboard.conf"
sudo cp /etc/X11/xorg.conf.d/30-touchpad.conf "$MIG/configs/30-touchpad.conf"

echo "== 5/7 备份 SDDM 主题与系统字体 =="
for t in sugar-dark breath; do
  [ -d "/usr/share/sddm/themes/$t" ] && sudo cp -a "/usr/share/sddm/themes/$t" "$MIG/configs/"
done
sudo mkdir -p "$MIG/configs/fonts-from-usr"
sudo cp -a /usr/share/fonts/. "$MIG/configs/fonts-from-usr/"

echo "== 6/7 备份 KDE 配置档位和 dotfiles =="
if command -v konsave >/dev/null 2>&1; then
  konsave -s "arch-migration-$STAMP" || true
fi
tar -czf "$MIG/snapshots/home-dotfiles-$STAMP.tar.gz" -C "$HOME" \
  .config .icons .local/share/fonts .local/share/icons .oh-my-zsh \
  .zshrc .p10k.zsh .gtkrc-2.0 2>/dev/null || true

echo "== 7/7 记录当前 btrfs 状态和恢复属主 =="
sudo btrfs subvolume list /  > "$MIG/snapshots/subvolumes-before.txt"
btrfs filesystem usage /      > "$MIG/snapshots/btrfs-usage-before.txt"
sudo chown -R "$USER:$USER" "$MIG/configs" "$MIG/snapshots" "$MIG/pkglists"

echo
echo "完成。备份目录：$MIG"
ls -lh "$MIG/snapshots" | tail -20
