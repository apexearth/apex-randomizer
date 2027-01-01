#!/bin/bash
# Fights every rolled land unit against normal units bought with the same metal. Results: .run/duels.txt (read by tools/strength.py)
# Usage: tools/duels.sh [engines at once]
cd "$(dirname "$0")/.."; J=${1:-3}; mkdir -p .run/duels; rm -f .run/duels/*.txt
one() { # name setup metal
  echo "SL_SETUP = \"$2\"" > dist/$1.lua
  python tools/play.py $1 --lua dist/$1.lua dist/slot1.lua dist/slot2.lua dist/slot3.lua dist/slot4.lua dist/slot5.lua test/refs.lua --widget test/duel.lua --opt experimentallegionfaction=1 experimentalextraunits=1 deathmode=neverend sltest_mass=$3 --timeout 400 --speed 120
  grep -hoE "SLDUEL [0-9]+\.[0-9].*" .run/$1/infolog.txt | sed "s/^SLDUEL/$2 $3/" > .run/duels/$1.txt
}
N=SL1.3.40.0.0.0.0.10.12.3.2.31; W=SL1.3.40.100.60.60.80.40.10.3.2.31; M=SL1.3.40.40.40.40.40.25.10.3.2.31
n=0
for r in "$N.duel-n1 100" "$N.duel-n2 100" "$N.duel-n1 160" "$N.duel-n2 160" "$W.duel-w1 100" "$W.duel-w2 100" "$W.duel-w3 100" "$W.duel-w4 100" "$M.duel-m1 100" "$M.duel-m2 100" "$M.duel-m3 100" "$M.duel-m4 100"; do
  n=$((n+1)); one duel$n $r & sleep 3
  while [ $(jobs -rp | wc -l) -ge $J ]; do wait -n; done
done
wait; cat .run/duels/*.txt > .run/duels.txt; wc -l < .run/duels.txt
