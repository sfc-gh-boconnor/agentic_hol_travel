# TV-C0: Tour the hotel group's data estate

| | |
|---|---|
| **Persona** | Everyone |
| **Time** | ~10 min |
| **Prerequisites** | None. The travel data is generated in this account at install (`AIHOL.TRAVEL`) |

## Business question
> What does a hotel group know about its rooms, its bookings and its guests, and where does it live?

## What you'll build
- A one-page picture of Halcyon Hotels Group's data: hotels, guests, bookings, nightly occupancy, spend, surveys and reviews
- Bookings, room revenue and cancellations by brand, and spend per stay by loyalty tier

## Steps
### Open Cortex Code
Where: the **CoCo** tab, **New session**
1. At the top left of Snowsight, switch the toggle from **Home** to **CoCo**.
2. Press **New session**.
3. Paste each prompt in this module into the **How can I help?** box, and **Allow** the queries.
Expect: the Cortex Code screen with a **How can I help?** box

### See what the hotel group holds
```prompt
Describe the travel data in AIHOL.TRAVEL: TV_HOTELS, TV_GUESTS, TV_BOOKINGS, TV_HOTEL_NIGHTS, TV_ANCILLARY_SPEND, TV_GUEST_SURVEYS and TV_GUEST_REVIEWS, plus the guest folio PDFs on stage @AIHOL.TRAVEL.TV_FOLIO_PDFS. Give row counts, the key columns and how the tables join (HOTEL_ID, GUEST_ID, BOOKING_ID). Don't ask which database to use.
```
Expect: 24 hotels, 30,000 guests, 167,708 bookings, 4,392 hotel nights, 188,175 ancillary charges, 34,536 surveys, 400 reviews and 100 folio PDFs
**Tip:** Halcyon Hotels Group and its brands are invented, and every guest is synthetic. Emails use reserved example domains and phone numbers are reserved for drama, so none belongs to a real person.

### See where the money comes from
```prompt
Using AIHOL.TRAVEL.TV_BOOKINGS joined to TV_HOTELS on HOTEL_ID, show bookings, room revenue on stays (ROOM_REVENUE_GBP where STATUS = 'Stayed') and the cancellation rate (IS_CANCELLED) by BRAND. Then, from TV_GUESTS joined to their stayed bookings and TV_ANCILLARY_SPEND, show guests and ancillary spend per stay by LOYALTY_TIER. Sort each by the largest first.
```
Expect: Halcyon House earns the most room revenue (£34.6m); Platinum guests spend £135.53 per stay on extras against £42.01 for Blue
