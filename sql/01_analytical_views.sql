# 1 Create view for sales logistics analysis
CREATE OR REPLACE VIEW `data-portfolio-515209.olist_ecommerce.vw_sales_logistics_master` AS
SELECT
  o.order_id, oi.order_item_id, c.customer_unique_id, o.order_status, o.order_purchase_timestamp,
  c.customer_state, c.customer_city, s.seller_state, p.product_category_name,
  oi.price, oi.freight_value, (oi.price + oi.freight_value) AS total_item_value,
  ore.review_score,
  TIMESTAMP_DIFF(o.order_delivered_customer_date, o.order_purchase_timestamp, DAY) AS delivery_days,
  TIMESTAMP_DIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date, DAY) AS delay_days,
  CASE
    WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date THEN 1
    WHEN o.order_delivered_customer_date IS NOT NULL THEN 0
    ELSE NULL
  END AS is_late
FROM olist_ecommerce.orders AS o 
LEFT JOIN olist_ecommerce.order_items AS oi 
  ON o.order_id = oi.order_id
LEFT JOIN olist_ecommerce.products AS p 
  ON oi.product_id = p.product_id 
LEFT JOIN olist_ecommerce.customers AS c 
  ON o.customer_id = c.customer_id 
LEFT JOIN olist_ecommerce.sellers AS s 
  ON oi.seller_id = s.seller_id
LEFT JOIN olist_ecommerce.order_reviews AS ore 
  ON o.order_id = ore.order_id;

# 2. Create view for seller score card analysis
CREATE OR REPLACE VIEW `data-portfolio-515209.olist_ecommerce.vw_seller_scorecard` AS
WITH order_milestones AS (
  SELECT
    order_id,
    order_status,
    FORMAT(
      '%d-%d-%d',
      IF(order_approved_at IS NOT NULL, 1, 0),
      IF(order_delivered_carrier_date IS NOT NULL, 1, 0),
      IF(order_delivered_customer_date IS NOT NULL, 1, 0)
  ) AS milestone_code,
  TIMESTAMP_DIFF(order_delivered_customer_date, order_purchase_timestamp, DAY) AS delivery_days,
  TIMESTAMP_DIFF(order_delivered_customer_date, order_estimated_delivery_date, DAY) AS delay_days,
  CASE
    WHEN order_delivered_customer_date > order_estimated_delivery_date THEN 1
    WHEN order_delivered_customer_date IS NOT NULL THEN 0
    ELSE NULL
  END AS is_late
  FROM olist_ecommerce.orders
)
SELECT
  s.seller_id, s.seller_state,
  oi.order_id, oi.price, oi.freight_value,
  ore.review_score,
  o.order_status,
  o.milestone_code,
  o.delivery_days, o.delay_days, o.is_late
FROM olist_ecommerce.sellers AS s
LEFT JOIN olist_ecommerce.order_items AS oi
  ON oi.seller_id = s.seller_id
LEFT JOIN olist_ecommerce.order_reviews AS ore
  ON ore.order_id = oi.order_id
LEFT JOIN order_milestones AS o
  ON o.order_id = oi.order_id;

