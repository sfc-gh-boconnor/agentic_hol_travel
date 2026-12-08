-- Travel pack: attendee access. Attendees read the travel data and build everything else
-- themselves (semantic view in TV-RM1, masking in TV-GOV1): nothing is made for them in advance.
USE ROLE AIHOL_ADMIN;
USE WAREHOUSE AIHOL_WH;

GRANT USAGE ON SCHEMA AIHOL.TRAVEL TO ROLE AIHOL_PARTICIPANT;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.TRAVEL TO ROLE AIHOL_PARTICIPANT;
GRANT READ ON STAGE AIHOL.TRAVEL.TV_FOLIO_PDFS TO ROLE AIHOL_PARTICIPANT;
-- the restricted role sees the same tables; TV-GOV1 masks its view of guest personal data
GRANT USAGE ON SCHEMA AIHOL.TRAVEL TO ROLE AIHOL_RESTRICTED;
GRANT SELECT ON ALL TABLES IN SCHEMA AIHOL.TRAVEL TO ROLE AIHOL_RESTRICTED;

COMMENT ON TABLE AIHOL.TRAVEL.TV_HOTELS IS 'Travel pack: 24 Halcyon Hotels Group hotels in UK and European cities (invented brands)';
COMMENT ON TABLE AIHOL.TRAVEL.TV_GUESTS IS 'Travel pack: 30,000 synthetic guests (generated, not real people) with loyalty tiers and marketing consent';
COMMENT ON TABLE AIHOL.TRAVEL.TV_BOOKINGS IS 'Travel pack: one row per booking, arrivals 1 June to 30 November 2026; STATUS Stayed, Cancelled or No-show';
COMMENT ON TABLE AIHOL.TRAVEL.TV_HOTEL_NIGHTS IS 'Travel pack: one row per hotel per night, June to November 2026: rooms available, sold and room revenue';
COMMENT ON TABLE AIHOL.TRAVEL.TV_ANCILLARY_SPEND IS 'Travel pack: restaurant, bar, spa and other charges on stays';
COMMENT ON TABLE AIHOL.TRAVEL.TV_GUEST_SURVEYS IS 'Travel pack: post-stay surveys, overall score 0 to 10 and main topic';
COMMENT ON TABLE AIHOL.TRAVEL.TV_GUEST_REVIEWS IS 'Travel pack: 400 guest reviews and complaint emails written by AI at install';
COMMENT ON TABLE AIHOL.TRAVEL.TV_FOLIO_KEY IS 'Travel pack: which booking each guest folio PDF shows';
