-- Travel pack: Halcyon Hotels Group (an invented hotel group). Hotels, guests and loyalty tiers,
-- bookings with rates and channels, nightly occupancy, ancillary spend and post-stay surveys,
-- generated in the account (no data files).
-- Deterministic: every value comes from HASH(seed, row, column), so every install is identical.
-- People are synthetic (AIHOL.LAB.GEN_PEOPLE): example.* emails, Ofcom drama phone numbers.
--
-- Planted signals:
--   TV-DS1: long-lead (60+ days) OTA bookings on a flexible rate cancel far more often than
--           anything else; advance purchase (non-refundable) bookings almost never cancel.
--   TV-RM1: Edinburgh in August (festival) has the group's highest room rates and RevPAR.
--   TV-GX1: Halcyon House Manchester is being refurbished from September: noise complaints
--           and low scores there; billing-error folios carry a charge the ledger doesn't have.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;
CREATE SCHEMA IF NOT EXISTS AIHOL.TRAVEL COMMENT = 'Travel pack (industries/tv): generated at install';
USE SCHEMA AIHOL.TRAVEL;

SET SEED = 20261207;

-- 24 hotels in UK and European cities, three invented brands
CREATE OR REPLACE TABLE TV_HOTELS (HOTEL_ID VARCHAR, HOTEL_NAME VARCHAR, BRAND VARCHAR, CITY VARCHAR, COUNTRY VARCHAR,
                                   STAR_RATING INTEGER, ROOMS INTEGER, BASE_RATE_GBP NUMBER(8,2), OPENED_YEAR INTEGER) AS
SELECT * FROM VALUES
    ('HT01', 'Halcyon Grand London Mayfair',     'Halcyon Grand', 'London',     'United Kingdom', 5, 210, 320.00, 2009),
    ('HT02', 'Halcyon House London Southbank',   'Halcyon House', 'London',     'United Kingdom', 4, 180, 210.00, 2014),
    ('HT03', 'Wren Rooms London King''s Cross',  'Wren Rooms',    'London',     'United Kingdom', 3, 160, 135.00, 2019),
    ('HT04', 'Halcyon Grand Edinburgh',          'Halcyon Grand', 'Edinburgh',  'United Kingdom', 5, 140, 245.00, 2011),
    ('HT05', 'Wren Rooms Edinburgh Old Town',    'Wren Rooms',    'Edinburgh',  'United Kingdom', 3, 120, 110.00, 2020),
    ('HT06', 'Halcyon House Manchester',         'Halcyon House', 'Manchester', 'United Kingdom', 4, 170, 150.00, 2012),
    ('HT07', 'Wren Rooms Manchester Piccadilly', 'Wren Rooms',    'Manchester', 'United Kingdom', 3, 130,  95.00, 2021),
    ('HT08', 'Halcyon House Birmingham',         'Halcyon House', 'Birmingham', 'United Kingdom', 4, 150, 140.00, 2015),
    ('HT09', 'Halcyon House Bath',               'Halcyon House', 'Bath',       'United Kingdom', 4,  80, 190.00, 2010),
    ('HT10', 'Wren Rooms York',                  'Wren Rooms',    'York',       'United Kingdom', 3,  90, 100.00, 2018),
    ('HT11', 'Halcyon House Glasgow',            'Halcyon House', 'Glasgow',    'United Kingdom', 4, 140, 135.00, 2016),
    ('HT12', 'Wren Rooms Bristol Harbourside',   'Wren Rooms',    'Bristol',    'United Kingdom', 3, 110, 105.00, 2022),
    ('HT13', 'Halcyon Grand Dublin',             'Halcyon Grand', 'Dublin',     'Ireland',        5, 150, 260.00, 2013),
    ('HT14', 'Halcyon House Paris Marais',       'Halcyon House', 'Paris',      'France',         4, 130, 230.00, 2017),
    ('HT15', 'Halcyon Grand Paris Opera',        'Halcyon Grand', 'Paris',      'France',         5, 120, 340.00, 2008),
    ('HT16', 'Wren Rooms Amsterdam Centraal',    'Wren Rooms',    'Amsterdam',  'Netherlands',    3, 140, 140.00, 2019),
    ('HT17', 'Halcyon House Amsterdam',          'Halcyon House', 'Amsterdam',  'Netherlands',    4, 110, 205.00, 2016),
    ('HT18', 'Halcyon House Barcelona',          'Halcyon House', 'Barcelona',  'Spain',          4, 160, 185.00, 2015),
    ('HT19', 'Wren Rooms Lisbon',                'Wren Rooms',    'Lisbon',     'Portugal',       3, 100, 105.00, 2021),
    ('HT20', 'Halcyon Grand Rome',               'Halcyon Grand', 'Rome',       'Italy',          5, 130, 290.00, 2012),
    ('HT21', 'Wren Rooms Berlin Mitte',          'Wren Rooms',    'Berlin',     'Germany',        3, 150, 115.00, 2020),
    ('HT22', 'Halcyon House Prague',             'Halcyon House', 'Prague',     'Czechia',        4, 120, 145.00, 2018),
    ('HT23', 'Halcyon House Copenhagen',         'Halcyon House', 'Copenhagen', 'Denmark',        4, 100, 215.00, 2017),
    ('HT24', 'Wren Rooms Milan',                 'Wren Rooms',    'Milan',      'Italy',          3, 110, 130.00, 2022);

