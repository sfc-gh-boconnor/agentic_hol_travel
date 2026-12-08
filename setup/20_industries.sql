-- =====================================================
-- AGENTIC HOL PLATFORM - STEP 20: INDUSTRY INSTALLER
-- Installs the industry packs an event chose (SETUP_CONFIG key INDUSTRIES, e.g. 'fs,rt,ps'),
-- one background task per industry so they install side by side. Each pack lists its own
-- install steps in industries/<id>/industry.json ("install": {"steps": [{name, script}]});
-- the scripts generate everything in the account (no data files in the repo).
--
--   CALL AIHOL.LAB.INSTALL_INDUSTRIES();          -- every industry in SETUP_CONFIG INDUSTRIES
--   CALL AIHOL.LAB.INSTALL_INDUSTRY('rt');        -- one industry, in this session (testing)
--   SELECT * FROM AIHOL.LAB.INDUSTRY_STATUS;      -- one row per industry: status, steps, minutes
--
-- Banking ('fs') is installed by the lab provisioning (LOAD_LAB_DATA('PROVISION')) until it moves
-- to industries/fs/generate; its manifest has no install steps.
-- Run as ACCOUNTADMIN or AIHOL_ADMIN after setup/11 (the loader, its log and SETUP_CONFIG).
-- =====================================================
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

-- -----------------------------------------------------
-- Where a pack is read from. Each industry can live in its own repo (agentic_hol_<industry>):
-- SETUP_CONFIG INDUSTRY_REPOS = '{"rt": "https://github.com/<org>/agentic_hol_retail.git", ...}'
-- connects each as AIHOL_SETUP.PUBLIC.IND_<ID> (CONNECT_INDUSTRY_REPOS). Order:
--   1. SETUP_CONFIG INDUSTRY_SOURCE: a stage holding unpublished packs (testing)
--   2. the pack's own repo, when INDUSTRY_REPOS lists it
--   3. this engine repo (industries/<id>/ in HOL_REPO)
-- Every pack keeps the same layout (industries/<id>/...) in whichever repo holds it.
-- -----------------------------------------------------
CREATE OR REPLACE FUNCTION AIHOL.LAB.PACK_SOURCE(ID VARCHAR)
RETURNS VARCHAR
COMMENT = 'Stage path an industry pack is read from: INDUSTRY_SOURCE, else its own repo IND_<ID>, else HOL_REPO'
AS
$$
    SELECT COALESCE(
        MAX(IFF(KEY = 'INDUSTRY_SOURCE', VALUE, NULL)),
        MAX(IFF(KEY = 'INDUSTRY_REPOS' AND TRY_PARSE_JSON(VALUE)[LOWER(ID)] IS NOT NULL
                AND REGEXP_LIKE(LOWER(ID), '[a-z][a-z0-9]{0,15}'),
                '@AIHOL_SETUP.PUBLIC.IND_' || UPPER(ID) || '/branches/main/', NULL)),
        '@AIHOL_SETUP.PUBLIC.HOL_REPO/branches/main/')
      FROM AIHOL.LAB.SETUP_CONFIG
$$;

-- Connect (or refresh) each repo in INDUSTRY_REPOS as AIHOL_SETUP.PUBLIC.IND_<ID>. Private repos
-- use the account's GitHub secret AIHOL_SETUP.PUBLIC.GITHUB_PAT when it exists (git_repo.sql grants
-- AIHOL_ADMIN what it needs). Only github.com URLs and pack ids reach the SQL text.
CREATE OR REPLACE PROCEDURE AIHOL.LAB.CONNECT_INDUSTRY_REPOS()
RETURNS VARCHAR
LANGUAGE SQL
COMMENT = 'Create and fetch AIHOL_SETUP.PUBLIC.IND_<ID> for every industry repo in SETUP_CONFIG INDUSTRY_REPOS'
EXECUTE AS CALLER
AS
$$
DECLARE
    repos   VARIANT;
    done    VARCHAR DEFAULT '';
    pack    VARCHAR;
    url     VARCHAR;
    repo    VARCHAR;
    has_pat BOOLEAN DEFAULT FALSE;
