#!/usr/bin/env bash
# 在另一台 Arch 机器上运行（需要 yay 或 paru 且能联网）：
# 检查 missing 清单里哪些在 AUR 能找到（自动跳过 Manjaro 专属包）
set -uo pipefail

LIST="${1:-./arch-package-check.missing.txt}"
PREFIX="${2:-./arch-aur-check}"

if [ ! -f "$LIST" ]; then
  echo "找不到清单：$LIST" >&2
  exit 1
fi

if command -v yay >/dev/null 2>&1; then
  AUR="yay -Si"
elif command -v paru >/dev/null 2>&1; then
  AUR="paru -Si"
else
  echo "需要在那台 Arch 机器上先装 yay 或 paru" >&2
  exit 1
fi

found=()
notfound=()

while IFS= read -r pkg || [ -n "$pkg" ]; do
  [ -z "$pkg" ] && continue
  case "$pkg" in
    grub-theme-manjaro|install-grub|linux-firmware-meta|linux618|linux618-nvidia-open|\
    manjaro-*|mhwd|mhwd-db|mkinitcpio-openswap|plymouth-theme-manjaro|\
    sddm-breath-theme|timeshift-autosnap-manjaro|udev-usb-sync|update-grub)
      continue
      ;;
  esac
  if $AUR "$pkg" >/dev/null 2>&1; then
    found+=("$pkg")
  else
    notfound+=("$pkg")
  fi
done < "$LIST"

printf '%s\n' "${found[@]}"    > "${PREFIX}.found.txt"
printf '%s\n' "${notfound[@]}" > "${PREFIX}.notfound.txt"

echo "AUR 检查完成：可装 ${#found[@]} 个，未找到 ${#notfound[@]} 个"
echo "可装：${PREFIX}.found.txt"
echo "未找到：${PREFIX}.notfound.txt"
echo
echo "===== AUR 未找到（需找替代或放弃） ====="
cat "${PREFIX}.notfound.txt"
