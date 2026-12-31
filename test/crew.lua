-- Every odd constructor is told to build an extractor-free power plant and a gun from its menu. Prints what got finished.
function widget:GetInfo() return { name = "SL crew", desc = "test", layer = 0, enabled = true } end
local opt = Spring.GetModOptions()
local sea = opt.sltest_sea == "1"
local crew, at = {}, {}
local function depth(x, z) return -Spring.GetGroundHeight(x, z) end
-- A yard's constructor builds at sea whatever its body has become.
local function wet(d) for _, o in pairs(d.buildOptions) do local x = UnitDefs[o]; if x.extractsMetal > 0 and x.minWaterDepth <= 0 then return false end end return true end
function widget:Initialize()
	for id, d in pairs(UnitDefs) do
		if d.customParams.sl_con and d.customParams.sl_body and (sea == wet(d)) then crew[#crew + 1] = { id = id, d = d, n = d.name, made = {} } end
	end
	table.sort(crew, function(a, b) return a.n < b.n end)
	Spring.Echo("SLCREW " .. #crew)
	Spring.SendCommands("cheat", "globallos", "godmode 3")
end
local function flat(x, z)
	for dx = -200, 200, 40 do for dz = -200, 200, 40 do
		local y = Spring.GetGroundHeight(x + dx, z + dz); local _, ny = Spring.GetGroundNormal(x + dx, z + dz)
		if sea and y > -30 or not sea and (y < 5 or ny < 0.98) then return false end
	end end
	return true
end
local function job(d, test)
	local best
	for _, o in pairs(d.buildOptions) do local x = UnitDefs[o]
		if #x.buildOptions == 0 and not x.needGeo and x.extractsMetal == 0 and (sea == (x.minWaterDepth > 0)) and test(x) and (not best or x.metalCost < best.metalCost) then best = x end end
	return best
end
function widget:GameFrame(f)
	if f == 30 then
		local k = 0
		for x = 500, Game.mapSizeX - 500, 440 do for z = 500, Game.mapSizeZ - 500, 440 do
			if k < #crew and flat(x, z) then k = k + 1; local u = crew[k]; u.x, u.z = x, z
				Spring.SendCommands(("give 1 %s 0 @%d,%d,%d"):format(u.n, x - 90, math.max(0, Spring.GetGroundHeight(x - 90, z)), z)) end
		end end
		Spring.Echo("SLCREW placed " .. k)
	elseif f == 150 then
		for _, u in ipairs(crew) do
			if u.unit then
				local a = job(u.d, function(x) return x.metalCost > 20 and x.metalCost < 4500 and #x.weapons == 0 and x.energyMake + x.tidalGenerator > 0 end)
				local b = job(u.d, function(x) return #x.weapons > 0 and x.metalCost > 40 and WeaponDefs[x.weapons[1].weaponDef].type ~= "TorpedoLauncher" end)
				u.want = {}
				for i, x in ipairs({ a or false, b or false }) do if x then
					u.want[#u.want + 1] = x.id
					local px, py, pz = Spring.Pos2BuildPos(x.id, u.x + 40, 0, u.z + (i == 1 and -90 or 90))
					Spring.GiveOrderToUnit(u.unit, -x.id, { px, py, pz, 0 }, i == 1 and 0 or CMD.OPT_SHIFT)
				end end
			end
		end
	elseif f == (tonumber(opt.sltest_end) or 9000) then
		local ok = 0
		for _, u in ipairs(crew) do
			local t = {}
			for _, id in ipairs(u.want or {}) do t[#t + 1] = UnitDefs[id].name .. "=" .. (u.made[id] or "nothing") end
			local good = u.want and #u.want > 0
			for _, id in ipairs(u.want or {}) do if u.made[id] ~= "done" then good = false end end
			if good then ok = ok + 1 end
			Spring.Echo(("SLCREW %s %s [%s, speed %d, bp %d] %s | %s"):format(good and "ok" or "NO", u.n, u.d.canFly and "air" or "ground", u.d.speed, u.d.buildSpeed, table.concat(t, " "), u.d.customParams.i18n_en_humanname) .. (u.unit and "" or " NOT SPAWNED"))
		end
		Spring.Echo("SLCREW done ok " .. ok .. " of " .. #crew)
		Spring.SendCommands("quitforce")
	end
end
local function owner(id) local x, _, z = Spring.GetUnitPosition(id); for _, u in ipairs(crew) do if u.x and math.abs(u.x - x) < 215 and math.abs(u.z - z) < 215 then return u end end end
function widget:UnitCreated(id, ud) local u = owner(id); if not u then return end if ud == u.id then u.unit = id else u.made[ud] = "started" end end
function widget:UnitFinished(id, ud) local u = owner(id); if u and ud ~= u.id then u.made[ud] = "done" end end
