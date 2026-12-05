#!/usr/bin/env bash
#SBATCH --job-name=cmt-cuda
#SBATCH --partition=gpu
#SBATCH --gres=gpu:1
#SBATCH --cpus-per-task=8
#SBATCH --mem=64G
#SBATCH --time=12:00:00
#SBATCH --output=logs/cmt-cuda-%j.out
#SBATCH --error=logs/cmt-cuda-%j.err
#
# Submit with:  sbatch scripts/slurm_cuda.sbatch
#
# --require-gpu is deliberate: a node that comes up without a working cuStateVec should fail the
# job rather than spend twelve hours quietly reproducing the CPU numbers.

set -euo pipefail
module load cuda/12.4 || true
source "${CMT_VENV:-$HOME/venvs/cmt}/bin/activate"

cd "${SLURM_SUBMIT_DIR:-$PWD}"
mkdir -p logs results/cuda

nvidia-smi
python -m cmt_exp.cuda.backends --json > "results/cuda/stack_${SLURM_JOB_ID:-local}.json"
python -m cmt_exp.selftest --cuda-only

srun python -m cmt_exp.cuda.run_all \
    --require-gpu \
    --outdir "results/cuda" \
    --n "${N:-8}" --layers "${LAYERS:-4}" \
    --samples "${SAMPLES:-1000}" \
    --widths ${WIDTHS:-8 10 12 14 16 18 20} \
    --trajectories "${TRAJECTORIES:-32}" \
    --epochs "${EPOCHS:-20}" \
    --seed "${SEED:-0}"
