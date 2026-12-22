# Banking Transaction & Fraud Analytics

Banks need to catch fraudulent transactions without flooding investigators with false alerts on legitimate activity. This project uses MySQL and Tableau to analyze **1 million synthetic banking transactions**, identify fraud-risk patterns, and evaluate **rule-based** detection approaches.

**[View the live interactive Tableau Public dashboard](https://public.tableau.com/app/profile/michael.george3051/viz/BankingFraudAnalytics/FraudRiskOverview)**

The dataset is **synthetic**. Results describe patterns in this generated dataset.

## Headline Findings

| Metric | Result |
|---|---:|
| Transactions analyzed | 1,000,000 |
| Unique customers | 99,996 |
| Fraudulent transactions | 1,490 |
| Overall fraud rate | 0.149% |
| Time-aware rule: fraud cases detected vs. amount-and-velocity baseline | 8x |
| Time-aware rule: reduction in false positives vs. baseline | 96.02% |
| Time-aware detection precision | 18.16% |

Verified patterns from the SQL analysis and Tableau dashboards:

- Unique device count is a strong fraud-risk indicator in this dataset. Fraud rates rise from **0.04%** for customers with 1 device to **9.45%** at 4 devices and **36.67%** at 7 devices.
- Compared with the amount-and-velocity baseline, the time-aware device rule detected **8 times** as many fraudulent transactions, reduced false positives by **96.02%**, and increased precision from **0.11%** to **18.16%**.
- Online marketplaces recorded the highest fraud rate among merchant categories compared, at **0.209%**.
- Transactions under 50 recorded the highest fraud rate among the analyzed amount categories, at **0.162%**.
- Geographic fraud rates ranged from **0.136%** to **0.160%**, indicating limited differentiation by country alone.

## Dashboard Screenshots

### Fraud Risk Overview

Interactive view of fraud patterns across time, merchant categories, geography, and transaction amounts.

![Fraud Risk Overview](Fraud%20Risk%20Overview.png)

### Fraud Detection Performance

Comparison of three rule-based detection approaches, including device-based risk patterns and detection performance.

![Fraud Detection Performance](Fraud%20Detection%20Performance.png)

## Business Objective

Financial institutions must identify fraudulent transactions while minimizing unnecessary alerts on legitimate customer activity.

This project addresses three questions:

- Which transaction characteristics are associated with elevated fraud risk?
- How effectively can transaction behavior identify suspicious activity?
- Can device-based detection rules improve fraud detection while reducing false positives?

## Tools and Technical Skills

- MySQL 8+
- Tableau Public
- Data cleaning and validation
- Exploratory data analysis
- Common Table Expressions (CTEs)
- SQL window functions
- Conditional aggregation
- Customer behavioral analysis
- Rule-based fraud detection
- Confusion matrix evaluation
- Interactive dashboard development

## SQL Methodology

The full query workflow is in [`banking_fraud_analysis.sql`](banking_fraud_analysis.sql). Analysis was performed in MySQL against a populated `transactions_staging` table.

### 1. Data Cleaning and Validation

- Examined 1 million synthetic transaction records.
- Checked for missing values, blank identifiers, and timestamp formatting issues.
- Investigated duplicate customer-timestamp combinations.
- Validated transaction and fraud counts.
- Identified unusual transaction-type distributions.

### 2. Exploratory Data Analysis

Analyzed fraud rates across:

- Monthly transaction activity
- Merchant categories
- Merchant countries
- Transaction amount ranges
- Unique devices associated with each customer

### 3. Rule-Based Detection Logic

Three **rule-based** detection approaches were developed and evaluated.

**Rule 1: Amount and Velocity**

Flags a transaction when the amount is at least three times the customer's historical average, or when the transaction occurs within 30 minutes of the customer's previous transaction.

SQL implementation: flag when `ratio_to_average >= 3` **or** `seconds_between` is between 0 and 1,800.

Limitation: full-history customer averages include future transactions, so this rule is a retrospective benchmark.

**Rule 2: Retrospective Device Count**

Flags all transactions associated with customers who used at least four unique devices across their recorded transaction history.

Limitation: full-history device counts introduce look-ahead bias.

**Rule 3: Time-Aware Device Count**

Flags a transaction when the customer's cumulative unique device count reaches four, using only device activity observed up to and including that transaction.

This reduces the look-ahead bias associated with retrospective device counts. This is a historical simulation of time-aware detection.

## Fraud Detection Performance

Source metrics: [`fraud_detection_performance.csv`](fraud_detection_performance.csv)

| Metric | Amount & Velocity | Retrospective Devices | Time-Aware Devices |
|---|---:|---:|---:|
| True positives | 35 | 471 | 280 |
| False positives | 31,698 | 3,092 | 1,262 |
| False negatives | 1,455 | 1,019 | 1,210 |
| True negatives | 966,812 | 995,418 | 997,248 |
| Precision | 0.11% | 13.22% | 18.16% |
| Recall | 2.35% | 31.61% | 18.79% |
| F1 score | 0.21% | 18.64% | 18.47% |

Compared with the amount-and-velocity baseline, the time-aware device rule:

- Detected 8 times as many fraudulent transactions.
- Reduced false positives by 96.02%.
- Increased precision from 0.11% to 18.16%.
- Reduced false positives by 59.18% compared with the retrospective device rule.

The retrospective rule achieved higher recall, while the time-aware rule achieved higher precision and fewer false positives.

## Key Findings

### Device Usage

Source metrics: [`device_risk_analysis.csv`](device_risk_analysis.csv)

Unique device count emerged as a strong fraud-risk indicator within the dataset.

| Unique Devices | Fraud Rate |
|---:|---:|
| 1 | 0.04% |
| 2 | 0.13% |
| 3 | 0.14% |
| 4 | 9.45% |
| 5 | 21.09% |
| 6 | 33.08% |
| 7 | 36.67% |
| 8 | 36.17% |
| 9 | 33.04% |

Customers associated with four or more devices exhibited substantially higher transaction fraud rates.

### Merchant Risk

Online marketplaces recorded the highest fraud rate among the merchant categories compared, at 0.209%. Transfers were excluded from the merchant risk comparison.

### Transaction Amount

Transactions under 50 recorded the highest fraud rate among the analyzed amount categories, at 0.162%.

This suggests that fraud risk should not be assessed solely through large transaction amounts.

### Geographic Risk

Geographic fraud rates ranged from 0.136% to 0.160%, indicating relatively limited differentiation by country alone.

## Business Implications

The findings suggest that incorporating customer device behavior into fraud monitoring could improve alert prioritization.

Reducing false positives could potentially:

- Reduce unnecessary manual investigations.
- Improve fraud investigation efficiency.
- Reduce unnecessary disruption to legitimate customers.
- Allow fraud teams to prioritize higher-risk transactions.

These potential operational benefits were not directly measured.

## Analytical Limitations

- The dataset is **synthetic** and may not represent real-world banking behavior.
- Fraud represents only 0.149% of transactions, creating substantial class imbalance.
- Accuracy alone is misleading because predicting every transaction as legitimate would achieve 99.851% accuracy.
- All 80 transfer transactions were classified as fraudulent. Transfers were excluded from the merchant risk comparison to prevent distortion.
- Customers using five or more devices had relatively small sample sizes.
- The retrospective device rule and full-history customer average introduce look-ahead bias.
- Detection thresholds were developed and evaluated using the same dataset.
- Independent chronological validation is required before considering production implementation.
- The time-aware rule still misses a substantial proportion of fraudulent transactions.

## Future Improvements

- Evaluate detection rules using an independent chronological test dataset.
- Replace full-history transaction averages with rolling historical averages.
- Investigate additional behavioral risk indicators.
- Evaluate the financial costs of false positives and false negatives.
- Compare rule-based detection with machine learning approaches.

## Repository Contents

| File | Description |
|---|---|
| [`banking_fraud_analysis.sql`](banking_fraud_analysis.sql) | MySQL analysis, exploratory queries, and rule-based fraud detection evaluation |
| [`device_risk_analysis.csv`](device_risk_analysis.csv) | Aggregated fraud rates by unique devices per customer |
| [`fraud_detection_performance.csv`](fraud_detection_performance.csv) | Confusion-matrix counts for the three detection rules |
| [`Fraud Risk Overview.png`](Fraud%20Risk%20Overview.png) | Exploratory analytics dashboard screenshot |
| [`Fraud Detection Performance.png`](Fraud%20Detection%20Performance.png) | Fraud detection performance dashboard screenshot |

## Dataset and Attribution

**Dataset:** Synthetic Banking Transaction Dataset

**Authors:** Md Mehedi Hasan and Maria Rashid

**Source:** [Mendeley Data, Version 2](https://data.mendeley.com/datasets/ktbthg777x/2)

**License:** [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/)

The original dataset is not included in this repository. Data was analyzed, aggregated, and transformed using SQL and Tableau.

## Author

**Michael George**

Management Economics and Finance | Business Data Analytics

University of Guelph
