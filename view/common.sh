#!/bin/bash
# Shared helpers: start the virtual screen, the browser bridge and the dashboard.
source /root/venv/bin/activate
cd /root/devel/DevilutionX-AI/ai

start_services() {
  pgrep -x Xvfb >/dev/null || (Xvfb :1 -screen 0 800x600x24 -nolisten tcp >/tmp/xvfb.log 2>&1 &)
  sleep 1
  pgrep -x x11vnc >/dev/null || (x11vnc -display :1 -forever -shared -nopw -quiet -rfbport 5900 >/tmp/x11vnc.log 2>&1 &)
  pgrep -x websockify >/dev/null || (websockify --web /usr/share/novnc 6080 localhost:5900 >/tmp/novnc.log 2>&1 &)
  pkill -f "view/server.py" 2>/dev/null; sleep 1
  (python /view/server.py >/tmp/dashboard.log 2>&1 &)
}

start_viewer() {   # start_viewer LEVEL
  pgrep -f "view/watch-ai.sh" >/dev/null || (nohup /view/watch-ai.sh $1 > /tmp/watch.log 2>&1 &)
}

# train NAME THREADS extra-args...   (continues from the last save if there is one)
# TRAIN_OPTS: game options and task; the default is experiment 1's.
train() {
  local name=$1 threads=$2; shift 2
  local cont=""; [ -f models/active/$name/status.pt ] && cont="--continue"
  local opts=${TRAIN_OPTS:---no-butcher --no-spells --env Diablo-ClearAllLevels-v17}
  OMP_NUM_THREADS=$threads nohup ./diablo-ai.py train-ai $opts \
     --cpu --log-interval 1 --save-interval 2 \
     --model $name $cont "$@" > /logs/train-$name.log 2>&1 &
}