-- 30,000 guests, built on synthetic people, with loyalty tiers
CALL AIHOL.LAB.GEN_PEOPLE('AIHOL.TRAVEL.TV_PEOPLE', 30000, 20261207, 'en_GB');
CREATE OR REPLACE TABLE TV_GUESTS AS
SELECT 'GS' || SUBSTR(PERSON_ID, 2) AS GUEST_ID,
       FIRST_NAME, LAST_NAME, EMAIL, PHONE, ADDRESS, CITY, POSTCODE, DATE_OF_BIRTH,
       CASE WHEN UNIFORM(0, 99, HASH($SEED, PERSON_ID, 'tier')) < 55 THEN 'Blue'
            WHEN UNIFORM(0, 99, HASH($SEED, PERSON_ID, 'tier')) < 80 THEN 'Silver'
            WHEN UNIFORM(0, 99, HASH($SEED, PERSON_ID, 'tier')) < 94 THEN 'Gold'
            ELSE 'Platinum' END AS LOYALTY_TIER,
       DATEADD(day, -UNIFORM(30, 3600, HASH($SEED, PERSON_ID, 'joined')), '2026-06-01'::DATE) AS MEMBER_SINCE,
       UNIFORM(0, 99, HASH($SEED, PERSON_ID, 'consent')) < 62 AS MARKETING_CONSENT
  FROM TV_PEOPLE;

-- Bookings for arrivals 1 June to 30 November 2026, picked in proportion to each hotel's rooms
CREATE OR REPLACE TABLE TV_HOTEL_PICK AS
SELECT h.*, SUM(ROOMS) OVER (ORDER BY HOTEL_ID) - ROOMS AS CUM_LO, SUM(ROOMS) OVER (ORDER BY HOTEL_ID) AS CUM_HI,
       SUM(ROOMS) OVER () AS TOTAL_ROOMS
  FROM TV_HOTELS h;

