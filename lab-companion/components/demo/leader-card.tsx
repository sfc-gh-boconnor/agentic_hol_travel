import Link from "next/link"
import { ArrowRight } from "lucide-react"
import { Button } from "@/components/ui/button"
import { Card } from "@/components/ui/card"

/** The home page card that sends leaders to the executive demo; packs pass their own words (demo.json leader) */
export function LeaderCard({ headline, text }: { headline?: string; text?: string } = {}) {
  return (
    <Card className="overflow-hidden">
      <div className="grid gap-6 p-6 sm:p-8 md:grid-cols-[1fr_auto] md:items-center">
        <div className="space-y-2">
          <p className="text-xs font-medium uppercase tracking-wider text-primary">For C-level and line-of-business leaders</p>
          <h2 className="text-xl font-semibold tracking-tight sm:text-2xl">{headline || "See the finished data products in 15 minutes, no hands-on needed"}</h2>
          <p className="max-w-2xl text-sm text-muted-foreground">
            {text || <>A click-through tour of retail and corporate banking: profit and branch catchments on a map, who is about to leave,
            mule rings, an APP scam case worked by AI, fuzzy name matching, and an assistant you can ask anything. It runs on its own
            copy of the data, so you can't break anything, and every stop links to the lab module that builds it.</>}
          </p>
        </div>
        <Button asChild size="lg"><Link href="/demo">Start the tour <ArrowRight className="size-4" /></Link></Button>
      </div>
    </Card>
  )
}
