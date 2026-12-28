# Quantum C2 — Enterprise Backup & Restore Runbook

> **Standing Security Rule (Non-Negotiable):**  
> `logs/.lootkey` is **IMMUTABLE**. Deleting, editing, rotating, or regenerating it breaks every sealed `.gfy` artifact in `loot/`. Never delete, rotate, or regenerate `logs/.lootkey`.

---

## 1. Scope & Critical Data Assets

Quantum C2 maintains operational state across three primary directories:

| Asset | Path | Description | Criticality |
| :--- | :--- | :--- | :--- |
| **Loot Master Key** | `logs/.lootkey` | Master AES-256 key used to seal and unseal `.gfy` loot files. | **CRITICAL (Loss = permanent data loss)** |
| **Captured Loot** | `loot/` | Encrypted `.gfy` files and exfiltrated operator artifacts. | **HIGH** |
| **Event & Decision Logs** | `logs/` | `decisions.jsonl`, `mitre_map.json`, audit telemetry. | **HIGH** |
| **Database & Keys** | `qcli/` | SQLite database (`devices.db`), RSA keypairs (`priv.pem`, `pub.xml`). | **HIGH** |

---

## 2. Backup Procedures

### 2.1 Full Cold Backup (Filesystem / Volume Archive)

When performing routine maintenance or pre-upgrade snapshots:

```bash
# Set timestamp and backup destination
BACKUP_DATE=$(date -u +%Y%m%d_%H%M%SZ)
BACKUP_DIR="/var/backups/quantum-c2/${BACKUP_DATE}"
mkdir -p "${BACKUP_DIR}"

# 1. Archive logs (including the immutable .lootkey)
tar -czf "${BACKUP_DIR}/logs_${BACKUP_DATE}.tar.gz" logs/

# 2. Archive loot
tar -czf "${BACKUP_DIR}/loot_${BACKUP_DATE}.tar.gz" loot/

# 3. Archive qcli runtime state and database
tar -czf "${BACKUP_DIR}/qcli_${BACKUP_DATE}.tar.gz" qcli/

# 4. Generate SHA-256 verification manifest
cd "${BACKUP_DIR}" && sha256sum *.tar.gz > SHA256SUMS.txt
chmod 600 "${BACKUP_DIR}"/*
```

### 2.2 Docker Volume Backup

For containerized deployments using `docker-compose.yml`:

```bash
BACKUP_DATE=$(date -u +%Y%m%d_%H%M%SZ)
mkdir -p "/var/backups/quantum-c2/${BACKUP_DATE}"

# Backup loot volume
docker run --rm \
  -v quantum-c2_quantum_loot:/data:ro \
  -v "/var/backups/quantum-c2/${BACKUP_DATE}:/backup" \
  alpine:latest tar -czf "/backup/quantum_loot_${BACKUP_DATE}.tar.gz" -C /data .

# Backup logs volume
docker run --rm \
  -v quantum-c2_quantum_logs:/data:ro \
  -v "/var/backups/quantum-c2/${BACKUP_DATE}:/backup" \
  alpine:latest tar -czf "/backup/quantum_logs_${BACKUP_DATE}.tar.gz" -C /data .

# Compute hashes
cd "/var/backups/quantum-c2/${BACKUP_DATE}" && sha256sum *.tar.gz > SHA256SUMS.txt
```

---

## 3. Restoration Procedures

### 3.1 Verification of Integrity Before Restoration

Never restore an unverified archive. Always verify SHA-256 sums:

```bash
cd "/var/backups/quantum-c2/${RESTORE_DATE}"
sha256sum -c SHA256SUMS.txt
```

### 3.2 Restoration Steps

1. **Stop active services:**
   ```bash
   docker compose down
   # or for systemd:
   sudo systemctl stop quantum-c2
   ```

2. **Restore data directories:**
   ```bash
   # Extract to temporary staging first to verify contents
   mkdir -p /tmp/quantum_restore
   tar -xzf "/var/backups/quantum-c2/${RESTORE_DATE}/logs_${RESTORE_DATE}.tar.gz" -C /tmp/quantum_restore/
   tar -xzf "/var/backups/quantum-c2/${RESTORE_DATE}/loot_${RESTORE_DATE}.tar.gz" -C /tmp/quantum_restore/
   tar -xzf "/var/backups/quantum-c2/${RESTORE_DATE}/qcli_${RESTORE_DATE}.tar.gz" -C /tmp/quantum_restore/

   # Verify .lootkey presence in restored logs
   test -f /tmp/quantum_restore/logs/.lootkey || { echo "ERROR: .lootkey missing from backup!"; exit 1; }

   # Sync into place
   rsync -av /tmp/quantum_restore/logs/ ./logs/
   rsync -av /tmp/quantum_restore/loot/ ./loot/
   rsync -av /tmp/quantum_restore/qcli/ ./qcli/

   # Set strict owner and permission flags
   chmod 600 logs/.lootkey
   chmod 700 logs loot qcli
   rm -rf /tmp/quantum_restore
   ```

3. **Verify Restored Integrity & Unsealing:**
   ```bash
   # Execute self-check to confirm zero-day registry and grayfish unsealing function
   python3 -c "
   import quantum_cli as q
   assert len(q.ZERO_DAY_REGISTRY) >= 25
   print('Registry check: OK')
   assert q.GRAYFISH.key is not None
   print('Lootkey unsealing check: OK')
   "
   ```

4. **Restart Services:**
   ```bash
   docker compose up -d
   ```
