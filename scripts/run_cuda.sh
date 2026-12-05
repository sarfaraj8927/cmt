#!/usr/bin/env bash
# Full CUDA run of the CMT-QNN experiments.
#
#   ./scripts/run_cuda.sh                 # publication sizes on whatever hardware is present
#   QUICK=1 ./scripts/run_cuda.sh         # smoke run, a few minutes
#   REQUIRE_GPU=1 ./scripts/run_cuda.sh   # fail instead of silently falling back to the CPU
#
# Results land in results/cuda/ , one JSON per experiment plus run_summary.json, each stamped with
# the git commit, the library versions and the GPU it ran on.

set -euo pipefail
cd "$(dirname "$0")/.."

OUTDIR="${OUTDIR:-results/cuda}"
N="${N:-8}"
LAYERS="${LAYERS:-4}"
SAMPLES="${SAMPLES:-400}"
WIDTHS="${WIDTHS:-8 10 12 14 16}"
EPOCHS="${EPOCHS:-15}"
TRAJECTORIES="${TRAJECTORIES:-16}"
SEED="${SEED:-0}"

ARGS=(--outdir "$OUTDIR" --n "$N" --layers "$LAYERS" --samples "$SAMPLES"
      --widths $WIDTHS --epochs "$EPOCHS" --trajectories "$TRAJECTORIES" --seed "$SEED")
[[ "${QUICK:-0}" == "1" ]] && ARGS+=(--quick)
[[ "${REQUIRE_GPU:-0}" == "1" ]] && ARGS+=(--require-gpu)

echo "== stack =="
python -m cmt_exp.cuda.backends || true

echo
echo "== self test =="
python -m cmt_exp.selftest --cuda-only

echo
echo "== suite =="
python -m cmt_exp.cuda.run_all "${ARGS[@]}"
