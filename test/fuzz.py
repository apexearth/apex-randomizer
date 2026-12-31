"""Runs the built mod outside the game on the dumped units, over many random setups. Usage: fuzz.py [N] [first setup code]"""
import random, re, sys
from pathlib import Path
import lupa
R = Path(__file__).resolve().parent.parent
N = int(sys.argv[1]) if len(sys.argv) > 1 else 200
rows = [m for m in (re.search(r"SLDUMP (\w+) (\{.*\})$", l) for l in (R / ".run/dump/infolog.txt").read_text(encoding="utf-8", errors="replace").splitlines()) if m]
sys.path.insert(0, str(R / "tools"))
from play import DATA
G = DATA / "games/BAR.sdd"
JETS = " ".join(re.findall(r'^\t\[?"?([a-z][a-z0-9_]+)"?\]? *= *\{', (G / "luaui/configs/airjet_effects.lua").read_text(encoding="utf-8"), re.M))
slots = [(R / f"dist/slot{i}.lua").read_text(encoding="utf-8") for i in range(1, 5)]
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
run = lua.eval("""function(defs, legion, setup, a, b, c, d)
  local function fix(t) if type(t) ~= 'table' then return t end local o = {} for k, v in pairs(t) do o[tonumber(k) or k] = fix(v) end return o end
  local env = setmetatable({ Spring = { Echo = function() end } }, { __index = _G })
  env.unpack = table.unpack or unpack
  env.UnitDefs = {}
  for k, f in pairs(defs) do if legion or k:sub(1, 3) ~= "leg" then env.UnitDefs[k] = fix(f()) end end
  env.SL_SETUP = setup
  for i, s in ipairs({ a, b, c, d }) do
    local f, e = load(s, "slot" .. i, "t", env)
    if not f then return e end
    local ok, e = xpcall(f, debug.traceback)
    if not ok then return e end
  end
  -- What must hold in every game.
  local U, bad = env.UnitDefs, {}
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
      if not cp.i18n_en_tooltip then bad[#bad + 1] = n .. " no description" end
      if u.icontype ~= cp.sl_body then bad[#bad + 1] = n .. ' icon ' .. tostring(u.icontype) end
      if u.canfly and u.movementclass then bad[#bad + 1] = n .. " flies and drives" end
    end
  end
  local tiers = tonumber(setup:match("^SL1%.(%d+)"))
  local said = U.armcom.customparams.sl_code
  if not legion and math.floor(said:match('^SL1' .. ('%.%d+'):rep(10) .. '%.(%d+)') / 16) % 2 ~= 0 then bad[#bad + 1] = 'announces Legion parts' end
  for _, com in ipairs({ "armcom", "corcom", legion and "legcom" or nil }) do
    local seen, queue, top, units = { [com] = true }, { com }, 0, 0
    while #queue > 0 do local n = table.remove(queue); local u = U[n]
      if not u then bad[#bad + 1] = "missing " .. n else
        local t = tonumber(tostring(u.customparams.i18n_en_humanname or ""):match("^Tier (%d+) .*[LS][ah]"))
        if t and t > top then top = t end
        if u.customparams.sl_key then units = units + 1 end
        for _, o in pairs(u.buildoptions or {}) do if not seen[o] then seen[o] = true; queue[#queue + 1] = o end end end end
    if top < tiers then bad[#bad + 1] = com .. " only reaches tier " .. top end
    local per, labs, f, tick = setup:match("^SL1%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.%d+%.(%d+)%.(%d+)%.(%d+)%.(%d+)")
    local want = tiers * per * (labs + (math.floor(tick / 4) % 2))
    if units ~= want then bad[#bad + 1] = com .. " can build " .. units .. " of " .. want end
  end
  return table.concat(bad, "; ")
end""".replace("' JETS '", "' " + JETS + " '"))
defs = lua.table_from({m[1]: lua.eval("function() return " + m[2] + " end") for m in rows})
fails = 0
for i in range(N):
    q = random.Random(i); p = lambda a, b, s=1: q.randrange(a, b + 1, s)
    code = sys.argv[2] if len(sys.argv) > 2 and i == 0 else f"SL1.{p(1,6)}.{p(15,80,5)}.{p(0,100,5)}.{p(0,100,5)}.{p(0,100,5)}.{p(0,100,5)}.{p(10,40,5)}.{p(4,12)}.{p(1,3)}.{p(1,3)}.{p(0,31)}.fuzz-{i}"
    e = run(defs, q.random() < 0.5 and code.split(".")[1] != "9", code, *slots)
    if e:
        fails += 1
        if fails < 6: print(code, "\n   ", e[:900])
print("PASS" if not fails else "FAIL", N, "setups,", fails, "bad")
sys.exit(bool(fails))
