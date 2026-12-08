# TV-AI1: Build a revenue assistant for every hotel

| | |
|---|---|
| **Persona** | AI Builder |
| **Time** | ~35 min |
| **Prerequisites** | TV-RM1 (the semantic view `ANALYTICS.TV_REVENUE_SV`), or Fast-forward `tv_revenue_sv` |

## Business question
> Can a general manager ask how their hotel is trading, or check one property, without waiting for the revenue team?

## What you'll build
- Function `AGENTS.TV_HOTEL_SNAPSHOT`: one hotel's November occupancy, ADR, RevPAR and cancellations, and what guests say
- Agent `AGENTS.TV_REVENUE_ASSISTANT`: revenue questions through `TV_REVENUE_SV`, single hotels through the snapshot tool

## Steps
### Start from the revenue semantic view
If you did TV-RM1, skip this step.
1. At the top of this page, press **Fast-forward**.
2. Choose **Hotel revenue semantic view**, then **Run**.
**Tip:** Fast-forward builds TV-RM1's semantic view in your own database, so you can start here.
Expect: **Completed with Fast-forward** on this page

### Give the agent a hotel snapshot tool
```prompt
Create the function AIHOL.AGENTS.TV_HOTEL_SNAPSHOT(HOTEL_CODE VARCHAR) returning VARIANT (name the argument HOTEL_CODE, so it doesn't clash with the HOTEL_ID column): one hotel from AIHOL.TRAVEL.TV_HOTELS with its name, brand, city and rooms; its November 2026 occupancy, ADR and RevPAR from AIHOL.TRAVEL.TV_HOTEL_NIGHTS (STAY_DATE from 1 November); the cancellation rate of its November arrivals from AIHOL.TRAVEL.TV_BOOKINGS; and its average OVERALL_SCORE and most common complaint (TOPIC on surveys scoring 6 or less) from AIHOL.TRAVEL.TV_GUEST_SURVEYS submitted from 1 September. Use joins to grouped subqueries, not correlated subqueries. Return an error object when there's no such hotel. Test it on HT06.
```
Expect: a JSON object for HT06 (Halcyon House Manchester): 58.8% occupancy, £154.48 ADR, £90.87 RevPAR and 11.6% cancellations in November, a 6.44 survey score and noisy room as the top complaint
Check: tv_ai1_tool
**Tip:** test the function with a literal hotel ID. Calling it once per row of a table isn't supported for a function like this.

### Build the revenue assistant
```prompt
Create the Cortex Agent AIHOL.AGENTS.TV_REVENUE_ASSISTANT with two tools: HotelRevenue, a Cortex Analyst tool on the semantic view AIHOL.ANALYTICS.TV_REVENUE_SV, and HotelSnapshot, the function AIHOL.AGENTS.TV_HOTEL_SNAPSHOT (input hotel_code), both on warehouse AIHOL_WH. Instructions: answer briefly in pounds, give occupancy and cancellation rates as percentages, use HotelRevenue for questions by hotel, brand, city, month, channel or rate plan, and HotelSnapshot when given a hotel ID starting HT.
```
Expect: the agent created
Check: tv_ai1_agent

### Ask it
Where: **AI & ML** > **Agents** > **TV_REVENUE_ASSISTANT** > **Preview**
1. Ask: "Which city had the highest RevPAR in August 2026?"
2. Ask: "How is hotel HT06 doing in November, and what are guests complaining about?"
Expect: Edinburgh at £331.52 from HotelRevenue, then HT06's 58.8% occupancy, £90.87 RevPAR and noisy rooms from HotelSnapshot
**Important:** the agent answers from the semantic view's definitions, so its numbers match TV-RM1.
