#!/usr/bin/env bash
# Run INSIDE Arch Linux as root:
#   sudo bash ~/Documents/arch-migration/scripts/install-arch-packages.sh
#
# Installs the packages from Manjaro that exist in the official Arch repos.
# It validates every name against the real Arch repos first, so Manjaro-only
# names (yay, archlinuxcn-*, ...) are reported instead of breaking the batch.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

LIST=/home/user/Documents/arch-migration/scripts/arch-package-check.available.txt
LOG=/home/user/Documents/arch-migration/install-packages.log
NOTIN=/home/user/Documents/arch-migration/install-packages-not-in-repos.txt
FAILED=/home/user/Documents/arch-migration/install-packages-failed.txt

[ -f "$LIST" ] || die "missing $LIST"
: >> "$LOG"
exec > >(tee -a "$LOG") 2>&1

say 'Enable multilib'
if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
  printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> /etc/pacman.conf
  echo 'multilib enabled'
else
  echo 'multilib already enabled'
fi

say 'Sync databases and upgrade the system'
pacman -Syy --noconfirm
pacman -Syu --noconfirm

say 'Install base-devel group, git, printing and sensors'
pacman -S --needed --noconfirm base-devel git cups cups-pdf lm_sensors

# These are intentionally skipped for the first pass:
#   grub-btrfs / timeshift : would add snapshot entries to the clean GRUB menu
#   plymouth / plymouth-kcm: we are not enabling a splash screen
#   yay                    : AUR helper, install after this script
#   archlinuxcn-keyring / archlinuxcn-mirrorlist-git: third-party repo
#   waywallen-display      : custom package, decide later
EXCLUDE='^(grub-btrfs|timeshift|plymouth|plymouth-kcm|yay|archlinuxcn-keyring|archlinuxcn-mirrorlist-git|waywallen-display|base-devel)$'

mapfile -t ALL < <(grep -vE "$EXCLUDE" "$LIST" | sed '/^[[:space:]]*$/d')
OK=()
BAD=()
for p in "${ALL[@]}"; do
  if pacman -Si "$p" >/dev/null 2>&1; then
    OK+=("$p")
  else
    BAD+=("$p")
  fi
done

say "Official-repo packages: ${#OK[@]}   Not in official repos: ${#BAD[@]}"
printf '%s\n' "${BAD[@]}" > "$NOTIN"
if [ "${#BAD[@]}" -gt 0 ]; then
  echo 'Not in official repos (handle later):'
  printf '  %s\n' "${BAD[@]}"
fi

say 'Install official packages (this can take a while)'
if ! pacman -S --needed --noconfirm "${OK[@]}"; then
  echo 'Batch install failed; retrying one package at a time...'
  : > "$FAILED"
  for p in "${OK[@]}"; do
    pacman -S --needed --noconfirm "$p" || echo "$p" >> "$FAILED"
  done
  echo "Failed packages are listed in $FAILED"
fi

say 'Enable services that Manjaro had enabled'
for s in \
  cronie.service \
  cups.socket cups.service \
  lm_sensors.service \
  ModemManager.service \
  systemd-resolved.service systemd-timesyncd.service \
  fstrim.timer \
  bluetooth.service NetworkManager.service sddm.service; do
  if systemctl cat "$s" >/dev/null 2>&1; then
    systemctl enable "$s" || true
  fi
done
for s in \
  nvidia-persistenced.service \
  nvidia-suspend.service nvidia-resume.service \
  nvidia-hibernate.service nvidia-suspend-then-hibernate.service \
  nvidia-powerd.service; do
  if systemctl cat "$s" >/dev/null 2>&1; then
    systemctl enable "$s" || true
  fi
done

say 'Point /etc/resolv.conf at systemd-resolved (same as Manjaro)'
ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf

say 'DONE'
for f in "$LOG" "$NOTIN" "$FAILED"; do
  [ -e "$f" ] && chown 1000:1000 "$f" 2>/dev/null || true
done
echo "Log:              $LOG"
echo "Not in repos:     $NOTIN"
[ -f "$FAILED" ] && echo "Failed one-by-one: $FAILED"
echo
echo 'Next: install the AUR helper and the remaining packages, then reboot.'
