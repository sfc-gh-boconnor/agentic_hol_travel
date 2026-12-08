-- =====================================================
-- BANKING HOL PACK - THE SHARED LAB WORKSPACE
-- Creates the agentic-hol-platform Workspace and fills it with the lab repo
-- (notebooks, vignettes, dbt, everything), so attendees open notebooks and
-- reference files in Snowsight. DataOps events create their own Workspace;
-- INSTALL.sql runs this for every other account. Rerun to refresh the files.
-- Run as ACCOUNTADMIN after git_repo.sql.
-- =====================================================
USE ROLE ACCOUNTADMIN;

CREATE WORKSPACE IF NOT EXISTS AIHOL_SETUP.PUBLIC."agentic-hol-platform"
    COMMENT = 'Agentic HOL Platform: notebooks, module files and the dbt project, shared by every attendee';

-- attendees edit and run the notebooks; AIHOL_ADMIN's facilitator reset puts them back to the defaults
GRANT USAGE ON DATABASE AIHOL_SETUP TO ROLE AIHOL_PARTICIPANT;
GRANT USAGE ON SCHEMA AIHOL_SETUP.PUBLIC TO ROLE AIHOL_PARTICIPANT;
GRANT WRITE ON WORKSPACE AIHOL_SETUP.PUBLIC."agentic-hol-platform" TO ROLE AIHOL_PARTICIPANT;
GRANT WRITE ON WORKSPACE AIHOL_SETUP.PUBLIC."agentic-hol-platform" TO ROLE AIHOL_ADMIN;

-- the reset procedure and the app read where the Workspace is from here
DELETE FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'WORKSPACE';
INSERT INTO AIHOL.LAB.SETUP_CONFIG (KEY, VALUE)
    VALUES ('WORKSPACE', 'AIHOL_SETUP.PUBLIC."agentic-hol-platform"');

-- fill it from the repo and publish (COMMIT takes no message)
ALTER GIT REPOSITORY AIHOL_SETUP.PUBLIC.HOL_REPO FETCH;
ALTER WORKSPACE AIHOL_SETUP.PUBLIC."agentic-hol-platform" ADD LIVE VERSION FROM LAST;
COPY FILES INTO 'snow://workspace/AIHOL_SETUP.PUBLIC."agentic-hol-platform"/versions/live/'
    FROM @AIHOL_SETUP.PUBLIC.HOL_REPO/branches/main/;
ALTER WORKSPACE AIHOL_SETUP.PUBLIC."agentic-hol-platform" COMMIT;
