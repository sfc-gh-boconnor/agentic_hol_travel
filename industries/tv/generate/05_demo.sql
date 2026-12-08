-- Travel pack: the executive demo's ready-made results (AIHOL_DEMO.TV), read by demo/demo.json.
-- Built by LAB.INSTALL_INDUSTRY_DEMO('tv') after the pack install, from the lab's own tables, so
-- the numbers match what attendees find in TV-RM1, TV-DS1 and TV-GX1. Read-only for attendees.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

-- Group headline: total room revenue, stays, occupancy and RevPAR across all 24 hotels
CREATE OR REPLACE TABLE AIHOL_DEMO.TV.DEMO_HEADLINE AS
WITH nights AS (
    SELECT ROUND(SUM(ROOM_REVENUE_GBP), 0)                                   AS TOTAL_ROOM_REVENUE_GBP,
           ROUND(SUM(ROOMS_SOLD) / NULLIF(SUM(ROOMS_AVAILABLE), 0) * 100, 1) AS GROUP_OCCUPANCY_PCT,
           ROUND(SUM(ROOM_REVENUE_GBP) / NULLIF(SUM(ROOMS_AVAILABLE), 0), 2) AS GROUP_REVPAR_GBP
      FROM AIHOL.TRAVEL.TV_HOTEL_NIGHTS
),
stays AS (
    SELECT COUNT_IF(STATUS = 'Stayed') AS TOTAL_STAYS FROM AIHOL.TRAVEL.TV_BOOKINGS
)
SELECT nights.TOTAL_ROOM_REVENUE_GBP, stays.TOTAL_STAYS,
       nights.GROUP_OCCUPANCY_PCT, nights.GROUP_REVPAR_GBP
  FROM nights CROSS JOIN stays;

-- RevPAR by city across the whole season (June to November 2026)
CREATE OR REPLACE TABLE AIHOL_DEMO.TV.DEMO_REVPAR_BY_CITY AS
SELECT h.CITY,
       ROUND(SUM(n.ROOM_REVENUE_GBP) / NULLIF(SUM(n.ROOMS_AVAILABLE), 0), 2) AS REVPAR_GBP
  FROM AIHOL.TRAVEL.TV_HOTEL_NIGHTS n
  JOIN AIHOL.TRAVEL.TV_HOTELS h ON h.HOTEL_ID = n.HOTEL_ID
 GROUP BY 1
 ORDER BY 2 DESC;

-- Monthly RevPAR and occupancy for the whole group, June to November 2026
CREATE OR REPLACE TABLE AIHOL_DEMO.TV.DEMO_MONTHLY_REVPAR AS
SELECT TO_CHAR(DATE_TRUNC('month', STAY_DATE), 'YYYY-MM') AS MONTH,
       ROUND(SUM(ROOM_REVENUE_GBP) / NULLIF(SUM(ROOMS_AVAILABLE), 0), 2)      AS REVPAR_GBP,
       ROUND(SUM(ROOMS_SOLD) / NULLIF(SUM(ROOMS_AVAILABLE), 0) * 100, 1)      AS OCCUPANCY_PCT
  FROM AIHOL.TRAVEL.TV_HOTEL_NIGHTS
 GROUP BY 1
 ORDER BY 1;

-- Cancellation rate by booking channel
CREATE OR REPLACE TABLE AIHOL_DEMO.TV.DEMO_CHANNEL_CANCELLATIONS AS
SELECT CHANNEL,
       COUNT(*)                                           AS BOOKINGS,
       ROUND(COUNT_IF(IS_CANCELLED) / COUNT(*) * 100, 1) AS CANCELLATION_RATE_PCT
  FROM AIHOL.TRAVEL.TV_BOOKINGS
 GROUP BY 1
 ORDER BY 3 DESC;

-- The riskiest segment: long-lead OTA flexible versus everything else (TV-DS1's signal)
CREATE OR REPLACE TABLE AIHOL_DEMO.TV.DEMO_RISKY_MIX AS
SELECT IFF(CHANNEL = 'OTA' AND RATE_PLAN = 'Flexible' AND LEAD_DAYS >= 60,
           'OTA flexible, 60+ days ahead', 'All other bookings')   AS SEGMENT,
       COUNT(*)                                                     AS BOOKINGS,
       ROUND(COUNT_IF(IS_CANCELLED) / COUNT(*) * 100, 1)           AS CANCELLATION_RATE_PCT
  FROM AIHOL.TRAVEL.TV_BOOKINGS
 GROUP BY 1
 ORDER BY 2 DESC;

-- Top hotels by noise complaint share in surveys from 1 September 2026 (Manchester refurb signal)
CREATE OR REPLACE TABLE AIHOL_DEMO.TV.DEMO_HOTEL_NOISE AS
SELECT h.HOTEL_NAME,
       COUNT(*)                                                            AS SURVEYS,
       ROUND(COUNT_IF(s.TOPIC = 'noisy room') / COUNT(*) * 100, 1)       AS NOISE_SHARE_PCT,
       ROUND(AVG(s.OVERALL_SCORE), 2)                                     AS AVG_SCORE
  FROM AIHOL.TRAVEL.TV_GUEST_SURVEYS s
  JOIN AIHOL.TRAVEL.TV_HOTELS h ON h.HOTEL_ID = s.HOTEL_ID
 WHERE s.SUBMITTED_ON >= '2026-09-01'
 GROUP BY 1
 ORDER BY 3 DESC
 LIMIT 8;

-- Gold and Platinum guests who asked for compensation: the service recovery shortlist
CREATE OR REPLACE TABLE AIHOL_DEMO.TV.DEMO_RECOVERY AS
SELECT r.REVIEW_ID, g.GUEST_ID, g.LOYALTY_TIER, h.HOTEL_NAME,
       r.GENERATED_TOPIC AS TOPIC, r.CHANNEL
  FROM AIHOL.TRAVEL.TV_GUEST_REVIEWS r
  JOIN AIHOL.TRAVEL.TV_GUESTS g ON g.GUEST_ID = r.GUEST_ID
  JOIN AIHOL.TRAVEL.TV_HOTELS h ON h.HOTEL_ID = r.HOTEL_ID
 WHERE r.GENERATED_COMPENSATION = TRUE
   AND g.LOYALTY_TIER IN ('Gold', 'Platinum')
 ORDER BY g.LOYALTY_TIER DESC, r.REVIEW_ID;
