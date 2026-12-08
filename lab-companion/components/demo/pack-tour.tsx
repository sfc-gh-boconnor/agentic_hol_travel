"use client"

// The executive demo for any industry pack: one stop at a time, each a story for a leader, one live
// read of the pack's demo schema (app/api/demo/pack/[stop]) drawn as one view, the modules that build
// it and the outcome. Content is industries/<id>/demo/demo.json; banking keeps its bespoke tour.
import { useEffect, useState } from "react"
import { useQuery } from "@tanstack/react-query"
import { ArrowLeft, ArrowRight, Loader2, Target } from "lucide-react"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card"
import { ModuleChips } from "@/components/lab/architecture"
import type { DemoColumn, DemoFormat, DemoStop, DemoView } from "@/lib/content"
import { cn } from "@/lib/utils"

export type TourStop = Omit<DemoStop, "sql">
type Row = Record<string, unknown>

/** percent values are fractions (0.25 shows as 25%) */
export function formatValue(v: unknown, f: DemoFormat = "number"): string {
  if (v === null || v === undefined || v === "") return "-"
  const n = typeof v === "number" ? v : Number(v)
  if (f === "text" || !Number.isFinite(n)) return String(v)
  if (f === "percent") return `${(n * 100).toLocaleString("en-GB", { maximumFractionDigits: 1 })}%`
  if (f === "gbp") return n.toLocaleString("en-GB", { style: "currency", currency: "GBP", maximumFractionDigits: Math.abs(n) >= 100 ? 0 : 2 })
  return n.toLocaleString("en-GB", { maximumFractionDigits: 2 })
}

const num = (v: unknown) => (typeof v === "number" ? v : Number(v))
// Snowflake returns unquoted aliases in upper case: match the column either way
const get = (r: Row, c: string) => (c in r ? r[c] : r[c.toUpperCase()])

export function PackTour({ stops, initialStop }: { stops: TourStop[]; initialStop?: string }) {
  const start = Math.max(0, stops.findIndex((s) => s.id === initialStop))
  const [i, setI] = useState(start)
  const stop = stops[i]
  useEffect(() => {
    const u = new URL(window.location.href)
    u.searchParams.set("stop", stop.id)
    window.history.replaceState(null, "", u)
  }, [stop.id])

  const data = useQuery<{ rows: Row[] }>({
    queryKey: ["pack-demo", stop.id],
    queryFn: async () => {
      const r = await fetch(`/api/demo/pack/${encodeURIComponent(stop.id)}`)
      const j = await r.json()
      if (!r.ok) throw new Error(j.error ?? "Failed")
      return j
    },
    staleTime: 5 * 60 * 1000,
  })

  return (
    <div className="grid gap-6 lg:grid-cols-[260px_minmax(0,1fr)]">
      <nav aria-label="Tour stops" className="space-y-1">
        {stops.map((s, n) => (
          <button
            key={s.id}
            onClick={() => setI(n)}
            aria-current={n === i ? "step" : undefined}
            className={cn("flex w-full items-start gap-3 rounded-md p-2 text-left text-sm hover:bg-muted", n === i && "bg-primary/10 font-medium")}
          >
            <span className={cn("flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-xs", n === i ? "bg-primary text-primary-foreground" : "bg-muted")}>{n + 1}</span>
            <span>{s.title}</span>
          </button>
        ))}
      </nav>

      <div className="min-w-0 space-y-4">
        <Card>
          <CardHeader className="space-y-3">
            <p className="text-xs font-medium uppercase tracking-wider text-primary">Stop {i + 1} of {stops.length}</p>
            <CardTitle className="text-2xl">{stop.title}</CardTitle>
            <div className="space-y-1 text-sm text-muted-foreground">{stop.story.map((l) => <p key={l}>{l}</p>)}</div>
          </CardHeader>
          <CardContent>
            {data.isLoading && <p className="flex items-center gap-2 text-sm text-muted-foreground"><Loader2 className="size-4 animate-spin" /> Loading the result</p>}
            {data.error && <p className="rounded-md border border-amber-500/40 bg-amber-500/10 px-4 py-3 text-sm">{(data.error as Error).message}</p>}
            {data.data && (data.data.rows.length
              ? <View view={stop.view} rows={data.data.rows} />
              : <p className="text-sm text-muted-foreground">No rows yet: the demo data may still be building.</p>)}
          </CardContent>
        </Card>

        <div className="grid gap-4 md:grid-cols-2">
          <Card>
            <CardHeader><CardTitle className="text-sm uppercase tracking-wide text-muted-foreground">What it took</CardTitle></CardHeader>
            <CardContent><ModuleChips codes={stop.took} /></CardContent>
          </Card>
          <Card>
            <CardHeader><CardTitle className="flex items-center gap-2 text-sm uppercase tracking-wide text-muted-foreground"><Target className="size-4" /> The outcome</CardTitle></CardHeader>
            <CardContent className="text-sm">{stop.outcome}</CardContent>
          </Card>
        </div>

        <div className="flex justify-between">
          <Button variant="outline" disabled={i === 0} onClick={() => setI(i - 1)}><ArrowLeft className="size-4" /> Previous</Button>
          <Button disabled={i === stops.length - 1} onClick={() => setI(i + 1)}>Next <ArrowRight className="size-4" /></Button>
        </div>
      </div>
    </div>
  )
}

