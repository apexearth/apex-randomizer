#!/bin/bash
# Pictures of the served page into .run/. Usage: tools/shots.sh [address]
cd "$(dirname "$0")/.."
A=${1:-http://localhost:8766/}
D=$(cygpath -m "$PWD")
C="C:/Program Files/Google/Chrome/Application/chrome.exe"
shot() { "$C" --headless=new --disable-gpu --user-data-dir="$D/.run/prof$1" --window-size=$2 --virtual-time-budget=6000 --screenshot="$D/.run/page-$1.png" "$3" 2>/dev/null; }
shot top 1440,1100 "$A" &
shot all 1440,5200 "$A#SL1.4.40.40.25.25.30.25.8.2.2.31.zesty-kraken-994" &
shot phone 500,1500 "$A" &
wait
