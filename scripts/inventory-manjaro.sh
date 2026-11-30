#!/usr/bin/env bash
# Run from Manjaro:
#   sudo bash ~/Documents/arch-migration/scripts/inventory-manjaro.sh
#
# Writes a report to ~/Documents/arch-migration/system-inventory.txt
# describing the system-level bindings that may need to be migrated.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }

OUT=/home/user/Documents/arch-migration/system-inventory.txt
mkdir -p "$(dirname "$OUT")"
: > "$OUT"
exec > >(tee -a "$OUT") 2>&1

say 'System identity'
hostnamectl 2>/dev/null || true
localectl 2>/dev/null || true
timedatectl 2>/dev/null || true

say 'Disks and mounts'
lsblk -f
findmnt -R / -o TARGET,SOURCE,FSTYPE,OPTIONS | head -60

say 'EFI boot entries'
efibootmgr -v 2>/dev/null || true

say 'Enabled system services'
systemctl list-unit-files --state=enabled --no-pager --no-legend 2>/dev/null || true

say 'Enabled user services'
sudo -u user XDG_RUNTIME_DIR=/run/user/1000 \
  systemctl --user list-unit-files --state=enabled --no-pager --no-legend 2>/dev/null || true

say 'Timers'
systemctl list-timers --all --no-pager 2>/dev/null | head -40 || true

say 'Cron'
crontab -u user -l 2>/dev/null || true
find /var/spool/cron /etc/cron.d /etc/cron.daily /etc/cron.hourly /etc/cron.weekly /etc/cron.monthly \
  -maxdepth 1 -type f -printf '%p\n' 2>/dev/null || true

say 'Flatpak apps'
flatpak list --app --columns=application,origin 2>/dev/null || true
flatpak list --user --app --columns=application,origin 2>/dev/null || true

say 'NetworkManager'
ls -1 /etc/NetworkManager/system-connections 2>/dev/null || true
ls -1 /etc/NetworkManager/conf.d 2>/dev/null || true

say 'Bluetooth'
find /var/lib/bluetooth -maxdepth 2 -type d -printf '%p\n' 2>/dev/null || true

say 'Printing / Samba / SSH'
ls -1 /etc/cups 2>/dev/null || true
ls -1 /etc/samba 2>/dev/null || true
ls -1 /etc/ssh 2>/dev/null || true

say 'Kernel / udev / Xorg / system tuning'
for d in /etc/modprobe.d /etc/modules-load.d /etc/sysctl.d \
         /etc/security/limits.d /etc/systemd/logind.conf.d /etc/tmpfiles.d \
         /etc/udev/rules.d /etc/X11/xorg.conf.d; do
  echo "--- $d ---"
  ls -1 "$d" 2>/dev/null || true
done

say 'Optional system configs'
for f in /etc/tlp.conf /etc/thermald/thermal-conf.xml /etc/libinput/local-overrides.quirks \
         /etc/fonts/local.conf /etc/pipewire/pipewire.conf /etc/wireplumber/wireplumber.conf; do
  [ -e "$f" ] && echo "$f"
done

say 'Third-party / opt / local'
ls -1 /opt 2>/dev/null || true
find /usr/local -maxdepth 2 -mindepth 1 -printf '%p\n' 2>/dev/null | head -50 || true

say 'Desktop themes and fonts'
ls -1 /usr/share/sddm/themes 2>/dev/null || true
ls -1 /usr/share/plasma/look-and-feel 2>/dev/null || true
ls -1 /usr/share/icons 2>/dev/null || true
ls -1 /usr/share/themes 2>/dev/null || true
ls -1 /usr/share/fonts 2>/dev/null || true

say 'Packages: foreign (AUR/Manjaro)'
pacman -Qqem 2>/dev/null || true

say 'Packages: explicit native'
pacman -Qqen 2>/dev/null || true

say 'DONE'
chown 1000:1000 "$OUT" 2>/dev/null || true
echo "Report: $OUT"
