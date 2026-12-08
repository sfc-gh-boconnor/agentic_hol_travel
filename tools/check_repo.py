#!/usr/bin/env python3
"""Repo hygiene checks, run before every commit and in CI:

  python3 tools/check_repo.py

1. No data: no CSV/Parquet/media files, and no non-text file over 200 KB. Everything the lab
   needs is generated in the account at install (industries/<id>/generate/). The banking pack's prebuilt files live in
   the separate repo sfc-gh-boconnor/agentic_hol_data (fetched as AIHOL_SETUP.PUBLIC.DATA_REPO).
2. No secrets: no private keys, and no strings shaped like DataOps/GitHub tokens.
3. No retired platform names (tools/rename_platform.py --check).
Exit code 1 lists every problem.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAX_BINARY = 200 * 1024
DATA_EXT = {".csv", ".gz", ".parquet", ".mp4", ".mov", ".wav", ".mp3", ".xlsx", ".avro", ".orc"}
SKIP = {".git", "node_modules", ".next", "__pycache__", ".venv"}
SECRET = re.compile(r"-----BEGIN (RSA |EC |ENCRYPTED |OPENSSH )?PRIVATE KEY-----|glpat-[A-Za-z0-9_-]{16,}|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}")
# Fixtures that mention the shape of a secret on purpose
SECRET_ALLOW = {"tools/check_repo.py", "lab-companion/__tests__/lib/snowflake.test.ts"}


def files():
    try:  # tracked + untracked-not-ignored when this is a git repo, else everything
        out = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], cwd=ROOT,
                             capture_output=True, text=True, check=True).stdout.split()
        return [ROOT / f for f in out if (ROOT / f).is_file()]
    except (subprocess.CalledProcessError, FileNotFoundError):
        return [p for p in ROOT.rglob("*") if p.is_file() and not (SKIP & set(p.relative_to(ROOT).parts))]


def is_text(p):
    try:
        p.read_text(encoding="utf-8")
        return True
    except (UnicodeDecodeError, OSError):
        return False


def main():
    problems = []
    for p in files():
        rel = p.relative_to(ROOT).as_posix()
        if p.suffix.lower() in DATA_EXT:
            problems.append(f"data file (generate it in the account instead): {rel}")
            continue
        text = is_text(p)
        if not text and p.stat().st_size > MAX_BINARY:
            problems.append(f"binary over 200 KB: {rel} ({p.stat().st_size // 1024} KB)")
        if text and rel not in SECRET_ALLOW and SECRET.search(p.read_text(encoding="utf-8")):
            problems.append(f"looks like a secret (private key or token): {rel}")
    r = subprocess.run([sys.executable, str(ROOT / "tools/rename_platform.py"), "--check"],
                       capture_output=True, text=True)
    if r.returncode:
        problems.append("retired platform names left:\n" + r.stdout.strip())
    if problems:
        print("\n".join(problems))
        sys.exit(f"{len(problems)} problem(s)")
    print("Repo checks passed: no data, no secrets, no retired names")


if __name__ == "__main__":
    main()
