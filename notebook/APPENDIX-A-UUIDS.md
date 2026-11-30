# 附录 A：UUID、设备、路径

## 1. UUID 总表

| 用途 | UUID | 挂载/说明 |
|---|---|---|
| ESP | `<ESP-UUID>` | `/boot/efi` |
| 系统 btrfs | `<BTRFS-UUID>` | `@arch` / `@arch-home` |
| swap | `<SWAP-UUID>` | `resume=` |
| 数据 btrfs | `<DATA-UUID>` | `/mnt/data` |

## 2. 设备名互换

### Arch 命名

```
/dev/nvme0n1p1  ESP
/dev/nvme0n1p2  系统 btrfs
/dev/nvme0n1p3  swap
/dev/nvme1n1p1  数据 btrfs
/dev/nvme1n1p3  Windows
/dev/nvme1n1p4  Windows
```

### Manjaro 命名

```
/dev/nvme1n1p1  ESP
/dev/nvme1n1p2  系统 btrfs
/dev/nvme1n1p3  swap
/dev/nvme0n1p1  数据 btrfs
/dev/nvme0n1p3  Windows
/dev/nvme0n1p4  Windows
```

> 不要按 `/dev/nvmeXnY` 写脚本。用 `blkid -U <UUID>` 或
> `/dev/disk/by-uuid/<UUID>`。

## 3. 子卷 ID（2026-11-30）

```
ID 256  @
ID 257  @home
ID 258  @cache
ID 259  @log
ID 324  @arch-home
ID 327  @arch
ID 328  @arch/var/lib/portables
ID 329  @arch/var/lib/machines
```

Timeshift：

```
timeshift-btrfs/snapshots/2026-05-30_19-23-17/@
timeshift-btrfs/snapshots/2026-09-25_10-51-02/@
timeshift-btrfs/snapshots/2026-11-14_19-07-32/@
timeshift-btrfs/snapshots/2026-11-17_21-32-03/@
timeshift-btrfs/snapshots/2026-11-22_10-16-29/@
timeshift-btrfs/snapshots/2026-11-22_11-03-19/@
timeshift-btrfs/snapshots/2026-11-29_15-46-56/@
timeshift-btrfs/snapshots/2026-11-30_13-46-44/@
timeshift-btrfs/snapshots/2026-11-30_14-00-01/@
timeshift-btrfs/snapshots/2026-11-30_14-06-46/@
```

## 4. EFI 条目

```
Boot0000* ARCH        /EFI/ARCH/grubx64.efi
Boot0001* Windows     /EFI/Microsoft/Boot/bootmgfw.efi
Boot0002* manjaro     /EFI/Manjaro/grubx64.efi
Boot0007* Solid State Disk
Boot9999* USB Drive (UEFI)
```

BootOrder：

```
0000,0002,0001,0007,9999
```

删除 Manjaro 后移除 `0002`。

## 5. 关键路径

```
Arch root          /
Arch home          /home
ESP                /boot/efi
Data               /mnt/data
Arch GRUB config   /boot/grub/grub.cfg
Arch GRUB modules  /boot/grub/x86_64-efi
Arch EFI binary    /boot/efi/EFI/ARCH/grubx64.efi
Manjaro EFI        /boot/efi/EFI/Manjaro
Windows EFI        /boot/efi/EFI/Microsoft/Boot/bootmgfw.efi
```

## 6. 关键配置

```
/etc/fstab
/etc/default/grub
/etc/grub.d/11_manual_entries
/etc/mkinitcpio.conf
/etc/sddm.conf.d/99-arch.conf
/etc/modprobe.d/nvidia.conf
/etc/udev/rules.d/90-mhwd-prime-powermanagement.rules
/etc/X11/xorg.conf.d/00-keyboard.conf
/etc/X11/xorg.conf.d/30-touchpad.conf
/etc/NetworkManager/conf.d/*.conf
/etc/NetworkManager/system-connections/*
/etc/cups/*
```

## 7. 用户路径

```
~/.config
~/.local
~/Pictures/waves.png
~/.local/share/color-schemes/ArcDark.colors
~/.local/share/icons/Tela-dark
~/.local/share/konsole/
~/.config/kitty/kitty.conf
~/.local/share/fonts/
```

## 8. 备份路径

```
/mnt/data/arch-migration/
/mnt/data/arch-migration/manjaro-final-backup-20261130-155234/
/mnt/data/arch-migration-folder-backup-*.tar.zst
/mnt/data/verify-arch.txt
```

## 9. 时间

```
时区 Asia/Shanghai (CST, +0800)
RTC in local TZ: no
NTP: systemd-timesyncd active
```
