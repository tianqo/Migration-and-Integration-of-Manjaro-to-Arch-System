# 系统配置

## 1. 基础

```
hostname    archbox
timezone    Asia/Shanghai
locale      zh_CN.UTF-8
keymap      us（控制台）
X11 layout  cn
用户        user uid/gid 1000
组          wheel,lp,sys,network,power
shell       /usr/bin/zsh
```

`/etc/vconsole.conf`：

```
KEYMAP=us
```

原来写的是 `cn`，但控制台没有 `cn` 键表，initramfs 构建时出现：

```
loadkeys: Unable to open file: cn
```

中文键盘实际就是 US 布局，改成 `us`，并从 `mkinitcpio` 的 HOOKS 去掉
`consolefont`，避免：

```
WARNING: consolefont: no font found in configuration
```

## 2. fstab

```
UUID=<BTRFS-UUID>  /          btrfs  subvol=/@arch
UUID=<BTRFS-UUID>  /home      btrfs  subvol=/@arch-home
UUID=<ESP-UUID>     /boot/efi  vfat
UUID=<DATA-UUID>  /mnt/data  btrfs
UUID=<SWAP-UUID>  none       swap
```

注意：`genfstab` 会把安装时挂载的 `/mnt/btrfs` 也写进去；脚本用
`sed` 删掉了该行和 `subvolid=5` 行。

## 3. mkinitcpio

```
MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm i915)
HOOKS=(base udev autodetect microcode kms modconf block keyboard keymap resume filesystems)
COMPRESSION="zstd"
```

`i915` 用于 Intel 核显；`nvidia*` 用于 RTX 4080 Laptop。
`resume` 用于 swap 休眠。

## 4. NVIDIA / Optimus

包：

```
nvidia-open
nvidia-utils
lib32-nvidia-utils
nvidia-settings
```

`/etc/modprobe.d/nvidia.conf`：

```
options nvidia_drm modeset=1
options nvidia NVreg_PreserveVideoMemoryAllocations=1
```

`/etc/udev/rules.d/90-mhwd-prime-powermanagement.rules`：从 Manjaro MHWD
复制，用于 Optimus 电源管理。

GRUB 内核参数：

```
nvidia_drm.modeset=1
```

`nvidia-smi` 验证：

```
GPU: NVIDIA GeForce RTX 4080 Laptop
Driver: 620.73.04
CUDA: 13.5
```

## 5. 网络

### 复制过来的配置

```
/etc/NetworkManager/system-connections/
  <WIFI-SSID>.nmconnection
  <WIFI-SSID>.nmconnection
  <WIFI-SSID>.nmconnection
  <WIFI-SSID>.nmconnection
  <WIFI-SSID>.nmconnection

/etc/NetworkManager/conf.d/
  10-wifi-powersave-off.conf
  90-dns-systemd-resolved.conf
```

### systemd-resolved

`90-dns-systemd-resolved.conf`：

```
[main]
dns=systemd-resolved
```

因此必须启用：

```bash
sudo systemctl enable --now systemd-resolved
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
```

否则 DNS 会失败，表现为：

```
Could not resolve host: mirrors.ustc.edu.cn
```

`install-arch-packages.sh` 已经包含这一步。

### 网络验证

```
wlp0s20f3  wifi  已连接  <WIFI-SSID>
```

VPN 插件：

```
networkmanager-l2tp
networkmanager-openconnect
networkmanager-openvpn
networkmanager-vpnc
```

## 6. 蓝牙

数据来自：
```
/var/lib/bluetooth/
```

已配对设备：

```
<MAC>  <BT-DEVICE>
<MAC>  <BT-DEVICE>
```

服务：

```
bluetooth.service  enabled
```

## 7. 打印

`cups`、`cups-pdf`、`print-manager`、`system-config-printer` 已安装，
`cups.socket` / `cups.service` 已启用。

但是：

```
lpstat: 未添加目标。
```

Manjaro 的 `printers.conf` 本身也是 0 字节，说明用户没有配置打印机。
如果以后要打印，在 Arch 里用 `system-config-printer` 添加。

## 8. 音频

```
PipeWire 1.6.12
pulse compatibility: PulseAudio (on PipeWire)
Default Sink: skl_hda_dsp_generic.HiFi__Speaker__sink
Default Source: skl_hda_dsp_generic.HiFi__Mic1__source
```

`pipewire`、`wireplumber`、`pipewire-pulse` 用户服务正常。

## 9. 已启用的服务

系统级：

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

用户级：

```
syncthing.service
pipewire / wireplumber / pipewire-pulse
```

## 10. Cron / SSH / Samba

- 用户 crontab 为空
- `/etc/cron.d` 里主要是 Manjaro 的 Timeshift 任务，未迁移
- Arch 启用了 `cronie.service`
- `sshd` 未启用；`/etc/ssh` 是默认配置
- Samba 未启用；`/etc/samba` 只有空 `private`
- 打印机未配置

## 11. `/etc` 备份

`/etc` 总共约 20M。Manjaro 的 `/etc` 已备份到：

```
/mnt/data/arch-migration/manjaro-final-backup-20261130-155234/manjaro-etc-root.tar.zst
```

包含 `/etc`、`/root`、`/var/lib/bluetooth`、`/var/spool/cron`。

Arch 自己的 `/etc` 没有单独打包，但关键配置都在本笔记和 `configs/` 里。
以后可以用 Snapper 回滚或从备份恢复。

## 12. 自定义文件清单

真正需要记住的自定义文件：

```
/etc/default/grub
/etc/mkinitcpio.conf
/etc/sddm.conf.d/99-arch.conf
/etc/modprobe.d/nvidia.conf
/etc/udev/rules.d/90-mhwd-prime-powermanagement.rules
/etc/X11/xorg.conf.d/00-keyboard.conf
/etc/X11/xorg.conf.d/30-touchpad.conf
/etc/NetworkManager/conf.d/*
/etc/NetworkManager/system-connections/*
/etc/cups/*
```

其余 `/etc` 基本是包管理的默认值。