BEGIN
    SELECT TRY_PARSE_JSON(MAX(VALUE)) INTO :repos FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'INDUSTRY_REPOS';
    IF (repos IS NULL OR TYPEOF(repos) <> 'OBJECT' OR ARRAY_SIZE(OBJECT_KEYS(repos)) = 0) THEN
        RETURN 'No industry repos (SETUP_CONFIG INDUSTRY_REPOS): every pack is read from the lab repo';
    END IF;
    BEGIN
        DESCRIBE SECRET AIHOL_SETUP.PUBLIC.GITHUB_PAT;
        has_pat := TRUE;
    EXCEPTION
        WHEN OTHER THEN has_pat := FALSE;   -- public repos: no secret
    END;
    LET rs RESULTSET := (SELECT f.KEY AS P, f.VALUE::VARCHAR AS U FROM TABLE(FLATTEN(INPUT => :repos)) f);
    LET c CURSOR FOR rs;
    FOR r IN c DO
        pack := LOWER(r.P);
        url := r.U;
        IF (NOT REGEXP_LIKE(pack, '[a-z][a-z0-9]{0,15}')) THEN
            RETURN 'Bad industry id ' || pack || ' in INDUSTRY_REPOS';
        END IF;
        IF (NOT REGEXP_LIKE(COALESCE(url, ''), 'https://github[.]com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+[.]git')) THEN
            RETURN 'Bad repo URL for ' || pack || ' in INDUSTRY_REPOS: must be https://github.com/<org>/<repo>.git';
        END IF;
        repo := 'AIHOL_SETUP.PUBLIC.IND_' || UPPER(pack);
        EXECUTE IMMEDIATE 'CREATE GIT REPOSITORY IF NOT EXISTS ' || repo
            || ' API_INTEGRATION = AIHOL_GITHUB ORIGIN = ''' || url || ''''
            || IFF(has_pat, ' GIT_CREDENTIALS = AIHOL_SETUP.PUBLIC.GITHUB_PAT', '')
            || ' COMMENT = ''Agentic HOL industry pack ' || pack || '''';
        EXECUTE IMMEDIATE 'ALTER GIT REPOSITORY ' || repo || ' FETCH';
        -- the catch-up runner and content loader read it as the caller
        EXECUTE IMMEDIATE 'GRANT READ ON GIT REPOSITORY ' || repo || ' TO ROLE AIHOL_PARTICIPANT';
        done := done || IFF(done = '', '', ', ') || pack;
    END FOR;
    RETURN 'Connected industry repos: ' || done;
END;
$$;

-- -----------------------------------------------------
-- One industry: read its manifest from the repo, run each install step, log each to
-- DATA_LOAD_LOG with SCOPE 'INDUSTRY:<id>' (the Lab Companion progress bar reads it)
-- -----------------------------------------------------
CREATE OR REPLACE PROCEDURE AIHOL.LAB.INSTALL_INDUSTRY(ID VARCHAR)
RETURNS VARCHAR
LANGUAGE SQL
COMMENT = 'Install one industry pack: run the generate/ scripts listed in industries/<id>/industry.json, logged to LAB.DATA_LOAD_LOG'
EXECUTE AS CALLER
AS
$$
DECLARE
    pack       VARCHAR DEFAULT LOWER(TRIM(ID));
    repo       VARCHAR DEFAULT '@AIHOL_SETUP.PUBLIC.HOL_REPO/branches/main/';
    run_id     VARCHAR DEFAULT UUID_STRING();
    scope_u    VARCHAR;
    manifest   VARIANT;
    steps      ARRAY;
    step_total INTEGER;
    step_no    INTEGER DEFAULT 0;
    step_name  VARCHAR;
    script     VARCHAR;
    t0         TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP();
    use_role   VARCHAR DEFAULT 'USE ROLE ' || CURRENT_ROLE();
