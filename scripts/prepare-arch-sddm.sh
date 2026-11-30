#!/usr/bin/env bash
# Run from Manjaro:
#   sudo bash ~/Documents/arch-migration/scripts/prepare-arch-sddm.sh
#
# Uses a chroot into @arch to:
#   - install the Qt5 QML modules needed by the sugar-dark SDDM theme
#   - move stale sddm.conf.d backups out of the config directory
#   - set the SDDM theme back to sugar-dark
#   - refresh the font cache
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"

M=/mnt/arch-prep
mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"
mkdir -p "$M"
mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" "$M"

RESOLV_BAK=""
cleanup() {
  set +e
  if [ -n "${RESOLV_BAK:-}" ] && { [ -e "$RESOLV_BAK" ] || [ -L "$RESOLV_BAK" ]; }; then
    rm -f "$M/etc/resolv.conf"
    cp -a "$RESOLV_BAK" "$M/etc/resolv.conf" 2>/dev/null
    rm -f "$RESOLV_BAK"
  fi
  umount -R "$M/run" 2>/dev/null
  umount -R "$M/sys" 2>/dev/null
  umount -R "$M/proc" 2>/dev/null
  umount -R "$M/dev" 2>/dev/null
  umount "$M" 2>/dev/null
}
trap cleanup EXIT

mount --bind /dev "$M/dev"
mount --bind /dev/pts "$M/dev/pts"
mount --bind /proc "$M/proc"
mount --bind /sys "$M/sys"
mount --bind /run "$M/run"

if [ -e "$M/etc/resolv.conf" ] || [ -L "$M/etc/resolv.conf" ]; then
  RESOLV_BAK=$(mktemp /tmp/arch-resolv.XXXXXX)
  cp -a "$M/etc/resolv.conf" "$RESOLV_BAK"
  rm -f "$M/etc/resolv.conf"
fi
cp -L /etc/resolv.conf "$M/etc/resolv.conf"

say 'Install Qt5 QML modules in @arch'
chroot "$M" /bin/bash -c '
set -euo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
pacman -Syy --noconfirm
pacman -S --needed --noconfirm \
  qt5-declarative \
  qt5-quickcontrols2 \
  qt5-graphicaleffects \
  qt5-svg
'

say 'Stub out Qt5 VirtualKeyboard component (no qt5-virtualkeyboard in Arch)'
VK="$M/usr/share/sddm/themes/sugar-dark/Components/VirtualKeyboard.qml"
if [ -f "$VK" ] && grep -q 'QtQuick.VirtualKeyboard' "$VK"; then
  cp -a "$VK" "$VK.qt5-orig"
  cat > "$VK" <<'EOF'
import QtQuick 2.11
Item {
    property bool activated: false
    property bool active: false
}
EOF
  chmod 644 "$VK"
  echo 'replaced VirtualKeyboard.qml with a no-op Item'
else
  echo 'VirtualKeyboard.qml already stubbed or missing'
fi
THEME_CONF="$M/usr/share/sddm/themes/sugar-dark/theme.conf.user"
grep -q '^ForceHideVirtualKeyboardButton=' "$THEME_CONF" 2>/dev/null || \
  echo 'ForceHideVirtualKeyboardButton="true"' >> "$THEME_CONF"

say 'Move sddm.conf.d backups out'
mkdir -p "$M/root/sddm-config-backups"
shopt -s nullglob
files=("$M"/etc/sddm.conf.d/*.bak.*)
if [ ${#files[@]} -gt 0 ]; then
  mv "${files[@]}" "$M/root/sddm-config-backups/"
  echo "moved ${#files[@]} file(s)"
else
  echo 'no backups found'
fi

say 'Set sugar-dark theme'
CONF="$M/etc/sddm.conf.d/99-arch.conf"
[ -f "$CONF" ] || die "missing $CONF"
mkdir -p "$M/root/sddm-config-backups"
cp -a "$CONF" "$M/root/sddm-config-backups/99-arch.conf.$(date +%Y%m%d-%H%M%S)"
if grep -q '^\[Theme\]' "$CONF"; then
  sed -i 's/^Current=.*/Current=sugar-dark/' "$CONF"
  grep -q '^CursorTheme=' "$CONF" || sed -i '/^\[Theme\]/a CursorTheme=breeze_cursors' "$CONF"
else
  printf '\n[Theme]\nCurrent=sugar-dark\nCursorTheme=breeze_cursors\n' >> "$CONF"
fi
awk '/^\[Theme\]/{f=1} f&&/^\[/{if($0!="[Theme]"){exit}} f{print}' "$CONF"

say 'Refresh font cache in @arch'
chroot "$M" fc-cache -f >/dev/null 2>&1 || echo 'fc-cache failed; run fc-cache -f after boot'

say 'DONE'
echo 'Reboot into Arch. sugar-dark should now load.'
echo 'If it still fails, boot Arch TTY and run:'
echo '  sudo sed -i "s/^Current=.*/Current=/" /etc/sddm.conf.d/99-arch.conf'
echo '  journalctl -b -u sddm --no-pager | tail -100'
