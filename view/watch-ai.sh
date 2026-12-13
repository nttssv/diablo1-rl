#!/bin/bash
# Show one model playing on the virtual screen. The model is named in /tmp/viewer-model
# (the dashboard changes it); the game restarts every 5 minutes to load the newest save.
export DISPLAY=:1
source /root/venv/bin/activate
cd /root/devel/DevilutionX-AI/ai
LEVEL=${1:-1}
while true; do
  MODEL=$(cat /tmp/viewer-model 2>/dev/null)
  LINE=$(grep "^$MODEL|" /tmp/dashboard-models 2>/dev/null | head -1)
  ARCH=$(echo "$LINE" | cut -d'|' -f3); EMB=$(echo "$LINE" | cut -d'|' -f4)
  OPTS=$(echo "$LINE" | cut -d'|' -f5)    # game options and task; the default is experiment 1's
  [ -z "$OPTS" ] && OPTS="--no-butcher --no-spells --env Diablo-ClearAllLevels-v17"
  if [ -z "$LINE" ] || [ ! -f "models/active/$MODEL/status.pt" ]; then sleep 5; continue; fi
  # own process group, so the player, its workers and its game can all be stopped together
  setsid ./diablo-ai.py play-ai --gui --real-time --enable-animation $OPTS \
     --dungeon-level $LEVEL --cpu --cnn-arch $ARCH --embedding-dim $EMB \
     --model $MODEL --episodes 1000 > /tmp/playai.log 2>&1 &
  PID=$!
  echo $PID > /tmp/viewer-pid
  # In graphics mode the game opens on its main menu: press Enter until the dungeon loads
  for i in $(seq 1 10); do sleep 2; xdotool key --clearmodifiers Return 2>/dev/null; done
  # Play for 5 minutes (or until stopped from the dashboard), then stop this game only
  for i in $(seq 1 280); do kill -0 $PID 2>/dev/null || break; sleep 1; done
  kill -TERM -- -$PID 2>/dev/null; sleep 3
  kill -KILL -- -$PID 2>/dev/null; sleep 1
  /view/cleanup-orphans.sh
  rm -rf /tmp/diablo-run-0-$PID-*
done
