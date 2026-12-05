#!/usr/bin/env bash
# Full IQM run of the CMT-QNN experiments.
#
#   ./scripts/run_iqm.sh                              # offline rehearsal on fake:apollo
#   BACKEND=iqm:garnet DRY_RUN=1 ./scripts/run_iqm.sh # cost the session, submit nothing
#   IQM_TOKEN=... BACKEND=iqm:garnet ./scripts/run_iqm.sh
#
# Credentials: IQM Resonance takes an API token in IQM_TOKEN; an on-premises Cocos server takes
# IQM_TOKENS_FILE and IQM_SERVER_URL.  Nothing is written to the repository except results/iqm/.

set -euo pipefail
cd "$(dirname "$0")/.."

BACKEND="${BACKEND:-fake:apollo}"
OUTDIR="${OUTDIR:-results/iqm}"
N="${N:-5}"
LAYERS="${LAYERS:-2}"
SHOTS="${SHOTS:-4096}"
DRAWS="${DRAWS:-24}"
ITERATIONS="${ITERATIONS:-20}"
SEED="${SEED:-0}"

ARGS=(--backend "$BACKEND" --outdir "$OUTDIR" --n "$N" --layers "$LAYERS"
      --shots "$SHOTS" --draws "$DRAWS" --iterations "$ITERATIONS" --seed "$SEED")
[[ "${DRY_RUN:-0}" == "1" ]] && ARGS+=(--dry-run)
[[ "${QUICK:-0}" == "1" ]] && ARGS+=(--quick)
[[ -n "${IQM_SERVER_URL:-}" ]] && ARGS+=(--url "$IQM_SERVER_URL")

echo "== backend =="
python -m cmt_exp.iqm.backend --backend "$BACKEND" | head -40

echo
echo "== self test (offline, fake backend) =="
python -m cmt_exp.selftest --iqm-only

echo
echo "== suite =="
python -m cmt_exp.iqm.run_all "${ARGS[@]}"
