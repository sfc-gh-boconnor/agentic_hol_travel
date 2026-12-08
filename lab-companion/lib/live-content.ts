// Server-only: everything the Lab Companion shows - modules, checks, pathways, architecture, use
// cases and Fast-forward details. Nothing is bundled into the app.
//
// Git is the master copy (content/lab-content.json, written by scripts/sync-content.mjs).
// LOAD_CONTENT (setup/16_content.sql) loads it into AIHOL.CONTENT, from the facilitator's
// Reload lab content button or the 5am refresh, so installed labs change without a redeploy.
// Sources, in order: the CONTENT tables; the account's copy of the repo (accounts set up before
// setup/16); in local dev, the file on disk. Anything this app version can't show (an explainer it
// doesn't have) is dropped, and anything malformed is skipped.
import { querySnowflake } from "@/lib/snowflake"
import type { ArchItem, Architecture, CatchUp, Check, DemoColumn, DemoFormat, DemoStop, DemoView, Industry, IndustryUi, LabContent, Module, PackDemo, Pathways, Platform, PlatformLayerId, Step, UseCase } from "@/lib/content"
import { EMPTY_ARCHITECTURE } from "@/lib/content"
import { clearMedia, warmMedia } from "@/lib/media-cache"
import { demoSqlProblem, demoViewProblem } from "@/lib/demo-format.mjs"

const CACHE_MS = 5 * 60 * 1000
const REPO = "@AIHOL_SETUP.PUBLIC.HOL_REPO/branches/main/"

export type ContentSource = "snowflake" | "repo" | "local" | "none"
type Live = LabContent & { at: number; source: ContentSource; loadedAt: string | null; media: Set<string> }
let cache: Live | null = null

const text = (v: unknown) => (typeof v === "string" ? v : "")
const parse = (v: unknown) => (typeof v === "string" ? JSON.parse(v) : v)

/** Where the browser loads a clip or image: streamed by the app from the content stage. */
export const mediaSrc = (file: string) => `/api/media/${encodeURIComponent(file)}`

/** Module codes: DA1, C0, or with an industry prefix such as RT-DA1 */
export const MODULE_CODE = /^[A-Z]+\d*$|^[A-Z0-9]+-[A-Z]+\d*$/

/** A module from the content, made safe to render; null when it isn't a module. */
export function cleanModule(raw: any, checkIds: Set<string>): Module | null {
  if (!raw || typeof raw !== "object" || !MODULE_CODE.test(text(raw.code)) || !text(raw.title)) return null
  if (!Array.isArray(raw.steps) || raw.steps.length === 0) return null
  const steps: Step[] = raw.steps.map((s: any) => {
    const step: Step = {
      title: text(s?.title), body: text(s?.body), where: text(s?.where), prompt: text(s?.prompt), sql: text(s?.sql),
      expect: text(s?.expect), checkId: checkIds.has(text(s?.checkId)) ? text(s?.checkId) : "", pasteInto: text(s?.pasteInto),
    }
    if (/^[\w.-]+\.(mp4|png|jpe?g|webp|gif|html)$/i.test(text(s?.media))) { step.media = s.media; step.mediaCaption = text(s?.mediaCaption) }
    const explainers = Array.isArray(s?.explainers) ? s.explainers.filter((e: unknown) => typeof e === "string") : []
    if (explainers.length) step.explainers = explainers
    return step
  }).filter((s: Step) => s.title)
  return {
    code: raw.code, title: raw.title, persona: text(raw.persona),
    minutes: typeof raw.minutes === "number" ? raw.minutes : null,
    prerequisites: text(raw.prerequisites), optional: text(raw.optional), question: text(raw.question),
    build: Array.isArray(raw.build) ? raw.build.filter((b: unknown) => typeof b === "string") : [],
    steps, check: text(raw.check), note: text(raw.note),
    kind: raw.kind === "core" ? "core" : "vignette", track: raw.track,
    // content loaded before industries existed is all banking
    industry: /^[a-z][a-z0-9]*$/.test(text(raw.industry)) ? raw.industry : "fs",
    sqlPath: text(raw.sqlPath), sql: text(raw.sql),
  }
}

