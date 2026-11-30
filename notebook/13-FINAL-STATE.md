# 最终状态（2026-11-30）

## 1. 验收结果

| 项目 | 状态 | 证据 |
|---|---|---|
| 桌面 | KDE Plasma 6.8.3，Wayland | `XDG_SESSION_TYPE=wayland` |
| 显卡 | RTX 4080 Laptop，nvidia-open 620.73.04 | `nvidia-smi` |
| CUDA | 13.5 | `nvidia-smi` |
| 内核 | linux 7.3.6-arch1-1 | `uname` |
| 网络 | Wi-Fi `<WIFI-SSID>` 已连接 | `nmcli` |
| DNS | systemd-resolved | `/etc/resolv.conf` |
| 蓝牙 | 2 个设备 | `bluetoothctl devices` |
| 音频 | PipeWire 1.6.12 | `pactl info` |
| 打印机 | 未配置 | `lpstat: 未添加目标` |
| Syncthing | enabled + active | `systemctl --user` |
| failed units | 0 | `systemctl --failed` |
| `/mnt/data` | 已挂载 | `findmnt` |
| 包数 | 1474 | `pacman -Q` |
| foreign | 19 | `pacman -Qqm` |
| Arch 启动 | GRUB 第一 | `efibootmgr` |
| Windows | Boot0001，保留 | `efibootmgr` |
| Manjaro | 保留，可启动 | `@` / `@home` 仍在 |
| Snapper | 已配置 | root/home 快照 + timers |
| 备份 | Manjaro 1.1G + 文件夹归档 | `/mnt/data` |

## 2. 已知例外/未完成

### LCEDA / DaVinci

```
FAILED: lceda-pro-bin
FAILED: davinci-resolve
```

用户决定手动安装，原因是上游污染。安装后需要验证：

- 立创 EDA 能打开工程
- DaVinci 能打开项目
- 授权/插件正常

### lib32-libpng12

AUR 构建失败；WPS/QQ/DaVinci 可能会用到。按需补。

### clash-party-bin

`yay` 失败，但 `/opt/clash-party` 存在。需要：

```bash
pacman -Q clash-party-bin
```

确认是已安装还是残留。

### 打印机

`lpstat` 为空。Manjaro 的 `printers.conf` 也是空的，可能本来没配置。
如果不用打印机，可忽略。

### Ventoy

Manjaro `/opt/ventoy` 存在；Arch `/opt` 没有。检查：

```bash
pacman -Q ventoy
```

需要 GUI 就补。

### GRUB / Plymouth 美化

未做。Manjaro 的 GRUB/Plymouth 主题已备份到：

```
/mnt/data/arch-migration/manjaro-final-backup-20261130-155234/grub-themes/
/mnt/data/arch-migration/manjaro-final-backup-20261130-155234/plymouth-themes/
```

以后可以复制到 Arch 的 `/usr/share/grub/themes` / `/usr/share/plymouth/themes`。

## 3. 当前启动菜单

```
Arch Linux
Advanced options for Arch Linux
Manjaro Linux
Manjaro GRUB (fallback, nested)
Windows Boot Manager
UEFI Firmware Settings
Memory test (memtest86+)
```

删除 Manjaro 后：

```
Arch Linux
Advanced options for Arch Linux
Windows Boot Manager
UEFI Firmware Settings
Memory test (memtest86+)
```

## 4. 当前子卷

```
@              Manjaro 根（保留）
@home          Manjaro home（保留）
@cache         Manjaro cache（保留）
@log           Manjaro log（保留）
@arch          Arch 根
@arch-home     Arch home
timeshift...   Manjaro 快照（保留）
```

默认子卷：`ID 5 (FS_TREE)`

## 5. 状态判断

**可以日常使用。** 软件、桌面、网络、蓝牙、音频、输入法、字体、
NVIDIA、Windows、Snapper 都已验证。

**不建议立即删除 Manjaro。** 建议再观察一周：

- 每天启动/关机
- 更新一次系统（`pacman -Syu`）
- 测试休眠/唤醒
- 测试 Steam/微信/WPS/QQ
- 测试外接显示器/耳机/鼠标
- 测试 Windows 启动

一周后如果无问题，再运行 `remove-manjaro-final.sh`。

## 6. 一句话

> 这次迁移不是“装完就结束”，而是“从能开机到敢每天用”的一段过程。
> 现在处在“敢每天用”的起点，Manjaro 还留着当安全网。
