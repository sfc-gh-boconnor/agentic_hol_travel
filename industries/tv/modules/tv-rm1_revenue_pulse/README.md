# TV-RM1: Know what every room is earning

| | |
|---|---|
| **Persona** | Revenue Manager |
| **Time** | ~30 min |
| **Prerequisites** | TV-C0 |

## Business question
> Where and when are our rooms worth most, and which channels bring bookings that actually stay?

## What you'll build
- Semantic view `ANALYTICS.TV_REVENUE_SV`: one definition of occupancy, ADR (average daily rate), RevPAR (revenue per available room) and cancellations
- Answers by month, city and channel from that one definition

## Steps
### Define the revenue numbers once
```prompt
Create the semantic view AIHOL.ANALYTICS.TV_REVENUE_SV over AIHOL.TRAVEL: logical tables nights (TV_HOTEL_NIGHTS, key HOTEL_ID and STAY_DATE), hotels (TV_HOTELS, key HOTEL_ID) and bookings (TV_BOOKINGS, key BOOKING_ID), with nights and bookings both joined to hotels on HOTEL_ID. Dimensions: hotels.hotel_id, hotels.hotel_name, hotels.brand, hotels.city, hotels.country, nights.stay_date, nights.stay_month (month of STAY_DATE), bookings.channel, bookings.rate_plan, bookings.room_type, bookings.status, bookings.arrival_month. Metrics: nights.occupancy_pct (SUM(ROOMS_SOLD) / SUM(ROOMS_AVAILABLE) x 100), nights.adr_gbp (SUM(ROOM_REVENUE_GBP) / SUM(ROOMS_SOLD)), nights.revpar_gbp (SUM(ROOM_REVENUE_GBP) / SUM(ROOMS_AVAILABLE)), nights.total_room_revenue_gbp, nights.total_rooms_sold, bookings.booking_count and bookings.cancellation_rate_pct (share of IS_CANCELLED x 100). Don't give a metric the same name as a column. Add synonyms such as ADR and RevPAR. Don't ask which source to use.
```
Expect: the semantic view created, with 3 tables, 12 dimensions and 7 metrics
Check: tv_rm1_semantic_view
**Tip:** RevPAR is occupancy times ADR. Defining all three once stops every team computing them a little differently.

### Read the season
```prompt
Using the semantic view AIHOL.ANALYTICS.TV_REVENUE_SV, show occupancy, ADR and RevPAR by stay month from June to November 2026.
```
Expect: August peaks at 75.8% occupancy, £253.68 ADR and £192.33 RevPAR; November is the low at 56.3% and £105.31 RevPAR

### Find where rooms are worth most
```prompt
Using the semantic view AIHOL.ANALYTICS.TV_REVENUE_SV, which 5 city and stay month combinations had the highest RevPAR, with their ADR and occupancy?
```
Expect: Edinburgh in August leads at £331.52 RevPAR (£434.91 ADR, 76.2% occupancy), ahead of Paris at £283.11
**Tip:** Edinburgh's lead is rate, not occupancy: the festival month lets the hotels charge far more for the same rooms.

### See which channels stick
```prompt
Using the semantic view AIHOL.ANALYTICS.TV_REVENUE_SV, show bookings and the cancellation rate by booking channel, highest cancellation rate first.
```
Expect: OTA bookings cancel at 21.3%, against about 8% for direct web, app, phone and corporate
**Important:** a cancelled room has to be resold. TV-DS1 finds which bookings are about to cancel before they do.
