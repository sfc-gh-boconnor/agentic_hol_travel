-- Travel pack: 100 guest folios (final bills) as PDFs, drawn at install from TV_BOOKINGS and
-- TV_ANCILLARY_SPEND, for AI on documents (TV-GX1 reads them with AI_EXTRACT). Folios carry the
-- first name and booking number only. 30 are for guests who reported a billing error: each of those
-- carries a minibar charge of GBP 24.00 that the hotel ledger doesn't have.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.TRAVEL;
SET SEED = 20261207;

CREATE STAGE IF NOT EXISTS AIHOL.TRAVEL.TV_FOLIO_PDFS
    DIRECTORY = (ENABLE = TRUE) ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT = 'Travel pack: guest folio PDFs generated at install (generate/03_assets.sql)';

CREATE OR REPLACE TABLE TV_FOLIO_PICK AS
WITH s AS (
    SELECT BOOKING_ID, TOPIC = 'billing error' AS BILLING_ERROR,
           ROW_NUMBER() OVER (PARTITION BY TOPIC = 'billing error' ORDER BY HASH($SEED, BOOKING_ID, 'folio')) AS RN
      FROM AIHOL.TRAVEL.TV_GUEST_SURVEYS
     WHERE BOOKING_ID IN (SELECT BOOKING_ID FROM AIHOL.TRAVEL.TV_ANCILLARY_SPEND)
)
SELECT BOOKING_ID, BILLING_ERROR FROM s WHERE (BILLING_ERROR AND RN <= 30) OR (NOT BILLING_ERROR AND RN <= 70);

CREATE OR REPLACE TABLE TV_FOLIO_SOURCE AS
WITH a AS (
    SELECT BOOKING_ID, SUM(AMOUNT_GBP) AS EXTRAS_GBP,
           LISTAGG(CATEGORY || '  GBP ' || TRIM(TO_CHAR(AMOUNT_GBP, '9990.00')), '\n') WITHIN GROUP (ORDER BY CHARGE_ID) AS LINES
      FROM AIHOL.TRAVEL.TV_ANCILLARY_SPEND
     WHERE BOOKING_ID IN (SELECT BOOKING_ID FROM TV_FOLIO_PICK)
     GROUP BY 1
)
SELECT 'FO' || SUBSTR(b.BOOKING_ID, 3) AS FOLIO_ID, b.BOOKING_ID,
       h.HOTEL_NAME || ': guest folio' AS TITLE,
       'Booking ' || b.BOOKING_ID || '\n'
       || 'Guest: ' || g.FIRST_NAME || '\n'
       || 'Arrival ' || TO_CHAR(b.ARRIVAL_DATE, 'DD Mon YYYY') || ', departure ' || TO_CHAR(b.DEPARTURE_DATE, 'DD Mon YYYY') || ' (' || b.NIGHTS || ' nights)\n'
       || b.ROOM_TYPE || ' room, ' || b.RATE_PLAN || ' rate: ' || b.NIGHTS || ' x GBP ' || TRIM(TO_CHAR(b.ADR_GBP, '9990.00'))
       || ' = GBP ' || TRIM(TO_CHAR(b.ROOM_REVENUE_GBP, '99990.00')) || '\n'
       || a.LINES || '\n'
       || IFF(p.BILLING_ERROR, 'Minibar  GBP 24.00\n', '')
       || 'Total charged  GBP ' || TRIM(TO_CHAR(b.ROOM_REVENUE_GBP + a.EXTRAS_GBP + IFF(p.BILLING_ERROR, 24, 0), '99990.00')) || '\n'
       || 'Thank you for staying with Halcyon Hotels Group, an invented company for a Snowflake hands-on lab.' AS BODY
  FROM TV_FOLIO_PICK p
  JOIN AIHOL.TRAVEL.TV_BOOKINGS b USING (BOOKING_ID)
  JOIN a USING (BOOKING_ID)
  JOIN AIHOL.TRAVEL.TV_GUESTS g ON g.GUEST_ID = b.GUEST_ID
  JOIN AIHOL.TRAVEL.TV_HOTELS h ON h.HOTEL_ID = b.HOTEL_ID
 ORDER BY FOLIO_ID;

CALL AIHOL.LAB.GEN_PDF_DOCS('AIHOL.TRAVEL.TV_FOLIO_SOURCE', 'FOLIO_ID', 'TITLE', 'BODY', '@AIHOL.TRAVEL.TV_FOLIO_PDFS', 100);
ALTER STAGE AIHOL.TRAVEL.TV_FOLIO_PDFS REFRESH;
-- the answer key for folio extraction: which booking each PDF shows
CREATE OR REPLACE TABLE TV_FOLIO_KEY AS SELECT BOOKING_ID, FOLIO_ID || '.pdf' AS FILE_NAME FROM TV_FOLIO_SOURCE;
DROP TABLE IF EXISTS TV_FOLIO_SOURCE;
DROP TABLE IF EXISTS TV_FOLIO_PICK;
