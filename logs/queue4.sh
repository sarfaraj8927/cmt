#!/bin/bash
cd /workspace/request-project
export OMP_NUM_THREADS=1
while [ ! -f logs/queue3.done ]; do sleep 60; done
python3 -m pennylane_cmt.run_cone_conv --noise 0.10 --epochs 40 --batch 32 --jobs 8 \
        --readout z0_nobias > logs/c4_noisy_z0.log 2>&1
python3 -m pennylane_cmt.run_cone_conv --noise 0.05 --epochs 40 --batch 32 --jobs 8 \
        --readout z0_nobias > logs/c4_noisy05_z0.log 2>&1
python3 -m pennylane_cmt.run_cone_conv --noise 0.0 --epochs 40 --batch 32 --jobs 8 \
        --readout z0_nobias > logs/c4_clean_z0.log 2>&1
echo DONE > logs/queue4.done