CREATE OR REPLACE TABLE TV_BOOKINGS AS
WITH g AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS N FROM TABLE(GENERATOR(ROWCOUNT => 190000))),
a AS (
    SELECT g.N, h.HOTEL_ID, h.CITY, h.BASE_RATE_GBP,
           DATEADD(day, UNIFORM(0, 182, HASH($SEED, g.N, 'arrive')), '2026-06-01'::DATE) AS ARRIVAL_DATE,
           ARRAY_CONSTRUCT(1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 4, 5, 7)[UNIFORM(0, 12, HASH($SEED, g.N, 'nights'))]::INTEGER AS NIGHTS,
           CASE WHEN UNIFORM(0, 99, HASH($SEED, g.N, 'ch')) < 30 THEN 'Direct web'
                WHEN UNIFORM(0, 99, HASH($SEED, g.N, 'ch')) < 40 THEN 'App'
                WHEN UNIFORM(0, 99, HASH($SEED, g.N, 'ch')) < 75 THEN 'OTA'
                WHEN UNIFORM(0, 99, HASH($SEED, g.N, 'ch')) < 90 THEN 'Corporate'
                ELSE 'Phone' END AS CHANNEL,
           UNIFORM(0, 99, HASH($SEED, g.N, 'rate')) AS RP,
           CASE WHEN UNIFORM(0, 99, HASH($SEED, g.N, 'lead')) < 35 THEN UNIFORM(0, 14, HASH($SEED, g.N, 'leadd'))
                WHEN UNIFORM(0, 99, HASH($SEED, g.N, 'lead')) < 70 THEN UNIFORM(15, 59, HASH($SEED, g.N, 'leadd'))
                ELSE UNIFORM(60, 240, HASH($SEED, g.N, 'leadd')) END AS LEAD_DAYS,
           ARRAY_CONSTRUCT('Standard', 'Standard', 'Standard', 'Standard', 'Standard', 'Standard',
                           'Superior', 'Superior', 'Superior', 'Suite')[UNIFORM(0, 9, HASH($SEED, g.N, 'room'))]::VARCHAR AS ROOM_TYPE
      FROM g
      JOIN TV_HOTEL_PICK h
        ON FLOOR(UNIFORM(0, 999999, HASH($SEED, g.N, 'hotel')) * h.TOTAL_ROOMS / 1000000) >= h.CUM_LO
       AND FLOOR(UNIFORM(0, 999999, HASH($SEED, g.N, 'hotel')) * h.TOTAL_ROOMS / 1000000) < h.CUM_HI
     -- quieter in November, busiest in August
     WHERE UNIFORM(0, 99, HASH($SEED, g.N, 'season')) <
           DECODE(MONTH(DATEADD(day, UNIFORM(0, 182, HASH($SEED, g.N, 'arrive')), '2026-06-01'::DATE)),
                  6, 88, 7, 94, 8, 99, 9, 90, 10, 86, 72)
),
b AS (
    SELECT a.*,
           CASE WHEN CHANNEL = 'Corporate' THEN 'Corporate'
                WHEN RP < 30 THEN 'Advance purchase'
                WHEN RP < 50 AND CHANNEL IN ('Direct web', 'App') THEN 'Member'
                ELSE 'Flexible' END AS RATE_PLAN
      FROM a
),
c AS (
    SELECT b.*,
           -- the planted cancellation mix, in tenths of a per cent
           UNIFORM(0, 999, HASH($SEED, N, 'cancel')) <
           CASE WHEN RATE_PLAN = 'Advance purchase' THEN 25
                WHEN CHANNEL = 'OTA' AND RATE_PLAN = 'Flexible' AND LEAD_DAYS >= 60 THEN 520
                WHEN CHANNEL = 'OTA' AND RATE_PLAN = 'Flexible' THEN 200
                WHEN RATE_PLAN = 'Flexible' AND LEAD_DAYS >= 60 THEN 170
                ELSE 85 END AS CANCELLED,
           UNIFORM(0, 999, HASH($SEED, N, 'noshow')) < 15 AS NO_SHOW
      FROM b
)
SELECT 'BK' || LPAD(N, 7, '0') AS BOOKING_ID,
       'GS' || LPAD(1 + MOD(ABS(HASH($SEED, N, 'guest')), 30000), 7, '0') AS GUEST_ID,
       HOTEL_ID,
       DATEADD(day, -LEAD_DAYS, ARRIVAL_DATE) AS BOOKED_ON,
       LEAD_DAYS, ARRIVAL_DATE, NIGHTS, DATEADD(day, NIGHTS, ARRIVAL_DATE) AS DEPARTURE_DATE,
       CHANNEL, RATE_PLAN, ROOM_TYPE,
       ROUND(BASE_RATE_GBP
             * DECODE(ROOM_TYPE, 'Superior', 1.3, 'Suite', 2.2, 1.0)
             * DECODE(RATE_PLAN, 'Advance purchase', 0.85, 'Member', 0.92, 'Corporate', 0.88, 1.0)
             * DECODE(MONTH(ARRIVAL_DATE), 7, 1.1, 8, 1.15, 11, 0.9, 1.0)
             * IFF(CITY = 'Edinburgh' AND MONTH(ARRIVAL_DATE) = 8, 1.9, 1.0)
             * UNIFORM(90, 110, HASH($SEED, N, 'adr')) / 100, 2) AS ADR_GBP,
       ROUND(ADR_GBP * NIGHTS, 2) AS ROOM_REVENUE_GBP,
       CASE WHEN CANCELLED THEN 'Cancelled' WHEN NO_SHOW THEN 'No-show' ELSE 'Stayed' END AS STATUS,
       CANCELLED AS IS_CANCELLED,
       IFF(CANCELLED, DATEADD(day, FLOOR(LEAD_DAYS * UNIFORM(10, 95, HASH($SEED, N, 'cxday')) / 100), DATEADD(day, -LEAD_DAYS, ARRIVAL_DATE)), NULL) AS CANCELLED_ON
  FROM c;

-- One row per hotel per night, 1 June to 30 November 2026: rooms available, sold and room revenue
CREATE OR REPLACE TABLE TV_HOTEL_NIGHTS AS
WITH d AS (SELECT DATEADD(day, ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1, '2026-06-01'::DATE) AS STAY_DATE FROM TABLE(GENERATOR(ROWCOUNT => 183))),
k AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1 AS K FROM TABLE(GENERATOR(ROWCOUNT => 7))),
sold AS (
    SELECT b.HOTEL_ID, DATEADD(day, k.K, b.ARRIVAL_DATE) AS STAY_DATE, COUNT(*) AS ROOMS_SOLD, SUM(b.ADR_GBP) AS ROOM_REVENUE_GBP
      FROM TV_BOOKINGS b JOIN k ON k.K < b.NIGHTS
     WHERE b.STATUS = 'Stayed'
     GROUP BY 1, 2
)
SELECT h.HOTEL_ID, d.STAY_DATE, h.ROOMS AS ROOMS_AVAILABLE,
       COALESCE(s.ROOMS_SOLD, 0) AS ROOMS_SOLD, ROUND(COALESCE(s.ROOM_REVENUE_GBP, 0), 2) AS ROOM_REVENUE_GBP
  FROM TV_HOTELS h CROSS JOIN d
  LEFT JOIN sold s ON s.HOTEL_ID = h.HOTEL_ID AND s.STAY_DATE = d.STAY_DATE;

