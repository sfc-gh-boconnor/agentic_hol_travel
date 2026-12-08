#!/usr/bin/env bash
# Test industry packs before they're published: copy industries/ to a stage in the account and
# point the installer at it (SETUP_CONFIG INDUSTRY_SOURCE). --off goes back to the Git repo.
#   setup/tools/stage_local_industries.sh <connection> [pack ...]
#   setup/tools/stage_local_industries.sh <connection> --off
set -euo pipefail
CONN="${1:?usage: stage_local_industries.sh <connection> [pack ...] | --off}"; shift
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STAGE="AIHOL.LAB.LOCAL_INDUSTRIES"
cfg() { snow sql -c "$CONN" --role AIHOL_ADMIN -q "DELETE FROM AIHOL.LAB.SETUP_CONFIG WHERE KEY = 'INDUSTRY_SOURCE'; $1" > /dev/null; }

if [[ "${1:-}" == "--off" ]]; then
  cfg ""; echo "INDUSTRY_SOURCE cleared: packs install from the Git repo again"; exit 0
fi
PACKS=("$@")
[[ ${#PACKS[@]} -gt 0 ]] || PACKS=($(cd "$ROOT/industries" && ls -d */ | tr -d / | grep -v '^_'))
snow sql -c "$CONN" --role AIHOL_ADMIN -q "CREATE STAGE IF NOT EXISTS $STAGE ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE') COMMENT = 'Industry packs under test (setup/tools/stage_local_industries.sh)'" > /dev/null
for p in "${PACKS[@]}"; do
  [[ "$p" =~ ^[a-z][a-z0-9]*$ && -f "$ROOT/industries/$p/industry.json" ]] || { echo "No pack industries/$p"; exit 1; }
  snow sql -c "$CONN" --role AIHOL_ADMIN -q "REMOVE @$STAGE/industries/$p/" > /dev/null
  (cd "$ROOT" && find "industries/$p" -type f \( -name '*.json' -o -name '*.sql' -o -name '*.md' \) | while read -r f; do
    snow stage copy "$f" "@$STAGE/$(dirname "$f")/" -c "$CONN" --role AIHOL_ADMIN --overwrite > /dev/null
  done)
  echo "Staged industries/$p"
done
cfg "INSERT INTO AIHOL.LAB.SETUP_CONFIG (KEY, VALUE) VALUES ('INDUSTRY_SOURCE', '@$STAGE/');"
echo "INDUSTRY_SOURCE = @$STAGE/ (undo: $0 $CONN --off)"
