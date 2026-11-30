#!/usr/bin/env bash
# Run from Manjaro (not from the Live ISO):
#   sudo bash ~/Documents/arch-migration/scripts/fix-arch.sh
#
# What it fixes:
#   1. SDDM was defaulting to Plasma Bigscreen (the tile UI that looks like
#      Windows 8) because plasma-bigscreen's session file sorts first.
#   2. Chinese text was shown as boxes because noto-fonts-cjk was missing.
#   3. KEYMAP=cn is not a valid console keymap; switch to us.
#   4. fcitx5 input method was not installed in the new system.
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

BTRFS_UUID=<BTRFS-UUID>
ESP_UUID=<ESP-UUID>

BTRFS=$(blkid -U "$BTRFS_UUID" 2>/dev/null || true)
ESP=$(blkid -U "$ESP_UUID" 2>/dev/null || true)
[ -n "$BTRFS" ] && [ -e "$BTRFS" ] || die "cannot find btrfs by UUID $BTRFS_UUID"
[ -n "$ESP" ] && [ -e "$ESP" ] || die "cannot find ESP by UUID $ESP_UUID"
echo "btrfs=$BTRFS  esp=$ESP"

M=/mnt/arch
mountpoint -q "$M" && die "$M is already a mountpoint; unmount it first"

RESOLV_BAK=""
cleanup() {
  set +e
  umount "$M/etc/resolv.conf" 2>/dev/null
  if [ -n "${RESOLV_BAK:-}" ] && { [ -e "$RESOLV_BAK" ] || [ -L "$RESOLV_BAK" ]; }; then
    rm -f "$M/etc/resolv.conf"
    cp -a "$RESOLV_BAK" "$M/etc/resolv.conf" 2>/dev/null
    rm -f "$RESOLV_BAK"
  fi
  umount -R "$M/run" 2>/dev/null
  umount -R "$M/sys" 2>/dev/null
  umount -R "$M/proc" 2>/dev/null
  umount -R "$M/dev" 2>/dev/null
  umount "$M/boot/efi" 2>/dev/null
  umount "$M/home" 2>/dev/null
  umount "$M" 2>/dev/null
}
trap cleanup EXIT

say 'Mount @arch / @arch-home / ESP'
mkdir -p "$M"
mount -o subvol=@arch,compress=zstd:1,ssd "$BTRFS" "$M"
mkdir -p "$M/home" "$M/boot/efi"
mount -o subvol=@arch-home,compress=zstd:1,ssd "$BTRFS" "$M/home"
mount "$ESP" "$M/boot/efi"

mount --bind /dev "$M/dev"
mount --bind /dev/pts "$M/dev/pts"
mount --bind /proc "$M/proc"
mount --bind /sys "$M/sys"
mount --bind /run "$M/run"

# Give pacman inside the chroot working DNS without touching the host file.
if [ -e "$M/etc/resolv.conf" ] || [ -L "$M/etc/resolv.conf" ]; then
  RESOLV_BAK=$(mktemp /tmp/arch-resolv.XXXXXX)
  cp -a "$M/etc/resolv.conf" "$RESOLV_BAK"
  rm -f "$M/etc/resolv.conf"
fi
cp -L /etc/resolv.conf "$M/etc/resolv.conf"

REPORT=/home/user/Documents/arch-migration/fix-arch-report.txt
: > "$REPORT"

say 'Report: current state'
{
  echo "=== sddm 99-arch.conf ==="
  cat "$M/etc/sddm.conf.d/99-arch.conf" 2>/dev/null || echo "(missing)"
  echo "=== sddm state.conf ==="
  cat "$M/var/lib/sddm/state.conf" 2>/dev/null || echo "(missing)"
  echo "=== sessions ==="
  ls -1 "$M/usr/share/wayland-sessions" 2>/dev/null || true
  ls -1 "$M/usr/share/xsessions" 2>/dev/null || true
  echo "=== sddm themes ==="
  ls -1 "$M/usr/share/sddm/themes" 2>/dev/null || true
  echo "=== locale.conf ==="
  cat "$M/etc/locale.conf" 2>/dev/null || true
  echo "=== zh_CN in locale.gen ==="
  grep -E '^#?zh_CN' "$M/etc/locale.gen" 2>/dev/null || true
  echo "=== CJK fonts ==="
  find "$M/usr/share/fonts" -iname '*cjk*' 2>/dev/null | head -20 || true
  echo "=== vconsole.conf ==="
  cat "$M/etc/vconsole.conf" 2>/dev/null || true
  echo "=== mkinitcpio HOOKS ==="
  grep '^HOOKS' "$M/etc/mkinitcpio.conf" 2>/dev/null || true
  echo "=== fstab ==="
  cat "$M/etc/fstab" 2>/dev/null || true
  echo "=== bigscreen in user config ==="
  grep -ril bigscreen "$M/home/user/.config" 2>/dev/null | head -20 || true
} | tee -a "$REPORT"

