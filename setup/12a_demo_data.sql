-- =====================================================
-- BANKING HOL PACK - EXECUTIVE DEMO
-- STEP 12a: THE DEMO'S OWN DATA (AIHOL_DEMO)
--
-- The executive demo (Lab Companion > Executive demo) runs on its own database,
-- so it never touches, depends on or satisfies lab content:
--   * RAW_DATA and RETAIL are zero-copy clones of the lab's data schemas.
--     Attendees can only read those, so a clone taken at any time holds only
--     the loaded lab data, never attendee work.
--   * Internal stages don't clone: the evidence files are copied.
--   * Grants are reset: attendees can read AIHOL_DEMO, never write to it.
--   * Everything built on top (12b-12d) is prefixed DEMO_ and lives only here.
-- Run by LOAD_LAB_DATA('DEMO') after the lab data is loaded. Runs as AIHOL_ADMIN.
-- =====================================================
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

-- Other industry packs keep their demos in AIHOL_DEMO.<ID> (LAB.INSTALL_INDUSTRY_DEMO): rebuilding
-- banking's demo replaces only banking's schemas, never the database
CREATE DATABASE IF NOT EXISTS AIHOL_DEMO
    COMMENT = 'Executive demos for the Lab Companion tour: a self-contained copy of the lab data plus DEMO_ objects, and AIHOL_DEMO.<ID> per industry pack. Not part of the lab.';
DROP SCHEMA IF EXISTS AIHOL_DEMO.RAW_DATA;
DROP SCHEMA IF EXISTS AIHOL_DEMO.RETAIL;
DROP SCHEMA IF EXISTS AIHOL_DEMO.INSIGHTS;
DROP SCHEMA IF EXISTS AIHOL_DEMO.EXEC;
DROP SCHEMA IF EXISTS AIHOL_DEMO.PUBLIC;

-- The lab data, frozen as it is now (zero-copy: no extra storage until it changes)
CREATE SCHEMA AIHOL_DEMO.RAW_DATA CLONE AIHOL.RAW_DATA;
CREATE SCHEMA AIHOL_DEMO.RETAIL   CLONE AIHOL.RETAIL;

-- The demo's own schemas
CREATE SCHEMA AIHOL_DEMO.INSIGHTS COMMENT = 'Executive demo: precomputed results the tour stops read (DEMO_ tables)';
CREATE SCHEMA AIHOL_DEMO.EXEC     COMMENT = 'Executive demo: semantic views, search services and the DEMO_EXEC_ASSISTANT agent';

-- Evidence files: stages don't clone, so copy them
CREATE STAGE AIHOL_DEMO.RETAIL.DEMO_EVIDENCE DIRECTORY = (ENABLE = TRUE) ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT = 'Executive demo: copy of the financial crime evidence files';
COPY FILES INTO @AIHOL_DEMO.RETAIL.DEMO_EVIDENCE FROM @AIHOL.RETAIL.FINCRIME_EVIDENCE;
ALTER STAGE AIHOL_DEMO.RETAIL.DEMO_EVIDENCE REFRESH;

-- Cloned schemas keep their grants: reset them, then attendees get read-only
REVOKE ALL PRIVILEGES ON SCHEMA AIHOL_DEMO.RAW_DATA FROM ROLE AIHOL_PARTICIPANT;
REVOKE ALL PRIVILEGES ON SCHEMA AIHOL_DEMO.RETAIL   FROM ROLE AIHOL_PARTICIPANT;
REVOKE ALL PRIVILEGES ON ALL TABLES         IN SCHEMA AIHOL_DEMO.RETAIL   FROM ROLE AIHOL_PARTICIPANT;
REVOKE ALL PRIVILEGES ON ALL ICEBERG TABLES IN SCHEMA AIHOL_DEMO.RAW_DATA FROM ROLE AIHOL_PARTICIPANT;
GRANT USAGE ON DATABASE AIHOL_DEMO TO ROLE AIHOL_PARTICIPANT;
GRANT USAGE ON ALL SCHEMAS IN DATABASE AIHOL_DEMO TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON ALL TABLES         IN DATABASE AIHOL_DEMO TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON ALL ICEBERG TABLES IN DATABASE AIHOL_DEMO TO ROLE AIHOL_PARTICIPANT;
-- INSIGHTS tables are granted at the end of 12d/12e (future grants need MANAGE GRANTS)

SELECT 'RAW_DATA tables' AS WHAT, COUNT(*) AS N FROM AIHOL_DEMO.INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'RAW_DATA'
UNION ALL SELECT 'RETAIL tables', COUNT(*) FROM AIHOL_DEMO.INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'RETAIL'
UNION ALL SELECT 'Evidence files', COUNT(*) FROM DIRECTORY(@AIHOL_DEMO.RETAIL.DEMO_EVIDENCE);
