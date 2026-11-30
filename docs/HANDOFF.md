# 交接说明（Live 环境里读这个文件就能继续）

> **状态（2026-11-30）**：迁移已完成并通过验收。Arch 可日常使用；
> Manjaro 保留一周作为回退；删除脚本 `scripts/remove-manjaro-final.sh`
> 已准备好但尚未执行。
>
> 完整记录见 [`notebook/00-INDEX.md`](notebook/00-INDEX.md) 和
> [`notebook/GALILEO-NOTEBOOK.md`](notebook/GALILEO-NOTEBOOK.md)。

## 目标

把当前 Manjaro 27 / KDE Plasma / NVIDIA Optimus 系统迁移到 **Arch Linux**。
采用「先共存验证、后切换启动顺序」方案：

- 新建 btrfs 子卷 `@arch`（Arch 根目录）和 `@arch-home`（当前 `@home` 的 CoW 快照）。
- **不动** Manjaro 的 `@`、`@cache`、`@log`，不动 10 个 Timeshift 快照，不动 Windows 分区，不动 EFI 里的 `/EFI/Microsoft`。
- GRUB 装成 `/EFI/ARCH/grubx64.efi`，与 `/EFI/manjaro/grubx64.efi` 互不覆盖。

## 已经完成

- 备份：`snapshots/EFI-backup-20261130-113255`（含 Manjaro、Microsoft、HP、boot）
- Konsave 档位：`arch-migration-20261130-113255`
- 配置模板：`configs/`（grub.default、mkinitcpio.conf、nvidia.conf、MHWD udev 规则、SDDM、键盘/触摸板）
- 包清单：`pkglists/native.txt`（293）、`pkglists/aur.txt`（30）
- Arch 仓库预检结果：
  - `scripts/arch-package-check.available.txt`：**245 个可直接装**
  - `scripts/arch-package-check.missing.txt`：48 个 = 26 个 Manjaro 专属（丢弃）+ 22 个 AUR 候选
  - 26 个丢弃：`grub-theme-manjaro`、`install-grub`、`linux-firmware-meta`、`linux618*`、`manjaro-*`、`mhwd*`、`mkinitcpio-openswap`、`plymouth-theme-manjaro`、`sddm-breath-theme`、`timeshift-autosnap-manjaro`、`udev-usb-sync`、`update-grub`
  - 22 个 AUR 候选：`clash-party-bin davinci-resolve fcitx5-skin-ori-git go-musicfox goose-desktop-bin kgamma konsave lceda-pro-bin lib32-libcanberra lib32-libpng12 libpamac-flatpak-plugin libpng12 linuxqq neofetch open-wallpaper-engine pamac-cli pamac-gtk3 pamac-tray-icon-plasma shorin-proton-wrapper-git we-proton wechat-bin wps-office-365-edu`
  - 待办：在另一台 Arch 机上跑 `scripts/check-aur-packages.sh`，把 `.notfound.txt` 里的包找替代或放弃。

## 不要改的关键值

```
ESP      UUID <ESP-UUID>                           挂载 /boot/efi
btrfs    UUID <BTRFS-UUID>
swap     UUID <SWAP-UUID>   (resume= 用)
data     UUID <DATA-UUID>   挂载 /mnt/data
Windows  nvme0n1p3 = 明文 NTFS（无 BitLocker）
用户     user uid/gid 1000，组 wheel,lp,sys,network,power，shell zsh
Secure   Boot 已关闭
```

**注意：设备名在 Manjaro 和 Live 里是反的。** Manjaro 里系统盘是
`nvme1n1`（p1 ESP / p2 btrfs / p3 swap），数据盘是 `nvme0n1`；Live 里
系统盘变成 `nvme0n1`，数据盘变成 `nvme1n1`。所以任何脚本、命令都必须按
UUID 找分区，不要按 `/dev/nvmeXnY` 找。Manjaro 里可以用
`blkid -U <UUID>` 或 `/dev/disk/by-uuid/<UUID>`。

## 安装状态（2026-11-30）

**Arch 已安装完成**，`@arch` / `@arch-home` 已创建，GRUB 已装到
`/EFI/ARCH`，eﬁbootmgr 有 `ARCH` 条目。首次启动后发现了以下问题，
已在 `scripts/fix-arch.sh` 中集中修复：

