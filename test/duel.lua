-- Every rolled land unit fights a mixed group of normal units bought with the same metal. Prints what each side lost.
-- Options: sltest_mass (percent of the metal the rolled side gets), sltest_part i:n, sltest_tiers (how many tiers fight).
function widget:GetInfo() return { name = "SL duel", desc = "test", layer = 0, enabled = true } end
local opt = Spring.GetModOptions()
local MASS = (tonumber(opt.sltest_mass) or 100) / 100
local TIERS = tonumber(opt.sltest_tiers) or 3
local STEP, FIGHT, APART = 2250, 2100, 800
-- Copies of the untouched units (test/refs.lua), by share of the metal.
local REFS = {
	{ { "slrefarmpw", 0.25 }, { "slrefarmstump", 0.35 }, { "slrefarmrock", 0.2 }, { "slrefarmsam", 0.2 } },
	{ { "slrefarmzeus", 0.25 }, { "slrefarmbull", 0.35 }, { "slrefcorstorm", 0.15 }, { "slrefarmyork", 0.25 } },
	{ { "slrefarmbull", 0.45 }, { "slrefcorcan", 0.3 }, { "slrefarmyork", 0.25 } },
}
local list, spots, live, at, new = {}, {}, {}, 1, {}

local function flat(x, z, r)
	local lo, hi = 1e9, -1e9
	for dx = -r, r, r / 4 do for dz = -r, r, r / 4 do
		local h = Spring.GetGroundHeight(x + dx, z + dz)
		lo, hi = math.min(lo, h), math.max(hi, h)
		if h < 3 or select(2, Spring.GetGroundNormal(x + dx, z + dz)) < 0.9 then return false end
	end end
	return hi - lo < 90
end

