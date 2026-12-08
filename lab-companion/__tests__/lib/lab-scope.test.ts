import { describe, expect, it } from "vitest"
import { CHECKS, PREREQS } from "@/lib/checks"
import { namespaceFor, scopeDeep, scopeText, SHARED_NAMESPACE } from "@/lib/lab-scope"

const ns = namespaceFor("ada.lovelace@example.com")
const all = [...Object.values(CHECKS).flat(), ...Object.values(PREREQS ?? {}).flat()]

describe("lab-scope (multi-user lab namespaces)", () => {
  it("derives the attendee's database, role and suffix", () => {
    expect(ns).toEqual({ db: "LAB_ADA_LOVELACE_EXAMPLE_COM", role: "AIHOL_U_ADA_LOVELACE_EXAMPLE_COM", suffix: "_ADA_LOVELACE_EXAMPLE_COM" })
  })

  it("leaves standalone text alone, apart from catch-up template variables", () => {
    const sql = "USE ROLE {{ LAB_ROLE }}; CREATE VIEW {{ LAB_DB }}.ANALYTICS.X AS SELECT 1 FROM AIHOL.ANALYTICS.Y"
    expect(scopeText(sql, SHARED_NAMESPACE)).toBe("USE ROLE AIHOL_PARTICIPANT; CREATE VIEW AIHOL.ANALYTICS.X AS SELECT 1 FROM AIHOL.ANALYTICS.Y")
    for (const c of all) expect(scopeText(c.sql, SHARED_NAMESPACE)).toBe(c.sql)
  })

  it("moves build schemas, keeps source data and provisioned objects shared", () => {
    const out = scopeText(
      "SELECT * FROM AIHOL.ANALYTICS.MART_X JOIN AIHOL.RAW_DATA.PAYMENTS USING (ID); " +
        "EXECUTE DBT PROJECT AIHOL.ANALYTICS.AIHOL_DBT ARGS = 'build'; SELECT * FROM AIHOL.SPARK_LAB.PAYMENT_STATUS_UPDATES; " +
        "LIST @AIHOL.ML.JOB_STAGE; SELECT * FROM AIHOL.ML.RB_CHURN_FEATURES; SELECT * FROM AIHOL.MLX.T",
      ns,
    )
    expect(out).toContain(`${ns.db}.ANALYTICS.MART_X`)
    expect(out).toContain("AIHOL.RAW_DATA.PAYMENTS")
    // each attendee runs their own copy of the dbt project, building into their own database
    expect(out).toContain(`${ns.db}.ANALYTICS.AIHOL_DBT ARGS = 'build --vars "{lab_db: ${ns.db}, lab_role: ${ns.role}}"'`)
    expect(out).toContain("AIHOL.SPARK_LAB.PAYMENT_STATUS_UPDATES")
    expect(out).toContain("@AIHOL.ML.JOB_STAGE")
    expect(out).toContain(`${ns.db}.ML.RB_CHURN_FEATURES`)
    expect(out).toContain("AIHOL.MLX.T")
  })

  it("points INFORMATION_SCHEMA lookups on a build schema at the attendee's database", () => {
    const out = scopeText("SELECT COUNT(*) FROM AIHOL.INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'ANALYTICS' AND TABLE_NAME = 'X'", ns)
    expect(out).toContain(`${ns.db}.INFORMATION_SCHEMA.TABLES`)
    const raw = scopeText("SELECT COUNT(*) FROM AIHOL.INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'RAW_DATA'", ns)
    expect(raw).toContain("AIHOL.INFORMATION_SCHEMA.TABLES")
  })

  it("suffixes CoWork agents but not the provisioned one", () => {
    const out = scopeText("SHOW AGENTS LIKE 'CORPORATE_PAYMENTS_360' IN SCHEMA SNOWFLAKE_INTELLIGENCE.AGENTS; AIHOL_OPS_COWORK", ns)
    expect(out).toContain(`'CORPORATE_PAYMENTS_360${ns.suffix}'`)
    expect(out).toContain("AIHOL_OPS_COWORK")
    expect(scopeText(out, ns)).toBe(out) // idempotent
  })

  it("rewrites every check that names a build schema, and nothing else in AIHOL", () => {
    for (const c of all) {
      const out = scopeText(c.sql, ns)
      expect(out, c.id).not.toMatch(/\bAIHOL\.(ANALYTICS|AGENTS|APPS|GOVERNANCE|ML|REALTIME|SEARCH_LAB)\.(?!JOB_STAGE|PG_ADMIN_SECRET|HOL_PG_INGRESS_RULE|[A-Z_]*NETWORK_RULE|HOL_NOTEBOOK_EGRESS_RULE)/)
      expect(out, c.id).not.toMatch(/IN SCHEMA AIHOL\.(ANALYTICS|AGENTS|APPS|GOVERNANCE|ML|REALTIME|SEARCH_LAB)\b/)
    }
  })

  it("scopes nested content", () => {
    const m = { code: "DA2", steps: [{ prompt: "Build AIHOL.ANALYTICS.SV_CLIENT_360" }], minutes: 30 }
    expect(scopeDeep(m, ns).steps[0].prompt).toBe(`Build ${ns.db}.ANALYTICS.SV_CLIENT_360`)
    expect(scopeDeep(m, ns).minutes).toBe(30)
  })

  it("gives each attendee their own restricted role, and leaves standalone alone", () => {
    const sql = "GRANT SELECT ON TABLE ACCOUNT_REGISTER TO ROLE AIHOL_RESTRICTED; USE ROLE AIHOL_RESTRICTED;"
    expect(scopeText(sql, ns)).toBe(`GRANT SELECT ON TABLE ACCOUNT_REGISTER TO ROLE ${ns.role.replace("AIHOL_U_", "AIHOL_R_")}; USE ROLE ${ns.role.replace("AIHOL_U_", "AIHOL_R_")};`)
    expect(scopeText(sql, SHARED_NAMESPACE)).toBe(sql)
  })

  it("fills catch-up templates in standalone content too", () => {
    expect(scopeDeep({ sql: "USE SCHEMA {{ LAB_DB }}.ML;" }, SHARED_NAMESPACE).sql).toBe("USE SCHEMA AIHOL.ML;")
  })

  it("names the attendee's own notebook pool, and leaves the first pool's text as the screenshots show", () => {
    const step = "| **Compute pool** | **AIHOL_NOTEBOOK_POOL** (change it from AIHOL_APP_POOL) |\nAIHOL_NOTEBOOK_POOL, 1 hour; AIHOL_NOTEBOOK_POOL_SIZE"
    expect(scopeText(step, ns)).toBe(step)
    expect(scopeText(step, { ...ns, notebookPool: "AIHOL_NOTEBOOK_POOL" })).toBe(step)
    expect(scopeText(step, { ...ns, notebookPool: "AIHOL_NOTEBOOK_POOL_2" })).toBe(
      "| **Compute pool** | **AIHOL_NOTEBOOK_POOL_2** (change it from AIHOL_APP_POOL) |\nAIHOL_NOTEBOOK_POOL_2, 1 hour; AIHOL_NOTEBOOK_POOL_SIZE",
    )
    const twice = scopeText(scopeText(step, { ...ns, notebookPool: "AIHOL_NOTEBOOK_POOL_2" }), { ...ns, notebookPool: "AIHOL_NOTEBOOK_POOL_2" })
    expect(twice).toContain("**AIHOL_NOTEBOOK_POOL_2**") // idempotent
  })
})
