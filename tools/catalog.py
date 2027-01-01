"""Turn the unit dump into data/catalog.json and the picture sheet. Usage: catalog.py [.run/dumpall/infolog.txt]
The log: play.py dumpall --lua tools/dump.lua --widget test/quit.lua --opt experimentallegionfaction=1 forceallunits=1"""
import json, os, re, sys
from pathlib import Path
import lupa
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
G = Path(os.environ.get("BAR_ROOT", Path.home() / "AppData/Local/Programs/Beyond-All-Reason")) / "data/games/BAR.sdd"
log = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / ".run/dumpall/infolog.txt"
lua = lupa.LuaRuntime(unpack_returned_tuples=True)


def py(o):
    return {k: py(v) for k, v in o.items()} if lupa.lua_type(o) == "table" else o


D = {}
for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
    m = re.search(r"SLDUMP (\w+) (\{.*\})$", line)
    if m:
        D[m[1]] = py(lua.execute("return " + m[2]))
names = json.loads((G / "language/en/units.json").read_text(encoding="utf-8"))["units"]["names"]
num = lambda v, d=0: float(v) if v not in (None, "") else d
true = lambda v: v in (True, 1, "true", "1", 1.0)
KIND = {"Cannon": "Cannon", "EmgCannon": "Cannon", "LaserCannon": "Laser", "BeamLaser": "Beam", "MissileLauncher": "Missile", "StarburstLauncher": "Rocket",
        "LightningCannon": "Lightning", "Flame": "Flame", "AircraftBomb": "Bomb", "TorpedoLauncher": "Torpedo"}
side = lambda n: n[:3] if n[:3] in ("arm", "cor", "leg") else None
sub = lambda d, k: d.get(k) or {}
lst = lambda t: [t[k] for k in sorted(t, key=lambda x: int(x))] if t else []
tech = lambda d: int(num(sub(d, "customparams").get("techlevel"), 1))


def weapons(d):
    """The unit's weapons by slot, usable ones only."""
    wd = {k.lower(): v for k, v in sub(d, "weapondefs").items()}
    out = []
    for i in sorted(sub(d, "weapons"), key=int):
        w = d["weapons"][i]; w0 = wd.get(str(w.get("def", "")).lower())
        if not w0: continue
        cp = sub(w0, "customparams"); t = w0.get("weapontype", "Cannon")
        if cp.get("bogus") or t not in KIND or true(w0.get("stockpile")) or true(w0.get("commandfire")) or num(w0.get("interceptor")) or num(w0.get("targetable")): continue
        dm = sub(w0, "damage"); aa = "VTOL" in str(w.get("onlytargetcategory", "")).upper().split()
        dmg = max(num(dm.get("default")), num(dm.get("vtol")) if aa else 0)
        n = num(w0.get("burst"), 1) * num(w0.get("projectiles"), 1)
        if t == "BeamLaser" and num(w0.get("beamtime"), 1) and not true(w0.get("beamburst")): n = num(w0.get("projectiles"), 1)
        dps = dmg * n / max(num(w0.get("reloadtime"), 1), 0.034)
        if dps < 1 or num(w0.get("range")) < 40: continue
        out.append(dict(slot=int(i), d=w["def"].lower(), t=KIND[t], r=num(w0["range"]), dps=dps, aa=aa, emp=true(w0.get("paralyzer")), drone="carried_unit" in cp))
    return out


scripts = {p.relative_to(G / "scripts").as_posix().lower(): p for p in (G / "scripts").rglob("*") if p.suffix.lower() in (".cob", ".lua")}


# Seen in the game to stay silent with a borrowed gun (tools/combat.sh).
OWN_GUN = {"corakt4", "armpshipt3"}

def cannot_aim(d, k, slots):
    """The engine lets a gun fire only when the body's script answers its aiming call. Bombers have none: bombs don't ask."""
    if any(w.get("weapontype") == "AircraftBomb" for w in sub(d, "weapondefs").values()): return True
    f = scripts.get(str(d.get("script") or f"units/{k}.cob").lower().replace("\\", "/"))
    if not f: print("no script", k); return True
    t = f.read_bytes().decode("latin-1").lower()
    old = {1: "aimprimary", 2: "aimsecondary", 3: "aimtertiary"}
    if f.suffix.lower() == ".lua": return "aimweapon" not in t
    return not all(f"aimweapon{s}\0" in t or old.get(s, "?") + "\0" in t for s in slots)