1. **默认会话跑进了 Plasma Bigscreen**（像 Windows 8 的磁贴电视界面）。
   原因：`plasma` 元包会装 `plasma-bigscreen`，它的会话文件
   `plasma-bigscreen-wayland.desktop` 按字母序排在 `plasma.desktop`
   前面；SDDM 没有保存过会话时就选第一个。修复：写
   `/var/lib/sddm/state.conf` 指定 `plasma.desktop`，并隐藏 Bigscreen
   的会话文件。
2. **中文显示成方块/乱码**：新系统没装 CJK 字体。修复：安装
   `noto-fonts-cjk`，并重建字体缓存。
3. **`loadkeys: cn` 警告**：控制台没有 `cn` 键表。中文键盘实际就是
   US 布局，修复：`/etc/vconsole.conf` 改成 `KEYMAP=us`，并从
   `mkinitcpio.conf` 的 HOOKS 去掉 `consolefont`。
4. **fcitx5 没装**：从 Manjaro 的 `~/.config/fcitx5` 快照需要输入法本体。
   修复：安装 `fcitx5`、`fcitx5-chinese-addons`、`fcitx5-configtool`、
   `fcitx5-qt`、`fcitx5-gtk`。

### 修复命令（在 Manjaro 里运行）

```bash
sudo bash ~/Documents/arch-migration/scripts/fix-arch.sh
cat ~/Documents/arch-migration/fix-arch-report.txt
```

脚本会挂载 `@arch` / `@arch-home` / ESP，在 chroot 里装包、改 SDDM、
重建 initramfs、生成 locale 和字体缓存，最后卸载。报告会保存到
`~/Documents/arch-migration/fix-arch-report.txt`。

第一次进 Bigscreen 时它已经把 `plasmashellrc`、`kdedefaults/package`、
`kglobalshortcutsrc` 等写进了 Arch 的 home（在 `@arch-home` 里）。
只换 SDDM 会话还不够，所以再运行一次：

```bash
sudo bash ~/Documents/arch-migration/scripts/fix-bigscreen-config.sh
```

它会把 Manjaro `@home` 里干净的 KDE 配置恢复回 `@arch-home`，并删除
`~/.config/plasma-bigscreen/` 和 `~/.config/plasma-org.kde.plasma.bigscreen-appletsrc`。
旧配置会备份到 `~/.config/arch-migration-bigscreen-backup-<时间>/`。

### 关于「GRUB 嵌套」

第一层是 **Arch 的 GRUB**（固件里的 `ARCH` 条目）。默认它由 os-prober
生成了一个 **Manjaro** 条目，选中它会 chainload 到 Manjaro 自己的
GRUB，所以看起来像「重启一次才进 Manjaro」。这不是安装错误，但确实
不方便。

`scripts/fix-grub-nonested.sh` 会改成：

- 关闭 Arch GRUB 的 os-prober 和 EFI BootNext 条目
- 在 Arch GRUB 里直接加：

```
Arch Linux
Manjaro Linux                 <- 直接加载 Manjaro 内核/initramfs
Manjaro GRUB (fallback, nested) <- 仅备用
Windows Boot Manager
UEFI Firmware Settings
```

运行：

```bash
sudo bash ~/Documents/arch-migration/scripts/fix-grub-nonested.sh
```

注意：直启 Manjaro 的条目写死了当前的 `6.18-x86_64` 内核文件名。
Manjaro 更新内核后如果这个条目失效，用下面的 fallback 条目，或重新
运行一次脚本更新路径。

以后验证稳定了再改 BootOrder。

## 修复后的验证清单

```
普通 Plasma 桌面（不是 Bigscreen 磁贴界面）
中文正常显示，fcitx5 可用（Ctrl+Space）
nvidia-smi / glxinfo -B / echo $XDG_SESSION_TYPE（应为 wayland）
nmcli dev status / bluetoothctl show / pactl info
GRUB 菜单能进 Windows
休眠能恢复（resume=UUID 已在 grub.default 里）
```

注意：新 Arch 目前只装了 Plasma 基础、Konsole、Dolphin 等少量程序，
你原来的浏览器、聊天软件、WPS 等都还没装，属于正常现象；等系统验证
通过后再按 `pkglists/native.txt` 批量恢复。

