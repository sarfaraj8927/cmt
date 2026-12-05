#!/bin/bash
# Second wave of causal-cone runs: starts when the C2 sweeps have finished.
cd /workspace/request-project
export OMP_NUM_THREADS=1
while pgrep -f "pennylane_cmt\.run_cone " > /dev/null; do sleep 60; done
python3 -m pennylane_cmt.run_cone --exp 3 --samples 60 --jobs 8 > logs/cone_c3.log 2>&1
python3 -m pennylane_cmt.run_cone_conv --validate > logs/c4_val.log 2>&1
python3 -m pennylane_cmt.run_cone_conv --noise 0.0 --epochs 60 --jobs 8 > logs/c4_clean.log 2>&1
python3 -m pennylane_cmt.run_cone_conv --noise 0.10 --epochs 40 --batch 32 --jobs 8 > logs/c4_noisy.log 2>&1
python3 -m pennylane_cmt.run_cone_conv --noise 0.0 --epochs 60 --jobs 8 \
        --dataset pneumoniamnist > logs/c4_clean_pneu.log 2>&1
echo DONE > logs/queue2.done
