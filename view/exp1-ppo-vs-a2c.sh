#!/bin/bash
# Experiment 1: PPO against A2C, trained side by side.
# Same network, level, number of games, experience per update, learning rate and seed.
source /view/common.sh
cat > /tmp/dashboard-models <<M
exp1-ppo|PPO|cnn3|128
exp1-a2c|A2C|cnn3|128
M
echo "exp1-ppo" > /tmp/viewer-model
start_services
SHARED="--dungeon-level 1 --cnn-arch cnn3 --embedding-dim 128 --env-runners 8 --frames-per-env-runner 320
        --recurrence 32 --lr 0.001 --seed 0 --frames +20M --eval-episodes 8 --eval-env-runners 4"
train exp1-ppo 4 --algo ppo --batch-size 2560 --epochs 4 $SHARED
train exp1-a2c 4 --algo a2c $SHARED
start_viewer 1
echo "started experiment 1: exp1-ppo, exp1-a2c"