function cleanCheck(c: any): Check | null {
  if (!c || !text(c.id) || !text(c.label) || !text(c.sql)) return null
  return { id: c.id, label: c.label, sql: c.sql, hint: text(c.hint), asCaller: c.asCaller === true, byUser: c.byUser === true }
}

function cleanChecks(raw: any): Record<string, Check[]> {
  const out: Record<string, Check[]> = {}
  for (const [code, list] of Object.entries(raw ?? {})) {
    const checks = (Array.isArray(list) ? list : []).map(cleanCheck).filter((c): c is Check => !!c)
    if (checks.length) out[code] = checks
  }
  return out
}

function cleanCatchups(raw: any): CatchUp[] {
  return (Array.isArray(raw) ? raw : []).flatMap((c: any) => {
    const id = text(c?.id) || text(c?.sqlPath).split("/").pop()!.replace(/\.sql$/, "")
    if (!/^[a-z0-9_]+$/.test(id)) return []
    return [{
      id, name: text(c.name) || id, sqlPath: text(c.sqlPath), sql: text(c.sql), label: text(c.label) || undefined,
      detail: text(c.detail) || undefined,
      modules: Array.isArray(c.modules) ? c.modules.filter((m: unknown) => typeof m === "string") : [],
      needs: Array.isArray(c.needs) ? c.needs.filter((m: unknown) => typeof m === "string") : [],
    }]
  })
}


const strings = (v: unknown): string[] => (Array.isArray(v) ? v.filter((x): x is string => typeof x === "string") : [])

/** An industry's "ui" document (industries/<id>/industry.json) made safe; gaps get neutral text, never another industry's */
function cleanUi(raw: any, title: string): IndustryUi {
  const o = raw && typeof raw === "object" ? raw : {}
  const w = o.welcome ?? {}
  const f = o.features ?? {}
  return {
    appTitle: text(o.appTitle) || `${title} Lab Companion`,
    eyebrow: text(o.eyebrow) || `Hands-on lab \u00b7 ${title}`,
    welcome: { headline: text(w.headline), intro: strings(w.intro), demoLabel: text(w.demoLabel) },
    benefits: (Array.isArray(o.benefits) ? o.benefits : []).flatMap((b: any) => text(b?.title) ? [{ icon: text(b.icon), title: b.title, text: text(b.text) }] : []),
    productCards: {
      intro: text(o.productCards?.intro),
      cards: (Array.isArray(o.productCards?.cards) ? o.productCards.cards : []).flatMap((c: any) => text(c?.name)
        ? [{ name: c.name, modules: text(c.modules), business: text(c.business) || undefined, label: text(c.label) || undefined, text: text(c.text) }] : []),
    },
    howItWorks: strings(o.howItWorks),
    noteLabel: text(o.noteLabel) || "In your organisation",
    pathwayIntro: text(o.pathwayIntro),
    features: { dataMap: f.dataMap !== false, architecture: f.architecture !== false, executiveDemo: f.executiveDemo === true, regulations: f.regulations === true },
    dataMap: {
      products: (Array.isArray(o.dataMap?.products) ? o.dataMap.products : []).flatMap((p: any) => text(p?.id) && text(p?.name) ? [{
        id: p.id, name: p.name, business: text(p.business), schema: text(p.schema), summary: text(p.summary),
        tables: (Array.isArray(p.tables) ? p.tables : []).flatMap((t: any) => text(t?.name) ? [{ name: t.name, grain: text(t.grain), rows: typeof t.rows === "number" ? t.rows : 0 }] : []),
        modules: strings(p.modules), alsoWorksFor: text(p.alsoWorksFor),
      }] : []),
      joinKeys: (Array.isArray(o.dataMap?.joinKeys) ? o.dataMap.joinKeys : []).flatMap((k: any) => text(k?.from) && text(k?.to) ? [{ from: k.from, to: k.to, why: text(k.why) }] : []),
    },
  }
}

