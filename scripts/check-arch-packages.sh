#!/usr/bin/env bash
# 在另一台 Arch 机器上运行：检查 native.txt 里的包在 Arch 官方仓库是否都存在
# 用法：bash check-arch-packages.sh /path/to/native.txt
set -uo pipefail

LIST="${1:-./native.txt}"
PREFIX="${2:-./arch-package-check}"

if [ ! -f "$LIST" ]; then
  echo "找不到清单：$LIST" >&2
  exit 1
fi

available=()
missing=()

while IFS= read -r pkg || [ -n "$pkg" ]; do
  [ -z "$pkg" ] && continue
  case "$pkg" in
    manjaro-*|mhwd-*|linux618*|grub-theme-manjaro|plymouth-theme-manjaro|\
    update-grub|install-grub|timeshift-autosnap-manjaro|linux-firmware-meta|\
    nvidia-driver-assistant)
      missing+=("$pkg")   # 明确是 Manjaro 专属，直接归入丢弃区
      continue
      ;;
  esac
  if pacman -Si "$pkg" >/dev/null 2>&1; then
    available+=("$pkg")
  else
    missing+=("$pkg")
  fi
done < "$LIST"

printf '%s\n' "${available[@]}" > "${PREFIX}.available.txt"
printf '%s\n' "${missing[@]}"   > "${PREFIX}.missing.txt"

echo "检查完成：可用 ${#available[@]} 个，需丢弃/另找 ${#missing[@]} 个"
echo "可用清单：${PREFIX}.available.txt"
echo "缺失清单：${PREFIX}.missing.txt"
echo
echo "===== 缺失（需丢弃或换 AUR） ====="
cat "${PREFIX}.missing.txt"
