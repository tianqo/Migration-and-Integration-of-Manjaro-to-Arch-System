> 公开仓库不包含 ENVIRONMENT/reports/snapshots；下面目录树是私有工作目录的示意。

# 附录 C：文件树与完整性

## 1. 目录结构

```
/home/user/Documents/arch-migration/
├── README.md                    早期完整步骤
├── HANDOFF.md                   中途交接
├── LIVE-QUICKREF.txt            Live ASCII 速查
├── notebook/                    本笔记
│   ├── 00-INDEX.md
│   ├── GALILEO-NOTEBOOK.md
│   ├── 01-TIMELINE.md
│   ├── 02-ARCHITECTURE.md
│   ├── 03-BOOT-GRUB-SDDM.md
│   ├── 04-STORAGE-SUBVOLUMES.md
│   ├── 05-PACKAGES.md
│   ├── 06-SYSTEM-CONFIG.md
│   ├── 07-PERSONALIZATION.md
│   ├── 08-FAILURES-AND-FIXES.md
│   ├── 09-SCRIPTS-CATALOG.md
│   ├── 10-LOGS-AND-REPORTS.md
│   ├── 11-BACKUP-AND-RESTORE.md
│   ├── 12-SNAPPER.md
│   ├── 13-FINAL-STATE.md
│   ├── 14-NEXT-STEPS.md
│   ├── APPENDIX-A-UUIDS.md
│   ├── APPENDIX-B-COMMANDS.md
│   ├── APPENDIX-C-FILE-TREE.md
│   ├── APPENDIX-D-GLOSSARY.md
│   ├── ENVIRONMENT-2026-11-30.txt
│   ├── FILE-TREE.txt
│   ├── MANIFEST.sha256
│   └── reports/
├── scripts/                     31 个文件（含数据清单）
├── configs/                     配置模板/素材
├── pkglists/                    native/aur 清单
├── snapshots/                   EFI / dotfiles 备份
├── sddm-config-backups/         SDDM 主题配置备份
├── *.log / *.txt                原始日志和报告
└── manjaro-proxy-candidates/    用户提供的代理脚本候选
```

## 2. 大小（2026-11-30）

```
总计                1.9G
configs             844M
snapshots           1.0G
manjaro-proxy...    34M
scripts             148K
其余日志/笔记        ~10M
```

`configs` 大是因为包含主题/字体等素材；`snapshots` 里是 EFI 备份和
956M 的 dotfiles tar。

## 3. 文件数量

```
全部文件            1350
scripts 下          32 个条目（含 txt 数据）
notebook/reports    9 个报告副本
```

## 4. FILE-TREE.txt

生成方式：

```bash
cd ~/Documents/arch-migration
find . -type f -printf '%10s  %p\n' | sort -k2 > ../PUBLIC-FILE-TREE.txt
```

每行：

```
<字节数>  <相对路径>
```

用于回答“当时有哪些文件、各多大”。

## 5. MANIFEST.sha256

生成方式：

```bash
cd ~/Documents/arch-migration
find scripts configs pkglists notebook -type f -print0 \
  | xargs -0 sha256sum > ../MANIFEST.sha256
```

校验：

```bash
cd ~/Documents/arch-migration
sha256sum -c ../MANIFEST.sha256
```

说明：

- 清单在写完笔记后重新生成一次。
- 如果之后修改了脚本/笔记，校验会失败；这是正常的。
- 大文件（snapshots）不在清单里，避免每次全量哈希 1G。

## 6. 归档

`scripts/backup-arch-migration-folder.sh`：

```bash
sudo bash ~/Documents/arch-migration/scripts/backup-arch-migration-folder.sh
```

输出：

```
/mnt/data/arch-migration-folder-backup-YYYYMMDD-HHMMSS.tar.zst
/mnt/data/arch-migration-folder-backup-YYYYMMDD-HHMMSS.tar.zst.sha256
```

归档包含整个 `arch-migration`（含 EFI 备份、dotfiles、笔记）。

## 7. 恢复归档

```bash
mkdir -p /tmp/restore
tar -I zstd -xpf /mnt/data/arch-migration-folder-backup-<时间>.tar.zst \
  -C /tmp/restore
ls /tmp/restore/arch-migration
```

## 8. 为什么保留这么多原始文件

- 失败日志是下一次排查的证据；
- 旧脚本能解释“为什么后来改了”；
- 备份快照能证明当时的状态；
- 笔记不是替代原始文件，而是索引。

> 不要为了“整洁”删掉失败日志。它们是这次迁移的一半价值。
