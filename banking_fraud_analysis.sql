
-- ============================================================
-- BANKING TRANSACTION & FRAUD ANALYTICS
-- Author: Michael George
-- Database: MySQL 8+
-- ============================================================
-- Dataset: 1,000,000 synthetic banking transactions
-- Objective: Analyze fraud patterns, develop rule-based detection
-- rules, and evaluate their performance.
--
-- Prerequisite: transactions_staging is already populated.
-- All rates ending in _pct are expressed as percentages.
-- Monetary amounts are in raw dataset currency units.
-- ============================================================

USE banking_fraud_analytics;


-- ============================================================
-- 01. DATA INSPECTION AND QUALITY VALIDATION
-- ============================================================

SELECT *
FROM transactions_staging
LIMIT 10;

SHOW COLUMNS FROM transactions_staging;


-- Check missing values

SELECT
    COUNT(*) AS total_rows,
    SUM(transaction_id IS NULL) AS missing_transaction_ids,
    SUM(timestamp IS NULL) AS missing_timestamps,
    SUM(customer_id IS NULL) AS missing_customers,
    SUM(amount IS NULL) AS missing_amounts,
    SUM(is_fraud IS NULL) AS missing_fraud_labels,
    SUM(device_id IS NULL) AS missing_device_ids,
    SUM(is_fraud NOT IN (0, 1)) AS invalid_fraud_labels
FROM transactions_staging;


-- Check transaction ID uniqueness

SELECT
    COUNT(*) AS total_transactions,
    COUNT(DISTINCT transaction_id) AS unique_transactions,
    COUNT(transaction_id) - COUNT(DISTINCT transaction_id)
        AS duplicate_transactions
FROM transactions_staging;


-- Check class distribution

SELECT
    is_fraud,
    COUNT(*) AS total_transactions,
    ROUND(
        COUNT(*) * 100.0 /
        NULLIF((SELECT COUNT(*) FROM transactions_staging), 0),
        4
    ) AS percentage
FROM transactions_staging
GROUP BY is_fraud
ORDER BY is_fraud;


-- Check transaction amounts

SELECT
    COUNT(*) AS total_transactions,
    SUM(amount < 0) AS negative_amounts,
    SUM(amount = 0) AS zero_amounts,
    MIN(amount) AS minimum_amount,
    MAX(amount) AS maximum_amount,
    ROUND(AVG(amount), 2) AS average_amount
FROM transactions_staging;


-- Check blank values

SELECT
    SUM(TRIM(transaction_id) = '') AS blank_transaction_ids,
    SUM(TRIM(timestamp) = '') AS blank_timestamps,
    SUM(TRIM(customer_id) = '') AS blank_customer_ids,
    SUM(TRIM(card_id) = '') AS blank_card_ids,
    SUM(TRIM(merchant_id) = '') AS blank_merchant_ids,
    SUM(TRIM(currency) = '') AS blank_currencies,
    SUM(TRIM(transaction_type) = '') AS blank_transaction_types,
    SUM(TRIM(device_id) = '') AS blank_device_ids
FROM transactions_staging;


-- Check currency distribution

SELECT
    currency,
    COUNT(*) AS total_transactions
FROM transactions_staging
GROUP BY currency
ORDER BY total_transactions DESC;


-- Validate timestamp formatting

SELECT
    COUNT(*) AS total_transactions,
    SUM(timestamp IS NULL) AS missing_timestamps,
    SUM(
        CASE WHEN timestamp NOT REGEXP
        '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}[+]00:00$'
        THEN 1 ELSE 0 END
    ) AS inconsistent_timestamps
FROM transactions_staging;


-- Check timestamp coverage and parseability

SELECT
    MIN(timestamp) AS earliest_timestamp,
    MAX(timestamp) AS latest_timestamp,
    COUNT(DISTINCT LEFT(timestamp, 10)) AS unique_dates,
    SUM(
        STR_TO_DATE(
            LEFT(timestamp, 19),
            '%Y-%m-%dT%H:%i:%s'
        ) IS NULL
    ) AS invalid_timestamps
FROM transactions_staging;


-- Check duplicate customer timestamps
-- Expected result: zero rows

SELECT
    customer_id,
    timestamp,
    COUNT(*) AS total_transactions
FROM transactions_staging
GROUP BY customer_id, timestamp
HAVING COUNT(*) > 1;


-- ============================================================
-- 02. OVERALL FRAUD ANALYSIS
-- ============================================================