## 数据与系统绑定迁移

目标是把 Manjaro 整个替换掉，但顺序可以「先数据、后软件」：

1. **盘点系统绑定**（在 Manjaro 里）：
   ```bash
   sudo bash ~/Documents/arch-migration/scripts/inventory-manjaro.sh
   ```
   输出 `system-inventory.txt`，包含已启用服务、cron、flatpak、NM/蓝牙、
   CUPS/Samba/SSH、modprobe/udev/Xorg 等。看完再决定复制哪些。

2. **迁移网络和蓝牙**：
   ```bash
   sudo bash ~/Documents/arch-migration/scripts/migrate-network-bluetooth.sh
   ```

3. **同步 home 数据**（可重复运行）：
   ```bash
   sudo bash ~/Documents/arch-migration/scripts/sync-home-to-arch.sh
   ```
   先 dry-run 看传输量，再确认。排除缓存和 opencode 会话；`@arch-home`
   是 CoW 快照，未变化的 400G 视频不会重新复制，只传新增/修改的文件。

4. **装软件**（进 Arch 后）：
   ```bash
   sudo bash ~/Documents/arch-migration/scripts/install-arch-packages.sh
   ```

5. **最终切换前**再做一次数据同步。二选一：
   - `SYNC_DELETE=1` 再跑一次 `sync-home-to-arch.sh`，让 Arch home 与
     Manjaro 完全一致（会删除 Arch home 里 Manjaro 没有的文件）；
   - 或者直接删除 `@arch-home`，从最新 `@home` 重新做 btrfs 快照。
   然后最后运行 `copy-opencode-to-arch.sh`。

### 最终删除 Manjaro 时

**只删 Manjaro 的子卷，绝对不要格式化整个 btrfs 分区**，否则 Arch 也会没：

```bash
sudo mount -o subvolid=5 /dev/disk/by-uuid/<BTRFS-UUID> /mnt/btrfs
sudo btrfs subvolume list /mnt/btrfs
# 确认后删除 @、@cache、@log 和 Timeshift 快照
sudo btrfs subvolume delete /mnt/btrfs/@ /mnt/btrfs/@cache /mnt/btrfs/@log
sudo umount /mnt/btrfs
```

保留 `@arch`、`@arch-home`。EFI 里只删 `/EFI/manjaro`，保留
`/EFI/ARCH`、`/EFI/Microsoft`；Windows 分区完全不动。建议 Arch 稳定
使用 1–2 周后再删 Manjaro。

## yay / makepkg 的 GitHub 代理

从 Manjaro 迁移过来的脚本：

```
~/.config/github_proxy.sh
```

它把 `https://github.com/...` 的源码下载改写成
`https://gh-proxy.com/https://github.com/...`。

Arch 的 `/etc/makepkg.conf` 已改为：

```
'https::/home/user/.config/github_proxy.sh %o %u'
```

只影响 `makepkg` 的 `https://` 源码下载；`git clone`（`-git` 包）
不会自动走代理。已验证 `makepkg --verifysource` 能正常通过代理下载。

## 把 OpenCode 会话带到 Arch

OpenCode 的会话数据在 `~/.local/share/opencode/opencode.db`。`@arch-home`
是 11:32 创建的 `@home` 快照，不包含之后的新对话，所以要手动复制一次。

在 Manjaro 里、**重启进 Arch 之前的最后一步**运行：

```bash
sudo bash ~/Documents/arch-migration/scripts/copy-opencode-to-arch.sh
```

它会用 SQLite 的 `.backup` 做一致性快照，复制 DB、tool-output、shell
历史和 `~/.config/opencode` 到 `@arch-home`。

进 Arch 后：

```bash
sudo pacman -S --needed opencode wl-clipboard
cd ~
opencode --continue
```

如果 OpenCode 报本地服务错误，删掉 `~/.config/opencode/service.json`
让它重新生成，再 `opencode --continue`。如果提示登录，就在 TUI 里
`/connect` 重新连接模型提供方。

验证通过后再 `sudo efibootmgr -o <Arch编号>,0001` 切换启动顺序；旧 Manjaro 条目和快照保留两周再删。
