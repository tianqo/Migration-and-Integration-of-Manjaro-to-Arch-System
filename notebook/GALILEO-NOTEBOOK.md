# 伽利略笔记：一次 Manjaro → Arch 迁移

> “在黑暗中摸索的人，先要找到一根可以扶的墙。”
>
> 这篇笔记记录的不是一条顺利的安装命令，而是一连串观测、假设、失败和修正。
> 它保留了很多当时的原始错误，因为错误是这次实验最真实的证据。

---

## 0. 序言

2026 年 11 月 30 日，我决定把日常使用的 Manjaro 27 换成 Arch Linux。

目标不是“装一个 Arch 玩玩”，而是：

- 以后在 Arch 上工作；
- 保留 Windows 双系统；
- 最终删掉 Manjaro；
- 不丢数据、不丢配置、不丢软件。

这台机器上有 1474 个包、510G 的 home、两个 NVMe、一个 Windows、
一个 Manjaro、10 个 Timeshift 快照，以及大量只有自己知道的配置。

如果直接格式化重装，风险不可接受。所以采用了一个更慢但可回退的方案：

> **先共存，验证，再切换，最后删除。**

这次迁移没有“重装系统”的那种干净利落，它更像一次外科手术：
在同一个 btrfs 文件系统里，给 Arch 建了新的子卷，让两套系统共用同一个
EFI 分区，但各自有独立的 GRUB 入口。

这篇笔记就是手术记录。

---

## 1. 实验对象

```
机器      HP OMEN by HP Laptop 17-ck2xxx
CPU       Intel（i915 核显）
GPU       NVIDIA GeForce RTX 4080 Laptop 12GB
内存/硬盘  两块 NVMe
固件      UEFI，Secure Boot 已关闭
原系统    Manjaro 27.0，KDE Plasma，Wayland
Windows   nvme1n1p3 / p4，NTFS，明文，无 BitLocker
```

### 一个必须先记住的坑：设备名会互换

在 Manjaro 里：

```
nvme1n1  系统盘（ESP + btrfs + swap）
nvme0n1  数据盘（/mnt/data + Windows）
```

在 Arch / Live 里：

```
nvme0n1  系统盘
nvme1n1  数据盘
```

这不是磁盘换了位置，而是内核枚举顺序不同。所以：

> **任何脚本都不要写死 `/dev/nvme0n1p2`。用 UUID。**

`live-install.sh` 后来改成用 `blkid -U <UUID>` 解析四个分区，才彻底稳定。

---

## 2. 初始条件

Manjaro 的 btrfs 布局：

```
@         Manjaro 根
@home     Manjaro home
@cache    /var/cache
@log      /var/log
timeshift-btrfs/snapshots/...   Timeshift 快照
```

EFI 分区：

```
/EFI/Manjaro
/EFI/Microsoft
/EFI/HP
/EFI/boot
```

分区：

```
nvme0n1p1  ESP        <ESP-UUID>
nvme0n1p2  btrfs      <BTRFS-UUID>
nvme0n1p3  swap       <SWAP-UUID>
nvme1n1p1  /mnt/data  <DATA-UUID>
nvme1n1p3  Windows
```

---

## 3. 方法与原则

### 3.1 不动的东西

- Windows 分区
- `/EFI/Microsoft`
- `/mnt/data`
- Manjaro 的 `@`、`@cache`、`@log`
- Timeshift 快照
- 原来的 BootOrder（直到验证完成）

### 3.2 新建的东西

- `@arch`：Arch 根
- `@arch-home`：`@home` 的 CoW 快照，作为 Arch home
- `/EFI/ARCH/grubx64.efi`：独立 GRUB
- `@arch/boot/grub/grub.cfg`：独立 GRUB 配置
- 新的 EFI 启动项 `ARCH`

### 3.3 关键决定

