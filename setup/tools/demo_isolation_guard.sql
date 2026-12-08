-- Isolation guard: the executive demo must never touch, depend on or satisfy lab content.
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE AIHOL_WH;

-- 1. No DEMO_ objects anywhere in AIHOL (tables, views, procedures, agents, services, policies)
SELECT 'demo tables/views in AIHOL' AS CHECK_NAME, COUNT(*) AS N
FROM AIHOL.INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME LIKE 'DEMO\\_%'
UNION ALL
SELECT 'demo procedures in AIHOL', COUNT(*) FROM AIHOL.INFORMATION_SCHEMA.PROCEDURES WHERE PROCEDURE_NAME LIKE 'DEMO\\_%'
UNION ALL
-- 2. Nothing in AIHOL_DEMO is owned by an attendee role
SELECT 'AIHOL_DEMO objects not owned by AIHOL_ADMIN', COUNT(*) FROM AIHOL_DEMO.INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA <> 'INFORMATION_SCHEMA' AND TABLE_OWNER <> 'AIHOL_ADMIN'
UNION ALL
-- 3. Lab checks read AIHOL only: no lab object depends on AIHOL_DEMO
SELECT 'AIHOL objects referencing AIHOL_DEMO', COUNT(*) FROM SNOWFLAKE.ACCOUNT_USAGE.OBJECT_DEPENDENCIES
WHERE REFERENCING_DATABASE = 'AIHOL' AND REFERENCED_DATABASE = 'AIHOL_DEMO'
UNION ALL
-- 4. Attendees have no write privileges on AIHOL_DEMO
SELECT 'write grants on AIHOL_DEMO to attendee roles', COUNT(*) FROM SNOWFLAKE.ACCOUNT_USAGE.GRANTS_TO_ROLES
WHERE GRANTEE_NAME IN ('AIHOL_PARTICIPANT', 'AIHOL_RESTRICTED') AND TABLE_CATALOG = 'AIHOL_DEMO' AND DELETED_ON IS NULL
  AND PRIVILEGE NOT IN ('USAGE', 'SELECT', 'REFERENCES')
UNION ALL
-- 5. The demo inbox (12f) only ever holds invented addresses
SELECT 'DEMO_INBOX messages with a real-looking address', COUNT(*) FROM AIHOL_DEMO.EXEC.DEMO_INBOX
WHERE NOT (FROM_ADDR LIKE '%@bank-demo.example' AND TO_ADDR LIKE '%@bank-demo.example');
