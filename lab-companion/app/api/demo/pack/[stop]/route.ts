/** GET /api/demo/pack/<stop> - the rows for one stop of the attendee's industry demo (industries/<id>/demo/demo.json). */
import { currentIndustry } from "@/lib/industry"
import { querySnowflake } from "@/lib/snowflake"
import { demoSqlProblem } from "@/lib/demo-format.mjs"

export const dynamic = "force-dynamic"

// enough for any chart or table on one screen
const MAX_ROWS = 500

export async function GET(_req: Request, { params }: { params: Promise<{ stop: string }> }) {
  const { stop } = await params
  const industry = await currentIndustry()
  const s = industry?.demo?.stops.find((x) => x.id === stop)
  if (!industry || !s) return Response.json({ error: "Unknown tour stop" }, { status: 404 })
  // checked when the content was loaded; checked again here because this is where it runs
  const bad = demoSqlProblem(s.sql, industry.id)
  if (bad) return Response.json({ error: `This stop can't run: ${bad}` }, { status: 400 })
  try {
    // runs as the viewer, who can only read AIHOL_DEMO
    const rows = await querySnowflake(`SELECT * FROM (${s.sql.trim().replace(/;\s*$/, "")}) LIMIT ${MAX_ROWS}`)
    return Response.json({ rows })
  } catch (e) {
    console.error(new Date().toISOString(), "[demo] pack stop failed", industry.id, stop, e)
    const msg = e instanceof Error ? e.message : "Failed"
    const missing = /does not exist or not authorized/i.test(msg)
    return Response.json(
      { error: missing ? "The demo data isn't built yet. It builds in the background after the lab data; try again in a few minutes." : msg },
      { status: missing ? 503 : 500 },
    )
  }
}
