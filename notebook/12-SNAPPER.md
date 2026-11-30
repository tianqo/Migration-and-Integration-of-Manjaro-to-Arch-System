# Snapper 自动快照

## 1. 为什么不用 Timeshift

Timeshift 的 BTRFS 模式默认假设系统子卷叫 `@`，home 叫 `@home`。
Arch 这边是 `@arch` / `@arch-home`，Timeshift 不能可靠识别。

所以 Arch 使用 **Snapper**：

- 不依赖子卷名字
- 直接对 `/` 和 `/home` 所在的子卷做快照
- 支持 timeline、number 清理
- `snap-pac` 可以在 pacman 事务前后自动快照

## 2. 配置

脚本：

```bash
sudo bash ~/Documents/arch-migration/scripts/setup-snapper.sh
```

它安装：

```
snapper
snap-pac
```

创建配置：

```
/etc/snapper/configs/root
/etc/snapper/configs/home
```

对应的 `.snapshots` 子卷：

```
@arch/.snapshots
@arch-home/.snapshots
```

## 3. 策略

| 类型 | 触发 | 保留 |
|---|---|---|
| daily | 开机后 5 分钟检查；每天最多一个 | 7 |
| weekly | timeline | 1 |
| monthly | timeline | 3 |
| pacman pre/post | `snap-pac` | number limit 20 |
| 手动 | `snapper create` | number limit 20 |

配置值：

```
TIMELINE_CREATE=yes
TIMELINE_CLEANUP=yes
TIMELINE_LIMIT_HOURLY=0
TIMELINE_LIMIT_DAILY=7
TIMELINE_LIMIT_WEEKLY=1
TIMELINE_LIMIT_MONTHLY=3
TIMELINE_LIMIT_YEARLY=0
NUMBER_CLEANUP=yes
NUMBER_LIMIT=20
```

`snapper-timeline.timer` 默认每小时跑一次；脚本额外加了：

```
[Timer]
OnBootSec=5min
```

这样开机 5 分钟后会检查一次，满足“每天开机备份一次”。

## 4. 初始快照

`setup-snapper.sh` 创建：

```
root: initial-arch          (number, important=yes)
home: initial-arch-home     (number, important=yes)
timeline: 自动生成
```

`important=yes` 会尽量避免被清理。

## 5. 常用命令

```bash
# 列表
sudo snapper -c root list
sudo snapper -c home list

# 手动创建
sudo snapper -c root create --description "before-update"
sudo snapper -c home create --description "before-update"

# 查看配置
sudo snapper -c root get-config

# 修改配置
sudo snapper -c root set-config TIMELINE_LIMIT_DAILY=7

# 比较
sudo snapper -c root status 1..0
sudo snapper -c root diff 1..0

# 回滚单个文件
sudo snapper -c root undochange 1..0 /etc/some/file

# 删除快照
sudo snapper -c root delete <number>
```

## 6. 定时器

```bash
systemctl list-timers --all | grep snapper
```

应该看到：

```
snapper-timeline.timer
snapper-cleanup.timer
```

手动触发：

```bash
sudo systemctl start snapper-timeline.service
sudo systemctl start snapper-cleanup.service
```

## 7. snap-pac

`snap-pac` 是 pacman hook。每次 `pacman -S` / `-Syu` / `-R`：

- 事务前创建 `pre`
- 事务后创建 `post`

用 number 清理，受 `NUMBER_LIMIT=20` 限制。

这满足“滚动更新备份一次”。

## 8. 完整回滚

Snapper 的完整回滚不是“点一下按钮”：

- 需要从 Live 或另一个系统启动
- 需要理解子卷布局
- 可能需要 `snapper rollback` + `grub-mkconfig`

**不要在没有阅读文档的情况下执行完整回滚。**

日常更安全的是：

- `snapper status` / `diff` 查看
- `snapper undochange` 回滚单个文件
- 从备份恢复整个目录

## 9. 空间

Snapper 快照是 CoW：

- 未修改文件不占额外空间
- 修改文件时复制块
- 受 retention 限制

查看：

```bash
sudo btrfs filesystem usage /
sudo snapper -c root list
sudo snapper -c home list
```

如果空间紧张：

```bash
sudo snapper -c root delete <old-number>
sudo snapper -c home delete <old-number>
```

## 10. 与 Manjaro 删除的关系

Snapper 快照在 `@arch` / `@arch-home` 内部。删除 Manjaro 的
`@` / `@home` / Timeshift 快照不会影响 Snapper。

删除 Manjaro 后，Snapper 仍然工作。

## 11. 注意

- Snapper 快照不是异地备份。
- 硬盘损坏时，快照和系统一起坏。
- 重要数据仍然要复制到 `/mnt/data` 或移动硬盘。
- `.snapshots` 是子卷，不要用 `rm -rf` 删除。
