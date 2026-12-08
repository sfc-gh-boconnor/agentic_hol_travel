// Server-only: which industries this account installed, and which one the attendee is working in.
//
// An event installs the industries its customers come from: SETUP_CONFIG key INDUSTRIES holds
// their ids, comma separated (e.g. "fs,rt,ps"). Without the key every industry in the content
// counts as installed. The attendee's choice is a cookie (lab_industry), set by the industry
// picker; anything not installed falls back to the first installed industry.
import { cookies } from "next/headers"
import { notFound } from "next/navigation"
import { querySnowflake } from "@/lib/snowflake"
import type { Industry, LabContent, UseCase } from "@/lib/content"
import { getContent } from "@/lib/live-content"

export const INDUSTRY_COOKIE = "lab_industry"
const CACHE_MS = 5 * 60 * 1000
let installed: { at: number; ids: string[] | null } | null = null

/** Industry ids from SETUP_CONFIG INDUSTRIES; null when the account didn't choose (all count) */
async function installedIds(): Promise<string[] | null> {
  if (installed && Date.now() - installed.at < CACHE_MS) return installed.ids
  let ids: string[] | null = null
  try {
    const [row] = await querySnowflake("SELECT MAX(VALUE) AS V FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'INDUSTRIES'")
    const v = typeof row?.V === "string" ? row.V : ""
    const list = v.split(",").map((s) => s.trim().toLowerCase()).filter((s) => /^[a-z][a-z0-9]*$/.test(s))
    ids = list.length ? list : null
  } catch {
    ids = null   // local dev, or an account set up before industries
  }
  installed = { at: Date.now(), ids }
  return ids
}

/** The installed industries, in content order */
export async function getIndustries(): Promise<Industry[]> {
  const [{ industries }, ids] = await Promise.all([getContent(), installedIds()])
  const list = ids ? industries.filter((i) => ids.includes(i.id)) : industries
  return list.length ? list : industries
}

/** The industry the attendee is working in */
export async function currentIndustry(): Promise<Industry | undefined> {
  const list = await getIndustries()
  const chosen = (await cookies()).get(INDUSTRY_COOKIE)?.value
  return list.find((i) => i.id === chosen) ?? list[0]
}

export type IndustryContent = LabContent & {
  industry: Industry | undefined
  industryList: Industry[]
  /** modules per installed industry, for the picker */
  moduleCounts: Record<string, number>
}

/**
 * The content for the attendee's industry: its modules (every pack's modules stay reachable by
 * URL, so a link from another industry still works), pathways, architecture and use cases.
 */
export async function getIndustryContent(): Promise<IndustryContent> {
  const [content, industry, industryList] = await Promise.all([getContent(), currentIndustry(), getIndustries()])
  const moduleCounts: Record<string, number> = {}
  for (const m of content.modules) moduleCounts[m.industry] = (moduleCounts[m.industry] ?? 0) + 1
  if (!industry) return { ...content, industry, industryList, moduleCounts }
  const useCases: UseCase[] = content.useCases.filter((u) => (u.industry ?? "fs") === industry.id)
  return {
    ...content,
    modules: content.modules.filter((m) => m.industry === industry.id),
    pathways: industry.pathways,
    architecture: industry.architecture,
    useCases,
    industry, industryList, moduleCounts,
  }
}

/** Stop rendering a page the attendee's industry doesn't have (e.g. the banking executive demo) */
export async function requireFeature(feature: keyof Industry["ui"]["features"]): Promise<void> {
  const industry = await currentIndustry()
  if (!industry?.ui.features[feature]) notFound()
}
