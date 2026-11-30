# 时间线

时区：Asia/Shanghai（CST, +0800）。部分安装日志用 UTC，已尽量换算成
本地时间；以原始日志为准。

| 时间 | 阶段 | 动作 | 结果 |
|---|---|---|---|
| 11:32 | Manjaro 备份 | `pre-backup.sh`、EFI 备份、Konsave、dotfiles tar、包清单 | 备份完成，`native.txt` 293、`aur.txt` 30 |
| 12:03 | 第一次 Live | `live-install.sh` 创建 `@arch` / `@arch-home` | `umount: /mnt/btrfs: target is busy`，line 67 |
| 13:04 | 第二次 Live | 加国内镜像前，pacstrap 下载 | 太慢，手动中断；provider 提示很多 |
| 13:04 | 脚本修正 | 加镜像、`ParallelDownloads=10`、显式 provider、`--noconfirm` | 但埋下 `pacstrap` 选项错误 |
| 13:13 | 第三次 Live | 修正 `pacstrap -K` | 安装成功，`DONE` |
| 13:13 | GRUB | `grub-install --bootloader-id=ARCH` | `/EFI/ARCH`，Windows 条目生成 |
| 13:32 | 第一次 Arch 启动 | 选择 Arch | 进入 Plasma Bigscreen，像 Windows 8；中文乱码 |
| 13:54 | 重新启动 | 尝试修正 | SDDM 加载 `sugar-dark` 失败，greeter exit 127 |
| 14:08 | 启动 | sugar-dark 主题已复制 | Qt5 greeter exit 127 |
| 14:19 | 启动 | 仍加载 sugar-dark | Qt5 greeter exit 127 |
| 14:26 | 诊断 | `collect-arch-diagnostics.sh` | 生成 116K 报告；发现 cups `.default` 冲突、SDDM 主题问题 |
| 14:29 | 修复 | 内置主题 + 清理 cups `.default` | 可登录；cups 可安装 |
| 15:00 | 修复 | Bigscreen 配置清理 | `plasmashellrc` 恢复为 `org.kde.plasma.desktop` |
| 15:13 | 软件 | `install-arch-packages.sh` | 官方包完成，0 失败；6 个不在官方仓库 |
| 15:13 | AUR | `install-aur-packages.sh` | 大部分成功；LCEDA/DaVinci 预期失败 |
| 15:21 | SDDM | 安装 Qt5 QML 模块 + 移走 `.bak` | sugar-dark 配置生效 |
| 15:22 | 登录 | sugar-dark + Plasma | 正常 |
| 15:27 | 验收 | `verify-arch.txt` | Wayland、NVIDIA、网络、蓝牙、音频、Syncthing、0 failed |
| 15:39 | 备份脚本 | `backup-manjaro-from-arch.sh` 创建 | 只读挂载 Manjaro 备份 |
| 15:52 | Manjaro 备份 | 备份 `/etc`、`/root`、`~/.config`、`~/.local`、主题 | 1.1G，`manjaro-final-backup-20261130-155234` |
| 15:53 | Snapper | `setup-snapper.sh` | 初始快照、timeline/cleanup timer、snap-pac |
| 16:00 | 记录 | 环境快照、文件树、校验和 | `（环境快照未公开）` 等 |
| 之后一周 | 观察期 | 继续用 Arch，保留 Manjaro | 未删除 Manjaro |
| 一周后 | 计划 | `remove-manjaro-final.sh` | 已准备好，**未执行** |

## 关键时刻的日志位置

```
12:03 / 13:13  live-install.log
13:13          live-install-summary.txt
13:32–14:19    sddm-journal.txt、arch-diagnostics.txt
14:29          fix-arch-report.txt、fix-cups-sddm-report.txt
15:13          install-packages.log、install-packages-not-in-repos.txt
15:13          install-aur.log
15:27          /mnt/data/verify-arch.txt
15:52          /mnt/data/arch-migration/manjaro-final-backup-20261130-155234/
15:53          snapper list（见 12-SNAPPER.md）
```

## 时间线的教训

- 第一次失败（busy）和第二次失败（网络/provider）都不是“系统问题”，
  是脚本工程问题。
- 真正危险的是第三次之后：系统能启动了，但默认会话、字体、输入法、
  SDDM 主题、cups、DNS 都有隐藏问题。**“能开机”不等于“迁移完成”。**
- 14:26 的诊断报告是转折点：有了 journal 和 pacman 日志，问题从“玄学”
  变成可定位的配置错误。
