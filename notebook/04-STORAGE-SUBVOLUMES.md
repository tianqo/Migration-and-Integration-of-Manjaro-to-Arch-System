# 存储：btrfs 子卷、快照与删除计划

## 1. 总览

所有系统数据在 `/dev/nvme0n1p2`（Arch 命名）上的同一个 btrfs 文件系统里。
Manjaro 和 Arch 各自是独立子卷，共享同一个文件系统空间。

```
top-level (ID 5)  /
├── @                 Manjaro 根
├── @home             Manjaro home
├── @cache            Manjaro /var/cache
├── @log              Manjaro /var/log
├── @arch             Arch 根
├── @arch-home        Arch home（@home 的 CoW 快照 + 后续 rsync 修改）
├── @arch/var/lib/portables
├── @arch/var/lib/machines
└── timeshift-btrfs/snapshots/.../@
```

`/mnt/data` 是另一块盘 `/dev/nvme1n1p1` 的独立 btrfs，不参与这套子卷。

## 2. 子卷用途

| 子卷 | 用途 | 删除 Manjaro 时 |
|---|---|---|
| `@` | Manjaro 根 | 删除 |
| `@home` | Manjaro home | 删除 |
| `@cache` | Manjaro `/var/cache` | 删除 |
| `@log` | Manjaro `/var/log` | 删除 |
| `@arch` | Arch 根 | **保留** |
| `@arch-home` | Arch home | **保留** |
| `timeshift-btrfs/...` | Manjaro Timeshift | 删除 |
| `.snapshots`（在 @arch/@arch-home 内） | Arch Snapper | 保留 |

## 3. CoW 与空间

`@arch-home` 最初是 `@home` 的 CoW 快照：

```bash
btrfs subvolume snapshot /mnt/btrfs/@home /mnt/btrfs/@arch-home
```

这意味着：

- 未修改的文件共享同一批数据块；
- 修改文件时，btrfs 才复制对应块；
- 删除 `@home` 不会删除 `@arch-home` 仍在引用的数据。

这也是为什么 `sync-home-to-arch.sh` 的 dry-run 显示：

```
Total file size: 510 GB
Total transferred file size: 204 MB
```

500G 视频没有重新复制，只传了 11:32 之后新增/修改的文件。

## 4. 默认子卷

```
ID 5 (FS_TREE)
```

默认是 btrfs 顶层，不是 `@`，所以删除 `@` 不会让默认子卷失效。
**不需要**执行 `btrfs subvolume set-default`。

如果未来有人把默认子卷改成了 `@`，再删 `@`，不带 `subvol=` 的挂载
会出问题。当前状态是安全的。

## 5. Timeshift 快照

Manjaro 的 Timeshift 使用 BTRFS 模式，快照在：

```
timeshift-btrfs/snapshots/<时间>/@
```

特点：

- 只有 `@`，没有 `@home`
- 是 Manjaro 根的回滚点，不是用户数据备份
- 最后三个 `2026-11-30_13-46-44`、`14-00-01`、`14-06-46`
  是迁移过程中自动生成的
- Arch 里没有安装 Timeshift；这些快照是 Manjaro 遗留
- 删除 Manjaro 子卷时会一起删除

## 6. Snapper 快照

Arch 使用 Snapper：

```
@arch/.snapshots/...
@arch-home/.snapshots/...
```

详见 `12-SNAPPER.md`。这些是 Arch 自己的 CoW 快照，删除 Manjaro
不会影响。

## 7. 删除 Manjaro 的正确方式

**绝对不要格式化整个 btrfs 分区。** 那会同时删除 Arch。

正确方式：只删除子卷。

脚本：`scripts/remove-manjaro-final.sh`

它做的事：

1. 挂载 top-level `subvolid=5` 到 `/mnt/btrfs-cleanup`
2. 列出所有子卷并要求输入 `DELETE-MANJARO`
3. 删除 `timeshift-btrfs/snapshots/*/@`
4. 删除 `@cache`、`@log`、`@home`、`@`
5. 保留 `@arch`、`@arch-home`
6. 卸载 top-level
7. 删除 `/EFI/Manjaro`
8. 删除 EFI 启动项 `manjaro`
9. 改写 Arch GRUB，只保留 Windows
10. `grub-mkconfig`

它不会：

- 删除 `/mnt/data`
- 删除 Windows 分区
- 删除 `/EFI/ARCH`
- 删除 `/EFI/Microsoft`
- 删除 `@arch` / `@arch-home`

## 8. 删除前检查清单

- [ ] `/mnt/data/arch-migration/manjaro-final-backup-*` 存在
- [ ] `manjaro-etc-root.tar.zst` 非空
- [ ] `manjaro-home-config-local.tar.zst` 非空
- [ ] 文档、图片、视频、工程文件已在 Arch 或 `/mnt/data`
- [ ] LCEDA / DaVinci 已手动安装并验证
- [ ] Timeshift 快照可以放弃
- [ ] 默认子卷是 `ID 5 (FS_TREE)`
- [ ] Arch 能正常启动、Windows 能正常启动
- [ ] 至少使用 Arch 一周

## 9. 手动删除命令（如果不用脚本）

```bash
sudo mount -o subvolid=5 \
  /dev/disk/by-uuid/<BTRFS-UUID> /mnt/btrfs

# 快照
sudo btrfs subvolume list /mnt/btrfs | awk '$NF ~ /^timeshift-btrfs\/snapshots\// {print $NF}'
# 逐个删除
sudo btrfs subvolume delete /mnt/btrfs/timeshift-btrfs/snapshots/.../@

# Manjaro
sudo btrfs subvolume delete /mnt/btrfs/@cache
sudo btrfs subvolume delete /mnt/btrfs/@log
sudo btrfs subvolume delete /mnt/btrfs/@home
sudo btrfs subvolume delete /mnt/btrfs/@

sudo umount /mnt/btrfs
```

再清理 EFI/GRUB。

## 10. 空间观察

删除 Manjaro 后：

- `@` / `@home` 的块会被释放，但 `@arch-home` 仍引用的块不会立即释放；
- 随着 Arch 修改/删除文件，CoW 会逐步释放旧块；
- `btrfs filesystem usage /` 可以看到实际占用；
- Snapper 快照也会占用空间，受 retention 限制。

## 11. 教训

- **子卷不是分区。** 删除子卷不等于格式化。
- **CoW 快照不是备份。** 如果整个盘坏了，快照也一起坏。
- **默认子卷要确认。** 这次是 `FS_TREE`，所以安全。
- **Timeshift 的自定义子卷名兼容性差。** Arch 用 Snapper 更稳。