SELECT
    COUNT(*) AS total_transactions,
    COUNT(DISTINCT customer_id) AS total_customers,
    SUM(is_fraud = 1) AS fraudulent_transactions,
    SUM(is_fraud = 0) AS legitimate_transactions,
    ROUND(
        100.0 * SUM(is_fraud = 1) /
        NULLIF(COUNT(*), 0), 4
    ) AS overall_fraud_rate_pct,
    ROUND(SUM(amount), 2) AS total_transaction_amount,
    ROUND(
        SUM(CASE WHEN is_fraud = 1 THEN amount ELSE 0 END),
        2
    ) AS total_fraud_amount
FROM transactions_staging;


-- Average transaction amount by fraud status

SELECT
    is_fraud,
    ROUND(AVG(amount), 2) AS average_amount
FROM transactions_staging
GROUP BY is_fraud
ORDER BY average_amount DESC;


-- ============================================================
-- 03. TRANSACTION TYPE AND MERCHANT CATEGORY ANALYSIS
-- ============================================================

-- Fraud rate by transaction type
-- Transfers exhibit an unusually high fraud rate.
-- This may reflect characteristics of the dataset.

SELECT
    transaction_type,
    COUNT(*) AS total_transactions,
    SUM(is_fraud = 1) AS fraudulent_transactions,
    ROUND(
        100.0 * SUM(is_fraud = 1) /
        NULLIF(COUNT(*), 0), 4
    ) AS fraud_rate_pct
FROM transactions_staging
GROUP BY transaction_type
ORDER BY fraud_rate_pct DESC;


-- Fraud rate and financial exposure by merchant category

SELECT
    merchant_category,
    COUNT(*) AS total_transactions,
    SUM(is_fraud = 1) AS fraudulent_transactions,
    ROUND(
        100.0 * SUM(is_fraud = 1) /
        NULLIF(COUNT(*), 0), 4
    ) AS fraud_rate_pct,
    ROUND(
        AVG(CASE WHEN is_fraud = 1 THEN amount END), 2
    ) AS average_fraud_amount,
    ROUND(
        SUM(CASE WHEN is_fraud = 1 THEN amount ELSE 0 END),
        2
    ) AS total_fraud_amount
FROM transactions_staging
GROUP BY merchant_category
ORDER BY fraud_rate_pct DESC;


-- Highest-value fraudulent transactions

SELECT
    transaction_id,
    merchant_category,
    amount
FROM transactions_staging
WHERE is_fraud = 1
    AND amount > 500
ORDER BY amount DESC
LIMIT 10;


-- ============================================================
-- 04. CUSTOMER FRAUD ANALYSIS
-- ============================================================

-- Customers associated with repeated fraudulent transactions

SELECT
    customer_id,
    COUNT(*) AS fraud_count
FROM transactions_staging
WHERE is_fraud = 1
GROUP BY customer_id
HAVING COUNT(*) >= 2
ORDER BY fraud_count DESC
LIMIT 10;


-- Customers with the highest total fraudulent amounts

SELECT
    customer_id,
    COUNT(*) AS fraud_count,
    ROUND(SUM(amount), 2) AS total_fraud_amount
FROM transactions_staging
WHERE is_fraud = 1
GROUP BY customer_id
ORDER BY total_fraud_amount DESC
LIMIT 10;


-- ============================================================
-- 05. TEMPORAL FRAUD ANALYSIS
-- ============================================================

-- Monthly fraud trends

SELECT
    LEFT(timestamp, 7) AS month,
    COUNT(*) AS total_transactions,
    SUM(is_fraud = 1) AS fraudulent_transactions,
    ROUND(
        100.0 * SUM(is_fraud = 1) /
        NULLIF(COUNT(*), 0), 4
    ) AS fraud_rate_pct,
    ROUND(
        SUM(CASE WHEN is_fraud = 1 THEN amount ELSE 0 END),
        2
    ) AS total_fraud_amount,
    ROUND(
        AVG(CASE WHEN is_fraud = 1 THEN amount END), 2
    ) AS average_fraud_amount
FROM transactions_staging
GROUP BY month
ORDER BY month ASC;


-- Fraud rate by hour of day (UTC)

SELECT
    SUBSTRING(timestamp, 12, 2) AS hour_utc,
    COUNT(*) AS total_transactions,
    SUM(is_fraud = 1) AS fraudulent_transactions,
    ROUND(
        100.0 * SUM(is_fraud = 1) /
        NULLIF(COUNT(*), 0), 4
    ) AS fraud_rate_pct
