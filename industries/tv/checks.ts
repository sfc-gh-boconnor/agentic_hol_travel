// Check my work for the travel pack (industries/tv). Each check is ONE read-only statement returning
// OK and DETAIL, run as the app (AIHOL_ADMIN). Build-schema names (ANALYTICS, AGENTS, ML, GOVERNANCE)
// are rewritten to the attendee's own LAB_<USER> database in a multi-user lab.
type Check = { id: string; label: string; sql: string; hint: string; asCaller?: boolean; byUser?: boolean }

const show = (showSql: string, what: string) =>
  `${showSql} ->> SELECT COUNT(*) > 0 AS OK, IFF(COUNT(*) > 0, '${what} found', '${what} not found') AS DETAIL FROM $1`

export const CHECKS: Record<string, Check[]> = {
  "TV-RM1": [
    {
      id: "tv_rm1_semantic_view",
      label: "Semantic view TV_REVENUE_SV answers RevPAR by city",
      sql: `SELECT COUNT(*) = 18 AND MAX(REVPAR_GBP) > 0 AS OK, COUNT(*) || ' cities returned' AS DETAIL FROM SEMANTIC_VIEW(
              AIHOL.ANALYTICS.TV_REVENUE_SV DIMENSIONS hotels.city METRICS nights.revpar_gbp)`,
      hint: "Keep the logical names from the prompt: table hotels with dimension city, table nights with metric revpar_gbp.",
    },
  ],
  "TV-DS1": [
    {
      id: "tv_ds1_features",
      label: "Booking features built, with cancellations labelled",
      sql: `SELECT COUNT(*) >= 160000 AND COUNT_IF(IS_CANCELLED) BETWEEN 15000 AND 30000 AS OK,
              COUNT(*) || ' bookings, ' || COUNT_IF(IS_CANCELLED) || ' cancelled' AS DETAIL
            FROM AIHOL.ML.TV_BOOKING_FEATURES`,
      hint: "Paste the features prompt; one row per BOOKING_ID with IS_CANCELLED from AIHOL.TRAVEL.TV_BOOKINGS.",
    },
    {
      id: "tv_ds1_scored",
      label: "Every November arrival has a cancellation probability",
      sql: `SELECT COUNT(*) >= 20000 AND COUNT(CANCEL_PROBABILITY) = COUNT(*) AS OK, COUNT(*) || ' November bookings scored' AS DETAIL
            FROM AIHOL.ML.TV_CANCELLATION_SCORES`,
      hint: "Train TV_CANCELLATION_MODEL on arrivals before 1 November 2026, then paste the scoring prompt.",
    },
  ],
  "TV-GX1": [
    {
      id: "tv_gx1_insights",
      label: "Every review read in TV_REVIEW_INSIGHTS",
      sql: `SELECT COUNT(*) >= 400 AND COUNT(TOPIC) >= 400 AND COUNT_IF(WANTS_COMPENSATION) > 0 AS OK,
              COUNT(*) || ' reviews, ' || COUNT(DISTINCT TOPIC) || ' topics, ' || COUNT_IF(WANTS_COMPENSATION) || ' asking for compensation' AS DETAIL
            FROM AIHOL.ANALYTICS.TV_REVIEW_INSIGHTS`,
      hint: "Paste the reviews prompt: the table needs SENTIMENT, TOPIC and WANTS_COMPENSATION for all 400 reviews.",
    },
    {
      id: "tv_gx1_recovery",
      label: "Service recovery list with a drafted reply for each guest",
      sql: `SELECT COUNT(*) > 0 AND COUNT(DRAFT_REPLY) = COUNT(*) AND COUNT_IF(LOYALTY_TIER NOT IN ('Gold', 'Platinum')) = 0 AS OK,
              COUNT(*) || ' Gold and Platinum guests to recover' AS DETAIL
            FROM AIHOL.ANALYTICS.TV_SERVICE_RECOVERY`,
      hint: "Paste the service recovery prompt: negative reviews asking for compensation, Gold or Platinum guests only, with DRAFT_REPLY.",
    },
    {
      id: "tv_gx1_folios",
      label: "Guest folio PDFs read into TV_FOLIO_FIELDS",
      sql: `SELECT COUNT(*) >= 100 AS OK, COUNT(*) || ' folios read' AS DETAIL FROM AIHOL.ANALYTICS.TV_FOLIO_FIELDS`,
      hint: "Paste the folios prompt: one row per PDF on @AIHOL.TRAVEL.TV_FOLIO_PDFS.",
    },
  ],
  "TV-AI1": [
    {
      id: "tv_ai1_tool",
      label: "Function TV_HOTEL_SNAPSHOT returns a hotel",
      sql: `SELECT AIHOL.AGENTS.TV_HOTEL_SNAPSHOT('HT06'):hotel_id::VARCHAR = 'HT06' AS OK,
              COALESCE(AIHOL.AGENTS.TV_HOTEL_SNAPSHOT('HT06'):hotel_name::VARCHAR, 'no hotel returned') AS DETAIL`,
      hint: "Paste the function prompt; name the argument HOTEL_CODE so it doesn't clash with the HOTEL_ID column.",
    },
    {
      id: "tv_ai1_agent",
      label: "Agent TV_REVENUE_ASSISTANT created",
      sql: show("SHOW AGENTS LIKE 'TV_REVENUE_ASSISTANT' IN SCHEMA AIHOL.AGENTS", "TV_REVENUE_ASSISTANT"),
      hint: "Finish TV-RM1 (the semantic view) or press Fast-forward, then paste the agent prompt.",
    },
  ],
  "TV-GOV1": [
    {
      id: "tv_gov1_policies",
      label: "Masking and row access policies protect TV_GUESTS",
      sql: `SELECT COUNT_IF(POLICY_KIND = 'MASKING_POLICY') >= 4 AND COUNT_IF(POLICY_KIND = 'ROW_ACCESS_POLICY') > 0 AS OK,
              COALESCE(LISTAGG(DISTINCT POLICY_NAME, ', '), 'no policies') AS DETAIL
            FROM TABLE(AIHOL.INFORMATION_SCHEMA.POLICY_REFERENCES(REF_ENTITY_NAME => 'AIHOL.GOVERNANCE.TV_GUESTS', REF_ENTITY_DOMAIN => 'TABLE'))`,
      hint: "Paste the masking prompt (email, phone, address and date of birth) and the consent prompt.",
    },
  ],
}

export const PREREQS: Record<string, Check[]> = {
  "TV-AI1": [
    {
      id: "tv_ai1_needs_sv",
      label: "TV-RM1's semantic view TV_REVENUE_SV exists",
      sql: show("SHOW SEMANTIC VIEWS LIKE 'TV_REVENUE_SV' IN SCHEMA AIHOL.ANALYTICS", "TV_REVENUE_SV"),
      hint: "Finish TV-RM1 first, or press Fast-forward to build it.",
    },
  ],
}
