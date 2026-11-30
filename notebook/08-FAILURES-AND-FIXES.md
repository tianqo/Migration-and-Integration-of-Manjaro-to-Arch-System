# 失败与修正

这份文档按“症状 → 调查 → 根因 → 修复 → 证据 → 教训”记录。
它不是错误清单，而是这次迁移真正的路线图。

---

## 1. `umount: /mnt/btrfs: target is busy`

**症状**

```
umount: /mnt/btrfs: target is busy.
!!! ERROR at line 67, exit code 32 !!!
```

**调查**

脚本把日志写到：

```
/mnt/btrfs/@home/user/Documents/arch-migration/live-install.log
```

这个路径就在 `/mnt/btrfs` 上，`tee` 一直持有文件描述符。

**根因**

日志文件打开在要卸载的挂载点上。

**修复**

- 保持 `/mnt/btrfs` 挂载到安装结束；
- `genfstab` 生成后用 `sed` 删除 `/mnt/btrfs` 和 `subvolid=5` 行；
- 安装结束再卸载。

**证据**

`live-install.log` 第一次失败，`line 67`。

**教训**

> 不要在要卸载的挂载点上打开日志。

---

## 2. `pacstrap: invalid option -- '-'`

**症状**

```
==> ERROR: pacstrap: invalid option -- '-'
```

**调查**

脚本写的是：

```bash
pacstrap -K --noconfirm /mnt ...
```

**根因**

`pacstrap` 不接受 `--noconfirm`。它默认就会给 pacman 加
`--noconfirm`，只有 `-i` 才交互。

**修复**

删掉 `--noconfirm`，保留：

```bash
pacstrap -K /mnt ...
```

**证据**

`live-install.log`，line 130。

**教训**

> `pacstrap` 和 `pacman` 的参数不完全一样。

---

## 3. 镜像慢、provider 交互、手动中断

**症状**

- 下载很慢；
- pacstrap 停在：

```
There are 2 providers available for libxtables.so
There are 3 providers available for initramfs
There are 2 providers available for qt6-multimedia-backend
There are 2 providers available for jack
There are 11 providers available for ttf-font
There are 2 providers available for emoji-font
There are 128 providers available for tessdata
```

**根因**

- Live 镜像列表没有国内源；
- pacstrap 的 provider/组选择需要交互。

**修复**

- 写入 USTC / TUNA / BFSU / Aliyun / SJTU；
- `ParallelDownloads = 10`；
- 显式指定 provider：
  `iptables`、`mkinitcpio`、`qt6-multimedia-ffmpeg`、`jack2`、
  `gnu-free-fonts`、`noto-fonts-emoji`、`tesseract-data-eng`、
  `tesseract-data-chi_sim`。

**教训**

> 自动化安装必须消除所有交互点。

---

## 4. Live 里设备名变化 → `squashfs: Unknown parameter 'subvolid'`

**症状**

```
mount: /mnt/btrfs: squashfs: Unknown parameter 'subvolid'
```

**调查**

用户执行：

```bash
mount -o subvolid=5 /dev/nvme0n1p2 /mnt/btrfs
```

在 Manjaro 里 `nvme0n1p2` 是数据盘上的非 btrfs 分区；在 Live 里
`nvme0n1p2` 才是系统 btrfs。设备名交换导致 mount 找错文件系统。

**根因**

Manjaro 和 Arch/Live 对两块 NVMe 的枚举顺序不同。

**修复**

按 UUID：

```bash
DEV=$(blkid -U <BTRFS-UUID>)
mount -o subvolid=5 "$DEV" /mnt/btrfs
```

并把 `live-install.sh` 的所有设备改成 UUID 解析。

**证据**

`LIVE-QUICKREF.txt`、`live-install.sh` 的 `resolve_by_uuid`。

**教训**

> 设备名是内核的临时意见，UUID 是分区的身份证。

---

## 5. Plasma Bigscreen：像 Windows 8 的磁贴桌面

**症状**

第一次进 Arch：

- 磁贴式界面；
- 程序不对；
- 操作不对；
- 中文乱码。

**调查**

- `plasma` 元包安装了 `plasma-bigscreen`；
- 提供 `/usr/share/wayland-sessions/plasma-bigscreen-wayland.desktop`；
- 正常会话是 `plasma.desktop`；
- 按字母序 `plasma-bigscreen-...` 排在前面；
- SDDM 没有保存过会话时选第一个。

**根因**

SDDM 默认会话被 Bigscreen 抢占。

**修复**

- 写 `/var/lib/sddm/state.conf`：

```ini
[Last]
Session=/usr/share/wayland-sessions/plasma.desktop
User=user
```

- 把 `plasma-bigscreen-wayland.desktop` 改名为 `.disabled`；
- 清理 Bigscreen 写进 home 的配置：
  - `~/.config/plasmashellrc`
  - `~/.config/kdedefaults/package`
  - `~/.config/kdedefaults/ksplashrc`
  - `~/.config/kglobalshortcutsrc`
  - `~/.config/plasma-bigscreen/`
  - `~/.config/plasma-org.kde.plasma.bigscreen-appletsrc`

