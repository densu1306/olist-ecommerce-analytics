# ==========  CREATE GROUPING CUSTOMER TO ORDER WITH ONLY DELIVERED ORDERS =========
CREATE TEMP TABLE delivered_customer_orders AS (
  SELECT 
    customer_unique_id,
    order_id,
    SUM(price) AS order_price,
    MAX(order_purchase_timestamp) AS order_purchase_timestamp
  FROM olist_ecommerce.vw_customer_rfm
  WHERE order_status = 'delivered'
  GROUP BY customer_unique_id, order_id
);

# SELECT TOTAL UNIQUE CUSTOMER AND CUSTOMERS THAT HAVE DELIVERED ORDERS ON DATABASE
SELECT
  'Customers - All' AS segment,
  COUNT(DISTINCT customer_unique_id)
FROM olist_ecommerce.vw_customer_rfm
UNION ALL
SELECT
  'Customers - Delivered Orders' AS segment,
  COUNT(DISTINCT customer_unique_id)
FROM delivered_customer_orders;


# ======================== CREATE TEMP TABLE FOR CUSTOMER RFM =================================
CREATE TEMP TABLE delivered_customer_rfm AS (
  SELECT
    customer_unique_id,
    SUM(order_price) AS gmv,
    SUM(order_price) / SUM(SUM(order_price)) OVER() * 100 AS gmv_share,
    COUNT(order_id) AS frequency,
    TIMESTAMP_DIFF(
      TIMESTAMP_ADD(MAX(MAX(order_purchase_timestamp)) OVER(), INTERVAL 1 DAY),
      MAX(order_purchase_timestamp),
      DAY
    ) AS recency,
  FROM delivered_customer_orders
  GROUP BY customer_unique_id
);

# TRY TO VIEW THE CUSTOMER RFM
SELECT * FROM delivered_customer_rfm WHERE frequency > 1;
SELECT COUNT(customer_unique_id) FROM delivered_customer_rfm
UNION ALL
SELECT COUNT(customer_unique_id) FROM delivered_customer_rfm WHERE recency <= 365
UNION ALL
SELECT COUNT(customer_unique_id) FROM delivered_customer_rfm WHERE recency > 365;


# ------------------- CREATE CUSTOMER SCORECARD BASED ON RFM BUT ONLY ACTIVE OR RECENCY <= 365 -----------------
CREATE TEMP TABLE delivered_customer_scorecard AS (
  SELECT
    customer_unique_id,
    gmv_share,
    CASE 
      WHEN PERCENT_RANK() OVER (ORDER BY recency ASC) < 0.20 THEN 5  -- Top 20% newest (fewest days)
      WHEN PERCENT_RANK() OVER (ORDER BY recency ASC) < 0.40 THEN 4
      WHEN PERCENT_RANK() OVER (ORDER BY recency ASC) < 0.60 THEN 3
      WHEN PERCENT_RANK() OVER (ORDER BY recency ASC) < 0.80 THEN 2
      ELSE 1                                                             -- Bottom 20% oldest (closest to 365 days)
    END AS r_score,
    CASE 
        WHEN frequency = 1 THEN 1   -- 96.83% of customers (One-time buyers)
        WHEN frequency = 2 THEN 3   --  2.91% of customers (Verified repeat buyers)
        WHEN frequency = 3 THEN 4   --  0.21% of customers (Loyal repeat buyers)
        WHEN frequency >= 4 THEN 5  --  0.06% of customers (Super-loyal VIPs)
    END AS f_score,
    CASE 
      WHEN PERCENT_RANK() OVER (ORDER BY gmv ASC) < 0.20 THEN 1
      WHEN PERCENT_RANK() OVER (ORDER BY gmv ASC) < 0.40 THEN 2
      WHEN PERCENT_RANK() OVER (ORDER BY gmv ASC) < 0.60 THEN 3
      WHEN PERCENT_RANK() OVER (ORDER BY gmv ASC) < 0.80 THEN 4
      ELSE 5
    END AS m_score
  FROM delivered_customer_rfm
  WHERE recency <= 365
);

SELECT COUNT(*) FROM delivered_customer_scorecard;

# CREATE CUSTOMER SEGMENTATION
CREATE TEMP TABLE customer_segment AS (
  SELECT
    customer_unique_id,
    gmv_share,
    CASE
      WHEN r_score >= 4 AND f_score >= 3 AND m_score >= 4 THEN 'Champions'
      WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal Repeaters'
      WHEN r_score <= 2 AND f_score >= 3 THEN 'At-Risk Repeaters'
      WHEN r_score >= 3 AND f_score = 1 AND m_score >= 4 THEN 'Big-Ticket One-Timers'
      WHEN r_score >= 4 AND f_score = 1 AND m_score <= 3 THEN 'Promising New'
      WHEN r_score = 3 AND f_score = 1 AND m_score <= 3 THEN 'Needs Attention'
      ELSE 'Hibernating / Fading'
    END AS rfm_segment
  FROM delivered_customer_scorecard
);

SELECT COUNT(*) FROM delivered_customer_scorecard;
# SEE THE CUSTOMER SEGMENTATION
SELECT 
  rfm_segment,
  COUNT(customer_unique_id) AS total_customer,
  ROUND(COUNT(customer_unique_id) / (SELECT COUNT(customer_unique_id) FROM delivered_customer_rfm) * 100,2) AS total_customer_pct,
  ROUND(SUM(gmv_share), 2) AS gmv_share
FROM customer_segment
GROUP BY rfm_segment
UNION ALL
SELECT 
  'Churned / Dormant' AS rfm_segment,
  COUNT(customer_unique_id) AS total_customer,
  ROUND(COUNT(customer_unique_id) / (SELECT COUNT(customer_unique_id) FROM delivered_customer_rfm) * 100,2) AS total_customer_pct,
  ROUND(SUM(gmv_share), 2) AS gmv_share
FROM delivered_customer_rfm
WHERE recency > 365;
