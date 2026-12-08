// Check my work for this pack. Each check is ONE read-only statement returning OK (boolean) and DETAIL.
// Personal objects: use asCaller and the attendee's LAB_<USER> database (see the engine's lab-scope rules).
type Check = { id: string; label: string; sql: string; hint: string; asCaller?: boolean; byUser?: boolean }

export const CHECKS: Record<string, Check[]> = {
  "XX-DA1": [
    {
      id: "xx-da1-ranked",
      label: "Customers ranked by value",
      sql: "SELECT COUNT(*) >= 10 AS OK, COUNT(*) || ' customers' AS DETAIL FROM AIHOL.XX.XX_CUSTOMERS",
      hint: "The customer table should exist after install: ask the facilitator to check SETUP_STATUS.",
    },
  ],
}

export const PREREQS: Record<string, Check[]> = {}
