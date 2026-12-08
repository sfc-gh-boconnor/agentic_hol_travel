-- =====================================================
-- BANKING HOL PACK - TEARDOWN (facilitator)
-- Removes everything the lab created. Run as ACCOUNTADMIN.
-- First remove the Lab Companion app (from the repo root):
--   (cd lab-companion && snow app teardown --force --connection <conn> --role AIHOL_ADMIN)
-- To clear attendee work but keep the lab, use CALL AIHOL.LAB.LOAD_LAB_DATA('RESET')
-- (Facilitator page > Reset attendee work) instead.
-- =====================================================

USE ROLE ACCOUNTADMIN;

-- Agents published to Snowflake CoWork
DROP AGENT IF EXISTS SNOWFLAKE_INTELLIGENCE.AGENTS.CORPORATE_PAYMENTS_360;
DROP AGENT IF EXISTS SNOWFLAKE_INTELLIGENCE.AGENTS.PAYMENTS_PLATFORM_COPILOT;
DROP AGENT IF EXISTS SNOWFLAKE_INTELLIGENCE.AGENTS.AIHOL_OPS_COWORK;

-- DE3 Postgres source: mirror first (it drops its target database), then the instance, then the policy
EXECUTE IMMEDIATE $$
BEGIN
  CALL SNOWFLAKE.POSTGRES.DROP_MIRROR(mirror_name => 'payments_mirror', drop_target_database => TRUE);
EXCEPTION
  WHEN OTHER THEN RETURN 'no payments_mirror';
END;
$$;
DROP DATABASE IF EXISTS PAYMENTS_MIRROR;
DROP POSTGRES INSTANCE IF EXISTS AIHOL_PAYMENTS_PG;
DROP NETWORK POLICY IF EXISTS AIHOL_PG_POLICY;
DROP INTEGRATION IF EXISTS AIHOL_PG_SECRET_ACCESS;

-- Policies must be detached before the objects they protect can be dropped cleanly
ALTER TAG IF EXISTS AIHOL.GOVERNANCE.DATA_SENSITIVITY UNSET MASKING POLICY AIHOL.GOVERNANCE.MASK_RESTRICTED_STRING;
DROP TABLE IF EXISTS AIHOL.GOVERNANCE.ACCOUNT_REGISTER;

-- Multi-user lab (setup/17): each attendee's database, role and user. Read the list before AIHOL goes.
EXECUTE IMMEDIATE $$
DECLARE
    c CURSOR FOR SELECT USER_NAME, LAB_DB, LAB_ROLE FROM AIHOL.LAB.ATTENDEES;
BEGIN
    FOR a IN c DO
        EXECUTE IMMEDIATE 'DROP DATABASE IF EXISTS ' || a.LAB_DB;
        EXECUTE IMMEDIATE 'DROP ROLE IF EXISTS ' || a.LAB_ROLE;
        EXECUTE IMMEDIATE 'DROP ROLE IF EXISTS AIHOL_R_' || SUBSTR(a.LAB_DB, 5);
        EXECUTE IMMEDIATE 'DROP USER IF EXISTS "' || REPLACE(a.USER_NAME, '"', '""') || '"';
    END FOR;
    RETURN 'attendees removed';
EXCEPTION
    WHEN OTHER THEN RETURN 'no multi-user attendees';   -- setup/17 never ran
END;
$$;

-- Multi-user notebook pools: AIHOL_NOTEBOOK_POOL_2, _3, ... (one per 100 attendees) and their AIHOL_NB_ roles.
-- AIHOL_NOTEBOOK_POOL itself belongs to the event platform and stays.
EXECUTE IMMEDIATE $$
BEGIN
    FOR i IN 1 TO 20 DO
        IF (i > 1) THEN
            BEGIN
                EXECUTE IMMEDIATE 'ALTER COMPUTE POOL IF EXISTS AIHOL_NOTEBOOK_POOL_' || i || ' STOP ALL';
                EXECUTE IMMEDIATE 'DROP COMPUTE POOL IF EXISTS AIHOL_NOTEBOOK_POOL_' || i;
            EXCEPTION
                WHEN OTHER THEN NULL;   -- still stopping: re-run teardown in a minute
            END;
        END IF;
        EXECUTE IMMEDIATE 'DROP ROLE IF EXISTS AIHOL_NB_' || i;
    END FOR;
    RETURN 'notebook pools removed';
END;
$$;

-- Lab database (Iceberg tables on Snowflake-managed storage are dropped with it)
DROP APPLICATION SERVICE IF EXISTS AIHOL.LAB.LAB_COMPANION;
DROP DATABASE IF EXISTS AIHOL;

-- Executive demo (setup/12a-12e) and the map tiles integration it uses
DROP DATABASE IF EXISTS AIHOL_DEMO;
DROP INTEGRATION IF EXISTS AIHOL_BASEMAP_ACCESS;

-- Marketplace knowledge extension (re-install with setup/00 if needed)
DROP DATABASE IF EXISTS SNOWFLAKE_DOCS_CKE;

DROP WAREHOUSE IF EXISTS AIHOL_WH;

-- Lab Git repository (setup/git_repo.sql / INSTALL.sql)
DROP DATABASE IF EXISTS AIHOL_SETUP;
DROP API INTEGRATION IF EXISTS AIHOL_GITHUB;

DROP ROLE IF EXISTS AIHOL_RESTRICTED;
DROP ROLE IF EXISTS AIHOL_HELPER;
DROP ROLE IF EXISTS AIHOL_LAB_OPS;
DROP ROLE IF EXISTS AIHOL_PARTICIPANT;
DROP ROLE IF EXISTS AIHOL_ADMIN;

-- SNOWFLAKE_INTELLIGENCE database is shared account infrastructure - left in place.

SELECT 'Teardown complete' AS STATUS;
