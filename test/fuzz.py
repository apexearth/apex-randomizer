"""Runs the built mod outside the game on the dumped units, over many random setups. Usage: fuzz.py [N] [first setup code, or -] [start at this number]"""
import random, re, sys
from pathlib import Path
import lupa
R = Path(__file__).resolve().parent.parent
N = int(sys.argv[1]) if len(sys.argv) > 1 else 200
FROM = int(sys.argv[3]) if len(sys.argv) > 3 else 0
rows = [m for m in (re.search(r"SLDUMP (\w+) (\{.*\})$", l) for l in (R / ".run/dumpall/infolog.txt").read_text(encoding="utf-8", errors="replace").splitlines()) if m]
sys.path.insert(0, str(R / "tools"))
from play import DATA
G = DATA / "games/BAR.sdd"
JETS = " ".join(re.findall(r'^\t\[?"?([a-z][a-z0-9_]+)"?\]? *= *\{', (G / "luaui/configs/airjet_effects.lua").read_text(encoding="utf-8"), re.M))
slots = [(R / f"dist/slot{i}.lua").read_text(encoding="utf-8") for i in range(1, 6)]
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
run = lua.eval("""function(defs, legion, setup, a, b, c, d, e5)
  local function fix(t) if type(t) ~= 'table' then return t end local o = {} for k, v in pairs(t) do o[tonumber(k) or k] = fix(v) end return o end
  local env = setmetatable({ Spring = { Echo = function() end } }, { __index = _G })
  env.unpack = table.unpack or unpack
  env.UnitDefs = {}
  for k, f in pairs(defs) do if legion or k:sub(1, 3) ~= "leg" then env.UnitDefs[k] = fix(f()) end end
  env.SL_SETUP = setup
  for i, s in ipairs({ a, b, c, d, e5 }) do
    local f, e = load(s, "slot" .. i, "t", env)
    if not f then return e end
    local ok, e = xpcall(f, debug.traceback)
    if not ok then return e end
  end
  -- What must hold in every game.
  -- Energy for each point of damage, by weapon type and range: nobody may pay far more than the dearest such gun of the normal game.
  local function dear(w, least)
    local top = 0; for _, v in pairs(w.damage or {}) do top = math.max(top, tonumber(v) or 0) end
    local e = tonumber(w.energypershot) or 0
    if e < least or (w.customparams or {}).carried_unit or top < 5 then return 0 end
    return e / top / math.max(1, tonumber(w.burst) or 1) / math.max(1, tonumber(w.projectiles) or 1)
  end
  local most = {}
  for _, f in pairs(defs) do for _, w in pairs(fix(f()).weapondefs or {}) do local k = tostring(w.name) .. "|" .. tostring(w.weapontype); most[k] = math.max(most[k] or 0, dear(w, 0)) end end
  local U, bad = env.UnitDefs, {}
  -- Each lab makes only what it is called after, and keeps its unarmed helpers.
  for n, u in pairs(U) do local kind = tostring((u.customparams or {}).i18n_en_humanname):match("^Tier %d+ (%a+ ?%a*)$")
    if kind == "Bot Lab" or kind == "Vehicle Lab" or kind == "Air Lab" or kind == "Shipyard" then
      local aa, ferry = 0, 0
      for _, o in pairs(u.buildoptions) do local x = U[o]; local m = tostring(x.movementclass):upper()
        local is = x.canfly and "Air Lab" or (m:find("BOAT") or m:find("SHIP") or m:find("SUB")) and "Shipyard" or (m:find("HOVER") or m:find("TANK")) and "Vehicle Lab" or "Bot Lab"
        if (x.customparams or {}).sl_key and is ~= kind then bad[#bad + 1] = n .. " (" .. kind .. ") makes " .. o .. ", a " .. is .. " unit" end
        if (tonumber(x.transportcapacity) or 0) > 0 and x.canfly then ferry = ferry + 1 end
        for _, w in pairs(x.weapons or {}) do if tostring(w.onlytargetcategory):upper():find("VTOL") then aa = aa + 1; break end end
      end
      if aa == 0 then bad[#bad + 1] = n .. " has no anti-air" end
      if kind == "Air Lab" and ferry == 0 then bad[#bad + 1] = n .. " has no transport" end
    end
  end
  for n, u in pairs(U) do
    local cp = u.customparams or {}
    if cp.sl_key then
      for _, w in pairs(u.weapons) do local ok; for wn in pairs(u.weapondefs) do if wn:lower() == tostring(w.def):lower() then ok = true end end; if not ok then bad[#bad + 1] = n .. " gun " .. tostring(w.def) end end
      for _, k in ipairs({ "metalcost", "health", "speed", "energycost", "buildtime" }) do local v = u[k]; if not v or v ~= v or v <= 0 or v > 1e8 then bad[#bad + 1] = n .. " " .. k .. " " .. tostring(v) end end
      if cp.evolution_target and not (U[cp.evolution_target] and U[cp.evolution_target].customparams.sl_key) then bad[#bad + 1] = n .. " grows into " .. tostring(cp.evolution_target) end
      for _, w in pairs(u.weapondefs or {}) do
        local ref = w.customparams and w.customparams.speceffect_def
        if ref and not (ref:sub(1, #n + 1) == n .. '_' and u.weapondefs[ref:sub(#n + 2)]) then bad[#bad + 1] = n .. ' split shot ' .. ref end
      end
      if (' JETS '):find(' ' .. n .. ' ', 1, true) and cp.sl_body ~= n then bad[#bad + 1] = n .. ' has the flames of another body' end
      for _, k in ipairs({ "metalcost", "health", "energycost", "buildtime" }) do if tonumber(u[k]) ~= env.SL.nice(tonumber(u[k])) then bad[#bad + 1] = n .. " " .. k .. " not round " .. u[k] end end
      if tonumber(u.speed) >= 10 and tonumber(u.speed) % 1 ~= 0 then bad[#bad + 1] = n .. " speed " .. u.speed end
      for wn, w in pairs(u.weapondefs) do local k = tostring(w.name) .. "|" .. tostring(w.weapontype); if most[k] and dear(w, 5) > most[k] * 1.45 + 0.02 then bad[#bad + 1] = n .. " " .. wn .. " pays " .. dear(w, 5) .. " energy a damage, normally " .. most[k] end end
      if (u.canfly and true or false) ~= (cp.armordef == "vtol") then bad[#bad + 1] = n .. " counts as " .. tostring(cp.armordef) .. " for anti-air guns" end
      if tostring(u.movementclass):find("HOVER") and (tonumber(u.maxwaterdepth) or 0) >= 1 then bad[#bad + 1] = n .. " hovers but counts as a ship" end
      if not tostring(u.movementclass):find("BOAT") and tostring(cp.restrictions_inclusion):find("_nosea_") then bad[#bad + 1] = n .. " is off the water but tagged as a ship" end
      if cp.sl_power == "shield" then
        local s, h = u.weapondefs.slshield.shield, cp.i18n_en_humanname .. " "
        local size = h:find("Aegis ") and 4 or h:find("Dome ") and 3 or h:find("Guardian ") and 2 or 1
        if s.powerregen > (u.health * 0.5 + 105) / 25 then bad[#bad + 1] = n .. " bubble recharges " .. s.powerregen end
        if s.radius ~= cp.shield_radius or u.weapondefs.slshield.range ~= s.radius or size == 4 and s.radius < 400 or size == 3 and s.radius < 320 or size == 2 and s.radius < 170 or s.power ~= env.SL.nice(s.power) then bad[#bad + 1] = n .. " bubble " .. s.radius .. " for " .. h end
      end
      if not cp.i18n_en_tooltip then bad[#bad + 1] = n .. " no description" end
      if u.icontype ~= cp.sl_body then bad[#bad + 1] = n .. ' icon ' .. tostring(u.icontype) end
      if u.canfly and u.movementclass then bad[#bad + 1] = n .. " flies and drives" end
    end
  end
  for n, u in pairs(U) do for wn, w in pairs(u.weapondefs or {}) do local m = w.damage or {}; if (tonumber(m.vtol) or 0) > 2 * (tonumber(m.default) or 0) and tonumber(m.shields) ~= tonumber(m.vtol) then bad[#bad + 1] = n .. " " .. wn .. " cannot hurt a shielded plane" end end end
  local pace = tonumber(setup:match("^SL1" .. ("%.%d+"):rep(15) .. "%.(%d+)%.")) or 100
  if pace ~= 100 then for _, n in ipairs({ "armcom", "corcom", "armsilo", "armamd" }) do local a, b = tonumber(U[n].metalcost), tonumber(fix(defs[n]()).metalcost); local want = n:find("com$") and 1 or 100 / pace
    if math.abs(a / b / want - 1) > 0.06 then bad[#bad + 1] = n .. " costs " .. a .. ", was " .. b .. " at pace " .. pace end end end
  for n, u in pairs(U) do if u.canfly and (u.customparams or {}).sl_key then for _, w in pairs(u.weapondefs or {}) do local r = tonumber(w.range) or 0; if w == u.weapondefs.slgun and w.weapontype ~= "AircraftBomb" and not (w.damage.vtol and tonumber(w.damage.vtol) > 2 * (tonumber(w.damage.default) or 0)) and r > 120 and tonumber(u.cruisealtitude) > r * 0.5 then bad[#bad + 1] = n .. " flies at " .. u.cruisealtitude .. " with range " .. r end end end end
  local kin, reinvented = {}, 0
  for n, u in pairs(U) do
    local cp = u.customparams or {}
    if cp.sl_house then
      reinvented = reinvented + 1
      local say = function(s) bad[#bad + 1] = "building " .. n .. " " .. s end
      local o = fix(defs[n]()); local ocp = o.customparams or {}
      for _, k in ipairs({ "metalcost", "health", "buildtime" }) do local v = tonumber(u[k]); if not v or v ~= v or v <= 0 or v ~= env.SL.nice(v) then say(k .. " " .. tostring(u[k])) end end
      if (tonumber(u.speed) or 0) > (tonumber(o.speed) or 0) or u.canfly or u.movementclass ~= o.movementclass then say("moves") end
      if cp.sl_key then say("counts as a unit") end
      if u.icontype ~= n and u.icontype ~= o.icontype then say("icon " .. tostring(u.icontype)) end
      if cp.armordef ~= ocp.armordef then say("armour " .. tostring(cp.armordef)) end
      for _, k in ipairs({ "minwaterdepth", "maxwaterdepth", "yardmap", "footprintx", "footprintz" }) do if tostring(u[k]) ~= tostring(o[k]) then say(k .. " " .. tostring(u[k]) .. ", was " .. tostring(o[k])) end end
      for _, w in pairs(u.weapons or {}) do local ok; for wn in pairs(u.weapondefs or {}) do if wn:lower() == tostring(w.def):lower() then ok = true end end; if not ok then say("gun " .. tostring(w.def)) end end
      for wn, w in pairs(u.weapondefs or {}) do
        for k, v in pairs(w.damage or {}) do if tonumber(v) ~= tonumber(v) or tonumber(v) < 0 then say(wn .. " damage " .. tostring(v)) end end
        if w.weapontype ~= "Shield" and w.range and not (tonumber(w.range) > 0) then say(wn .. " range " .. tostring(w.range)) end
        local ref = w.customparams and w.customparams.speceffect_def; if ref and not (ref:sub(1, #n + 1) == n .. "_" and u.weapondefs[ref:sub(#n + 2)]) then say("split shot " .. ref) end
      end
      -- Same price for the same thing: what it makes for each metal stays near normal.
      local ratio = tonumber(u.metalcost) / tonumber(o.metalcost) * pace / 100
      local function per(k) local a, b = tonumber(u[k]) or 0, tonumber(o[k]) or 0; return b > 0 and a / b / ratio or nil end
      for _, k in ipairs({ "energymake", "extractsmetal", "tidalgenerator", "workertime" }) do local x = per(k); if x and tonumber(o.metalcost) > 20 and not (n:sub(4) == "win") and (x > 1.75 or x < 0.4) then say(k .. " for its price is " .. x) end end
      if n ~= "legmext15" and tonumber(o.extractsmetal) and tonumber(o.extractsmetal) > 0 then local t = tostring(ocp.metal_extractor); kin[t] = kin[t] or {}; kin[t][string.format("%.3f", u.extractsmetal / o.extractsmetal)] = n end
      if n:sub(4) == "solar" then kin.solar = kin.solar or {}; kin.solar[string.format("%.3f", u.energyupkeep / o.energyupkeep)] = n end
    end
  end
  for k, t in pairs(kin) do local a = 0; for _ in pairs(t) do a = a + 1 end; if a > 1 then bad[#bad + 1] = "factions differ in " .. k end end
  local wants = tonumber(setup:match("^SL1" .. ("%.%d+"):rep(14) .. "%.(%d+)%.")) or 0
  if wants == 0 and reinvented > 0 or wants == 100 and reinvented < 100 then bad[#bad + 1] = reinvented .. " buildings reinvented at " .. wants end
  local BI, own = {}, {}
  for _, b in ipairs((env.SL.builds())) do BI[b.id] = b end
  for n, u in pairs(U) do
    local cp = u.customparams or {}
    if cp.sl_con then
      local say = function(s) bad[#bad + 1] = "builder " .. n .. " " .. s end
      for _, k in ipairs({ "metalcost", "health", "energycost", "buildtime" }) do local v = tonumber(u[k]); if not v or v ~= v or v <= 0 or v ~= env.SL.nice(v) and (cp.sl_body or k ~= "health") then say(k .. " " .. tostring(u[k])) end end
      if not (tonumber(u.workertime) >= 5 and tonumber(u.speed) > 5) then say("works " .. tostring(u.workertime) .. " speed " .. tostring(u.speed)) end
      if cp.sl_body then
        if (u.canfly and true or false) ~= (cp.armordef == "vtol") then say("counts as " .. tostring(cp.armordef)) end
        if u.icontype ~= cp.sl_body or not cp.i18n_en_tooltip then say("icon or text") end
        if (' JETS '):find(' ' .. n .. ' ', 1, true) and cp.sl_body ~= n then say("has the flames of another body") end
      end
      if u.canfly and u.movementclass or not u.canfly and not u.movementclass then say("moves by " .. tostring(u.movementclass)) end
      if tostring(u.movementclass):find("HOVER") and (tonumber(u.maxwaterdepth) or 0) >= 1 then say("hovers but counts as a ship") end
      for _, w in pairs(u.weapons or {}) do local ok; for wn in pairs(u.weapondefs or {}) do if wn:lower() == tostring(w.def):lower() then ok = true end end; if not ok then say("gun " .. tostring(w.def)) end end
      -- The normal constructor in this place: all its essentials stay, and as many buildings.
      local base = defs[n] and n or n:match("^sl...%d(.+)$")
      local seen, has, was, count, before = {}, {}, {}, 0, 0
      for _, o in pairs(u.buildoptions) do if seen[o] then say("builds " .. o .. " twice") end seen[o] = true; if BI[o] then has[BI[o].j .. tostring(BI[o].wet)] = true; count = count + 1 elseif not U[o] then say("builds nothing: " .. o) end
        if BI[o] and not legion and o:sub(1, 3) == "leg" then say("builds a Legion part") end end
      for _, o in pairs(fix(defs[base]()).buildoptions) do local b = BI[o]
        if b then before = before + 1; was[b.j .. tostring(b.wet)] = true; if b.must and not seen[o] then say("lost " .. o) end
        elseif U[o] and not U[o].buildoptions and not seen[o] then say("lost the unlisted " .. o) end end
      for _, j in ipairs({ "gtrue", "gfalse", "atrue", "afalse", "mfalse" }) do if was[j] and not has[j] then say("has no " .. j) end end
      if count ~= before then say("builds " .. count .. " things, was " .. before) end
      own[cp.sl_con] = true
    end
  end
  local tiers = tonumber(setup:match("^SL1%.(%d+)"))
  local said = U.armcom.customparams.sl_code
  if not legion and math.floor(said:match('^SL1' .. ('%.%d+'):rep(10) .. '%.(%d+)') / 16) % 2 ~= 0 then bad[#bad + 1] = 'announces Legion parts' end
  for _, com in ipairs({ "armcom", "corcom", legion and "legcom" or nil }) do
    local seen, queue, top, units = { [com] = true }, { com }, 0, 0
    while #queue > 0 do local n = table.remove(queue); local u = U[n]
      if not u then bad[#bad + 1] = "missing " .. n else
        local t = tonumber(tostring(u.customparams.i18n_en_humanname or ""):match("^Tier (%d+) %a+ Lab$") or tostring(u.customparams.i18n_en_humanname or ""):match("^Tier (%d+) Shipyard$"))
        if t and t > top then top = t end
        if u.customparams.sl_key then units = units + 1 end
        for _, o in pairs(u.buildoptions or {}) do if not seen[o] then seen[o] = true; queue[#queue + 1] = o end end end end
    if top < tiers then bad[#bad + 1] = com .. " only reaches tier " .. top end
    local per, labs, f, tick = setup:match("^SL1%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.(%d+)%.(%d+)%.(%d+)%.(%d+)")
    local want = tiers * per * (math.min(2, tonumber(labs)) + (math.floor(tick / 4) % 2) + (math.floor(tick / 32) % 2))
    if units ~= want then bad[#bad + 1] = com .. " can build " .. units .. " of " .. want end
  end
  return table.concat(bad, "; ")
end""".replace("' JETS '", "' " + JETS + " '"))
defs = lua.table_from({m[1]: lua.eval("function() return " + m[2] + " end") for m in rows})
fails = 0
for i in range(FROM, FROM + N):
    q = random.Random(i); p = lambda a, b, s=1: q.randrange(a, b + 1, s)
    more = "" if i % 4 == 0 else f"{p(0,100,5)}.{p(0,100,5)}.{p(0,100,5)}.{p(0,100,5)}.{p(50,300,25)}."
    code = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] != '-' and i == FROM else f"SL1.{p(1,6)}.{p(15,80,5)}.{p(0,100,5)}.{p(0,100,5)}.{p(0,100,5)}.{p(0,100,5)}.{p(10,40,5)}.{p(4,12)}.{p(1,3)}.{p(1,3)}.{p(0,255)}.{more}fuzz-{i}"
    e = run(defs, q.random() < 0.5 and code.split(".")[1] != "9", code, *slots)
    if e:
        fails += 1
        if fails < 6: print(code, "\n   ", e[:900])
print("PASS" if not fails else "FAIL", N, "setups,", fails, "bad")
sys.exit(bool(fails))
