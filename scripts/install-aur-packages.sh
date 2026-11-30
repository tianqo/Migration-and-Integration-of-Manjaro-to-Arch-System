#!/usr/bin/env bash
# Run INSIDE Arch as the normal user user (NOT with sudo):
#   bash ~/Documents/arch-migration/scripts/install-aur-packages.sh
#
# Adds the archlinuxcn repo, installs yay, then installs the AUR/archlinuxcn
# packages from the Manjaro foreign list. Fonts are handled separately by
# migrate-terminal-fonts.sh, so the font packages are intentionally skipped.
set -uo pipefail

LOG=/home/user/Documents/arch-migration/install-aur.log
: > "$LOG"
exec > >(tee -a "$LOG") 2>&1

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -ne 0 ] || die "Run as user, not with sudo"

say 'Cache sudo credentials'
sudo -v || die "sudo failed"

say 'Ensure base-devel and git'
sudo pacman -S --needed --noconfirm base-devel git || die "base-devel/git failed"

say 'Add archlinuxcn repo'
if ! grep -q '^\[archlinuxcn\]' /etc/pacman.conf; then
  sudo cp -a /etc/pacman.conf "/etc/pacman.conf.bak.$(date +%Y%m%d-%H%M%S)"
  sudo tee -a /etc/pacman.conf >/dev/null <<'EOF'

[archlinuxcn]
Server = https://mirrors.ustc.edu.cn/archlinuxcn/$arch
SigLevel = Optional TrustAll
EOF
  echo 'repo added'
else
  echo 'repo already present'
fi

say 'Sync databases'
sudo pacman -Syy --noconfirm

say 'Install archlinuxcn keyring'
sudo pacman -S --needed --noconfirm archlinuxcn-keyring || \
  echo 'WARNING: archlinuxcn-keyring failed; continuing (SigLevel TrustAll is set)'

say 'Install yay'
if ! command -v yay >/dev/null 2>&1; then
  if ! sudo pacman -S --needed --noconfirm yay; then
    echo 'yay not in archlinuxcn; building from AUR'
    rm -rf /tmp/yay
    git clone https://aur.archlinux.org/yay.git /tmp/yay || die "git clone yay failed"
    ( cd /tmp/yay && makepkg -si --noconfirm ) || die "yay build failed"
  fi
fi
command -v yay >/dev/null 2>&1 || die "yay still missing"

say 'Install AUR/archlinuxcn packages'
PKGS=(
  # terminal/misc small packages
  gtk2
  kgamma
  neofetch
  konsave
  fcitx5-skin-ori-git
  rime-ice-git
  localsend
  hmcl
  envycontrol
  lib32-libcanberra
  lib32-libpng12
  libpng12
  # user applications
  clash-party-bin
  go-musicfox
  goose-desktop-bin
  lceda-pro-bin
  linuxqq
  open-wallpaper-engine
  shorin-proton-wrapper-git
  we-proton
  wechat-bin
  wps-office-365-edu
  davinci-resolve
)

FAILED=()
for p in "${PKGS[@]}"; do
  say "Package: $p"
  sudo -v >/dev/null 2>&1 || true
  if yay -S --needed --noconfirm "$p"; then
    echo "OK: $p"
  else
    echo "FAILED: $p"
    FAILED+=("$p")
  fi
done

say 'DONE'
if [ ${#FAILED[@]} -gt 0 ]; then
  echo "Failed packages (${#FAILED[@]}):"
  printf '  %s\n' "${FAILED[@]}"
else
  echo 'All requested packages installed.'
fi
echo "Log: $LOG"
echo
echo 'After this, reboot and verify the apps. fonts were already copied separately.'
echo 'If an app is missing from archlinuxcn and the AUR build failed, paste the log.'
