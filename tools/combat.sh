#!/bin/bash
# Every unit of one seed shoots at its own target, on land and at sea; misses get a second try alone (test/retry.lua).
# Usage: tools/combat.sh SETUPCODE
cd "$(dirname "$0")/.."; echo "SL_SETUP = \"$1\"" > dist/combat.lua
S="dist/combat.lua dist/slot1.lua dist/slot2.lua dist/slot3.lua dist/slot4.lua dist/slot5.lua test/targets.lua"; O="experimentallegionfaction=1 experimentalextraunits=1 deathmode=neverend"
SEA="--map Nine_Metal_Islands_V1"
for i in 1 2 3; do python tools/play.py land$i --lua $S --widget test/combat.lua --opt $O sltest_part=$i:3 --timeout 300 --speed 60 & sleep 1; done
python tools/play.py sea --lua $S --widget test/combat.lua --opt $O sltest_sea=1 $SEA --timeout 300 --speed 60 &
wait
names() { cat $1 | grep "SLHIT NONE" | sed 's/.*SLHIT NONE [^ ]* dmg [-0-9]* \([^ ]*\).*/\1/' | paste -sd:; }
cat .run/land[123]/infolog.txt .run/sea/infolog.txt | grep "SLCOMBAT done" | sed 's/.*SLCOMBAT //'
python tools/play.py land-again --lua $S --widget test/retry.lua --opt $O sltest_names=$(names ".run/land1/infolog.txt .run/land2/infolog.txt .run/land3/infolog.txt") --timeout 200 --speed 40 &
python tools/play.py sea-again --lua $S --widget test/retry.lua --opt $O sltest_sea=1 sltest_names=$(names .run/sea/infolog.txt) $SEA --timeout 110 --speed 40 &
wait
for r in land-again sea-again; do grep -h "SLRETRY" .run/$r/infolog.txt | sed 's/^[^S]*SLRETRY //'; done
echo finished