-- Ancillary spend on stays: higher tiers spend more
CREATE OR REPLACE TABLE TV_ANCILLARY_SPEND AS
WITH k AS (SELECT ROW_NUMBER() OVER (ORDER BY SEQ4()) AS K FROM TABLE(GENERATOR(ROWCOUNT => 3))),
x AS (
    SELECT b.BOOKING_ID, b.GUEST_ID, b.HOTEL_ID, b.ARRIVAL_DATE, b.NIGHTS, k.K, g.LOYALTY_TIER,
           ARRAY_CONSTRUCT('Restaurant', 'Restaurant', 'Bar', 'Bar', 'Room service', 'Spa', 'Parking', 'Late checkout', 'Minibar')
               [UNIFORM(0, 8, HASH($SEED, b.BOOKING_ID, k.K, 'cat'))]::VARCHAR AS CATEGORY
      FROM TV_BOOKINGS b JOIN TV_GUESTS g USING (GUEST_ID) CROSS JOIN k
     WHERE b.STATUS = 'Stayed'
       AND UNIFORM(0, 99, HASH($SEED, b.BOOKING_ID, k.K, 'keep')) < DECODE(g.LOYALTY_TIER, 'Platinum', 75, 'Gold', 60, 'Silver', 45, 35)
)
SELECT 'AN' || LPAD(ROW_NUMBER() OVER (ORDER BY BOOKING_ID, K), 7, '0') AS CHARGE_ID,
       BOOKING_ID, GUEST_ID, HOTEL_ID,
       DATEADD(day, MOD(ABS(HASH($SEED, BOOKING_ID, K, 'day')), NIGHTS), ARRIVAL_DATE) AS CHARGED_ON,
       CATEGORY,
       ROUND(DECODE(CATEGORY, 'Restaurant', 45, 'Bar', 22, 'Room service', 30, 'Spa', 85, 'Parking', 25, 'Late checkout', 40, 14)
             * DECODE(LOYALTY_TIER, 'Platinum', 1.5, 'Gold', 1.25, 1.0)
             * UNIFORM(60, 160, HASH($SEED, BOOKING_ID, K, 'amt')) / 100, 2) AS AMOUNT_GBP
  FROM x;

-- Post-stay surveys from about 1 in 4 stays: an overall score (0 to 10) and the main topic
CREATE OR REPLACE TABLE TV_GUEST_SURVEYS AS
WITH x AS (
    SELECT b.*,
           UNIFORM(0, 99, HASH($SEED, b.BOOKING_ID, 'topic')) AS T,
           b.HOTEL_ID = 'HT06' AND b.ARRIVAL_DATE >= '2026-09-01' AS REFURB
      FROM TV_BOOKINGS b
     WHERE b.STATUS = 'Stayed' AND b.DEPARTURE_DATE <= '2026-11-30'
       AND UNIFORM(0, 99, HASH($SEED, b.BOOKING_ID, 'survey')) < 24
),
y AS (
    SELECT x.*,
           CASE WHEN REFURB AND T < 45 THEN 'noisy room'
                WHEN T < 6  THEN 'noisy room'
                WHEN T < 13 THEN 'slow check-in'
                WHEN T < 19 THEN 'room cleanliness'
                WHEN T < 23 THEN 'billing error'
                WHEN T < 48 THEN 'friendly staff'
                WHEN T < 70 THEN 'great location'
                WHEN T < 86 THEN 'comfortable room'
                ELSE 'breakfast' END AS TOPIC
      FROM x
)
SELECT 'SV' || SUBSTR(BOOKING_ID, 3) AS SURVEY_ID, BOOKING_ID, GUEST_ID, HOTEL_ID,
       DATEADD(day, UNIFORM(1, 6, HASH($SEED, BOOKING_ID, 'sent')), DEPARTURE_DATE) AS SUBMITTED_ON,
       TOPIC,
       IFF(TOPIC IN ('noisy room', 'slow check-in', 'room cleanliness', 'billing error'),
           UNIFORM(1, 6, HASH($SEED, BOOKING_ID, 'score')), UNIFORM(7, 10, HASH($SEED, BOOKING_ID, 'score'))) AS OVERALL_SCORE,
       OVERALL_SCORE >= 7 AS WOULD_RETURN
  FROM y;

-- Working tables are inputs only
DROP TABLE IF EXISTS TV_PEOPLE;
DROP TABLE IF EXISTS TV_HOTEL_PICK;
