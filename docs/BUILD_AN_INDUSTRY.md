# Build an industry pack

How every industry under `industries/<id>/` is built and proven. Retail (`industries/rt`) is the reference: copy its shape, file by file. The `innovation-new-industry` skill follows this page.

## 1. Decide the story first

- 3 to 5 **personas** for this industry (they differ by industry: a reliability engineer, a care manager, a frontline officer).
- 3 to 6 **business questions**, one per module, each led by an outcome (`Find the shoppers about to stop`), not a feature.
- **Use cases** that join modules into an outcome, with the business line they belong to.
- UK spelling. Sales-accelerator tone: why it matters, then the steps.

## 2. Files (all under `industries/<id>/`)

| File | Notes |
| --- | --- |
| `industry.json` | `id` (2 letters), `codePrefix` (`XX-`), `business` lines, `tracks` (module family to persona), `dataProducts`, `aiText`, `assets`, `externalLinks`, `install.steps` (each `generate/<n>_<name>.sql`), measured `install.minutes` and `measuredOn` |
| `generate/01_tables.sql` | the tables, seeded (rules below) |
| `generate/02_ai_text.sql` | unstructured text written by `AIHOL.LAB.GEN_AI_TEXT`, from facts in the tables |
| `generate/03_assets.sql` | optional: PDFs (`GEN_PDF_DOCS`) or images (`GEN_IMAGES`) on a stage with `DIRECTORY = (ENABLE = TRUE)` |
| `generate/04_serve.sql` | grants only: `USAGE` on the schema and `SELECT` on its tables to `AIHOL_PARTICIPANT` and `AIHOL_RESTRICTED`, `READ` on stages, table comments |
| `core/C0_README.md` + `core/C0_tour.sql` | the data tour, code `XX-C0` |
| `core/C2_data_product_tour.md` | one intro line + `## Talking points` as `1. **Title.** Body.` |
| `core/architecture.json` | 3 to 5 lanes, items with module chips, one governance band (drawn on the Data map) |
| `core/platform.json` | the Architecture tab: `users`, `sources`, `layers` {experience, intelligence, compute, storage}, `governance`, `ecosystem`; each item `name`, `detail`, `modules` (this pack's codes only). The shared overview above it is the engine's `core/platform.json` |
| `core/pathways.json` | persona to `{blurb, modules}` |
| `modules/xx-<family><n>_<name>/README.md` + `xx-<family><n>.sql` | one module each: README in the vignette format (see `AGENTS.md` and retail), `.sql` the answer key |
| `catchup/<name>.sql` + `catchup/catchups.json` | a Fast-forward for any module another module builds on; `{{ LAB_DB }}` / `{{ LAB_ROLE }}` templates, `CALL AIHOL.LAB.CATCHUP_STEP(n, total, 'text')` |
| `checks.ts` | `CHECKS` and `PREREQS` keyed by module code; one read-only statement each returning `OK`, `DETAIL` |
| `use-cases.json` | `id` kebab-case, `business` from the pack's business lines, `roles`, `steps[{code, why}]`, `addedOn`; no `demo` |

Module codes: `XX-C0`, `XX-DA1`, `XX-DS1`, `XX-AI1`, `XX-GOV1`... The letters after the prefix are the family in `tracks`. Folder names are the code in lower case plus a short name.

## 3. Data rules

- **Its own schema** in `AIHOL` (e.g. `AIHOL.MANUFACTURING`), created by `01_tables.sql`. Never write to another pack's schema.
- **No data files.** Everything is generated in the account. No downloads, no Marketplace listings, no external access, unless listed in `externalLinks` and optional.
- **Deterministic.** No `RANDOM()`. Draw every value as `UNIFORM(lo, hi, HASH($SEED, <row key>, '<column>'))` with `SET SEED = 20261207;`. `UNIFORM`'s bounds must be constants: for a bound that depends on the row, draw from a constant range and shift or pick with `IFF`.
- **People are synthetic.** Build them with `CALL AIHOL.LAB.GEN_PEOPLE('<db.schema.table>', n, seed, 'en_GB')` and derive your own table from it. No real people, no real company names, no real addresses. Organisations get invented names.
- **Plant a signal** for each analytical module (as retail's Bronze online-only members lapse at 46% against 15%), so a model or a query finds something real. Write the real numbers in the README `Expect:` lines after you measure them.
- **AI text matches the data.** Build a facts table first (who, what, rating, topic), vary the facts per row, and tell the model not to include contact details. Keep the fact that drove the text (e.g. `GENERATED_TOPIC`) as an answer key column.
- **Sizes:** a few tables of 10k to 500k rows, AI text 300 to 600 rows (about 25 s per 600 on a Small warehouse), at most 150 assets. The whole install should take under 3 minutes.
- **Names** of build objects attendees create go in `AIHOL.ANALYTICS`, `AIHOL.AGENTS`, `AIHOL.ML` or `AIHOL.GOVERNANCE` (the app moves them to each attendee's own database in a multi-user lab). Prefix them with the pack id (`MF_...`).

## 4. Modules

- Every module is led by a Cortex Code `prompt` block that names the exact database, schema, tables and columns, and says "Don't ask which source to use" where it matters.
- `Expect:` states what the attendee sees, with real numbers from your test install.
- `Check:` ids exist in `checks.ts`; checks test the outcome (rows built, model scored, policy attached), not just that something exists.
- Governance modules copy the data into `AIHOL.GOVERNANCE` and protect the copy (masking, row access), then show it as `AIHOL_RESTRICTED` with `USE SECONDARY ROLES NONE`.
- Agents: copy retail's `RT-AI1` (a Cortex Analyst tool on the pack's semantic view, plus a function tool). SQL functions can't refer to their argument as `FUNC.ARG`: name arguments so they don't clash with column names.
- A module that needs another module's output names it in **Prerequisites**, has a `PREREQS` check, a Fast-forward script, and a first step that points to the **Fast-forward** button (see retail `RT-AI1`).

## 5. Prove it on a test account

On a test account (a connection you name, which already has the platform's test install):

```bash
bash setup/tools/stage_local_industries.sh <connection> <id>
snow sql -c <connection> --role AIHOL_ADMIN --warehouse AIHOL_WH -q "CALL AIHOL.LAB.INSTALL_INDUSTRY('<id>')"
snow sql -c <connection> --role AIHOL_ADMIN --warehouse AIHOL_WH -q "SELECT * FROM AIHOL.LAB.INDUSTRY_STATUS WHERE INDUSTRY = '<id>'"
```

Then run every answer key (`snow sql ... --enable-templating NONE -f <file>`), then every check in `checks.ts` against the result, and fix until all pass. Check row counts and that planted signals show up. Record the measured minutes per step in `industry.json` `install`.

Finally: `cd lab-companion && node scripts/sync-content.mjs` (must list the pack with no problems) and `python3 tools/check_repo.py`.

## 6. Add an executive demo

`demo/demo.json` (6 to 8 stops) plus `generate/05_demo.sql`, named in `industry.json` as `"install": {"demo": "generate/05_demo.sql"}` (not as an install step). See retail `industries/rt/demo/`.

- The script builds `DEMO_` tables in `AIHOL_DEMO.<ID>` from the pack's own tables, with no AI calls, so the numbers match the labs. It runs as its own task after the pack install (`LAB.INSTALL_INDUSTRY_DEMO`).
- Each stop: `id`, `title`, a 2 or 3 line `story` for a leader, one read-only `sql` that reads only `AIHOL_DEMO.<ID>.*`, a `view` (`kpi`, `table`, `bar`, `line` or `points`), `took` (module codes) and `outcome`. Percent values are fractions (0.25 shows as 25%).
- A use case can end on a stop: `"demo": {"stop": "<stop id>"}`.
- Prove every stop returns rows as `AIHOL_PARTICIPANT` with `USE SECONDARY ROLES NONE`.

## 7. Validate and publish the pack in its own repo

```bash
python3 tools/validate_pack.py <id>      # the pack contract, plus the whole content build
python3 tools/publish_industry.py <id> --repo <owner>/agentic_hol_<name>          # build in /tmp/publish/
python3 tools/publish_industry.py <id> --repo <owner>/agentic_hol_<name> --push   # commit and push
```

The industry repo is the framework at the committed engine HEAD plus `industries/<id>/` only. Its `INSTALL.sql` installs that one industry. Never edit it by hand: change the engine or pack and publish again. `--push` needs the GitHub repo to exist (the tool never creates one).

For a combined install (hackathon), the engine stays `HOL_REPO` and each pack's repo is listed:

```bash
python3 dataops-integration/hol_event.py create <slug> ... --industries rt,hc \
    --industry-repo rt=https://github.com/<owner>/agentic_hol_retail.git
# commit and push dataops-integration/events/<slug>.json before the build date
```

or, without DataOps, `HOL_INDUSTRIES=rt,hc HOL_INDUSTRY_REPOS='{"rt":"https://github.com/<owner>/agentic_hol_retail.git"}' bash setup/provision_account.sh <conn>`. The account gets `AIHOL_SETUP.PUBLIC.IND_<ID>` per repo (`LAB.CONNECT_INDUSTRY_REPOS`), and the installer, demo builder, Fast-forwards and `LOAD_CONTENT` read each pack from its own repo (`LAB.PACK_SOURCE`), falling back to the engine's `industries/<id>/`. Private repos need the account secret `AIHOL_SETUP.PUBLIC.GITHUB_PAT`.
