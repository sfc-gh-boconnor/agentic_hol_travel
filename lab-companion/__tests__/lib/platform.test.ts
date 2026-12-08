import { describe, expect, it } from "vitest"
import content from "../../../content/lab-content.json"
import { cleanPlatform } from "@/lib/live-content"

const c = content as any

describe("Architecture tab", () => {
  it("every industry shares the same overview layers", () => {
    const ids = c.industries.map((i: any) => cleanPlatform(i.platform).overview.layers.map((l: any) => l.id).join())
    expect(new Set(ids).size).toBe(1)
    expect(ids[0]).toBe("experience,intelligence,compute,storage")
  })

  for (const ind of c.industries) {
    it(`${ind.id}: draws its own platform, with chips for its own modules`, () => {
      const p = cleanPlatform(ind.platform)
      expect(p.sources.length, "sources").toBeGreaterThan(0)
      expect(p.governance.length, "governance").toBeGreaterThan(0)
      for (const l of Object.values(p.layers)) expect(l.length).toBeGreaterThan(0)
      const mine = new Set(c.modules.filter((m: any) => m.industry === ind.id).map((m: any) => m.code))
      const all = [...p.users, ...p.sources, ...Object.values(p.layers).flat(), ...p.governance, ...p.ecosystem]
      for (const b of all) for (const code of b.modules) expect(mine.has(code), `${b.name} ${code}`).toBe(true)
    })
  }

  it("old content without a platform draws nothing rather than failing", () => {
    const p = cleanPlatform(undefined)
    expect(p.sources).toEqual([])
    expect(p.overview.layers).toHaveLength(4)
  })
})
