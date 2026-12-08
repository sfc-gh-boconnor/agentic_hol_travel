# TV-GX1: Hear every guest, put it right

| | |
|---|---|
| **Persona** | Guest Experience |
| **Time** | ~35 min |
| **Prerequisites** | TV-C0 |

## Business question
> What are guests unhappy about, which hotel has a problem, and which loyal guests do we need to win back today?

## What you'll build
- Table `ANALYTICS.TV_REVIEW_INSIGHTS`: sentiment, topic and compensation request for every review and complaint email, written by AI SQL
- Table `ANALYTICS.TV_SERVICE_RECOVERY`: unhappy Gold and Platinum guests with a drafted reply
- Table `ANALYTICS.TV_FOLIO_FIELDS`: the total read from 100 guest folio PDFs, checked against the ledger

## Steps
### Read every review once
```prompt
Create the table AIHOL.ANALYTICS.TV_REVIEW_INSIGHTS from all 400 rows in AIHOL.TRAVEL.TV_GUEST_REVIEWS, with REVIEW_ID, BOOKING_ID, GUEST_ID, HOTEL_ID, CHANNEL, REVIEW_TEXT, SENTIMENT from AI_SENTIMENT (the overall label), TOPIC from AI_CLASSIFY with these labels: noisy room, slow check-in, room cleanliness, billing error, friendly staff, great location, comfortable room, breakfast; and WANTS_COMPENSATION from AI_FILTER (does the guest ask for a refund, compensation or loyalty points?). Don't ask which source to use.
```
Expect: 400 rows, each with a sentiment, one of 8 topics and a flag; 44 guests ask for compensation
Check: tv_gx1_insights
**Tip:** score once into a table, then query it as often as you like. Running AI functions again on the same text spends credits again.

### Check AI against the answer key
```prompt
In AIHOL.ANALYTICS.TV_REVIEW_INSIGHTS, compare TOPIC and WANTS_COMPENSATION with GENERATED_TOPIC and GENERATED_COMPENSATION in AIHOL.TRAVEL.TV_GUEST_REVIEWS (joined on REVIEW_ID). Show the share that match for each, and how many compensation requests AI found against the key.
```
Expect: topic 86.5% and compensation 99.3% match; 44 requests found against 41 in the key
**Tip:** this pack's reviews were written by AI from known facts, so you can measure accuracy. With your own reviews you'd label a few hundred by hand.

### Find the hotel with a problem
```prompt
From AIHOL.ANALYTICS.TV_REVIEW_INSIGHTS, show reviews and negative reviews by TOPIC, with one sentence from AI_AGG over the negative reviews that says what went wrong. Then, from AIHOL.TRAVEL.TV_GUEST_SURVEYS submitted from 1 September 2026 joined to TV_HOTELS, show the 5 hotels with the highest share of surveys whose TOPIC is noisy room, with their average OVERALL_SCORE.
```
Expect: slow check-in has the most negative reviews (24); Halcyon House Manchester has 38.7% noise complaints and a 6.44 average score, against 8.1% at the next hotel
**Important:** Manchester is being refurbished. The noise is a building problem, so the fix is room allocation away from the works, not staff training.

### Win back loyal guests
```prompt
Create the table AIHOL.ANALYTICS.TV_SERVICE_RECOVERY from AIHOL.ANALYTICS.TV_REVIEW_INSIGHTS joined to AIHOL.TRAVEL.TV_GUESTS on GUEST_ID, keeping negative reviews where WANTS_COMPENSATION is TRUE and LOYALTY_TIER is Gold or Platinum. Columns: REVIEW_ID, GUEST_ID, LOYALTY_TIER, HOTEL_ID, TOPIC, SENTIMENT and DRAFT_REPLY from AI_COMPLETE with claude-sonnet-4-5: a warm reply under 90 words that apologises for the topic and offers 5,000 loyalty points, in UK English with no placeholders.
```
Expect: 10 Gold and Platinum guests, each with a drafted reply
Check: tv_gx1_recovery
**Tip:** a person still sends the reply. AI drafts it so guest relations can answer the same day.

### Check the disputed folios
```prompt
Create the table AIHOL.ANALYTICS.TV_FOLIO_FIELDS with one row per PDF on stage @AIHOL.TRAVEL.TV_FOLIO_PDFS (use DIRECTORY): FILE_NAME (the relative path) and FIELDS from AI_EXTRACT with TO_FILE, pulling the booking number and the total charged in pounds as a number. Then join to AIHOL.TRAVEL.TV_FOLIO_KEY on FILE_NAME, and compare each total with the ledger: ROOM_REVENUE_GBP from TV_BOOKINGS plus the sum of AMOUNT_GBP from TV_ANCILLARY_SPEND for that BOOKING_ID. Show how many match, how many don't, and how many of those that don't had a survey TOPIC of billing error.
```
Expect: 100 folios read; 70 match the ledger and 30 don't, and all 30 are guests who reported a billing error
Check: tv_gx1_folios
