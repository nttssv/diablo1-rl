#!/bin/bash
# Experiment 3, phase 2: warm up the critic of exp3-il (the policy is frozen).
# Run inside the container, after phase 1 has stopped:
#   docker exec -d dx bash -lc '/view/exp3-phase2.sh'
source /view/common.sh

GAME="--no-monsters --harmless-barrels --env Diablo-FindRandomGoal-v0"
NET="--cnn-arch cnn3 --embedding-dim 128 --recurrence 32"

if pgrep -f "diablo-ai.py [t]rain-il" >/dev/null; then
    echo "train-il is still running; phase 2 not started" >&2
    exit 1
fi

# Keep a copy of the phase 1 result
cp -n "models/active/exp3-il/status.pt" \
      "models/active/exp3-il/status-phase1.pt" 2>/dev/null

echo "=== phase 2 start $(date '+%F %T') ===" >> /logs/train-exp3-il.log
# --frames is a total that includes phase 1 (about 2.3M) => about 1.7M for phase 2
OMP_NUM_THREADS=5 MKL_NUM_THREADS=5 nohup ./diablo-ai.py train-il $GAME $NET \
    --dungeon-level 1 --model exp3-il --phase2 \
    --env-runners 8 --batch-size 8 --lr 0.01 --frames 4M \
    --val-episodes 32 --val-interval 20 --seed 0 --cpu --continue \
    >> /logs/train-exp3-il.log 2>&1 &
