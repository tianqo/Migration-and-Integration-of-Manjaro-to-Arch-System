# 脱敏报告

- 来源：本机 `arch-migration` 目录
- 导出时间：2026-11-30T16:17:53+08:00
- 导出方式：`build-public-export.sh`（私有脚本，不随仓库发布）

## 已排除

- `snapshots/`：EFI 备份、home dotfiles
- `*.log`、`arch-diagnostics.txt`、`system-inventory.txt`、`sddm-journal.txt`
- `notebook/ENVIRONMENT-*.txt`
- `notebook/reports/`
- `notebook/FILE-TREE.txt`、`notebook/MANIFEST.sha256`
- `manjaro-proxy-candidates/`
- `sddm-config-backups/`
- `configs/` 里的字体/主题/图片
- `apply-yay-github-proxy.sh`、`find-manjaro-proxy-script.sh`

## 已替换

- 用户名、hostname、`/home/...`
- ESP / btrfs / swap / data UUID
- EFI GPT GUID
- MAC、SSID、蓝牙设备名
- 校园 DNS IP
- 机器序列号

## 校验

- `MANIFEST.sha256` 为公开导出重新生成
- `PUBLIC-FILE-TREE.txt` 为公开导出重新生成
- 扫描命令见 `PUBLISHING.md`
