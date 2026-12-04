-- PesaPap growth analytics: every query used in pesapap_analysis.ipynb.
-- Tables: users(user_id PK, signup_date, county, acquisition_channel),
--         transactions(txn_id PK, user_id FK -> users, txn_date, product, amount),
--         experiment(user_id PK/FK -> users, group, converted).
-- Dates are stored as text in YYYY-MM-DD format.

-- [V] Validation: How many transactions are dated before the user's signup date, how many users are affected, and how much value is involved?
SELECT COUNT(*)                                            AS pre_signup_txns,
       COUNT(DISTINCT t.user_id)                           AS users_affected,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM transactions), 1)        AS pct_of_txns,
       ROUND(SUM(t.amount), 0)                             AS value_kes,
       ROUND(100.0 * SUM(t.amount) / (SELECT SUM(amount) FROM transactions), 1) AS pct_of_value
FROM transactions AS t
JOIN users        AS u ON u.user_id = t.user_id
WHERE t.txn_date < u.signup_date;

-- [a] How many users signed up each month, and how many users do we have in total so far?
SELECT strftime('%Y-%m', signup_date)                      AS signup_month,
       COUNT(*)                                            AS new_users,
       SUM(COUNT(*)) OVER (ORDER BY strftime('%Y-%m', signup_date)) AS cumulative_users
FROM users
GROUP BY strftime('%Y-%m', signup_date)
ORDER BY signup_month;

-- [b] How many users come from each acquisition channel, and what share of all users is that?
SELECT acquisition_channel,
       COUNT(*)                                            AS users,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM users), 1) AS pct_of_users
FROM users
GROUP BY acquisition_channel
ORDER BY users DESC;

-- [c] How many transactions, how much total value and what average value does each product have?
SELECT product,
       COUNT(*)                                            AS transactions,
       ROUND(SUM(amount), 0)                               AS total_value_kes,
       ROUND(AVG(amount), 0)                               AS avg_value_kes,
       ROUND(100.0 * SUM(amount) / (SELECT SUM(amount) FROM transactions), 1) AS pct_of_value
FROM transactions
GROUP BY product
ORDER BY total_value_kes DESC;

-- [d] Which users are heavy users, i.e. made at least 10 transactions?
SELECT user_id,
       COUNT(*)                                            AS transactions,
       ROUND(SUM(amount), 0)                               AS total_value_kes
FROM transactions
GROUP BY user_id
HAVING COUNT(*) >= 10
ORDER BY transactions DESC, total_value_kes DESC, user_id;

-- [e] What is the transaction value and number of active users in each county, and how do the counties rank by value?
SELECT u.county,
       COUNT(DISTINCT t.user_id)                           AS active_users,
       COUNT(*)                                            AS transactions,
       ROUND(SUM(t.amount), 0)                             AS total_value_kes,
       RANK() OVER (ORDER BY SUM(t.amount) DESC)           AS value_rank
FROM transactions AS t
JOIN users        AS u ON u.user_id = t.user_id
GROUP BY u.county
ORDER BY value_rank;

-- [f] Which users have never made a transaction, and which acquisition channel did they come from?
SELECT u.acquisition_channel,
       COUNT(*)                                            AS users_never_transacted
FROM users AS u
LEFT JOIN transactions AS t ON t.user_id = u.user_id
WHERE t.txn_id IS NULL
GROUP BY u.acquisition_channel
ORDER BY users_never_transacted DESC, u.acquisition_channel;

-- [g] What is monthly transaction value, how does it change month over month, and is each month growing or declining (flagging partial months)?
WITH monthly AS (
    SELECT strftime('%Y-%m', txn_date)                     AS month,
           COUNT(*)                                        AS transactions,
           SUM(amount)                                     AS value_kes,
           MIN(txn_date)                                   AS first_day,
           MAX(txn_date)                                   AS last_day
    FROM transactions
    GROUP BY strftime('%Y-%m', txn_date)
),
flagged AS (
    SELECT month, transactions, value_kes,
           CASE WHEN first_day > month || '-01'
                  OR last_day  < date(month || '-01', '+1 month', '-1 day')
                THEN 'Partial' ELSE 'Full' END             AS coverage
    FROM monthly
),
with_prev AS (
    SELECT *,
           LAG(value_kes) OVER (ORDER BY month)            AS prev_value_kes,
           LAG(coverage)  OVER (ORDER BY month)            AS prev_coverage
    FROM flagged
)
SELECT month, transactions,
       ROUND(value_kes, 0)                                 AS value_kes,
       coverage,
       ROUND(prev_value_kes, 0)                            AS prev_month_value_kes,
       ROUND(100.0 * (value_kes - prev_value_kes) / prev_value_kes, 1) AS mom_growth_pct,
       CASE WHEN prev_value_kes IS NULL THEN 'First month'
            WHEN coverage = 'Partial' OR prev_coverage = 'Partial' THEN 'Not comparable (partial month)'
            WHEN value_kes > prev_value_kes THEN 'Growing'
            WHEN value_kes < prev_value_kes THEN 'Declining'
            ELSE 'Flat' END                                AS trend
FROM with_prev
ORDER BY month;

-- [h] How many users are active each month, how many of them are new versus returning, and how does the active-user count change month over month (flagging partial months)?
WITH first_month AS (
    SELECT user_id, MIN(strftime('%Y-%m', txn_date))       AS first_txn_month
    FROM transactions
    GROUP BY user_id
),
monthly_users AS (
    SELECT strftime('%Y-%m', t.txn_date)                   AS month,
           COUNT(DISTINCT t.user_id)                       AS active_users,
           COUNT(DISTINCT CASE WHEN f.first_txn_month = strftime('%Y-%m', t.txn_date)
                               THEN t.user_id END)         AS new_active_users,
           COUNT(DISTINCT CASE WHEN f.first_txn_month < strftime('%Y-%m', t.txn_date)
                               THEN t.user_id END)         AS returning_users,
           MIN(t.txn_date)                                 AS first_day,
           MAX(t.txn_date)                                 AS last_day
    FROM transactions AS t
    JOIN first_month  AS f ON f.user_id = t.user_id
    GROUP BY strftime('%Y-%m', t.txn_date)
),
flagged AS (
    SELECT month, active_users, new_active_users, returning_users,
           CASE WHEN first_day > month || '-01'
                  OR last_day  < date(month || '-01', '+1 month', '-1 day')
                THEN 'Partial' ELSE 'Full' END             AS coverage
    FROM monthly_users
),
with_prev AS (
    SELECT *,
           LAG(active_users) OVER (ORDER BY month)         AS prev_active_users,
           LAG(coverage)     OVER (ORDER BY month)         AS prev_coverage
    FROM flagged
)
SELECT month, active_users, new_active_users, returning_users,
       ROUND(100.0 * returning_users / active_users, 1)    AS pct_returning,
       coverage,
       prev_active_users,
       ROUND(100.0 * (active_users - prev_active_users) / prev_active_users, 1) AS mom_change_pct,
       CASE WHEN prev_active_users IS NULL THEN 'First month'
            WHEN coverage = 'Partial' OR prev_coverage = 'Partial' THEN 'Not comparable (partial month)'
            WHEN active_users > prev_active_users THEN 'Up'
            WHEN active_users < prev_active_users THEN 'Down'
            ELSE 'Flat' END                                AS direction
FROM with_prev
ORDER BY month;