# 3. Create view for vw_seller_summary
CREATE OR REPLACE VIEW `data-portfolio-515209.olist_ecommerce.vw_seller_summary` AS
WITH seller_orders AS (
  SELECT 
    seller_id,
    order_id,
    MAX(seller_state) AS seller_state,
    SUM(price) AS total_order_price,
    MAX(order_status) AS order_status,
    MAX(review_score) AS review_score,
    MAX(milestone_code) AS milestone_code,
    MAX(is_late_handover) AS is_late_handover,
    MAX(is_late_delivery) AS is_late_delivery
  FROM olist_ecommerce.vw_seller_scorecard
  GROUP BY seller_id, order_id
), seller_scorecard AS (
SELECT 
  seller_id,
  MAX(seller_state) as seller_state,
  COUNT(order_id) AS total_orders,
  ROUND(
    COUNT(order_id) * 100.0 / SUM(COUNT(order_id)) OVER (),
    3
  ) AS order_share_pct,
  ROUND(SUM(IF(order_status='delivered', total_order_price, 0)), 3) AS total_revenue,
  ROUND(
    SUM(IF(order_status='delivered', total_order_price, 0)) * 100.0 / SUM(SUM(IF(order_status='delivered', total_order_price, 0))) OVER (),
    3
  ) AS revenue_share_pct,
  ROUND(SAFE_DIVIDE(SUM(IF(order_status='delivered', total_order_price, 0)), COUNTIF(order_status='delivered')), 3) AS average_order_value,
  ROUND(AVG(IF(order_status='delivered', review_score, NULL)), 3) AS mean_review_score,
  ROUND(APPROX_QUANTILES(IF(order_status='delivered', review_score, NULL), 3)[OFFSET(1)], 2) AS median_review_score,
  SUM(IF(order_status='delivered', review_score, NULL)) AS sum_review_score,
  COUNT(IF(order_status='delivered', review_score, NULL)) AS review_count,
  ROUND(
    SAFE_DIVIDE(COUNTIF(order_status='canceled'), COUNT(order_id)) * 100, 
    3
  ) AS order_cancelation_pct,
  COUNTIF(order_status='canceled') as order_cancelation_count,
  ROUND(
    SAFE_DIVIDE(COUNTIF(order_status='unavailable'), COUNT(order_id)) * 100, 
    3
  ) AS order_unavailable_pct,
  COUNTIF(order_status='unavailable') as order_unavailable_count,
  ROUND(AVG(is_late_handover) * 100, 3) AS late_handover_pct,
  SUM(is_late_handover) AS late_handover_count,
  ROUND(AVG(is_late_delivery) * 100, 3) AS late_delivery_pct,
  SUM(is_late_delivery) AS late_delivery_count,
  COUNTIF(milestone_code='0-0-0') AS pre_approval_stage,
  COUNTIF(milestone_code='1-0-0') AS approved_not_shipped_stage,
  COUNTIF(milestone_code='1-1-0') AS shipped_pre_delivered_stage,
  COUNTIF(milestone_code='1-1-1') AS delivered_stage,
  ROW_NUMBER() OVER (ORDER BY SUM(IF(order_status='delivered', total_order_price, 0)) DESC) AS seller_revenue_rank,
  ROW_NUMBER() OVER (ORDER BY COUNT(order_id) DESC) AS seller_volume_rank
FROM seller_orders
GROUP BY seller_id
)
SELECT
  *,
  CASE
    WHEN total_orders <= 10 THEN 'O1 (<=10 Orders)'
    WHEN total_orders <= 70 THEN 'O2 (11–70 Orders)'
    ELSE 'O3 (>70 Orders)'
  END AS volume_tier,
  CASE
    WHEN seller_revenue_rank <= CEIL(COUNT(*) OVER() * 0.01) THEN 'R1 (Top 1%)'
    WHEN seller_revenue_rank <= CEIL(COUNT(*) OVER() * 0.05) THEN 'R2 (Top 1–5%)'
    WHEN seller_revenue_rank <= CEIL(COUNT(*) OVER() * 0.10) THEN 'R3 (Top 5–10%)'
    ELSE 'B (Bottom 90%)'
  END AS revenue_tier,
  CASE
    WHEN total_orders > 10 AND (
      mean_review_score < 3.25
      OR late_handover_pct > 33.3
      OR order_cancelation_pct > 8.7
    ) THEN 1
    ELSE 0
  END AS is_risk_seller
FROM seller_scorecard;

# 4. Create view for customer_rfm analysis
CREATE OR REPLACE VIEW `data-portfolio-515209.olist_ecommerce.vw_customer_rfm` AS
SELECT
  c.customer_unique_id, c.customer_state,
  o.order_id, o.order_status,o.order_purchase_timestamp,
  oi.price, oi.freight_value, (oi.price + oi.freight_value) AS total_spend,
  TIMESTAMP_DIFF(
    TIMESTAMP_ADD(MAX(o.order_purchase_timestamp) OVER(), INTERVAL 1 DAY),
    o.order_purchase_timestamp,
    DAY
  ) AS days_since_last_purchase
