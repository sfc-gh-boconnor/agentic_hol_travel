// Types for the lab content. The content itself isn't bundled into the app: it comes from
// AIHOL.CONTENT (setup/16_content.sql, loaded from content/lab-content.json in Git).
// Server code reads it with lib/live-content.ts.

/** One step of a module. prompt is pasted into Cortex Code; sql is a small snippet to run. */
export type Step = {
  title: string
  body: string
  where: string
  prompt: string
  sql: string
  expect: string
  checkId: string
  /** Where the prompt is pasted when it isn't the Cortex Code sidebar */
  pasteInto: string
  /** Optional short clip of the UI clicks, a file in media/clips (e.g. "de1_dbt_build.mp4") */
  media?: string
  /** Caption for the clip */
  mediaCaption?: string
  /** Interactive explainers shown in the step, ids from components/lab/explainers.tsx */
  explainers?: string[]
}

export type Module = {
  code: string
  title: string
  persona: string
  minutes: number | null
  prerequisites: string
  /** Non-empty when the module can be skipped: the reason shown to attendees */
  optional: string
  question: string
  build: string[]
  steps: Step[]
  check: string
  note: string
  kind: "core" | "vignette"
  track?: string
  /** Industry pack the module belongs to (industries/<id>); banking is "fs" */
  industry: string
  sqlPath: string
  sql: string
}

/** A Fast-forward catch-up script, with what the card says about it (setup/catchup/catchups.json) */
export type CatchUp = {
  /** Script name without .sql: the only names that reach the runner */
  id: string
  name: string
  sqlPath: string
  sql: string
  label?: string
  detail?: string
  /** Modules the catch-up completes */
  modules?: string[]
  /** Catch-ups it runs first */
  needs?: string[]
}

/** A Check my work (or prerequisite) check: one read-only statement returning OK and DETAIL */
export type Check = {
  id: string
  label: string
  sql: string
  hint: string
  /** Run with the attendee's own rights, for objects in their personal USER$ database. */
  asCaller?: boolean
  /** The SQL has one ? for the attendee's user name (query-history checks, run as the app). */
  byUser?: boolean
}

// Architecture: lanes from core/architecture.json, talking points from core/C2_data_product_tour.md
export type ArchItem = { name: string; detail: string; modules: string[] }
export type ArchLane = { lane: string; icon: string; summary: string; items: ArchItem[] }
export type Architecture = {
  lanes: ArchLane[]
  governance: { name: string; icon: string; detail: string; modules: string[] }
  intro: string
  points: { title: string; body: string }[]
}

/** Persona pathways (core/pathways.json): the order attendees work through vignettes. */
/** The shared platform overview (core/platform.json): the same Snowflake layers for every industry */
export type PlatformLayerId = "experience" | "intelligence" | "compute" | "storage"
export type PlatformOverview = {
  title: string
  note: string
  intro: string
  layers: { id: PlatformLayerId; title: string; note: string; items: ArchItem[] }[]
  horizon: { title: string; note: string; items: ArchItem[] }
}
/** One industry on that platform (industries/<id>/core/platform.json); items carry module chips */
export type Platform = {
  overview: PlatformOverview
  users: ArchItem[]
  sources: ArchItem[]
  layers: Record<PlatformLayerId, ArchItem[]>
  governance: ArchItem[]
  ecosystem: ArchItem[]
}

/**
 * An industry's executive demo (industries/<id>/demo/demo.json): a click-through tour of finished
 * results for a leader. Each stop runs one read-only SELECT on AIHOL_DEMO.<ID>, built by the pack's
 * demo script after the lab data, and shows it as one view.
 */
export type DemoFormat = "number" | "percent" | "gbp" | "text"
export type DemoColumn = { column: string; label: string; format: DemoFormat }
export type DemoView =
  | { type: "kpi"; metrics: DemoColumn[] }
  | { type: "table"; columns: DemoColumn[] }
  | { type: "bar"; x: string; y: string; label: string; format: DemoFormat }
  | { type: "line"; x: string; y: string; series?: string; label: string; format: DemoFormat }
  | { type: "points"; lat: string; lon: string; label: string; value?: string; format: DemoFormat }
