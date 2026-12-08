-- =====================================================
-- BANKING HOL PACK - FACILITATOR SETUP
-- STEP 10b (OPTIONAL): CORTEX SEARCH LAB FOR MODULE AI5
--
-- Kept as a separate step so accounts without Cortex Search can skip it.
-- Skip it (provision_account.sh: HOL_ENABLE_SEARCH=0) on accounts where Search isn't allowed;
-- AI5's prerequisite check then tells attendees to skip the module.
-- =====================================================

USE ROLE AIHOL_ADMIN;
CREATE SCHEMA IF NOT EXISTS AIHOL.SEARCH_LAB COMMENT = 'AI5 (optional): attendee Cortex Search services over call transcripts and case notes';
GRANT USAGE ON SCHEMA AIHOL.SEARCH_LAB TO ROLE AIHOL_PARTICIPANT;
GRANT CREATE CORTEX SEARCH SERVICE, CREATE TABLE, CREATE VIEW ON SCHEMA AIHOL.SEARCH_LAB TO ROLE AIHOL_PARTICIPANT;
SHOW GRANTS ON SCHEMA AIHOL.SEARCH_LAB;
