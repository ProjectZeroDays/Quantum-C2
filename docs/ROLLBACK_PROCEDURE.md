# Quantum C2 — Standard Rollback Procedure

This document specifies the rollback procedures for containerized and native host deployments of Quantum C2 in authorized lab or enterprise operational environments.

---

## 1. Triggers for Immediate Rollback

Initiate rollback immediately if any of the following occur during or following deployment:
1. **Health check failures:** The healthcheck gate fails (`assert len(quantum_cli.ZERO_DAY_REGISTRY) >= 25` fails or exits non-zero).
2. **Crash loops:** The C2 WSGI listener crashes or cannot bind to the specified port.
3. **Data unsealing failure:** Decrypting existing `.gfy` files raises corruption errors (indicating key mismatch).
4. **Census or import failure:** Production modules fail verification gates.

---

## 2. Docker / Container Rollback Procedure

When deployed using Docker Compose:

### Step 1: Revert Image Tag
Edit `docker-compose.yml` (or use the previous commit/tag) to point to the known-good previous image:
```bash
# Example: roll back from v4.7.0 to v4.6.5
docker compose down
docker compose pull projectzerodays/quantum-c2:v4.6.5  # or checkout previous git tag
```

### Step 2: Restore Pre-Migration Data (If Database Migrated)
If a database schema change was applied during deployment, restore `qcli/` and `logs/` from the pre-deployment snapshot following [BACKUP_RESTORE_RUNBOOK.md](file:///home/antigravity/ProjectZeroDays/Quantum-C2/docs/BACKUP_RESTORE_RUNBOOK.md).

### Step 3: Start Previous Version
```bash
docker compose up -d
```

### Step 4: Validate Container Health
```bash
docker compose ps
docker compose logs --tail=50 quantum-c2
docker exec quantum-c2 python3 -c "import quantum_cli as q; assert len(q.ZERO_DAY_REGISTRY) >= 25; print('Health verified')"
```

---

## 3. Host / Systemd Native Rollback Procedure

For native host installations:

### Step 1: Stop Current Service
```bash
sudo systemctl stop quantum-c2
```

### Step 2: Rollback Git Checkout or Symlink
```bash
cd /opt/quantum-c2
git checkout <PREVIOUS_STABLE_COMMIT_OR_TAG>
```

### Step 3: Verify Integrity & Tests Locally
```bash
python3 scripts/placeholder_census.py
python3 scripts/endpoint_census.py
python3 -c "import quantum_cli; assert len(quantum_cli.ZERO_DAY_REGISTRY) >= 25"
```

### Step 4: Restart Service & Monitor
```bash
sudo systemctl start quantum-c2
sudo systemctl status quantum-c2
```

---

## 4. Post-Rollback Post-Mortem Checklist

- [ ] Capture service logs from failed deployment: `journalctl -u quantum-c2 -n 200 > rollback_failure.log`
- [ ] Confirm `logs/.lootkey` was NOT modified during the failed release
- [ ] Verify existing captured loot in `loot/` can be read
- [ ] Tag git branch `failed/<version>` for post-mortem investigation
- [ ] Document failed gates in `docs/LAUNCH_READINESS.md`