def move(d):
    c = str(d.get("movementclass", "")).upper()
    return "air" if true(d.get("canfly")) else "hover" if "HOVER" in c else "sea" if re.search("BOAT|SHIP|UW|SUB", c) else "bot" if re.search("BOT|SPIDER|COMMANDER|EPIC|RAPTOR", c) and "TANK" not in c else "tank" if "TANK" in c else c.lower()


# The game's two optional packs: what each adds to labs and builders. 1: Extra Units, 2: Scavengers.
SCAV = {p.stem.lower() for p in (G / "units/scavengers").rglob("*.lua")}
PACK = {}
for n, f in ((2, "scavenger_units_for_players"), (1, "experimental_extra_units")):
    for k in re.findall(r'buildoptions\[[^]]*\] = "(\w+)"', (G / f"unitbasedefs/{f}.lua").read_text(encoding="utf-8")): PACK[k] = n
PACK = {k: n for k, n in PACK.items() if k in SCAV and k in D}
factories = {k: d for k, d in D.items() if k not in SCAV and side(k) and d.get("buildoptions") and not num(d.get("speed"))}
made = {}
for f, d in factories.items():
    for o in lst(d["buildoptions"]): made.setdefault(o.lower(), set()).add(f)
rows, skipped = [], []
for k in sorted(D):
    d = D[k]
    if not (side(k) and num(d.get("speed")) and (k in made or k in PACK) and k in names) or true(d.get("builder")): continue
    ws = [w for w in weapons(d)]
    if not ws or true(d.get("kamikaze")): skipped.append(k); continue
    main = max(ws, key=lambda w: w["dps"]); mine = [w for w in ws if w["d"] == main["d"]]
    rows.append(dict(id=k, pk=PACK.get(k, 0), n=names[k], m=round(num(d["metalcost"])), e=round(num(d.get("energycost"))), hp=round(num(d["health"])), sp=round(num(d["speed"]), 1), mv=move(d), t=tech(d),
                     w="Stun" if main["emp"] and main["t"] != "Bomb" else main["t"], wd=main["d"], slots=[w["slot"] for w in mine], r=round(main["r"]), dps=round(sum(w["dps"] for w in mine), 1), aa=int(main["aa"]), gun=int(not main["drone"]), drone=int(any(w["drone"] for w in ws)), na=int(k in OWN_GUN or cannot_aim(d, k, [w["slot"] for w in mine])),
                     sub=int(str(d.get("movementclass", "")).upper().startswith("UBOAT")), mc=str(d.get("movementclass", "")).upper(), pic=str(d.get("buildpic") or k + ".dds")))
labs = [dict(id=k, n=names.get(k, k), t=tech(d), mv=(lambda mv: max(set(mv), key=mv.count))([move(D[o.lower()]) for o in lst(d["buildoptions"]) if o.lower() in D] or ["bot"]),
             m=round(num(d["metalcost"])), wt=num(d.get("workertime")), opts=[o.lower() for o in lst(d["buildoptions"])], pic=str(d.get("buildpic") or k + ".dds")) for k, d in sorted(factories.items()) if k in names]
extra = [dict(id=k, n=names[k], pic=str(D[k].get("buildpic") or k + ".dds")) for k in ("armcom", "corcom", "legcom", "armck", "corck", "legck", "armack", "corack", "legack") if k in D]
# Each lab's main constructor, everything those constructors build, and every body a constructor could wear.
low = lambda t: [o.lower() for o in lst(t)]
MAIN = {}
for l in labs:
    b = [o for o in l["opts"] if re.fullmatch(r"...(a?c[kva]|ch|cs|csa|navyconship|spcon|acsub|anavyconsub)", o)]
    if b: l["con"] = MAIN[l["id"]] = b[0]
