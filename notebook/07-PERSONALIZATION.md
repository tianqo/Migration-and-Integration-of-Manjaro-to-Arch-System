# 个性化配置

## 1. 桌面外观

Manjaro 的 KDE 配置通过 home 同步到 Arch。

| 项目 | 值 | 位置 |
|---|---|---|
| 壁纸 | `~/Pictures/waves.png` | `plasma-org.kde.plasma.desktop-appletsrc` |
| 配色 | `ArcDark` | `~/.local/share/color-schemes/ArcDark.colors` |
| Plasma 风格 | `oxygen` | 系统包 |
| 图标 | `Tela-dark` | `~/.local/share/icons/Tela-dark` |
| 光标 | `breeze_cursors` | 系统包 |
| 窗口装饰 | `Utterly-Round-Dark-Solid` 等 | `~/.local/share/aurorae/themes` |
| Look-and-feel | `default` | `~/.config/kdeglobals` |
| 字体 | `HarmonyOS Sans`（缺失，回退） | `~/.config/kdeglobals` |

### 恢复命令

```bash
plasma-apply-wallpaperimage /home/user/Pictures/waves.png
plasma-apply-colorscheme ArcDark
plasma-apply-desktoptheme oxygen
kwriteconfig6 --file kdeglobals --group Icons --key Theme Tela-dark
kbuildsycoca6
plasma-apply-cursortheme breeze_cursors
```

图标/风格如果没立刻变化，注销再登录。

## 2. 终端

### Konsole

配置：

```
~/.config/konsolerc
~/.local/share/konsole/
  配置方案 1.profile
  zsh.profile
  *.colorscheme
```

字体：

```
Hack Nerd Font Mono
```

来自 `ttf-hack-nerd`（AUR/Manjaro 包）。Arch 没有官方包，直接复制字体文件。

### Kitty

配置：

```
~/.config/kitty/kitty.conf
```

字体：

```
Maple Mono NF CN
```

来自 `ttf-maplemono-nf-cn-unhinted`（AUR）。直接复制字体文件。

### 字体复制

```bash
sudo bash ~/Documents/arch-migration/scripts/migrate-terminal-fonts.sh
```

复制：

- `/usr/share/fonts/TTF/HackNerdFont*`
- `/usr/share/fonts/maple/MapleMono-NF-CN-*`

然后：

```bash
fc-cache -f
```

重启 Konsole / Kitty。

### 检查

```bash
fc-list | grep -iE 'Hack Nerd Font Mono|Maple Mono NF CN'
```

## 3. SDDM

主题：`sugar-dark`

- 主题目录：`/usr/share/sddm/themes/sugar-dark`
- 配置：`/etc/sddm.conf.d/99-arch.conf`
- 需要 Qt5 QML 模块
- `qt5-virtualkeyboard` 不存在，已 stub
- 备份必须放在 `/root/sddm-config-backups/`，不能放在 `sddm.conf.d`

详细见 `03-BOOT-GRUB-SDDM.md`。

## 4. `~/.local` 里有什么

2026-11-30 的大小：

```
4.0K   ~/.local/lib
16K    ~/.local/bin
66M    ~/.local/state
28G    ~/.local/share
```

`~/.local/share` 主要项目：

```
9.1G   BeamNG
6.3G   Steam
6.0G   Trash
2.7G   icons
2.0G   baloo
922M   pnpm
302M   NuGet
220M   fonts
141M   v2rayN
124M   fcitx5
56M    nvim
52M    lito
51M    opencode
43M    DaVinciResolve
36M    Kingsoft
31M    clash-verge
20M    godot
8.8M   goose
5.8M   plasma
4.7M   waywallen
2.2M   kactivitymanagerd
1.8M   opentui
896K   wallpapers
776K   go-musicfox
692K   aurorae
```

## 5. home 同步策略

脚本：

```bash
sudo bash ~/Documents/arch-migration/scripts/sync-home-to-arch.sh
```

排除文件：

```
configs/rsync-home-exclude.txt
```

排除：

- `.cache/`
- `.local/share/Trash/`
- `.local/share/baloo/`
- `.local/share/opencode/`
- `.config/opencode/`
- 浏览器缓存
- `Steam/steamapps/shadercache`
- `pnpm`/`NuGet` 等开发缓存
- `flatpak` 程序本体

首次 dry-run：

```
Total file size: 510 GB
Total transferred file size: 204 MB
created files: 8,892
```

因为 `@arch-home` 是 CoW 快照，未变化的 500G 不复制。

## 6. 应用数据

随 home 同步：

- Firefox / Chrome 配置
- 微信 / QQ / WPS / DaVinci / LCEDA 用户数据
- Steam 配置
- fcitx5 配置
- KWallet / keyrings
- SSH / GPG
- 浏览器书签、密码
- 各种 `.config` 应用配置

不随 home 同步：

- Flatpak 程序本体（没有应用）
- Steam shadercache（可重建）
- Trash / baloo 索引（可丢弃）
- opencode 会话（单独处理）

## 7. 字体与主题的来源

| 资源 | 来源 |
|---|---|
| Noto CJK | `noto-fonts-cjk` |
| Hack Nerd | `ttf-hack-nerd` / 复制 |
| Maple Mono | `ttf-maplemono-nf-cn-unhinted` / 复制 |
| Tela 图标 | `~/.local/share/icons` |
| ArcDark | `~/.local/share/color-schemes` |
| Aurorae 装饰 | `~/.local/share/aurorae/themes` |
| Plasma look-and-feel | `~/.local/share/plasma/look-and-feel` |
| SDDM sugar-dark | `/usr/share/sddm/themes/sugar-dark` |
| GRUB/Plymouth 主题 | Manjaro 备份目录 |

## 8. 缺失的 HarmonyOS Sans

`~/.config/kdeglobals` 里全局字体是：

```
font=HarmonyOS Sans,10,...,Medium
```

但 Manjaro 里也没有这个字体，`fc-match` 回退到 Droid Sans / Noto。
如果以后找到字体文件，放到：

```
~/.local/share/fonts/
```

然后 `fc-cache -f`。否则建议在系统设置里改成 `Noto Sans`。

## 9. 个性化恢复顺序

1. home 同步（配置和图片）
2. `restore-personalization.sh`（壁纸/颜色/图标）
3. 终端字体复制 + `fc-cache`
4. SDDM sugar-dark
5. 注销/重启

## 10. 教训

- 壁纸/配色/图标在 home，不在 `/etc`。
- 终端字体是“系统字体 + 用户配置”，只同步配置不够。
- SDDM 主题是系统级资源，需要单独复制和 Qt 依赖。
- KDE 配置在 Plasma 版本升级后可能被迁移/重写；最终以当前会话为准。