FROM olist_ecommerce.customers AS c 
LEFT JOIN olist_ecommerce.orders AS o 
  ON o.customer_id = c.customer_id
LEFT JOIN olist_ecommerce.order_items AS oi 
  ON oi.order_id = o.order_id;

# 5. Create view for vw.customer_rfm_summary
CREATE OR REPLACE VIEW `data-portfolio-515209.olist_ecommerce.vw_customer_rfm_summary` AS
WITH delivered_customer_orders AS (
  SELECT 
    customer_unique_id,
    order_id,
    SUM(price) AS order_price,
    MAX(order_purchase_timestamp) AS order_purchase_timestamp
  FROM `data-portfolio-515209.olist_ecommerce.vw_customer_rfm`
  WHERE order_status = 'delivered'
  GROUP BY customer_unique_id, order_id
),
delivered_customer_rfm AS (
  SELECT
    customer_unique_id,
    SUM(order_price) AS gmv,
    SUM(order_price) / SUM(SUM(order_price)) OVER() * 100 AS gmv_share,
    COUNT(order_id) AS frequency,
    TIMESTAMP_DIFF(
      TIMESTAMP_ADD(MAX(MAX(order_purchase_timestamp)) OVER(), INTERVAL 1 DAY),
      MAX(order_purchase_timestamp),
      DAY
    ) AS recency
  FROM delivered_customer_orders
  GROUP BY customer_unique_id
),
rfm_percentiles AS (
  SELECT
    *,
    CASE WHEN frequency >= 2 THEN 1 ELSE 0 END AS is_repeat_buyer,
    CASE
      WHEN recency <= 365 THEN PERCENT_RANK() OVER (PARTITION BY (recency <= 365) ORDER BY recency ASC)
    END AS r_pct,
    CASE
      WHEN recency <= 365 THEN PERCENT_RANK() OVER (PARTITION BY (recency <= 365) ORDER BY gmv ASC)
    END AS m_pct
  FROM delivered_customer_rfm
),
rfm_scores AS (
  SELECT
    *,
    CASE
      WHEN recency > 365 THEN NULL
      WHEN r_pct < 0.2 THEN 5
      WHEN r_pct < 0.4 THEN 4
      WHEN r_pct < 0.6 THEN 3
      WHEN r_pct < 0.8 THEN 2
      ELSE 1
    END AS r_score,
    CASE
      WHEN frequency = 1 THEN 1
      WHEN frequency = 2 THEN 3
      WHEN frequency = 3 THEN 4
      WHEN frequency >= 4 THEN 5
    END AS f_score,
    CASE
      WHEN recency > 365 THEN NULL
      WHEN m_pct < 0.2 THEN 1
      WHEN m_pct < 0.4 THEN 2
      WHEN m_pct < 0.6 THEN 3
      WHEN m_pct < 0.8 THEN 4
      ELSE 5
    END AS m_score
  FROM rfm_percentiles
)
SELECT
  *,
  CASE
    WHEN recency > 365 THEN '0. Churned / Dormant'
    WHEN r_score >= 4 AND f_score >= 3 AND m_score >= 4 THEN '1. Champions'
    WHEN r_score >= 3 AND f_score >= 3 THEN '2. Loyal Repeaters'
    WHEN r_score <= 2 AND f_score >= 3 THEN '3. At-Risk Repeaters'
    WHEN r_score >= 3 AND f_score = 1 AND m_score >= 4 THEN '4. Big-Ticket One-Timers'
    WHEN r_score >= 4 AND f_score = 1 AND m_score <= 3 THEN '5. Promising New'
    WHEN r_score = 3 AND f_score = 1 AND m_score <= 3 THEN '6. Needs Attention'
    ELSE '7. Hibernating / Fading'
  END AS segment_name
FROM rfm_scores;
