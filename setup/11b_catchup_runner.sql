-- =====================================================
-- BANKING HOL PACK - FACILITATOR SETUP
-- STEP 11b: CATCH-UP RUNNER
--
-- Lets an attendee fast-forward past a module they skipped. The Lab Companion's
-- "Fast-forward" button starts the task LAB.RUN_CATCHUP_TASK as the app's own role
-- (AIHOL_ADMIN). The task calls LAB.RUN_CATCHUP for each catch-up, which runs one of the
-- scripts in setup/catchup/ from the lab Git repository. The scripts switch to
-- AIHOL_PARTICIPANT, so everything they build belongs to AIHOL_PARTICIPANT, exactly as if
-- the attendee had done the module, and Cortex AI functions work (the app's restricted
-- caller's rights can't reach the shared SNOWFLAKE database, so the task runs instead).
-- Progress goes to LAB.CATCHUP_LOG; what each run builds goes to LAB.CATCHUP_OBJECTS,
-- so LAB.RESET_CATCHUP can remove it before an attendee builds the module themselves.
--
--   CALL AIHOL.LAB.RUN_CATCHUP('ds1_model');
--   EXECUTE TASK AIHOL.LAB.RUN_CATCHUP_TASK USING CONFIG = $${"names": "gov4_tags", "user": "HOL_USER_01"}$$;
--
-- Run as ACCOUNTADMIN after 11_lab_data_loader.sql.
-- =====================================================

USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

CREATE TABLE IF NOT EXISTS AIHOL.LAB.CATCHUP_LOG (
    RUN_ID        VARCHAR,
    CATCHUP       VARCHAR,
    USER_NAME     VARCHAR,
    STATUS        VARCHAR,      -- RUNNING, DONE, FAILED, RESET
    STARTED_AT    TIMESTAMP_LTZ,
    FINISHED_AT   TIMESTAMP_LTZ,
    ERROR_MESSAGE VARCHAR
) COMMENT = 'Catch-up runs (RUN_CATCHUP): one row per run, read by the Lab Companion Fast-forward button';
-- where a run is up to, in plain English, written by the CALL AIHOL.LAB.CATCHUP_STEP lines in each script
ALTER TABLE AIHOL.LAB.CATCHUP_LOG ADD COLUMN IF NOT EXISTS STEP_NO INTEGER;
ALTER TABLE AIHOL.LAB.CATCHUP_LOG ADD COLUMN IF NOT EXISTS STEP_TOTAL INTEGER;
ALTER TABLE AIHOL.LAB.CATCHUP_LOG ADD COLUMN IF NOT EXISTS STEP_NAME VARCHAR;
GRANT SELECT, INSERT, UPDATE ON TABLE AIHOL.LAB.CATCHUP_LOG TO ROLE AIHOL_PARTICIPANT;

-- What each catch-up run built, so a module reset drops exactly that
CREATE TABLE IF NOT EXISTS AIHOL.LAB.CATCHUP_OBJECTS (
    RUN_ID      VARCHAR,
    CATCHUP     VARCHAR,
    USER_NAME   VARCHAR,
    OBJECT_TYPE VARCHAR,      -- TABLE, VIEW, DYNAMIC TABLE, ICEBERG TABLE, MODEL
    OBJECT_NAME VARCHAR,      -- fully qualified, quoted
    CREATED_AT  TIMESTAMP_LTZ
) COMMENT = 'Objects each Fast-forward catch-up created, read by the module reset';
GRANT SELECT ON TABLE AIHOL.LAB.CATCHUP_OBJECTS TO ROLE AIHOL_PARTICIPANT;

