# PesaPap Growth Analytics

**Name:** Stanley Wanyoike Ngugi | **Cohort:** 1 Mill Devs Cohort 2026

## Project summary
PesaPap, a Kenyan digital-payments start-up, wants a clear view of its growth and a decision on whether to roll out a simplified sign-up screen (group B in an onboarding experiment). This project builds a SQLite database from three CSV files, validates the data, answers nine business questions in SQL, builds a KPI scorecard with a metric dictionary, segments users with RFM, tracks cohort retention, analyses the experiment, and ends with a one-page growth memo.

## Tables
| Table | Primary key | Foreign key | Description |
|---|---|---|---|
| `users` | `user_id` | none | One row per registered user (3,000): `signup_date` (YYYY-MM-DD text), `county`, `acquisition_channel` |
| `transactions` | `txn_id` | `user_id` references `users.user_id` | One row per payment (12,000): `txn_date`, `product`, `amount` (KES) |
| `experiment` | `user_id` | `user_id` references `users.user_id` | One row per user in the onboarding test (3,000): `group` (A or B), `converted` (1 or 0) |

A user has many transactions and exactly one experiment row.

## How to run
1. Install the libraries: `pip install -r requirements.txt`
2. Create the data: `python generate_data.py` (writes `users.csv`, `transactions.csv` and `experiment.csv`; the CSVs and the database are not committed).
3. Run `pesapap_analysis.ipynb` top to bottom, or [Open in Colab](https://colab.research.google.com/github/SWNgugi/plp-da-a7-pesapap-growth-analytics/blob/main/pesapap_analysis.ipynb) and choose Runtime -> Run all. It builds `pesapap.db` and runs every query in `sql/queries.sql`.

## Files
- `sql/queries.sql`: the validation query (V) and questions a to h, each preceded by its business question; g and h use a CTE, CASE WHEN and LAG
- `pesapap_analysis.ipynb`: database build, validation, SQL results, KPI scorecard with metric dictionary, RFM segments, cohort retention and experiment analysis
- `reports/growth_memo.md`: one-page memo (Result, Impact, Recommendation, Caveats)
- `generate_data.py`: the PesaPap data generator (seed 77)

## Data validation finding
3,737 of 12,000 transactions (31.1%, KES 5.02M) are dated before the user's signup date, affecting 1,749 users (58.3%). They are kept in the KPIs and flagged, RFM and cohorts use transaction dates only, and signup-based metrics are not reported.

## Key results
- 3,000 registered users, 2,943 active (98.1%), 12,000 transactions worth KES 15.98M; payment value grew 3.1% from April to May.
- RFM: Champions are 15.2% of active users but 28.1% of payment value.
- Cohorts: about 55% of users transact again the month after their first transaction, and retention holds steady.
- Experiment: conversion rose from 10.5% (A) to 13.8% (B), a 32% relative lift (chi-square p = 0.006, 95% CI +1.0 to +5.7 points).

## Headline recommendation
**Roll out the simplified onboarding screen.** It lifts conversion by 3.3 percentage points, worth about 33 extra converted users per 1,000 onboarded (roughly KES 182,000 of payment value, range KES 55,000 to 308,000). Plan on the cautious end of the range, confirm how users were assigned (the split was 48.1% / 51.9%), and ask the data owner to fix the signup-date problem. See `reports/growth_memo.md`.
