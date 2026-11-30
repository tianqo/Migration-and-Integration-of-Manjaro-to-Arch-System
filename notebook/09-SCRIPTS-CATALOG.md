# 脚本目录

所有脚本在 `scripts/`。状态说明：

- **已使用**：本次迁移实际运行过
- **已准备**：写好但尚未运行
- **历史**：保留作证据，不建议再运行
- **数据**：不是脚本

---

## 1. Live / 安装阶段

### `live-install.sh` — 已使用

在 Arch Live 里运行，完成：

- UUID 校验
- 创建 `@arch` / `@arch-home`
- 挂载
- 国内镜像 + `ParallelDownloads=10`
- pacstrap
- fstab
- chroot 配置（locale、用户、NVIDIA、mkinitcpio、GRUB、SDDM、服务）
- 验证 Windows 条目

用法：

```bash
mkdir -p /mnt/btrfs
mount -o subvolid=5 /dev/disk/by-uuid/<BTRFS-UUID> /mnt/btrfs
bash /mnt/btrfs/@home/user/Documents/arch-migration/scripts/live-install.sh
```

历史坑：

- 日志导致 `umount busy`
- `pacstrap --noconfirm`
- 设备名变化
- provider 交互

### `pre-backup.sh` — 已使用

Manjaro 侧备份：

- EFI
- Konsave
- dotfiles tar
- btrfs 状态
- 包清单

### `check-arch-packages.sh` — 已使用

在 Manjaro 上用 `pacman -Si` 生成 245 / 48 清单。
结果不是最终 Arch 清单，因为 Manjaro 的 `extra` 包含 Arch 没有的包。

### `check-aur-packages.sh` — 未完成

原计划在另一台 Arch 机器上检查 AUR 包。后来改用
`install-aur-packages.sh` + archlinuxcn，实际未使用该脚本的 `.notfound.txt`。

### `LIVE-QUICKREF.txt` — 数据/文档

Live 环境 ASCII 速查。

---

## 2. 跨系统备份

### `backup-manjaro-from-arch.sh` — 已使用

在 Arch 里只读挂载 Manjaro 的 `@` / `@home`，备份：

- `/etc`
- `/root`
- `/var/lib/bluetooth`
- `/var/spool/cron`
- `~/.config`
- `~/.local`（排除游戏/缓存）
- GRUB / Plymouth / SDDM 主题
- Timeshift/默认子卷清单

输出：

```
/mnt/data/arch-migration/manjaro-final-backup-20261130-155234/
```

### `backup-arch-migration-folder.sh` — 已准备/使用

把整个 `arch-migration` 文件夹打包到：

```
/mnt/data/arch-migration-folder-backup-<时间>.tar.zst
```

并生成 `.sha256`。需要 sudo（EFI 备份目录是 root-owned）。

### `sync-home-to-arch.sh` — 已使用

Manjaro home → Arch `@arch-home` 的 rsync。

特点：

- 先 dry-run
- 不删除 Arch 文件（默认）
- 排除 `.cache`、Trash、baloo、opencode、浏览器缓存、Steam shadercache
- CoW 快照让 500G 只传 204M

### `copy-opencode-to-arch.sh` — 已准备

把 Manjaro 的 `~/.local/share/opencode/opencode.db` 用 SQLite `.backup`
复制到 Arch home。是否运行取决于会话如何迁移。

---

## 3. Arch 修复

### `fix-arch.sh` — 已使用

第一次进 Arch 后修：

- Bigscreen 默认会话
- 中文字体
- `KEYMAP=cn`
- `consolefont` hook
- SDDM 会话
- readline / fstab 清理

### `fix-bigscreen-config.sh` — 已使用

清理 Bigscreen 写进 Arch home 的：

- `plasmashellrc`
- `kdedefaults/*`
- `kglobalshortcutsrc`
- `plasma-bigscreen/`
- `plasma-org.kde.plasma.bigscreen-appletsrc`

从 Manjaro home 恢复干净配置。

### `fix-grub-nonested.sh` — 已使用

- 关闭 os-prober / EFI BootNext
- 添加 Manjaro 直启 / fallback / Windows 手动条目

### `fix-sddm-offline.sh` — 历史/已使用

早期修 SDDM 主题的脚本。它的备份后来被移到目录外；
当前版本已修正备份位置，但整体被 `prepare-arch-sddm.sh` 取代。

### `fix-cups-sddm-offline.sh` — 历史/已使用

修 cups `.default` + SDDM 主题。当前版本已修正备份位置。

### `remove-sddm-backups.sh` — 已使用

把 `/etc/sddm.conf.d` 里的 `.bak` 移到
`~/Documents/arch-migration/sddm-config-backups/`。

### `prepare-arch-sddm.sh` — 已使用

在 Manjaro chroot 进 `@arch`：

- 安装 Qt5 QML 模块
- stub `VirtualKeyboard.qml`
- 移走 `.bak`
- 设置 `Current=sugar-dark`
- `fc-cache`

历史坑：

