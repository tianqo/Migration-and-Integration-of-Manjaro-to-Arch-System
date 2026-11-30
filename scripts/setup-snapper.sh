#!/usr/bin/env bash
# Run INSIDE Arch with sudo:
#   sudo bash ~/Documents/arch-migration/scripts/setup-snapper.sh
#
# Snapper policy:
#   - daily timeline snapshot (timer also runs 5 min after boot)
#   - weekly: keep 1
#   - monthly: keep 3
#   - snap-pac: pre/post snapshot around every pacman transaction
#   - number cleanup: keep at most 20 snap-pac/manual snapshots
set -euo pipefail

say() { printf '\n===== %s =====\n' "$*"; }
die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run with sudo"

say 'Install snapper and snap-pac'
pacman -S --needed --noconfirm snapper snap-pac

say 'Create root config'
if snapper -c root get-config >/dev/null 2>&1; then
  echo 'root config already exists'
else
  snapper -c root create-config /
fi

say 'Create home config'
if snapper -c home get-config >/dev/null 2>&1; then
  echo 'home config already exists'
else
  snapper -c home create-config /home
fi

set_policy() {
  local cfg="$1"
  snapper -c "$cfg" set-config \
    TIMELINE_CREATE=yes \
    TIMELINE_CLEANUP=yes \
    TIMELINE_LIMIT_HOURLY=0 \
    TIMELINE_LIMIT_DAILY=7 \
    TIMELINE_LIMIT_WEEKLY=1 \
    TIMELINE_LIMIT_MONTHLY=3 \
    TIMELINE_LIMIT_YEARLY=0 \
    NUMBER_CLEANUP=yes \
    NUMBER_LIMIT=20
}

say 'Apply policy to root and home'
set_policy root
set_policy home

say 'Run timeline snapshot shortly after boot'
mkdir -p /etc/systemd/system/snapper-timeline.timer.d
cat > /etc/systemd/system/snapper-timeline.timer.d/boot.conf <<'EOF'
[Timer]
OnBootSec=5min
EOF
systemctl daemon-reload

say 'Enable timers'
systemctl enable --now snapper-timeline.timer snapper-cleanup.timer

say 'Create initial protected snapshots'
snapper -c root create \
  --description "initial-arch" \
  --cleanup-algorithm number \
  --userdata important=yes || true

snapper -c home create \
  --description "initial-arch-home" \
  --cleanup-algorithm number \
  --userdata important=yes || true

say 'Status'
echo '--- root snapshots ---'
snapper -c root list
echo '--- home snapshots ---'
snapper -c home list
echo '--- timers ---'
systemctl list-timers --all --no-pager | grep -i snapper || true

say 'DONE'
echo 'Timeline: daily, keep 7; weekly, keep 1; monthly, keep 3.'
echo 'snap-pac: pre/post snapshots around pacman transactions.'
echo 'Test rollback/undo with: sudo snapper -c root list / sudo snapper -c root undochange'