-- Called from inside the catch-up scripts: "step 2 of 4: Scoring feedback with AI". It does nothing when a
-- script is run by hand, because the session variable CATCHUP_RUN_ID is only set by RUN_CATCHUP.
CREATE OR REPLACE PROCEDURE AIHOL.LAB.CATCHUP_STEP(STEP_NO INTEGER, STEP_TOTAL INTEGER, STEP_NAME VARCHAR)
RETURNS VARCHAR
LANGUAGE SQL
COMMENT = 'Record which step of a catch-up is running, for the Fast-forward progress bar'
EXECUTE AS CALLER
AS
$$
BEGIN
    UPDATE AIHOL.LAB.CATCHUP_LOG SET STEP_NO = :STEP_NO, STEP_TOTAL = :STEP_TOTAL, STEP_NAME = :STEP_NAME
        WHERE RUN_ID = GETVARIABLE('CATCHUP_RUN_ID');
    RETURN :STEP_NAME;
END;
$$;
GRANT USAGE ON PROCEDURE AIHOL.LAB.CATCHUP_STEP(INTEGER, INTEGER, VARCHAR) TO ROLE AIHOL_PARTICIPANT;

DROP PROCEDURE IF EXISTS AIHOL.LAB.RUN_CATCHUP(VARCHAR);
CREATE OR REPLACE PROCEDURE AIHOL.LAB.RUN_CATCHUP(NAME VARCHAR, FOR_USER VARCHAR DEFAULT NULL)
RETURNS VARCHAR
LANGUAGE SQL
COMMENT = 'Run one catch-up script from the lab Git repository as the caller, logging to LAB.CATCHUP_LOG and LAB.CATCHUP_OBJECTS'
EXECUTE AS CALLER
AS
$$
DECLARE
    run_id   VARCHAR DEFAULT UUID_STRING();
    who      VARCHAR DEFAULT COALESCE(FOR_USER, CURRENT_USER());
    use_role VARCHAR DEFAULT 'USE ROLE ' || CURRENT_ROLE();
    script   VARCHAR;
    t0       TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP();
    have     INTEGER DEFAULT 1;
    -- where the attendee builds: AIHOL as AIHOL_PARTICIPANT, or (multi-user lab, setup/17) their own
    -- LAB_<USER> database as AIHOL_U_<USER>. The scripts are Jinja templates with these two variables.
    lab_db   VARCHAR DEFAULT 'AIHOL';
    lab_role VARCHAR DEFAULT 'AIHOL_PARTICIPANT';
    info     VARCHAR;
    mode     VARCHAR;
    -- where the scripts come from: the lab repo, or (testing unpublished changes) a stage named in
    -- SETUP_CONFIG CATCHUP_SOURCE, e.g. @AIHOL.LAB.LOCAL_SETUP/ (setup/tools/stage_local_catchups.sh)
    src      VARCHAR DEFAULT '@AIHOL_SETUP.PUBLIC.HOL_REPO/branches/main/';
    -- banking's scripts live in setup/catchup/; an industry pack's in industries/<id>/catchup/
    path     VARCHAR;
