# Apex Randomizer

**Set up a game: https://apexearth.github.io/apex-randomizer/**

A seeded unit randomizer for Beyond All Reason. Every lab builds new, invented units: known bodies with other
units' guns, other ways of moving, more or less strength than usual, and special powers. Build menus, constructors and buildings change too: power plants, extractors, towers and the rest.
The page in `docs/` sets it up; the lobby gets a few pasted `!bset tweakdefs…` lines. Nothing to install.
The commander's description shows the seed. Links in it can't be clicked, so the link goes in the lobby's welcome message.
The optional widget only posts seed and link in chat.
Units are never drawn bigger or smaller: lobby settings carry no model files, and the shader's size setting can only be
set by code on each player's computer. Everything has to look right with nothing installed.

| | |
|---|---|
| `src/core.js`, `src/core.lua` | the roll, twice: page and game. Change both, then run `test/same.mjs` |
| `src/units.lua` | turns a rolled unit into a game unit (guns, movement, size, powers) |
| `src/labs.lua` | labs per tier, constructors, build menus, names |
| `site/` | the page; `node tools/build.mjs` writes `docs/` and the lobby slots in `dist/` |
| `widget/apex_randomizer.lua` | optional, one player is enough: posts seed and link in chat |
| `VERSION` | shown at the top of the page; raise it with every release |
| `tools/catalog.py` | rebuilds `data/` from a unit dump after a game update |

## Checks

    python tools/play.py dump --lua tools/dump.lua --widget test/quit.lua --opt experimentallegionfaction=1
    python tools/catalog.py && node tools/build.mjs      # after a game update
    bash tools/page.sh                                   # presses everything on the page
    bash tools/combat.sh SL1.5.30.70.40.60.55.30.10.3.3.15.any-seed   # does every unit hit its target
    python test/fuzz.py 1500                             # random setups: does each one load cleanly
    python tools/play.py NAME --window --lua ... --widget test/menu.lua   # pictures of build menus and icons
    python tools/play.py NAME --peer ...                 # two connected players: same seed, no desync
    node test/same.mjs .run/NAME/infolog.txt             # page and game agree (run with test/probe.lua)

A setup code is `SL1.tiers.power×10.weapons.moves.powers.spread.size×10.perlab.labs.factions.ticks.seed`.
Ticks: 1 mix parts, 2 fair prices, 4 shipyards, 8 colours, 16 Legion, 32 air labs, 64 Extra Units pack, 128 Scavengers pack.

Every lab makes only its own type of unit, has an anti-air unit, and keeps its normal unarmed helpers (transports, radar,
spies). The two packs need the lobby line `!bset experimentalextraunits 1`, which
loads the units of both; the mod stops it from adding their plain versions to labs. (`forceallunits` would also load a
Scavenger copy of every unit in the game.)
Old codes must keep giving the same units: a change to the roll or the catalog needs a new prefix (`SL2`).

Legion parts need the lobby's Legion option (`experimentallegionfaction 1`; the page adds the line). If it is off, the
mod leaves Legion parts out and announces the code it really used, so the link still matches the game.

Games between AIs are recorded and kept in `bar-ai/matches/shuffled-labs`, where the GameView site lists them.

Unit names and pictures come from [Beyond All Reason](https://github.com/beyond-all-reason/Beyond-All-Reason) and belong to its authors.
This is a fan project, not part of the game's own team.
