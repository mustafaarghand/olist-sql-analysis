# Olist E-Commerce Analysis (PostgreSQL)

Exploratory analysis of ~99,000 orders from Olist, a Brazilian e-commerce marketplace, using PostgreSQL. The project covers database design, data loading, and SQL analysis across 8 related tables, with a focus on delivery performance, customer satisfaction, and retention.

## Key Findings

**1. Late deliveries are strongly linked to negative reviews.**
About 8% of delivered orders arrived after their estimated delivery date. Those orders averaged **2.57 stars**, compared with **4.29 stars** for on-time orders. **54%** of late orders received a negative review (1–2 stars), versus **9.2%** of on-time orders, making late orders roughly **6× as likely** to be reviewed negatively. This is an association, not proof of causation; product type or seller could also play a role.

**2. Almost no customers come back.**
Of 96,096 unique customers, only 2,997 (**3.12%**) placed more than one order. About 97% of customers bought once and never returned, which points to a major retention problem.

**3. The business grew ~10× in one year, then leveled off.**
Delivered orders rose from 750 in January 2017 to roughly 7,000 per month by early 2018. The peak month was November 2017 (7,289 orders), driven by Black Friday. Volume plateaued at 6,000–7,000 orders per month through 2018.

**4. Top categories earn revenue in different ways.**
`health_beauty` led in revenue (R$1.26M). `bed_bath_table` had the most orders (9,417) but a low average item price (R$93), while `watches_gifts` had far fewer orders (5,624) but the highest average price (R$201). `health_beauty` was the only top category combining high volume with a mid-range price.

**5. São Paulo has the most customers but the lowest order value.**
São Paulo accounts for ~42% of customers (39,981) but has the lowest average order value (R$143). Remote northern and northeastern states, such as Paraíba (R$265), have the highest. Since order totals include freight and most sellers are near São Paulo, shipping costs are a likely explanation (to be tested; see Next Steps).

## Cohort Retention Analysis

Customers were grouped into cohorts by the month of their first purchase, then tracked over time (`sql/04_cohort_analysis.sql`).

**6. Retention is extremely low across every cohort.**
For the 2017 cohorts, the share of customers who ordered again one month later ranged from just **0.22% to 0.71%**, and never reached 1% at any point tracked (1, 2, 3, 6, or 12 months). No cohort retained meaningfully better than another; with percentages this small, month-to-month differences amount to a handful of customers and are mostly noise. The 12-month figure shows 0% for the September–December 2017 cohorts only because the data ends before those customers reach month 12 (right-censoring), not because nobody returned.

**7. The true repeat rate is closer to 2% than 3%.**
Among customers who placed a second order, the median gap was **28 days**, but the mean was **81 days**, a right-skewed distribution where a few late returners pull the average up. **31% of second orders came within one day of the first**, which most likely reflects customers splitting a single shopping session into separate orders rather than genuinely coming back. Excluding those, the real repeat rate falls to roughly 2%.

**8. A good first experience helps retention only slightly.**
Customers whose first order earned a 5-star review returned at **4.26%**, versus about **3.6%** for 1- and 2-star reviews. Customers whose first delivery was on time returned at **4.08%**, versus **3.31%** for late deliveries, about 23% higher in relative terms but under 1 percentage point in absolute terms. (These analyses use only cohorts through February 2018, so every customer had at least ~6 months to return.)

**Takeaway:** late deliveries strongly hurt *reviews* (6× more negative reviews), but only modestly affect *retention*, which is low even for customers with perfect experiences. This suggests Olist's retention problem is largely structural, for example customers treating it as a one-off marketplace, rather than caused mainly by bad first experiences. This is a hypothesis for further testing, not a proven conclusion.

## Data Notes

- **Customer IDs:** `customer_id` is generated per order, so one person can have several. `customer_unique_id` identifies the actual customer and is used for all retention analysis. Counting with `customer_id` would wrongly show zero repeat customers.
- **Review IDs:** `review_id` is not unique in the raw data, so the reviews table uses a composite primary key `(review_id, order_id)`.
- **Sparse early data:** 2016 has very few orders and November 2016 is missing entirely, so trend analysis starts in January 2017.
- All monetary values are in Brazilian reais (R$).

## Project Structure

```
olist-sql-project/
├── sql/
│   ├── 01_create_tables.sql   # Schema with primary and foreign keys
│   ├── 02_load_data.sql       # Loads the CSVs and checks row counts
│   ├── 03_exploration.sql     # Exploratory analysis queries
│   └── 04_cohort_analysis.sql # Cohort retention analysis
└── README.md
```

## How to Reproduce

1. Download the [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) from Kaggle and place the CSVs in a `data/` folder.
2. Install PostgreSQL, then from the project folder run:
   ```
   createdb -U postgres olist
   psql -U postgres -d olist -f sql/01_create_tables.sql
   psql -U postgres -d olist -f sql/02_load_data.sql
   ```
3. Run the queries in `sql/03_exploration.sql`, then `sql/04_cohort_analysis.sql` (create the view first).

## SQL Techniques Used

Multi-table joins, CTEs, views, aggregations, `CASE` expressions, conditional aggregation with `FILTER`, window functions (`ROW_NUMBER`, `LAG`, `MIN() OVER`, `SUM() OVER ()`), percentiles (`PERCENTILE_CONT`), date arithmetic, and schema design with primary, composite, and foreign keys.

## Next Steps

- Split order value into product price and freight by state to test the shipping-cost hypothesis.
- Run two-proportion z-tests in Python to confirm whether the retention differences in finding 8 are statistically significant.
- Build a customer-level feature table in SQL and use it to train a churn model in Python.
