-- =====================================================
-- AGENTIC HOL PLATFORM - STEP 21: SHARED GENERATORS
-- Used by every industry pack's generate/ scripts, so nothing is shipped as data:
--
--   AIHOL.LAB.GEN_PEOPLE(TARGET, N, SEED, LOCALE)
--       Synthetic people, seeded: the same seed gives the same people on every install.
--       Never real: example.* email domains, Ofcom drama phone numbers (UK), no national IDs.
--   AIHOL.LAB.GEN_AI_TEXT(SOURCE, ID_COL, PROMPT_SQL, TARGET, MODEL)
--       One AI_COMPLETE per source row: PROMPT_SQL is a SQL expression over the source row's
--       columns (written by the pack, so the text matches the tables). Unwraps quoted output.
--   AIHOL.LAB.GEN_PDF_DOCS(SOURCE, ID_COL, TITLE_COL, BODY_COL, STAGE)
--       Draws one PDF per row onto a stage (reportlab): letters, reports, case files.
--   AIHOL.LAB.GEN_IMAGES(SOURCE, ID_COL, LABEL_COL, STAGE, KIND)
--       Simple synthetic images per row (Pillow): document scans, receipts, labels. Photos
--       and voices can't be made in the account; packs mark those modules optional.
--
-- Identifiers are checked (letters, digits, _ and dots only) before they reach SQL text.
-- Run as AIHOL_ADMIN after setup/20.
-- =====================================================
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

CREATE OR REPLACE PROCEDURE AIHOL.LAB.GEN_PEOPLE(TARGET VARCHAR, N INTEGER, SEED INTEGER DEFAULT 20261207, LOCALE VARCHAR DEFAULT 'en_GB')
RETURNS VARCHAR
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python', 'faker')
HANDLER = 'run'
COMMENT = 'Synthetic people, seeded (never real people): PERSON_ID, names, DOB, email, phone, address'
EXECUTE AS CALLER
AS
$$
import re
from datetime import date

IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*){0,2}$")
# example.* domains are reserved (RFC 2606): mail to them can never reach a real person
DOMAINS = ["example.com", "example.org", "example.net"]


def phone(rng, locale):
    # Ofcom's numbers reserved for drama (07700 900000-900999): never a real subscriber
    if locale == "en_GB":
        return f"07700 900{rng.randint(0, 999):03d}"
    return f"555-01{rng.randint(0, 99):02d}"  # US 555-0100..0199, reserved for fiction


def run(session, target, n, seed, locale):
    from faker import Faker
    if not IDENT.match(target or ""):
        return f"Bad target {target}"
    n = max(1, min(int(n), 2_000_000))
    fake = Faker(locale)
    fake.seed_instance(int(seed))
    rng = fake.random
    rows = []
    for i in range(1, n + 1):
        first, last = fake.first_name(), fake.last_name()
        dob = fake.date_of_birth(minimum_age=18, maximum_age=90)
        rows.append((
            f"P{i:07d}", first, last, dob,
            f"{first}.{last}{i}@{DOMAINS[i % len(DOMAINS)]}".lower().replace(" ", "").replace("'", ""),
            phone(rng, locale),
            fake.street_address().replace("\n", ", "), fake.city(),
            fake.postcode() if hasattr(fake, "postcode") else fake.zipcode(),
        ))
    df = session.create_dataframe(rows, schema=["PERSON_ID", "FIRST_NAME", "LAST_NAME", "DATE_OF_BIRTH", "EMAIL",
                                                "PHONE", "ADDRESS", "CITY", "POSTCODE"])
    df.write.mode("overwrite").save_as_table(target)
    session.sql(f"COMMENT ON TABLE {target} IS 'Synthetic people (AIHOL.LAB.GEN_PEOPLE, seed {int(seed)}): not real individuals'").collect()
    return f"{n} synthetic people in {target} (seed {int(seed)})"
$$;

CREATE OR REPLACE PROCEDURE AIHOL.LAB.GEN_AI_TEXT(SOURCE VARCHAR, ID_COL VARCHAR, PROMPT_SQL VARCHAR, TARGET VARCHAR, MODEL VARCHAR DEFAULT 'claude-sonnet-4-5')
RETURNS VARCHAR
LANGUAGE SQL
COMMENT = 'AI text per source row (AI_COMPLETE): TARGET gets ID_COL, TEXT, MODEL, GENERATED_AT'
EXECUTE AS CALLER
AS
$$
DECLARE
    t0 TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP();
    n  INTEGER;
BEGIN
    IF (NOT REGEXP_LIKE(SOURCE, '[A-Za-z_][A-Za-z0-9_.]*') OR NOT REGEXP_LIKE(TARGET, '[A-Za-z_][A-Za-z0-9_.]*')
        OR NOT REGEXP_LIKE(ID_COL, '[A-Za-z_][A-Za-z0-9_]*') OR NOT REGEXP_LIKE(MODEL, '[a-z0-9.-]+')) THEN
        RETURN 'Bad identifier or model name';
    END IF;
    -- PROMPT_SQL comes from the pack's own generate/ script (repo content), never from attendees
    EXECUTE IMMEDIATE 'CREATE OR REPLACE TABLE ' || TARGET || ' AS '
        || 'WITH g AS (SELECT ' || ID_COL || ', AI_COMPLETE(''' || MODEL || ''', ' || PROMPT_SQL || ')::VARCHAR AS RAW_TEXT FROM ' || SOURCE || ') '
        || 'SELECT ' || ID_COL || ', TRIM(COALESCE(TRY_PARSE_JSON(RAW_TEXT)::VARCHAR, RAW_TEXT)) AS TEXT, '
        || '''' || MODEL || ''' AS MODEL, CURRENT_TIMESTAMP() AS GENERATED_AT FROM g';
    LET rs RESULTSET := (EXECUTE IMMEDIATE 'SELECT COUNT(*) AS N FROM ' || TARGET);
    LET c CURSOR FOR rs;
    FOR r IN c DO
        n := r.N;
    END FOR;
    RETURN n || ' texts in ' || TARGET || ' (' || MODEL || ', ' || DATEDIFF('second', t0, CURRENT_TIMESTAMP()) || ' s)';
