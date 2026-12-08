// Bundles every industry pack (industries/<id>/industry.json) into content/lab-content.json:
// modules and steps, catch-up scripts and their Fast-forward details, Check my work checks,
// pathways, use cases and the architecture, per industry. Run after editing any pack:
//   npm run sync-content
// The Lab Companion doesn't bundle it: setup/16_content.sql loads it (and the clips in
// media/clips/) into AIHOL.CONTENT, and the app reads it from there.

import { readFileSync, readdirSync, writeFileSync, existsSync, mkdirSync } from "node:fs"
import { join, relative, dirname } from "node:path"
import { fileURLToPath, pathToFileURL } from "node:url"
import { spawnSync } from "node:child_process"
import { demoProblems } from "../lib/demo-format.mjs"

const APP = dirname(dirname(fileURLToPath(import.meta.url)))
const ROOT = dirname(APP)
const MEDIA = join(ROOT, "media/clips")

const EXPLAINER_IDS = new Set(
  [...readFileSync(join(APP, "components/lab/explainers.tsx"), "utf8").matchAll(/^  "([\w-]+)": \w+,$/gm)].map((m) => m[1]),
)

// Module order and personas come from each pack's industry.json ("tracks")

// "## Steps" holds one "### Title" block per step. Inside a block:
//   Paste: <where the prompt goes, if not the Cortex Code sidebar>
//   Where: <where in Snowsight to work>     Expect: <what you should see>
//   Check: <check id from lib/checks.ts>    ```prompt ...``` (paste into Cortex Code)
//   ```sql ...``` (a small snippet to run)  any other lines are the step's text.
function parseSteps(lines) {
  const steps = []
  let s = null
  let fence = null
  for (const l of lines) {
    if (fence) {
      if (/^```\s*$/.test(l)) {
        // one prompt and one SQL block per step: a second would silently replace the first
        if (s[fence.kind]) throw new Error(`Step "${s.title}" has more than one ${fence.kind} block: split it into two steps`)
        s[fence.kind] = fence.buf.join("\n").trim(); fence = null
      }
      else fence.buf.push(l)
      continue
    }
    const h = l.match(/^### (.*)$/)
    if (h) { s = { title: h[1].trim(), body: "", where: "", prompt: "", sql: "", expect: "", checkId: "", pasteInto: "" }; steps.push(s); continue }
    if (!s) continue
    const f = l.match(/^```(prompt|sql)\s*$/)
    if (f) { fence = { kind: f[1], buf: [] }; continue }
    // "Media: file.mp4 | caption" attaches a short clip (or a .png/.jpg/.webp image, such as a
    // diagram) from media/clips to the step
    const media = l.match(/^Media: ([\w.-]+\.(?:mp4|png|jpe?g|webp|gif|html))\s*(?:\|\s*(.*))?$/)
    if (media) {
      // clips are published separately (no media in this repo): count the missing ones, keep the name
      if (!existsSync(join(MEDIA, media[1]))) missingMedia++
      s.media = media[1]; s.mediaCaption = (media[2] ?? "").trim(); continue
    }
    // "Explainer: id" embeds an interactive explainer from components/lab/explainers.tsx (one or more per step)
    const explainer = l.match(/^Explainer: ([\w-]+)\s*$/)
    if (explainer) {
      if (!EXPLAINER_IDS.has(explainer[1])) throw new Error(`Unknown explainer "${explainer[1]}" in step "${s.title}"`)
      s.explainers = [...(s.explainers ?? []), explainer[1]]; continue
    }
    const kv = l.match(/^(Where|Expect|Check|Paste): (.*)$/)
    if (kv) { s[{ Where: "where", Expect: "expect", Check: "checkId", Paste: "pasteInto" }[kv[1]]] = kv[2].trim(); continue }
    // Every line keeps its own line: a plain line is its own paragraph, and list items
    // ("- ", "1. ") and table rows ("| ") are rendered as lists and tables
    if (l.trim()) s.body = s.body ? `${s.body}\n${l.trim()}` : l.trim()
  }
  if (fence) throw new Error(`Unclosed code fence in step "${s.title}"`)
  return steps
}

function parseReadme(md) {
  const lines = md.split("\n")
  // "# CODE: Title"; pack codes may carry a prefix such as RT-DA1
  const head = lines[0].match(/^# ([A-Za-z0-9]+(?:-[A-Za-z0-9]+)?): (.*)$/)
  if (!head) throw new Error(`README must start with "# CODE: Title", got: ${lines[0]}`)
  const [, code, title] = head
  const meta = {}
  for (const l of lines) {
    const m = l.match(/^\| \*\*(.+?)\*\* \| (.*) \|$/)
    if (m) meta[m[1].toLowerCase()] = m[2]
  }
  const sections = {}
  let current = null
  for (const l of lines.slice(1)) {
    const h = l.match(/^## (.*)$/)
    if (h) { current = h[1]; sections[current] = []; continue }
    if (current) sections[current].push(l)
  }
  const list = (name) => (sections[name] ?? [])
    .filter((l) => /^(- |\d+\. )/.test(l))
    .map((l) => l.replace(/^(- |\d+\. )/, "").replace(/^\*"(.*)"\*$/, "$1"))
  const text = (name) => (sections[name] ?? []).filter((l) => l.trim()).join(" ").replace(/^> /, "")
  return {
    code, title,
    persona: meta.persona ?? "",
    minutes: Number((meta.time ?? "").replace(/\D/g, "")) || null,
    prerequisites: meta.prerequisites ?? "",
    // "| **Optional** | why |" marks a module attendees can skip (e.g. a feature not yet approved)
    optional: meta.optional ?? "",
    question: text("Business question"),
    build: list("What you'll build"),
    steps: parseSteps(sections.Steps ?? []),
    check: text("Check your work"),
    note: text(Object.keys(sections).find((k) => k.startsWith("In your ")) ?? "In your organisation"),
  }
}

// ---- Industry packs (industries/<id>/industry.json) -------------------------------------------
// Each pack lists where its content lives. Default paths are inside the pack folder; a pack can
// override them in "paths" (relative to the repo root), which is how banking (fs) still points at
// the original core/, vignettes/ and setup/catchup/ folders.
const INDUSTRIES = join(ROOT, "industries")
const DEFAULTS = {
  core: [["core/C0_README.md", "core/C0_tour.sql"], ["core/C1_README.md", "core/C1_first_query.sql"]],
  talkingPoints: "core/C2_data_product_tour.md",
  architecture: "core/architecture.json",
  platform: "core/platform.json",
  demo: "demo/demo.json",
  pathways: "core/pathways.json",
  vignettes: "modules",
  catchups: "catchup",
  useCases: "use-cases.json",
  checks: "checks.ts",
}
const problems = []
let missingMedia = 0

// The shared platform overview, the same for every industry
const OVERVIEW = JSON.parse(readFileSync(join(ROOT, "core/platform.json"), "utf8"))
const LAYER_IDS = ["experience", "intelligence", "compute", "storage"]
if (OVERVIEW.layers.map((l) => l.id).join() !== LAYER_IDS.join()) problems.push(`core/platform.json: layers must be ${LAYER_IDS.join(", ")}`)
const emptyPlatform = () => ({ users: [], sources: [], layers: Object.fromEntries(LAYER_IDS.map((l) => [l, []])), governance: [], ecosystem: [] })


// What the app says about an industry (home page, header, data map, nav): industry.json "ui", with
// defaults built from the pack where it is silent. The app holds no industry text of its own.
function buildUi(meta, id, prefix, pathways) {
  const ui = meta.ui ?? {}
  const where = `industries/${id}/industry.json ui`
  const need = (v, what) => { if (!v) problems.push(`${where}: needs ${what}`); return v }
  const welcome = ui.welcome ?? {}
  need(welcome.headline, "welcome.headline"); need(welcome.intro?.length, "welcome.intro")
  need(ui.benefits?.length, "benefits")
  const cards = ui.productCards?.cards ?? Object.entries(pathways).map(([persona, p]) => ({
    name: persona, modules: p.modules.filter((m) => !m.endsWith("C0")).join(", ") || p.modules.join(", "),
    label: "What you'll do:", text: p.blurb,
  }))
  const bySchema = new Map()
  for (const d of meta.dataProducts ?? []) {
    if (!bySchema.has(d.schema)) bySchema.set(d.schema, [])
    bySchema.get(d.schema).push({ name: d.table, grain: d.grain, rows: d.rows })
  }
  const derivedProducts = [...bySchema].map(([schema, tables]) => ({
    id: schema.toLowerCase(), name: schema.split("_").map((w) => w[0] + w.slice(1).toLowerCase()).join(" "),
    business: (meta.business ?? []).at(-1) ?? "", schema: `AIHOL.${schema}`,
    summary: `${tables.length} tables generated in your account at install. All synthetic.`,
    tables, modules: [`${prefix}C0`], alsoWorksFor: "",
  }))
  return {
    appTitle: ui.appTitle ?? `${meta.title} Lab Companion`,
    eyebrow: ui.eyebrow ?? `Hands-on lab \u00b7 ${meta.title}`,
    welcome: { headline: welcome.headline ?? "", intro: welcome.intro ?? [], demoLabel: welcome.demoLabel ?? "" },
    benefits: ui.benefits ?? [],
    productCards: { intro: ui.productCards?.intro ?? "Every pattern carries over to the others, and to your own.", cards },
    howItWorks: ui.howItWorks ?? [
      `Start with ${prefix}C0 to tour the data.`,
      "Pick the pathway that matches your role. Each module stands alone.",
      "Paste the prompts, then press Check my work to confirm it worked.",
    ],
    noteLabel: ui.noteLabel ?? "In your organisation",
    pathwayIntro: ui.pathwayIntro ?? `Start with ${prefix}C0, then follow your pathway.`,
    features: { dataMap: true, architecture: true, executiveDemo: false, regulations: false, ...(ui.features ?? {}) },
    dataMap: { products: ui.dataMap?.products ?? derivedProducts, joinKeys: ui.dataMap?.joinKeys ?? [] },
  }
}

function loadPack(id) {
  const dir = join(INDUSTRIES, id)
  const meta = JSON.parse(readFileSync(join(dir, "industry.json"), "utf8"))
  if (meta.id !== id) throw new Error(`industries/${id}/industry.json: id must be "${id}"`)
  for (const k of ["title", "summary", "tracks"]) if (!meta[k]) throw new Error(`industries/${id}/industry.json: needs ${k}`)
  const own = meta.paths ?? {}
  // pack-relative by default, repo-relative when the pack overrides the path
  const at = (key, p) => (key in own ? join(ROOT, p) : join(dir, p))
  const path = (key) => at(key, own[key] ?? DEFAULTS[key])
  const rel = (abs) => relative(ROOT, abs)
  const prefix = meta.codePrefix ?? ""
  const order = Object.keys(meta.tracks)

  const mods = []
  for (const [readme, sqlPath] of own.core ?? DEFAULTS.core) {
    const r = at("core", readme), q = at("core", sqlPath)
    if (!existsSync(r)) continue   // a pack may start without its tour
    mods.push({ ...parseReadme(readFileSync(r, "utf8")), kind: "core", industry: id,
      sqlPath: rel(q), sql: existsSync(q) ? readFileSync(q, "utf8") : "" })
  }
  const vdir = path("vignettes")
  const family = (d) => d.replace(prefix.toLowerCase(), "").match(/^[a-z]+/)?.[0] ?? ""
  const vdirs = existsSync(vdir) ? readdirSync(vdir).filter((d) => existsSync(join(vdir, d, "README.md"))) : []
  vdirs.sort((a, b) => order.indexOf(family(a)) - order.indexOf(family(b)) || a.localeCompare(b))
  for (const d of vdirs) {
    const vd = join(vdir, d)
    const sqlFile = readdirSync(vd).find((f) => f.endsWith(".sql"))
    const m = parseReadme(readFileSync(join(vd, "README.md"), "utf8"))
    if (prefix && !m.code.startsWith(prefix.replace(/-$/, "_")) && !m.code.startsWith(prefix.replace(/-$/, ""))) {
      problems.push(`${rel(vd)}: module code ${m.code} must start with the pack prefix ${prefix}`)
    }
    mods.push({ ...m, kind: "vignette", industry: id, track: meta.tracks[family(d)] ?? "",
      sqlPath: sqlFile ? rel(join(vd, sqlFile)) : "", sql: sqlFile ? readFileSync(join(vd, sqlFile), "utf8") : "" })
  }

  const cdir = path("catchups")
  const cus = existsSync(cdir) ? readdirSync(cdir).filter((f) => f.endsWith(".sql")).sort().map((f) => ({
    name: f.replace(".sql", "").replaceAll("_", " "), industry: id,
    sqlPath: rel(join(cdir, f)), sql: readFileSync(join(cdir, f), "utf8"),
  })) : []
  const cmetaPath = join(cdir, "catchups.json")
  const cmeta = existsSync(cmetaPath) ? JSON.parse(readFileSync(cmetaPath, "utf8")) : {}
  for (const c of cus) Object.assign(c, { id: c.sqlPath.split("/").pop().replace(".sql", "") }, cmeta[c.sqlPath.split("/").pop().replace(".sql", "")] ?? {})
  for (const n of Object.keys(cmeta)) if (!cus.some((c) => c.id === n)) problems.push(`${rel(cmetaPath)}: no script ${n}.sql`)

  // Architecture: lanes from architecture.json, talking points from the C2 page
  const archPath = path("architecture"), c2Path = path("talkingPoints")
  let architecture = { lanes: [], governance: { name: "", icon: "ShieldCheck", detail: "", modules: [] }, intro: "", points: [] }
  if (existsSync(archPath)) {
    const arch = JSON.parse(readFileSync(archPath, "utf8"))
    const c2 = existsSync(c2Path) ? readFileSync(c2Path, "utf8") : ""
    const pointsBlock = c2.split(/^## Talking points\s*$/m)[1]?.split(/^## /m)[0] ?? ""
    architecture = {
      lanes: arch.lanes, governance: arch.governance,
      intro: (c2.split("\n").find((l, i) => i > 0 && l.trim() && !l.startsWith("#") && !l.startsWith("!")) ?? "").trim(),
      points: [...pointsBlock.matchAll(/^\d+\. \*\*(.+?)\.?\*\* (.+)$/gm)].map((m) => ({ title: m[1], body: m[2].trim() })),
    }
    if (!architecture.points.length) problems.push(`${rel(c2Path)}: no talking points under ## Talking points`)
  }

  // Check my work: each pack's checks.ts stays the authoring source (TypeScript helpers), evaluated here
  let checks = {}, prereqs = {}
  const checksPath = path("checks")
  if (existsSync(checksPath)) {
    const ev = spawnSync(process.execPath, ["--experimental-strip-types", "--no-warnings", "--input-type=module", "-e",
      `const m = await import(${JSON.stringify(pathToFileURL(checksPath).href)}); process.stdout.write(JSON.stringify({ checks: m.CHECKS ?? {}, prereqs: m.PREREQS ?? {} }))`,
    ], { encoding: "utf8", maxBuffer: 16 * 1024 * 1024 })
    if (ev.status !== 0) throw new Error(`${rel(checksPath)} could not be read: ${ev.stderr}`)
    ;({ checks, prereqs } = JSON.parse(ev.stdout))
  }

  // Platform diagram: this industry's users, sources, layers, governance and ecosystem; the shared
  // overview (core/platform.json in the engine) rides along so the app needs no extra document
  const platform = { overview: OVERVIEW, ...emptyPlatform(), ...(existsSync(path("platform")) ? JSON.parse(readFileSync(path("platform"), "utf8")) : {}) }
  if (!existsSync(path("platform"))) problems.push(`${rel(path("platform"))}: missing (the Architecture tab draws it)`)
  const ownCodes = new Set(mods.map((m) => m.code))
  const platformItems = [...platform.users, ...platform.sources, ...Object.values(platform.layers).flat(), ...platform.governance, ...platform.ecosystem]
  for (const b of platformItems) {
    if (!b?.name) problems.push(`${rel(path("platform"))}: an item has no name`)
    for (const c of b?.modules ?? []) if (!ownCodes.has(c)) problems.push(`${rel(path("platform"))}: ${b.name} names unknown module ${c}`)
  }

  // Executive demo: banking keeps its bespoke tour; any other pack with demo/demo.json gets the
  // generic one, and the demo feature turns on with it
  let demo = null
  if (id !== "fs" && existsSync(path("demo"))) {
    demo = JSON.parse(readFileSync(path("demo"), "utf8"))
    for (const p of demoProblems(demo, id, ownCodes)) problems.push(`${rel(path("demo"))}: ${p}`)
  }

  const readJson = (key, empty) => (existsSync(path(key)) ? JSON.parse(readFileSync(path(key), "utf8")) : empty)
  const pathways = readJson("pathways", {})
  const useCases = readJson("useCases", []).map((u) => ({ ...u, industry: id }))
  const industry = {
    id, title: meta.title, summary: meta.summary, business: meta.business ?? [], accent: meta.accent ?? "",
    codePrefix: prefix, tracks: meta.tracks, install: meta.install ?? {},
    architecture, platform, pathways, useCases: useCases.map((u) => u.id),
    ui: (() => { const ui = buildUi(meta, id, prefix, pathways); if (demo) ui.features.executiveDemo = true; return ui })(),
    demo,
  }
  return { industry, mods, cus, checks, prereqs, pathways, useCases }
}

const packIds = existsSync(INDUSTRIES)
  ? readdirSync(INDUSTRIES).filter((d) => existsSync(join(INDUSTRIES, d, "industry.json"))).sort((a, b) => (a === "fs" ? -1 : b === "fs" ? 1 : a.localeCompare(b)))
  : []
if (!packIds.length) throw new Error("No industry packs found (industries/<id>/industry.json)")

const industries = [], modules = [], catchups = [], useCases = []
const checks = {}, prereqs = {}
for (const id of packIds) {
  const p = loadPack(id)
  industries.push(p.industry)
  modules.push(...p.mods); catchups.push(...p.cus); useCases.push(...p.useCases)
  for (const [k, v] of Object.entries(p.checks)) { if (checks[k]) problems.push(`checks: module ${k} defined by two packs`); checks[k] = v }
  for (const [k, v] of Object.entries(p.prereqs)) { if (prereqs[k]) problems.push(`prereqs: module ${k} defined by two packs`); prereqs[k] = v }
  for (const [persona, v] of Object.entries(p.pathways)) for (const c of v.modules) if (!p.mods.some((m) => m.code === c)) problems.push(`${id} pathway ${persona}: unknown module ${c}`)
}

// Everything that names a module, check or catch-up must name a real one: the app can't show anything else
const codes = new Set()
for (const m of modules) { if (codes.has(m.code)) problems.push(`module code ${m.code} is used twice`); codes.add(m.code) }
const ids = new Set()
for (const [code, list] of [...Object.entries(checks), ...Object.entries(prereqs)]) {
  if (!codes.has(code)) problems.push(`checks: unknown module ${code}`)
  for (const c of list) {
    if (!c.id || !c.label || !c.sql || !c.hint) problems.push(`checks ${code}: ${c.id ?? "?"} needs id, label, sql and hint`)
    // quoted text can hold anything; outside it, one statement that only reads
    const bare = c.sql.replace(/'(?:[^']|'')*'/g, "''").replace(/\$\$[\s\S]*?\$\$/g, "''")
    if (!/^\s*(SELECT|WITH|SHOW|DESCRIBE|DESC)\b/i.test(bare) || /;\s*\S/.test(bare)) problems.push(`checks ${code}: ${c.id} must be one read-only statement`)
  }
}
for (const list of Object.values(checks)) for (const c of list) ids.add(c.id)
for (const m of modules) for (const s of m.steps) if (s.checkId && !ids.has(s.checkId)) problems.push(`${m.code} step "${s.title}": unknown Check: ${s.checkId}`)
const cuIds = new Set()
for (const c of catchups) { if (cuIds.has(c.id)) problems.push(`catch-up ${c.id} is defined by two packs`); cuIds.add(c.id) }
for (const c of catchups) for (const m of c.modules ?? []) if (!codes.has(m)) problems.push(`catch-up ${c.id}: unknown module ${m}`)
for (const u of useCases) for (const s of u.steps ?? []) if (!codes.has(s.code)) problems.push(`use case ${u.id}: unknown module ${s.code}`)
// a use case outside banking may end on a stop of its own industry's demo
for (const u of useCases) if (u.industry !== "fs" && u.demo) {
  const ind = industries.find((i) => i.id === u.industry)
  if (!ind?.demo?.stops?.some((s) => s.id === u.demo.stop)) problems.push(`use case ${u.id}: no stop ${u.demo.stop} in the ${u.industry} demo`)
}
if (problems.length) throw new Error(`Content problems:\n  ${problems.join("\n  ")}`)
// --check: validate every pack and write nothing (tools/validate_pack.py, CI)
if (process.argv.includes("--check")) {
  console.log(`Content OK: ${industries.length} industries, ${modules.length} modules`)
  process.exit(0)
}

// The first pack (banking) also fills the old top-level fields, so screens that don't yet pick an
// industry keep working
const first = industries[0]
const fsPathways = first.pathways
mkdirSync(join(ROOT, "content"), { recursive: true })
const out = join(ROOT, "content/lab-content.json")
writeFileSync(out, JSON.stringify({
  industries, modules, catchups, checks, prereqs, useCases,
  architecture: first.architecture, pathways: fsPathways,
}, null, 1))
const nChecks = Object.values(checks).flat().length + Object.values(prereqs).flat().length
console.log(`Wrote ${relative(ROOT, out)}: ${industries.length} industries, ${modules.length} modules, ${catchups.length} catch-ups, ${nChecks} checks, ${useCases.length} use cases`)
for (const i of industries) console.log(`  ${i.id.padEnd(4)} ${i.title}: ${modules.filter((m) => m.industry === i.id).length} modules, ${Object.keys(i.pathways).length} pathways, ${i.useCases.length} use cases`)
if (missingMedia) console.log(`  ${missingMedia} step clips aren't in media/clips (clips are published separately, not in this repo)`)