BEGIN
    -- only an industry id reaches the SQL text below
    IF (NOT REGEXP_LIKE(pack, '[a-z][a-z0-9]{0,15}')) THEN
        RETURN 'Bad industry id ' || ID;
    END IF;
    -- testing a pack before it's published: SETUP_CONFIG INDUSTRY_SOURCE = '@<stage>/' holding the
    -- repo layout (industries/<id>/...), e.g. from setup/tools/stage_local_industries.sh
    SELECT AIHOL.LAB.PACK_SOURCE(:pack) INTO :repo;
    IF (NOT REGEXP_LIKE(repo, '@[A-Za-z0-9_."]+/([A-Za-z0-9_./-]*/)?')) THEN
        RETURN 'Bad INDUSTRY_SOURCE ' || repo;
    END IF;
    scope_u := 'INDUSTRY:' || UPPER(pack);
    LET rs RESULTSET := (EXECUTE IMMEDIATE 'SELECT $1 AS M FROM ' || repo || 'industries/' || pack
        || '/industry.json (FILE_FORMAT => ''AIHOL.LAB.JSON_FILE'')');
    LET c CURSOR FOR rs;
    FOR r IN c DO
        manifest := r.M;
    END FOR;
    IF (manifest IS NULL OR manifest:id::VARCHAR <> pack) THEN
        RETURN 'No industry pack ' || pack || ' in the lab repository (industries/' || pack || '/industry.json)';
    END IF;
    steps := COALESCE(manifest:install:steps::ARRAY, ARRAY_CONSTRUCT());
    step_total := ARRAY_SIZE(steps);
    IF (step_total = 0) THEN
        RETURN 'Industry ' || pack || ' has no install steps (banking installs with the lab provisioning)';
    END IF;
    -- every step listed up front, so the progress bar knows the total
    FOR i IN 1 TO step_total DO
        step_name := COALESCE(steps[i - 1]:name::VARCHAR, steps[i - 1]:script::VARCHAR);
        INSERT INTO AIHOL.LAB.DATA_LOAD_LOG (RUN_ID, SCOPE, STEP_NO, STEP_TOTAL, STEP_NAME, STATUS)
        VALUES (:run_id, :scope_u, :i, :step_total, :step_name, 'PENDING');
    END FOR;
    FOR i IN 1 TO step_total DO
        step_no := i;
        script := steps[i - 1]:script::VARCHAR;
        -- a script inside the pack's generate/ folder, nothing else
        IF (script IS NULL OR NOT REGEXP_LIKE(script, 'generate/[a-z0-9_/-]+[.]sql') OR CONTAINS(script, '..')) THEN
            UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'FAILED', FINISHED_AT = CURRENT_TIMESTAMP(),
                   ERROR_MESSAGE = 'Bad script path ' || COALESCE(:script, '(none)') || ': must be generate/<name>.sql'
             WHERE RUN_ID = :run_id AND STEP_NO = :step_no;
            RETURN 'Bad script path in industries/' || pack || '/industry.json step ' || step_no;
        END IF;
        UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'RUNNING', STARTED_AT = CURRENT_TIMESTAMP()
         WHERE RUN_ID = :run_id AND STEP_NO = :step_no;
        EXECUTE IMMEDIATE 'EXECUTE IMMEDIATE FROM ' || repo || 'industries/' || pack || '/' || script;
        EXECUTE IMMEDIATE :use_role;
        UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'DONE', FINISHED_AT = CURRENT_TIMESTAMP()
         WHERE RUN_ID = :run_id AND STEP_NO = :step_no;
    END FOR;
    RETURN 'Installed ' || pack || ': ' || step_total || ' steps in ' || DATEDIFF('second', t0, CURRENT_TIMESTAMP()) || ' s (run ' || run_id || ')';
EXCEPTION
    WHEN OTHER THEN
        LET err VARCHAR := SQLERRM;
        EXECUTE IMMEDIATE :use_role;
        UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'FAILED', FINISHED_AT = CURRENT_TIMESTAMP(), ERROR_MESSAGE = :err
         WHERE RUN_ID = :run_id AND STEP_NO = :step_no;
        RAISE;
END;
$$;

-- -----------------------------------------------------
-- Every chosen industry, side by side: one task each (INSTALL_INDUSTRY_<ID>), started now
-- -----------------------------------------------------
CREATE OR REPLACE PROCEDURE AIHOL.LAB.INSTALL_INDUSTRIES(IDS VARCHAR DEFAULT NULL)
RETURNS VARCHAR
LANGUAGE SQL
COMMENT = 'Install the industries in SETUP_CONFIG INDUSTRIES (or IDS, comma separated), one background task each'
EXECUTE AS CALLER
AS
$$
DECLARE
    list    VARCHAR DEFAULT IDS;
    started VARCHAR DEFAULT '';
    pack    VARCHAR;
