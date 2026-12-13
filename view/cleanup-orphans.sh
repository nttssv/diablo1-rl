#!/bin/bash
# Kill leftover worker and game processes whose training or player parent has died.
# A live run is a main python process (parent pid 1 or a shell) with children; an orphan
# is a worker or game that was re-parented to pid 1 after its main process was killed.
for pid in $(pgrep -f "diablo-ai.py" ; pgrep -x devilutionx); do
  ppid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')
  [ "$ppid" = "1" ] || continue
  # a main process has children of its own; an orphan does not
  if [ -z "$(pgrep -P "$pid")" ]; then kill -9 "$pid" 2>/dev/null; fi
done
