#!/bin/bash
cd /home/claude
while pgrep -f "v2_all.sh|v2_redo.sh" >/dev/null; do sleep 30; done
echo "again $(date +%T)"; scripts/v2_all.sh
echo AGAINDONE
