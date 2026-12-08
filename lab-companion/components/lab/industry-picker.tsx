"use client"

import { useTransition } from "react"
import { useRouter } from "next/navigation"
import { Building2, Check } from "lucide-react"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { cn } from "@/lib/utils"

type IndustryOption = { id: string; title: string; summary: string; accent: string; modules: number; useCases: number }

/** First level of the lab: the attendee picks their industry, then a persona or use case in it. */
export function IndustryPicker({ industries, current }: { industries: IndustryOption[]; current: string }) {
  const router = useRouter()
  const [pending, start] = useTransition()
  // one installed industry: nothing to choose
  if (industries.length < 2) return null
  const choose = (id: string) => {
    // a year, the app's own path only; read server-side by lib/industry.ts
    document.cookie = `lab_industry=${encodeURIComponent(id)}; path=/; max-age=31536000; samesite=lax`
    start(() => router.refresh())
  }
  return (
    <Card>
      <CardHeader>
        <CardTitle className="flex items-center gap-2"><Building2 className="size-5" /> Choose your industry</CardTitle>
        <CardDescription>Each industry has its own data, personas and use cases. You can switch at any time.</CardDescription>
      </CardHeader>
      <CardContent>
        <div className={cn("grid gap-3 sm:grid-cols-2 lg:grid-cols-3", pending && "opacity-60")} role="radiogroup" aria-label="Industry">
          {industries.map((i) => {
            const active = i.id === current
            return (
              <button
                key={i.id}
                type="button"
                role="radio"
                aria-checked={active}
                onClick={() => !active && choose(i.id)}
                className={cn(
                  "min-w-0 rounded-lg border p-4 text-left transition-colors",
                  active ? "border-primary bg-primary/5" : "hover:bg-muted/50",
                )}
                style={i.accent ? { borderLeftWidth: 4, borderLeftColor: i.accent } : undefined}
              >
                <span className="flex items-start justify-between gap-2">
                  <span className="font-semibold [overflow-wrap:anywhere]">{i.title}</span>
                  {active && <Check className="size-4 shrink-0 text-primary" aria-hidden />}
                </span>
                <span className="mt-1 block text-sm text-muted-foreground">{i.summary}</span>
                <span className="mt-2 block text-xs text-muted-foreground">
                  {i.modules} modules · {i.useCases} use cases
                </span>
              </button>
            )
          })}
        </div>
      </CardContent>
    </Card>
  )
}

/** A compact industry switch for pages below the home page (e.g. Architecture) */
export function IndustrySwitch({ industries, current }: { industries: { id: string; title: string }[]; current: string }) {
  const router = useRouter()
  const [pending, start] = useTransition()
  if (industries.length < 2) return null
  return (
    <select
      aria-label="Industry"
      value={current}
      disabled={pending}
      onChange={(e) => {
        document.cookie = `lab_industry=${encodeURIComponent(e.target.value)}; path=/; max-age=31536000; samesite=lax`
        start(() => router.refresh())
      }}
      className="h-9 rounded-md border bg-background px-3 text-sm"
    >
      {industries.map((i) => <option key={i.id} value={i.id}>{i.title}</option>)}
    </select>
  )
}
