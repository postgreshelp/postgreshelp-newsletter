-- =============================================================
-- 03_create_stats.sql
-- Create extended statistics and reanalyze
--
-- This tells PostgreSQL: "these two columns are correlated —
-- compute their joint distribution, not just individual stats."
--
-- The 'dependencies' kind tells the planner about functional
-- dependencies between columns (country → status pattern).
-- You can also use 'ndistinct' and 'mcv' (most common values).
-- =============================================================

\echo ''
\echo '=== CREATING EXTENDED STATISTICS ==='
\echo ''

-- Drop if exists (for re-runs)
DROP STATISTICS IF EXISTS stat_status_country;

-- Create extended statistics
-- 'dependencies' = capture correlation/dependency between columns
-- 'ndistinct'    = better estimate of distinct value combinations
-- 'mcv'          = most common value combinations
CREATE STATISTICS stat_status_country (dependencies, ndistinct, mcv)
    ON status, country
    FROM orders;

\echo '  → Extended statistics object created'
\echo ''

-- ANALYZE is required to actually compute the statistics
-- Just creating the object does nothing without this step
ANALYZE orders;

\echo '  → ANALYZE complete — planner now knows about correlation'
\echo ''

-- Verify the statistics were computed
\echo '--- Extended statistics object ---'
SELECT
    stxname     AS stats_name,
    stxkeys     AS column_numbers,
    stxkind     AS kinds_computed
FROM pg_statistic_ext
WHERE stxrelid = 'orders'::regclass;

