# 附录 D：术语表

## btrfs

Linux 的写时复制文件系统，支持子卷、快照、压缩、校验。

## 子卷（subvolume）

btrfs 内的独立命名空间，类似“文件系统内的文件系统”。可以单独挂载、
快照、删除。`@arch`、`@arch-home` 都是子卷。

## CoW（Copy-on-Write）

写时复制。修改数据时才复制块；未修改的数据共享。快照因此很省空间。

## 快照（snapshot）

某个子卷在某一时刻的只读/可写副本。CoW 实现，不是完整复制。

## 默认子卷

不带 `subvol=` 挂载 btrfs 时显示的根。这次是 `ID 5 (FS_TREE)`（顶层），
不是 `@`。

## ESP（EFI System Partition）

FAT32 的 EFI 系统分区，放引导器（`/EFI/...`）。这台机器是
`/dev/nvme0n1p1`，UUID `<ESP-UUID>`。

## UEFI

现代固件接口。启动项由 `efibootmgr` 管理。

## GRUB

引导器。这里装了两套：

- `/EFI/ARCH/grubx64.efi` → Arch
- `/EFI/Manjaro/grubx64.efi` → Manjaro

## os-prober

GRUB 用来发现其他系统的工具。它会生成 Windows/Manjaro 条目。
这次最终禁用了它，改用手动条目。

## EFI BootNext

GRUB 2.16 的新功能：为每个 EFI 启动项生成菜单项。
用 `GRUB_DISABLE_BOOTNEXT=true` 关闭。

## SDDM

Simple Desktop Display Manager，KDE 默认登录管理器。
配置在 `/etc/sddm.conf`、`/etc/sddm.conf.d/`，状态在
`/var/lib/sddm/state.conf`。

## Qt5 / Qt6 / QML

Qt 是 GUI 框架；QML 是声明式 UI 语言。SDDM 主题可能基于 Qt5 或 Qt6。
`exit 127` 常见于 QML 模块缺失。

## Plasma Bigscreen

KDE 的电视/大屏界面（磁贴式）。`plasma` 元包会安装它。
它的会话文件按字母序排在 `plasma.desktop` 前面，可能被 SDDM 默认选中。

## Wayland

现代显示协议。`XDG_SESSION_TYPE=wayland`。

## PipeWire

音频/视频服务器，兼容 PulseAudio。`pactl` 可用。

## NetworkManager

网络管理服务。连接配置在
`/etc/NetworkManager/system-connections/`。

## systemd-resolved

本地 DNS 缓存/存根解析器。`/etc/resolv.conf` 通常指向
`/run/systemd/resolve/stub-resolv.conf`。

## pacstrap

Arch 安装脚本，把包安装到新根。默认非交互；`-i` 才交互。

## AUR

Arch User Repository，社区包。需要用 `yay`/`paru` 构建。

## archlinuxcn

第三方中文 Arch 仓库，提供预编译包（微信、WPS、QQ 等）。
这次添加了 USTC 镜像。

## Snapper

btrfs 快照管理工具。支持 timeline、number 清理、`snap-pac`。

## snap-pac

pacman hook，在事务前后创建 Snapper 快照。

## Timeshift

另一个快照/备份工具。它的 BTRFS 模式默认假设 `@`/`@home`，
不适合这次的 `@arch`/`@arch-home`。

## CoW 快照不是备份

快照和原数据在同一个文件系统；硬盘损坏时一起坏。异地备份仍然必要。

## 嵌套 GRUB

Arch GRUB 里的 Manjaro 条目 chainload 到 Manjaro GRUB。
后来改成直启，避免“短暂重启”。

## `exit 127`

进程退出码 127，通常是“命令/共享库/QML 模块找不到”。在 SDDM 里
先查 Qt5/Qt6 模块，不要先怀疑密码。

## `.default` / `.pacnew`

软件包自带的默认配置文件。跨系统复制 `/etc` 时，`.default` 会和包
冲突；`.pacnew` 是 pacman 升级时生成的新配置。
