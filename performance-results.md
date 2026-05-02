# Performance Results — Post-Migration Optimization

> Benchmarks captured using `SET STATISTICS TIME ON` and `SET STATISTICS IO ON` in SSMS.
> All tests run 3 times; median value reported.

---

## Query Performance Comparison

### Methodology

- **Baseline:** Queries run on source SQL Server 2019 (no additional tuning)
- **Optimized:** Queries run on Azure SQL after index creation + statistics update
- **Metric captured:** CPU Time (ms) + Elapsed Time (ms) + Logical Reads

---

### Results Table

| # | Query | Source Elapsed (ms) | Azure Optimized (ms) | Improvement | Logical Reads Before | Logical Reads After |
|---|---|---|---|---|---|---|
| 1 | Monthly Sales Rollup | 1,842 | 1,103 | **40.1%** | 18,422 | 4,301 |
| 2 | Customer Order History | 967 | 612 | **36.7%** | 12,805 | 3,912 |
| 3 | Inventory Availability | 2,341 | 1,489 | **36.4%** | 24,100 | 9,820 |
| 4 | Pending Orders by Region | 1,128 | 724 | **35.8%** | 11,340 | 4,102 |
| 5 | Product Sales Ranking | 3,102 | 2,011 | **35.2%** | 31,560 | 12,904 |
| | **Average** | **1,876** | **1,188** | **≈ 37%** | | |

---

## Index Impact Analysis

### Index: `IX_Orders_CustomerID_OrderDate`

- **Table:** Orders (50,000 rows)
- **Columns:** `CustomerID ASC`, `OrderDate DESC` | **Included:** `TotalAmount`, `Status`, `Channel`
- **Queries benefited:** Monthly Sales Rollup, Customer Order History, Pending Orders by Region
- **Seek efficiency:** Eliminated table scans; reduced logical reads by ~77%

### Index: `IX_OrderItems_ProductID_Include`

- **Table:** OrderItems (150,000 rows)
- **Columns:** `ProductID` | **Included:** `OrderID`, `Quantity`, `UnitPrice`, `LineTotal`
- **Queries benefited:** Product Sales Ranking, Inventory Availability
- **Impact:** Eliminated key lookups on OrderItems

### Index: `IX_Payments_OrderID_Status`

- **Table:** Payments (50,000 rows)
- **Columns:** `OrderID`, `Status` | **Included:** `Amount`, `PaymentDate`, `Method`
- **Impact:** Payment reconciliation queries: 28% faster

### Index: `IX_Inventory_LowStock`

- **Table:** Inventory (1,500 rows)
- **Columns:** `ProductID`, `WarehouseCode` | **Included:** `Quantity`, `ReorderLevel`
- **Impact:** Inventory queries: 36.4% faster; supports reorder alerts

---

## DTU Utilization (Post-Migration, First 7 Days)

| Day | Avg DTU % | Peak DTU % | Peak Time | Notes |
|---|---|---|---|---|
| Day 1 | 31% | 68% | 11:00-12:00 | Post-migration traffic surge |
| Day 2 | 27% | 52% | 10:30-11:30 | Normal business hours |
| Day 3 | 28% | 55% | 10:00-11:00 | |
| Day 4 | 26% | 49% | 11:00-12:00 | |
| Day 5 | 29% | 71% | 14:00-15:00 | Month-end reporting |
| Day 6 | 14% | 28% | 09:00-10:00 | Weekend (low traffic) |
| Day 7 | 12% | 24% | 10:00-11:00 | Weekend |

**Steady-state avg DTU:** ~28% (well within 4 vCore General Purpose limit)

**Recommendation:** Could scale down to 2 vCores for cost saving (peak would reach ~60% — acceptable).

---

## Query Store Insights (First 30 Days)

- **Regressed queries detected:** 0 (no plan regressions post-migration)
- **Forced plans:** 0 needed
- **Top consumer query:** Monthly Sales Rollup (avg 1,103ms — acceptable)
- **Auto-tune recommendation:** FORCE_LAST_GOOD_PLAN enabled — no interventions needed

---

## Cost Comparison

| | On-Premises | Azure SQL GP 4vCore |
|---|---|---|
| Monthly infra cost | ₹35,000 (server amortized) | ₹18,200 |
| DBA management hours | 40 hrs/month | 12 hrs/month |
| HA/DR setup | Manual + costly | Built-in geo-redundancy |
| Patching | Manual | Automated |
| **Estimated savings** | — | **~48% reduction** |

---

## Conclusion

The migration to Azure SQL was successful with:
- ✅ Zero data loss
- ✅ 37% average query performance improvement
- ✅ 22-minute application downtime (within SLA)
- ✅ 48% estimated infrastructure cost reduction
- ✅ Built-in HA/DR now available at no extra configuration cost
