#!/bin/bash
cd /workspace/request-project
export OMP_NUM_THREADS=1
while [ ! -f logs/queue2.done ]; do sleep 60; done
python3 -m pennylane_cmt.run_cone --exp 2 --cone-matched --samples 150 --jobs 8 \
        > logs/cone_c2_conematched.log 2>&1
python3 -m pennylane_cmt.run_cone --exp 1 > logs/cone_c1_rerun.log 2>&1
echo DONE > logs/queue3.done