- 最初包含 `qt5-virtualkeyboard`（Arch 不存在）
- 最初把备份写在 `sddm.conf.d` 里（会被 SDDM 读取）
- 现已修复

### `restore-sddm-sugar-dark.sh` — 已准备/已使用

在 Arch 里安装 Qt5 模块并设置 sugar-dark。备份位置已修正到
`/root/sddm-config-backups`。

### `restore-personalization.sh` — 已使用

应用壁纸、ArcDark、oxygen、Tela-dark、Breeze 光标。

---

## 4. 安装软件

### `install-arch-packages.sh` — 已使用

在 Arch 里：

- 启用 multilib
- `pacman -Syu`
- `base-devel` / `git` / `cups` / `cups-pdf` / `lm_sensors`
- 按 Arch 官方仓库重新校验 245 清单
- 启用服务
- `/etc/resolv.conf` → systemd-resolved

结果：0 失败，6 个不在官方仓库。

### `install-aur-packages.sh` — 已使用

- 添加 archlinuxcn
- 安装 keyring / yay
- 逐个安装 AUR 包
- 失败记录在 `install-aur.log`

### `migrate-network-bluetooth.sh` — 已使用

复制：

- `/etc/NetworkManager/system-connections`
- `/etc/NetworkManager/conf.d`
- `/var/lib/bluetooth`

### `migrate-personalization.sh` — 已使用

复制：

- `/etc/cups`
- SDDM 主题（sugar-dark 等）
- 设置 `Current=sugar-dark`

历史坑：cups `.default` 冲突。

### `migrate-terminal-fonts.sh` — 已使用

复制：

- `HackNerdFont*`
- `MapleMono-NF-CN-*`

并在 chroot 里 `fc-cache`。

---

## 5. 诊断

### `inventory-manjaro.sh` — 已使用

生成 `system-inventory.txt`：

- 已启用服务
- cron
- flatpak
- NM/蓝牙
- CUPS/Samba/SSH
- modprobe/udev/Xorg
- `/opt`、`/usr/local`
- 主题/字体
- AUR/native 包

### `collect-arch-diagnostics.sh` — 已使用

只读挂载 `@arch` / `@arch-home`，收集：

- SDDM 配置/journal
- Xorg 日志
- pacman 日志
- cups 冲突
- 内核/NVIDIA
- 子卷

生成 `arch-diagnostics.txt`。

### `collect-install-results.sh` — 已使用

把 Arch 里的安装日志复制回 Manjaro home 并打印摘要。

---

## 6. 未来/删除

### `remove-manjaro-final.sh` — 已准备，**未运行**

删除 Manjaro：

- Timeshift 快照
- `@cache` / `@log` / `@home` / `@`
- `/EFI/Manjaro`
- EFI `manjaro` 条目
- Arch GRUB 里的 Manjaro 条目

保留：

- `@arch` / `@arch-home`
- `/mnt/data`
- Windows

需要输入 `DELETE-MANJARO`。

### `setup-snapper.sh` — 已使用

安装/配置 Snapper：

- root / home 配置
- daily 7、weekly 1、monthly 3
- 开机 5 分钟后检查
- snap-pac pre/post
- number limit 20

---

## 7. 用户自带/未知脚本

### `apply-yay-github-proxy.sh` — 用户/未知

用于给 yay 配置 GitHub 代理。不是本次迁移核心脚本。

### `find-manjaro-proxy-script.sh` — 用户/未知

在 Manjaro 里查找代理修复脚本。不是本次迁移核心脚本。

### `manjaro-proxy-candidates/` — 数据

用户提供的代理候选/脚本目录。

---

## 8. 数据文件

```
scripts/arch-package-check.available.txt
scripts/arch-package-check.missing.txt
scripts/native.txt
pkglists/native.txt
pkglists/aur.txt
```

这些是包清单和检查结果，不是可执行脚本。

---

## 9. 脚本使用顺序（历史）

```
pre-backup.sh
  ↓
live-install.sh（Live）
  ↓
fix-arch.sh
  ↓
fix-bigscreen-config.sh
  ↓
fix-grub-nonested.sh
  ↓
migrate-network-bluetooth.sh
  ↓
migrate-personalization.sh
  ↓
sync-home-to-arch.sh
  ↓
prepare-arch-sddm.sh（Manjaro chroot）
  ↓
install-arch-packages.sh（Arch）
  ↓
install-aur-packages.sh（Arch）
  ↓
migrate-terminal-fonts.sh
  ↓
restore-personalization.sh
  ↓
backup-manjaro-from-arch.sh
  ↓
setup-snapper.sh
  ↓
[一周后] remove-manjaro-final.sh
```

## 10. 脚本的教训

- 脚本不是一次性写完的；每个修复都来自一个具体日志。
- 备份文件的位置和名字会影响程序行为（SDDM）。
- 跨系统脚本必须明确“在哪运行”：Live / Manjaro / Arch。
- 破坏性脚本必须要求确认短语，不要“回车即执行”。
