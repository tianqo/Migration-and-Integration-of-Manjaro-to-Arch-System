# 接下来做什么

## 1. 一周观察期（建议）

至少一周，把 Arch 当主系统用，Manjaro 只当回退。

每天/隔天检查：

- [ ] 开机 → SDDM sugar-dark → Plasma 正常
- [ ] Wi-Fi / VPN 自动连接
- [ ] 蓝牙鼠标/耳机
- [ ] 声音输出/输入
- [ ] fcitx5 中文输入
- [ ] 休眠/唤醒
- [ ] `pacman -Syu` 一次（观察 snap-pac 是否创建 pre/post）
- [ ] Steam / 微信 / WPS / QQ / 浏览器
- [ ] `/mnt/data` 读写
- [ ] Windows 启动
- [ ] `systemctl --failed`
- [ ] `nvidia-smi`

## 2. 手动安装

### LCEDA（立创 EDA）

用户自行安装。安装后：

- 打开 `~/Documents/LCEDA-Pro` 工程
- 检查库、授权、字体

### DaVinci Resolve

用户自行安装。安装后：

- 打开 `~/davinci-resolve` 工程
- 检查 GPU/CUDA、音频、授权
- 检查 `~/.local/share/DaVinciResolve` 配置

### lib32-libpng12

按需：

```bash
yay -S --needed lib32-libpng12
```

### Ventoy

如果需要 GUI：

```bash
sudo pacman -S --needed ventoy
```

## 3. 美化（以后）

### GRUB

Manjaro 主题备份：

```
/mnt/data/arch-migration/manjaro-final-backup-20261130-155234/grub-themes/
```

可以复制到：

```
/usr/share/grub/themes/
```

然后在 `/etc/default/grub` 设置：

```
GRUB_THEME="/usr/share/grub/themes/manjaro/theme.txt"
```

再：

```bash
sudo grub-mkconfig -o /boot/grub/grub.cfg
```

**注意**：删除 Manjaro 后，Arch GRUB 的 `11_manual_entries` 只保留 Windows。
美化时不要重新引入 Manjaro 条目。

### Plymouth

Manjaro 主题备份在：

```
/mnt/data/arch-migration/manjaro-final-backup-20261130-155234/plymouth-themes/
```

如果要用：

```bash
sudo pacman -S --needed plymouth
sudo cp -a .../plymouth-themes/* /usr/share/plymouth/themes/
sudo plymouth-set-default-theme -R <theme>
```

并在 GRUB 内核参数加 `splash`。这次迁移刻意没有启用 Plymouth，
所以现在是纯文本启动。

## 4. 删除 Manjaro

一周后，如果一切正常：

1. 再跑一次备份（可选，确保最新）：

```bash
sudo bash ~/Documents/arch-migration/scripts/backup-manjaro-from-arch.sh
```

2. 运行：

```bash
sudo bash ~/Documents/arch-migration/scripts/remove-manjaro-final.sh
```

3. 输入：

```
DELETE-MANJARO
```

4. 重启，验证：

- Arch 正常
- Windows 正常
- GRUB 没有 Manjaro
- `efibootmgr` 没有 manjaro
- `btrfs subvolume list /` 没有 `@` / `@home` / `@cache` / `@log`

5. 保留备份至少一个月。

## 5. 维护

### Snapper

```bash
sudo snapper -c root list
sudo snapper -c home list
sudo systemctl list-timers | grep snapper
```

### 更新前

```bash
sudo snapper -c root create --description "before-update" --userdata important=yes
sudo snapper -c home create --description "before-update" --userdata important=yes
sudo pacman -Syu
```

`snap-pac` 也会自动做 pre/post。

### 空间

```bash
df -h /
sudo btrfs filesystem usage /
sudo snapper -c root list
```

### 备份

- 定期把 `/mnt/data/arch-migration` 和重要文档复制到移动硬盘
- 不要把唯一备份放在同一台机器

## 6. 回退

- **Manjaro 未删**：固件菜单选 `manjaro`，或 Arch GRUB 选 `Manjaro Linux`
- **Manjaro 已删**：
  - 从 Manjaro 最终备份恢复文件
  - 从 Snapper 回滚 Arch
  - 从 EFI 备份恢复启动项
  - Windows 不受影响

## 7. 最后

这次迁移的真正成果不是“Arch 装好了”，而是：

- 一套可重复的脚本
- 一份能解释每个决定的笔记
- 一套能回退的备份
- 一个知道“哪里会坏”的人

> 以后如果再迁移一次，希望这份笔记能让你少走一半的弯路。
