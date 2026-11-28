-- SQLite CLI, from the directory with the two cleaned source CSVs and pilot SQL:
-- .import --csv listings_slim.csv listings
-- .import --csv reviews_slim.csv reviews
-- .read austin_pricing_pilot.sql
-- .read /path/to/austin_seasonal_pricing_pilot.sql
--
-- December 1–28, 2026. Historical review density uses calendar years 2024–2025.
-- The seasonal multiplier is ZIP-level December reviews/day over all reviews/day
-- among the original 24 pilot listings. Reviews stand in for relative demand.
DROP VIEW IF EXISTS temp.seasonal_pilot;
CREATE TEMP VIEW seasonal_pilot AS
WITH review_counts AS (
    SELECT p.zip_code, COUNT(DISTINCT r.review_id) AS all_reviews,
           COUNT(DISTINCT CASE WHEN SUBSTR(r.review_date, 6, 2) = '12'
                               THEN r.review_id END) AS december_reviews
    FROM pilot p
    JOIN reviews r ON CAST(r.listing_id AS TEXT) = CAST(p.listing_id AS TEXT)
    WHERE r.review_date >= '2024-01-01' AND r.review_date < '2026-01-01'
    GROUP BY p.zip_code
),
weights AS (
    SELECT *, (december_reviews / 62.0) / (all_reviews / 731.0) AS december_multiplier
    FROM review_counts
)
SELECT p.*, w.all_reviews, w.december_reviews, w.december_multiplier,
       MIN(1.0, p.baseline_booking_rate * COALESCE(w.december_multiplier, 1.0)) AS seasonal_booking_rate
FROM pilot p LEFT JOIN weights w USING (zip_code);

SELECT zip_code, COUNT(*) AS listings, MAX(all_reviews) AS historical_reviews,
       MAX(december_reviews) AS december_reviews,
       ROUND(MAX(december_multiplier), 3) AS december_multiplier,
       ROUND(AVG(28 * baseline_booking_rate), 2) AS original_nights_per_listing,
       ROUND(AVG(28 * seasonal_booking_rate), 2) AS adjusted_nights_per_listing
FROM seasonal_pilot GROUP BY zip_code ORDER BY zip_code;

-- Both price scenarios use the original increase arm and compare each listing
-- with its own unchanged-rate baseline. The original control arm stays at baseline.
WITH prices(markup) AS (VALUES (0.05), (0.10)),
losses(booking_loss) AS (VALUES (0.0), (0.05), (0.10), (0.15), (0.20)),
margins AS (
    SELECT markup, booking_loss,
           seasonal_booking_rate * (0.95 * rate - 40) AS base,
           seasonal_booking_rate * (0.95 * ROUND(rate * (1 + markup), 2) - 40) AS raised
    FROM seasonal_pilot CROSS JOIN prices CROSS JOIN losses
    WHERE arm = 'Increase'
)
SELECT ROUND(markup * 100) AS increase_pct,
       ROUND(booking_loss * 100) AS relative_booking_loss_pct,
       ROUND(AVG((1 - booking_loss) * raised - base), 2) AS profit_lift_per_available_night,
       ROUND(28 * SUM((1 - booking_loss) * raised - base), 2) AS profit_lift_28_days,
       ROUND(100 * (1 - SUM(base) / NULLIF(SUM(raised), 0)), 2) AS break_even_loss_pct
FROM margins GROUP BY markup, booking_loss ORDER BY booking_loss, markup;

SELECT COUNT(*) AS pilot_listings, COUNT(DISTINCT host_id) AS unique_pilot_hosts,
       ROUND(AVG(CASE WHEN arm = 'Control'
                      THEN seasonal_booking_rate * (0.95 * rate - 40) END), 2)
           AS control_profit_per_available_night
FROM seasonal_pilot;
