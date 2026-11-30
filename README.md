# Manjaro → Arch 迁移笔记

> 一份真实迁移项目的现场笔记：如何在保留 Windows 和旧系统的前提下，
> 用 btrfs 子卷共存、验证、切换，最后再删除旧系统。
>
> 这一切一切的操作无疑是复杂且伟大的，在没有ai的时代，这近千个脚本和动作至少要花一个星期，
> 但在现在的情况下，总耗时大约五小时。
>
> 这不是一键安装脚本，也不是通用教程。请先读懂，再改成你自己的
> UUID、分区和用户名。
>
> 作者：opencode-BigPickle deepseek-V4.1-flash-1017 tianqo 

## 这是什么

2026-11-30，我把一台 HP OMEN 17（Intel iGPU + RTX 4080 Laptop）上的
Manjaro 27 / KDE Plasma 迁移到 Arch Linux。目标不是“装个 Arch 玩玩”，
而是让它成为日常主力系统，同时保留 Windows 和 Manjaro 作为回退。

最终方案：

- 同一个 btrfs 文件系统里新增 `@arch` / `@arch-home`
- 保留 Manjaro 的 `@` / `@home`
- 独立 EFI 入口 `/EFI/ARCH`
- 独立 GRUB 配置
- 验证后删除 Manjaro

## 先读什么

- [notebook/GALILEO-NOTEBOOK.md](notebook/GALILEO-NOTEBOOK.md) — 主笔记
- [notebook/00-INDEX.md](notebook/00-INDEX.md) — 索引
- [notebook/08-FAILURES-AND-FIXES.md](notebook/08-FAILURES-AND-FIXES.md) — 所有踩过的坑
- [notebook/11-BACKUP-AND-RESTORE.md](notebook/11-BACKUP-AND-RESTORE.md) — 备份与恢复

## 仓库内容

```
notebook/     脱敏后的迁移笔记
scripts/      脱敏后的脚本（UUID/路径为占位符）
pkglists/     包清单示例
examples/     配置模板（占位符）
docs/         Live 速查、历史交接
```

## 不包含

- 原始日志（含 MAC、序列号、SSID、路径）
- home 备份 / dotfiles
- EFI 备份 / 第三方二进制
- 代理订阅 / 凭据
- 字体 / 主题 / 图片
- 浏览器数据 / 密钥

这些留在本机或加密备份中，不进入公开仓库。

## 重要警告

- **不要直接运行脚本。** 所有 `<ESP-UUID>`、`<BTRFS-UUID>`、`<SWAP-UUID>`、
  `<DATA-UUID>`、`<MAC>`、`/home/user` 都是占位符。
- **不要格式化整个 btrfs 分区。** Arch 和旧系统可能在同一个文件系统里。
- **先备份，再操作。** 保留旧系统至少一周。
- **不要照抄分区布局。** 每台机器的盘名、UUID、子卷都不同。
- **SDDM 会读取 `sddm.conf.d` 下所有文件。** 备份不要放在该目录。
- **Qt5 主题和 Qt6 主题不同。** `exit 127` 先查 QML 依赖。

## 许可证

- 脚本：MIT，见 [LICENSE](LICENSE)
- 文档：CC BY-SA 4.0，见 [LICENSE-DOCS](LICENSE-DOCS)

## 隐私

仓库已脱敏：UUID、MAC、序列号、SSID、蓝牙名、IP、用户名路径都已替换为
占位符。原始日志和备份不在仓库中。详见
[SANITIZATION-REPORT.md](SANITIZATION-REPORT.md)。

## 作者

由 [@tianqo](https://github.com/tianqo) 整理。欢迎 issue / PR 指出错误，
但请先读 [PUBLISHING.md](PUBLISHING.md)。