- GRUB 装到独立目录，不覆盖 `/EFI/Manjaro`
- 不启用 Plymouth splash
- 不沿用 Manjaro 的 `linux618-nvidia-open`，改用 Arch 官方 `linux` + `nvidia-open`
- 所有设备按 UUID 找
- 先保留 Manjaro 一周，再删

---

## 4. 日志

### 2026-11-30 11:32 — 备份、清单、快照

在 Manjaro 里完成：

- EFI 分区备份
- Konsave profile：`arch-migration-20261130-113255`
- dotfiles tar：956M
- btrfs 状态记录
- 包清单：`native.txt` 293 个，`aur.txt` 30 个

这一天的原则是：**先留下证据，再动手。**

### 12:03 — 第一次 Live 安装：`umount: /mnt/btrfs: target is busy`

脚本把日志用 `tee` 打开在 `/mnt/btrfs/@home/.../live-install.log`，然后
执行 `umount /mnt/btrfs`。日志文件还开着，内核拒绝卸载。

结果：只创建了空的 `@arch` 和 `@arch-home`，没有开始 pacstrap。

修正：

- 保持 `/mnt/btrfs` 挂载到安装结束；
- 用 `sed` 把 `genfstab` 生成的 `/mnt/btrfs` 行删掉；
- 脚本改成可重复运行：空的 `@arch` 复用，`@arch-home` 已存在则复用。

> 教训：不要在要卸载的挂载点上打开日志文件。

### 13:04 — 第二次 Live 安装：慢镜像、provider 提示、手动中断

Pacstrap 开始下载，但没有国内镜像，速度很慢。用户手动中断。

同时暴露出 pacstrap 会停在一堆 provider 选择上：

```
libxtables.so
initramfs
qt6-multimedia-backend
jack
ttf-font
emoji-font
tessdata（128 个）
plasma 组
```

修正：

- 写入 USTC / TUNA / BFSU / Aliyun / SJTU 镜像；
- `ParallelDownloads = 10`；
- 显式指定 provider；
- `pacstrap -K --noconfirm`。

但这里埋下了下一个坑。

### 13:13 — 第三次 Live 安装：`pacstrap: invalid option -- '-'`

`pacstrap` 本身不接受 `--noconfirm`。它默认就会给 pacman 加
`--noconfirm`，只有 `-i` 才会交互。

修正：删掉 `--noconfirm`，保留 provider 显式列表。

这次成功：

- `@arch` / `@arch-home` 创建
- pacstrap 完成
- fstab 生成
- GRUB 安装到 `/EFI/ARCH`
- Windows 条目被 os-prober 找到
- `DONE`

### 13:32 — 第一次进 Arch：像 Windows 8 的桌面

GRUB 里选 Arch，进入了一个磁贴式界面，程序不对、操作不对、中文乱码。

当时的第一反应是“装坏了”，但日志后来证明不是。

真正的原因是：

- `plasma` 元包带上了 `plasma-bigscreen`
- `plasma-bigscreen-wayland.desktop` 按字母序排在 `plasma.desktop` 前面
- SDDM 没有保存过会话时，默认选第一个
- 于是进了 Plasma Bigscreen 的电视磁贴界面

中文乱码则是另一个独立问题：**没有 `noto-fonts-cjk`**。

同时，GRUB 里的 Manjaro 条目是 os-prober 生成的 chainload，所以看起来
“嵌套了一层 GRUB”。这不是安装错误，是共存方案的正常现象。

### 13:54–14:19 — SDDM 反复失败

修完 Bigscreen 后，SDDM 又出现了新的问题：

```
Loading theme configuration from /usr/share/sddm/themes/sugar-dark/theme.conf
Starting X11 session: "" "/usr/bin/sddm-greeter --theme .../sugar-dark"
Auth: sddm-helper exited with 127
Greeter stopped. SDDM::Auth::HelperExitStatus(127)
```