**证据**

`fix-arch-report.txt`、`system-inventory.txt`、SDDM journal。

**教训**

> `plasma` 元包会带很多会话/组件；默认会话不能靠猜。

---

## 6. 中文豆腐块

**症状**

中文显示为方块/乱码。

**根因**

新 Arch 只装了 `noto-fonts` / `noto-fonts-emoji`，没有
`noto-fonts-cjk`。

**修复**

```bash
sudo pacman -S noto-fonts-cjk
fc-cache -f
```

**证据**

`fix-arch-report.txt` 的 CJK fonts 从空到 `/usr/share/fonts/noto-cjk`。

**教训**

> 中文 locale 不等于中文字体。

---

## 7. `loadkeys: Unable to open file: cn`

**症状**

mkinitcpio 构建时：

```
loadkeys: Unable to open file: cn: No such file or directory
WARNING: consolefont: no font found in configuration
```

**根因**

`/etc/vconsole.conf` 写的是 `KEYMAP=cn`，但控制台没有 `cn` 键表。

**修复**

```bash
echo 'KEYMAP=us' > /etc/vconsole.conf
sed -i 's/ consolefont//' /etc/mkinitcpio.conf
mkinitcpio -P
```

**教训**

> 中文键盘在控制台就是 US 布局；不要用 `cn`。

---

## 8. `sugar-dark` 主题不存在 → 内置主题

**症状**

SDDM journal：

```
The configured theme "sugar-dark" doesn't exist, using the embedded theme instead
```

**根因**

`sddm-arch.conf` 里写了 `Current=sugar-dark`，但 Arch 没有 Manjaro 的
`sddm-breath-theme` / sugar-dark 主题文件。

**修复**

- 把 Manjaro 的 `/usr/share/sddm/themes/sugar-dark` 复制到 Arch；
- 或先用 `Current=` 内置主题。

**教训**

> 从 Manjaro 复制的 SDDM 配置可能引用 Manjaro 专属主题。

---

## 9. Qt5 greeter `exit 127`

**症状**

```
Starting X11 session: "" "/usr/bin/sddm-greeter --theme .../sugar-dark"
Auth: sddm-helper exited with 127
Greeter stopped. SDDM::Auth::HelperExitStatus(127)
```

**根因**

`sugar-dark` 是 Qt5 主题（`Theme-API=2.11`），SDDM 选 Qt5 greeter，
但 Arch 没有 Qt5 QML 模块。

**修复**

```bash
sudo pacman -S --needed \
  qt5-declarative \
  qt5-quickcontrols2 \
  qt5-graphicaleffects \
  qt5-svg
```

**教训**

> `exit 127` 先查 QML 模块，不要先怀疑密码或显卡。

---

## 10. cups 的 `.default` 文件冲突

**症状**

```
error: failed to commit transaction (conflicting files)
cups: /etc/cups/cups-files.conf.default exists in filesystem
cups: /etc/cups/cupsd.conf.default exists in filesystem
cups: /etc/cups/snmp.conf.default exists in filesystem
```

**根因**

`migrate-personalization.sh` 把 Manjaro 的 `/etc/cups` 整个复制到 Arch，
带上了三个 `.default` 文件；Arch 的 cups 包也要安装它们。

**修复**

```bash
sudo rm -f /etc/cups/*.default
sudo pacman -S --needed cups cups-pdf
```

保留：

```
cupsd.conf
cups-files.conf
printers.conf
cups-pdf.conf
ppd/
ssl/
```

**教训**

> 跨系统复制 `/etc` 时要排除包管理的 `.default`/`.pacnew` 文件。

---

## 11. `.bak` 被 SDDM 读取，主题被覆盖

**症状**

配置明明写着：

```
Current=sugar-dark
```

SDDM 却加载内置主题。`grep` 发现：

```
99-arch.conf:              Current=sugar-dark
99-arch.conf.bak.132740:   Current=
99-arch.conf.bak.141735:   Current=
```

**根因**

SDDM 读取 `/etc/sddm.conf.d` 下的**所有文件**，不只 `*.conf`。
备份按字母序排在主配置后，覆盖了 `Current`。

**修复**

```bash
sudo mkdir -p /root/sddm-config-backups
sudo mv /etc/sddm.conf.d/*.bak.* /root/sddm-config-backups/
sudo systemctl restart sddm
```

**教训**

> 配置目录的备份必须放到目录外。这个坑犯了两次。

---

## 12. `qt5-virtualkeyboard` 在 Arch 不存在

**症状**

```
error: target not found: qt5-virtualkeyboard
```

**根因**

Arch 只有 `qt6-virtualkeyboard`。sugar-dark 的
`Components/VirtualKeyboard.qml` 导入 `QtQuick.VirtualKeyboard 2.3`。

**修复**

