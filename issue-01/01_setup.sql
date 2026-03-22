-- =============================================================
-- 01_setup.sql
-- Creates the orders table with realistic correlated data
--
-- Correlation pattern (mirrors real production data):
--   US orders → 70% active   (high activity region)
--   IN orders → 60% active
--   GB orders → 50% active
--   DE orders → 40% active
--   Other     → 20% active
--
-- This correlation is what fools the planner when you filter
-- on both status AND country without extended statistics.
-- =============================================================

-- Clean slate
DROP TABLE IF EXISTS orders;
DROP INDEX IF EXISTS idx_orders_status;
DROP INDEX IF EXISTS idx_orders_country;
DROP INDEX IF EXISTS idx_orders_status_country;
DROP STATISTICS IF EXISTS stat_status_country;

-- Create table
CREATE TABLE orders (
    order_id     BIGSERIAL PRIMARY KEY,
    customer_id  INT NOT NULL,
    status       TEXT NOT NULL,   -- 'active', 'completed', 'cancelled', 'refunded'
    country      TEXT NOT NULL,   -- 'US', 'IN', 'GB', 'DE', 'FR', 'AU', 'CA', 'other'
    amount       NUMERIC(10,2) NOT NULL,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Insert 1,000,000 rows with realistic correlation
-- The key: status distribution varies significantly by country
INSERT INTO orders (customer_id, status, country, amount, created_at)
SELECT
    (random() * 100000)::INT AS customer_id,

    -- Status is CORRELATED with country
    CASE
        WHEN country_val = 'US' THEN
            CASE WHEN random() < 0.70 THEN 'active'
                 WHEN random() < 0.85 THEN 'completed'
                 WHEN random() < 0.95 THEN 'cancelled'
                 ELSE 'refunded' END
        WHEN country_val = 'IN' THEN
            CASE WHEN random() < 0.60 THEN 'active'
                 WHEN random() < 0.80 THEN 'completed'
                 WHEN random() < 0.95 THEN 'cancelled'
                 ELSE 'refunded' END
        WHEN country_val = 'GB' THEN
            CASE WHEN random() < 0.50 THEN 'active'
                 WHEN random() < 0.75 THEN 'completed'
                 WHEN random() < 0.92 THEN 'cancelled'
                 ELSE 'refunded' END
        WHEN country_val = 'DE' THEN
            CASE WHEN random() < 0.40 THEN 'active'
                 WHEN random() < 0.70 THEN 'completed'
                 WHEN random() < 0.90 THEN 'cancelled'
                 ELSE 'refunded' END
        ELSE
            -- All other countries: only 20% active
            CASE WHEN random() < 0.20 THEN 'active'
                 WHEN random() < 0.60 THEN 'completed'
                 WHEN random() < 0.85 THEN 'cancelled'
                 ELSE 'refunded' END
    END AS status,

    country_val AS country,
    round((random() * 9900 + 100)::NUMERIC, 2) AS amount,
    now() - (random() * interval '365 days') AS created_at

FROM (
    SELECT
        -- Country distribution: US is biggest market
        CASE
            WHEN r < 0.35 THEN 'US'
            WHEN r < 0.55 THEN 'IN'
            WHEN r < 0.67 THEN 'GB'
            WHEN r < 0.76 THEN 'DE'
            WHEN r < 0.83 THEN 'FR'
            WHEN r < 0.89 THEN 'AU'
            WHEN r < 0.94 THEN 'CA'
            ELSE 'other'
        END AS country_val
    FROM (
        SELECT random() AS r
        FROM generate_series(1, 1000000)
    ) rnd
) countries;

-- Create a composite index that the planner CAN use
-- (this makes the difference between seq scan and index scan visible)
CREATE INDEX idx_orders_status_country ON orders (status, country);

-- Initial analyze WITHOUT extended statistics
-- This is the baseline the planner uses — it doesn't know about correlation yet
ANALYZE orders;

-- Show what we created
SELECT
    status,
    country,
    COUNT(*) AS row_count,
    round(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY country), 1) AS pct_of_country
FROM orders
WHERE country IN ('US', 'IN', 'GB', 'DE')
GROUP BY status, country
ORDER BY country, status;