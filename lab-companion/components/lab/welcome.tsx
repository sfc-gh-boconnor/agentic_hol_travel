import Link from "next/link"
import { ArrowDown, ArrowRight, Bot, Lightbulb, ShieldCheck, Sparkles, Workflow, type LucideIcon } from "lucide-react"
import { Card, CardContent } from "@/components/ui/card"
import type { Industry } from "@/lib/content"

const ICONS: Record<string, LucideIcon> = { Workflow, Sparkles, Bot, ShieldCheck, Lightbulb }

/** Home page welcome: the hook, what attendees get out of the lab, and how it works. */
export function Welcome({ industry }: { industry: Industry }) {
  const { welcome, benefits, productCards, howItWorks, features } = industry.ui
  return (
    <Card className="overflow-hidden">
      <div className="bg-[var(--sf-mid-blue)] px-6 py-8 text-white sm:px-8">
        <p className="font-heading text-xs font-extrabold uppercase tracking-widest text-[var(--sf-star-blue)]">Welcome</p>
        <h2 className="mt-2 max-w-3xl text-2xl sm:text-3xl">{welcome.headline}</h2>
        {welcome.intro.map((t, i) => (
          <p key={i} className={`${i === 0 ? "mt-3" : "mt-2"} max-w-2xl text-sm leading-relaxed text-white/90`}>{t}</p>
        ))}
        {features.executiveDemo && welcome.demoLabel && (
          <Link href="/demo" className="mt-5 inline-flex items-center gap-2 rounded-full bg-white px-4 py-2 font-heading text-xs font-extrabold uppercase tracking-wide text-[var(--sf-mid-blue)] hover:bg-white/90">
            {welcome.demoLabel} <ArrowRight className="h-3.5 w-3.5" aria-hidden />
          </Link>
        )}
      </div>
      <CardContent className="space-y-6 pt-6">
        <div>
          <h3 className="text-sm">What you&apos;ll get out of it</h3>
          <div className="mt-3 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            {benefits.map(({ icon, title, text }) => {
              const Icon = ICONS[icon] ?? Sparkles
              return (
              <div key={title} className="rounded-lg border p-4">
                <Icon className="h-5 w-5 text-primary" aria-hidden />
                <div className="mt-2 text-sm font-semibold">{title}</div>
                <p className="mt-1 text-xs leading-relaxed text-muted-foreground">{text}</p>
              </div>
              )
            })}
          </div>
        </div>
        <div>
          <h3 className="text-sm">{features.dataMap ? "Data products you'll touch" : "What you'll work on"}</h3>
          <p className="mt-1 text-xs text-muted-foreground">
            {productCards.intro}{" "}
            {features.architecture && <Link href="/architecture" className="inline-flex items-center gap-1 font-semibold text-primary hover:underline">See the architecture <ArrowRight className="h-3 w-3" aria-hidden /></Link>}{" "}
            {features.dataMap && <Link href="/data" className="ml-3 inline-flex items-center gap-1 font-semibold text-primary hover:underline">See the data map <ArrowRight className="h-3 w-3" aria-hidden /></Link>}
          </p>
          <div className="mt-3 grid gap-3 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-6">
            {productCards.cards.map((p) => (
              <div key={p.name} className="flex flex-col rounded-lg border border-t-4 border-t-primary p-4">
                <div className="text-sm font-semibold">{p.name}</div>
                <div className="mt-0.5 text-[11px] text-muted-foreground">{[p.business, p.modules].filter(Boolean).join(" \u00b7 ")}</div>
                <p className="mt-2 text-xs leading-relaxed">{p.label && <span className="font-semibold">{p.label} </span>}{p.text}</p>
              </div>
            ))}
          </div>
        </div>
        <div className="grid gap-6 lg:grid-cols-2">
          <div>
            <h3 className="text-sm">How it works</h3>
            <ol className="mt-3 list-decimal space-y-1.5 pl-5 text-sm marker:font-semibold marker:text-primary">
              {howItWorks.map((h) => <li key={h}>{h}</li>)}
            </ol>
          </div>
          <div className="rounded-lg border border-primary/30 bg-primary/5 p-4">
            <div className="flex items-center gap-2 text-sm font-semibold">
              <Lightbulb className="h-4 w-4 text-primary" aria-hidden /> Take it back to your team
            </div>
            <p className="mt-2 text-sm leading-relaxed">
              As you go, note the one problem in your own work this could solve: a report you rebuild every week, a question ops can&apos;t answer, a check that&apos;s still manual.
            </p>
            <p className="mt-2 text-sm leading-relaxed">
              Bring it to the wrap-up. We&apos;ll help you shape it into a first use case.
            </p>
          </div>
        </div>
        <p className="flex items-center gap-2 text-xs text-muted-foreground">
          <ArrowDown className="h-3.5 w-3.5" aria-hidden /> Choose your pathway below: by role, by use case end to end, or the tour for leaders.
        </p>
      </CardContent>
    </Card>
  )
}
