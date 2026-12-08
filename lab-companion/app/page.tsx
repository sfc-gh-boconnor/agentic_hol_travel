import { PageHeader } from "@/components/page-header"
import { PathwayHome } from "@/components/lab/pathway-home"
import { Welcome } from "@/components/lab/welcome"
import { MyLabAccount } from "@/components/lab/my-lab-account"
import { IndustryPicker } from "@/components/lab/industry-picker"
import { getIndustryContent } from "@/lib/industry"
import { getUseCases, isNew } from "@/lib/use-cases"

export const dynamic = "force-dynamic"

export default async function Home() {
  const [allUseCases, content] = await Promise.all([getUseCases(), getIndustryContent()])
  const { industry, industryList } = content
  const useCases = allUseCases.filter((u) => (u.industry ?? "fs") === industry?.id)
  const checkIds = (code: string) => (content.checks[code] ?? []).map((c) => c.id)
  const modules = content.modules.map((m) => ({ code: m.code, title: m.title, minutes: m.minutes, persona: m.persona, checkIds: checkIds(m.code) }))
  const options = industryList.map((i) => ({
    id: i.id, title: i.title, summary: i.summary, accent: i.accent,
    modules: content.moduleCounts[i.id] ?? 0,
    useCases: allUseCases.filter((u) => (u.industry ?? "fs") === i.id).length,
  }))
  return (
    <main className="mx-auto w-full max-w-7xl space-y-6 px-4 py-6 sm:px-6 sm:py-10 lg:px-8">
      <PageHeader
        eyebrow={industry?.ui.eyebrow ?? "Hands-on lab"}
        title="Build with your data, your way"
        description={industry?.summary || "Pick your industry, then a role or a use case: every module runs on data generated in this account."}
      />
      <MyLabAccount />
      <IndustryPicker industries={options} current={industry?.id ?? ""} />
      {industry && <Welcome industry={industry} />}
      {modules.length === 0 && (
        <p className="rounded-md border border-amber-500/40 bg-amber-500/10 px-4 py-3 text-sm">
          The lab content isn&apos;t loaded in this account yet. A facilitator can load it with{" "}
          <span className="font-semibold">Reload lab content</span> on the Facilitator page.
        </p>
      )}
      <PathwayHome pathways={content.pathways} useCases={useCases} newIds={useCases.filter((u) => isNew(u)).map((u) => u.id)} modules={modules} executiveDemo={!!industry?.ui.features.executiveDemo} pathwayIntro={industry?.ui.pathwayIntro} codePrefix={industry?.codePrefix} leader={industry?.demo?.leader} />
    </main>
  )
}
