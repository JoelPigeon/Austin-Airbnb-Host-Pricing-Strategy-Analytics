-- Run in Amazon Athena after uploading data/listings_slim.csv to s3://YOUR-BUCKET/listings/
-- and data/reviews_slim.csv to s3://YOUR-BUCKET/reviews/  (one folder per table, one file per folder)
CREATE DATABASE IF NOT EXISTS airbnb;

CREATE EXTERNAL TABLE airbnb.listings (
  listing_id string, host_id string, room_type string, property_type string, zip_code string,
  latitude string, longitude string, accommodates string, bedrooms string, bathrooms string, beds string,
  amenity_count string, price string, minimum_nights string, availability_365 string,
  number_of_reviews string, reviews_ltm string, est_occupancy_days string, est_revenue_365 string,
  rating string, rating_cleanliness string, rating_location string, rating_value string,
  is_superhost string, host_listing_count string, license_listed string)
ROW FORMAT SERDE 'org.apache.hadoop.hive.serde2.OpenCSVSerde'
WITH SERDEPROPERTIES ('separatorChar' = ',', 'quoteChar' = '"')
LOCATION 's3://YOUR-BUCKET/listings/'
TBLPROPERTIES ('skip.header.line.count' = '1');

CREATE EXTERNAL TABLE airbnb.reviews (
  listing_id string, review_id string, review_date string, reviewer_id string)
ROW FORMAT SERDE 'org.apache.hadoop.hive.serde2.OpenCSVSerde'
WITH SERDEPROPERTIES ('separatorChar' = ',', 'quoteChar' = '"')
LOCATION 's3://YOUR-BUCKET/reviews/'
TBLPROPERTIES ('skip.header.line.count' = '1');

-- Sanity checks (expect 11111 and 652079)
SELECT COUNT(*) FROM airbnb.listings;
SELECT COUNT(*) FROM airbnb.reviews;
