# 软件包迁移

## 1. 起点

Manjaro 的显式包清单：

```
pkglists/native.txt   293 个
pkglists/aur.txt       30 个
```

`native.txt` 包含 Manjaro 官方仓库里的包；`aur.txt` 包含当时被标记为
外部/AUR 的包。清单由 `pacman -Qqe` / `pacman -Qqm` 生成。

## 2. 第一次检查：在 Manjaro 上做

`check-arch-packages.sh` 用 `pacman -Si` 检查包名。但这次检查是在
**Manjaro** 上执行的，而 Manjaro 的 `extra` 里有一些 Arch 没有的包
（例如 `yay`、`archlinuxcn-*`），所以结果不是最终的 Arch 可用清单。

结果：

```
arch-package-check.available.txt   245
arch-package-check.missing.txt      48
```

48 个里：

- 26 个 Manjaro 专属，丢弃：
  `grub-theme-manjaro`、`install-grub`、`linux-firmware-meta`、
  `linux618*`、`manjaro-*`、`mhwd*`、`mkinitcpio-openswap`、
  `plymouth-theme-manjaro`、`sddm-breath-theme`、
  `timeshift-autosnap-manjaro`、`udev-usb-sync`、`update-grub`
- 22 个 AUR 候选

AUR 候选（后来按实际 foreign 包处理）：

```
clash-party-bin
davinci-resolve
fcitx5-skin-ori-git
go-musicfox
goose-desktop-bin
kgamma
konsave
lceda-pro-bin
lib32-libcanberra
lib32-libpng12
libpng12
linuxqq
neofetch
open-wallpaper-engine
shorin-proton-wrapper-git
we-proton
wechat-bin
wps-office-365-edu
```

## 3. 第二次检查：在 Arch 里重新校验

`install-arch-packages.sh` 不直接相信 Manjaro 的清单。它在 Arch 里对每个
包执行：

```bash
pacman -Si "$p"
```

然后再批量安装。

结果：

```
官方仓库可装：约 200+
不在官方仓库：6 个
```

6 个：

```
envycontrol
gtk2
hmcl
localsend
rime-ice-git
ttf-maplemono-nf-cn-unhinted
```

这些后来通过 AUR / archlinuxcn 处理（字体另行复制）。

## 4. 官方包安装

脚本：

```bash
sudo bash ~/Documents/arch-migration/scripts/install-arch-packages.sh
```

它做了：

- 启用 `[multilib]`
- `pacman -Syu`
- 安装 `base-devel`、`git`
- 安装 `cups`、`cups-pdf`、`lm_sensors`
- 批量安装官方包
- 启用服务
- 把 `/etc/resolv.conf` 指向 systemd-resolved

结果：

```
失败包：无
not-in-repos：6 个
```

安装后：

```
总包数    1474
foreign   19
```

## 5. AUR / archlinuxcn

脚本：

```bash
bash ~/Documents/arch-migration/scripts/install-aur-packages.sh
```

它：

- 添加 archlinuxcn 仓库（USTC）
- 安装 `archlinuxcn-keyring`
- 安装 `yay`
- 逐个安装 AUR 包

### 成功

```
gtk2
kgamma
neofetch
konsave
fcitx5-skin-ori-git
rime-ice-git
localsend
hmcl
envycontrol
lib32-libcanberra
libpng12
go-musicfox
goose-desktop-bin
linuxqq
open-wallpaper-engine
shorin-proton-wrapper-git
we-proton
wechat-bin
wps-office-365-edu
```

### 失败

```
lib32-libpng12
clash-party-bin
lceda-pro-bin
davinci-resolve
```

说明：

- **`lceda-pro-bin` / `davinci-resolve`**：用户明确要求手动安装，原因是
  上游污染。不是迁移脚本能可靠解决的。
- **`lib32-libpng12`**：AUR 构建问题，后续按需补。
- **`clash-party-bin`**：`yay` 返回失败，但 `/opt/clash-party` 存在，
  需要 `pacman -Q clash-party-bin` 再确认。

## 6. 字体

终端字体不是包：

- Konsole 用 `Hack Nerd Font Mono`（`ttf-hack-nerd`）
- Kitty 用 `Maple Mono NF CN`（`ttf-maplemono-nf-cn-unhinted`）

Arch 官方没有这两个包，直接复制字体文件：

```bash
sudo bash ~/Documents/arch-migration/scripts/migrate-terminal-fonts.sh
```

复制到 Arch 的 `/usr/share/fonts/TTF` 和 `/usr/share/fonts/maple`，
然后 `fc-cache -f`。

## 7. Flatpak

Manjaro 的 `flatpak list` 为空，没有 Flatpak 应用需要迁移。

## 8. Steam / 游戏

- `steam` 已安装
- Steam 库在 `/mnt/data`
- home 里的 Steam 配置随 rsync 同步
- `BeamNG` 数据在 `~/.local/share/BeamNG`，随 home 同步
- `shadercache` 被排除（可重建）

## 9. CUDA / DaVinci

- `cuda` 官方包已安装
- `davinci-resolve` 由用户手动安装
- DaVinci 用户数据在 `~/.local/share/DaVinciResolve`，已随 home 同步
- 授权/工程数据在 home，`/opt/resolve` 是程序本体，重装即可

## 10. 软件清单的教训

- 在 Manjaro 上查 Arch 仓库，不可靠。必须在 Arch 里重新校验。
- `yay`、`archlinuxcn-*` 在 Manjaro 里可能算“可用”，在 Arch 里不是官方包。
- AUR 的失败不一定是脚本问题；上游下载/构建/授权都可能导致失败。
- 大包（DaVinci、WPS、QQ、微信）失败要单独处理，不要反复整批重试。