FROM transactions_staging
GROUP BY hour_utc
ORDER BY hour_utc ASC;


-- Fraud rate by day of week

SELECT
    DAYNAME(
        STR_TO_DATE(LEFT(timestamp, 19), '%Y-%m-%dT%H:%i:%s')
    ) AS day_of_week,
    COUNT(*) AS total_transactions,
    SUM(is_fraud = 1) AS fraudulent_transactions,
    ROUND(
        100.0 * SUM(is_fraud = 1) /
        NULLIF(COUNT(*), 0), 4
    ) AS fraud_rate_pct
FROM transactions_staging
GROUP BY day_of_week
ORDER BY fraud_rate_pct DESC;


-- ============================================================
-- 06. TRANSACTION AMOUNT ANALYSIS
-- ============================================================

WITH amount_bands AS (
    SELECT
        amount,
        is_fraud,
        CASE
            WHEN amount IS NULL THEN 'Unknown'
            WHEN amount < 50 THEN 'Under 50'
            WHEN amount < 200 THEN '50 - 199.99'
            WHEN amount < 500 THEN '200 - 499.99'
            WHEN amount < 1000 THEN '500 - 999.99'
            ELSE '1,000+'
        END AS amount_range
    FROM transactions_staging
),
band_summary AS (
    SELECT
        amount_range,
        COUNT(*) AS total_transactions,
        SUM(is_fraud = 1) AS fraudulent_transactions,
        SUM(
            CASE WHEN is_fraud = 1 THEN amount ELSE 0 END
        ) AS total_fraud_amount
    FROM amount_bands
    GROUP BY amount_range
)
SELECT
    amount_range,
    total_transactions,
    fraudulent_transactions,
    ROUND(
        100.0 * fraudulent_transactions /
        NULLIF(total_transactions, 0), 4
    ) AS fraud_rate_pct,
    ROUND(total_fraud_amount, 2) AS total_fraud_amount,
    ROUND(
        100.0 * total_fraud_amount /
        NULLIF(SUM(total_fraud_amount) OVER (), 0), 4
    ) AS fraud_value_pct
FROM band_summary
ORDER BY fraud_rate_pct DESC;


-- ============================================================
-- 07. GEOGRAPHIC RISK ANALYSIS
-- ============================================================

-- Risk multiplier compares each country's fraud rate
-- against the overall dataset fraud rate.

WITH country_fraud_analysis AS (
    SELECT
        merchant_country,
        COUNT(*) AS total_transactions,
        SUM(is_fraud = 1) AS fraudulent_transactions
    FROM transactions_staging
    GROUP BY merchant_country
)
SELECT
    *,
    ROUND(
        100.0 * fraudulent_transactions /
        NULLIF(total_transactions, 0), 4
    ) AS fraud_rate_pct,
    ROUND(
        (1.0 * fraudulent_transactions /
            NULLIF(total_transactions, 0)) /
        NULLIF(
            1.0 * SUM(fraudulent_transactions) OVER () /
            NULLIF(SUM(total_transactions) OVER (), 0),
            0
        ), 2
    ) AS risk_multiplier
FROM country_fraud_analysis
ORDER BY risk_multiplier DESC;


-- ============================================================
-- 08. TRANSACTION VELOCITY ANALYSIS
-- ============================================================

-- Evaluate transactions occurring within 5 and 30 minutes
-- of a customer's previous transaction.

WITH time_difference AS (
    SELECT
        customer_id,
        timestamp,
        is_fraud,
        TIMESTAMPDIFF(
            SECOND,
            STR_TO_DATE(
                LEFT(
                    LAG(timestamp) OVER (
                        PARTITION BY customer_id
                        ORDER BY timestamp ASC
                    ), 19
                ),
                '%Y-%m-%dT%H:%i:%s'
            ),
            STR_TO_DATE(
                LEFT(timestamp, 19),
                '%Y-%m-%dT%H:%i:%s'
            )
        ) AS seconds_between
    FROM transactions_staging
),
thresholds AS (
    SELECT 300 AS seconds_limit
    UNION ALL
    SELECT 1800
)
SELECT
    seconds_limit,
    COUNT(
        CASE WHEN seconds_between BETWEEN 0 AND seconds_limit
        THEN 1 END
    ) AS rapid_transactions,
    SUM(
        CASE WHEN seconds_between BETWEEN 0 AND seconds_limit
            AND is_fraud = 1
        THEN 1 ELSE 0 END
    ) AS fraudulent_rapid_transactions,
    ROUND(
        100.0 * SUM(
            CASE WHEN seconds_between BETWEEN 0 AND seconds_limit
                AND is_fraud = 1
            THEN 1 ELSE 0 END
        ) /
        NULLIF(
            COUNT(
                CASE WHEN seconds_between BETWEEN 0 AND seconds_limit
                THEN 1 END
            ), 0
        ), 4
    ) AS fraud_rate_pct
