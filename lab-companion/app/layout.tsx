import type { Metadata } from "next"
import type React from "react"
import { AppHeader } from "@/components/app-header"
import { ThemeProvider } from "@/components/theme-provider"
import { QueryProvider } from "@/components/query-provider"
import { SetupGate } from "@/components/lab/setup-gate"
import { LabModeGate } from "@/components/lab/lab-mode-gate"
import { AttendeeAssist } from "@/components/lab/attendee-assist"
import { BackgroundBuildBanner } from "@/components/lab/setup-progress"
import { LOGO_SRC } from "@/lib/constants"
import { currentIndustry } from "@/lib/industry"
import "./globals.css"

// Sets the dark class before first paint so dark mode never flashes light.
// Keep in sync with components/theme-provider.tsx (localStorage key "theme").
const THEME_SCRIPT = `try{var t=localStorage.getItem("theme");if(t==="dark"||((!t||t==="system")&&matchMedia("(prefers-color-scheme: dark)").matches))document.documentElement.classList.add("dark")}catch(e){}`

export async function generateMetadata(): Promise<Metadata> {
  const industry = await currentIndustry()
  return {
    title: industry?.ui.appTitle ?? "Agentic HOL Lab Companion",
    description: "Guided pathways and live Check my work validation for the Agentic HOL Platform hands-on labs",
    icons: { icon: LOGO_SRC },
  }
}

export default async function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode
}>) {
  const industry = await currentIndustry()
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        <script dangerouslySetInnerHTML={{ __html: THEME_SCRIPT }} />
      </head>
      <body className="min-h-screen antialiased">
        <ThemeProvider>
          <QueryProvider>
            <AppHeader title={industry?.ui.appTitle ?? "Agentic HOL Lab Companion"} features={industry?.ui.features} />
            <BackgroundBuildBanner />
            <SetupGate><LabModeGate>{children}</LabModeGate></SetupGate>
            <AttendeeAssist />
          </QueryProvider>
        </ThemeProvider>
      </body>
    </html>
  )
}
