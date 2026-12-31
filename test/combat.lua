-- Gives every rolled unit its own target and prints how much damage that target took.
function widget:GetInfo() return { name = "SL combat", desc = "test", layer = 0, enabled = true } end
local tries = 0
local list, at, batch, spawned = {}, 1, {}, {}
local opt = Spring.GetModOptions()
local STEP, SIZE, sea = 1800, 90, opt.sltest_sea == "1"
function widget:Initialize()
	local seen = {}
	for id, d in pairs(UnitDefs) do
		local k = d.customParams.sl_key
		if k and not seen[k] and (sea == (d.minWaterDepth > 0 and not d.canFly)) then
			seen[k] = true
			local r, aa, wn, dps, torp = 0, true, {}, 0, true
			for _, w in ipairs(d.weapons) do
				local wd = WeaponDefs[w.weaponDef]
				if wd.type ~= "Shield" then
					wn[#wn + 1] = wd.type; r = math.max(r, wd.range)
					if wd.type ~= "TorpedoLauncher" then torp = false end
					if not w.onlyTargets or not w.onlyTargets.vtol then aa = false end
				end
			end
			list[#list + 1] = { id = id, key = k, name = d.name, hn = d.customParams.i18n_en_humanname, r = r, aa = aa, air = d.canFly, w = table.concat(wn, "+"), dealt = 0 }
		end
	end
	table.sort(list, function(a, b) return a.key < b.key end)
	local part, parts = (opt.sltest_part or "1:1"):match("(%d):(%d)")
	local mine = {}
	for i, u in ipairs(list) do if i % parts == part % parts then mine[#mine + 1] = u end end
	list = mine
	Spring.Echo("SLCOMBAT units " .. #list)
	Spring.SendCommands("cheat", "globallos", "godmode 3")
end
local function spot(i)
	local W, H, rng = Game.mapSizeX, Game.mapSizeZ, i * 7919
	for t = 1, 400 do
		rng = (rng * 1103 + 12345) % 1048573 local x = 500 + rng % (W - 1000)
		rng = (rng * 1103 + 12345) % 1048573 local z = 500 + rng % (H - 1000)
		local y, _, ny = Spring.GetGroundHeight(x, z), Spring.GetGroundNormal(x, z)
		if (sea and y < -30) or (not sea and y > 5 and ny > 0.97) then return x, z end
	end
	return W / 2, H / 2
end
local function y(x, z) return math.max(0, Spring.GetGroundHeight(x, z)) end
function widget:GameFrame(f)
	if f < 30 then return end
	local p = (f - 30) % STEP
	if p == 0 then
		for _, u in ipairs(batch) do if u.target then local h = Spring.GetUnitHealth(u.target); local _, _, para = Spring.GetUnitHealth(u.target) if h then u.dealt = math.max(u.dealt, (u.h0 or h) - h, (para or 0) - (u.p0 or 0)) end end end
		local ids = {} for id in pairs(spawned) do ids[#ids + 1] = id end
		if ids[1] then Spring.SendCommands("remove " .. table.concat(ids, " ")) end
		spawned = {}
		if at > #list and tries < 2 then
			tries = tries + 1
			local miss, hit = {}, {}
			for _, u in ipairs(list) do if u.dealt > 5 then hit[#hit + 1] = u else miss[#miss + 1] = u; u.unit, u.target = nil, nil end end
			at = #hit + 1
			for _, u in ipairs(miss) do hit[#hit + 1] = u end
			list = hit
		end
		if at > #list or (opt.sltest_short and at > 1) then
			local ok = 0
			for i = 1, math.min(#list, at - 1) do
				local u = list[i]
				if u.dealt > 5 then ok = ok + 1 end
				Spring.Echo(("SLHIT %s %s dmg %d %s [%s] r%d%s%s"):format(u.dealt > 5 and "ok" or "NONE", u.key, u.dealt, u.name, u.w, u.r, u.air and " air" or "", u.aa and " aa" or "") .. (u.unit and "" or " NOT SPAWNED") .. " | " .. u.hn)
			end
			Spring.Echo("SLCOMBAT done ok " .. ok .. " none " .. (math.min(#list, at - 1) - ok))
			Spring.SendCommands("quitforce"); at = 1e9; return
		end
		batch = {}
		for i = at, math.min(#list, at + SIZE - 1) do
			local u = list[i]
			batch[#batch + 1] = u
			local x, z = spot(i + tries * 1000)
			local a, dist = i * 2.4, math.min(700, u.r * 0.6)
			u.tx, u.tz = math.max(200, math.min(Game.mapSizeX - 200, x + math.cos(a) * dist)), math.max(200, math.min(Game.mapSizeZ - 200, z + math.sin(a) * dist))
			Spring.SendCommands(("give 1 %s 0 @%d,%d,%d"):format(u.name, x, y(x, z), z))
			Spring.SendCommands(("give 1 %s 1 @%d,%d,%d"):format(u.aa and "sltargetair" or sea and "sltargetsea" or "sltarget", u.tx, y(u.tx, u.tz), u.tz))
		end
		at = at + SIZE
	elseif p == 250 or p == 450 then
		for id in pairs(spawned) do
			local ud, x, _, z = Spring.GetUnitDefID(id), Spring.GetUnitPosition(id)
			local target = ud and UnitDefs[ud].name:find("^sltarget")
			if not target then Spring.GiveOrderToUnit(id, CMD.FIRE_STATE, { 0 }, 0) end
			for _, u in ipairs(batch) do
				if u.id == ud then u.unit = id; u.hp = Spring.GetUnitHealth(id) end
				if target and not u.target and math.abs(u.tx - x) + math.abs(u.tz - z) < 60 then
					u.target = id
					if UnitDefs[ud].canFly then Spring.GiveOrderToUnit(id, CMD.IDLEMODE, { 0 }, 0); Spring.GiveOrderToUnit(id, CMD.MOVE, { x + 60, 0, z + 60 }, 0) end
					break
				end
			end
		end
	elseif p == 465 then
		-- Damage counts from here on. Everyone has held fire since they appeared, so it comes from the ordered shots.
		for _, u in ipairs(batch) do if u.target then local h, _, para = Spring.GetUnitHealth(u.target); u.h0, u.p0 = h or 9000000, para or 0 end end
	elseif p == 470 or p == 900 then
		for _, u in ipairs(batch) do if u.unit and u.target then Spring.GiveOrderToUnit(u.unit, CMD.ATTACK, { u.target }, 0) end end
	end
end
function widget:UnitCreated(id) spawned[id] = true; Spring.GiveOrderToUnit(id, CMD.FIRE_STATE, { 0 }, 0) end
function widget:UnitDestroyed(id) spawned[id] = nil end
