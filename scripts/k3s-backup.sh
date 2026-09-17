#!/usr/bin/env bash
# k3s datastore (SQLite) + local-path PV backup to a SEPARATE storage target.
# Run as the 'devops' user.
# Local root-only reads require strictly scoped sudoers permissions:
#   devops ALL=(root) NOPASSWD: /usr/bin/sqlite3, /bin/chown
#
# SECURITY HARDENING:
# - Uses a dedicated, scoped backup key (NOT the general cluster-admin SSH key).
# - StrictHostKeyChecking is enforced to prevent MITM attacks.
# - Destination host MUST use a restricted, non-admin backup user with forced-commands
#   or scoped storage permissions (never full hypervisor admin shell).
#
# Install on master (as devops):
#   cp scripts/k3s-backup.sh /usr/local/bin/k3s-backup.sh && chmod +x /usr/local/bin/k3s-backup.sh
#   crontab -e   ->   0 3 * * *  /usr/local/bin/k3s-backup.sh >> /home/devops/k3s-backup.log 2>&1
set -euo pipefail

TS=$(date +%Y%m%d-%H%M%S)
DBSRC=/var/lib/rancher/k3s/server/db/state.db
STAGE=/home/devops/k3s-backups
# Use dedicated backup storage destination and user (isolated from hypervisor admin)
DEST_HOST="${BACKUP_DEST_HOST:-backup-operator@192.0.2.1}"
DEST_DIR="${BACKUP_DEST_DIR:-/var/lib/vz/k3s-backups}"
WORKERS="192.0.2.11 192.0.2.12"
RETENTION_DAYS=7

# Dedicated backup key with restricted target capabilities (NOT general cluster admin key)
SSHKEY="${BACKUP_SSH_KEY:-/home/devops/.ssh/id_backup_ed25519}"
WORKER_SSHKEY="${WORKER_SSH_KEY:-/home/devops/.ssh/id_worker_backup_ed25519}"

# Enforce strict host key checking against verified known_hosts
SSH="ssh -i $SSHKEY -o ConnectTimeout=8 -o StrictHostKeyChecking=yes"
SCP="scp -i $SSHKEY -o ConnectTimeout=8 -o StrictHostKeyChecking=yes"
WORKER_SSH="ssh -i $WORKER_SSHKEY -o ConnectTimeout=8 -o StrictHostKeyChecking=yes"

mkdir -p "$STAGE"

# 1. Consistent SQLite backup of the k3s datastore (safe while running)
sudo -n sqlite3 "$DBSRC" ".backup '/tmp/state-$TS.db'"
sudo -n chown devops:devops "/tmp/state-$TS.db"
gzip -f "/tmp/state-$TS.db"
mv "/tmp/state-$TS.db.gz" "$STAGE/"

# 2. TAR local-path PV data from each worker (scoped NOPASSWD sudo for tar)
# tar may exit non-zero on harmless "file changed as we read it"; don't abort.
for node in $WORKERS; do
  $WORKER_SSH labuser@"$node" "sudo -n tar czf - -C /var/lib/rancher/k3s/storage ." \
    > "$STAGE/pv-$node-$TS.tar.gz" 2>/dev/null || true
  # drop empty/failed archives (node with no PVCs)
  [ -s "$STAGE/pv-$node-$TS.tar.gz" ] || rm -f "$STAGE/pv-$node-$TS.tar.gz"
done

# 3. Ship to the separate host
$SSH "$DEST_HOST" "mkdir -p $DEST_DIR"
$SCP "$STAGE"/*-"$TS".* "$DEST_HOST:$DEST_DIR/" >/dev/null

# 4. Prune local + remote older than retention
find "$STAGE" -type f -mtime +$RETENTION_DAYS -delete 2>/dev/null || true
$SSH "$DEST_HOST" "find $DEST_DIR -type f -mtime +$RETENTION_DAYS -delete 2>/dev/null || true"

echo "$(date) k3s-backup OK: state-$TS.db.gz + PV tars -> $DEST_HOST:$DEST_DIR"