function View({ view, rows }: { view: DemoView; rows: Row[] }) {
  if (view.type === "kpi") return <Kpis metrics={view.metrics} row={rows[0]} />
  if (view.type === "table") return <Table columns={view.columns} rows={rows} />
  if (view.type === "bar") return <Bars rows={rows} x={view.x} y={view.y} format={view.format} label={view.label} />
  if (view.type === "line") return <Lines rows={rows} x={view.x} y={view.y} series={view.series} format={view.format} label={view.label} />
  return <Points rows={rows} lat={view.lat} lon={view.lon} label={view.label} value={view.value} format={view.format} />
}

function Kpis({ metrics, row }: { metrics: DemoColumn[]; row: Row }) {
  return (
    <div className={cn("grid gap-3", metrics.length > 2 ? "sm:grid-cols-2 lg:grid-cols-4" : "sm:grid-cols-2")}>
      {metrics.map((m) => (
        <div key={m.column} className="rounded-lg border p-4">
          <div className="text-xs text-muted-foreground">{m.label}</div>
          <div className="mt-1 font-heading text-3xl font-black text-[var(--sf-mid-blue)] dark:text-[var(--sf-star-blue)]">{formatValue(get(row, m.column), m.format)}</div>
        </div>
      ))}
    </div>
  )
}