known = {u["id"] for u in rows}
# What a lab makes that is neither reinvented nor a builder: transports, radar, spies. They stay as they are.
for l in labs: l["help"] = [names[o] for o in l["opts"] if o in D and o in names and not true(D[o].get("builder")) and o not in known]
first = {o for l in labs if l["t"] < 2 and "con" in l for o in low(D[l["con"]]["buildoptions"])}


def job(d, k):
    """What a building is for: one letter."""
    cp = sub(d, "customparams"); ws = [w for w in sub(d, "weapondefs").values() if not sub(w, "customparams").get("bogus")]; g = str(cp.get("unitgroup", ""))
    if num(d.get("extractsmetal")): return "m"
    if num(cp.get("energyconv_capacity")): return "c"
    if true(d.get("builder")): return "n"
    if g == "antinuke" or any(num(w.get("interceptor")) == 1 and w.get("weapontype") != "Shield" for w in ws): return "k"
    if num(d.get("energymake")) > 19 or num(d.get("windgenerator")) or num(d.get("tidalgenerator")) or num(d.get("energyupkeep")) < 0: return "e"
    if any(w.get("weapontype") == "Shield" for w in ws): return "u"
    if "juno" in k or cp.get("istargetingupgrade") or num(d.get("seismicdistance")): return "u"
    if any(true(w.get("stockpile")) for w in ws) and g in ("nuke", "emp", "weapon"): return "b" if num(d["metalcost"]) > 1000 else "g"
    if g == "explo" or true(d.get("kamikaze")): return "w"
    if ws and any("VTOL" in str(w.get("onlytargetcategory", "")).upper().split() for w in sub(d, "weapons").values()) and not weapons_ground(d): return "a"
    if weapons(d): return "t" if all(w["t"] == "Torpedo" for w in weapons(d)) else "g"
    if num(d.get("energystorage")) > 1000 or num(d.get("metalstorage")) > 500: return "s"
    if num(d.get("radardistance")) > 1000: return "r"
    if true(cp.get("neutral_when_closed")) or not (num(d.get("radardistance")) or num(d.get("sonardistance")) or num(d.get("radardistancejam")) or cp.get("istargetingupgrade")) and not ws: return "w"
    return "u"


def weapons_ground(d): return any(not w["aa"] for w in weapons(d))


def does(d, j):
    cp = sub(d, "customparams"); o = {}
    if j == "m": o["out"] = round(num(d.get("extractsmetal")) * 1000, 1)
    if j == "c": o["out"] = round(num(cp.get("energyconv_capacity"))); o["eff"] = num(cp.get("energyconv_efficiency"))
    if j == "s": o["out"] = round(max(num(d.get("energystorage")), num(d.get("metalstorage"))))
    if j == "n": o["out"] = round(num(d.get("workertime"))); o["r"] = round(num(d.get("builddistance")))
    if j == "e": o["out"] = round(max(0, num(d.get("energymake"))) + max(0, -num(d.get("energyupkeep"))))
    if j in "ru": o["r"] = round(max(num(d.get(x)) for x in ("radardistance", "radardistancejam", "sonardistance", "seismicdistance")) if not cp.get("shield_radius") else num(cp["shield_radius"]))
    ws = weapons(d)
    if j in "gat" and ws and not any(true(w.get("stockpile")) for w in sub(d, "weapondefs").values()):
        main = max(ws, key=lambda w: w["dps"]); mine = [w for w in ws if w["d"] == main["d"]]
        o.update(slots=[w["slot"] for w in mine], w="Stun" if main["emp"] else main["t"], r=round(main["r"]), dps=round(sum(w["dps"] for w in mine)), high=int(any("_high" in w["d"] for w in ws)))
    return o


