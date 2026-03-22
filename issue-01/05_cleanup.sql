-- =============================================================
-- 05_cleanup.sql
-- Removes everything created by the demo
-- =============================================================

DROP STATISTICS IF EXISTS stat_status_country;
DROP INDEX IF EXISTS idx_orders_status_country;
DROP TABLE IF EXISTS orders;

\echo 'Cleanup complete — all demo objects removed.'
