#!/usr/bin/env python3
"""Rename the platform: replace every name in platform.yaml with the values in another file.

  python3 tools/rename_platform.py --to new_platform.yaml [--dry-run]
  python3 tools/rename_platform.py --check          # fail if a known old name is left

Only text files are touched (binary files are skipped). Values are matched as whole names, so
AIHOL never rewrites AIHOL_WH by accident; the longest values go first.
"""
import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG = ROOT / "platform.yaml"
SKIP_DIRS = {".git", "node_modules", ".next", "__pycache__", ".venv"}
# Names the platform has had before; --check fails if any is left
RETIRED = ["BANKING_" + s for s in ("HOL", "WH", "DEMO", "DBT", "SETUP_WH")] + [
    "banking" + s for s in ("-hol-pack", "_hol_pack", "-hol-lab-companion")]  # built so a rename can't rewrite them


def load(path):
    """Minimal reader for platform.yaml (title, then `names:` and `prefixes:` blocks of key: value)."""
    title, blocks, block = None, {"names": {}, "prefixes": {}}, None
    for line in Path(path).read_text().splitlines():
        body = line.split("#", 1)[0].rstrip()
        if not body.strip():
            continue
        if body.startswith("title:"):
            title = body.split(":", 1)[1].strip()
        elif body.rstrip(":") in blocks and body.endswith(":"):
            block = body.rstrip(":")
        elif block and body.startswith("  ") and ":" in body:
            k, v = body.strip().split(":", 1)
            blocks[block][k.strip()] = v.strip()
    if not title or not blocks["names"]:
        sys.exit(f"{path}: needs title and names")
    return title, blocks["names"], blocks["prefixes"]


def text_files():
    for p in ROOT.rglob("*"):
        if p.is_file() and p != Path(__file__).resolve() and not (SKIP_DIRS & set(p.relative_to(ROOT).parts)):
            try:
                yield p, p.read_text(encoding="utf-8")
            except (UnicodeDecodeError, OSError):
                continue


def pattern(value, prefix=False):
    # whole name: not preceded or followed by a letter, digit or underscore. A preceding
    # regex word boundary or escape (backslash + b, n, r or t, as in lab-scope.ts or a test
    # string with \n) still counts as a boundary.
    # A prefix (HOL_U_ of HOL_U_<USER>) only needs the boundary in front.
    tail = "" if prefix else r"(?![A-Za-z0-9_])"
    return re.compile(r"(?:(?<=\\[bnrt])|(?<![A-Za-z0-9_]))" + re.escape(value) + tail)


def rename(pairs, dry_run):
    # pairs: (old, new, is_prefix); longest first so AIHOL_WH is replaced before AIHOL
    pairs = sorted(pairs, key=lambda p: -len(p[0]))
    changed = 0
    for path, text in text_files():
        new = text
        for old, val, is_prefix in pairs:
            new = pattern(old, is_prefix).sub(val, new)
        if new != text:
            changed += 1
            if not dry_run:
                path.write_text(new, encoding="utf-8")
    return changed


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--to", help="platform.yaml-shaped file with the new values")
    ap.add_argument("--from", dest="src", help="old values (default: platform.yaml)")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    if a.check:
        left = []
        for path, text in text_files():
            if path.name == Path(__file__).name:
                continue
            for name in RETIRED:
                if pattern(name).search(text):
                    left.append(f"{path.relative_to(ROOT)}: {name}")
        if left:
            print("\n".join(left[:50]))
            sys.exit(f"{len(left)} retired names left")
        print("No retired names left")
        return
    if not a.to:
        ap.error("--to or --check")
    old_title, old, old_pre = load(a.src or CONFIG)
    new_title, new, new_pre = load(a.to)
    if set(old) != set(new) or set(old_pre) != set(new_pre):
        sys.exit(f"keys differ: {sorted((set(old) ^ set(new)) | (set(old_pre) ^ set(new_pre)))}")
    pairs = [(old[k], new[k], False) for k in old if old[k] != new[k]]
    pairs += [(old_pre[k], new_pre[k], True) for k in old_pre if old_pre[k] != new_pre[k]]
    if old_title != new_title:
        pairs.append((old_title, new_title, False))
    n = rename(pairs, a.dry_run)
    print(f"{'Would change' if a.dry_run else 'Changed'} {n} files ({len(pairs)} names)")
    if not a.dry_run and not a.src:
        CONFIG.write_text(Path(a.to).read_text())


if __name__ == "__main__":
    main()