END;
$$;

CREATE OR REPLACE PROCEDURE AIHOL.LAB.GEN_PDF_DOCS(SOURCE VARCHAR, ID_COL VARCHAR, TITLE_COL VARCHAR, BODY_COL VARCHAR, STAGE VARCHAR, MAX_DOCS INTEGER DEFAULT 500)
RETURNS VARCHAR
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python', 'reportlab')
HANDLER = 'run'
COMMENT = 'One PDF per source row (title + body) onto a stage, named <id>.pdf'
EXECUTE AS CALLER
AS
$$
import io
import re
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer
from xml.sax.saxutils import escape

IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*){0,2}$")
STAGE = re.compile(r"^@[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*){0,2}(/[A-Za-z0-9_/-]*)?$")


def run(session, source, id_col, title_col, body_col, stage, max_docs):
    if not all(IDENT.match(x or "") for x in (source, id_col, title_col, body_col)) or not STAGE.match(stage or ""):
        return "Bad identifier or stage"
    rows = session.sql(f"SELECT {id_col}::VARCHAR AS I, {title_col}::VARCHAR AS T, {body_col}::VARCHAR AS B FROM {source} LIMIT {int(max_docs)}").collect()
    styles = getSampleStyleSheet()
    base = stage.rstrip("/")
    for r in rows:
        buf = io.BytesIO()
        doc = SimpleDocTemplate(buf, pagesize=A4, title=r["T"] or "", author="Synthetic document (Agentic HOL)")
        story = [Paragraph(escape(r["T"] or ""), styles["Title"]), Spacer(1, 12)]
        for para in (r["B"] or "").split("\n"):
            if para.strip():
                story += [Paragraph(escape(para.strip()), styles["BodyText"]), Spacer(1, 6)]
        story += [Spacer(1, 18), Paragraph("Synthetic document generated for a Snowflake hands-on lab.", styles["Italic"])]
        doc.build(story)
        buf.seek(0)
        name = re.sub(r"[^A-Za-z0-9_-]", "_", r["I"])
        session.file.put_stream(buf, f"{base}/{name}.pdf", auto_compress=False, overwrite=True)
    return f"{len(rows)} PDFs on {base}/"
$$;

CREATE OR REPLACE PROCEDURE AIHOL.LAB.GEN_IMAGES(SOURCE VARCHAR, ID_COL VARCHAR, LABEL_COL VARCHAR, STAGE VARCHAR, KIND VARCHAR DEFAULT 'document', MAX_IMAGES INTEGER DEFAULT 300)
RETURNS VARCHAR
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python', 'pillow')
HANDLER = 'run'
COMMENT = 'Simple synthetic PNGs per source row (document scan, receipt or label) onto a stage, named <id>.png'
EXECUTE AS CALLER
AS
$$
import io
import random
import re
from PIL import Image, ImageDraw, ImageFilter

IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*){0,2}$")
STAGE = re.compile(r"^@[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z_][A-Za-z0-9_]*){0,2}(/[A-Za-z0-9_/-]*)?$")
SIZES = {"document": (850, 1100), "receipt": (420, 900), "label": (800, 400)}


def draw(text, kind, seed):
    rng = random.Random(seed)
    w, h = SIZES.get(kind, SIZES["document"])
    img = Image.new("RGB", (w, h), (248, 247, 242))
    d = ImageDraw.Draw(img)
    y = 40
    for i, line in enumerate((text or "").split("\n")[:40]):
        d.text((40, y), line[:90], fill=(25, 25, 25))
        y += 24 if i else 36
    if kind == "label":   # a barcode-like strip
        x = 40
        while x < w - 40:
            bw = rng.choice([2, 3, 5])
            d.rectangle([x, h - 120, x + bw, h - 40], fill=(0, 0, 0))
            x += bw + rng.choice([2, 3])
    # a scanned look: slight rotation and blur
    img = img.rotate(rng.uniform(-1.2, 1.2), expand=False, fillcolor=(255, 255, 255)).filter(ImageFilter.GaussianBlur(0.4))
    return img


def run(session, source, id_col, label_col, stage, kind, max_images):
    if not all(IDENT.match(x or "") for x in (source, id_col, label_col)) or not STAGE.match(stage or ""):
        return "Bad identifier or stage"
    rows = session.sql(f"SELECT {id_col}::VARCHAR AS I, {label_col}::VARCHAR AS L FROM {source} LIMIT {int(max_images)}").collect()
    base = stage.rstrip("/")
    for n, r in enumerate(rows):
        buf = io.BytesIO()
        draw(r["L"], kind, n).save(buf, format="PNG")
        buf.seek(0)
        name = re.sub(r"[^A-Za-z0-9_-]", "_", r["I"])
        session.file.put_stream(buf, f"{base}/{name}.png", auto_compress=False, overwrite=True)
    return f"{len(rows)} {kind} images on {base}/"
$$;
