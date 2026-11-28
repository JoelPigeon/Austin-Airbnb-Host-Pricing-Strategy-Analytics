-- Run each statement individually. Athena uses approximate medians.
CREATE OR REPLACE VIEW airbnb.population AS
SELECT *, TRY_CAST(NULLIF(price,'') AS DOUBLE) AS rate,
 TRY_CAST(NULLIF(est_revenue_365,'') AS DOUBLE) AS revenue,
 TRY_CAST(NULLIF(rating,'') AS DOUBLE) AS score
FROM airbnb.listings;

CREATE OR REPLACE VIEW airbnb.peers AS
SELECT zip_code, room_type, accommodates, COUNT(DISTINCT host_id) AS hosts,
 approx_percentile(rate, 0.5) AS peer_rate, approx_percentile(revenue, 0.5) AS peer_revenue,
 approx_percentile(score, 0.5) AS peer_rating, approx_percentile(TRY_CAST(NULLIF(amenity_count,'') AS DOUBLE), 0.5) AS peer_amenities,
 approx_percentile(TRY_CAST(NULLIF(minimum_nights,'') AS DOUBLE), 0.5) AS peer_minimum
FROM airbnb.population WHERE revenue>0 AND TRY_CAST(reviews_ltm AS INTEGER)>0
GROUP BY zip_code,room_type,accommodates HAVING COUNT(DISTINCT host_id)>=10;

CREATE OR REPLACE VIEW airbnb.idle AS
SELECT p.*, b.peer_rate,b.peer_revenue,b.peer_rating,b.peer_amenities,b.peer_minimum,
 CASE WHEN TRY_CAST(availability_365 AS INTEGER)=0 THEN 'Closed calendar'
 WHEN TRY_CAST(number_of_reviews AS INTEGER)=0 THEN 'Never reviewed'
 WHEN score IS NULL OR rate IS NULL OR peer_rate IS NULL THEN 'Insufficient benchmark'
 WHEN rate>peer_rate THEN 'Open, priced above peers'
 ELSE 'Open, priced at or below peers' END AS segment
FROM airbnb.population p LEFT JOIN airbnb.peers b USING(zip_code,room_type,accommodates)
WHERE revenue=0;

SELECT segment, COUNT(*) AS listings, SUM(peer_revenue) AS full_peer_benchmark_usd FROM airbnb.idle GROUP BY segment ORDER BY listings DESC;
