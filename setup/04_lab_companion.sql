-- =====================================================
-- BANKING HOL PACK - FACILITATOR SETUP
-- STEP 04: LAB COMPANION APP PREREQUISITES
-- Schema, progress table and grants for the Lab Companion app
-- (React app on Snowflake App Runtime, deployed with `snow app deploy`
-- from lab-companion/ - see README "Facilitator setup").
-- =====================================================

USE ROLE ACCOUNTADMIN;

-- Snowflake App Runtime: the app is owned by AIHOL_ADMIN so its checks can see
-- everything attendees build (AIHOL_PARTICIPANT is granted to AIHOL_ADMIN).
-- Older accounts may lack BIND SERVICE ENDPOINT on PUBLIC; grant to the deployer.
GRANT BIND SERVICE ENDPOINT ON ACCOUNT TO ROLE AIHOL_ADMIN;

USE ROLE AIHOL_ADMIN;
CREATE SCHEMA IF NOT EXISTS AIHOL.LAB
    COMMENT = 'Lab Companion app: application service, check results and progress';

CREATE TABLE IF NOT EXISTS AIHOL.LAB.LAB_PROGRESS (
    USER_NAME   STRING        NOT NULL,
    CHECK_ID    STRING        NOT NULL,
    MODULE_CODE STRING        NOT NULL,
    PASSED      BOOLEAN       NOT NULL,
    DETAIL      STRING,
    CHECKED_AT  TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
) COMMENT = 'Every Check my work result from the Lab Companion app';

-- Attendees never touch LAB directly - the app writes on their behalf
-- (owner's rights) and records who ran each check. They still need USAGE on
-- the schema to open the app in it; AIHOL_RESTRICTED is below AIHOL_PARTICIPANT
-- in the hierarchy, so it needs its own grants.
GRANT USAGE ON SCHEMA   AIHOL.LAB TO ROLE AIHOL_PARTICIPANT;
GRANT USAGE ON SCHEMA   AIHOL.LAB TO ROLE AIHOL_RESTRICTED;
