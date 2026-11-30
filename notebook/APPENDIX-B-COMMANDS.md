# 附录 B：命令速查

## 0. TTY 中文乱码时

```bash
export LANG=C LC_ALL=C
```

## 1. 查看磁盘/子卷

```bash
lsblk -f
findmnt -R /
sudo btrfs subvolume list /
sudo btrfs subvolume get-default /
sudo btrfs filesystem usage /
```

挂载 top-level：

```bash
sudo mkdir -p /mnt/btrfs
sudo mount -o subvolid=5 \
  /dev/disk/by-uuid/<BTRFS-UUID> /mnt/btrfs
```

## 2. Arch 根/home

```bash
mount -o subvol=@arch /dev/nvme0n1p2 /mnt
mount -o subvol=@arch-home /dev/nvme0n1p2 /mnt/home
```

> 用 UUID 更稳：

```bash
mount -o subvol=@arch \
  /dev/disk/by-uuid/<BTRFS-UUID> /mnt
```

## 3. GRUB

```bash
sudo grub-mkconfig -o /boot/grub/grub.cfg
grep -n '^menuentry' /boot/grub/grub.cfg
sudo efibootmgr -v
```

删除一个 EFI 条目：

```bash
sudo efibootmgr -b 0002 -B
```

## 4. SDDM

```bash
systemctl status sddm --no-pager -l
journalctl -b -u sddm --no-pager | tail -120
cat /etc/sddm.conf.d/99-arch.conf
grep -R '^Current=' /etc/sddm.conf.d /usr/lib/sddm/sddm.conf.d
```

回退内置主题：

```bash
sudo sed -i 's/^Current=.*/Current=/' /etc/sddm.conf.d/99-arch.conf
sudo systemctl restart sddm
```

恢复 sugar-dark：

```bash
sudo bash ~/Documents/arch-migration/scripts/restore-sddm-sugar-dark.sh
```

## 5. 网络

```bash
nmcli device status
nmcli -f NAME,TYPE,DEVICE connection show --active
nmcli device wifi list
nmcli device wifi connect "SSID" password "PASSWORD"
cat /etc/resolv.conf
resolvectl status | head
systemctl status systemd-resolved --no-pager
```

修复 DNS：

```bash
sudo systemctl enable --now systemd-resolved
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
sudo systemctl restart NetworkManager
```

## 6. 音频/蓝牙/打印

```bash
pactl info
bluetoothctl devices
lpstat -p
system-config-printer
```

## 7. NVIDIA

```bash
nvidia-smi
pacman -Q nvidia-open nvidia-utils
dmesg | grep -i nvidia | tail
```

## 8. 字体

```bash
fc-list | grep -iE 'Hack Nerd|Maple Mono|Noto Sans CJK'
fc-cache -f
```

## 9. Snapper

```bash
sudo snapper -c root list
sudo snapper -c home list
sudo snapper -c root status 1..0
sudo snapper -c root undochange 1..0 /path
systemctl list-timers --all | grep snapper
```

## 10. 备份

```bash
# Manjaro 备份（在 Arch 里）
sudo bash ~/Documents/arch-migration/scripts/backup-manjaro-from-arch.sh

# 整个 arch-migration 文件夹
sudo bash ~/Documents/arch-migration/scripts/backup-arch-migration-folder.sh

# 校验
sha256sum -c /mnt/data/arch-migration-folder-backup-*.sha256
```

## 11. 删除 Manjaro

```bash
sudo bash ~/Documents/arch-migration/scripts/remove-manjaro-final.sh
# 输入 DELETE-MANJARO
```

**先读 04 和 11，确认备份。**

## 12. 诊断

```bash
sudo bash ~/Documents/arch-migration/scripts/collect-arch-diagnostics.sh
sudo bash ~/Documents/arch-migration/scripts/inventory-manjaro.sh
```

## 13. 系统状态

```bash
systemctl --failed
systemctl --user --failed
systemctl list-unit-files --state=enabled
df -hT
free -h
timedatectl
localectl
```

## 14. 文件查找

```bash
find /path -name 'pattern'
grep -R 'pattern' /path
ls | grep pattern
```

不要用 `ls | tail` 找文件；它只显示字母序最后几个。

## 15. 关键日志

```bash
journalctl -b -p err --no-pager | tail -100
journalctl -b -u sddm --no-pager | tail -100
tail -100 /var/log/pacman.log
```
