-- Exploration queries for the transactions table
-- Run in phpMyAdmin (localhost:8081) or any MySQL client on localhost:3307

-- 1. Rows loaded per pipeline run
SELECT batch_id, COUNT(*) AS rows_loaded, MIN(loaded_at) AS loaded_at
FROM transactions
GROUP BY batch_id
ORDER BY batch_id DESC;

-- 2. Totals by transaction type and currency
--    Always group by currency before summing money
SELECT transaction_type, currency, COUNT(*) AS total,
       ROUND(SUM(amount), 2) AS total_amount
FROM transactions
GROUP BY transaction_type, currency
ORDER BY transaction_type, currency;

-- 3. Share of each status (target: 92% completed, 5% pending, 3% failed)
SELECT status, COUNT(*) AS total,
       ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM transactions), 1) AS percent
FROM transactions
GROUP BY status;

-- 4. Top 10 accounts by number of transactions
SELECT account_id, COUNT(*) AS txn_count
FROM transactions
GROUP BY account_id
ORDER BY txn_count DESC
LIMIT 10;

-- 5. Check whether an account always has the same customer
--    (Finding: it doesn't, because account IDs are random per transaction)
SELECT account_id, customer_name, currency, transaction_type
FROM transactions
WHERE account_id = 'ACC142436';

-- 6. Batch integrity check: total rows should equal batches x 500
SELECT COUNT(DISTINCT batch_id) AS batches,
       COUNT(*) AS total_rows
FROM transactions;