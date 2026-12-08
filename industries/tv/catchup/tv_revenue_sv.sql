-- =====================================================
-- TRAVEL PACK - CATCH-UP SCRIPT
-- REVENUE SEMANTIC VIEW (what TV-RM1 builds)
-- Run by the Fast-forward button when an attendee skipped TV-RM1 and needs TV_REVENUE_SV (TV-AI1).
-- Safe to re-run. Keep in step with modules/tv-rm1_revenue_pulse/tv-rm1.sql.
-- =====================================================
USE ROLE {{ LAB_ROLE }};
USE SECONDARY ROLES NONE;   -- see exactly what an attendee sees
USE WAREHOUSE AIHOL_WH;
USE SCHEMA {{ LAB_DB }}.ANALYTICS;

CALL AIHOL.LAB.CATCHUP_STEP(1, 1, 'Building the hotel revenue semantic view: occupancy, ADR and RevPAR');
CREATE OR REPLACE SEMANTIC VIEW {{ LAB_DB }}.ANALYTICS.TV_REVENUE_SV
  TABLES (
    nights AS AIHOL.TRAVEL.TV_HOTEL_NIGHTS PRIMARY KEY (HOTEL_ID, STAY_DATE) WITH SYNONYMS = ('hotel nights', 'room nights', 'occupancy') COMMENT = 'One row per hotel per night, June to November 2026',
    hotels AS AIHOL.TRAVEL.TV_HOTELS PRIMARY KEY (HOTEL_ID) WITH SYNONYMS = ('hotels', 'properties') COMMENT = 'One row per Halcyon hotel',
    bookings AS AIHOL.TRAVEL.TV_BOOKINGS PRIMARY KEY (BOOKING_ID) WITH SYNONYMS = ('reservations', 'bookings') COMMENT = 'One row per booking, arrivals June to November 2026'
  )
  RELATIONSHIPS (
    night_hotel AS nights (HOTEL_ID) REFERENCES hotels,
    booking_hotel AS bookings (HOTEL_ID) REFERENCES hotels
  )
  FACTS (
    nights.rooms_available AS ROOMS_AVAILABLE,
    bookings.lead_days AS LEAD_DAYS
  )
  DIMENSIONS (
    hotels.hotel_id AS HOTEL_ID, hotels.hotel_name AS HOTEL_NAME, hotels.brand AS BRAND,
    hotels.city AS CITY, hotels.country AS COUNTRY,
    nights.stay_date AS STAY_DATE WITH SYNONYMS = ('night', 'date'),
    nights.stay_month AS DATE_TRUNC('month', STAY_DATE) WITH SYNONYMS = ('month'),
    bookings.channel AS CHANNEL WITH SYNONYMS = ('booking channel', 'source'),
    bookings.rate_plan AS RATE_PLAN WITH SYNONYMS = ('rate', 'rate code'),
    bookings.room_type AS ROOM_TYPE, bookings.status AS STATUS,
    bookings.arrival_month AS DATE_TRUNC('month', ARRIVAL_DATE)
  )
  METRICS (
    nights.occupancy_pct AS ROUND(SUM(ROOMS_SOLD) / NULLIF(SUM(ROOMS_AVAILABLE), 0) * 100, 1) WITH SYNONYMS = ('occupancy', 'occupancy rate') COMMENT = 'Rooms sold over rooms available, per cent',
    nights.adr_gbp AS ROUND(SUM(ROOM_REVENUE_GBP) / NULLIF(SUM(ROOMS_SOLD), 0), 2) WITH SYNONYMS = ('ADR', 'average daily rate', 'average room rate') COMMENT = 'Room revenue per room sold, GBP',
    nights.revpar_gbp AS ROUND(SUM(ROOM_REVENUE_GBP) / NULLIF(SUM(ROOMS_AVAILABLE), 0), 2) WITH SYNONYMS = ('RevPAR', 'revenue per available room') COMMENT = 'Room revenue per room available, GBP',
    nights.total_room_revenue_gbp AS SUM(ROOM_REVENUE_GBP) WITH SYNONYMS = ('room revenue', 'rooms revenue'),
    nights.total_rooms_sold AS SUM(ROOMS_SOLD) WITH SYNONYMS = ('room nights sold'),
    bookings.booking_count AS COUNT(BOOKING_ID) WITH SYNONYMS = ('number of bookings'),
    bookings.cancellation_rate_pct AS ROUND(AVG(IFF(IS_CANCELLED, 1, 0)) * 100, 1) WITH SYNONYMS = ('cancellation rate', 'cancellations')
  )
  COMMENT = 'Halcyon revenue: one definition of occupancy, ADR, RevPAR and cancellations (TV-RM1)';
