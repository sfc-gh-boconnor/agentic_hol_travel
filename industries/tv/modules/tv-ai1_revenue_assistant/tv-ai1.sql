-- TV-AI1 answer key
-- 1. A tool that reports on one hotel: November occupancy, ADR, RevPAR and cancellations, and what guests say
CREATE OR REPLACE FUNCTION AIHOL.AGENTS.TV_HOTEL_SNAPSHOT(HOTEL_CODE VARCHAR)
RETURNS VARIANT
COMMENT = 'Agent tool: one hotel, its November 2026 occupancy, ADR, RevPAR and cancellations, and its guest scores since September'
AS
$$
    SELECT COALESCE(ARRAY_AGG(OBJECT_CONSTRUCT(
               'hotel_id', h.HOTEL_ID, 'hotel_name', h.HOTEL_NAME, 'brand', h.BRAND, 'city', h.CITY, 'rooms', h.ROOMS,
               'occupancy_pct_november', n.OCC, 'adr_gbp_november', n.ADR, 'revpar_gbp_november', n.REVPAR,
               'cancellation_rate_pct_november_arrivals', b.CXL,
               'avg_survey_score_since_september', s.SCORE, 'top_complaint_since_september', s.TOP_COMPLAINT))[0],
             OBJECT_CONSTRUCT('error', 'No hotel with ID ' || HOTEL_CODE))
      FROM AIHOL.TRAVEL.TV_HOTELS h
      JOIN (SELECT HOTEL_ID,
                   ROUND(SUM(ROOMS_SOLD) / SUM(ROOMS_AVAILABLE) * 100, 1) AS OCC,
                   ROUND(SUM(ROOM_REVENUE_GBP) / NULLIF(SUM(ROOMS_SOLD), 0), 2) AS ADR,
                   ROUND(SUM(ROOM_REVENUE_GBP) / SUM(ROOMS_AVAILABLE), 2) AS REVPAR
              FROM AIHOL.TRAVEL.TV_HOTEL_NIGHTS WHERE STAY_DATE >= '2026-11-01' GROUP BY 1) n USING (HOTEL_ID)
      JOIN (SELECT HOTEL_ID, ROUND(AVG(IFF(IS_CANCELLED, 1, 0)) * 100, 1) AS CXL
              FROM AIHOL.TRAVEL.TV_BOOKINGS WHERE ARRIVAL_DATE >= '2026-11-01' GROUP BY 1) b USING (HOTEL_ID)
      LEFT JOIN (SELECT HOTEL_ID, ROUND(AVG(OVERALL_SCORE), 2) AS SCORE,
                        MODE(IFF(OVERALL_SCORE <= 6, TOPIC, NULL)) AS TOP_COMPLAINT
                   FROM AIHOL.TRAVEL.TV_GUEST_SURVEYS WHERE SUBMITTED_ON >= '2026-09-01' GROUP BY 1) s USING (HOTEL_ID)
     WHERE h.HOTEL_ID = UPPER(HOTEL_CODE)
$$;

-- HT06 is Halcyon House Manchester, under refurbishment since September
SELECT AIHOL.AGENTS.TV_HOTEL_SNAPSHOT('HT06') AS SNAPSHOT;

-- 2. The agent: revenue questions through the semantic view, single hotels through the tool
CREATE OR REPLACE AGENT AIHOL.AGENTS.TV_REVENUE_ASSISTANT
  COMMENT = 'Agentic HOL - travel revenue assistant (TV-AI1)'
  PROFILE = '{"display_name": "Revenue Assistant", "color": "teal"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto
  instructions:
    response: >
      You help Halcyon Hotels Group's revenue managers and general managers. Be brief, give money in
      pounds and occupancy and cancellation rates as percentages, and say which hotel, city or month a figure is for.
    orchestration: >
      For occupancy, ADR, RevPAR, room revenue, rooms sold, bookings or cancellation rates by hotel, brand, city,
      country, month, channel, rate plan or room type, use HotelRevenue.
      If the user gives a hotel ID (HT followed by two digits), call HotelSnapshot.
  tools:
    - tool_spec:
        type: cortex_analyst_text_to_sql
        name: HotelRevenue
        description: Halcyon hotel performance June to November 2026 (occupancy, ADR, RevPAR, room revenue, rooms sold) and bookings (count, cancellation rate) by hotel, brand, city, country, month, channel, rate plan and room type.
    - tool_spec:
        type: generic
        name: HotelSnapshot
        description: Returns one hotel by ID with its November occupancy, ADR, RevPAR and cancellation rate, and its guest survey score and top complaint since September.
        input_schema:
          type: object
          properties:
            hotel_code:
              type: string
              description: The hotel ID, e.g. HT06
          required: [hotel_code]
  tool_resources:
    HotelRevenue:
      semantic_view: AIHOL.ANALYTICS.TV_REVENUE_SV
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
    HotelSnapshot:
      type: function
      identifier: AIHOL.AGENTS.TV_HOTEL_SNAPSHOT
      execution_environment:
        type: warehouse
        warehouse: AIHOL_WH
  $$;
