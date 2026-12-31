-- Units that missed in combat.lua, a few at a time and far apart, ordered to shoot a target that is really there.
-- Reports what each one's own target lost. Names come from the option sltest_names (a:b:c).
function widget:GetInfo() return { name = "SL retry", desc = "test", layer = 0, enabled = true } end
local opt, list, new = Spring.GetModOptions(), {}, {}
local sea = opt.sltest_sea == "1"
local STEP, spots, at, batch = 1500, {}, 1, {}
function widget:Initialize()
	Spring.SendCommands("cheat", "globallos", "godmode 3")
	for n in opt.sltest_names:gmatch("[^:]+") do
		local d = UnitDefNames[n]
		local aa, r = true, 0
		for _, w in ipairs(d.weapons) do
			if WeaponDefs[w.weaponDef].type ~= "Shield" then
				r = math.max(r, WeaponDefs[w.weaponDef].range)
				if not (w.onlyTargets and w.onlyTargets.vtol) then aa = false end
			end
		end
		list[#list + 1] = { d = d, aa = aa, r = r }
	end
	for x = 900, Game.mapSizeX - 900, 300 do for z = 900, Game.mapSizeZ - 900, 300 do
		local good = true
		for a = 0, 7 do
			local px, pz = x + 350 * math.cos(a * 0.785), z + 350 * math.sin(a * 0.785)
			local h = Spring.GetGroundHeight(px, pz)
			if sea and h > -30 or not sea and (h < 5 or select(2, Spring.GetGroundNormal(px, pz)) < 0.96) then good = false end
		end
		for _, s in ipairs(spots) do if math.abs(s[1] - x) + math.abs(s[2] - z) < 2300 then good = false end end
		if good then spots[#spots + 1] = { x, z } end
	end end
	Spring.Echo("SLRETRY spots " .. #spots .. " units " .. #list)
end
function widget:UnitCreated(id, ud) new[#new + 1] = { id, ud }; Spring.GiveOrderToUnit(id, CMD.FIRE_STATE, { 0 }, 0) end
local function near(want, x, z)
	for _, n in ipairs(new) do
		local px, _, pz = Spring.GetUnitPosition(n[1])
		if n[2] == want and px and math.abs(px - x) + math.abs(pz - z) < 400 then return n[1] end
	end
end
function widget:GameFrame(f)
	if f < 40 then return end
	local p = (f - 40) % STEP
	if p == 0 then
		for _, u in ipairs(batch) do
			local h, _, para = Spring.GetUnitHealth(u.target or 0)
			local lost = h and math.max((u.h0 or h) - h, (para or 0) - (u.p0 or 0)) or -1
			Spring.Echo(("SLRETRY %s %s target lost %d%s | %s"):format(lost > 5 and "ok" or "NONE", u.d.name, lost, u.aa and " aa" or "", u.d.customParams.i18n_en_humanname) .. (u.unit and "" or " NOT SPAWNED") .. (u.target and "" or " NO TARGET"))
		end
		local ids = {} for _, n in ipairs(new) do if Spring.ValidUnitID(n[1]) then ids[#ids + 1] = n[1] end end
		if ids[1] then Spring.SendCommands("remove " .. table.concat(ids, " ")) end
		new, batch = {}, {}
		if at > #list then Spring.SendCommands("quitforce"); at = 1e9 return end
		for i = 1, #spots do
			local u = list[at]
			if u then
				at = at + 1; batch[#batch + 1] = u; u.x, u.z = spots[i][1], spots[i][2]; u.tx = u.x + math.min(300, u.r * 0.6)
				u.kind = u.aa and "sltargetair" or sea and "sltargetsea" or "sltarget"
				local function put(n, team, x) Spring.SendCommands(("give 1 %s %d @%d,%d,%d"):format(n, team, x, math.max(0, Spring.GetGroundHeight(x, u.z)), u.z)) end
				put(u.d.name, 0, u.x); put(u.kind, 1, u.tx)
			end
		end
	elseif p == 30 then
		for _, u in ipairs(batch) do
			u.unit, u.target = near(u.d.id, u.x, u.z), near(UnitDefNames[u.kind].id, u.tx, u.z)
			local h, _, para = Spring.GetUnitHealth(u.target or 0); u.h0, u.p0 = h or 9000000, para or 0
			if u.target and u.aa then
				Spring.GiveOrderToUnit(u.target, CMD.IDLEMODE, { 0 }, 0)
				for k = 0, 3 do Spring.GiveOrderToUnit(u.target, CMD.PATROL, { u.x + 200 * math.cos(k * 1.57), 0, u.z + 200 * math.sin(k * 1.57) }, k > 0 and { "shift" } or 0) end
			end
		end
	elseif p == 60 or p == 700 then
		for _, u in ipairs(batch) do if u.unit and u.target then Spring.GiveOrderToUnit(u.unit, CMD.ATTACK, { u.target }, 0) end end
	elseif p == 600 then
		for _, u in ipairs(batch) do if u.unit and u.target and Spring.ValidUnitID(u.target) then
			local x, y, z = Spring.GetUnitPosition(u.target)
			local ux, _, uz = Spring.GetUnitPosition(u.unit)
			local s = ""
			for i, w in ipairs(u.d.weapons) do
				local wd, cats = WeaponDefs[w.weaponDef], ""
				for c in pairs(w.onlyTargets or {}) do cats = cats .. c .. "," end
				local a, b, c = Spring.GetUnitWeaponTestTarget(u.unit, i, u.target), Spring.GetUnitWeaponTestRange(u.unit, i, u.target), Spring.GetUnitWeaponHaveFreeLineOfFire(u.unit, i, u.target)
				s = s .. (" {%s %s E%d reload %.1f only[%s] ok=%s range=%s line=%s turret=%s}"):format(wd.name, wd.type, wd.energyCost, wd.reload, cats, tostring(a), tostring(b), tostring(c), tostring(wd.turret))
			end
			Spring.Echo(("SLWHY %s energy %d/%d move %s target up %d away %d landed %s%s"):format(u.d.name, (Spring.GetTeamResources(0, "energy")), select(2, Spring.GetTeamResources(0, "energy")), tostring((Spring.GetUnitMoveTypeData(u.unit) or {}).aircraftState), y - Spring.GetGroundHeight(x, z), math.sqrt((x - ux) ^ 2 + (z - uz) ^ 2), tostring((Spring.GetUnitMoveTypeData(u.target) or {}).aircraftState), s))
		end end
	end
end
