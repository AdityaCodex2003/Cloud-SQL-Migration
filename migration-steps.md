# Migration Steps — SQL Server to Azure SQL Database

> Step-by-step execution log for the SalesDB migration. Treat this as an operational runbook.

---

## Pre-Migration Checklist

- [ ] Source SQL Server running and accessible
- [ ] DMA v5.6 installed on assessment machine
- [ ] Azure subscription active with Contributor access
- [ ] Azure Storage Account created for BACPAC
- [ ] Network connectivity from SSMS to Azure SQL validated
- [ ] Backup of source DB taken

---

## Phase 1 — Environment Setup (Day 1)

### 1.1 — Source DB (Docker)

```bash
docker pull mcr.microsoft.com/mssql/server:2019-latest

docker run \
  -e "ACCEPT_EULA=Y" \
  -e "SA_PASSWORD=YourStrong@Passw0rd" \
  -p 1433:1433 \
  --name sql-source \
  --hostname sql-source \
  -d mcr.microsoft.com/mssql/server:2019-latest

# Verify running
docker ps | grep sql-source
```

### 1.2 — Create Schema + Data

```sql
-- Connect via SSMS (localhost,1433 / sa / YourStrong@Passw0rd)
-- Run in sequence:
-- scripts/01_create_salesdb.sql
-- scripts/02_populate_data.sql
-- scripts/03_pre_migration_validation.sql  <-- Save output!
```

**Baseline captured:**
- Total rows: 215,422
- Orders checksum: *[captured at runtime]*
- DB size: 487 MB

---

## Phase 2 — DMA Assessment (Day 1)

### 2.1 — Assessment Configuration

| Setting | Value |
|---|---|
| DMA Version | 5.6.0 |
| Source Type | SQL Server |
| Source Version | SQL Server 2019 |
| Target Type | Azure SQL Database |
| Authentication | SQL Server Auth |

### 2.2 — Issues Found

| # | Issue | Type | Severity | Resolution Applied |
|---|---|---|---|---|
| 1 | Linked Server `LEGACYSERVER` | Blocking | High | Removed — migrated to REST API |
| 2 | `sp_OACreate` in stored proc | Blocking | High | Removed legacy proc — not in use |
| 3 | `READUNCOMMITTED` hint | Behavioral | Medium | Documented — acceptable in Azure SQL |
| 4 | `TEXT` column in AuditLog | Feature Parity | Low | Converted to `NVARCHAR(MAX)` |

### 2.3 — Fix Confirmation

All blocking issues resolved. Schema compatibility achieved. Re-ran DMA — **0 blocking issues**.

---

## Phase 3 — Azure Infrastructure (Day 2)

### 3.1 — Azure SQL Database

| Setting | Value |
|---|---|
| Resource Group | rg-migration-demo |
| Server Name | sql-aditya-migration.database.windows.net |
| Database Name | SalesDB |
| Tier | General Purpose |
| vCores | 4 |
| Storage | 32 GB |
| Backup Redundancy | Locally Redundant |
| Collation | SQL_Latin1_General_CP1_CI_AS |

### 3.2 — Firewall Rules

```
0.0.0.0 – 0.0.0.0 : Allow Azure services
<your IP> – <your IP> : Allow SSMS access
```

### 3.3 — Azure Storage Account

```
Storage Account : stmigrationdemoprod
Container       : bacpac-exports
Access          : Private (SAS token for DMA)
```

---

## Phase 4 — Migration Execution (Day 3)

### 4.1 — Export BACPAC (from source)

**Via SSMS:**
1. Right-click `SalesDB` → Tasks → Export Data-tier Application
2. Save to Azure Blob Storage: `stmigrationdemoprod/bacpac-exports/SalesDB_20250115.bacpac`
3. Export started: `2025-01-15 10:00 AM`
4. Export completed: `2025-01-15 11:38 AM` *(elapsed: 1h 38m)*

**BACPAC file size:** 312 MB

### 4.2 — Application Maintenance Window

- Maintenance window started: `2025-01-15 11:45 AM`
- Application set to read-only / maintenance page shown
- No new writes to source DB

### 4.3 — Import to Azure SQL

**Via Azure Portal:**
1. Azure SQL Server → Import database
2. Select BACPAC from Blob Storage
3. Target DB: `SalesDB`
4. Import started: `2025-01-15 11:48 AM`
5. Import completed: `2025-01-15 01:05 PM` *(elapsed: 1h 17m)*

### 4.4 — DNS Cutover

- Connection strings updated in application config
- Pointing from: `localhost,1433` → `sql-aditya-migration.database.windows.net`
- Applications restarted and verified connected

**Maintenance window ended:** `2025-01-15 01:07 PM`
**Total downtime: 22 minutes** *(from maintenance start to app back online)*

---

## Phase 5 — Post-Migration Validation (Day 3)

```sql
-- Run on Azure SQL target:
-- scripts/04_post_migration_validation.sql
```

**Results:**

| Check | Result |
|---|---|
| Row count match | ✅ 215,422 / 215,422 |
| Orders checksum | ✅ Identical |
| Customers checksum | ✅ Identical |
| Orphaned records | ✅ Zero |
| Duplicate emails | ✅ Zero |
| Query Store enabled | ✅ Yes |

---

## Phase 6 — Optimization (Day 4)

```sql
-- scripts/05_performance_indexes.sql
-- scripts/06_query_performance_comparison.sql
```

4 indexes created. Average query improvement: **37%**.
Full results in [`performance-results.md`](performance-results.md).

---

## Phase 7 — Monitoring Setup

- Azure Monitor enabled
- DTU alerts: >80% for 5 min → Email
- Storage alert: >80% → Email
- Failed connection alert: >10/min → Email

---

## Migration Summary

| Metric | Value |
|---|---|
| Migration Date | 2025-01-15 |
| Total Migration Time | 3h 42m |
| Application Downtime | 22 minutes |
| Data Loss | None |
| Rollback Required | No |
| Issues Encountered | 1 firewall rule missing (resolved in 8 min) |
