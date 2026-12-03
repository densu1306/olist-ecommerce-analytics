# CREATE A REVENUE OR ORDER CONCENTRATION FUNCTION TABLE
CREATE OR REPLACE TABLE FUNCTION `olist_ecommerce.analyze_revenue_segment`(
  seller_scorecard ANY TABLE,   -- Lets you pass a TEMP TABLE or CTE!
  seller_rank STRING,
  lower_treshold FLOAT64,         -- 'revenue' or 'volume'
  upper_treshold FLOAT64            -- Use 10 for Top 10, or 0.10 for Top 10%
) AS (
  SELECT
    COUNT(*) AS seller_count,
    SUM(total_orders) AS total_orders,
    ROUND(SUM(order_share_pct), 2) AS order_share_pct,
    ROUND(SUM(total_revenue), 2) AS total_revenue,
    ROUND(SUM(revenue_share_pct), 2) AS revenue_share_pct,
    ROUND(SUM(total_revenue) / SUM(total_orders), 2) AS average_order_value,
    SUM(review_count) AS review_count,
    ROUND(
      SAFE_DIVIDE(SUM(sum_review_score), SUM(review_count)),
      2
    ) AS weighted_avg_review_score,
    ROUND(APPROX_QUANTILES(mean_review_score, 2)[OFFSET(1)], 2) AS median_review_score,
    ROUND(
      SAFE_DIVIDE(SUM(order_cancelation_count) * 100.0, SUM(total_orders)),
      2
    ) AS weighted_order_cancelation_pct,
    ROUND(APPROX_QUANTILES(order_cancelation_pct, 2)[OFFSET(1)], 2) AS median_order_cancelation_pct,
    ROUND(
      SAFE_DIVIDE(SUM(order_unavailable_count) * 100.0, SUM(total_orders)),
      2
    ) AS weighted_order_unavailable_pct,
    ROUND(APPROX_QUANTILES(order_unavailable_pct, 2)[OFFSET(1)], 2) AS median_order_unavailable_pct,
    ROUND(
      SAFE_DIVIDE(SUM(late_handover_count) * 100.0, SUM(total_orders)),
      2
    ) AS weighted_late_handover_pct,
    ROUND(APPROX_QUANTILES(late_handover_pct, 2)[OFFSET(1)], 2) AS median_late_handover_pct,
    ROUND(
      SAFE_DIVIDE(SUM(late_delivery_count) * 100.0, SUM(total_orders)),
      2
    ) AS weighted_late_delivery_pct,
    ROUND(APPROX_QUANTILES(late_delivery_pct, 2)[OFFSET(1)], 2) AS median_late_delivery_pct
  FROM seller_scorecard
  WHERE 
    CASE
      WHEN LOWER(seller_rank) = 'total_orders' THEN
        COALESCE(lower_treshold, 0) < total_orders
        AND
        COALESCE(upper_treshold, (SELECT MAX(total_orders) FROM seller_scorecard)) >= total_orders 
      ELSE
        IF(LOWER(seller_rank) = 'revenue', seller_revenue_rank,seller_volume_rank)
        <= IF(upper_treshold <= 1, (SELECT COUNT(*) FROM seller_scorecard) * upper_treshold, upper_treshold)
        AND IF(LOWER(seller_rank) = 'revenue', seller_revenue_rank, seller_volume_rank)
        > IF(lower_treshold < 1, (SELECT COUNT(*) FROM seller_scorecard) * lower_treshold, lower_treshold)
      END
);

# CREATE TEMP TABLE FOR SELLER ID AND ORDER ID AGGREGATION
CREATE TEMP TABLE seller_orders AS (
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
);

