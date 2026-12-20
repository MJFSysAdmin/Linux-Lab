# Immutable WORM Backup Architecture & Centralized Console

## 1. Architecture Overview
Enterprise-grade backup and disaster recovery pipeline designed with client-side encryption, deduplication, immutable object storage, and a centralized web management console:

* **Storage Target (`BACKUP01` — `10.10.50.10`):** MinIO S3-compatible object storage running over TLS (`9000/tcp`) with **S3 Object Lock (`COMPLIANCE` mode, 7-day retention)** and an **append-only IAM policy** (`restic-client`) that denies object deletion and bucket policy modification.
* **Backup Engine (`Restic`):** Client-side AES-256 encryption and block-level deduplication pushing incremental-forever snapshots into isolated repository prefixes (`/linux01`, `/iam01`).
* **Orchestration (`systemd` Timers):** Staggered daily automated runs (`02:30 AM` on `LINUX01`, `02:45 AM` on `IAM01`) with randomized jitter and low I/O priority (`IOSchedulingClass=idle`).
* **Management & Granular Restore UI (`Backrest`):** Containerized web console on `BACKUP01:9898` providing unified visibility across nodes, snapshot history, deduplication metrics, and browser-based file/database dump downloads.

## 2. Transactional Database Consistency (`IAM01`)
To avoid backing up hot PostgreSQL data directories (`pgdata`) in an inconsistent state, `restic-worm-backup.service` invokes `/usr/local/sbin/iam01-pre-backup.sh` via `ExecStartPre` prior to repository ingestion:

1. Executes `pg_dumpall --clean --if-exists` inside `guac-postgres` (Apache Guacamole) and `iam-postgres` (Keycloak).
2. Writes consistent SQL dumps (`guac-postgres.sql`, `iam-postgres.sql`) to `/var/backups/iam01-db` (`0700` permissions).
3. Excludes raw `pgdata` / `postgres-data` volumes during Restic backup while capturing `/etc`, `/opt`, `/srv`, and `/var/backups/iam01-db`.

## 3. Disaster Recovery (DR) Verification
End-to-end recovery drills validated:
* **Immutability Enforcement:** Direct deletion attempts and Restic lock removals return `Access Denied` from MinIO until the 7-day `COMPLIANCE` retention window expires.
* **Granular & Out-of-Place Restore:** Verified snapshot restoration of `/var/backups/iam01-db` (`guac-postgres.sql` and `iam-postgres.sql`) and granular file browsing via Backrest.

## 4. Security Hygiene
* Repository encryption keys (`RESTIC_PASSWORD`) and S3 credentials reside exclusively in root-owned `/etc/restic/worm.env` (`0600`) on each host and are backed up out-of-band in HashiCorp Vault (`IAM01`).
* No credentials, `.env` files, or private TLS keys are tracked in Git.

## 5. Console & Snapshot Verification Evidence

* **Centralized Repository & Snapshot Browser (`LINUX01` & `IAM01`):**
  ![Backrest Console Overview](assets/plus06-Backrest-MinioS3-01.png)

* **Granular PostgreSQL Dump & File Inspection (`/var/backups/iam01-db`):**
  ![Backrest DB & File Snapshot Browser](assets/plus06-Backrest-MinioS3-02.png)
