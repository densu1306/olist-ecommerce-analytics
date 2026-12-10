# 📦 Olist E-Commerce Supply Chain & Profit Engine

An end-to-end cloud analytics solution analyzing **99,441+ orders** across the Brazilian Olist e-commerce marketplace to uncover profit drivers, logistics bottlenecks, and customer retention opportunities.

---

## 🛠️ Tech Stack & Cloud Architecture (\$0 Stack)
* **Storage (Data Lake):** Google Drive (9 raw relational CSV files)
* **ETL & Data Engineering:** Python (`Pandas`, `pandas-gbq`) in Google Colab
* **Cloud Data Warehouse:** Google BigQuery Sandbox (8 normalized tables + 3 analytical SQL Views)
* **Business Intelligence:** Looker Studio (Live interactive 3-page dashboard)

```text
Kaggle Raw CSVs ─► Google Drive ─► Google Colab (Python ETL) ─► BigQuery (SQL Views) ─► Looker Studio
```

---

## 📊 Business Questions, Key Findings & Recommendations

### 1. Category Revenue & Shipping Cost Burden
* **Question:** Which product categories generate the highest revenue and order volume, and how heavily do shipping (`freight_value`) costs eat into total customer spend?
* **Key Findings:**
  * **Top Revenue Driver:** `health_beauty` leads all categories with **$1,233,131.72** in product revenue (9,465 items across 8,647 orders) while maintaining a low **12.67%** shipping cost ratio.
  * **Top Volume Driver:** `bed_bath_table` moves the highest item volume (**10,953 items** across 9,272 orders) generating **$1,023,434.76**, with a moderate **16.47%** shipping cost ratio.
  * **High-Volume Shipping Margin Traps:** Among high-volume categories (`2,000+` items), `electronics` (**22.76%** shipping ratio on 2,729 items) and `furniture_decor` (**19.13%** shipping ratio on 8,160 items) lose nearly 1 in every 5 customer dollars to freight costs.
* **Actionable Recommendations:**
  * **1. Introduce cart-minimum bundle incentives** in low-unit-price categories like `electronics` (~$56.81 avg item price) to increase average order value and dilute flat shipping fees.
  * **2. Establish **regional fulfillment hubs** for bulky `furniture_decor` merchants to reduce cross-state freight costs.

---

### 2. Delivery Delays & Customer Satisfaction Impact 
* **Question:** How severely do late deliveries (`delivered_date > estimated_date`) damage 1–5 star customer reviews, what is the delay tipping point, and which states are hit hardest?
* **Key Findings:**
  * **On-Time vs. Late Rating Drop:**  Among 95,831 reviewed delivered orders, 92.0% (88,170) arrived on time (mean: 4.29, median: 5.0), while 8.0% (7,661) arrived late (mean: 2.57, median: 2.0)—representing a 40% drop in mean satisfaction and a 60% drop in median score.
  * **Delay Tipping Point:**  Customer ratings drop below a 3.0 mean and median starting at 3 days past the estimated delivery date (`delay_days` >= 3), remaining suppressed up to 54 days (beyond which sample sizes drop below 5 orders per day and become statistically noisy). Notably, 65.5% of all late orders exceed this 2-day threshold.
  * **Volume-Weighted Regional Performance:**  Across all 27 states, late-delivery rates range from 2.88% to 23.93%. Remote states such as `Alagoas` (23.93% late), `Roraima`, and `Maranhão` record the lowest mean ratings (3.61–3.76), but together represent only 1.2% of total order volume. Meanwhile, `São Paulo (SP)` generates 42.2% of all orders with a 5.89% late rate (mean: 4.17, median: 5.0).
* **Actionable Recommendations:** Because overall satisfaction is high and late deliveries affect only 8% of orders, Olist should avoid heavy infrastructure investments and execute two low-cost operational fixes over a 1–2 year evaluation window:
  * **1. Trigger a "Day 2 Early-Warning" Intervention:** Flag orders that are 1–2 days past their estimated delivery date—right before the Day 3 rating cliff—and automatically send a proactive WhatsApp/email delay update paired with a 5%–10% next-order discount voucher. Even if 6% of total orders trigger this voucher over the next two years, maximum gross discount exposure is only 0.30%–0.60% of revenue while protecting review scores and encouraging repeat purchases.
  * **2. Recalibrate Checkout Delivery Estimates (+2–3 Buffer Days)**: Add 2–3 buffer days to the estimated delivery calculation for remote states with >13% late-delivery rates (AL, MA, RR). Adjusting customer expectations upfront absorbs carrier transit variability without capital expenditure.
---

