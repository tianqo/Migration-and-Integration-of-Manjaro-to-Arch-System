# 架构

## 1. 硬件

```
厂商      HP
型号      OMEN by HP Laptop 17-ck2xxx
CPU       Intel（带 i915 核显）
GPU       NVIDIA GeForce RTX 4080 Laptop 12GB
固件      UEFI，Secure Boot disabled
磁盘      两块 NVMe
```

`lspci` 关键设备（2026-11-30 快照）：

- NVIDIA RTX 4080 Laptop
- Intel 核显
- Intel Wi-Fi（`wlp0s20f3`）
- Intel HDA / SOF 音频
- 两个 NVMe 控制器

## 2. 两块 NVMe 与命名反转

### Arch 里的命名

```
/dev/nvme0n1        系统盘
├─nvme0n1p1  vfat   ESP             UUID <ESP-UUID>
├─nvme0n1p2  btrfs  系统 btrfs       UUID <BTRFS-UUID>
└─nvme0n1p3  swap   swap            UUID <SWAP-UUID>

/dev/nvme1n1        数据盘
├─nvme1n1p1  btrfs  /mnt/data       UUID <DATA-UUID>
├─nvme1n1p3  ntfs   Windows
└─nvme1n1p4  ntfs   Windows
```

### Manjaro 里的命名

Manjaro 下两块盘的名字是**反的**：

```
nvme1n1 = 系统盘
nvme0n1 = 数据盘
```

这就是为什么 `live-install.sh` 早期按 `/dev/nvme0n1p2` 找 btrfs 会失败，
以及为什么 label 命令 `btrfs filesystem label /dev/nvme0n1p2 ARCHROOT`
在 Manjaro 里报 `No valid Btrfs found`。

> 结论：**永远按 UUID 找设备。**

## 3. btrfs 子卷

```
ID 256  @                       Manjaro 根
ID 257  @home                   Manjaro home
ID 258  @cache                  Manjaro /var/cache
ID 259  @log                    Manjaro /var/log
ID 324  @arch-home              Arch home（@home 的 CoW 快照）
ID 327  @arch                   Arch 根
ID 328  @arch/var/lib/portables Arch 内部
ID 329  @arch/var/lib/machines  Arch 内部
```

默认子卷：

```
ID 5 (FS_TREE)
```

这是 btrfs 顶层，不是 Manjaro 的 `@`。所以删 `@` 不会让默认子卷失效。
**不需要** `btrfs subvolume set-default`。

Timeshift 快照（Manjaro）：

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

只有 `@`，没有 `@home`。删除 Manjaro 时会一起删除。

Snapper（Arch）：

```
@arch/.snapshots/...
@arch-home/.snapshots/...
```

这些是 Arch 自己的快照，和 Manjaro 无关，删除 Manjaro 不会影响。

## 4. 挂载布局

`/etc/fstab`：

```
UUID=<BTRFS-UUID>  /          btrfs  subvol=/@arch
UUID=<BTRFS-UUID>  /home      btrfs  subvol=/@arch-home
UUID=<ESP-UUID>     /boot/efi  vfat
UUID=<DATA-UUID>  /mnt/data  btrfs
UUID=<SWAP-UUID>  none       swap
```

`/mnt/data` 是独立 btrfs，挂载后所有数据共享给 Windows/Arch，不参与
Arch 根快照。

## 5. 启动链

```
固件
  └─ Boot0000 ARCH
       └─ /EFI/ARCH/grubx64.efi
            └─ GRUB 读 @arch/boot/grub/grub.cfg
                 ├─ Arch Linux
                 │    linux /@arch/boot/vmlinuz-linux
                 │    root=UUID=adc2... rootflags=subvol=@arch
                 │    resume=UUID=93ba...
                 │    nvidia_drm.modeset=1
                 ├─ Windows Boot Manager
                 │    chainloader /EFI/Microsoft/Boot/bootmgfw.efi
                 └─ UEFI Firmware Settings
```

Manjaro 的启动链仍然存在：

```
固件
  └─ Boot0002 manjaro
       └─ /EFI/Manjaro/grubx64.efi
            └─ @/boot/grub/grub.cfg
```

删除 Manjaro 后，`/EFI/Manjaro` 和 `Boot0002` 会移除；Arch GRUB 里的
Manjaro 条目也会删除。

## 6. 桌面与驱动

```
会话      Wayland
桌面      KDE Plasma 6.8.3
显示管理器 SDDM 0.21.0
显卡驱动  nvidia-open 620.73.04 + nvidia-utils
内核      linux 7.3.6-arch1-1
声音      PipeWire 1.6.12
网络      NetworkManager + systemd-resolved
蓝牙      BlueZ
输入法    fcitx5 + fcitx5-chinese-addons
```

`mkinitcpio`：

```
MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm i915)
HOOKS=(base udev autodetect microcode kms modconf block keyboard keymap resume filesystems)
```

GRUB 内核参数：

```
quiet resume=UUID=<SWAP-UUID> nvidia_drm.modeset=1
```

## 7. 网络与 DNS

Manjaro 的 NetworkManager 配置被复制到 Arch：

- 5 个 Wi-Fi/VPN 连接
- `10-wifi-powersave-off.conf`
- `90-dns-systemd-resolved.conf`

`90-dns-systemd-resolved.conf` 让 NM 把 DNS 交给 systemd-resolved。
如果只复制这个文件而不启用 `systemd-resolved`，就会出现：

```
Could not resolve host: mirrors.ustc.edu.cn
```

修复：

```bash
sudo systemctl enable --now systemd-resolved
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
sudo systemctl restart NetworkManager
```

`install-arch-packages.sh` 里也包含了这一步。

## 8. 服务状态

启用的关键服务：

```
NetworkManager
bluetooth
sddm
cups.socket / cups.service
cronie
lm_sensors
ModemManager
systemd-resolved
systemd-timesyncd
fstrim.timer
nvidia-persistenced
nvidia-suspend / resume / hibernate / suspend-then-hibernate
nvidia-powerd
```

用户服务：

```
syncthing.service   （用户级，已 active）
pipewire / wireplumber / pipewire-pulse
```

## 9. ASCII 架构图

```
                   固件 (UEFI)
                        │
        ┌───────────────┴───────────────┐
        │                               │
   Boot0000 ARCH                  Boot0002 manjaro
        │                               │
 /EFI/ARCH/grubx64.efi          /EFI/Manjaro/grubx64.efi
        │                               │
 @arch/boot/grub/grub.cfg       @/boot/grub/grub.cfg
        │                               │
   ┌────┴────┐                    Manjaro 系统
   │         │
 Arch      Windows
   │
 @arch (root)
 @arch-home (home)
 /mnt/data (独立 btrfs)
```
