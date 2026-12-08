import { readFileSync } from "node:fs"
import { join } from "node:path"
import { describe, expect, it } from "vitest"
import type { Module } from "@/lib/content"
import { cleanModule } from "@/lib/live-content"
import { CHECKS as FS_CHECKS } from "@/lib/checks"

// The bundle sync-content writes (content/lab-content.json at the repo root): the app doesn't ship it
const content = JSON.parse(readFileSync(join(__dirname, "../../../content/lab-content.json"), "utf8"))
const MODULES = content.modules as Module[]
// every pack's checks, keyed by module code (banking's lib/checks.ts plus each industries/<id>/checks.ts)
const CHECKS = content.checks as Record<string, { id: string }[]>

describe("lab content", () => {
  it("every step's Check refers to a real check for its module", () => {
    for (const m of MODULES) {
      const ids = (CHECKS[m.code] ?? []).map((c) => c.id)
      for (const s of m.steps) if (s.checkId) expect(ids, `${m.code}: ${s.title}`).toContain(s.checkId)
    }
  })

  it("every module is led by Cortex Code prompts", () => {
    for (const m of MODULES) expect(m.steps.filter((s) => s.prompt).length, m.code).toBeGreaterThan(0)
  })

  it("the bundle carries the checks the app runs", () => {
    // lib/checks.ts is banking's (fs) checks; other packs bring their own industries/<id>/checks.ts
    const fsCodes = new Set(MODULES.filter((m) => (m.industry ?? "fs") === "fs").map((m) => m.code))
    const fsChecks = Object.fromEntries(Object.entries(content.checks).filter(([code]) => fsCodes.has(code)))
    expect(fsChecks).toEqual(JSON.parse(JSON.stringify(FS_CHECKS)))
  })

  it("cleanModule keeps a module intact and drops unknown checks", () => {
    const m = MODULES.find((x) => x.code === "APP2")!
    const clean = cleanModule(m, new Set())
    expect(clean?.steps.length).toBe(m.steps.length)
    expect(clean?.steps.every((s) => s.checkId === "")).toBe(true)
  })
})
