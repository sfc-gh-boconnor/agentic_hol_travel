-- =====================================================
-- BANKING HOL PACK - FACILITATOR SETUP
-- STEP 13: THE dbt PROJECT OBJECT
-- Attendees own and run it (DE2), so it's created as AIHOL_PARTICIPANT.
-- Run by LOAD_LAB_DATA('PROVISION') after the lab data has loaded.
-- =====================================================

USE ROLE AIHOL_PARTICIPANT;
USE WAREHOUSE AIHOL_WH;
CREATE OR REPLACE DBT PROJECT AIHOL.ANALYTICS.AIHOL_DBT
    FROM '@AIHOL_SETUP.PUBLIC.HOL_REPO/branches/main/dbt'
    COMMENT = 'Agentic HOL Platform dbt project';
