#!/usr/bin/env bash
# Run INSIDE Arch with sudo (the EFI backup directory is root-owned):
#   sudo bash ~/Documents/arch-migration/scripts/backup-arch-migration-folder.sh
#
# Archives the entire arch-migration folder to /mnt/data and writes a sha256.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo"; exit 1; }

SRC=/home/user/Documents/arch-migration
STAMP=$(date +%Y%m%d-%H%M%S)
OUT=/mnt/data/arch-migration-folder-backup-$STAMP.tar.zst
EXCLUDE=()

if [ "${1:-}" = "--without-notebook" ]; then
  OUT=/mnt/data/arch-migration-raw-backup-$STAMP.tar.zst
  EXCLUDE=(--exclude='arch-migration/notebook')
  echo "Raw mode: excluding notebook/"
fi

[ -d "$SRC" ] || { echo "missing $SRC"; exit 1; }
[ -d /mnt/data ] || { echo "/mnt/data is not mounted"; exit 1; }

echo "Archiving $SRC"
tar -I zstd -cpf "$OUT" "${EXCLUDE[@]}" -C /home/user/Documents arch-migration

echo "Computing sha256"
sha256sum "$OUT" > "$OUT.sha256"

chown 1000:1000 "$OUT" "$OUT.sha256" 2>/dev/null || true
chmod 600 "$OUT" "$OUT.sha256" 2>/dev/null || true

echo
ls -lh "$OUT" "$OUT.sha256"
echo
echo "Restore example:"
echo "  mkdir -p /tmp/restore && tar -I zstd -xpf $OUT -C /tmp/restore"
echo "  # then inspect /tmp/restore/arch-migration"