把该文件替换为不依赖 Qt5 VirtualKeyboard 的空组件：

```qml
import QtQuick 2.11
Item {
    property bool activated: false
    property bool active: false
}
```

并隐藏按钮：

```
ForceHideVirtualKeyboardButton="true"
```

**教训**

> 主题的“可选”组件也会在 Loader 里被加载；缺模块可能导致整个主题失败。

---

## 13. DNS：`Could not resolve host`

**症状**

`install-arch-packages.sh`：

```
错误：无法从 mirrors.ustc.edu.cn : Could not resolve host
```

**根因**

Manjaro 的 `90-dns-systemd-resolved.conf` 被复制过来，NetworkManager
把 DNS 交给 systemd-resolved，但 Arch 的 `systemd-resolved` 没有启用。

**修复**

```bash
sudo systemctl enable --now systemd-resolved
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
sudo systemctl restart NetworkManager
```

如果 Wi-Fi 也没连，用 `nmcli device wifi connect ...`。

**教训**

> 复制 NetworkManager 配置时，要同时复制它依赖的服务状态。

---

## 14. 终端字体缺失

**症状**

Konsole / Kitty 字体不对，像是“配置没同步”。

**根因**

- Konsole 用 `Hack Nerd Font Mono`，来自 `ttf-hack-nerd`；
- Kitty 用 `Maple Mono NF CN`，来自 `ttf-maplemono-nf-cn-unhinted`；
- 这两个包不在 Arch 官方仓库，配置同步了但字体没装。

**修复**

```bash
sudo bash ~/Documents/arch-migration/scripts/migrate-terminal-fonts.sh
fc-cache -f
```

**教训**

> “配置”和“资源”是两件事。字体、图标、主题文件都可能不在 home 里。

---

## 15. AUR 失败：LCEDA / DaVinci / lib32-libpng12 / clash

**症状**

```
FAILED: lib32-libpng12
FAILED: clash-party-bin
FAILED: lceda-pro-bin
FAILED: davinci-resolve
```

**根因**

- LCEDA / DaVinci：上游下载/构建/授权问题，用户决定手动安装；
- `lib32-libpng12`：AUR 构建依赖问题；
- `clash-party-bin`：`yay` 返回失败，但 `/opt/clash-party` 存在。

**修复**

- LCEDA / DaVinci：手动安装；
- `lib32-libpng12`：后续按需补；
- `clash-party-bin`：`pacman -Q clash-party-bin` 确认状态。

**教训**

> AUR 不是“官方仓库”；失败是常态，要区分上游问题和本地问题。

---

## 16. 备份脚本路径 / `ls | tail` 的误判

**症状**

用户以为备份脚本不在，报：

```
bash: .../backup-manjaro-from-arch.sh: 没有那个文件或目录
```

**根因**

- 先挂载了 `@home`，但 `find` 在旧挂载上执行；
- 重新挂载后，用 `ls | tail` 查看，`backup-...` 以 `b` 开头，被截掉；
- 实际上文件在。

**修复**

```bash
ls /mnt/mjhome/user/Documents/arch-migration/scripts | grep backup
```

**教训**

> `ls | tail` 只显示字母序最后几个；找文件用 `find` 或 `grep`。

---

## 17. Timeshift 与自定义子卷名

**症状**

Manjaro 的 Timeshift 快照是 `@`，Arch 是 `@arch` / `@arch-home`。

**根因**

Timeshift 的 BTRFS 模式默认认 `@` / `@home`，不支持任意子卷名。

**决定**

Arch 使用 Snapper，不用 Timeshift。

**教训**

> 工具的名字会暗示它的假设；Timeshift 假设了 `@`/`@home`。

---

## 18. 默认子卷的误判

**症状**

一开始担心默认子卷是 `@`，删 `@` 会让默认子卷失效。

**实际**

```
btrfs subvolume get-default /
ID 5 (FS_TREE)
```

默认是顶层，不是 `@`。所以不需要改。

**教训**

> 先查，再改；不要基于“通常情况”做危险操作。

---

## 19. 备份脚本在 Manjaro/Arch 的路径混淆

**症状**

用户说“你放在 Arch 目录里了，我们现在在 Arch”。

**实际**

工具确实在 Arch 里运行；脚本在 Arch home，直接可用。
之前误以为在 Manjaro，是因为会话跨系统切换。

**教训**

> 先确认当前 OS（`/etc/os-release`、`findmnt /`），再给路径。

---

## 20. 删除 Manjaro 的边界

**症状**

想“格式化 Manjaro”。

**风险**

整个 btrfs 分区同时包含 Arch 和 Manjaro；格式化会同时删除 Arch。

**正确做法**

只删除 Manjaro 子卷：

```
@, @home, @cache, @log, timeshift-btrfs/snapshots/*
```

保留：

```
@arch, @arch-home, /mnt/data, Windows
```

**教训**

> 子卷不是分区。删除子卷，不要格式化文件系统。