function Table({ columns, rows }: { columns: DemoColumn[]; rows: Row[] }) {
  const cols = columns.length ? columns : Object.keys(rows[0]).map((c) => ({ column: c, label: c, format: "text" as DemoFormat }))
  return (
    <div className="max-h-[480px] overflow-auto rounded-md border">
      <table className="w-full text-sm">
        <thead className="sticky top-0 bg-muted">
          <tr>{cols.map((c) => <th key={c.column} className={cn("px-3 py-2 text-left font-medium", c.format !== "text" && "text-right")}>{c.label}</th>)}</tr>
        </thead>
        <tbody>
          {rows.map((r, n) => (
            <tr key={n} className="border-t">
              {cols.map((c) => <td key={c.column} className={cn("px-3 py-1.5", c.format !== "text" && "text-right tabular-nums")}>{formatValue(get(r, c.column), c.format)}</td>)}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

function Bars({ rows, x, y, format, label }: { rows: Row[]; x: string; y: string; format: DemoFormat; label: string }) {
  const max = Math.max(...rows.map((r) => Math.abs(num(get(r, y))) || 0), 1)
  return (
    <figure className="space-y-2">
      {label && <figcaption className="text-xs text-muted-foreground">{label}</figcaption>}
      {rows.slice(0, 25).map((r, n) => {
        const v = num(get(r, y))
        return (
          <div key={n} className="grid grid-cols-[minmax(0,180px)_minmax(0,1fr)_auto] items-center gap-3 text-sm">
            <span className="truncate" title={String(get(r, x))}>{String(get(r, x))}</span>
            <div className="h-4 rounded bg-muted"><div className="h-4 rounded bg-primary" style={{ width: `${Math.max(1, (100 * Math.abs(v || 0)) / max)}%` }} /></div>
            <span className="tabular-nums text-muted-foreground">{formatValue(v, format)}</span>
          </div>
        )
      })}
    </figure>
  )
}

const W = 720, H = 280, P = 40
const PALETTE = ["var(--sf-blue)", "var(--sf-mid-blue)", "#FF9F36", "#7D44CF", "#D45B90", "#71D3DC"]

function Lines({ rows, x, y, series, format, label }: { rows: Row[]; x: string; y: string; series?: string; format: DemoFormat; label: string }) {
  const xs = [...new Set(rows.map((r) => String(get(r, x))))]
  const groups = new Map<string, Row[]>()
  for (const r of rows) {
    const k = series ? String(get(r, series)) : label || y
    if (!groups.has(k)) groups.set(k, [])
    groups.get(k)!.push(r)
  }
  const vals = rows.map((r) => num(get(r, y))).filter(Number.isFinite)
  const lo = Math.min(0, ...vals), hi = Math.max(...vals, 1)
  const px = (v: string) => P + (xs.length > 1 ? (xs.indexOf(v) / (xs.length - 1)) * (W - 2 * P) : (W - 2 * P) / 2)
  const py = (v: number) => H - P - ((v - lo) / (hi - lo || 1)) * (H - 2 * P)
  return (
    <figure className="space-y-2">
      {label && <figcaption className="text-xs text-muted-foreground">{label}</figcaption>}
      <svg viewBox={`0 0 ${W} ${H}`} className="w-full" role="img" aria-label={label || y}>
        <line x1={P} x2={W - P} y1={H - P} y2={H - P} className="stroke-border" />
        <text x={P - 6} y={py(hi)} textAnchor="end" className="fill-muted-foreground text-[10px]">{formatValue(hi, format)}</text>
        <text x={P - 6} y={py(lo)} textAnchor="end" className="fill-muted-foreground text-[10px]">{formatValue(lo, format)}</text>
        {[xs[0], xs[xs.length - 1]].map((v, n) => <text key={n} x={px(v)} y={H - P + 16} textAnchor={n ? "end" : "start"} className="fill-muted-foreground text-[10px]">{v}</text>)}
        {[...groups].map(([k, g], n) => (
          <g key={k}>
            <polyline fill="none" strokeWidth={2} stroke={PALETTE[n % PALETTE.length]}
              points={g.map((r) => `${px(String(get(r, x)))},${py(num(get(r, y)))}`).join(" ")} />
            {g.map((r, m) => <circle key={m} r={3} cx={px(String(get(r, x)))} cy={py(num(get(r, y)))} fill={PALETTE[n % PALETTE.length]}><title>{`${k} ${get(r, x)}: ${formatValue(get(r, y), format)}`}</title></circle>)}
          </g>
        ))}
      </svg>
      {groups.size > 1 && (
        <div className="flex flex-wrap gap-3 text-xs">
          {[...groups.keys()].map((k, n) => <span key={k} className="flex items-center gap-1"><span className="h-2 w-3 rounded" style={{ background: PALETTE[n % PALETTE.length] }} />{k}</span>)}
        </div>
      )}
    </figure>
  )
}

/** Locations as dots on a plain lat/lon frame (no basemap, so it works in any account) */
function Points({ rows, lat, lon, label, value, format }: { rows: Row[]; lat: string; lon: string; label: string; value?: string; format: DemoFormat }) {
  const pts = rows.map((r) => ({ la: num(get(r, lat)), lo: num(get(r, lon)), name: String(get(r, label)), v: value ? num(get(r, value)) : 1 }))
    .filter((p) => Number.isFinite(p.la) && Number.isFinite(p.lo))
  if (!pts.length) return <p className="text-sm text-muted-foreground">No locations to draw.</p>
  const [la0, la1] = [Math.min(...pts.map((p) => p.la)), Math.max(...pts.map((p) => p.la))]
  const [lo0, lo1] = [Math.min(...pts.map((p) => p.lo)), Math.max(...pts.map((p) => p.lo))]
  const vmax = Math.max(...pts.map((p) => Math.abs(p.v) || 0), 1)
  // keep the shape: a degree of longitude is shorter than one of latitude away from the equator
  const k = Math.cos((((la0 + la1) / 2) * Math.PI) / 180)
  const spanX = (lo1 - lo0) * k || 1, spanY = la1 - la0 || 1
  const s = Math.min((W - 2 * P) / spanX, (420 - 2 * P) / spanY)
  const h = spanY * s + 2 * P
  return (
    <figure>
      <svg viewBox={`0 0 ${W} ${h}`} className="w-full rounded-md bg-muted/40" role="img" aria-label="Map of locations">
        {pts.map((p, n) => (
          <circle key={n} cx={P + (p.lo - lo0) * k * s} cy={h - P - (p.la - la0) * s} r={value ? 3 + 9 * Math.sqrt(Math.abs(p.v) / vmax) : 5}
            className="fill-primary/60 stroke-primary">
            <title>{value ? `${p.name}: ${formatValue(p.v, format)}` : p.name}</title>
          </circle>
        ))}
      </svg>
    </figure>
  )
}
