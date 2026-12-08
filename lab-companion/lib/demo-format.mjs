// The executive demo format (industries/<id>/demo/demo.json), shared by scripts/sync-content.mjs
// (fails the build on a bad stop) and the app (lib/live-content.ts drops one). Plain JS so both
// can import it.

export const DEMO_VIEWS = ["kpi", "table", "bar", "line", "points"]
export const DEMO_FORMATS = ["number", "percent", "gbp", "text"]
const WRITES = /\b(INSERT|UPDATE|DELETE|MERGE|CREATE|DROP|ALTER|GRANT|REVOKE|CALL|EXECUTE|PUT|GET|COPY|REMOVE|TRUNCATE|UNDROP|USE|SET|UNSET|BEGIN|COMMIT|ROLLBACK|SYSTEM\$[A-Z_]*)\b/i

/** Schema a pack's demo reads: AIHOL_DEMO.<ID> (banking keeps its bespoke tour and own schemas) */
export const demoSchema = (id) => `AIHOL_DEMO.${String(id).toUpperCase()}`

/**
 * Why a stop's SQL may not run, or null when it can: one SELECT (or WITH ... SELECT), nothing that
 * writes or changes the session, and every three-part name inside the pack's own demo schema.
 */
export function demoSqlProblem(sql, id) {
  if (typeof sql !== "string" || !sql.trim()) return "no sql"
  const body = sql.trim().replace(/;\s*$/, "")
  // strings and comments can't hide a second statement or a write
  const bare = body.replace(/'(?:[^']|'')*'/g, "''").replace(/--[^\n]*/g, " ").replace(/\/\*[\s\S]*?\*\//g, " ")
  if (bare.includes(";")) return "one statement only"
  if (!/^\s*(SELECT|WITH)\b/i.test(bare)) return "must start with SELECT or WITH"
  const w = bare.match(WRITES)
  if (w) return `read-only: ${w[1].toUpperCase()} is not allowed`
  const schema = demoSchema(id)
  const names = bare.match(/\b[A-Z_][A-Z0-9_$]*\.[A-Z_][A-Z0-9_$]*\.[A-Z_][A-Z0-9_$]*\b/gi) ?? []
  for (const n of names) if (!n.toUpperCase().startsWith(`${schema}.`)) return `reads ${n}: only ${schema}.* is allowed`
  if (!names.length) return `must read a table in ${schema}`
  return null
}

const isText = (v) => typeof v === "string" && v.trim().length > 0
const col = (c) => isText(c?.column) && (c.format === undefined || DEMO_FORMATS.includes(c.format))

/** Why a view can't be drawn, or null */
export function demoViewProblem(v) {
  if (!v || !DEMO_VIEWS.includes(v.type)) return `view.type must be one of ${DEMO_VIEWS.join(", ")}`
  if (v.format !== undefined && !DEMO_FORMATS.includes(v.format)) return `view.format must be one of ${DEMO_FORMATS.join(", ")}`
  if (v.type === "kpi") return Array.isArray(v.metrics) && v.metrics.length >= 1 && v.metrics.length <= 4 && v.metrics.every(col) ? null : "kpi needs 1 to 4 metrics {column, label, format}"
  if (v.type === "table") return v.columns === undefined || (Array.isArray(v.columns) && v.columns.every(col)) ? null : "table columns need {column, label, format}"
  if (v.type === "points") return isText(v.lat) && isText(v.lon) && isText(v.label) ? null : "points needs lat, lon and label columns"
  return isText(v.x) && isText(v.y) ? null : `${v.type} needs x and y columns`
}

/** Every problem with one pack's demo.json, given that pack's module codes */
export function demoProblems(demo, id, moduleCodes) {
  const out = []
  if (!isText(demo?.title)) out.push("needs title")
  if (!isText(demo?.leader?.headline) || !isText(demo?.leader?.text)) out.push("needs leader {headline, text} for the home page card")
  const stops = Array.isArray(demo?.stops) ? demo.stops : []
  if (!stops.length) out.push("needs stops")
  const seen = new Set()
  for (const s of stops) {
    const at = `stop ${s?.id ?? "?"}`
    if (!/^[a-z0-9-]+$/.test(s?.id ?? "")) out.push(`${at}: id must be kebab-case`)
    if (seen.has(s?.id)) out.push(`${at}: duplicate id`)
    seen.add(s?.id)
    if (!isText(s?.title)) out.push(`${at}: needs title`)
    if (!Array.isArray(s?.story) || s.story.length < 2 || s.story.length > 3 || !s.story.every(isText)) out.push(`${at}: story must be 2 or 3 lines`)
    if (!isText(s?.outcome)) out.push(`${at}: needs outcome`)
    if (!Array.isArray(s?.took) || !s.took.length) out.push(`${at}: took must list the modules that build it`)
    for (const c of s?.took ?? []) if (!moduleCodes.has(c)) out.push(`${at}: unknown module ${c}`)
    const sql = demoSqlProblem(s?.sql, id)
    if (sql) out.push(`${at}: sql ${sql}`)
    const view = demoViewProblem(s?.view)
    if (view) out.push(`${at}: ${view}`)
  }
  return out
}
