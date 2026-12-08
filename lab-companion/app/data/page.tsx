import { notFound } from "next/navigation"
import { PageHeader } from "@/components/page-header"
import { DataMap } from "@/components/lab/data-map"
import { DataRefresh } from "@/components/lab/data-refresh"
import { getIndustryContent } from "@/lib/industry"

export const dynamic = "force-dynamic"

export default async function DataMapPage() {
  const { architecture, modules, industry } = await getIndustryContent()
  if (!industry?.ui.features.dataMap) notFound()
  const titles = Object.fromEntries(modules.map((m) => [m.code, m.title]))
  return (
    <main className="mx-auto w-full max-w-7xl space-y-6 px-4 py-6 sm:px-6 sm:py-10 lg:px-8">
      <PageHeader
        eyebrow={`Data map · ${industry.title}`}
        title="Everything in your account"
        description="The data products in this lab, where they live, how they join and how data flows from source to AI agent. The first module tours it hands-on."
      />
      <DataMap architecture={architecture} titles={titles} products={industry.ui.dataMap.products} joinKeys={industry.ui.dataMap.joinKeys} />
      <DataRefresh />
    </main>
  )
}
