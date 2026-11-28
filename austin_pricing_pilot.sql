-- SQLite. Import listings_slim.csv with its header into a table named listings.
-- Example in the sqlite3 CLI: .import --csv listings_slim.csv listings
-- Then run: .read austin_pricing_pilot.sql
-- Estimates use a shared 28-night window and an annualized booking proxy.
DROP VIEW IF EXISTS temp.pilot;
CREATE TEMP VIEW pilot AS
WITH priced AS (
    SELECT listing_id, host_id, zip_code, property_type, bedrooms, accommodates,
           CAST(price AS REAL) AS rate, CAST(est_occupancy_days AS REAL) AS nights,
           CAST(rating AS REAL) AS score, CAST(reviews_ltm AS INTEGER) AS recent_reviews
    FROM listings
    WHERE CAST(zip_code AS TEXT) IN ('78702', '78704')
      AND room_type = 'Entire home/apt' AND CAST(price AS REAL) > 0
      AND NULLIF(host_id, '') IS NOT NULL
      AND NULLIF(bedrooms, '') IS NOT NULL
),
peer_hosts AS (
    SELECT a.listing_id, b.host_id, AVG(b.rate) AS peer_rate
    FROM priced a JOIN priced b
      ON a.zip_code = b.zip_code AND a.property_type = b.property_type
     AND a.bedrooms = b.bedrooms AND a.accommodates = b.accommodates
     AND a.host_id <> b.host_id
    WHERE a.score >= 4.8 AND a.recent_reviews > 0 AND a.nights BETWEEN 1 AND 365
    GROUP BY a.listing_id, b.host_id
),
ranked_peers AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY listing_id ORDER BY peer_rate, host_id) AS pos,
           COUNT(*) OVER (PARTITION BY listing_id) AS peers
    FROM peer_hosts
),
benchmarks AS (
    SELECT listing_id, AVG(peer_rate) AS median_rate
    FROM ranked_peers
    WHERE peers >= 10 AND pos IN ((peers + 1) / 2, (peers + 2) / 2)
    GROUP BY listing_id
),
eligible AS (
    SELECT p.*, median_rate,
           ROW_NUMBER() OVER (PARTITION BY host_id ORDER BY listing_id) AS host_listing
    FROM priced p JOIN benchmarks USING (listing_id)
    WHERE ROUND(rate * 1.10, 2) <= median_rate AND rate * 0.95 > 40
),
ordered AS (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY zip_code ORDER BY
        ((CAST(host_id AS INTEGER) * 48271 + 20261125) % 2147483647), host_id
    ) AS sample_order
    FROM eligible WHERE host_listing = 1
)
SELECT listing_id, host_id, zip_code, rate, ROUND(rate * 1.10, 2) AS raised_rate,
       median_rate, nights / 365.0 AS baseline_booking_rate,
       CASE WHEN sample_order % 2 = 1 THEN 'Increase' ELSE 'Control' END AS arm
FROM ordered WHERE sample_order <= 12;

-- Arm balance and modeled profit per available night (USD).
SELECT zip_code, arm, COUNT(*) AS hosts, ROUND(AVG(rate), 2) AS baseline_rate,
       ROUND(100 * AVG(baseline_booking_rate), 1) AS baseline_booking_pct
FROM pilot GROUP BY zip_code, arm ORDER BY zip_code, arm;

WITH scenarios(relative_booking_loss) AS (VALUES (0.0), (0.05), (0.10), (0.15), (0.20)),
outcomes AS (
    SELECT relative_booking_loss, arm,
           baseline_booking_rate * (0.95 * rate - 40) AS baseline,
           baseline_booking_rate * CASE WHEN arm = 'Increase'
               THEN (1 - relative_booking_loss) * (0.95 * raised_rate - 40)
               ELSE (0.95 * rate - 40) END AS modeled
    FROM pilot CROSS JOIN scenarios
)
SELECT ROUND(100 * relative_booking_loss) AS booking_loss_pct,
       ROUND(AVG(CASE WHEN arm = 'Control' THEN modeled END), 2) AS control_profit_per_night,
       ROUND(AVG(CASE WHEN arm = 'Increase' THEN modeled END), 2) AS increase_profit_per_night,
       ROUND(AVG(CASE WHEN arm = 'Increase' THEN modeled - baseline END), 2) AS baseline_adjusted_lift,
       ROUND(28 * SUM(CASE WHEN arm = 'Increase' THEN modeled - baseline ELSE 0 END), 2)
           AS total_increase_arm_lift_28_days
FROM outcomes GROUP BY relative_booking_loss ORDER BY relative_booking_loss;

SELECT ROUND(100 * (1 - SUM(baseline_booking_rate * (0.95 * rate - 40))
                         / SUM(baseline_booking_rate * (0.95 * raised_rate - 40))), 2)
       AS break_even_relative_booking_loss_pct
FROM pilot WHERE arm = 'Increase';
