USE ai_freelance_platform;
-- Each of these should return zero rows on a consistent database.
SELECT p.project_id, COUNT(*) AS assignments
FROM assignment a JOIN proposal p ON p.proposal_id=a.proposal_id
GROUP BY p.project_id HAVING COUNT(*)>1;
SELECT assignment_id, fn_assignment_balance(assignment_id) AS balance
FROM assignment WHERE fn_assignment_balance(assignment_id)<0;
SELECT c.client_id FROM client c
LEFT JOIN individual_client i ON i.client_id=c.client_id
LEFT JOIN organization_client o ON o.client_id=c.client_id
WHERE (c.client_type='Individual' AND (i.client_id IS NULL OR o.client_id IS NOT NULL))
OR (c.client_type='Organization' AND (o.client_id IS NULL OR i.client_id IS NOT NULL));
-- Negative test on disposable database: expected error, then rollback separately.
-- START TRANSACTION;
-- UPDATE payment SET amount=9999999999.99 WHERE payment_id=1;
-- ROLLBACK;