say 'Write chroot repair script'
cat > "$M/root/fix-arch-chroot.sh" <<'INNER'
#!/usr/bin/env bash
set -euo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

echo "--- pacman sync ---"
pacman -Syy --noconfirm

echo "--- install CJK fonts and fcitx5 ---"
pacman -S --needed --noconfirm \
  noto-fonts-cjk \
  fcitx5 fcitx5-chinese-addons fcitx5-configtool fcitx5-qt fcitx5-gtk

echo "--- choose Plasma session ---"
SESSION=plasma.desktop
if [ ! -f "/usr/share/wayland-sessions/$SESSION" ]; then
  SESSION=$(ls /usr/share/wayland-sessions 2>/dev/null | grep -v bigscreen | head -1)
fi
[ -n "$SESSION" ] || { echo "No Wayland session found"; exit 1; }
echo "Using session: $SESSION"

STAMP=$(date +%Y%m%d-%H%M%S)
for f in /etc/sddm.conf.d/99-arch.conf /var/lib/sddm/state.conf \
         /etc/vconsole.conf /etc/mkinitcpio.conf; do
  [ -f "$f" ] && cp -a "$f" "$f.bak.$STAMP"
done

mkdir -p /etc/sddm.conf.d
cat > /etc/sddm.conf.d/99-arch.conf <<EOF
[General]
HaltCommand=/usr/bin/systemctl poweroff
RebootCommand=/usr/bin/systemctl reboot

[Users]
MaximumUid=60513
MinimumUid=1000
RememberLastUser=true
RememberLastSession=true

[Autologin]
Relogin=false
Session=$SESSION
User=
EOF

install -d -m 0755 /var/lib/sddm
cat > /var/lib/sddm/state.conf <<EOF
[Last]
Session=$SESSION
User=user
EOF
if ! id sddm >/dev/null 2>&1; then
  groupadd -r sddm 2>/dev/null || true
  useradd -r -g sddm -d /var/lib/sddm -s /usr/bin/nologin sddm 2>/dev/null || true
fi
if id sddm >/dev/null 2>&1; then
  chown sddm:sddm /var/lib/sddm /var/lib/sddm/state.conf
fi
chmod 0600 /var/lib/sddm/state.conf

echo "--- hide Plasma Bigscreen session ---"
if [ -f /usr/share/wayland-sessions/plasma-bigscreen-wayland.desktop ]; then
  mv /usr/share/wayland-sessions/plasma-bigscreen-wayland.desktop \
     /usr/share/wayland-sessions/plasma-bigscreen-wayland.desktop.disabled
fi

echo "--- console keymap: use us (cn does not exist) ---"
cat > /etc/vconsole.conf <<'EOF'
KEYMAP=us
EOF

echo "--- initramfs: drop consolefont hook ---"
if grep -q 'consolefont' /etc/mkinitcpio.conf; then
  sed -i 's/ consolefont//' /etc/mkinitcpio.conf
fi
mkinitcpio -P

echo "--- locale and font cache ---"
sed -i 's/^#zh_CN.UTF-8 UTF-8/zh_CN.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
fc-cache -f

echo "--- make sure the graphical session starts ---"
systemctl set-default graphical.target
systemctl enable sddm

echo "--- done ---"
INNER
chmod +x "$M/root/fix-arch-chroot.sh"

say 'Run repairs in chroot'
chroot "$M" /bin/bash /root/fix-arch-chroot.sh

say 'Report: after state'
{
  echo "=== sddm 99-arch.conf ==="
  cat "$M/etc/sddm.conf.d/99-arch.conf"
  echo "=== sddm state.conf ==="
  cat "$M/var/lib/sddm/state.conf"
  echo "=== sessions ==="
  ls -1 "$M/usr/share/wayland-sessions"
  echo "=== CJK fonts ==="
  find "$M/usr/share/fonts" -iname '*cjk*' | head -20
  echo "=== installed font/fcitx packages ==="
  chroot "$M" pacman -Q 2>/dev/null | grep -Ei 'noto-fonts-cjk|fcitx5' || true
  echo "=== zh_CN locale ==="
  chroot "$M" locale -a 2>/dev/null | grep -i '^zh_CN' || true
} | tee -a "$REPORT"

chown 1000:1000 "$REPORT" 2>/dev/null || true

say 'DONE'
echo "Report saved to: $REPORT"
echo "Now reboot and select Arch. SDDM should show the normal Plasma session."