FROM time_difference
CROSS JOIN thresholds
GROUP BY seconds_limit
ORDER BY seconds_limit;


-- ============================================================
-- 09. CUSTOMER-RELATIVE TRANSACTION AMOUNT ANALYSIS
-- ============================================================

-- Evaluate transactions at least 3 or 5 times the
-- customer's average transaction amount.
--
-- Limitation: Full-history customer averages include future
-- transactions. This is retrospective analysis only.
-- Original rounded thresholds are preserved for comparison.

WITH customer_transaction_analysis AS (
    SELECT
        customer_id,
        amount,
        is_fraud,
        AVG(amount) OVER (
            PARTITION BY customer_id
        ) AS customer_average,
        ROUND(
            amount /
            NULLIF(
                AVG(amount) OVER (PARTITION BY customer_id), 0
            ), 2
        ) AS ratio_to_average
    FROM transactions_staging
),
thresholds AS (
    SELECT 3 AS ratio_threshold
    UNION ALL
    SELECT 5
)
SELECT
    ratio_threshold,
    COUNT(
        CASE WHEN ratio_to_average >= ratio_threshold
        THEN 1 END
    ) AS flagged_transactions,
    SUM(
        CASE WHEN ratio_to_average >= ratio_threshold
            AND is_fraud = 1
        THEN 1 ELSE 0 END
    ) AS fraudulent_transactions,
    ROUND(
        100.0 * SUM(
            CASE WHEN ratio_to_average >= ratio_threshold
                AND is_fraud = 1
            THEN 1 ELSE 0 END
        ) /
        NULLIF(
            COUNT(
                CASE WHEN ratio_to_average >= ratio_threshold
                THEN 1 END
            ), 0
        ), 4
    ) AS fraud_rate_pct
FROM customer_transaction_analysis
CROSS JOIN thresholds
GROUP BY ratio_threshold
ORDER BY ratio_threshold;


-- ============================================================
-- 10. FRAUD DETECTION RULE A: AMOUNT AND VELOCITY
-- ============================================================

-- Flag a transaction when:
-- 1. Amount is at least 3 times the customer average, OR
-- 2. Transaction occurs within 30 minutes of the previous one.
--
-- Limitation: Full-history customer averages introduce
-- look-ahead bias. This rule is a retrospective benchmark.

WITH time_difference AS (
    SELECT
        customer_id,
        amount,
        is_fraud,
        timestamp,
        TIMESTAMPDIFF(
            SECOND,
            STR_TO_DATE(
                LEFT(
                    LAG(timestamp) OVER (
                        PARTITION BY customer_id
                        ORDER BY timestamp ASC
                    ), 19
                ),
                '%Y-%m-%dT%H:%i:%s'
            ),
            STR_TO_DATE(
                LEFT(timestamp, 19),
                '%Y-%m-%dT%H:%i:%s'
            )
        ) AS seconds_between,
        ROUND(
            amount /
            NULLIF(
                AVG(amount) OVER (PARTITION BY customer_id), 0
            ), 2
        ) AS ratio_to_average
    FROM transactions_staging
),
risk_analysis AS (
    SELECT
        *,
        CASE
            WHEN ratio_to_average >= 3
                OR seconds_between BETWEEN 0 AND 1800
            THEN 1 ELSE 0
        END AS risk_flag
    FROM time_difference
),
confusion_matrix AS (
    SELECT
        SUM(
            CASE WHEN risk_flag = 1 AND is_fraud = 1
            THEN 1 ELSE 0 END
        ) AS true_positive,
        SUM(
            CASE WHEN risk_flag = 1 AND is_fraud = 0
            THEN 1 ELSE 0 END
        ) AS false_positive,
        SUM(
            CASE WHEN risk_flag = 0 AND is_fraud = 1
            THEN 1 ELSE 0 END
        ) AS false_negative,
        SUM(
            CASE WHEN risk_flag = 0 AND is_fraud = 0
            THEN 1 ELSE 0 END
        ) AS true_negative
    FROM risk_analysis
)
SELECT
    'Amount and Velocity' AS detection_rule,
    confusion_matrix.*,
    true_positive + false_positive AS flagged_transactions,
    ROUND(
        100.0 * true_positive /
        NULLIF(true_positive + false_positive, 0), 4
    ) AS precision_pct,
    ROUND(
        100.0 * true_positive /
        NULLIF(true_positive + false_negative, 0), 4
    ) AS recall_pct,
    ROUND(
        100.0 * (true_positive + true_negative) /
        NULLIF(
            true_positive + true_negative +
            false_positive + false_negative, 0
        ), 4
    ) AS accuracy_pct,
    ROUND(
        100.0 * true_negative /
        NULLIF(true_negative + false_positive, 0), 4
    ) AS specificity_pct,
    ROUND(
        200.0 * true_positive /
        NULLIF(
            2 * true_positive + false_positive + false_negative, 0
        ), 4
    ) AS f1_pct
