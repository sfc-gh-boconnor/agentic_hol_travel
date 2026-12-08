import { describe, expect, it } from "vitest"
import content from "../../../content/lab-content.json"
import { demoProblems, demoSqlProblem } from "@/lib/demo-format.mjs"
import { cleanDemo } from "@/lib/live-content"

const c = content as any

describe("executive demo format", () => {
  it("allows one read of the pack's own demo schema", () => {
    expect(demoSqlProblem("SELECT A FROM AIHOL_DEMO.RT.T ORDER BY A", "rt")).toBeNull()
    expect(demoSqlProblem("WITH x AS (SELECT * FROM aihol_demo.rt.t) SELECT * FROM x;", "rt")).toBeNull()
    // a semicolon inside a string isn't a second statement
    expect(demoSqlProblem("SELECT 'a;b' AS S FROM AIHOL_DEMO.RT.T", "rt")).toBeNull()
  })

  it("rejects writes, second statements and other schemas", () => {
    expect(demoSqlProblem("DELETE FROM AIHOL_DEMO.RT.T", "rt")).toMatch(/SELECT or WITH/)
    expect(demoSqlProblem("SELECT 1 FROM AIHOL_DEMO.RT.T; DROP TABLE AIHOL_DEMO.RT.T", "rt")).toMatch(/one statement/)
    expect(demoSqlProblem("SELECT * FROM AIHOL.RETAIL_SHOP.RT_CUSTOMERS", "rt")).toMatch(/only AIHOL_DEMO.RT/)
    expect(demoSqlProblem("SELECT * FROM AIHOL_DEMO.HC.T", "rt")).toMatch(/only AIHOL_DEMO.RT/)
    expect(demoSqlProblem("SELECT SNOWFLAKE.CORTEX.COMPLETE('m', 'x') FROM AIHOL_DEMO.RT.T", "rt")).toMatch(/only AIHOL_DEMO.RT/)
    expect(demoSqlProblem("SELECT 1", "rt")).toMatch(/must read/)
    expect(demoSqlProblem("SELECT * FROM AIHOL_DEMO.RT.T /* ; */ WHERE 1 = 1 -- CALL x()", "rt")).toBeNull()
  })

  it("checks stops, views and module codes", () => {
    const stop = { id: "a", title: "A", story: ["one", "two"], outcome: "o", took: ["RT-DA1"], sql: "SELECT X FROM AIHOL_DEMO.RT.T", view: { type: "bar", x: "X", y: "Y" } }
    const demo = { title: "T", leader: { headline: "h", text: "t" }, stops: [stop] }
    expect(demoProblems(demo, "rt", new Set(["RT-DA1"]))).toEqual([])
    expect(demoProblems({ ...demo, stops: [{ ...stop, took: ["XX-1"] }] }, "rt", new Set(["RT-DA1"]))).toContain("stop a: unknown module XX-1")
    expect(demoProblems({ ...demo, stops: [{ ...stop, story: ["only one"] }] }, "rt", new Set(["RT-DA1"]))[0]).toMatch(/2 or 3 lines/)
    expect(demoProblems({ ...demo, stops: [{ ...stop, view: { type: "pie" } }] }, "rt", new Set(["RT-DA1"]))[0]).toMatch(/view.type/)
  })

  it("the app drops a stop that would write, and banking never gets a generic demo", () => {
    const raw = { title: "T", stops: [
      { id: "ok", title: "Ok", sql: "SELECT X FROM AIHOL_DEMO.RT.T", view: { type: "table" } },
      { id: "bad", title: "Bad", sql: "DROP TABLE AIHOL_DEMO.RT.T", view: { type: "table" } },
    ] }
    expect(cleanDemo(raw, "rt")?.stops.map((s) => s.id)).toEqual(["ok"])
    expect(cleanDemo(raw, "fs")).toBeNull()
  })

  it("every pack demo in the content is valid and turns the feature on", () => {
    for (const ind of c.industries.filter((i: any) => i.demo)) {
      const codes = new Set(c.modules.filter((m: any) => m.industry === ind.id).map((m: any) => m.code))
      expect(demoProblems(ind.demo, ind.id, codes), ind.id).toEqual([])
      expect(ind.ui.features.executiveDemo, ind.id).toBe(true)
      expect(cleanDemo(ind.demo, ind.id)?.stops.length).toBe(ind.demo.stops.length)
    }
  })
})
