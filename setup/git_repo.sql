-- =====================================================
-- BANKING HOL PACK - GIT REPOSITORY
-- Connects the account to this lab's public GitHub repository so dbt and
-- attendee Workspaces can run straight from it. Run as ACCOUNTADMIN after
-- 00_admin_provision.sql (the attendee grants need AIHOL_PARTICIPANT).
-- provision_account.sh runs it; INSTALL.sql creates the same repo inline
-- first (it installs from it), then runs this file for the grants.
--
-- The repo lives in its own database so teardown can remove it separately.
-- =====================================================

USE ROLE ACCOUNTADMIN;

CREATE DATABASE IF NOT EXISTS AIHOL_SETUP
    COMMENT = 'Agentic HOL - Git repository the lab is installed from';

CREATE API INTEGRATION IF NOT EXISTS AIHOL_GITHUB
    API_PROVIDER = GIT_HTTPS_API
    API_ALLOWED_PREFIXES = ('https://github.com/')
    ENABLED = TRUE
    COMMENT = 'Agentic HOL - read the public lab repository';

-- Change the URL here (and in INSTALL.sql) if the lab is published elsewhere.
-- A private repo is connected beforehand with a GIT_CREDENTIALS secret; the clone check then fails
-- without credentials even though the repo exists, so a failure here is left for the FETCH to report.
EXECUTE IMMEDIATE $$
BEGIN
    CREATE GIT REPOSITORY IF NOT EXISTS AIHOL_SETUP.PUBLIC.HOL_REPO
        API_INTEGRATION = AIHOL_GITHUB
        ORIGIN = 'https://github.com/sfc-gh-boconnor/agentic_hol_travel.git'
        COMMENT = 'Agentic HOL Platform source';
EXCEPTION WHEN OTHER THEN
    NULL;
END;
$$;


-- The banking pack's prebuilt data files live in their own repo (the platform repo holds no data)
EXECUTE IMMEDIATE $$
BEGIN
    CREATE GIT REPOSITORY IF NOT EXISTS AIHOL_SETUP.PUBLIC.DATA_REPO
        API_INTEGRATION = AIHOL_GITHUB
        ORIGIN = 'https://github.com/sfc-gh-boconnor/agentic_hol_data.git'
        COMMENT = 'Agentic HOL banking data files';
EXCEPTION WHEN OTHER THEN
    NULL;
END;
$$;

ALTER GIT REPOSITORY AIHOL_SETUP.PUBLIC.HOL_REPO FETCH;
ALTER GIT REPOSITORY AIHOL_SETUP.PUBLIC.DATA_REPO FETCH;

GRANT READ, WRITE ON GIT REPOSITORY AIHOL_SETUP.PUBLIC.DATA_REPO TO ROLE AIHOL_ADMIN;

-- Industry packs in their own repos (SETUP_CONFIG INDUSTRY_REPOS): AIHOL_ADMIN creates and fetches
-- AIHOL_SETUP.PUBLIC.IND_<ID> (LAB.CONNECT_INDUSTRY_REPOS), with the GitHub secret while they're private
GRANT USAGE ON DATABASE AIHOL_SETUP TO ROLE AIHOL_ADMIN;
GRANT USAGE ON SCHEMA AIHOL_SETUP.PUBLIC TO ROLE AIHOL_ADMIN;
GRANT CREATE GIT REPOSITORY ON SCHEMA AIHOL_SETUP.PUBLIC TO ROLE AIHOL_ADMIN;
GRANT USAGE ON INTEGRATION AIHOL_GITHUB TO ROLE AIHOL_ADMIN;
EXECUTE IMMEDIATE $$
BEGIN
    GRANT USAGE ON SECRET AIHOL_SETUP.PUBLIC.GITHUB_PAT TO ROLE AIHOL_ADMIN;
EXCEPTION WHEN OTHER THEN
    NULL;   -- public repos: no secret
END;
$$;

-- Attendees open a Workspace from this repo, and own the dbt project built from it
GRANT USAGE ON INTEGRATION AIHOL_GITHUB TO ROLE AIHOL_PARTICIPANT;
GRANT USAGE ON DATABASE AIHOL_SETUP TO ROLE AIHOL_PARTICIPANT;
GRANT USAGE ON SCHEMA AIHOL_SETUP.PUBLIC TO ROLE AIHOL_PARTICIPANT;
GRANT READ ON GIT REPOSITORY AIHOL_SETUP.PUBLIC.HOL_REPO TO ROLE AIHOL_PARTICIPANT;