`127` 不是“密码错”，是 greeter 进程退出。`sugar-dark` 是 Qt5 主题，
SDDM 选用了 Qt5 的 `sddm-greeter`，而 Arch 缺少 Qt5 QML 模块。

中间还发生了：

- 把主题切到内置主题后，greeter 用 `sddm-greeter-qt6`，可以正常登录；
- 但每次创建 `99-arch.conf.bak.*` 备份，SDDM 会把备份也读进去；
- 备份里的 `Current=` 又覆盖了 `Current=sugar-dark`；
- 于是“修好了又坏”，反复出现。

关键发现：

> **SDDM 会读取 `/etc/sddm.conf.d` 下的所有文件，不只 `*.conf`。**

所以备份必须放到目录外，例如 `/root/sddm-config-backups/`。

### 14:26 — 诊断：cups 冲突、journal、持久化日志

`arch-diagnostics.txt` 收集了：

- SDDM 配置和 journal
- Xorg 日志
- pacman 日志
- 内核/NVIDIA 日志
- cups 冲突
- 内核模块

两个明确结论：

1. **cups 冲突**：

```
cups: /etc/cups/cupsd.conf.default exists in filesystem
cups: /etc/cups/cups-files.conf.default exists in filesystem
cups: /etc/cups/snmp.conf.default exists in filesystem
```

原因是 `migrate-personalization.sh` 把 Manjaro 的 `/etc/cups` 整个复制
过去，带上了三个 `.default` 文件，而 Arch 的 cups 包也要装它们。

修正：只删 `*.default`，保留真正的 `cupsd.conf`、`printers.conf`、`ppd`。

2. **SDDM 的 `.bak` 覆盖**：见上。

### 14:29–15:00 — 内置主题、Bigscreen 清理、AUR

- 用内置主题登录；
- 删除 Bigscreen 写进 Arch home 的 `plasmashellrc` / `kdedefaults` /
  `kglobalshortcutsrc`，从 Manjaro 恢复干净配置；
- 装官方包：`install-arch-packages.sh`，无失败；
- AUR：`yay` + archlinuxcn，成功大部分。

### 15:13 — AUR 结果

成功：

```
gtk2 kgamma neofetch konsave fcitx5-skin-ori-git rime-ice-git
localsend hmcl envycontrol lib32-libcanberra libpng12
go-musicfox goose-desktop-bin linuxqq open-wallpaper-engine
shorin-proton-wrapper-git we-proton wechat-bin wps-office-365-edu
```

失败：

```
lib32-libpng12
clash-party-bin
lceda-pro-bin
davinci-resolve
```

其中 LCEDA / DaVinci 是用户预期要手动安装的（上游污染）；clash 的
`/opt/clash-party` 实际存在，需要再确认包状态。

### 15:21–15:22 — sugar-dark 终于工作

安装 Qt5 QML 模块：

```
qt5-declarative
qt5-quickcontrols2
qt5-graphicaleffects
qt5-svg
```

`qt5-virtualkeyboard` 在 Arch 不存在，所以把主题的
`Components/VirtualKeyboard.qml` 换成一个不依赖 Qt5 VirtualKeyboard 的
空 `Item`，并隐藏虚拟键盘按钮。

再把 `/etc/sddm.conf.d` 里的 `.bak` 全部移走，sugar-dark 登录界面终于出现。

### 15:27 — 验收

`verify-arch.txt` 确认：

- Wayland
- RTX 4080 Laptop，`nvidia-smi` 正常
- Wi-Fi 已连接
- 蓝牙设备在
- PipeWire 音频正常
- Syncthing active
- `systemctl --failed` 为 0
- `/mnt/data` 正常
- 1474 个包，19 个 foreign
- Arch GRUB 第一启动
- Windows 保留

### 15:39–15:53 — 备份、Snapper

- `backup-manjaro-from-arch.sh`：只读挂载 Manjaro `@` / `@home`，
  备份 `/etc`、`/root`、`~/.config`、`~/.local`、主题到 `/mnt/data`。
