-- Airbnb Austin analysis (Inside Airbnb scrape dated 2026-09-19)
-- Tables: listings (11,111 rows), reviews (652,079 rows). Every column is a string (as in Athena),
-- so numbers are cast with TRY_CAST. Runs unchanged in Amazon Athena and DuckDB.

-- Q1 Market mix: how is supply split by room type, and what does each type charge?
SELECT room_type,
       COUNT(*) AS listings,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_listings,
       ROUND(approx_percentile(TRY_CAST(price AS double), 0.5), 0) AS median_price,
       ROUND(AVG(TRY_CAST(est_revenue_365 AS double)), 0) AS avg_est_revenue
FROM listings
GROUP BY room_type
ORDER BY listings DESC;

-- Q2 Host concentration: how much of the market is run by multi-listing hosts?
SELECT CASE WHEN TRY_CAST(host_listing_count AS integer) = 1 THEN '1) 1 listing'
            WHEN TRY_CAST(host_listing_count AS integer) <= 4 THEN '2) 2-4 listings'
            WHEN TRY_CAST(host_listing_count AS integer) <= 19 THEN '3) 5-19 listings'
            ELSE '4) 20+ listings' END AS host_tier,
       COUNT(*) AS listings,
       COUNT(DISTINCT host_id) AS hosts,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_listings,
       ROUND(100.0 * SUM(TRY_CAST(est_revenue_365 AS double))
             / SUM(SUM(TRY_CAST(est_revenue_365 AS double))) OVER (), 1) AS pct_of_est_revenue
FROM listings
GROUP BY 1
ORDER BY 1;

-- Q3 Neighborhood (ZIP) pricing and revenue, ZIPs with 50+ listings
SELECT zip_code,
       COUNT(*) AS listings,
       ROUND(approx_percentile(TRY_CAST(price AS double), 0.5), 0) AS median_price,
       ROUND(AVG(TRY_CAST(rating AS double)), 2) AS avg_rating,
       ROUND(SUM(TRY_CAST(est_revenue_365 AS double)) / 1000000, 2) AS est_revenue_millions
FROM listings
GROUP BY zip_code
HAVING COUNT(*) >= 50
ORDER BY est_revenue_millions DESC;

-- Q4 Superhost vs non-superhost: ratings, price, estimated occupancy and revenue
SELECT CASE WHEN is_superhost = '1' THEN 'Superhost' ELSE 'Not superhost' END AS host_type,
       COUNT(*) AS listings,
       ROUND(AVG(TRY_CAST(rating AS double)), 2) AS avg_rating,
       ROUND(approx_percentile(TRY_CAST(price AS double), 0.5), 0) AS median_price,
       ROUND(AVG(TRY_CAST(est_occupancy_days AS double)), 1) AS avg_est_occupied_days,
       ROUND(AVG(TRY_CAST(est_revenue_365 AS double)), 0) AS avg_est_revenue
FROM listings
GROUP BY 1
ORDER BY 1 DESC;

-- Q5 Revenue concentration: share of estimated revenue earned by each 10% slice of listings
WITH ranked AS (
  SELECT TRY_CAST(est_revenue_365 AS double) AS rev,
         NTILE(10) OVER (ORDER BY TRY_CAST(est_revenue_365 AS double) DESC) AS decile
  FROM listings
  WHERE TRY_CAST(est_revenue_365 AS double) IS NOT NULL
)
SELECT decile,
       COUNT(*) AS listings,
       ROUND(100.0 * SUM(rev) / SUM(SUM(rev)) OVER (), 1) AS pct_of_est_revenue
FROM ranked
GROUP BY decile
ORDER BY decile;

-- Q6 Review volume by year and room type (JOIN of reviews to listings; reviews are a demand proxy)
SELECT year(CAST(r.review_date AS date)) AS review_year,
       l.room_type,
       COUNT(*) AS reviews
FROM reviews r
JOIN listings l ON r.listing_id = l.listing_id
WHERE year(CAST(r.review_date AS date)) >= 2015
GROUP BY 1, 2
ORDER BY 1, 2;

-- Q7 Inactive listings (no reviews in the last 12 months) by host tier
SELECT CASE WHEN TRY_CAST(host_listing_count AS integer) = 1 THEN '1) 1 listing'
            WHEN TRY_CAST(host_listing_count AS integer) <= 4 THEN '2) 2-4 listings'
            WHEN TRY_CAST(host_listing_count AS integer) <= 19 THEN '3) 5-19 listings'
            ELSE '4) 20+ listings' END AS host_tier,
       COUNT(*) AS listings,
       SUM(CASE WHEN TRY_CAST(reviews_ltm AS integer) = 0 THEN 1 ELSE 0 END) AS no_reviews_12m,
       ROUND(100.0 * SUM(CASE WHEN TRY_CAST(reviews_ltm AS integer) = 0 THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_inactive
FROM listings
GROUP BY 1
ORDER BY 1;

-- Q8 License number listed, by host tier
SELECT CASE WHEN TRY_CAST(host_listing_count AS integer) = 1 THEN '1) 1 listing'
            WHEN TRY_CAST(host_listing_count AS integer) <= 4 THEN '2) 2-4 listings'
            WHEN TRY_CAST(host_listing_count AS integer) <= 19 THEN '3) 5-19 listings'
            ELSE '4) 20+ listings' END AS host_tier,
       COUNT(*) AS listings,
       ROUND(100.0 * SUM(CASE WHEN license_listed = '1' THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_with_license_listed
FROM listings
GROUP BY 1
ORDER BY 1;

-- Q9 Rating band vs price and estimated occupancy
SELECT CASE WHEN TRY_CAST(rating AS double) >= 4.8 THEN '1) 4.8-5.0'
            WHEN TRY_CAST(rating AS double) >= 4.5 THEN '2) 4.5-4.79'
            WHEN TRY_CAST(rating AS double) >= 4.0 THEN '3) 4.0-4.49'
            ELSE '4) below 4.0' END AS rating_band,
       COUNT(*) AS listings,
       ROUND(approx_percentile(TRY_CAST(price AS double), 0.5), 0) AS median_price,
       ROUND(AVG(TRY_CAST(est_occupancy_days AS double)), 1) AS avg_est_occupied_days
FROM listings
WHERE TRY_CAST(rating AS double) IS NOT NULL AND TRY_CAST(price AS double) IS NOT NULL
GROUP BY 1
ORDER BY 1;

-- Q10 Minimum-stay mix: how much supply is effectively monthly rental?
SELECT CASE WHEN TRY_CAST(minimum_nights AS integer) >= 30 THEN '4) 30+ nights'
            WHEN TRY_CAST(minimum_nights AS integer) >= 7 THEN '3) 7-29 nights'
            WHEN TRY_CAST(minimum_nights AS integer) >= 2 THEN '2) 2-6 nights'
            ELSE '1) 1 night' END AS min_stay,
       COUNT(*) AS listings,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_listings
FROM listings
WHERE TRY_CAST(minimum_nights AS integer) IS NOT NULL
GROUP BY 1
ORDER BY 1;
