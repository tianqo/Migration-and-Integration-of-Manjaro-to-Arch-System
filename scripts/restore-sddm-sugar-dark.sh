#!/usr/bin/env bash
# Run INSIDE Arch with sudo:
#   sudo bash ~/Documents/arch-migration/scripts/restore-sddm-sugar-dark.sh
#
# sugar-dark is a Qt5 QML SDDM theme. Arch was missing the Qt5 QML modules,
# so the Qt5 greeter exited 127. Install them, clean stale backups out of
# /etc/sddm.conf.d, and set the theme back to sugar-dark.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

THEME=/usr/share/sddm/themes/sugar-dark
[ -d "$THEME" ] || die "missing theme directory $THEME"

say 'Install Qt5 QML modules needed by sugar-dark'
pacman -S --needed --noconfirm \
  qt5-declarative \
  qt5-quickcontrols \
  qt5-quickcontrols2 \
  qt5-graphicaleffects \
  qt5-svg \
  qt5-virtualkeyboard

say 'Move stale sddm.conf.d backups out of the config directory'
mkdir -p /root/sddm-config-backups
shopt -s nullglob
files=(/etc/sddm.conf.d/*.bak.*)
if [ ${#files[@]} -gt 0 ]; then
  mv "${files[@]}" /root/sddm-config-backups/
  echo "moved ${#files[@]} file(s)"
else
  echo 'no backups found'
fi

say 'Set SDDM theme to sugar-dark'
CONF=/etc/sddm.conf.d/99-arch.conf
[ -f "$CONF" ] || die "missing $CONF"
mkdir -p /root/sddm-config-backups
cp -a "$CONF" "/root/sddm-config-backups/99-arch.conf.$(date +%Y%m%d-%H%M%S)"
if grep -q '^\[Theme\]' "$CONF"; then
  sed -i 's/^Current=.*/Current=sugar-dark/' "$CONF"
  grep -q '^CursorTheme=' "$CONF" || sed -i '/^\[Theme\]/a CursorTheme=breeze_cursors' "$CONF"
else
  printf '\n[Theme]\nCurrent=sugar-dark\nCursorTheme=breeze_cursors\n' >> "$CONF"
fi
echo '--- theme section ---'
awk '/^\[Theme\]/{f=1} f&&/^\[/{if($0!="[Theme]"){exit}} f{print}' "$CONF"

say 'Check greeter binaries'
ls -l /usr/bin/sddm-greeter /usr/bin/sddm-greeter-qt6

say 'DONE'
echo 'Reboot now. If sugar-dark still fails, switch back with:'
echo '  sudo sed -i "s/^Current=.*/Current=/" /etc/sddm.conf.d/99-arch.conf'
echo 'and check: journalctl -b -u sddm --no-pager | tail -100'
