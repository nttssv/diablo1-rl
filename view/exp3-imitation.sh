#!/bin/bash
# Experiment 3: does learning from demonstrations beat learning from scratch?
# Task: find a marked goal tile on dungeon level 1 with no monsters (the scripted bot that
# plays the demonstrations cannot fight, so the task has no monsters for both models).
#   exp3-il   imitation learning: copy the bot's moves from recorded games
#   exp3-ppo  PPO from scratch on the same task (the control)
# Usage (inside the container): /view/exp3-imitation.sh
source /view/common.sh
GAME="--no-monsters --harmless-barrels --env Diablo-FindRandomGoal-v0"
NET="--cnn-arch cnn3 --embedding-dim 128 --recurrence 32"

printf '%s\n' "exp3-il|Bắt chước|cnn3|128|$GAME" "exp3-ppo|PPO từ đầu|cnn3|128|$GAME" > /tmp/dashboard-models
echo exp3-il > /tmp/viewer-model
start_services

# 1. Record 5,000 games played by the bot (skipped if already recorded)
if [ ! -f models/active/exp3-il/demos.pkl ]; then
  ./diablo-ai.py demos-il $GAME --dungeon-level 1 --model exp3-il --for-training \
     --episodes 5000 --env-runners 8 --save-interval 50 --cpu > /logs/demos-exp3-il.log 2>&1
  /view/cleanup-orphans.sh
fi

# 2. Imitation learning, phase 1: train the policy to choose the bot's move
OMP_NUM_THREADS=5 nohup ./diablo-ai.py train-il $GAME $NET --dungeon-level 1 --model exp3-il \
   --phase1 --env-runners 8 --batch-size 8 --lr 0.001 --frames 5M \
   --val-episodes 32 --val-interval 10 --seed 0 --cpu --continue > /logs/train-exp3-il.log 2>&1 &

# 3. The control: PPO from scratch, same network and settings as experiment 1
TRAIN_OPTS="$GAME" train exp3-ppo 4 --algo ppo --batch-size 2560 --epochs 4 $NET \
   --dungeon-level 1 --env-runners 8 --frames-per-env-runner 320 --lr 0.001 --seed 0 \
   --frames +20M --eval-episodes 8 --eval-env-runners 4

start_viewer 1