### 3. Seller Performance & Operational Risk
* **Question:** Which sellers are underperform based on review score, late handover, late delivery or high cancelation rate? What our sellers revenue concentration look like and who the top seller and their performance ?
* **Key Findings:**
  * **High GMV Concentration:** Segmenting sellers into **R1 (Top 1%: 25.92% GMV)**, **R2 (Top 1–5%: 27.75% GMV)**, **R3 (Top 5–10%: 14.19% GMV)**, and **B (Bottom 90%: 32.09% GMV)** reveals that the **Top 10% of sellers generate ~67.9% of total GMV**. While carrier-influenced late delivery stays similar across tiers (`7.18%–8.46%`), top sellers excel in seller-controlled metrics—leading on **late handover (`7.13%` vs. `9.69%–9.81%`)** and **cancellation rate (`0.23%` vs. `0.75%`)**.
  * **Long-Tail Onboarding Friction (`O1` vs. `O3`):** Grouping sellers by order volume shows **61.2% (`O1`, `<= 10` orders)** generate only **9.57% of GMV** and **6.79% of orders**, yet suffer an **8x higher cancellation rate (`2.16%` vs. `0.26%` in `O3`)** and slower handovers (`10.43%` vs. `8.55%` in `O3`). Meanwhile, **9.9% of sellers (`O3`, `> 70` orders)** drive **59.75% of GMV**.
  * **Surgical Outlier Detection (Tukey's Fences):** Among meaningful sellers (`> 10` orders, covering **~90% of GMV** and **~93% of orders**), Tukey's IQR outlier bounds flag sellers with **review score `< 3.25`**, **late handover `> 33.3%`**, or **cancellation rate `> 8.7%`**. Only **107 meaningful sellers** breach these bounds, representing **4.06% of total GMV** and **4.26% of order volume**.

* **Actionable Recommendations:**
   * **1. Launch Quality-Gated Growth Milestones (`10 → 100 → 1,000 → 10,000` Orders):** Reward sellers who hit order milestones with temporary commission discounts and search-ranking boosts—**gated by minimum operational SLAs** (`rating >= 4.0`, `late handover < 10%`, `cancellation < 2%`). Pair this with automated stock-level reminders for `O1` sellers (`<= 10` orders) to curb stock-out cancellations (`2.16%`).
   * **2. Proactive Handover Alerts & "Fast Dispatch" Badging:** Trigger automated seller notifications **24–48 hours before `shipping_limit_date`**, add a structured delay-reason log to diagnose bottlenecks, and award a customer-facing **"Fast Dispatch" badge** (plus minor search boost) to sellers maintaining **late handover `< 5%`**.
   * **3. 60-Day Probation & Red-Zone Controls for the 107 Risk Sellers:** Place the **107 flagged sellers (`4.06%` GMV)** on a 60-day monitoring watchlist. Sellers whose metrics continue deteriorating enter a **"Red Zone"** with progressive safeguards—search visibility throttling and daily order caps—before permanent suspension, protecting marketplace trust without sacrificing healthy GMV.


### 4. Customer Retention & RFM Segmentation (`vw_customer_rfm`)
**Business Question:** What percentage of Olist buyers make repeat purchases, and how do active customers segment across Recency, Frequency, and Monetary (RFM) value and GMV contribution?

#### Key Findings
* **Fulfilled Customer Base:** Out of **96,096** unique buyers (`customer_unique_id`), **93,358 (97.15%)** completed at least one delivered order, while the remaining **2.85%** had only canceled, unavailable, or pending orders.
* **Severe One-Time Buyer Skew:** Only **2,801 (3.00%)** of delivered buyers made repeat purchases (`2+` orders), leaving **97.00%** as single-order customers. Of those 2,801 repeaters, **2,303** remain active within the 365-day window while **498** have lapsed past 365 days.
* **Hybrid RFM Segmentation & GMV Concentration:** Because `97%` single-order frequency breaks standard quintile ranking (`NTILE`), Recency and Monetary were scored via quintiles (`1–5`) among active buyers (`recency <= 365`), while Frequency used domain-calibrated tiers (`F=1 → 1`, `F=2 → 3`, `F=3 → 4`, `F>=4 → 5`). Notably, **Big-Ticket One-Timers (`17.63%` of buyers)** generate **33.36% of total GMV**, making second-purchase conversion Olist's largest revenue lever.

| Priority | Segment Name | Score Rules | Customers (%) | GMV Share | Behavior Profile |
| :---: | :--- | :--- | :---: | :---: | :--- |
| **0** | **Churned / Dormant** | `Recency > 365` | 20,808 (22.29%) | 22.01% | Last delivered order over 1 year ago (excluded from 1–5 scoring) |
| **1** | **Champions** | `R >= 4, F >= 3, M >= 4` | 742 (0.79%) | 1.86% | Recent repeat buyers ranking in the top 40% of total spend |
| **2** | **Loyal Repeaters** | `R >= 3, F >= 3` | 701 (0.75%) | 1.04% | Active repeat buyers (`2+` orders) across all spend tiers |
| **3** | **At-Risk Repeaters** | `R <= 2, F >= 3` | 860 (0.92%) | 1.69% | Valuable repeat buyers who have not returned in ~7–12 months |
| **4** | **Big-Ticket One-Timers** | `R >= 3, F = 1, M >= 4` | 16,463 (17.63%) | 33.36% | Recent single-order buyers in the top 40% of spend (e.g., electronics/furniture) |
| **5** | **Promising New** | `R >= 4, F = 1, M <= 3` | 17,244 (18.47%) | 7.39% | Recent first-time buyers (~1–4 months ago) with small-to-medium baskets |
| **6** | **Needs Attention** | `R = 3, F = 1, M <= 3` | 8,572 (9.18%) | 3.59% | Single-order buyers from ~4–7 months ago starting to drift |
| **7** | **Hibernating / Fading** | `R <= 2, F = 1` | 27,968 (29.96%) | 29.07% | Single-order buyers from ~7–12 months ago nearing the 365-day churn cutoff |

#### Actionable Recommendations

| Priority | Target Segment | Recommended Retention / Growth Action |
| :---: | :--- | :--- |
| **0** | **Churned / Dormant** | Exclude from margin-diluting promos; run low-cost annual reactivation tests only |
| **1** | **Champions** | Retain with VIP perks, early access to new sellers, and review/referral incentives |
| **2** | **Loyal Repeaters** | Cross-sell complementary categories and enroll in tiered loyalty rewards |
| **3** | **At-Risk Repeaters** | Trigger high-priority automated win-back campaigns with personalized vouchers |
| **4** | **Big-Ticket One-Timers** | Push second-order cross-sells (accessories, replacement parts, warranties) to monetize the `33.36%` GMV pool |
| **5** | **Promising New** | Launch an automated post-delivery onboarding flow + time-limited 2nd-order coupon |
| **6** | **Needs Attention** | Re-engage with personalized category recommendations ahead of major Brazilian retail events (Black Friday / Semana do Consumidor) |
| **7** | **Hibernating / Fading** | Send an automated "last-chance" win-back offer before customers cross the 365-day churn line |

## Interactive Executive Dashboard (Looker Studio)

**[Explore the Live Interactive Dashboard in Looker Studio](https://datastudio.google.com/reporting/91ad9234-f7ff-4c75-8a6e-579e485cc7f3)**

### Page 1: Category Revenue & Shipping Burden
![Category Revenue & Shipping Burden](images/dashboard_page1_revenue.png)

### Page 2: Delivery Logistics & Satisfaction Cliff
![Delivery Logistics & Satisfaction Cliff](images/dashboard_page2_delivery.png)

### Page 3: Seller Scorecard
![Seller Scorecard](images/dashboard_page3_seller.png)

### Page 4: Customer RFM
![Customer RFM](images/dashboard_page4_customer_rfm.png)
---

## 🧹 Data Cleaning & Relational Schema Highlights
* **Geolocation Deduplication:** Compressed ~1,000,163 raw coordinate rows into **19,015 unique zip-code centroids** (`avg lat/lng`), cutting storage overhead by ~98%.
* **Review Deduplication:** Verified multi-order review edge cases (`1 customer_unique_id` per `review_id` across split checkouts within 0–2s and repeat purchases) and deduplicated `order_reviews` to **1 latest review per `order_id`** to prevent join fan-out.
* **Category Translation:** Standardized Portuguese product categories into English and imputed missing labels as `unknown`.

---

## 📁 Repository Structure
* `notebooks/01_olist_etl_to_bigquery.ipynb` — Python data cleaning, auditing, and BigQuery ETL pipeline
* `sql/01_analytical_views.sql` — Production BigQuery Views (`vw_sales_logistics_master`, `vw_seller_scorecard`, `vw_customer_rfm`)
* `sql/02_category_revenue_freight.sql` — Analytical SQL queries answering Business Questions 1
* `sql/03_delivery_delay_impact.sql` — Analytical SQL queries answering Business Questions 2
* `sql/04_seller_scorecard_analysis.sql` — Analytical SQL queries answering Business Questions 3
* `sql/05_customer_rfm_analysis.sql` — Analytical SQL queries answering Business Questions 4
