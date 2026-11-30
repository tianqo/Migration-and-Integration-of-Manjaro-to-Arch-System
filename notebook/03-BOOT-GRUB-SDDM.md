# 启动：GRUB、EFI、SDDM

## 1. EFI 布局

```
/boot/efi/EFI/
├── ARCH/          Arch GRUB（grubx64.efi）
├── Manjaro/       Manjaro GRUB（删除 Manjaro 时移除）
├── Microsoft/     Windows Boot Manager（不动）
├── boot/          固件 fallback（保留）
└── HP/            厂商（保留）
```

EFI 启动项：

```
Boot0000* ARCH        /EFI/ARCH/grubx64.efi
Boot0001* Windows     /EFI/Microsoft/Boot/bootmgfw.efi
Boot0002* manjaro     /EFI/Manjaro/grubx64.efi
Boot0007* Solid State Disk
Boot9999* USB Drive (UEFI)
```

BootOrder 以 `0000,0002,0001,0007,9999` 开始，Arch 第一。

> 删除 Manjaro 时只移除 `Boot0002` 和 `/EFI/Manjaro`，不碰
> `/EFI/ARCH`、`/EFI/Microsoft`、`/EFI/boot`、`/EFI/HP`。

## 2. GRUB 安装

安装命令（在 `live-install.sh` 的 chroot 内）：

```bash
grub-install --target=x86_64-efi \
  --efi-directory=/boot/efi \
  --bootloader-id=ARCH \
  --recheck
grub-mkconfig -o /boot/grub/grub.cfg
```

关键点：

- `/boot` 在 `@arch` 上，不是 ESP
- GRUB 模块在 `/boot/grub`
- ESP 只放 `grubx64.efi`
- GRUB 配置里内核路径是 `/@arch/boot/vmlinuz-linux`
  （GRUB 的 btrfs 驱动按顶层子卷看路径）

## 3. GRUB 菜单的演化

### 初期

`os-prober` 自动生成：

- Arch Linux
- Windows Boot Manager（`osprober-efi-<ESP-UUID>`）
- Manjaro（chainload 到 `/EFI/Manjaro/grubx64.efi`）
- EFI BootNext: ARCH / Windows / manjaro / ...
- UEFI Firmware Settings

“嵌套 GRUB”就是 Arch GRUB → 选 Manjaro → chainload → Manjaro GRUB。

### 去嵌套

`fix-grub-nonested.sh`：

- `GRUB_DISABLE_OS_PROBER=true`
- `GRUB_DISABLE_BOOTNEXT=true`
- `GRUB_TIMEOUT=5`
- `/etc/grub.d/11_manual_entries` 手动加入：
  - Manjaro 直启（加载 `@` 的内核/initramfs）
  - Manjaro GRUB fallback
  - Windows

### 删除 Manjaro 后

`remove-manjaro-final.sh` 会把 `11_manual_entries` 改写成只保留 Windows：

```sh
#!/bin/sh
exec tail -n +3 "$0"
menuentry 'Windows Boot Manager' --class windows --class os $menuentry_id_option 'windows-efi' {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root <ESP-UUID>
    chainloader /EFI/Microsoft/Boot/bootmgfw.efi
}
```

然后：

```bash
sudo grub-mkconfig -o /boot/grub/grub.cfg
```

最终菜单：

```
Arch Linux
Advanced options for Arch Linux
Windows Boot Manager
UEFI Firmware Settings
Memory test (memtest86+)
```

## 4. 重要的 `GRUB_DISABLE_BOOTNEXT`

GRUB 2.16 会为每个 `Boot####` 生成 “EFI BootNext: ...” 菜单项。
Manjaro 的 `/etc/default/grub` 里已有：

```
GRUB_DISABLE_BOOTNEXT=true
```

Arch 的模板最初没有，导致菜单里出现一堆 `EFI BootNext: ARCH / manjaro / ...`。
后来在 Arch 的 `/etc/default/grub` 加上了这一行。

## 5. SDDM

### 配置

`/etc/sddm.conf.d/99-arch.conf`：

```ini
[General]
HaltCommand=/usr/bin/systemctl poweroff
RebootCommand=/usr/bin/systemctl reboot

[Users]
MaximumUid=60513
MinimumUid=1000
RememberLastUser=true
RememberLastSession=true

[Autologin]
Relogin=false
Session=plasma.desktop
User=

[Theme]
Current=sugar-dark
CursorTheme=breeze_cursors
```

`/var/lib/sddm/state.conf` 记录上次会话：

```ini
[Last]
Session=/usr/share/wayland-sessions/plasma.desktop
User=user
```

### 一个致命细节：SDDM 会读目录下所有文件

`/etc/sddm.conf.d` 里**不能放** `99-arch.conf.bak.*`。SDDM 会把备份也
解析，按文件名排序，备份在后，覆盖主配置。

曾经发生过：

```
99-arch.conf:              Current=sugar-dark
99-arch.conf.bak.132740:   Current=
```

结果 SDDM 加载 `Current=`，用内置主题，sugar-dark 永远不生效。

**备份位置**：

```
/root/sddm-config-backups/
```

### sugar-dark 是 Qt5 主题

主题 `sugar-dark` 的 `metadata.desktop`：

```
Theme-API=2.11
```

它使用：

```
QtQuick 2.11
QtQuick.Controls 2.4
QtQuick.Layouts 1.11
QtGraphicalEffects 1.0
QtQuick.VirtualKeyboard 2.3
SddmComponents 2.0
```

Arch 需要：

```bash
sudo pacman -S --needed \
  qt5-declarative \
  qt5-quickcontrols2 \
  qt5-graphicaleffects \
  qt5-svg
```

`qt5-virtualkeyboard` 在 Arch 不存在（只有 `qt6-virtualkeyboard`）。
解决办法：把主题的 `Components/VirtualKeyboard.qml` 换成一个不依赖
Qt5 VirtualKeyboard 的空 `Item`：

```qml
import QtQuick 2.11
Item {
    property bool activated: false
    property bool active: false
}
```

并在 `theme.conf.user` 里：

```
ForceHideVirtualKeyboardButton="true"
```

### greeter exit 127

日志：

```
Starting X11 session: "" "/usr/bin/sddm-greeter --theme .../sugar-dark"
Auth: sddm-helper exited with 127
```

`127` = greeter 进程退出，通常是 QML 模块缺失，不是密码错误。

## 6. 启动失败时的恢复

### 没有 SDDM，只有左上角光标

TTY：`Ctrl+Alt+F2`，登录后：

```bash
export LANG=C LC_ALL=C
sudo sed -i 's/^Current=.*/Current=/' /etc/sddm.conf.d/99-arch.conf
sudo systemctl restart sddm
```

如果要看主题为什么失败：

```bash
journalctl -b -u sddm --no-pager | tail -120
```

### GRUB 菜单不对

```bash
sudo grub-mkconfig -o /boot/grub/grub.cfg
```

### Windows 启动项丢失

检查：

```bash
ls /boot/efi/EFI/Microsoft/Boot/bootmgfw.efi
efibootmgr -v
```

手动 chainload 条目：

```
menuentry 'Windows Boot Manager' {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root <ESP-UUID>
    chainloader /EFI/Microsoft/Boot/bootmgfw.efi
}
```

### 彻底回退到 Manjaro（删除前）

固件菜单选 `manjaro`，或 Arch GRUB 里选 `Manjaro Linux`（直启）。
Manjaro 的 `@` / `@home` 都还在。
