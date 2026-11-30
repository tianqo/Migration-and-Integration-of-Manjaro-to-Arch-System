# 发布与脱敏规则

这个仓库只公开**文字、脚本和模板**，不公开机器副本。

## 绝不提交

- `snapshots/`（EFI、home dotfiles）
- 原始日志（MAC、序列号、SSID、IP、路径）
- `manjaro-proxy-candidates/`（可能含订阅/凭据）
- `sddm-config-backups/`
- `configs/` 里的字体/主题/图片
- 浏览器配置、密钥、token
- 任何 `.tar.zst` 备份

## 占位符

- `<ESP-UUID>`、`<BTRFS-UUID>`、`<SWAP-UUID>`、`<DATA-UUID>`
- `<SERIAL>`、`<MACHINE-ID>`
- `<MAC>`、`<WIFI-SSID>`、`<BT-DEVICE>`
- `<DNS-IP>`
- `/home/user`

## 流程

1. 复制到独立的 `public-export/`，不要在原目录 `git add .`
2. 脱敏
3. `grep` 扫描：UUID、MAC、序列号、SSID、`/home/`、用户名
4. 先推私有仓库
5. 审查后再 public

## 扫描示例

```bash
grep -RInE \
  '([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}|SERIAL|<BTRFS-UUID>|/home/[a-z]' \
  .
```

真实值不要写进扫描命令，避免二次泄露。

## 如果误推

- 立刻转 private
- 用 `git filter-repo` 重写历史
- 轮换所有可能泄露的密钥
