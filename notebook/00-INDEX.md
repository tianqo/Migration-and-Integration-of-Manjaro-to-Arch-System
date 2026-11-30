# Manjaro → Arch 迁移笔记

> 一份实验记录，而不是一份“标准安装教程”。
>
> 记录时间：2026-11-30
> 机器：HP OMEN by HP Laptop 17-ck2xxx
> 状态：Arch 已可日常使用；Manjaro 保留一周作为回退；删除脚本已准备好但**尚未执行**。

## 一句话总结

在保留 Windows 和 Manjaro 的前提下，用 btrfs 子卷 `@arch` / `@arch-home`
建了一套 Arch，保留 Manjaro 的 `@` / `@home` 不动，用独立 EFI 入口和 GRUB
共存。最终 Arch 以 Wayland + Plasma 6.8 + NVIDIA 620 正常运行，Manjaro
仍可启动；数据、软件、系统绑定和个性化已迁移，剩余 LCEDA / DaVinci
按用户要求手动安装。

## 先读哪一篇

| 想了解 | 读 |
|---|---|
| 整个故事、失败与判断 | [GALILEO-NOTEBOOK.md](GALILEO-NOTEBOOK.md) |
| 按时间发生的事 | [01-TIMELINE.md](01-TIMELINE.md) |
| 磁盘、子卷、启动链 | [02-ARCHITECTURE.md](02-ARCHITECTURE.md) |
| GRUB / EFI / SDDM | [03-BOOT-GRUB-SDDM.md](03-BOOT-GRUB-SDDM.md) |
| btrfs 子卷与删除计划 | [04-STORAGE-SUBVOLUMES.md](04-STORAGE-SUBVOLUMES.md) |
| 软件包迁移 | [05-PACKAGES.md](05-PACKAGES.md) |
| 系统配置 | [06-SYSTEM-CONFIG.md](06-SYSTEM-CONFIG.md) |
| 壁纸、图标、终端、SDDM 主题 | [07-PERSONALIZATION.md](07-PERSONALIZATION.md) |
| 所有踩过的坑 | [08-FAILURES-AND-FIXES.md](08-FAILURES-AND-FIXES.md) |
| 所有脚本的用途和状态 | [09-SCRIPTS-CATALOG.md](09-SCRIPTS-CATALOG.md) |
| 日志和报告索引 | [10-LOGS-AND-REPORTS.md](10-LOGS-AND-REPORTS.md) |
| 备份与恢复 | [11-BACKUP-AND-RESTORE.md](11-BACKUP-AND-RESTORE.md) |
| Snapper 自动快照 | [12-SNAPPER.md](12-SNAPPER.md) |
| 最终验收状态 | [13-FINAL-STATE.md](13-FINAL-STATE.md) |
| 接下来做什么 | [14-NEXT-STEPS.md](14-NEXT-STEPS.md) |
| 开源发布与脱敏 | [../PUBLISHING.md](../PUBLISHING.md) |
| UUID / 命令 / 文件树 / 术语 | [APPENDIX-A-UUIDS.md](APPENDIX-A-UUIDS.md), [APPENDIX-B-COMMANDS.md](APPENDIX-B-COMMANDS.md), [APPENDIX-C-FILE-TREE.md](APPENDIX-C-FILE-TREE.md), [APPENDIX-D-GLOSSARY.md](APPENDIX-D-GLOSSARY.md) |

## 关键事实

```
系统盘    /dev/nvme0n1 (Arch 命名)
  p1      ESP vfat        UUID <ESP-UUID>
  p2      btrfs           UUID <BTRFS-UUID>
  p3      swap            UUID <SWAP-UUID>

数据盘    /dev/nvme1n1 (Arch 命名)
  p1      btrfs /mnt/data UUID <DATA-UUID>
  p3/p4   Windows NTFS    (不动)

Arch 根   @arch
Arch home @arch-home
Manjaro   @, @home, @cache, @log
默认子卷  ID 5 (FS_TREE)
```

**注意**：Manjaro 和 Arch 对两块 NVMe 的命名是反的。所有脚本按 UUID
找设备，不按 `/dev/nvmeXnY`。

> 注意：下面是私有工作目录的示意；公开仓库不包含 snapshots/logs/reports/configs。

## 目录地图

```
arch-migration/
├── README.md                    早期完整步骤（部分已被本笔记取代）
├── HANDOFF.md                   中途交接说明
├── LIVE-QUICKREF.txt            Live 环境 ASCII 速查
├── notebook/                    本笔记
├── scripts/                     所有脚本（31 个）
├── configs/                     配置模板与备份素材
├── pkglists/                    Manjaro 包清单
├── snapshots/                   EFI 备份、dotfiles 备份
├── *.log / *.txt                原始日志和报告
└── sddm-config-backups/         SDDM 主题配置的备份
```

## 证据完整性

- `../PUBLIC-FILE-TREE.txt`：文件夹内全部文件的路径和大小。
- `../MANIFEST.sha256`：脚本、配置、包清单、笔记的 SHA256。
- 原始报告未包含在公开仓库。
- 环境快照未包含在公开仓库。

校验：

```bash
cd arch-migration-public
sha256sum -c MANIFEST.sha256
```

## 给未来读者的话

这份记录保留了很多“错误现场”，因为错误本身就是证据。不要只看最终脚本；
先读 `GALILEO-NOTEBOOK.md` 和 `08-FAILURES-AND-FIXES.md`，理解为什么会有
这些奇怪的备份文件名、为什么 SDDM 配置目录里不能放 `.bak`、为什么
`@arch-home` 不能随便重做快照。

> 最重要的一条：**在确认 Arch 稳定之前，不要删除 Manjaro。**
> 删除脚本 `scripts/remove-manjaro-final.sh` 已经准备好，但它会真的删掉
> `@` / `@home` / Timeshift 快照。运行前先读 `04-STORAGE-SUBVOLUMES.md`
> 和 `11-BACKUP-AND-RESTORE.md`。
