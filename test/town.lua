-- Every reinvented building does its job: towers shoot a target, power plants and extractors make something.
function widget:GetInfo() return { name = "SL town", desc = "test", layer = 0, enabled = true } end
local opt = Spring.GetModOptions()
local sea, rows, taken = opt.sltest_sea == "1", {}, {}
function widget:Initialize()
	for id, d in pairs(UnitDefs) do
		if d.customParams.sl_house and sea == (d.minWaterDepth > 0) then
			local r, aa, torp = 0, true, true
			for _, w in ipairs(d.weapons) do local wd = WeaponDefs[w.weaponDef]; if wd.type ~= "Shield" then r = math.max(r, wd.range); if wd.type ~= "TorpedoLauncher" then torp = false end; if not (w.onlyTargets and w.onlyTargets.vtol) then aa = false end end end
			rows[#rows + 1] = { d = d, id = id, r = r, aa = aa and r > 0, torp = torp and r > 0, best = 0, dealt = 0 }
		end
	end
	table.sort(rows, function(a, b) return a.d.name < b.d.name end)
	Spring.SendCommands("cheat", "globallos", "godmode 3")
end
local function ok(x, z, wet) local y = Spring.GetGroundHeight(x, z); return x > 150 and z > 150 and x < Game.mapSizeX - 150 and z < Game.mapSizeZ - 150 and (wet and y < -40 or not wet and y > 5) end
function widget:GameFrame(f)
	if f == 30 then
		local cells = {}
		for z = 300, Game.mapSizeZ - 300, 260 do for x = 300, Game.mapSizeX - 300, 300 do cells[#cells + 1] = { x, z } end end
		for _, u in ipairs(rows) do
			local wet, far = sea or u.torp, math.min(200, u.r * 0.6)
			for i, c in ipairs(cells) do
				local x, z = c[1], c[2]
				if ok(x, z, sea) and (u.r == 0 or ok(x + far, z, wet)) then
					table.remove(cells, i)
					u.x, u.z, u.tx = x, z, x + far
					Spring.SendCommands(("give 1 %s 0 @%d,%d,%d"):format(u.d.name, x, math.max(0, Spring.GetGroundHeight(x, z)), z))
					if u.r > 0 then Spring.SendCommands(("give 1 %s 1 @%d,%d,%d"):format(u.aa and "sltargetair" or wet and "sltargetsea" or "sltarget", u.tx, math.max(0, Spring.GetGroundHeight(u.tx, z)), z)) end
					break
				end
			end
			if not u.x and u.torp and not sea then u.skip = true end
		end
	elseif f == 90 then
		for _, id in ipairs(Spring.GetAllUnits()) do
			local x, _, z = Spring.GetUnitPosition(id); local ud = Spring.GetUnitDefID(id)
			for _, u in ipairs(rows) do if u.x and math.abs(u.z - z) < 60 then
				if ud == u.id and math.abs(u.x - x) < 60 then u.unit = id elseif UnitDefs[ud].name:find("^sltarget") and math.abs(u.tx - x) < 60 and not u.target then u.target = id; u.h0 = Spring.GetUnitHealth(id) end
			end end
		end
		for _, u in ipairs(rows) do if u.unit and u.target then Spring.GiveOrderToUnit(u.unit, CMD.FIRE_STATE, { 0 }, 0) end end
	elseif f > 90 and f % 30 == 0 then
		for _, u in ipairs(rows) do
			if u.unit then local mm, _, em = Spring.GetUnitResources(u.unit); u.best = math.max(u.best, em or 0); u.metal = math.max(u.metal or 0, mm or 0)
				if u.target and f % 300 == 120 then Spring.GiveOrderToUnit(u.unit, CMD.ATTACK, { u.target }, 0) end end
			if u.target then local h, _, para = Spring.GetUnitHealth(u.target); if h then u.dealt = math.max(u.dealt, u.h0 - h, para or 0) end end
		end
		if f >= 1800 then
			local good, all = 0, 0
			for _, u in ipairs(rows) do
				local d = u.d
				local want = u.r > 0 and "shoot" or (d.energyMake > 19 or d.energyUpkeep < 0 or d.windGenerator > 0 or d.tidalGenerator > 0) and "energy"
				local fine = want == "shoot" and u.dealt > 5 or want == "energy" and u.best > 0 or not want and u.unit
				if want == "energy" and d.customParams.sl_house and d.metalMake > 0 and (u.metal or 0) <= 0 then fine = false end
				if not u.skip then all = all + 1; if fine then good = good + 1 end end
				Spring.Echo(("SLTOWN %s %s %s | dealt %d energy %.1f metal %.1f range %d | %s"):format(u.skip and "skip" or fine and "ok" or not u.x and "NOPLACE" or not u.unit and "NOTSPAWNED" or "NO", d.name, want or "stand", u.dealt, u.best, u.metal or 0, u.r, d.customParams.i18n_en_humanname or "normal"))
			end
			Spring.Echo("SLTOWN done " .. good .. " of " .. all); Spring.SendCommands("quitforce")
		end
	end
end