const LAYER_IDS: PlatformLayerId[] = ["experience", "intelligence", "compute", "storage"]
const items = (v: unknown): ArchItem[] => (Array.isArray(v) ? v : []).flatMap((b: any) =>
  text(b?.name) ? [{ name: b.name, detail: text(b.detail), modules: strings(b.modules) }] : [])

/** An industry's platform diagram made safe; content loaded before it existed draws nothing */
export function cleanPlatform(raw: any): Platform {
  const o = raw && typeof raw === "object" ? raw : {}
  const ov = o.overview ?? {}
  const layers = Array.isArray(ov.layers) ? ov.layers : []
  return {
    overview: {
      title: text(ov.title), note: text(ov.note), intro: text(ov.intro),
      layers: LAYER_IDS.map((id) => {
        const l = layers.find((x: any) => x?.id === id) ?? {}
        return { id, title: text(l.title) || id[0].toUpperCase() + id.slice(1), note: text(l.note), items: items(l.items) }
      }),
      horizon: { title: text(ov.horizon?.title), note: text(ov.horizon?.note), items: items(ov.horizon?.items) },
    },
    users: items(o.users), sources: items(o.sources),
    layers: Object.fromEntries(LAYER_IDS.map((id) => [id, items(o.layers?.[id])])) as Platform["layers"],
    governance: items(o.governance), ecosystem: items(o.ecosystem),
  }
}

/** A pack's executive demo made safe: a stop whose SQL isn't one read of its own demo schema is dropped */
export function cleanDemo(raw: any, id: string): PackDemo | null {
  if (!raw || typeof raw !== "object" || id === "fs") return null
  const fmt = (v: unknown): DemoFormat => (["number", "percent", "gbp", "text"].includes(v as string) ? v : "number") as DemoFormat
  const cols = (v: unknown): DemoColumn[] => (Array.isArray(v) ? v : []).flatMap((c: any) =>
    text(c?.column) ? [{ column: c.column, label: text(c.label) || c.column, format: fmt(c.format) }] : [])
  const stops = (Array.isArray(raw.stops) ? raw.stops : []).flatMap((s: any): DemoStop[] => {
    if (!/^[a-z0-9-]+$/.test(text(s?.id)) || !text(s?.title)) return []
    const bad = demoSqlProblem(s.sql, id) ?? demoViewProblem(s.view)
    if (bad) { console.warn(new Date().toISOString(), `[demo] ${id} stop ${s.id} skipped: ${bad}`); return [] }
    const v = s.view
    const view: DemoView =
      v.type === "kpi" ? { type: "kpi", metrics: cols(v.metrics) }
      : v.type === "table" ? { type: "table", columns: cols(v.columns) }
      : v.type === "points" ? { type: "points", lat: v.lat, lon: v.lon, label: v.label, value: text(v.value) || undefined, format: fmt(v.format) }
      : v.type === "line" ? { type: "line", x: v.x, y: v.y, series: text(v.series) || undefined, label: text(v.label), format: fmt(v.format) }
      : { type: "bar", x: v.x, y: v.y, label: text(v.label), format: fmt(v.format) }
    return [{ id: s.id, title: s.title, story: strings(s.story), sql: s.sql, view, took: strings(s.took), outcome: text(s.outcome) }]
  })
  if (!stops.length) return null
  return {
    title: text(raw.title), description: text(raw.description),
    leader: { headline: text(raw.leader?.headline), text: text(raw.leader?.text) }, stops,
  }
}

