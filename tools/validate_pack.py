#!/usr/bin/env python3
"""Check one industry pack (or all) against the pack contract, before publishing it or in CI:

  python3 tools/validate_pack.py rt          # one pack
  python3 tools/validate_pack.py --all       # every pack in industries/

The contract (docs/BUILD_AN_INDUSTRY.md):
  1. Files: industry.json, the core files its paths name (C0, pathways, architecture, platform,
     talking points), use-cases.json, checks.ts, modules/, and every script its install lists.
  2. Codes: every module code carries the pack's codePrefix (banking has none) and is unique.
  3. Checks: every `Check:` id in a module README is defined in the pack's checks.ts.
  4. Fast-forwards: every catchup/catchups.json entry has its .sql, and every module it names exists.
  5. Demo: a demo/demo.json needs install.demo, and install.demo needs a demo.json.
  6. No data files, binaries over 200 KB or secrets inside the pack (as tools/check_repo.py).
  7. Content: the whole content build passes (lab-companion/scripts/sync-content.mjs --check),
     which also checks use cases, platform chips and every demo stop's SQL.
Exit code 1 lists every problem.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_repo import DATA_EXT, MAX_BINARY, SECRET, is_text  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
INDUSTRIES = ROOT / "industries"
DEFAULTS = {
    "talkingPoints": "core/C2_data_product_tour.md", "architecture": "core/architecture.json",
    "platform": "core/platform.json", "pathways": "core/pathways.json", "vignettes": "modules",
    "catchups": "catchup", "useCases": "use-cases.json", "checks": "checks.ts",
}
CHECK_LINE = re.compile(r"^\s*(?:[-*]\s*)?Check:\s*`?([a-z0-9_]+)`?", re.M)
CHECK_ID = re.compile(r"""\bid:\s*["']([a-z0-9_]+)["']""")
CODE_LINE = re.compile(r"^#\s*([A-Z0-9]+-[A-Z]+\d*|[A-Z]+\d*)\b", re.M)


def pack_ids():
    return sorted(p.name for p in INDUSTRIES.iterdir() if (p / "industry.json").is_file() and not p.name.startswith("_"))


def validate(pid):
    problems = []
    pdir = INDUSTRIES / pid
    try:
        meta = json.loads((pdir / "industry.json").read_text())
    except (OSError, json.JSONDecodeError) as e:
        return [f"{pid}: industry.json unreadable: {e}"]
    own = meta.get("paths", {})
    # banking's paths are repo-relative (it still uses the original folders); other packs' are pack-relative
    at = (lambda rel: ROOT / rel) if own else (lambda rel: pdir / rel)
    path = lambda key: at(own.get(key, DEFAULTS.get(key, "")))  # noqa: E731
    say = lambda msg: problems.append(f"{pid}: {msg}")  # noqa: E731

    if meta.get("id") != pid:
        say(f"industry.json id is {meta.get('id')!r}, folder is {pid!r}")
    prefix = meta.get("codePrefix", "")
    if pid != "fs" and not re.fullmatch(r"[A-Z]{2,4}-", prefix):
        say(f"codePrefix must look like 'RT-', got {prefix!r}")

    # 1. files
    for key in ("talkingPoints", "architecture", "platform", "pathways", "useCases", "checks"):
        if not path(key).is_file():
            say(f"missing {path(key).relative_to(ROOT)}")
    core = own.get("core", [["core/C0_README.md", "core/C0_tour.sql"]])
    for pair in core:
        for rel in pair:
            if not at(rel).is_file():
                say(f"missing core file {at(rel).relative_to(ROOT)}")
    mdir = path("vignettes")
    readmes = sorted(mdir.glob("*/README.md")) if mdir.is_dir() else []
    if not readmes:
        say(f"no modules in {mdir.relative_to(ROOT)}/*/README.md")
    install = meta.get("install", {})
    for step in install.get("steps", []):
        script = step.get("script", "")
        if not re.fullmatch(r"generate/[a-z0-9_/-]+\.sql", script) or ".." in script:
            say(f"install step {step.get('name')!r}: bad script path {script!r}")
        elif not (pdir / script).is_file():
            say(f"install step {step.get('name')!r}: missing {script}")
    if pid != "fs" and not install.get("steps"):
        say("install.steps is empty: the pack would generate nothing")

    # 2 and 3. codes and checks
    checks_text = path("checks").read_text() if path("checks").is_file() else ""
    check_ids = set(CHECK_ID.findall(checks_text))
    codes = []
    for r in [at(p[0]) for p in core if at(p[0]).is_file()] + readmes:
        text = r.read_text()
        m = CODE_LINE.search(text)
        if not m:
            say(f"{r.relative_to(ROOT)}: first heading must start with the module code")
            continue
        code = m.group(1)
        codes.append(code)
        if prefix and not code.startswith(prefix):
            say(f"{code}: module codes must start with {prefix}")
        for cid in CHECK_LINE.findall(text):
            if cid not in check_ids:
                say(f"{code}: Check {cid} is not defined in {path('checks').relative_to(ROOT)}")
    for dup in sorted({c for c in codes if codes.count(c) > 1}):
        say(f"module code {dup} is used twice")

    # 4. Fast-forwards
    cdir = path("catchups")
    cmeta_path = cdir / "catchups.json"
    if cmeta_path.is_file():
        for name, c in json.loads(cmeta_path.read_text()).items():
            if not (cdir / f"{name}.sql").is_file():
                say(f"catchups.json names {name} but {name}.sql is missing")
            for m in c.get("modules", []):
                if m not in codes:
                    say(f"catch-up {name}: unknown module {m}")

    # 5. demo
    has_demo = (pdir / "demo" / "demo.json").is_file()
    demo_script = install.get("demo")
    if pid != "fs" and has_demo != bool(demo_script):
        say("demo/demo.json and install.demo go together: add the missing one")
    if demo_script and not (pdir / demo_script).is_file():
        say(f"install.demo: missing {demo_script}")
    if demo_script and any(s.get("script") == demo_script for s in install.get("steps", [])):
        say(f"{demo_script} is install.demo: don't also list it as an install step (it needs the demo schema)")

    # 6. no data or secrets in the pack folder
    for f in pdir.rglob("*"):
        if not f.is_file():
            continue
        rel = f.relative_to(ROOT).as_posix()
        if f.suffix.lower() in DATA_EXT:
            say(f"data file (generate it in the account instead): {rel}")
        elif not is_text(f) and f.stat().st_size > MAX_BINARY:
            say(f"binary over 200 KB: {rel}")
        elif is_text(f) and SECRET.search(f.read_text(encoding="utf-8")):
            say(f"looks like a secret: {rel}")
    return problems


def content_build():
    r = subprocess.run(["node", "scripts/sync-content.mjs", "--check"], cwd=ROOT / "lab-companion",
                       capture_output=True, text=True)
    return [] if r.returncode == 0 else ["content build failed:\n" + (r.stderr or r.stdout).strip()[-3000:]]


def main():
    args = sys.argv[1:]
    if not args:
        sys.exit(__doc__)
    ids = pack_ids() if args == ["--all"] else args
    problems = []
    for pid in ids:
        if not (INDUSTRIES / pid / "industry.json").is_file():
            problems.append(f"{pid}: no pack industries/{pid}/industry.json")
            continue
        problems += validate(pid)
    problems += content_build()
    if problems:
        print("\n".join(problems))
        sys.exit(f"{len(problems)} problem(s)")
    print(f"Pack checks passed: {', '.join(ids)}")


if __name__ == "__main__":
    main()