BEGIN
    -- the name is never used to build a path unless it is banking's fixed list, or a pack script the
    -- loaded lab content lists (CONTENT.CATCHUPS, from industries/<id>/catchup/<name>.sql)
    IF (NAME IN ('core_analytics', 'client_360', 'ds1_model', 'ds4_predictions', 'gov4_tags', 'app_foundation')) THEN
        path := 'setup/catchup/' || NAME || '.sql';
    ELSEIF (REGEXP_LIKE(COALESCE(NAME, ''), '[a-z0-9_]{1,64}')) THEN
        BEGIN
            SELECT MAX(SQL_PATH) INTO :path FROM AIHOL.CONTENT.CATCHUPS
             WHERE REGEXP_LIKE(SQL_PATH, 'industries/[a-z][a-z0-9]{0,15}/catchup/[a-z0-9_]+[.]sql')
               AND SPLIT_PART(SQL_PATH, '/', -1) = :NAME || '.sql';
        EXCEPTION
            WHEN OTHER THEN path := NULL;   -- no CONTENT schema yet (setup/16)
        END;
    END IF;
    IF (path IS NULL) THEN
        RETURN 'Unknown catch-up ' || COALESCE(NAME, 'NULL');
    END IF;
    BEGIN
        SELECT MAX(VALUE) INTO :mode FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'LAB_MODE';
        SELECT COALESCE(MAX(VALUE), :src) INTO :src FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'CATCHUP_SOURCE';
        IF (mode = 'MULTI') THEN
            SELECT COALESCE(MAX(LAB_DB), 'AIHOL'), COALESCE(MAX(LAB_ROLE), 'AIHOL_PARTICIPANT') INTO :lab_db, :lab_role
                FROM AIHOL.LAB.ATTENDEES WHERE USER_NAME = UPPER(:who) AND STATUS = 'ACTIVE';
        END IF;
    EXCEPTION
        WHEN OTHER THEN NULL;   -- an account without setup/17: standalone
    END;
    -- a pack's catch-up comes from wherever the pack does (its own repo, when it has one), unless
    -- CATCHUP_SOURCE points at a test stage
    IF (STARTSWITH(path, 'industries/') AND src = '@AIHOL_SETUP.PUBLIC.HOL_REPO/branches/main/') THEN
        BEGIN
            SELECT AIHOL.LAB.PACK_SOURCE(SPLIT_PART(:path, '/', 2)) INTO :src;
        EXCEPTION
            WHEN OTHER THEN NULL;   -- no setup/20 yet: the lab repo
        END;
    END IF;
    -- only names LAB.ADD_ATTENDEES made reach SQL as text
    IF (NOT REGEXP_LIKE(lab_db, '[A-Z0-9_]+') OR NOT REGEXP_LIKE(lab_role, '[A-Z0-9_]+')) THEN
        RETURN 'Bad lab namespace for ' || who;
    END IF;
    IF (NOT REGEXP_LIKE(src, '@[A-Za-z0-9_."]+/([A-Za-z0-9_./-]*/)?')) THEN
        RETURN 'Bad CATCHUP_SOURCE ' || src;
    END IF;
    info := lab_db || '.INFORMATION_SCHEMA';
    -- ds4_predictions adds to DS1's model, so it needs ds1_model's features and model
    -- (INFORMATION_SCHEMA, not SHOW + LAST_QUERY_ID, which loses the statement when nested in a task)
    IF (NAME = 'ds4_predictions') THEN
        -- a RESULTSET, not RESULT_SCAN: RESULT_SCAN loses the statement when nested in a task
        LET rs RESULTSET := (EXECUTE IMMEDIATE 'SELECT (SELECT COUNT(*) FROM ' || info || '.TABLES WHERE TABLE_SCHEMA = ''ML'' AND TABLE_NAME = ''RB_CHURN_FEATURES'')'
            || ' * (SELECT COUNT(*) FROM ' || info || '.MODEL_VERSIONS WHERE SCHEMA_NAME = ''ML'' AND MODEL_NAME = ''RB_ATTRITION_MODEL'') AS N');
        LET c CURSOR FOR rs;
        FOR r IN c DO
            have := r.N;
        END FOR;
        IF (have = 0) THEN
            CALL AIHOL.LAB.RUN_CATCHUP('ds1_model', :who);
        END IF;
    END IF;
    script := 'EXECUTE IMMEDIATE FROM ' || src || path
        || ' USING (LAB_DB => ''' || lab_db || ''', LAB_ROLE => ''' || lab_role || ''')';
    INSERT INTO AIHOL.LAB.CATCHUP_LOG (RUN_ID, CATCHUP, USER_NAME, STATUS, STARTED_AT)
        VALUES (:run_id, :NAME, :who, 'RUNNING', CURRENT_TIMESTAMP());
    EXECUTE IMMEDIATE 'SET CATCHUP_RUN_ID = ''' || :run_id || '''';
    EXECUTE IMMEDIATE :script;
    EXECUTE IMMEDIATE :use_role;
    -- what this run built: attendee-owned objects created since it started
    EXECUTE IMMEDIATE 'INSERT INTO AIHOL.LAB.CATCHUP_OBJECTS (RUN_ID, CATCHUP, USER_NAME, OBJECT_TYPE, OBJECT_NAME, CREATED_AT)
        SELECT ?, ?, ?,
               CASE WHEN IS_DYNAMIC = ''YES'' THEN ''DYNAMIC TABLE'' WHEN IS_ICEBERG = ''YES'' THEN ''ICEBERG TABLE''
                    WHEN TABLE_TYPE = ''VIEW'' THEN ''VIEW'' ELSE ''TABLE'' END,
               ''"'' || TABLE_CATALOG || ''"."'' || TABLE_SCHEMA || ''"."'' || TABLE_NAME || ''"'', CREATED
        FROM ' || info || '.TABLES
        WHERE TABLE_OWNER = ? AND CREATED >= ? AND TABLE_SCHEMA NOT IN (''LAB'', ''INFORMATION_SCHEMA'')'
        USING (run_id, NAME, who, lab_role, t0);
    -- semantic views are not in INFORMATION_SCHEMA.TABLES
    EXECUTE IMMEDIATE 'INSERT INTO AIHOL.LAB.CATCHUP_OBJECTS (RUN_ID, CATCHUP, USER_NAME, OBJECT_TYPE, OBJECT_NAME, CREATED_AT)
        SELECT ?, ?, ?, ''SEMANTIC VIEW'', ''"'' || CATALOG || ''"."'' || SCHEMA || ''"."'' || NAME || ''"'', CREATED
        FROM ' || info || '.SEMANTIC_VIEWS
        WHERE OWNER = ? AND CREATED >= ?'
        USING (run_id, NAME, who, lab_role, t0);
    -- models whose first version this run created (a version added to an earlier model stays)
    EXECUTE IMMEDIATE 'INSERT INTO AIHOL.LAB.CATCHUP_OBJECTS (RUN_ID, CATCHUP, USER_NAME, OBJECT_TYPE, OBJECT_NAME, CREATED_AT)
        SELECT ?, ?, ?, ''MODEL'', ''"'' || CATALOG_NAME || ''"."'' || SCHEMA_NAME || ''"."'' || MODEL_NAME || ''"'', MIN(CREATED_ON)
        FROM ' || info || '.MODEL_VERSIONS
        WHERE OWNER = ? AND SCHEMA_NAME <> ''ML_REFERENCE''
        GROUP BY CATALOG_NAME, SCHEMA_NAME, MODEL_NAME
        HAVING MIN(CREATED_ON) >= ?'
        USING (run_id, NAME, who, lab_role, t0);
    UPDATE AIHOL.LAB.CATCHUP_LOG SET STATUS = 'DONE', FINISHED_AT = CURRENT_TIMESTAMP() WHERE RUN_ID = :run_id;
    RETURN 'Ran catch-up ' || NAME || ' in ' || DATEDIFF('second', t0, CURRENT_TIMESTAMP()) || ' s';
EXCEPTION
    WHEN OTHER THEN
        LET err VARCHAR := SQLERRM;
        EXECUTE IMMEDIATE :use_role;
        UPDATE AIHOL.LAB.CATCHUP_LOG SET STATUS = 'FAILED', FINISHED_AT = CURRENT_TIMESTAMP(), ERROR_MESSAGE = :err
            WHERE RUN_ID = :run_id;
        RAISE;
END;
$$;
GRANT USAGE ON PROCEDURE AIHOL.LAB.RUN_CATCHUP(VARCHAR, VARCHAR) TO ROLE AIHOL_PARTICIPANT;

-- The Fast-forward button starts this task (as the app's role, AIHOL_ADMIN) with the catch-ups to run, in
-- order, and the attendee's user name. A task session can switch roles, unlike the app's restricted
-- caller's rights session, so the scripts build as AIHOL_PARTICIPANT with Cortex AI available.
CREATE OR REPLACE TASK AIHOL.LAB.RUN_CATCHUP_TASK
    WAREHOUSE = AIHOL_WH
    USER_TASK_TIMEOUT_MS = 3600000
    ALLOW_OVERLAPPING_EXECUTION = TRUE   -- multi-user lab: several attendees fast-forward at once
    COMMENT = 'Lab Companion Fast-forward: run catch-ups for an attendee (config: names, user)'
AS EXECUTE IMMEDIATE $$
DECLARE
    names VARCHAR;
    who   VARCHAR;
    n     VARCHAR;
    arr   ARRAY;
BEGIN
    names := SYSTEM$GET_TASK_GRAPH_CONFIG('names')::VARCHAR;
    who   := SYSTEM$GET_TASK_GRAPH_CONFIG('user')::VARCHAR;
    arr   := SPLIT(:names, ',');
    FOR i IN 0 TO ARRAY_SIZE(:arr) - 1 DO
        n := TRIM(GET(:arr, :i)::VARCHAR);
        CALL AIHOL.LAB.RUN_CATCHUP(:n, :who);
    END FOR;
END;
$$;

-- Multi-user lab: the Lab Companion gives each attendee a copy, RUN_CATCHUP_TASK_<USER>, because a task
-- can only run for one attendee at a time. Drop the old copies so they're re-cloned from the task above.
EXECUTE IMMEDIATE $$
DECLARE
    c CURSOR FOR SELECT TASK_NAME FROM (
        SELECT "name" AS TASK_NAME FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))) WHERE STARTSWITH(TASK_NAME, 'RUN_CATCHUP_TASK_');
BEGIN
    SHOW TASKS LIKE 'RUN_CATCHUP_TASK_%' IN SCHEMA AIHOL.LAB;
    FOR t IN c DO
        EXECUTE IMMEDIATE 'DROP TASK IF EXISTS AIHOL.LAB."' || t.TASK_NAME || '"';
    END FOR;
    RETURN 'per-attendee Fast-forward tasks reset';
END;
$$;

-- Before an attendee builds a module that Fast-forward completed: drop what that catch-up built for them.
-- DRY_RUN => TRUE lists the objects and changes nothing. Runs as AIHOL_ADMIN, which holds AIHOL_PARTICIPANT.
CREATE OR REPLACE PROCEDURE AIHOL.LAB.RESET_CATCHUP(CATCHUP VARCHAR, FOR_USER VARCHAR, DRY_RUN BOOLEAN DEFAULT TRUE)
RETURNS VARIANT
LANGUAGE SQL
COMMENT = 'Drop the objects a Fast-forward catch-up built for one attendee (DRY_RUN lists them)'
EXECUTE AS OWNER
AS
$$
DECLARE
    dropped ARRAY DEFAULT ARRAY_CONSTRUCT();
    c CURSOR FOR SELECT DISTINCT OBJECT_TYPE, OBJECT_NAME FROM AIHOL.LAB.CATCHUP_OBJECTS
        WHERE CATCHUP = ? AND USER_NAME = ? ORDER BY OBJECT_TYPE DESC;
BEGIN
    OPEN c USING (CATCHUP, FOR_USER);
    FOR r IN c DO
        LET t VARCHAR := r.OBJECT_TYPE;
        LET o VARCHAR := r.OBJECT_NAME;
        dropped := ARRAY_APPEND(:dropped, :t || ' ' || :o);
        IF (NOT DRY_RUN) THEN
            EXECUTE IMMEDIATE 'DROP ' || :t || ' IF EXISTS ' || :o;
        END IF;
    END FOR;
    CLOSE c;
    IF (NOT DRY_RUN) THEN
        DELETE FROM AIHOL.LAB.CATCHUP_OBJECTS WHERE CATCHUP = :CATCHUP AND USER_NAME = :FOR_USER;
        UPDATE AIHOL.LAB.CATCHUP_LOG SET STATUS = 'RESET'
            WHERE CATCHUP = :CATCHUP AND USER_NAME = :FOR_USER AND STATUS = 'DONE';
    END IF;
    RETURN OBJECT_CONSTRUCT('catchup', :CATCHUP, 'dry_run', :DRY_RUN, 'objects', :dropped);
END;
$$;
