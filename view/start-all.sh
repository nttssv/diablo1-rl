#!/bin/bash
# Start everything inside the container: training, the on-screen AI player, and the dashboard.
# Usage: start-all.sh MODEL [LEVELS] [ENV_RUNNERS]
MODEL=${1:-live1}; LEVELS=${2:-1}; RUNNERS=${3:-16}
ARCH=cnn3; EMB=128
source /root/venv/bin/activate
cd /root/devel/DevilutionX-AI/ai
echo "$MODEL" > /tmp/dashboard-model

# 1. virtual screen and browser bridge (port 6080)
pgrep -x Xvfb >/dev/null || (Xvfb :1 -screen 0 800x600x24 -nolisten tcp >/tmp/xvfb.log 2>&1 &)
sleep 1
pgrep -x x11vnc >/dev/null || (x11vnc -display :1 -forever -shared -nopw -quiet -rfbport 5900 >/tmp/x11vnc.log 2>&1 &)
pgrep -x websockify >/dev/null || (websockify --web /usr/share/novnc 6080 localhost:5900 >/tmp/novnc.log 2>&1 &)

# 2. dashboard (port 6006)
pgrep -f "view/server.py" >/dev/null || (python /view/server.py >/tmp/dashboard.log 2>&1 &)

# 3. training (headless, many parallel games)
CONT=""; [ -f models/active/$MODEL/status.pt ] && CONT="--continue"
nohup ./diablo-ai.py train-ai --no-butcher --no-spells --dungeon-level $LEVELS \
   --env Diablo-ClearAllLevels-v17 --cpu --cnn-arch $ARCH --embedding-dim $EMB \
   --env-runners $RUNNERS --frames-per-env-runner 160 --batch-size 2560 --recurrence 32 \
   --frames +20M --save-interval 2 --eval-episodes 16 --log-interval 1 \
   --model $MODEL $CONT > /logs/train-$MODEL.log 2>&1 &

# 4. on-screen player: reloads the newest saved model every 5 minutes
nohup /view/watch-ai.sh $MODEL $ARCH $EMB ${LEVELS%%-*} > /tmp/watch.log 2>&1 &
echo "started: model=$MODEL levels=$LEVELS runners=$RUNNERS"