export type DemoStop = {
  id: string
  title: string
  /** two or three short lines for a leader: the problem, what changed, why it matters */
  story: string[]
  sql: string
  view: DemoView
  /** module codes that build this result in the lab */
  took: string[]
  outcome: string
}
export type PackDemo = { title: string; description: string; leader: { headline: string; text: string }; stops: DemoStop[] }

export type Pathways = Record<string, { blurb: string; modules: string[] }>

/** One step of a use case: a module, and what it contributes to the outcome. */
export type UseCaseStep = { code: string; why: string }

/**
 * Use-case pathways: one business outcome end to end, across roles. Senior attendees
 * follow the whole story; a team can split the steps by role. demoStop deep-links to
 * the finished result in the executive demo (/demo?tour=...&stop=...).
 */
export type UseCase = {
  id: string
  title: string
  business: "Retail" | "Corporate" | "Every business"
  question: string
  outcome: string
  roles: string[]
  steps: UseCaseStep[]
  /** finished stop in the executive demo; only industries with a demo have one */
  demo?: { tour?: string; stop: string }
  /** Industry pack the use case belongs to; missing means banking ("fs") */
  industry?: string
  /** ISO date the use case was added: recent ones show a New badge */
  addedOn: string
  /** Sourced reasons it matters now, from the hol-banking-usecases research */
  whyNow?: { text: string; source: { label: string; url: string }; published: string; read: string }[]
}

/** One industry pack (industries/<id>/industry.json), with its own personas, use cases and architecture */
export type Industry = {
  id: string
  title: string
  summary: string
  business: string[]
  accent: string
  codePrefix: string
  /** module family (letters before the number) -> persona shown in the app */
  tracks: Record<string, string>
  architecture: Architecture
  /** the Architecture tab: shared overview, then this industry's platform diagram */
  platform: Platform
  /** the executive demo for packs without a bespoke tour (null when the pack has none) */
  demo: PackDemo | null
  pathways: Pathways
  /** ids of this industry's use cases */
  useCases: string[]
  /** everything the app says about the industry, from industries/<id>/industry.json "ui" */
  ui: IndustryUi
}

export type IndustryBenefit = { icon: string; title: string; text: string }
export type IndustryProductCard = { name: string; modules: string; business?: string; label?: string; text: string }
export type DataTable = { name: string; grain: string; rows: number }
export type DataProduct = {
  id: string
  name: string
  business: string
  schema: string
  summary: string
  tables: DataTable[]
  modules: string[]
  alsoWorksFor: string
}
export type JoinKey = { from: string; to: string; why: string }

export type IndustryUi = {
  appTitle: string
  eyebrow: string
  welcome: { headline: string; intro: string[]; demoLabel: string }
  benefits: IndustryBenefit[]
  productCards: { intro: string; cards: IndustryProductCard[] }
  howItWorks: string[]
  /** title of the card that ties a module to the attendee's own organisation, e.g. "In your bank" */
  noteLabel: string
  /** first line of the Choose your pathway card */
  pathwayIntro: string
  features: { dataMap: boolean; architecture: boolean; executiveDemo: boolean; regulations: boolean }
  dataMap: { products: DataProduct[]; joinKeys: JoinKey[] }
}

/** Everything the app shows, from one source */
export type LabContent = {
  /** every industry in the content; the account installs some of them (SETUP_CONFIG INDUSTRIES) */
  industries: Industry[]
  modules: Module[]
  catchups: CatchUp[]
  checks: Record<string, Check[]>
  prereqs: Record<string, Check[]>
  pathways: Pathways
  architecture: Architecture
  useCases: UseCase[]
}

export const EMPTY_ARCHITECTURE: Architecture = { lanes: [], governance: { name: "", icon: "ShieldCheck", detail: "", modules: [] }, intro: "", points: [] }
