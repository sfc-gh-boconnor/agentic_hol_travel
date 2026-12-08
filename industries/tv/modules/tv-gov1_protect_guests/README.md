# TV-GOV1: Protect guest data, respect consent

| | |
|---|---|
| **Persona** | Governance |
| **Time** | ~25 min |
| **Prerequisites** | TV-C0 |

## Business question
> Can analysts and the loyalty team work with guest data without seeing personal details, and can marketing only ever reach guests who said yes?

## What you'll build
- Table `GOVERNANCE.TV_GUESTS`: your governed copy of the guests
- Masking policies `GOVERNANCE.TV_MASK_CONTACT` (email, phone, address) and `GOVERNANCE.TV_MASK_DOB` (birthday to year)
- Row access policy `GOVERNANCE.TV_CONSENTED_ONLY`: only consenting guests are visible outside the admin role

## Steps
### Take a governed copy
```prompt
Create the table AIHOL.GOVERNANCE.TV_GUESTS as a copy of AIHOL.TRAVEL.TV_GUESTS, and tell me which columns hold personal data.
```
Expect: 30,000 rows; FIRST_NAME, LAST_NAME, EMAIL, PHONE, ADDRESS, CITY, POSTCODE and DATE_OF_BIRTH flagged as personal data

### Mask personal details
```prompt
Create the masking policy AIHOL.GOVERNANCE.TV_MASK_CONTACT for strings that shows the value only when the role AIHOL_ADMIN is in the session and '*** masked ***' otherwise, and apply it to EMAIL, PHONE and ADDRESS on AIHOL.GOVERNANCE.TV_GUESTS. Then create the masking policy AIHOL.GOVERNANCE.TV_MASK_DOB for dates that shows the full date to AIHOL_ADMIN and only 1 January of the birth year to anyone else, and apply it to DATE_OF_BIRTH.
```
Expect: both policies created and set on four columns
**Tip:** masking the birthday to the year keeps age bands useful for loyalty analysis without exposing the date.

### Only reach guests who said yes
```prompt
Create the row access policy AIHOL.GOVERNANCE.TV_CONSENTED_ONLY on a BOOLEAN that lets AIHOL_ADMIN see every row and any other role only rows where it's TRUE, and add it to AIHOL.GOVERNANCE.TV_GUESTS on MARKETING_CONSENT. Then, with secondary roles off, switch to the role AIHOL_RESTRICTED, count the rows and the Gold or Platinum guests, and show 5 guests with LOYALTY_TIER, EMAIL, PHONE and DATE_OF_BIRTH.
```
Expect: as AIHOL_RESTRICTED, 18,621 consenting guests (62%), 3,666 of them Gold or Platinum, every email and phone masked and birthdays shown as 1 January
Check: tv_gov1_policies
**Important:** the policies travel with the table: Analyst, agents and dashboards built on it inherit them.
