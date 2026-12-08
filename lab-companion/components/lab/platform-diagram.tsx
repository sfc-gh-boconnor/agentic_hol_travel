import { ArrowDown, ArrowRight, ArrowLeftRight } from "lucide-react"
import type { ReactNode } from "react"
import { ModuleChips } from "@/components/lab/architecture"
import { cn } from "@/lib/utils"
import type { Platform, PlatformOverview as Overview } from "@/lib/content"

type Box = { name: string; detail?: string; modules?: string[] }

function Tile({ b, tone = "default" }: { b: Box; tone?: "default" | "ice" | "gov" }) {
  return (
    <div
      className={cn(
        "flex flex-col gap-1 rounded-md border p-2.5 shadow-sm",
        tone === "ice" && "border-[var(--sf-blue)]/60 bg-[var(--sf-blue)]/10",
        tone === "gov" && "border-white/30 bg-white/10 text-white",
        tone === "default" && "bg-card",
      )}
    >
      <div className="text-xs font-semibold leading-tight">{b.name}</div>
      {b.detail && (
        <div className={cn("text-[11px] leading-snug", tone === "gov" ? "text-white/80" : "text-muted-foreground")}>{b.detail}</div>
      )}
      {b.modules && <ModuleChips codes={b.modules} inverse={tone === "gov"} />}
    </div>
  )
}

function Layer({ title, note, children, cols = "sm:grid-cols-2 lg:grid-cols-4" }: { title: string; note: string; children: ReactNode; cols?: string }) {
  return (
    <div className="rounded-lg bg-[var(--sf-mid-blue)]/5 p-3 dark:bg-white/5">
      <div className="mb-2 flex flex-wrap items-baseline gap-x-3">
        <span className="font-heading text-xs font-black uppercase tracking-wide text-[var(--sf-mid-blue)] dark:text-[var(--sf-star-blue)]">{title}</span>
        <span className="text-[11px] text-muted-foreground">{note}</span>
      </div>
      <div className={cn("grid gap-2", cols)}>{children}</div>
    </div>
  )
}

function Side({ title, note, items, align }: { title: string; note: string; items: Box[]; align: "left" | "right" }) {
  return (
    <div className="flex flex-col gap-2 rounded-lg border border-dashed p-3">
      <div>
        <div className="font-heading text-xs font-black uppercase tracking-wide text-[var(--sf-mid-blue)] dark:text-[var(--sf-star-blue)]">{title}</div>
        <div className="text-[11px] text-muted-foreground">{note}</div>
      </div>
      {items.map((b) => <Tile key={b.name} b={b} />)}
      <div className="mt-auto hidden justify-center text-primary lg:flex" aria-hidden>
        {align === "left" ? <ArrowRight className="h-5 w-5" /> : <ArrowLeftRight className="h-5 w-5" />}
      </div>
    </div>
  )
}

// Iceberg-backed storage gets the ice tint
const isIce = (b: Box) => /iceberg|postgres/i.test(`${b.name} ${b.detail ?? ""}`)

const Heading = ({ title, note }: { title: string; note: string }) => (
  <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
    <span className="font-heading text-sm font-black uppercase tracking-wide text-[var(--sf-mid-blue)] dark:text-[var(--sf-star-blue)]">{title}</span>
    <span className="text-[11px] text-muted-foreground">{note}</span>
  </div>
)

function Horizon({ title, note, items }: { title: string; note: string; items: Box[] }) {
  if (!items.length) return null
  return (
    <div className="mt-3 rounded-lg bg-[var(--sf-mid-blue)] p-3 text-white">
      <div className="mb-2 flex flex-wrap items-baseline gap-x-3">
        <span className="font-heading text-xs font-black uppercase tracking-wide">{title}</span>
        <span className="text-[11px] text-white/80">{note}</span>
      </div>
      <div className="grid gap-2 sm:grid-cols-2 lg:grid-cols-4">{items.map((b) => <Tile key={b.name} b={b} tone="gov" />)}</div>
    </div>
  )
}

/** The shared Snowflake layers, the same for every industry (core/platform.json) */
export function PlatformOverview({ overview }: { overview: Overview }) {
  return (
    <div className="rounded-xl border-2 border-[var(--sf-blue)] p-3">
      <Heading title={overview.title} note={overview.note} />
      <div className="space-y-2">
        {overview.layers.map((l) => (
          <Layer key={l.id} title={l.title} note={l.note}>
            {l.items.map((b) => <Tile key={b.name} b={b} tone={l.id === "storage" && isIce(b) ? "ice" : "default"} />)}
          </Layer>
        ))}
      </div>
      <Horizon {...overview.horizon} />
    </div>
  )
}

/** One industry on the platform: its users, sources, what each layer does for it, and its ecosystem */
export function PlatformDiagram({ platform }: { platform: Platform }) {
  const { overview } = platform
  const cols = (n: number) => (n >= 4 ? "sm:grid-cols-2 lg:grid-cols-4" : n === 3 ? "sm:grid-cols-3" : "sm:grid-cols-2")
  return (
    <div className="space-y-3">
      {platform.users.length > 0 && (
        <>
          <div className={cn("grid gap-2", cols(platform.users.length))}>
            {platform.users.map((b) => <Tile key={b.name} b={b} />)}
          </div>
          <ArrowDown className="mx-auto h-5 w-5 text-primary" aria-hidden />
        </>
      )}

      <div className="grid gap-3 lg:grid-cols-[minmax(0,1fr)_minmax(0,3fr)_minmax(0,1fr)]">
        <Side align="left" title="Sources" note="Land once, no copies" items={platform.sources} />

        <div className="rounded-xl border-2 border-[var(--sf-blue)] p-3">
          <Heading title={overview.title} note={overview.note} />
          <div className="space-y-2">
            {overview.layers.map((l) => platform.layers[l.id].length > 0 && (
              <Layer key={l.id} title={l.title} note={l.note} cols={cols(platform.layers[l.id].length)}>
                {platform.layers[l.id].map((b) => <Tile key={b.name} b={b} tone={l.id === "storage" && isIce(b) ? "ice" : "default"} />)}
              </Layer>
            ))}
          </div>
          <Horizon title={overview.horizon.title} note={overview.horizon.note} items={platform.governance} />
        </div>

        <Side align="right" title="Open ecosystem" note="Open formats keep the data portable" items={platform.ecosystem} />
      </div>
    </div>
  )
}
