import Link from "next/link"
import { ArrowRight } from "lucide-react"
import { PageHeader } from "@/components/page-header"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { PlatformDiagram, PlatformOverview } from "@/components/lab/platform-diagram"
import { IndustrySwitch } from "@/components/lab/industry-picker"
import { getIndustryContent } from "@/lib/industry"

export const dynamic = "force-dynamic"

// The overview comes from core/platform.json, the industry diagram from industries/<id>/core/platform.json
// and the talking points from the pack's C2 page (all read by scripts/sync-content.mjs): edit those, not
// this page. The data-flow lanes (core/architecture.json) are on the Data map. See the hol-architecture skill.
export default async function ArchitecturePage() {
  const { architecture: ARCHITECTURE, industry, industryList } = await getIndustryContent()
  const platform = industry?.platform
  const hasIndustry = !!platform && (platform.sources.length > 0 || Object.values(platform.layers).some((l) => l.length > 0))
  return (
    <main className="mx-auto w-full max-w-7xl space-y-6 px-4 py-6 sm:px-6 sm:py-10 lg:px-8">
      <PageHeader
        eyebrow={industry ? `Architecture · ${industry.title}` : "Architecture"}
        title="One governed platform, end to end"
        description="Everything runs inside Snowflake: open Iceberg storage, elastic compute, AI and apps, all under Snowflake Horizon governance. Module chips open the lab that builds each part."
      />
      {platform && platform.overview.layers.some((l) => l.items.length > 0) && (
        <Card>
          <CardHeader>
            <CardTitle>The platform</CardTitle>
            <CardDescription>{platform.overview.intro}</CardDescription>
          </CardHeader>
          <CardContent><PlatformOverview overview={platform.overview} /></CardContent>
        </Card>
      )}
      {industry && hasIndustry && (
        <Card>
          <CardHeader className="flex flex-row flex-wrap items-start justify-between gap-3 space-y-0">
            <div className="space-y-1.5">
              <CardTitle>{industry.title} on the platform</CardTitle>
              <CardDescription>{ARCHITECTURE.intro || "Who uses it, where the data comes from and which module builds each part."}</CardDescription>
            </div>
            <IndustrySwitch industries={industryList.map((i) => ({ id: i.id, title: i.title }))} current={industry.id} />
          </CardHeader>
          <CardContent><PlatformDiagram platform={platform!} /></CardContent>
        </Card>
      )}
      {ARCHITECTURE.points.length > 0 && (
        <Card>
          <CardHeader>
            <CardTitle>Why it's built this way</CardTitle>
            <CardDescription>The ideas to take back to your own platform.</CardDescription>
          </CardHeader>
          <CardContent className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
            {ARCHITECTURE.points.map((p, i) => (
              <div key={p.title} className="flex flex-col gap-2 rounded-lg border border-t-4 border-t-primary p-4">
                <span className="flex h-7 w-7 items-center justify-center rounded-full bg-[var(--sf-blue)]/15 font-heading text-xs font-black text-[var(--sf-mid-blue)]" aria-hidden>{i + 1}</span>
                <div className="font-heading text-sm font-black uppercase tracking-wide text-[var(--sf-mid-blue)] dark:text-[var(--sf-star-blue)]">{p.title}</div>
                <p className="text-xs leading-relaxed text-muted-foreground">{p.body}</p>
              </div>
            ))}
          </CardContent>
        </Card>
      )}
      <p className="text-sm">
        <Link href="/data" className="inline-flex items-center gap-1 font-semibold text-primary hover:underline">
          See how data flows from source to agent, every table and how they join, in the data map <ArrowRight className="h-3 w-3" aria-hidden />
        </Link>
      </p>
    </main>
  )
}
