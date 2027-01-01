-- Is a tier really `power` times the last? One unit fights that many of the tier below. Winning half the time means yes.
function widget:GetInfo() return { name = "SL steps", desc = "test", layer = 0, enabled = true } end
local opt = Spring.GetModOptions()
local N, LAST = tonumber(opt.sltest_many) or 4, tonumber(opt.sltest_rounds) or 3
local T, spots, fights, round, new = {}, {}, {}, 0, {}
local function rnd(a) return a[math.random(#a)] end
function widget:Initialize()
	math.randomseed(7)
	local seen = {}
	for id, d in pairs(UnitDefs) do
		local k = d.customParams.sl_key
		if k and not seen[k] and not (d.minWaterDepth > 0 and not d.canFly) then
			seen[k] = true
			local aa, bomb, r, stun = true, false, 0, false
			for _, w in ipairs(d.weapons) do local wd = WeaponDefs[w.weaponDef]; if wd.type ~= "Shield" then r = math.max(r, wd.range); if wd.type == "AircraftBomb" then bomb = true end; if wd.paralyzer then stun = true end; if not (w.onlyTargets and w.onlyTargets.vtol) then aa = false end end end
			local t = tonumber(k:match("^%d+%.(%d+)")) + 1
			if not aa and not bomb and not stun and r > 0 and not d.canFly then T[t] = T[t] or {}; T[t][#T[t] + 1] = d end
		end
	end
	for _, a in pairs(T) do table.sort(a, function(x, y) return x.customParams.sl_key < y.customParams.sl_key end) end
	Spring.SendCommands("cheat", "globallos", "godmode 3")
end
function widget:UnitCreated(id, ud, team) new[#new + 1] = id end
local function flat(x, z) local lo, hi = 1e9, -1e9 for dx = -450, 450, 150 do for dz = -150, 150, 150 do local h = Spring.GetGroundHeight(x + dx, z + dz); lo, hi = math.min(lo, h), math.max(hi, h) end end return lo > 5 and hi - lo < 90 end
local function left(ids) local s = 0 for _, u in ipairs(ids) do local h, m = Spring.GetUnitHealth(u); if h and h > 0 then s = s + h / m end end return s end
function widget:GameFrame(f)
	if f == 5 then
		for x = 700, Game.mapSizeX - 700, 100 do for z = 400, Game.mapSizeZ - 400, 100 do
			local ok = flat(x, z)
			for _, s in ipairs(spots) do if math.abs(s[1] - x) < 2100 and math.abs(s[2] - z) < 1300 then ok = false break end end
			if ok then spots[#spots + 1] = { x, z } end
		end end
		for _, u in ipairs(Spring.GetAllUnits()) do Spring.SelectUnitArray({ u }) end
		Spring.Echo("SLSTEP spots " .. #spots)
	end
	local p = (f - 30) % 1500
	if f < 30 then return end
	if p == 0 then
		for _, g in ipairs(fights) do
			local a, b = left(g.a), left(g.b) / N
			Spring.Echo(("SLSTEP fight %d %.2f %.2f %d %d | %s | %s"):format(g.t, a, b, g.big.metalCost, g.small.metalCost, g.big.humanName, g.small.humanName))
		end
		fights = {}
		Spring.SendCommands("destroy " .. table.concat(new, " ")); new = {}
		round = round + 1
		if round > LAST then Spring.Echo("SLSTEP done"); Spring.SendCommands("quitforce") end
	elseif p == 30 and round <= LAST then
		new = {}
		for i, s in ipairs(spots) do
			local t = i % (#T - 1) + 1
			local g = { t = t, big = rnd(T[t + 1]), small = rnd(T[t]), x = s[1], z = s[2], a = {}, b = {} }
			fights[#fights + 1] = g
			Spring.SendCommands(("give 1 %s 0 @%d,%d,%d"):format(g.big.name, s[1] - 350, Spring.GetGroundHeight(s[1] - 350, s[2]), s[2]))
			Spring.SendCommands(("give %d %s 1 @%d,%d,%d"):format(N, g.small.name, s[1] + 350, Spring.GetGroundHeight(s[1] + 350, s[2]), s[2]))
		end
	elseif p == 60 then
		for _, id in ipairs(new) do
			local x, _, z = Spring.GetUnitPosition(id)
			if x then for _, g in ipairs(fights) do if math.abs(g.x - x) < 700 and math.abs(g.z - z) < 500 then
				local mine = Spring.GetUnitTeam(id) == 0
				table.insert(mine and g.a or g.b, id)
				Spring.GiveOrderToUnit(id, CMD.FIGHT, { g.x + (mine and 350 or -350), 0, g.z }, 0)
				Spring.GiveOrderToUnit(id, CMD.FIGHT, { g.x + (mine and -350 or 350), 0, g.z }, { "shift" })
			end end end
		end
	end
end
