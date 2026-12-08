# TV-DS1: Find the bookings about to cancel

| | |
|---|---|
| **Persona** | Data Scientist |
| **Time** | ~35 min |
| **Prerequisites** | TV-C0 |

## Business question
> Which bookings on the books are likely to cancel, so revenue can overbook safely and reach out first?

## What you'll build
- Table `ML.TV_BOOKING_FEATURES`: each booking's hotel, channel, rate plan, lead time, length, rate, guest tier and prior stays, and whether it cancelled
- Classification model `ML.TV_CANCELLATION_MODEL`, trained in SQL on June to October arrivals
- Table `ML.TV_CANCELLATION_SCORES`: a cancellation probability for every November arrival

## Steps
### Build the features
```prompt
Create the table AIHOL.ML.TV_BOOKING_FEATURES with one row per BOOKING_ID from AIHOL.TRAVEL.TV_BOOKINGS: ARRIVAL_DATE, BRAND and CITY (from TV_HOTELS on HOTEL_ID), CHANNEL, RATE_PLAN, ROOM_TYPE, LEAD_DAYS, NIGHTS, ADR_GBP, ARRIVAL_DAY (day name of ARRIVAL_DATE), LOYALTY_TIER (from TV_GUESTS on GUEST_ID), PRIOR_STAYS (the guest's bookings with STATUS = 'Stayed' and DEPARTURE_DATE on or before this booking's BOOKED_ON, 0 if none) and IS_CANCELLED. Then show the total, the number cancelled, and how many arrive before and from 1 November 2026. Don't ask which source to use.
```
Expect: 167,708 bookings, 21,317 cancelled (12.7%); 145,135 arrive June to October and 22,573 in November
Check: tv_ds1_features

### Train the model
```prompt
Train a Snowflake ML classification model AIHOL.ML.TV_CANCELLATION_MODEL on the rows of AIHOL.ML.TV_BOOKING_FEATURES with ARRIVAL_DATE before 1 November 2026, target IS_CANCELLED, using BRAND, CITY, CHANNEL, RATE_PLAN, ROOM_TYPE, LEAD_DAYS, NIGHTS, ADR_GBP, ARRIVAL_DAY, LOYALTY_TIER and PRIOR_STAYS. Then show its global evaluation metrics and feature importance.
```
Expect: the model trained in about 30 seconds with an AUC of 0.76; LEAD_DAYS and ADR_GBP are the top features
**Tip:** training on earlier arrivals and scoring later ones is how you'd use it for real: the model never sees November.

### Score November and find the risky mix
```prompt
Create AIHOL.ML.TV_CANCELLATION_SCORES with BOOKING_ID, ARRIVAL_DATE, CHANNEL, RATE_PLAN, LEAD_DAYS, IS_CANCELLED and CANCEL_PROBABILITY (the probability of TRUE) from AIHOL.ML.TV_CANCELLATION_MODEL for every booking in TV_BOOKING_FEATURES arriving from 1 November 2026. Then compare the average CANCEL_PROBABILITY with the actual cancellation rate for OTA bookings on a Flexible rate made 60 or more days ahead against all other bookings, and the same by RATE_PLAN.
```
Expect: 22,573 bookings scored. Long-lead OTA flexible bookings score 0.51 and 48% really cancelled, against 0.10 and 10% for everything else; advance purchase scores 0.03
Check: tv_ds1_scored
**Important:** the model was right on bookings it never saw. Of the 1,683 November bookings scoring 0.4 or more, 809 cancelled.
**Tip:** a deposit or a nudge to an advance purchase rate on long-lead OTA flexible bookings protects that revenue.
