# Austin-Airbnb-Host-Pricing-Strategy-Analytics
```markdown
# Austin Airbnb Host Pricing Strategy & Analytics

Which Austin Airbnb hosts should receive pricing guidance first? I identified 318 open listings with zero estimated annual revenue whose nightly rates were above comparable active listings. Their median price premium was **71%**, making their hosts a priority group for testing pricing guidance.

[Explore the interactive Tableau dashboard](https://public.tableau.com/app/profile/yoel.han4998/viz/AustinAirbnbPricingMarketplaceAnalytics/WhichAustinAirbnbhostsshouldreceivepricingguidance)

**Tools:** SQL, AWS (S3 and Athena), SQLite, Tableau, Excel  
**Data:** 11,111 Austin listings and 652,079 reviews after removing duplicate review IDs. [Source: Inside Airbnb](https://insideairbnb.com/get-the-data/)

## How I selected the 318 listings

Of the 10,005 listings with an annual revenue estimate, 2,541 had an estimate of zero. I compared nightly prices by ZIP code, room type, and guest capacity, requiring at least 10 distinct active hosts per peer group. Active peers had positive estimated revenue and a review in the previous 12 months.

| Segment | Listings |
|---|---:|
| Never reviewed | 1,580 |
| Insufficient evidence for a benchmark | 354 |
| Open and priced above comparable listings | 318 |
| Open and priced at or below comparable listings | 289 |
| **Total** | **2,541** |

I prioritized the above-peer group because each host could receive a specific comparison with similar local listings. A live pilot would first confirm that the host wants bookings, then test whether sharing that comparison improves occupancy while preserving host payout.

## How I estimated the revenue opportunity

For each of the 318 listings, I calculated the median estimated annual revenue of its active peers. Those benchmarks summed to **$7.42 million**. The Tableau dashboard lets viewers change the share of that benchmark the listings might capture.

| Assumed share of peer revenue | Potential annual gross revenue |
|---|---:|
| 5% | $371,015 |
| 10% | $742,030 |

These figures describe scenarios. Actual revenue would depend on host participation, guest demand, and the effect of any pricing change. The source data estimates revenue from review activity.

## Separate simulation: When would a price increase pay off?

I tested a different pricing decision for active listings in ZIP codes 78702 and 78704. I selected one listing per host where a 10% rate increase would still leave the listing at or below its local peer median.

The SQL simulation assigned 12 of the 24 listings to a price-increase group and 12 to a control group. I used historical December review activity to estimate demand over 28 days, then compared the price-increase group with its own unchanged-price baseline. The model assumed a 5% fee and $40 in variable costs per booked night.

**A 10% price increase broke even at a 10.47% decline in booked nights.** That gives a future pilot a concrete decision threshold. The simulation tested hypothetical booking declines using historical data. No hosts changed prices as part of this project.

## SQL files

| File | Purpose |
|---|---|
| [00_athena_create_tables.sql](sql/00_athena_create_tables.sql) | Create Athena tables for the listing and review CSVs stored in S3 and check row counts. |
| [airbnb_austin_analysis.sql](sql/airbnb_austin_analysis.sql) | Explore the broader market, including pricing, host concentration, ZIP-level revenue, and review trends. |
| [idle_opportunity.sql](sql/idle_opportunity.sql) | Calculate local peer benchmarks and the exact 318-listing result. |
| [idle_opportunity_athena.sql](sql/idle_opportunity_athena.sql) | Run the host segmentation in Athena. Its approximate medians can produce slightly different counts. |
| [austin_pricing_pilot.sql](sql/austin_pricing_pilot.sql) | Select the 24-host simulation group and model price increases against baseline demand. |
| [austin_seasonal_pricing_pilot.sql](sql/austin_seasonal_pricing_pilot.sql) | Adjust demand for December and calculate the break-even booking decline. Run after the pilot selection script in the same SQLite session. |
```
