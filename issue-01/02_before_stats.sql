-- =============================================================
-- 02_before_stats.sql
-- EXPLAIN ANALYZE before extended statistics
--
-- Watch the "rows=" estimates vs actual rows returned.
-- The planner assumes status and country are independent,
-- so it multiplies their individual selectivities:
--
--   P(status='active') ≈ 0.49  (49% of all rows are active)
--   P(country='US')    ≈ 0.35  (35% of all rows are US)
--   estimated = 1,000,000 × 0.49 × 0.35 ≈ 171,500
--
-- But the actual result is ~350,000 because US skews heavily active.
-- The planner is significantly off — and that causes bad plan choices.
-- =============================================================

\echo ''
\echo '=== BEFORE EXTENDED STATISTICS ==='
\echo ''
\echo '--- Query: status=active AND country=US ---'
\echo ''

EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT order_id, customer_id, amount
FROM orders
WHERE status = 'active'
  AND country = 'US';

\echo ''
\echo '--- Checking pg_stats for individual column statistics ---'
\echo ''

SELECT
    attname          AS column_name,
    n_distinct,
    correlation,
    array_length(most_common_vals::text::text[], 1) AS num_most_common_vals
FROM pg_stats
WHERE tablename = 'orders'
  AND attname IN ('status', 'country')
ORDER BY attname;

\echo ''
\echo '--- No extended statistics exist yet ---'
\echo ''

SELECT COUNT(*) AS extended_stats_count
FROM pg_statistic_ext
WHERE stxrelid = 'orders'::regclass;
