import { describe, expect, it } from "vitest"
import content from "../../../content/lab-content.json"
import { invalidReason } from "@/lib/use-cases"
import type { Industry } from "@/lib/content"

const c = content as any
const industries = c.industries as Industry[]
const codes = new Set<string>(c.modules.map((m: any) => m.code))

describe("use case pages for every industry", () => {
  for (const ind of industries) {
    it(`${ind.id}: has a use case the page can render`, () => {
      const mine = c.useCases.filter((u: any) => (u.industry ?? "fs") === ind.id)
      expect(mine.length).toBeGreaterThan(0)
      for (const u of mine) {
        expect(invalidReason(u, codes, industries), u.id).toBeNull()
        // the page only offers the demo when the industry has one
        if (u.demo) expect(ind.ui.features.executiveDemo, u.id).toBe(true)
        // every step resolves to a module of the same industry
        for (const s of u.steps) expect(c.modules.find((m: any) => m.code === s.code)?.industry, s.code).toBe(ind.id)
      }
    })

    it(`${ind.id}: pathway card text comes from the pack`, () => {
      expect(ind.ui.pathwayIntro).toBeTruthy()
      if (ind.id !== "fs") expect(ind.ui.pathwayIntro).toContain(`${ind.codePrefix}C0`)
    })

    it(`${ind.id}: every persona's use cases use that industry's persona names`, () => {
      const personas = Object.keys(ind.pathways)
      const roles = c.useCases.filter((u: any) => (u.industry ?? "fs") === ind.id).flatMap((u: any) => u.roles)
      expect(personas.some((p) => roles.includes(p)), ind.id).toBe(true)
    })
  }
})
