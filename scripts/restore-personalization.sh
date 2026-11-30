#!/usr/bin/env bash
# Run INSIDE Arch as the normal user user (NOT with sudo):
#   bash ~/Documents/arch-migration/scripts/restore-personalization.sh
#
# Applies the personalization that came from the Manjaro home:
#   wallpaper waves.png, ArcDark colors, oxygen Plasma style, Tela-dark icons.
set -uo pipefail

say() { printf '\n===== %s =====\n' "$*"; }

WALL=/home/user/Pictures/waves.png

say 'Wallpaper'
if [ -f "$WALL" ]; then
  plasma-apply-wallpaperimage "$WALL" && echo "OK: $WALL" || echo "FAILED: wallpaper"
else
  echo "missing $WALL"
fi

say 'Color scheme'
plasma-apply-colorscheme ArcDark && echo 'OK: ArcDark' || echo 'FAILED: ArcDark'

say 'Plasma desktop theme'
plasma-apply-desktoptheme oxygen && echo 'OK: oxygen' || echo 'FAILED: oxygen'

say 'Icon theme'
kwriteconfig6 --file kdeglobals --group Icons --key Theme Tela-dark \
  && echo 'OK: Tela-dark' || echo 'FAILED: Tela-dark'
kbuildsycoca6 >/dev/null 2>&1 || true

say 'Cursor theme'
plasma-apply-cursortheme breeze_cursors && echo 'OK: breeze_cursors' || true

say 'Font cache'
fc-cache -f >/dev/null 2>&1 && echo 'OK: fc-cache' || true

say 'Check terminal fonts'
fc-list | grep -iE 'Hack Nerd Font Mono|Maple Mono NF CN' | head -5 || \
  echo 'terminal fonts not found; run migrate-terminal-fonts.sh from Manjaro'

say 'DONE'
echo 'Wallpaper/colors should apply immediately.'
echo 'If icons or Plasma style did not change, log out and back in once.'