function cleanIndustries(raw: any, doc: any): Industry[] {
  const list = (Array.isArray(raw) ? raw : []).flatMap((i: any): Industry[] => {
    if (!/^[a-z][a-z0-9]*$/.test(text(i?.id)) || !text(i?.title)) return []
    return [{
      id: i.id, title: i.title, summary: text(i.summary), accent: text(i.accent), codePrefix: text(i.codePrefix),
      business: Array.isArray(i.business) ? i.business.filter((b: unknown) => typeof b === "string") : [],
      tracks: i.tracks && typeof i.tracks === "object" ? i.tracks : {},
      architecture: (i.architecture?.lanes ? i.architecture : EMPTY_ARCHITECTURE) as Architecture,
      platform: cleanPlatform(i.platform),
      demo: cleanDemo(i.demo, i.id),
      pathways: (i.pathways && typeof i.pathways === "object" ? i.pathways : {}) as Pathways,
      useCases: Array.isArray(i.useCases) ? i.useCases.filter((u: unknown) => typeof u === "string") : [],
      ui: cleanUi(i.ui, i.title),
    }]
  })
  if (list.length) return list
  // content from before industries: the whole lab is banking
  return [{
    id: "fs", title: "Banking and Financial Services", summary: "", business: [], accent: "", codePrefix: "", tracks: {},
    architecture: (doc?.architecture?.lanes ? doc.architecture : EMPTY_ARCHITECTURE) as Architecture,
    platform: cleanPlatform(null),
    demo: null,
    pathways: (doc?.pathways && typeof doc.pathways === "object" ? doc.pathways : {}) as Pathways,
    useCases: (Array.isArray(doc?.useCases) ? doc.useCases : []).map((u: any) => text(u?.id)).filter(Boolean),
    ui: cleanUi(null, "Banking and Financial Services"),
  }]
}

/** One whole content document (content/lab-content.json shape) made safe for this app */
function fromDocument(doc: any): LabContent {
  const checks = cleanChecks(doc?.checks)
  const checkIds = new Set(Object.values(checks).flat().map((c) => c.id))
  const modules = (Array.isArray(doc?.modules) ? doc.modules : []).map((m: any) => cleanModule(m, checkIds)).filter((m: Module | null): m is Module => !!m)
  return {
    industries: cleanIndustries(doc?.industries, doc),
    modules, checks, prereqs: cleanChecks(doc?.prereqs), catchups: cleanCatchups(doc?.catchups),
    pathways: (doc?.pathways && typeof doc.pathways === "object" ? doc.pathways : {}) as Pathways,
    architecture: (doc?.architecture?.lanes ? doc.architecture : EMPTY_ARCHITECTURE) as Architecture,
    useCases: (Array.isArray(doc?.useCases) ? doc.useCases : []) as UseCase[],
  }
}

async function fromTables(): Promise<Omit<Live, "at">> {
  const [modules, checks, docs, catchups, media] = await Promise.all([
    querySnowflake("SELECT CONTENT, LOADED_AT::VARCHAR AS LOADED_AT FROM AIHOL.CONTENT.MODULES ORDER BY SORT_ORDER"),
    querySnowflake("SELECT MODULE_CODE, KIND, CHECK_ID, LABEL, SQL_TEXT, HINT, AS_CALLER, BY_USER FROM AIHOL.CONTENT.CHECKS ORDER BY MODULE_CODE, KIND, SORT_ORDER"),
    querySnowflake("SELECT DOC_KEY, DOC FROM AIHOL.CONTENT.DOCUMENTS"),
    querySnowflake("SELECT NAME, SQL_PATH, SQL_TEXT FROM AIHOL.CONTENT.CATCHUPS"),
    querySnowflake("SELECT FILE_NAME FROM AIHOL.CONTENT.MEDIA"),
  ])
  if (!modules.length) throw new Error("AIHOL.CONTENT.MODULES is empty")
  const doc: Record<string, any> = Object.fromEntries(docs.map((d) => [d.DOC_KEY, parse(d.DOC)]))
  const group = (kind: string) => {
    const out: Record<string, any[]> = {}
    for (const c of checks.filter((r) => r.KIND === kind)) {
      (out[c.MODULE_CODE] ??= []).push({ id: c.CHECK_ID, label: c.LABEL, sql: c.SQL_TEXT, hint: c.HINT, asCaller: c.AS_CALLER === true, byUser: c.BY_USER === true })
    }
    return out
  }
  // Fast-forward details come with the scripts in the catchups document; older loads only have the scripts
  const scripts = new Map(catchups.map((c) => [String(c.SQL_PATH), c]))
  const catchupDoc = Array.isArray(doc.catchups) ? doc.catchups
    : catchups.map((c) => ({ name: c.NAME, sqlPath: c.SQL_PATH, sql: c.SQL_TEXT }))
  const content = fromDocument({
    modules: modules.map((r) => parse(r.CONTENT)),
    checks: group("check"), prereqs: group("prereq"),
    catchups: catchupDoc.map((c: any) => ({ ...c, sql: scripts.get(c.sqlPath)?.SQL_TEXT ?? c.sql })),
    pathways: doc.pathways, architecture: doc.architecture, useCases: doc.useCases, industries: doc.industries,
  })
  const loadedAt = modules.map((r) => r.LOADED_AT as string | null).filter(Boolean).sort().at(-1) ?? null
  return { ...content, source: "snowflake", loadedAt, media: new Set(media.map((m) => String(m.FILE_NAME))) }
}