builds = []
for k in sorted({o for l in labs if "con" in l for o in low(D[l["con"]]["buildoptions"])}) + sorted((k for k in PACK), key=lambda k: (PACK[k], k)):
    d = D.get(k)
    if not d or num(d.get("speed")) or d.get("buildoptions") or k not in names: continue
    j = job(d, k); cp = sub(d, "customparams"); geo = "geo" in str(d.get("yardmap", "")).lower() or bool(cp.get("geothermal"))
    free = j == "e" and not (geo or num(d.get("windgenerator")) or num(d.get("tidalgenerator")))
    builds.append(dict(id=k, pk=PACK.get(k, 0), n=names[k], m=round(num(d["metalcost"])), e=round(num(d.get("energycost"))), t=1 if k in first else 2, j=j, wet=int(num(d.get("minwaterdepth")) > 0 or k[3:5] == "uw"), free=int(free), hp=round(num(d.get("health"))), **does(d, j), pic=str(d.get("buildpic") or k + ".dds")))
# What no builder may lose: the plain power source of its tier, and everything no other building stands in for.
for b in builds:
    same = [x for x in builds if x["free"] and x["id"][:3] == b["id"][:3] and x["t"] == b["t"] and x["wet"] == b["wet"] and not x["pk"]]
    b["must"] = int(not b["pk"] and (b["j"] in "mcnksrw" or bool(b["free"]) and b["m"] == min(x["m"] for x in same)))
for b in builds:   # at sea the tide is the plain power source
    if b["j"] == "e" and b["wet"] and num(D[b["id"]].get("tidalgenerator")): b["must"] = 1
    b.pop("free")
bodies = []


def can_build(d, k):
    """A body only starts work when its script answers StartBuilding."""
    f = scripts.get(str(d.get("script") or f"units/{k}.cob").lower().replace("\\", "/"))
    return bool(f) and "startbuilding" in f.read_bytes().decode("latin-1").lower()


for k in sorted(D):
    d = D[k]
    if not (side(k) and k in names and true(d.get("builder")) and num(d.get("speed")) and num(d.get("workertime")) >= 40) or re.search("lvl|assistdrone|com$|comcon|comnew|comt2|comoff|comecon|spy|mlv|corvac|decom", k) or not can_build(d, k): continue
    if k not in made and not any(k in low(x.get("buildoptions")) for x in factories.values()): continue
    if move(d) == "sea" and not low(d.get("buildoptions")): continue
    if num(d["metalcost"]) > 1300 or any(sub(w, "customparams").get("carried_unit") for w in sub(d, "weapondefs").values()): continue
    bodies.append(dict(id=k, n=names[k], m=round(num(d["metalcost"])), e=round(num(d.get("energycost"))), hp=round(num(d["health"])), sp=round(num(d["speed"]), 1), wt=round(num(d["workertime"])), mv=move(d), builds=[o for o in low(d.get("buildoptions")) if o in {b["id"] for b in builds}] if k in MAIN.values() else [], pic=str(d.get("buildpic") or k + ".dds")))
pics = {p.name.lower(): p for p in (G / "unitpics").rglob("*") if p.is_file()}
S, C = 128, 20; allp = rows + labs + extra + builds + bodies; R = -(-len(allp) // C); sheet = Image.new("RGB", (C * S, R * S))
for i, r in enumerate(allp):
    p = pics.get(Path(r.pop("pic").lower().replace("\\", "/")).name) or pics.get(r["id"] + ".dds")
    r["i"] = i
    if p: sheet.paste(Image.open(p).convert("RGB").resize((S, S), Image.LANCZOS), (i % C * S, i // C * S))
    else: print("no picture", r["id"])
cons = {o: names[o] for l in labs for o in l["opts"] if o in D and true(D[o].get("builder")) and num(D[o].get("speed")) and o in names}
(ROOT / "data").mkdir(exist_ok=True); sheet.save(ROOT / "data/units.webp", quality=80)
(ROOT / "data/catalog.json").write_text(json.dumps(dict(cols=C, rows=R, units=rows, labs=labs, extra=extra, cons=cons, builds=builds, bodies=bodies), separators=(",", ":")), encoding="utf-8")
from collections import Counter
print(len(D), "units dumped;", len(rows), "bodies;", dict(Counter(r["mv"] for r in rows)), dict(Counter(r["w"] for r in rows)))
print("skipped", skipped)
for l in labs: print(l["id"], l["n"], "t", l["t"], l["mv"], l["m"], "wt", l["wt"], len(l["opts"]))
print(Counter(r["mc"] for r in rows if r["mv"] != "air"))
