# PostgreSQL Extended Statistics — Production Simulation

A hands-on demo showing how **correlated columns fool the query planner** and how `CREATE STATISTICS` fixes it.

This simulation is the basis for the write-up in [PostgreSQL Production Digest](https://postgreshelp.com).

---

## The Problem

PostgreSQL's planner assumes column independence when estimating row counts.

If you filter on `status = 'active' AND country = 'US'`, it calculates:

```
estimated_rows = total_rows × P(status='active') × P(country='US')
```

But in real data, active users skew heavily toward certain countries.  
The planner doesn't know this — and picks a terrible execution plan because of it.

**Before extended stats:** planner estimates 176,511 rows — actual is 245,761 (1.39x off)  
**After extended stats:**  planner estimates 246,667 rows — actual is 245,761 (1.004x off — near perfect)

*Tested on PostgreSQL 18.1. On older versions (PG15/16) with more skewed data the gap is typically 10x–50x worse.*

---

## What You'll See

```
============================================================
 DEMO: PostgreSQL Extended Statistics
 Showing planner row estimation before and after
============================================================

[STEP 1] Creating orders table with 1,000,000 rows...
  → 70% of US orders are 'active'   (strong correlation)
  → Only 20% of non-US orders are 'active'

[STEP 2] Running EXPLAIN before extended statistics...

  Planner estimated rows : 176,511
  Actual rows returned   : 245,761
  Estimation error       : 1.39x off

[STEP 3] Creating extended statistics on (status, country)...
[STEP 4] Running ANALYZE to compute correlations...
[STEP 5] Running EXPLAIN after extended statistics...

  Planner estimated rows : 246,667
  Actual rows returned   : 245,761
  Estimation error       : 1.004x (near perfect)

============================================================
 RESULT: One command reduced estimation error from 1.39x to 1.004x
 On older PG versions with skewed data: typically 10x-50x improvement
============================================================
```

---

## Requirements

- PostgreSQL 12+ (extended statistics available since PG10, but `dependencies` type requires 12+)
- `psql` client
- Bash

Tested on PostgreSQL 18.

---

## Quick Start

```bash
psql -f 01_setup.sql

```

---

## What Each File Does

| File | Purpose |
|------|---------|
| `01_setup.sql` | Creates table + index + inserts 1M rows with realistic skew |
| `02_before_stats.sql` | EXPLAIN ANALYZE before extended statistics |
| `03_create_stats.sql` | CREATE STATISTICS + ANALYZE |
| `04_after_stats.sql` | EXPLAIN ANALYZE after — shows corrected estimates |
| `05_cleanup.sql` | Drops everything |
| `before-log.txt` | Sample output before (captured from real run) |
| `after-log.txt` | Sample output after (captured from real run) |

---

## The Key Commands

```sql
-- The fix: one line
CREATE STATISTICS stat_status_country (dependencies)
  ON status, country
  FROM orders;

ANALYZE orders;

-- Verify it worked
SELECT stxname, stxkeys, stxkind
FROM pg_statistic_ext;

```

---

## Why This Matters in Production

Extended statistics are **not created automatically**. Not by autovacuum. Not by ANALYZE. Not by anything.

You have to identify correlated column pairs yourself and create them manually.

Common pairs to check in your schema:
- `order_status` + `payment_method`
- `region` + `warehouse_id`  
- `user_type` + `subscription_plan`
- `country` + `currency`
- `device_type` + `os_version`

Any time two columns have a logical dependency in your domain, the planner is probably miscalculating cardinality for queries that filter on both.

---

## Known Issues / Notes

- **PG18 note**: PostgreSQL 18 has improved base statistics so estimation gaps are smaller than on PG15/16. Extended stats still matter for complex multi-join queries and heavily skewed datasets.
- **Results captured on**: PostgreSQL 18.1, 1M rows, standard VM.

---

## Related

- [PostgreSQL docs: Extended Statistics](https://www.postgresql.org/docs/current/planner-stats.html#PLANNER-STATS-EXTENDED)
- [pg_statistic_ext catalog](https://www.postgresql.org/docs/current/catalog-pg-statistic-ext.html)
- [PostgreSQL Production Digest](https://postgreshelp.com)

---

*Simulation by postgreshelp —*  
*postgreshelp.com | labs.postgreshelp.com*