async function fromRepo(): Promise<Omit<Live, "at">> {
  const [row] = await querySnowflake(`SELECT $1 AS DOC FROM ${REPO}content/lab-content.json (FILE_FORMAT => 'AIHOL.LAB.JSON_FILE')`)
  const content = fromDocument(parse(row?.DOC))
  if (!content.modules.length) throw new Error("no content/lab-content.json in the account's copy of the repo")
  return { ...content, source: "repo", loadedAt: null, media: new Set() }
}

async function fromLocalFile(): Promise<Omit<Live, "at">> {
  // local dev only: the file sync-content just wrote
  const { readFile } = await import("node:fs/promises")
  const { join } = await import("node:path")
  const content = fromDocument(JSON.parse(await readFile(join(process.cwd(), "..", "content", "lab-content.json"), "utf8")))
  return { ...content, source: "local", loadedAt: null, media: new Set() }
}

const EMPTY: Omit<Live, "at"> = {
  industries: [], modules: [], catchups: [], checks: {}, prereqs: {}, pathways: {}, architecture: EMPTY_ARCHITECTURE, useCases: [],
  source: "none", loadedAt: null, media: new Set(),
}

async function live(): Promise<Live> {
  if (cache && Date.now() - cache.at < CACHE_MS) return cache
  const sources = [fromTables, fromRepo, ...(process.env.NODE_ENV === "development" ? [fromLocalFile] : [])]
  for (const load of sources) {
    try {
      cache = { at: Date.now(), ...(await load()) }
      // read every clip into memory now, so attendees never wait for one
      if (cache.source === "snowflake") void warmMedia()
      return cache
    } catch (e) {
      console.warn(new Date().toISOString(), `[content] ${load.name} unavailable:`, e instanceof Error ? e.message : e)
    }
  }
  // nothing loaded yet: the pages say so; try again sooner
  cache = { at: Date.now() - CACHE_MS + 30_000, ...EMPTY }
  return cache
}

/** Everything, from the best source available */
export async function getContent(): Promise<LabContent> {
  return live()
}

/** Every module, in lab order */
export async function getModules(): Promise<Module[]> {
  return (await live()).modules
}

export async function getModule(code: string): Promise<Module | undefined> {
  return (await getModules()).find((m) => m.code === code)
}

export async function getCatchups(): Promise<CatchUp[]> {
  return (await live()).catchups
}

/** A module's Check my work checks (kind "check") or prerequisite checks ("prereq") */
export async function getChecks(code: string, kind: "check" | "prereq" = "check"): Promise<Check[]> {
  const l = await live()
  return (kind === "check" ? l.checks : l.prereqs)[code] ?? []
}

/** Where the content came from, for the facilitator page */
export async function contentSource(): Promise<{ source: ContentSource; loadedAt: string | null; modules: number }> {
  const l = await live()
  return { source: l.source, loadedAt: l.loadedAt, modules: l.modules.length }
}

/** After a reload, read the tables again on the next request */
export function clearContentCache() {
  cache = null
}

/** A content load finished at `finishedAt`: drop content cached before it */
export function noteContentLoad(finishedAt: string | null | undefined) {
  if (cache && finishedAt && new Date(finishedAt).getTime() > cache.at) {
    cache = null
    clearMedia()
  }
}