BEGIN
    IF (list IS NULL) THEN
        SELECT MAX(VALUE) INTO :list FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'INDUSTRIES';
    END IF;
    IF (list IS NULL OR TRIM(list) = '') THEN
        RETURN 'No industries chosen: set SETUP_CONFIG INDUSTRIES (e.g. ''fs,rt'') or pass IDS';
    END IF;
    -- packs that live in their own repos: connect and fetch them first
    CALL AIHOL.LAB.CONNECT_INDUSTRY_REPOS();
    LET rs RESULTSET := (SELECT DISTINCT LOWER(TRIM(VALUE::VARCHAR)) AS P FROM TABLE(FLATTEN(SPLIT(:list, ','))) WHERE TRIM(VALUE::VARCHAR) <> '');
    LET c CURSOR FOR rs;
    FOR r IN c DO
        pack := r.P;
        IF (NOT REGEXP_LIKE(pack, '[a-z][a-z0-9]{0,15}')) THEN
            RETURN 'Bad industry id ' || pack;
        END IF;
        IF (pack <> 'fs') THEN
            -- a task per industry: EXECUTE TASK on one task that is already running drops the request
            EXECUTE IMMEDIATE 'CREATE OR REPLACE TASK AIHOL.LAB.INSTALL_INDUSTRY_' || UPPER(pack)
                || ' WAREHOUSE = AIHOL_WH USER_TASK_TIMEOUT_MS = 10800000'
                || ' COMMENT = ''Install industry pack ' || pack || ' in the background (LAB.INSTALL_INDUSTRY)'''
                || ' AS CALL AIHOL.LAB.INSTALL_INDUSTRY(''' || pack || ''')';
            -- the executive demo builds after the pack (lab first), only when the install succeeds;
            -- EXECUTE TASK on the root runs the graph, so the child must be resumed
            EXECUTE IMMEDIATE 'CREATE OR REPLACE TASK AIHOL.LAB.INSTALL_INDUSTRY_DEMO_' || UPPER(pack)
                || ' WAREHOUSE = AIHOL_WH USER_TASK_TIMEOUT_MS = 3600000'
                || ' COMMENT = ''Build the ' || pack || ' executive demo after its install (LAB.INSTALL_INDUSTRY_DEMO)'''
                || ' AFTER AIHOL.LAB.INSTALL_INDUSTRY_' || UPPER(pack)
                || ' AS CALL AIHOL.LAB.INSTALL_INDUSTRY_DEMO(''' || pack || ''')';
            EXECUTE IMMEDIATE 'ALTER TASK AIHOL.LAB.INSTALL_INDUSTRY_DEMO_' || UPPER(pack) || ' RESUME';
            EXECUTE IMMEDIATE 'EXECUTE TASK AIHOL.LAB.INSTALL_INDUSTRY_' || UPPER(pack);
            started := started || IFF(started = '', '', ', ') || pack;
        END IF;
    END FOR;
    RETURN IFF(started = '', 'Nothing to start (banking installs with the lab provisioning)',
        'Installing ' || started || ' in the background: SELECT * FROM AIHOL.LAB.INDUSTRY_STATUS');
END;
$$;

-- -----------------------------------------------------
-- One row per industry: its latest install run
-- -----------------------------------------------------
CREATE OR REPLACE VIEW AIHOL.LAB.INDUSTRY_STATUS
    COMMENT = 'Industry installs: one row per industry, its latest run, status and minutes'
AS
WITH runs AS (
    SELECT LOWER(SPLIT_PART(SCOPE, ':', 2)) AS INDUSTRY, RUN_ID, MIN(STARTED_AT) AS STARTED_AT,
           ROW_NUMBER() OVER (PARTITION BY SCOPE ORDER BY MAX(COALESCE(STARTED_AT, '1970-01-01'::TIMESTAMP_LTZ)) DESC) AS RN
      FROM AIHOL.LAB.DATA_LOAD_LOG WHERE STARTSWITH(SCOPE, 'INDUSTRY:')
     GROUP BY SCOPE, RUN_ID
)
SELECT r.INDUSTRY,
       CASE WHEN COUNT_IF(l.STATUS = 'FAILED') > 0 THEN 'FAILED'
            WHEN COUNT_IF(l.STATUS = 'DONE') = COUNT(*) THEN 'READY'
            ELSE 'RUNNING' END                                         AS STATUS,
       COUNT_IF(l.STATUS = 'DONE')                                     AS STEPS_DONE,
       COUNT(*)                                                        AS STEP_TOTAL,
       MAX(IFF(l.STATUS IN ('RUNNING', 'FAILED'), l.STEP_NAME, NULL))  AS CURRENT_STEP,
       MAX(l.ERROR_MESSAGE)                                            AS ERROR_MESSAGE,
       r.STARTED_AT,
       ROUND(DATEDIFF('second', r.STARTED_AT, COALESCE(MAX(l.FINISHED_AT), CURRENT_TIMESTAMP())) / 60, 1) AS MINUTES,
       r.RUN_ID
  FROM runs r JOIN AIHOL.LAB.DATA_LOAD_LOG l ON l.RUN_ID = r.RUN_ID
 WHERE r.RN = 1
 GROUP BY r.INDUSTRY, r.STARTED_AT, r.RUN_ID;

GRANT SELECT ON VIEW AIHOL.LAB.INDUSTRY_STATUS TO ROLE AIHOL_PARTICIPANT;

-- -----------------------------------------------------
-- An industry's executive demo: industry.json install.demo (generate/<name>.sql) builds
-- ready-made results in AIHOL_DEMO.<ID>, which the Lab Companion's /demo tour reads
-- (industries/<id>/demo/demo.json). Runs as its own task after the pack install, so the lab
-- opens first. Attendees can read the schema, never write to it.
-- -----------------------------------------------------
CREATE OR REPLACE PROCEDURE AIHOL.LAB.INSTALL_INDUSTRY_DEMO(ID VARCHAR)
RETURNS VARCHAR
LANGUAGE SQL
COMMENT = 'Build one industry pack''s executive demo in AIHOL_DEMO.<ID> from its install.demo script, logged to LAB.DATA_LOAD_LOG'
EXECUTE AS CALLER
AS
$$
DECLARE
    pack     VARCHAR DEFAULT LOWER(TRIM(ID));
    repo     VARCHAR DEFAULT '@AIHOL_SETUP.PUBLIC.HOL_REPO/branches/main/';
    run_id   VARCHAR DEFAULT UUID_STRING();
    scope_u  VARCHAR;
    schema_n VARCHAR;
    manifest VARIANT;
    script   VARCHAR;
    t0       TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP();
    use_role VARCHAR DEFAULT 'USE ROLE ' || CURRENT_ROLE();
BEGIN
    IF (NOT REGEXP_LIKE(pack, '[a-z][a-z0-9]{0,15}') OR pack = 'fs') THEN
        RETURN 'Bad industry id ' || ID || ' (banking builds its demo with LOAD_LAB_DATA(''DEMO''))';
    END IF;
    SELECT AIHOL.LAB.PACK_SOURCE(:pack) INTO :repo;
    IF (NOT REGEXP_LIKE(repo, '@[A-Za-z0-9_."]+/([A-Za-z0-9_./-]*/)?')) THEN
        RETURN 'Bad INDUSTRY_SOURCE ' || repo;
    END IF;
    scope_u := 'INDUSTRY_DEMO:' || UPPER(pack);
    schema_n := 'AIHOL_DEMO.' || UPPER(pack);
    LET rs RESULTSET := (EXECUTE IMMEDIATE 'SELECT $1 AS M FROM ' || repo || 'industries/' || pack
        || '/industry.json (FILE_FORMAT => ''AIHOL.LAB.JSON_FILE'')');
    LET c CURSOR FOR rs;
    FOR r IN c DO
        manifest := r.M;
    END FOR;
    IF (manifest IS NULL OR manifest:id::VARCHAR <> pack) THEN
        RETURN 'No industry pack ' || pack || ' in the lab repository';
    END IF;
    script := manifest:install:demo::VARCHAR;
    IF (script IS NULL) THEN
        RETURN 'Industry ' || pack || ' has no executive demo (install.demo)';
    END IF;
    INSERT INTO AIHOL.LAB.DATA_LOAD_LOG (RUN_ID, SCOPE, STEP_NO, STEP_TOTAL, STEP_NAME, STATUS, STARTED_AT)
        VALUES (:run_id, :scope_u, 1, 1, 'Build the executive demo', 'RUNNING', CURRENT_TIMESTAMP());
    IF (NOT REGEXP_LIKE(script, 'generate/[a-z0-9_/-]+[.]sql') OR CONTAINS(script, '..')) THEN
        UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'FAILED', FINISHED_AT = CURRENT_TIMESTAMP(),
               ERROR_MESSAGE = 'Bad demo script path ' || :script || ': must be generate/<name>.sql'
         WHERE RUN_ID = :run_id;
        RETURN 'Bad demo script path in industries/' || pack || '/industry.json';
    END IF;
    -- the pack's own schema, rebuilt each time; banking's schemas and other packs' are untouched
    CREATE DATABASE IF NOT EXISTS AIHOL_DEMO
        COMMENT = 'Executive demos for the Lab Companion tour. Not part of the lab.';
    EXECUTE IMMEDIATE 'CREATE OR REPLACE SCHEMA ' || schema_n
        || ' COMMENT = ''Executive demo for industry pack ' || pack || ': ready-made results the tour reads''';
    EXECUTE IMMEDIATE 'USE SCHEMA ' || schema_n;
    EXECUTE IMMEDIATE 'EXECUTE IMMEDIATE FROM ' || repo || 'industries/' || pack || '/' || script;
    EXECUTE IMMEDIATE :use_role;
    -- read-only for attendees
    GRANT USAGE ON DATABASE AIHOL_DEMO TO ROLE AIHOL_PARTICIPANT;
    EXECUTE IMMEDIATE 'GRANT USAGE ON SCHEMA ' || schema_n || ' TO ROLE AIHOL_PARTICIPANT';
    EXECUTE IMMEDIATE 'GRANT SELECT ON ALL TABLES IN SCHEMA ' || schema_n || ' TO ROLE AIHOL_PARTICIPANT';
    EXECUTE IMMEDIATE 'GRANT SELECT ON ALL VIEWS IN SCHEMA ' || schema_n || ' TO ROLE AIHOL_PARTICIPANT';
    UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'DONE', FINISHED_AT = CURRENT_TIMESTAMP() WHERE RUN_ID = :run_id;
    RETURN 'Built the ' || pack || ' executive demo in ' || DATEDIFF('second', t0, CURRENT_TIMESTAMP()) || ' s';
