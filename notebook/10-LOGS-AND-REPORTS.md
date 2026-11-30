# 日志与报告索引

原始文件大多在 `arch-migration/` 根目录。关键副本在
`（原始报告未公开）`。

## 1. 总表

| 文件 | 大小 | 内容 | 关键结论 |
|---|---:|---|---|
| `live-install.log` | 156K | Live 安装全过程 | busy、pacstrap 选项、最终成功 |
| `live-install-arch-home.log` | 128K | 安装日志副本 | 同上 |
| `live-install-summary.txt` | 2K | EFI 条目、Windows 条目、fstab | Arch/Windows/Manjaro 条目 |
| `fix-arch-report.txt` | 3.8K | Bigscreen、字体、locale、vconsole | 修复前后 |
| `system-inventory.txt` | 18K | Manjaro 系统绑定盘点 | 服务、cron、网络、蓝牙、AUR |
| `arch-diagnostics.txt` | 116K | Arch 失败时诊断 | cups 冲突、SDDM journal、NVIDIA |
| `sddm-journal.txt` | 85K | SDDM 历史 journal | Qt5 greeter 127、主题加载 |
| `sddm-offline-report.txt` | 1.9K | 内置主题修复前后 | 服务链接、Xorg、主题目录 |
| `fix-cups-sddm-report.txt` | 2.3K | cups/SDDM 修复 | `.default` 文件、`Current` |
| `install-packages.log` | 97K | 官方包安装 | 0 失败，服务启用 |
| `install-packages-not-in-repos.txt` | 74B | 不在官方仓库的包 | 6 个 |
| `install-aur.log` | 38K | AUR 安装 | 4 个失败 |
| `sync-home.log` | 2.4M | home rsync | 204MB、8,892 新文件 |
| `/mnt/data/verify-arch.txt` | 9.9K | 最终验收 | Wayland/NVIDIA/网络/蓝牙/音频 |
| `/mnt/data/arch-migration/manjaro-final-backup-*/summary.txt` | 1.4K | 备份时子卷/默认子卷 | FS_TREE、Timeshift 列表 |
| `（环境快照未公开）` | 17K | 环境快照 | 包、服务、fstab、EFI、NVIDIA |

## 2. `live-install.log`

三个阶段的错误：

```
!!! ERROR at line 67, exit code 32 !!!
umount: /mnt/btrfs: target is busy.

!!! ERROR at line 97, exit code 1 !!!
==> ERROR: Failed to install packages to new root

!!! ERROR at line 130, exit code 1 !!!
==> ERROR: pacstrap: invalid option -- '-'
```

最后：

```
===== DONE =====
```

说明安装成功。`live-install.log` 是 root-owned（644），可读。

## 3. `arch-diagnostics.txt`

结构：

```
sddm config
systemd symlinks
pacman lock / multilib
package db entries
kernels and nvidia modules
mkinitcpio / grub cmdline
pacman log
install-packages.log
SDDM session logs
journal: list boots
journal: sddm
journal: errors
journal: kernel nvidia/drm/errors
```

关键片段：

```
cups: /etc/cups/cups-files.conf.default exists in filesystem
cups: /etc/cups/cupsd.conf.default exists in filesystem
cups: /etc/cups/snmp.conf.default exists in filesystem
```

```
Loaded empty theme configuration
Starting X11 session: "" "/usr/bin/sddm-greeter --theme .../sugar-dark"
Auth: sddm-helper exited with 127
```

## 4. `system-inventory.txt`

Manjaro 侧的关键信息：

- 已启用服务：
  `cups.path`、`bluetooth`、`cronie`、`cups`、`lm_sensors`、
  `ModemManager`、`NetworkManager`、`nvidia-*`、`sddm`、
  `systemd-resolved`、`systemd-timesyncd`、`fstrim.timer`
- 用户服务：`syncthing`
- Cron：`timeshift-hourly`、`timeshift-boot`
- Flatpak：空
- NetworkManager：5 个连接
- 蓝牙：2 个设备
- CUPS：有配置但 `printers.conf` 为空
- `/opt`：cuda、goose-desktop、kingsoft、lceda-pro、QQ、resolve、ventoy、wechat

## 5. `verify-arch.txt`

最终验收：

```
XDG_SESSION_TYPE=wayland
NVIDIA RTX 4080 Laptop / 620.73.04 / CUDA 13.5
Wi-Fi connected
Bluetooth: <WIFI-SSID>, <BT-DEVICE>
PipeWire OK
systemctl --failed: 0
Syncthing enabled/active
/mnt/data mounted
installed: 1474
foreign: 19
```

AUR：

```
FAILED: lib32-libpng12
FAILED: clash-party-bin
FAILED: lceda-pro-bin
FAILED: davinci-resolve
```

## 6. `sync-home.log`

Dry-run：

```
Total file size: 510,666,493,745 bytes
Total transferred file size: 203,832,174 bytes
Number of created files: 8,892
Number of regular files transferred: 295
```

实际：

```
204,324,874B 34.7MB/s 0:00:05 (xfr#297)
```

说明 CoW 快照让大 home 迁移只传了 204MB。

## 7. 备份 summary

```
=== default subvolume ===
ID 5 (FS_TREE)

=== timeshift package ===
错误：软件包 'timeshift' 未找到
```

Timeshift 在 Arch 里没有安装；Manjaro 的快照是遗留。

## 8. 日志的教训

- `journalctl` 是排查 SDDM/启动问题的第一现场。
- `pacman.log` 能看到确切冲突文件。
- `nvidia-smi` 和 `mkinitcpio` 能排除驱动问题。
- 把日志复制到 `/mnt/data`，不要在系统崩溃时丢失。
- 不要只留“成功”的日志；失败日志才是下一次的线索。
