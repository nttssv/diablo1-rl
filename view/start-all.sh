#!/bin/bash
# One model: training + on-screen player + dashboard.
# Usage: start-all.sh MODEL [LEVELS] [ENV_RUNNERS]
MODEL=${1:-live1}; LEVELS=${2:-1}; RUNNERS=${3:-16}
source /view/common.sh
echo "$MODEL|PPO, cnn3|cnn3|128" > /tmp/dashboard-models
echo "$MODEL" > /tmp/viewer-model
start_services
train $MODEL 8 --dungeon-level $LEVELS --cnn-arch cnn3 --embedding-dim 128 \
   --env-runners $RUNNERS --frames-per-env-runner 160 --batch-size 2560 --recurrence 32 \
   --frames +20M --eval-episodes 16 --eval-env-runners 8
start_viewer ${LEVELS%%-*}
echo "started: model=$MODEL levels=$LEVELS runners=$RUNNERS"
