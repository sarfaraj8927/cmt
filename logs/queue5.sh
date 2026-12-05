#!/bin/bash
cd /workspace/request-project
export OMP_NUM_THREADS=1
while [ ! -f logs/queue4.done ]; do sleep 60; done
python3 -m pennylane_cmt.run_cone --exp 6 --samples 200 --jobs 8 > logs/cone_c6.log 2>&1
echo DONE > logs/queue5.done