--------------------- ########################################## ---------------------  
# SELLER SCORECARD TABLE
CREATE TEMP TABLE seller_scorecard AS (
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
  ROUND(SUM(IF(order_status='delivered', total_order_price, 0)) / COUNT(order_id), 3) as average_order_value,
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
  ROW_NUMBER() OVER (ORDER BY SUM(total_order_price) DESC) AS seller_revenue_rank,
  ROW_NUMBER() OVER (ORDER BY COUNT(order_id) DESC) AS seller_volume_rank
FROM seller_orders
GROUP BY seller_id
);


# 0. SellerScorecard preview 
SELECT * FROM seller_scorecard;

# 1. Top Seller Analysis
# SEGMENTED BY TOP SELLERS BY GMV AND ANALYZE THEIR PERORMANCE
SELECT 'Top 1% - Revenue' AS segment, *
FROM `olist_ecommerce.analyze_revenue_segment`(TABLE seller_scorecard, 'revenue', 0, 0.01)
UNION ALL
SELECT 'Top 1%-5% - Revenue' AS segment, *
FROM `olist_ecommerce.analyze_revenue_segment`(TABLE seller_scorecard, 'revenue', 0.01, 0.05)
UNION ALL
SELECT 'Top 5%-10% - Revenue' AS segment, *
FROM `olist_ecommerce.analyze_revenue_segment`(TABLE seller_scorecard, 'revenue', 0.05, 0.10)
UNION ALL
SELECT 'Top 10%-100% - Revenue' AS segment, *
FROM `olist_ecommerce.analyze_revenue_segment`(TABLE seller_scorecard, 'revenue', 0.10, 1);


# 2. SELLER PERFORMANCE BY TOTAL ORDER
# SEGMENTED BY VOLUME PER SELLER 
# USE BELOW 60%, 60% - 90%, ABOVE 90% BASED ON TOTAL ORDERS.
SELECT 'Total Orders > 70' AS segment, *
FROM `olist_ecommerce.analyze_revenue_segment`(TABLE seller_scorecard, 'total_orders', 70, NULL)
UNION ALL
SELECT '10 < Total Orders <= 70' AS segment, *
FROM `olist_ecommerce.analyze_revenue_segment`(TABLE seller_scorecard, 'total_orders', 10, 70)
UNION ALL
SELECT 'Total Orders <= 10 ' AS segment, *
FROM `olist_ecommerce.analyze_revenue_segment`(TABLE seller_scorecard, 'total_orders', 0, 10);


# 3. SELLER RISK ANALYSIS 
# ONLY TOTAL ORDER > 10
SELECT * FROM seller_scorecard WHERE total_orders > 10; 


# FIND THE FLAGGED RISK SELLER BASED ON TUKEY FENCE METHOD
WITH quartiles AS (
  SELECT
    APPROX_QUANTILES(mean_review_score, 4) AS q_review_score,
    APPROX_QUANTILES(IF(order_cancelation_pct > 0, order_cancelation_pct, NULL), 4) AS q_cancel_pct,
    APPROX_QUANTILES(late_handover_pct, 4) AS q_late_handover
  FROM seller_scorecard 
  WHERE total_orders > 10
),bounds AS (
  SELECT
    q_review_score[OFFSET(1)] - 1.5 * (q_review_score[OFFSET(3)] - q_review_score[OFFSET(1)]) AS review_score_lower,
    q_cancel_pct[OFFSET(3)] + 1.5 * (q_cancel_pct[OFFSET(3)] - q_cancel_pct[OFFSET(1)]) AS cancel_pct_upper,
    q_late_handover[OFFSET(3)] + 1.5 * (q_late_handover[OFFSET(3)] - q_late_handover[OFFSET(1)]) AS late_handover_upper
  FROM quartiles
)
SELECT sc.*
FROM seller_scorecard AS sc
CROSS JOIN bounds AS b
WHERE 
  sc.total_orders > 10
  AND (
    sc.mean_review_score < b.review_score_lower
    OR sc.order_cancelation_pct > b.cancel_pct_upper
    OR sc.late_handover_pct > b.late_handover_upper
  );