FROM confusion_matrix;


-- ============================================================
-- 11. DEVICE-BASED FRAUD EXPLORATION
-- ============================================================

-- Investigate the relationship between the number of unique
-- devices associated with a customer and fraud frequency.

WITH customer_device_analysis AS (
    SELECT
        customer_id,
        COUNT(*) AS total_transactions,
        SUM(is_fraud = 1) AS fraudulent_transactions,
        COUNT(DISTINCT device_id) AS unique_devices
    FROM transactions_staging
    GROUP BY customer_id
)
SELECT
    unique_devices,
    COUNT(*) AS total_customers,
    SUM(total_transactions) AS total_transactions,
    SUM(fraudulent_transactions) AS fraudulent_transactions,
    ROUND(
        100.0 * SUM(fraudulent_transactions) /
        NULLIF(SUM(total_transactions), 0), 4
    ) AS fraud_rate_pct
FROM customer_device_analysis
GROUP BY unique_devices
ORDER BY unique_devices ASC;


-- ============================================================
-- 12. FRAUD DETECTION RULE B: RETROSPECTIVE DEVICE COUNT
-- ============================================================

-- Flag all transactions associated with customers who
-- have used four or more unique devices.
--
-- Limitation: This rule uses full-history device counts,
-- introducing look-ahead bias.

WITH customer_device_analysis AS (
    SELECT
        customer_id,
        COUNT(*) AS total_transactions,
        SUM(is_fraud = 1) AS fraudulent_transactions,
        COUNT(DISTINCT device_id) AS unique_devices
    FROM transactions_staging
    GROUP BY customer_id
),
device_risk_analysis AS (
    SELECT
        *,
        CASE
            WHEN unique_devices >= 4 THEN 1
            ELSE 0
        END AS risk_flag
    FROM customer_device_analysis
),
device_confusion_matrix AS (
    SELECT
        SUM(
            CASE WHEN risk_flag = 1
            THEN fraudulent_transactions ELSE 0 END
        ) AS true_positive,
        SUM(
            CASE WHEN risk_flag = 1
            THEN total_transactions - fraudulent_transactions
            ELSE 0 END
        ) AS false_positive,
        SUM(
            CASE WHEN risk_flag = 0
            THEN fraudulent_transactions ELSE 0 END
        ) AS false_negative,
        SUM(
            CASE WHEN risk_flag = 0
            THEN total_transactions - fraudulent_transactions
            ELSE 0 END
        ) AS true_negative
    FROM device_risk_analysis
)
SELECT
    'Retrospective Device Count' AS detection_rule,
    device_confusion_matrix.*,
    true_positive + false_positive AS flagged_transactions,
    ROUND(
        100.0 * true_positive /
        NULLIF(true_positive + false_positive, 0), 4
    ) AS precision_pct,
    ROUND(
        100.0 * true_positive /
        NULLIF(true_positive + false_negative, 0), 4
    ) AS recall_pct,
    ROUND(
        100.0 * (true_positive + true_negative) /
        NULLIF(
            true_positive + true_negative +
            false_positive + false_negative, 0
        ), 4
    ) AS accuracy_pct,
    ROUND(
        100.0 * true_negative /
        NULLIF(true_negative + false_positive, 0), 4
    ) AS specificity_pct,
    ROUND(
        200.0 * true_positive /
        NULLIF(
            2 * true_positive + false_positive + false_negative, 0
        ), 4
    ) AS f1_pct
FROM device_confusion_matrix;


-- ============================================================
-- 13. FRAUD DETECTION RULE C: TIME-AWARE DEVICE COUNT
-- ============================================================

