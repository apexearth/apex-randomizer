#!/bin/bash
# Presses every control on the built page in a hidden browser.
cd "$(dirname "$0")/.."
D=$(cygpath -m "$PWD")
python -m http.server 8766 >/dev/null 2>&1 &
S=$!
sleep 1
"C:/Program Files/Google/Chrome/Application/chrome.exe" --headless=new --disable-gpu --user-data-dir="$D/.run/profT" --window-size=1400,1000 --virtual-time-budget=20000 --dump-dom "http://localhost:8766/test/page.html?$RANDOM" 2>/dev/null > .run/page.txt
kill $S
grep -oE '<title>[A-Za-z]+' .run/page.txt
grep -oE '(ok   |FAIL ).*' .run/page.txt | sed 's/<.*//' | cut -c1-220
