# Industry packs

Each folder is one industry. An event installs the industries its customers come from (`SETUP_CONFIG` key `INDUSTRIES`), and the Lab Companion shows only those, as **Industry > Persona > Use case > Modules**.

## Shape of a pack

`industries/<id>/industry.json` describes the pack. Paths are relative to the pack folder unless the pack overrides them in `paths` (banking, `fs`, still points at the repo's original folders while it moves).

| File (default path) | What it holds | Same shape as |
| --- | --- | --- |
| `industry.json` | id, title, summary, `codePrefix`, business lines, accent colour, persona `tracks`, install cost | - |
| `core/C0_README.md` + `.sql`, `core/C1_README.md` + `.sql` | the industry's data tour and first query | Banking `core/C0`, `C1` |
| `core/C2_data_product_tour.md` | intro and `## Talking points` for the Architecture tab | Banking `core/C2` |
| `core/architecture.json` | lanes, items, governance band (Data map) | Banking `core/architecture.json` |
| `core/platform.json` | users, sources, layers, governance, ecosystem (Architecture tab) | `industries/fs/core/platform.json` |
| `core/pathways.json` | persona pathways (persona: blurb, modules) | Banking `core/pathways.json` |
| `modules/<code>_<name>/README.md` + `.sql` | lab modules, the vignette format in `AGENTS.md` | Banking `vignettes/` |
| `catchup/<name>.sql` + `catchup/catchups.json` | Fast-forward scripts | Banking `setup/catchup/` |
| `use-cases.json` | sourced use cases (`whyNow` needs a read https source) | Banking `lib/use-cases.json` |
| `checks.ts` | `CHECKS` and `PREREQS` for the pack's modules | Banking `lib/checks.ts` |
| `generate/` | in-account generators: tables (seeded), AI text, assets | new |

## Rules

- **Module codes are unique across the platform.** A pack sets `codePrefix` (e.g. `RT-` for retail), and its module folders and `# CODE:` headings use it: `modules/rt-da1_store_sales/README.md` with `# RT-DA1: ...`. Banking keeps bare codes.
- **No data files.** Generators run in the account at install; people are always synthetic.
- **Personas differ by industry.** `tracks` maps a module family (the letters before the number) to the persona shown in the app.
- Build all packs into the app with `cd lab-companion && node scripts/sync-content.mjs`; it fails on any unknown module, check, catch-up or missing file.