function widget:Initialize()
	local seen = {}
	for id, d in pairs(UnitDefs) do
		local k = d.customParams.sl_key
		if k and not seen[k] and not (d.minWaterDepth > 0 and not d.canFly) then
			seen[k] = true
			local aa, r = true, 0
			for _, w in ipairs(d.weapons) do local wd = WeaponDefs[w.weaponDef]; if wd.type ~= "Shield" then r = math.max(r, wd.range); if not (w.onlyTargets and w.onlyTargets.vtol) then aa = false end end end
			local t = tonumber(k:match("^%d+%.(%d+)")) + 1
			if not aa and t <= TIERS then list[#list + 1] = { id = id, d = d, key = k, t = t, r = r } end
		end
	end
	table.sort(list, function(a, b) return a.key < b.key end)
	local part, parts = (opt.sltest_part or "1:1"):match("(%d+):(%d+)")
	local mine = {}
	for i, u in ipairs(list) do if i % parts == part % parts then mine[#mine + 1] = u end end
	list = mine
	Spring.SendCommands("cheat", "globallos", "godmode 3")
end

function widget:UnitCreated(id, ud, team) new[#new + 1] = { id, ud, team }; Spring.GiveOrderToUnit(id, CMD.FIRE_STATE, { 0 }, 0) end

local function value(units)
	local v = 0
	for _, u in ipairs(units) do local hp, max = Spring.GetUnitHealth(u[1]); if hp and hp > 0 then v = v + u[2] * hp / max end end
	return v
end
local function centre(units)
	local n, x, z = 0, 0, 0
	for _, u in ipairs(units) do local a, _, b = Spring.GetUnitPosition(u[1]); if a then n, x, z = n + 1, x + a, z + b end end
	if n > 0 then return x / n, z / n end
end
local function go(units, other)
	local x, z = centre(other)
	if x then for _, u in ipairs(units) do if Spring.ValidUnitID(u[1]) then Spring.GiveOrderToUnit(u[1], CMD.FIGHT, { x, Spring.GetGroundHeight(x, z), z }, 0) end end end
end

function widget:GameFrame(f)
	if f == 5 then
		local com = {}
		for _, u in ipairs(Spring.GetAllUnits()) do local x, _, z = Spring.GetUnitPosition(u); com[#com + 1] = { x, z } end
		for x = 800, Game.mapSizeX - 800, 100 do for z = 800, Game.mapSizeZ - 800, 100 do
			local ok = true
			for _, s in ipairs(spots) do if (s[1] - x) ^ 2 + (s[2] - z) ^ 2 < 2000 ^ 2 then ok = false break end end
			for _, s in ipairs(com) do if (s[1] - x) ^ 2 + (s[2] - z) ^ 2 < 1500 ^ 2 then ok = false break end end
			if ok and flat(x, z, 480) then spots[#spots + 1] = { x, z } end
		end end
		Spring.Echo("SLDUEL units " .. #list .. " spots " .. #spots)
		if #spots == 0 then Spring.SendCommands("quitforce") end
	end
	if f < 60 then return end
	local p = (f - 60) % STEP
	if p == 0 then
		if at > #list then Spring.Echo("SLDUEL finished"); Spring.SendCommands("quitforce"); at = 1e9 return end
		live, new = {}, {}
		for i, s in ipairs(spots) do
			local u = list[at]; at = at + 1
			if not u then break end
			local metal = math.max(1000 * 4 ^ (u.t - 1), u.d.metalCost * 2)
			local n = math.max(1, math.floor(metal * MASS / u.d.metalCost + 0.5))
			metal = n * u.d.metalCost / MASS
			local a = { u = u, x = s[1], z = s[2], n = n, own = {}, foe = {} }
			live[i] = a
			local function give(n, name, team, x) if n > 0 then Spring.SendCommands(("give %d %s %d @%d,%d,%d"):format(n, name, team, x, Spring.GetGroundHeight(x, a.z), a.z)) end end
			give(n, u.d.name, i % 2, a.x - APART / 2)
			for j, ref in ipairs(REFS[u.t]) do
				local cost = UnitDefNames[ref[1]].metalCost
				local c = math.floor(metal * ref[2] / cost + 0.5)
				if j == 1 then c = math.max(c, 1) end
				give(c, ref[1], 1 - i % 2, a.x + APART / 2)
			end
		end
	elseif p == 60 then
		for _, u in ipairs(new) do
			local x, _, z = Spring.GetUnitPosition(u[1])
			local best, bd = nil, 900 ^ 2
			if x then for _, a in pairs(live) do local d = (a.x - x) ^ 2 + (a.z - z) ^ 2; if d < bd then best, bd = a, d end end end
			if best then local ref = UnitDefs[u[2]].name:find("^slref"); local s = ref and best.foe or best.own; s[#s + 1] = { u[1], UnitDefs[u[2]].metalCost } end
		end
		for _, a in pairs(live) do
			a.own0, a.foe0 = value(a.own), value(a.foe)
			for _, s in ipairs({ a.own, a.foe }) do for _, u in ipairs(s) do Spring.GiveOrderToUnit(u[1], CMD.FIRE_STATE, { 2 }, 0) end end
			go(a.own, a.foe); go(a.foe, a.own)
		end
	elseif p < FIGHT and p > 60 and p % 240 == 0 then
		for _, a in pairs(live) do go(a.own, a.foe); go(a.foe, a.own) end
	elseif p == FIGHT then
		for _, a in pairs(live) do
			local d = a.u.d
			Spring.Echo(("SLDUEL %s %d n %d own %d %d foe %d %d r %d %s"):format(a.u.key, a.u.t, a.n, a.own0, value(a.own), a.foe0, value(a.foe), a.u.r, d.customParams.i18n_en_humanname))
		end
		local ids = {}
		for _, u in ipairs(Spring.GetAllUnits()) do local d = UnitDefs[Spring.GetUnitDefID(u)]; if not d.customParams.iscommander then ids[#ids + 1] = u end end
		if ids[1] then Spring.SendCommands("remove " .. table.concat(ids, " ")) end
	end
end