- 结果：1.1G。
- `setup-snapper.sh`：
  - 每天开机后 5 分钟检查，每天最多一个 daily
  - 保留 7 daily、1 weekly、3 monthly
  - 每次 pacman 事务由 `snap-pac` 创建 pre/post
  - number 快照上限 20

### 16:00 — 环境快照

`（环境快照未公开）` 记录了当时的：

- 内核、桌面、NVIDIA
- 分区、挂载、fstab
- 包数量和服务
- Snapper 快照
- EFI 条目
- 系统配置

---

## 5. 观察与假设

### 观察 1：设备名不可靠

在 Manjaro 和 Live 里，两块 NVMe 的名字互换。所有按 `/dev/nvmeXnY`
写死的脚本都会在另一边出错。

→ 假设：UUID 是稳定身份。验证：`blkid -U` 在两个系统里都找到同一分区。

### 观察 2：SDDM 的配置目录不是“只读 *.conf”

备份文件 `99-arch.conf.bak.*` 被 SDDM 读取，覆盖了主配置。

→ 假设：SDDM 读取目录下所有文件。验证：移走备份后，`Current=sugar-dark`
生效，sugar-dark 加载。

### 观察 3：Qt5 主题需要 Qt5 QML 模块

`exit 127` 不是命令不存在，而是 Qt5 greeter 加载 QML 失败。

→ 假设：缺 `qt5-declarative`、`qt5-quickcontrols2`、`qt5-graphicaleffects`、
`qt5-svg`。验证：安装后 Qt5 greeter 可以加载。

### 观察 4：Plasma Bigscreen 的会话文件排序在前

`plasma-bigscreen-wayland.desktop` < `plasma.desktop`。

→ 假设：SDDM 默认选第一个会话。验证：`state.conf` 里保存的是
`plasma-bigscreen-wayland.desktop`；写 `plasma.desktop` 后正常。

### 观察 5：CoW 快照让“500G 数据迁移”只传了 200M

`@arch-home` 是 `@home` 的 CoW 快照。rsync 比较后只传了 204MB 新增/修改
文件，未变的 500G 共享块不复制。

→ 假设：btrfs 快照 + rsync 是低风险迁移方式。验证：`sync-home.log`。

### 观察 6：Timeshift 的 BTRFS 模式不适合自定义子卷名

Timeshift 默认认 `@` / `@home`，而 Arch 是 `@arch` / `@arch-home`。

→ 决定：Arch 用 Snapper，不强行改造 Timeshift。

---

## 6. 失败与修正（索引）

详细版见 `08-FAILURES-AND-FIXES.md`。这里只列索引：

1. `umount /mnt/btrfs: target is busy`
2. `pacstrap: invalid option -- '-'`
3. 慢镜像 + provider 交互
4. Live 里设备名变化 → squashfs 错误
5. Plasma Bigscreen 默认会话
6. 中文豆腐块
7. `loadkeys: cn` 无效
8. SDDM `sugar-dark` 不存在 → 内置主题
9. Qt5 greeter 退出 127
10. cups `.default` 文件冲突
11. `.bak` 被 SDDM 读取，主题被覆盖
12. `qt5-virtualkeyboard` 在 Arch 不存在
13. `systemd-resolved` 未启用导致 DNS 失败
14. 终端字体缺失（Hack Nerd / Maple Mono）
15. AUR 的 LCEDA / DaVinci 上游问题
16. 备份脚本路径 / `ls | tail` 的误判
17. Timeshift 与自定义子卷名不兼容

---

## 7. 结果

Arch 最终状态：

