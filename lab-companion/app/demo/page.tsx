import { notFound } from "next/navigation"
import { currentIndustry, requireFeature } from "@/lib/industry"
import { PageHeader } from "@/components/page-header"
import { Tour } from "@/components/demo/tour"
import { PackTour } from "@/components/demo/pack-tour"
import { DemoGate } from "@/components/lab/setup-progress"

export const dynamic = "force-dynamic"

// Banking has its bespoke tour (components/demo/tour.tsx); every other pack draws its demo/demo.json
export default async function DemoPage({ searchParams }: { searchParams: Promise<{ tour?: string; stop?: string }> }) {
  await requireFeature("executiveDemo")
  const { tour, stop } = await searchParams
  const industry = await currentIndustry()
  const demo = industry?.id !== "fs" ? industry?.demo : null
  // the banking tour belongs to banking only
  if (industry && industry.id !== "fs" && !demo) notFound()
  return (
    <main className="mx-auto w-full max-w-[1920px] space-y-6 px-4 py-6 sm:px-6 sm:py-10 lg:px-8">
      {demo ? (
        <>
          <PageHeader eyebrow={`Executive demo · ${industry!.title}`} title={demo.title} description={demo.description} />
          {/* the SQL stays on the server: the browser only gets the stop ids */}
          <PackTour stops={demo.stops.map(({ sql: _sql, ...s }) => s)} initialStop={stop} />
        </>
      ) : (
        <>
          <PageHeader
            eyebrow="Executive demo"
            title="Banking on one governed data platform"
            description="A click-through tour of what the lab builds, ready made: profitability and branch catchments on a map, customers about to leave, fraud rings, fuzzy name matching, case search and an assistant you can ask anything."
          />
          <DemoGate><Tour initialTour={tour} initialStop={stop} /></DemoGate>
        </>
      )}
    </main>
  )
}