-- Count unique devices observed up to and including the
-- current transaction.
--
-- Flag transactions once a customer reaches four devices.
-- Unlike Rule B, this does not use future device activity.
--
-- This is a historical simulation of time-aware detection,
-- not a deployed real-time fraud detection system.

WITH device_history AS (
    SELECT
        customer_id,
        timestamp,
        device_id,
        is_fraud,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id, device_id
            ORDER BY timestamp ASC
        ) AS device_occurrence
    FROM transactions_staging
),
new_device_analysis AS (
    SELECT
        *,
        CASE
            WHEN device_occurrence = 1
                AND device_id IS NOT NULL
            THEN 1 ELSE 0
        END AS new_device_flag
    FROM device_history
),
cumulative_device_analysis AS (
    SELECT
        *,
        SUM(new_device_flag) OVER (
            PARTITION BY customer_id
            ORDER BY timestamp ASC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_devices
    FROM new_device_analysis
),
real_time_risk_analysis AS (
    SELECT
        *,
        CASE
            WHEN cumulative_devices >= 4 THEN 1
            ELSE 0
        END AS risk_flag
    FROM cumulative_device_analysis
),
real_time_confusion_matrix AS (
    SELECT
        SUM(
            CASE WHEN risk_flag = 1 AND is_fraud = 1
            THEN 1 ELSE 0 END
        ) AS true_positive,
        SUM(
            CASE WHEN risk_flag = 1 AND is_fraud = 0
            THEN 1 ELSE 0 END
        ) AS false_positive,
        SUM(
            CASE WHEN risk_flag = 0 AND is_fraud = 1
            THEN 1 ELSE 0 END
        ) AS false_negative,
        SUM(
            CASE WHEN risk_flag = 0 AND is_fraud = 0
            THEN 1 ELSE 0 END
        ) AS true_negative
    FROM real_time_risk_analysis
)
SELECT
    'Time-Aware Device Count' AS detection_rule,
    real_time_confusion_matrix.*,
    true_positive + false_positive AS flagged_transactions,
    ROUND(
        100.0 * true_positive /
        NULLIF(true_positive + false_positive, 0), 4
    ) AS precision_pct,
    ROUND(
        100.0 * true_positive /
        NULLIF(true_positive + false_negative, 0), 4
    ) AS recall_pct,
    ROUND(
        100.0 * (true_positive + true_negative) /
        NULLIF(
            true_positive + true_negative +
            false_positive + false_negative, 0
        ), 4
    ) AS accuracy_pct,
    ROUND(
        100.0 * true_negative /
        NULLIF(true_negative + false_positive, 0), 4
    ) AS specificity_pct,
    ROUND(
        200.0 * true_positive /
        NULLIF(
            2 * true_positive + false_positive + false_negative, 0
        ), 4
    ) AS f1_pct
FROM real_time_confusion_matrix;


-- ============================================================
-- 14. MAJORITY-CLASS BENCHMARK
-- ============================================================

-- Demonstrate why accuracy alone is misleading when
-- fraudulent transactions represent a very small percentage
-- of the overall dataset.

SELECT
    COUNT(*) AS total_transactions,
    SUM(is_fraud = 1) AS fraudulent_transactions,
    SUM(is_fraud = 0) AS legitimate_transactions,
    ROUND(
        100.0 * SUM(is_fraud = 0) /
        NULLIF(COUNT(*), 0), 4
    ) AS always_legitimate_accuracy_pct
FROM transactions_staging;


-- ============================================================
-- PROJECT LIMITATIONS
-- ============================================================

-- 1. Fraud is highly imbalanced, making accuracy alone
--    an unsuitable measure of detection performance.
--
-- 2. Rules A and B use full-history information and
--    therefore contain look-ahead bias.
--
-- 3. Rule C addresses device-history look-ahead bias
--    by using only devices observed through each transaction.
--
-- 4. The four-device threshold was identified using the
--    same dataset used for evaluation. An independent
--    chronological holdout is required to assess generalization.
--
-- 5. The unusually high fraud rate among transfers may
--    reflect dataset generation or selection effects.
--
-- 6. Customer activity before the dataset begins is unknown.
--
-- 7. Observed associations do not establish causation
--    or formal statistical significance.
--
-- 8. Monetary totals require comparable currency units
--    before being interpreted as financial losses.
--
-- 9. Timestamp ordering assumes valid, consistently formatted
--    UTC timestamps and unique customer/timestamp pairs.
--
-- 10. Missing or invalid identifiers and fraud labels
--     must be investigated before production use.
--
-- ============================================================
-- END OF ANALYSIS
-- ============================================================
