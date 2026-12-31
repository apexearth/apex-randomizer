#!/bin/bash
# Does every odd constructor of a seed really build? Usage: tools/crew.sh SETUPCODE [sea]
cd "$(dirname "$0")/.."; echo "SL_SETUP = \"$1\"" > dist/crew.lua
N=crew$2; X=; [ "$2" = sea ] && X="sltest_sea=1 --map Nine_Metal_Islands_V1"
python tools/play.py $N --lua dist/crew.lua dist/slot1.lua dist/slot2.lua dist/slot3.lua dist/slot4.lua test/rich.lua --widget test/crew.lua test/probe2.lua --opt experimentallegionfaction=1 deathmode=neverend $X --timeout 200 --speed 100
grep -h "SLCREW\|Error in\|Error (" .run/$N/infolog.txt | sed 's/^\(\[[^]]*\]\)*//' | cut -c1-230
