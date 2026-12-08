# Agentic HOL Platform

One platform for Snowflake hands-on labs, AI Innovation Days and hackathons. The engine comes from the Banking HOL pack (Lab Companion, multi-user lab, Fast-forwards, checks, DataOps event hooks); industries plug in as packs.

**Status (Dec 2026): being built.** See the build plan in the source repo (`agentic-hol-platform.plan.md`). What works today is marked below; nothing here is event-ready yet.

## How it fits together

| Part | Where | State |
| --- | --- | --- |
| Engine: Lab Companion app, setup SQL, multi-user lab, catch-ups, checks, content in Snowflake | `lab-companion/`, `setup/`, `core/` | copied from the Banking HOL, renamed |
| Platform names (databases, warehouse, repo, title) | `platform.yaml`, renamed with `tools/rename_platform.py` | built |
| Repo hygiene: no data, no secrets, no retired names | `tools/check_repo.py` | built |
| Industry packs: personas, use cases, architecture, modules, generators | `industries/<id>/` | to build |
| Install-time data, text and asset generation | `industries/<id>/generate/` | to build |
| Teams, judging, 200 attendees in one account | `setup/17*`, `setup/18*`, `setup/19*` | to build |
| Cortex Code skills for SEs: event request, audit, new industry, use cases | `.cortex/skills/` | to build |

## Rules

- **No data in this repo.** Every table, piece of text and asset is generated in the account at install. People are always synthetic.
- **Names live in `platform.yaml`.** To rename the platform: copy it, change the values, `python3 tools/rename_platform.py --to new.yaml`.
- Before committing: `python3 tools/check_repo.py`.

The banking lab content (modules, seeds, demo) is still in its original places while it moves into `industries/fs/`.
