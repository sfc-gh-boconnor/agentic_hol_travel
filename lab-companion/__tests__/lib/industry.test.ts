import { describe, expect, it } from "vitest"
import { MODULE_CODE, cleanModule, cleanPlatform } from "@/lib/live-content"
import { invalidReason } from "@/lib/use-cases"
import type { Industry } from "@/lib/content"

const industry = (id: string, business: string[]): Industry => ({
  id, title: id, summary: "", accent: "", codePrefix: "", business, tracks: {},
  architecture: { lanes: [], governance: { name: "", icon: "ShieldCheck", detail: "", modules: [] }, intro: "", points: [] },
  platform: cleanPlatform(null), demo: null, pathways: {}, useCases: [],
  ui: { appTitle: id, eyebrow: id, welcome: { headline: "", intro: [], demoLabel: "" }, benefits: [], productCards: { intro: "", cards: [] }, howItWorks: [], noteLabel: "", pathwayIntro: "",
    features: { dataMap: true, architecture: true, executiveDemo: false, regulations: false }, dataMap: { products: [], joinKeys: [] } },
})
const step = { title: "Do it", body: "", where: "", prompt: "p", sql: "", expect: "", checkId: "", pasteInto: "" }
const mod = (code: string, extra: Record<string, unknown> = {}) => ({ code, title: "T", steps: [step], ...extra })

describe("industry packs", () => {
  it("module codes may carry an industry prefix", () => {
    for (const ok of ["DA1", "C0", "RT-DA1", "PS-AI2", "XX-C0"]) expect(MODULE_CODE.test(ok), ok).toBe(true)
    for (const bad of ["rt-da1", "RT-", "-DA1", "RT-DA-1", "RT DA1", "RT-DA1;DROP"]) expect(MODULE_CODE.test(bad), bad).toBe(false)
  })

  it("keeps the module's industry, and treats old content as banking", () => {
    expect(cleanModule(mod("RT-DA1", { industry: "rt" }), new Set())?.industry).toBe("rt")
    expect(cleanModule(mod("DA1"), new Set())?.industry).toBe("fs")
    expect(cleanModule(mod("DA1", { industry: "Bad Id" }), new Set())?.industry).toBe("fs")
  })

  it("checks a use case against its own industry's business lines", () => {
    const inds = [industry("fs", ["Retail", "Corporate", "Every business"]), industry("rt", ["Stores", "Online", "Every business"])]
    const codes = new Set(["RT-DA1"])
    const base = { id: "rt-x", title: "t", question: "q", outcome: "o", addedOn: "2026-12-07", roles: ["Analyst"], steps: [{ code: "RT-DA1", why: "w" }] }
    expect(invalidReason({ ...base, industry: "rt", business: "Stores" }, codes, inds)).toBeNull()
    expect(invalidReason({ ...base, industry: "rt", business: "Corporate" }, codes, inds)).toMatch(/unknown business/)
    expect(invalidReason({ ...base, industry: "zz", business: "Stores" }, codes, inds)).toMatch(/unknown industry/)
    // demo stops only exist for banking so far
    expect(invalidReason({ ...base, industry: "rt", business: "Stores", demo: { tour: "retail", stop: "profit" } }, codes, inds)).toMatch(/unknown demo stop/)
  })
})
