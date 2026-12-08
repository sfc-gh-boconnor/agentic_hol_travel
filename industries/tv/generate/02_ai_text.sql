-- Travel pack: 400 guest reviews and complaint emails written by AI at install, each from facts in
-- the tables (the hotel, the stay, the survey topic and score, and whether the guest asks for
-- compensation), so the text matches the data.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
USE SCHEMA AIHOL.TRAVEL;
SET SEED = 20261207;

CREATE OR REPLACE TABLE TV_REVIEW_FACTS AS
WITH s AS (
    SELECT s.*, ROW_NUMBER() OVER (ORDER BY HASH($SEED, s.SURVEY_ID, 'pick')) AS RN
      FROM AIHOL.TRAVEL.TV_GUEST_SURVEYS s
)
SELECT 'RV' || LPAD(s.RN, 5, '0') AS REVIEW_ID,
       s.SURVEY_ID, s.BOOKING_ID, s.GUEST_ID, s.HOTEL_ID, s.SUBMITTED_ON,
       g.FIRST_NAME, g.LOYALTY_TIER, h.HOTEL_NAME, h.CITY, b.NIGHTS, b.ROOM_TYPE,
       s.TOPIC, s.OVERALL_SCORE,
       CASE WHEN s.OVERALL_SCORE <= 2 THEN 1 WHEN s.OVERALL_SCORE <= 4 THEN 2 WHEN s.OVERALL_SCORE <= 6 THEN 3
            WHEN s.OVERALL_SCORE <= 8 THEN 4 ELSE 5 END AS STARS,
       s.OVERALL_SCORE <= 6 AND UNIFORM(0, 99, HASH($SEED, s.SURVEY_ID, 'comp')) < 45 AS WANTS_COMPENSATION,
       IFF(s.OVERALL_SCORE <= 6 AND UNIFORM(0, 99, HASH($SEED, s.SURVEY_ID, 'kind')) < 40, 'Email', 'Review') AS CHANNEL,
       ARRAY_CONSTRUCT('a family holiday', 'a business trip', 'a weekend break', 'a city break with friends', 'an anniversary')
           [UNIFORM(0, 4, HASH($SEED, s.SURVEY_ID, 'trip'))]::VARCHAR AS TRIP
  FROM s
  JOIN AIHOL.TRAVEL.TV_GUESTS g USING (GUEST_ID)
  JOIN AIHOL.TRAVEL.TV_HOTELS h ON h.HOTEL_ID = s.HOTEL_ID
  JOIN AIHOL.TRAVEL.TV_BOOKINGS b ON b.BOOKING_ID = s.BOOKING_ID
 WHERE s.RN <= 400;

CALL AIHOL.LAB.GEN_AI_TEXT(
    'AIHOL.TRAVEL.TV_REVIEW_FACTS', 'REVIEW_ID',
    '''Write '' || IFF(CHANNEL = ''Email'', ''a short complaint email to the guest relations team'', ''a short online hotel review (3 to 6 sentences)'')
       || '' from a guest called '' || FIRST_NAME || '', a '' || LOYALTY_TIER || '' tier loyalty member, about a '' || NIGHTS
       || ''-night stay in a '' || ROOM_TYPE || '' room at '' || HOTEL_NAME || '' in '' || CITY || '' on '' || TRIP
       || ''. The guest rates the stay '' || STARS || '' out of 5 and the main thing they write about is '' || TOPIC || ''. ''
       || IFF(WANTS_COMPENSATION, ''The guest clearly asks for a refund, compensation or loyalty points to make up for it. '', ''The guest does not ask for any refund or compensation. '')
       || ''Use UK English. Do not include any surname, booking number, address, phone number or email address. Reply with the text only.''',
    'AIHOL.TRAVEL.TV_REVIEW_TEXT', 'claude-sonnet-4-5');

CREATE OR REPLACE TABLE TV_GUEST_REVIEWS AS
SELECT f.REVIEW_ID, f.SURVEY_ID, f.BOOKING_ID, f.GUEST_ID, f.HOTEL_ID, f.CHANNEL, f.SUBMITTED_ON, t.TEXT AS REVIEW_TEXT,
       f.TOPIC AS GENERATED_TOPIC, f.STARS AS GENERATED_STARS, f.WANTS_COMPENSATION AS GENERATED_COMPENSATION
  FROM TV_REVIEW_FACTS f JOIN TV_REVIEW_TEXT t USING (REVIEW_ID);
COMMENT ON COLUMN TV_GUEST_REVIEWS.GENERATED_TOPIC IS 'The topic the review was written about: the answer key for TV-GX1';
COMMENT ON COLUMN TV_GUEST_REVIEWS.GENERATED_STARS IS 'The star rating the review was written with: answer key for TV-GX1';
COMMENT ON COLUMN TV_GUEST_REVIEWS.GENERATED_COMPENSATION IS 'Whether the guest was written as asking for compensation: answer key for TV-GX1';
DROP TABLE IF EXISTS TV_REVIEW_FACTS;
DROP TABLE IF EXISTS TV_REVIEW_TEXT;
