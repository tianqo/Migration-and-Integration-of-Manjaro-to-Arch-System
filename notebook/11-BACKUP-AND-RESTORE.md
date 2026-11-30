# 备份与恢复

## 1. 备份清单

| 备份 | 位置 | 大小 | 内容 |
|---|---|---:|---|
| EFI 备份 | `snapshots/EFI-backup-20261130-113255/` | 小 | Manjaro / Microsoft / HP / boot |
| dotfiles | `snapshots/home-dotfiles-20261130-113255.tar.gz` | 956M | `.config`、`.local/share/fonts` 等 |
| Konsave | `~/.config/konsave/profiles/arch-migration-20261130-113255` | 小 | KDE 个性化 |
| Manjaro 最终备份 | `/mnt/data/arch-migration/manjaro-final-backup-20261130-155234/` | 1.1G | `/etc`、`/root`、`~/.config`、`~/.local`、主题 |
| arch-migration 原始归档 | `/mnt/data/arch-migration-raw-backup-20261130-160801.tar.zst` | 1.5G | 不含 notebook 的原始工作环境 |
| arch-migration 完整归档 | `/mnt/data/arch-migration-folder-backup-20261130-160807.tar.zst` | 1.5G | 整个笔记/脚本目录（生成时尚未含 15-OPEN-SOURCE.md） |

生成归档：

```bash
sudo bash ~/Documents/arch-migration/scripts/backup-arch-migration-folder.sh
```

它会生成 `.tar.zst` 和 `.sha256`，并把权限交给 user。
归档包含整个 `arch-migration`（含 EFI 备份、dotfiles、原始日志和本笔记）。

> 2026-11-30 16:08 的完整归档是在补写 `15-OPEN-SOURCE.md` 之前生成的。
> 定稿后建议再跑一次完整归档，让归档包含最终版笔记。
| Snapper | `@arch/.snapshots`、`@arch-home/.snapshots` | CoW | Arch 每日/更新快照 |
| Timeshift | `timeshift-btrfs/snapshots/...` | CoW | Manjaro 快照（将删除） |

## 2. Manjaro 最终备份内容

目录：

```
/mnt/data/arch-migration/manjaro-final-backup-20261130-155234/
├── manjaro-etc-root.tar.zst          16M
├── manjaro-home-config-local.tar.zst 1.1G
├── grub-themes/
├── plymouth-themes/
├── sddm-themes/
└── summary.txt
```

`manjaro-etc-root.tar.zst`：

- `/etc`
- `/root`
- `/var/lib/bluetooth`
- `/var/spool/cron`

`manjaro-home-config-local.tar.zst`：

- `~/.config`
- `~/.local`
- 排除：`.cache`、Steam、BeamNG、Trash、baloo、pnpm、NuGet

不包含：

- `~/Documents`、`~/Pictures`、`~/Videos`、`~/Downloads`
- `~/davinci-resolve`
- `/opt`
- Timeshift 快照

这些由用户自己的文档备份和 Arch home 承担。

## 3. 恢复单个文件

```bash
cd /mnt/data/arch-migration/manjaro-final-backup-20261130-155234

# 列出内容
tar -I zstd -tf manjaro-home-config-local.tar.zst | grep '\.config/kdeglobals'

# 解压到临时目录
mkdir -p /tmp/restore
tar -I zstd -xpf manjaro-home-config-local.tar.zst -C /tmp/restore

# 或只取一个文件
tar -I zstd -xpf manjaro-home-config-local.tar.zst -C /tmp/restore \
  .config/kdeglobals
```

`/etc`：

```bash
tar -I zstd -xpf manjaro-etc-root.tar.zst -C /tmp/restore etc
```

## 4. 恢复 EFI

EFI 备份在：

```
snapshots/EFI-backup-20261130-113255/
```

如果 EFI 被误删：

```bash
sudo mount /dev/nvme0n1p1 /boot/efi
sudo cp -a snapshots/EFI-backup-20261130-113255/. /boot/efi/
sudo umount /boot/efi
```

**注意**：这会覆盖同名文件。先确认备份内容。

## 5. 恢复 Manjaro（删除前）

只要 `@` / `@home` 还在：

1. 固件启动菜单选 `manjaro`
2. 或 Arch GRUB 选 `Manjaro Linux`（直启）
3. 或 Arch GRUB 选 `Manjaro GRUB (fallback)`

删除 Manjaro 后就回不去了；只能从备份恢复文件，不能恢复完整系统。

## 6. 恢复 Arch（Snapper）

### 查看快照

```bash
sudo snapper -c root list
sudo snapper -c home list
```

### 比较差异

```bash
sudo snapper -c root status 1..0
sudo snapper -c root diff 1..0
```

### 回滚单个文件

```bash
sudo snapper -c root undochange 1..0 /etc/some/file
```

### 完整回滚

完整回滚需要从 Live 环境或另一个系统操作：

```bash
# 示例，不要直接照抄
sudo snapper -c root rollback <snapshot-number>
```

具体命令取决于 Snapper 版本和子卷布局；先读 `snapper(8)` 和
`snapper-rollback`。

## 7. 恢复 Windows

Windows 分区从未修改。启动项：

```
Boot0001* Windows Boot Manager
/EFI/Microsoft/Boot/bootmgfw.efi
```

如果 GRUB 里的 Windows 条目丢失，手动加入：

```
menuentry 'Windows Boot Manager' {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root <ESP-UUID>
    chainloader /EFI/Microsoft/Boot/bootmgfw.efi
}
```

## 8. 恢复 arch-migration 归档

```bash
mkdir -p /tmp/restore
tar -I zstd -xpf /mnt/data/arch-migration-folder-backup-<时间>.tar.zst \
  -C /tmp/restore
ls /tmp/restore/arch-migration
```

校验：

```bash
sha256sum -c /mnt/data/arch-migration-folder-backup-<时间>.tar.zst.sha256
```

## 9. 备份策略建议

- **3-2-1**：至少 2 份本地、1 份异地。
- `/mnt/data` 和系统盘在同一台机器，不是异地备份。
- 重要文档/照片/工程建议再复制到移动硬盘或云盘。
- Snapper 只防“误删/坏更新”，不防硬盘损坏。
- 每次大更新前可以手动：

```bash
sudo snapper -c root create --description "before-update" --userdata important=yes
sudo snapper -c home create --description "before-update" --userdata important=yes
```

## 10. 不要做的事

- 不要格式化整个 btrfs 分区。
- 不要在 Arch 运行时删除 `@arch` / `@arch-home`。
- 不要把 `/etc/sddm.conf.d` 的备份放回该目录。
- 不要在没有备份时运行 `remove-manjaro-final.sh`。
