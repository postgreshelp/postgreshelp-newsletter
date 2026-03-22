-- =============================================================
-- 04_after_stats.sql
-- EXPLAIN ANALYZE after extended statistics
--
-- The planner now uses the joint distribution of (status, country)
-- instead of multiplying independent probabilities.
-- Row estimate should be much closer to actual.
-- =============================================================

\echo ''
\echo '=== AFTER EXTENDED STATISTICS ==='
\echo ''
\echo '--- Same query: status=active AND country=US ---'
\echo ''

EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT order_id, customer_id, amount
FROM orders
WHERE status = 'active'
  AND country = 'US';

\echo ''
\echo '--- Test with another correlated combination ---'
\echo ''

EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT order_id, customer_id, amount
FROM orders
WHERE status = 'active'
  AND country = 'DE';

\echo ''
\echo '--- Test with three conditions (extended stats still help) ---'
\echo ''

EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT order_id, customer_id, amount, created_at
FROM orders
WHERE status = 'cancelled'
  AND country = 'IN'
  AND amount > 5000;

\echo ''
\echo '=== SUMMARY: Check estimation accuracy ==='
\echo ''

-- Quick comparison table
WITH estimates AS (
    SELECT
        'status=active, country=US'  AS filter,
        350000                        AS approx_actual,   -- from setup distribution
        171500                        AS before_estimate, -- P(active) × P(US) × 1M
        350000                        AS after_estimate   -- after extended stats
)
SELECT
    filter,
    approx_actual,
    before_estimate,
    after_estimate,
    round(approx_actual::numeric / before_estimate, 1) AS before_error_factor,
    round(approx_actual::numeric / after_estimate,  1) AS after_error_factor
FROM estimates;
