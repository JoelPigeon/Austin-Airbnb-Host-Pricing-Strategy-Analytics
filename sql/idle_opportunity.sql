-- SQLite; python/run_opportunity.py registers the median aggregate.
CREATE TEMP VIEW population AS
SELECT *, CAST(NULLIF(price,'') AS REAL) AS rate,
 CAST(NULLIF(est_revenue_365,'') AS REAL) AS revenue,
 CAST(NULLIF(rating,'') AS REAL) AS score
FROM listings;

CREATE TEMP TABLE peers AS
SELECT zip_code, room_type, accommodates, COUNT(DISTINCT host_id) AS hosts,
 median(rate) AS peer_rate, median(revenue) AS peer_revenue,
 median(score) AS peer_rating, median(CAST(NULLIF(amenity_count,'') AS REAL)) AS peer_amenities,
 median(CAST(NULLIF(minimum_nights,'') AS REAL)) AS peer_minimum
FROM population WHERE revenue>0 AND CAST(reviews_ltm AS INTEGER)>0
GROUP BY zip_code,room_type,accommodates HAVING COUNT(DISTINCT host_id)>=10;

CREATE TEMP TABLE idle AS
SELECT p.*, b.peer_rate,b.peer_revenue,b.peer_rating,b.peer_amenities,b.peer_minimum,
 CASE WHEN CAST(availability_365 AS INTEGER)=0 THEN 'Closed calendar'
 WHEN CAST(number_of_reviews AS INTEGER)=0 THEN 'Never reviewed'
 WHEN score IS NULL OR rate IS NULL OR peer_rate IS NULL THEN 'Insufficient benchmark'
 WHEN rate>peer_rate THEN 'Open, priced above peers'
 ELSE 'Open, priced at or below peers' END AS segment
FROM population p LEFT JOIN peers b USING(zip_code,room_type,accommodates)
WHERE revenue=0;
