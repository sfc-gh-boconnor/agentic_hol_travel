# XX-DA1: Answer the first business question

| | |
|---|---|
| **Persona** | Data Analyst |
| **Time** | 20 min |
| **Prerequisites** | XX-C0 |

## Business question

> Which customers matter most this quarter, and why?

## What you'll build

- A ranked list of customers by value, with the reason in plain English

## Steps

### Rank the customers by value

Where: Cortex Code sidebar in Snowsight

1. Open **Cortex Code**.
2. Paste the prompt below.

```prompt
Using AIHOL.XX.XX_CUSTOMERS only (do not ask which source to use), list the top 10 customers by LIFETIME_VALUE with their segment. Return one row per customer.
```

Expect: 10 rows, highest value first.

Check: xx-da1-ranked