EXCEPTION
    WHEN OTHER THEN
        LET err VARCHAR := SQLERRM;
        EXECUTE IMMEDIATE :use_role;
        UPDATE AIHOL.LAB.DATA_LOAD_LOG SET STATUS = 'FAILED', FINISHED_AT = CURRENT_TIMESTAMP(), ERROR_MESSAGE = :err
         WHERE RUN_ID = :run_id;
        RAISE;
END;
$$;

-- One row per industry demo: its latest build
CREATE OR REPLACE VIEW AIHOL.LAB.INDUSTRY_DEMO_STATUS
    COMMENT = 'Industry executive demos: one row per industry, its latest build, status and minutes'
AS
SELECT LOWER(SPLIT_PART(SCOPE, ':', 2)) AS INDUSTRY, STATUS, ERROR_MESSAGE, STARTED_AT,
       ROUND(DATEDIFF('second', STARTED_AT, COALESCE(FINISHED_AT, CURRENT_TIMESTAMP())) / 60, 1) AS MINUTES, RUN_ID
  FROM AIHOL.LAB.DATA_LOAD_LOG
 WHERE STARTSWITH(SCOPE, 'INDUSTRY_DEMO:')
QUALIFY ROW_NUMBER() OVER (PARTITION BY SCOPE ORDER BY STARTED_AT DESC) = 1;

GRANT SELECT ON VIEW AIHOL.LAB.INDUSTRY_DEMO_STATUS TO ROLE AIHOL_PARTICIPANT;
