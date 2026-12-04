-- READ-ONLY audit for the three candidate duplicate-stockist groups.
-- REVIEW BEFORE ANY MERGE. Different PAN numbers can indicate different legal entities.
-- Runs inside a PostgreSQL READ ONLY transaction. Nothing is updated or deleted.
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;

\echo ================================================================
\echo CANDIDATE STOCKISTS WITH EXISTING FINANCIAL/INVENTORY LINKS
\echo ================================================================
WITH candidates AS (
  SELECT d.*,
    CASE
      WHEN lower(d.name) LIKE '%wings%' THEN 'Wings Medico'
      WHEN lower(d.name) LIKE '%tribeni%' THEN 'Tribeni Pharmacy'
      WHEN lower(d.name) LIKE '%fairdeal%' THEN 'Fairdeal Medical Stores'
    END AS review_group
  FROM distributors_tbl d
  WHERE lower(d.name) LIKE '%wings%'
     OR lower(d.name) LIKE '%tribeni%'
     OR lower(d.name) LIKE '%fairdeal%'
)
SELECT d.review_group, d.id, d.name, d.pannumber AS pan,
  d.status, d.current_balance, d.credit_limit,
  (SELECT count(*) FROM purchase_invoice_tbl p WHERE p.distributor_id = d.id) AS purchases,
  (SELECT count(*) FROM ledger_tbl l WHERE l.distributor_id = d.id) AS ledger_entries,
  (SELECT count(*) FROM distributor_returns_tbl r WHERE r.distributor_id = d.id) AS supplier_returns,
  (SELECT count(*) FROM inventory_tbl i WHERE i.distributor_id = d.id) AS stock_batches,
  (SELECT count(*) FROM purchase_cancellation_logs_tbl c WHERE c.distributor_id = d.id) AS purchase_cancellations
FROM candidates d
ORDER BY d.review_group, d.id;

\echo ================================================================
\echo DISTINCT REGISTERED PAN NUMBERS PER GROUP (MORE THAN ONE = STOP)
\echo ================================================================
WITH candidates AS (
  SELECT CASE
      WHEN lower(name) LIKE '%wings%' THEN 'Wings Medico'
      WHEN lower(name) LIKE '%tribeni%' THEN 'Tribeni Pharmacy'
      WHEN lower(name) LIKE '%fairdeal%' THEN 'Fairdeal Medical Stores'
    END AS review_group,
    nullif(btrim(pannumber), '') AS pan
  FROM distributors_tbl
  WHERE lower(name) LIKE '%wings%'
     OR lower(name) LIKE '%tribeni%'
     OR lower(name) LIKE '%fairdeal%'
)
SELECT review_group, count(DISTINCT pan) AS distinct_nonblank_pan_count,
  string_agg(DISTINCT pan, ', ') AS pans_to_verify
FROM candidates GROUP BY review_group ORDER BY review_group;

\echo ================================================================
\echo POTENTIAL PURCHASE NUMBER COLLISIONS BETWEEN CANDIDATES
\echo ================================================================
WITH candidates AS (
  SELECT d.id, d.name,
    CASE
      WHEN lower(d.name) LIKE '%wings%' THEN 'Wings Medico'
      WHEN lower(d.name) LIKE '%tribeni%' THEN 'Tribeni Pharmacy'
      WHEN lower(d.name) LIKE '%fairdeal%' THEN 'Fairdeal Medical Stores'
    END AS review_group
  FROM distributors_tbl d
  WHERE lower(d.name) LIKE '%wings%'
     OR lower(d.name) LIKE '%tribeni%'
     OR lower(d.name) LIKE '%fairdeal%'
)
SELECT d.review_group, p.invoice_number, count(DISTINCT p.distributor_id) AS supplier_record_count,
  string_agg(DISTINCT d.id::text || ': ' || d.name, ' | ') AS associated_records
FROM purchase_invoice_tbl p
JOIN candidates d ON d.id = p.distributor_id
GROUP BY d.review_group, p.invoice_number
HAVING count(DISTINCT p.distributor_id) > 1
ORDER BY d.review_group, p.invoice_number;

\echo ================================================================
\echo LEDGER SUMMARY BY STOCKIST (DEBITS/CREDITS AND LAST ENTRY)
\echo ================================================================
SELECT d.id, d.name, d.current_balance AS account_balance,
  count(l.id) AS ledger_entries,
  coalesce(sum(l.debit_amount),0) AS total_ledger_debits,
  coalesce(sum(l.credit_amount),0) AS total_ledger_credits,
  (SELECT l2.balance FROM ledger_tbl l2 WHERE l2.distributor_id = d.id
   ORDER BY l2.date_of_creation DESC, l2.id DESC LIMIT 1) AS last_recorded_ledger_balance
FROM distributors_tbl d
LEFT JOIN ledger_tbl l ON l.distributor_id = d.id
WHERE lower(d.name) LIKE '%wings%' OR lower(d.name) LIKE '%tribeni%' OR lower(d.name) LIKE '%fairdeal%'
GROUP BY d.id, d.name, d.current_balance
ORDER BY d.name, d.id;

ROLLBACK;
\echo AUDIT COMPLETE - NO DATA WAS MODIFIED
