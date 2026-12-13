#!/bin/bash
# Show the AI playing on the virtual screen, restarting every 5 minutes to load the newest model.
# Usage: watch-ai.sh MODEL ARCH EMB [LEVEL]
MODEL=$1; ARCH=${2:-cnn3}; EMB=${3:-128}; LEVEL=${4:-1}
export DISPLAY=:1
source /root/venv/bin/activate
cd /root/devel/DevilutionX-AI/ai
while true; do
  if [ ! -f models/active/$MODEL/status.pt ]; then sleep 10; continue; fi
  ./diablo-ai.py play-ai --gui --real-time --enable-animation --no-butcher --no-spells \
     --dungeon-level $LEVEL --cpu --cnn-arch $ARCH --embedding-dim $EMB \
     --env Diablo-ClearAllLevels-v17 --model $MODEL --episodes 1000 > /tmp/playai.log 2>&1 &
  PID=$!
  echo $PID > /tmp/viewer-pid
  # In graphics mode the game opens on its main menu: press Enter until the dungeon loads
  for i in $(seq 1 10); do sleep 2; xdotool key --clearmodifiers Return 2>/dev/null; done
  # Play for 5 minutes (or until the player exits), then stop this game only
  for i in $(seq 1 280); do kill -0 $PID 2>/dev/null || break; sleep 1; done
  kill $PID 2>/dev/null; sleep 2
  pkill -f "diablo-run-0-$PID-" 2>/dev/null
  sleep 2
done
