import { describe, expect, it } from "vitest"
import { readdirSync, readFileSync, statSync } from "node:fs"
import { join, relative } from "node:path"

// The app holds no industry text: titles, welcome copy, cards and data maps come from each pack's
// industry.json ("ui"), stored in Snowflake. This fails when banking wording creeps back into the
// shared app code. The banking-only executive demo and regulation map are allowed to say "bank".
const ROOT = join(__dirname, "..")
const ALLOWED = [
  /^components\/demo\//, /^app\/demo\//, /^app\/api\/demo\//, /^lib\/demo/, /^lib\/regulations\.ts$/,
  /^lib\/checks\.ts$/, /^lib\/lab-scope\.ts$/, /^lib\/content\.generated/, /^lib\/use-cases\.json$/,
  /^components\/lab\/platform-diagram\.tsx$/, /^components\/lab\/data-refresh\.tsx$/,
  /^components\/lab\/explainers\.tsx$/,   // banking module explainers: move into the packs' READMEs
  /^lib\/live-content\.ts$/, /^lib\/use-cases\.ts$/,   // fallbacks for content loaded before industries
]
const WORDS = /\b(banks?|banking|barclays|payments HOL|relationship manager|RMs?)\b/i

function files(dir: string): string[] {
  return readdirSync(dir).flatMap((f) => {
    const p = join(dir, f)
    if (f === "node_modules" || f === ".next" || f.startsWith(".")) return []
    return statSync(p).isDirectory() ? files(p) : /\.(ts|tsx)$/.test(f) ? [p] : []
  })
}

describe("no hard-coded industry text", () => {
  it("keeps banking wording out of the shared app code", () => {
    const hits: string[] = []
    for (const dir of ["app", "components", "lib"]) {
      for (const f of files(join(ROOT, dir))) {
        const rel = relative(ROOT, f)
        if (ALLOWED.some((a) => a.test(rel))) continue
        readFileSync(f, "utf8").split("\n").forEach((line, i) => {
          if (/^\s*(\/\/|\/\*|\*)/.test(line)) return
          if (WORDS.test(line)) hits.push(`${rel}:${i + 1}: ${line.trim().slice(0, 110)}`)
        })
      }
    }
    expect(hits).toEqual([])
  })
})