```
桌面      KDE Plasma 6.8.3，Wayland
内核      linux 7.3.6-arch1-1
显卡      nvidia-open 620.73.04，RTX 4080 Laptop
输入法    fcitx5 + 中文输入
字体      Noto CJK + Hack Nerd + Maple Mono NF CN
网络      NetworkManager + systemd-resolved
蓝牙      已配对
音频      PipeWire
打印      未配置打印机（Manjaro 里也没有）
同步      Syncthing active
快照      Snapper daily/weekly/monthly + snap-pac
启动      GRUB（Arch 第一），Windows 可启动
Manjaro   仍保留，一周后删除
```

未完成/手动：

- `lceda-pro-bin`：用户手动安装（上游污染）
- `davinci-resolve`：用户手动安装（上游污染）
- `lib32-libpng12`：AUR 失败，后续按需补
- `clash-party-bin`：包状态待确认
- GRUB / Plymouth 美化：以后做
- 打印机：如果不用可忽略

---

## 8. 教训

1. **UUID 比设备名可靠。**
2. **SDDM 会读 `sddm.conf.d` 下所有文件；备份要放到目录外。**
3. **Qt5 主题和 Qt6 主题不是一回事；`exit 127` 先看 QML 依赖。**
4. **不要相信“装完就完事”；要验证默认会话、字体、输入法、网络。**
5. **CoW 快照 + rsync 可以在不停机的情况下迁移大 home。**
6. **Timeshift 的 BTRFS 模式对自定义子卷名不友好；Snapper 更合适。**
7. **保留旧系统一周，比任何备份都让人安心。**
8. **日志要留在不会随系统死亡的地方：`/mnt/data`、笔记、备份归档。**

---

## 9. 留给未来

如果你在几年后打开这份笔记，先看：

- `notebook/13-FINAL-STATE.md`：当时的最终状态
- `notebook/11-BACKUP-AND-RESTORE.md`：备份在哪、怎么恢复
- `notebook/08-FAILURES-AND-FIXES.md`：为什么有这些奇怪的文件

如果你想复现这次迁移，不要直接复制脚本就开始。先读
`02-ARCHITECTURE.md` 和 `04-STORAGE-SUBVOLUMES.md`，确认你的分区、
子卷、UUID、EFI 布局与这里一致。**不要格式化整个 btrfs 分区。**

> 这次迁移最危险的不是命令，而是“以为已经修好了”。
> 每一次“好了”之后，都还有下一次观测。

---

## 10. 附录

- [01-TIMELINE.md](01-TIMELINE.md)
- [02-ARCHITECTURE.md](02-ARCHITECTURE.md)
- [03-BOOT-GRUB-SDDM.md](03-BOOT-GRUB-SDDM.md)
- [04-STORAGE-SUBVOLUMES.md](04-STORAGE-SUBVOLUMES.md)
- [05-PACKAGES.md](05-PACKAGES.md)
- [06-SYSTEM-CONFIG.md](06-SYSTEM-CONFIG.md)
- [07-PERSONALIZATION.md](07-PERSONALIZATION.md)
- [08-FAILURES-AND-FIXES.md](08-FAILURES-AND-FIXES.md)
- [09-SCRIPTS-CATALOG.md](09-SCRIPTS-CATALOG.md)
- [10-LOGS-AND-REPORTS.md](10-LOGS-AND-REPORTS.md)
- [11-BACKUP-AND-RESTORE.md](11-BACKUP-AND-RESTORE.md)
- [12-SNAPPER.md](12-SNAPPER.md)
- [13-FINAL-STATE.md](13-FINAL-STATE.md)
- [14-NEXT-STEPS.md](14-NEXT-STEPS.md)
- [../PUBLISHING.md](../PUBLISHING.md)
- [APPENDIX-A-UUIDS.md](APPENDIX-A-UUIDS.md)
- [APPENDIX-B-COMMANDS.md](APPENDIX-B-COMMANDS.md)
- [APPENDIX-C-FILE-TREE.md](APPENDIX-C-FILE-TREE.md)
- [APPENDIX-D-GLOSSARY.md](APPENDIX-D-GLOSSARY.md)
