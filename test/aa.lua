-- Normal anti-air towers shoot at rolled flyers. Prints the damage each takes, planes and converted ground bodies apart.
function widget:GetInfo() return { name = "SL aa", desc = "test", layer = 0, enabled = true } end
local rows, made = {}, {}
function widget:Initialize()
	local a, b = {}, {}
	for id, d in pairs(UnitDefs) do local cp = d.customParams
		if d.canFly and (cp.sl_key or cp.sl_con and cp.sl_body) then local t = UnitDefNames[cp.sl_body].canFly and a or b; t[#t + 1] = d end
	end
	for _, t in ipairs({ a, b }) do table.sort(t, function(x, y) return x.name < y.name end); for i = 1, math.min(20, #t) do local d = t[math.floor((i - 1) * #t / math.min(20, #t)) + 1]; rows[#rows + 1] = { d = d, kind = t == a and "plane" or "converted", low = d.health } end end
	Spring.SendCommands("cheat", "globallos", "godmode 3")
end
function widget:GameFrame(f)
	if f == 30 then
		for i, r in ipairs(rows) do
			r.x, r.z = 700 + (i - 1) % 7 * 1050, 700 + math.floor((i - 1) / 7) * 900
			Spring.SendCommands(("give 1 %s 0 @%d,300,%d"):format(r.d.name, r.x, r.z), ("give 4 corrl 1 @%d,300,%d"):format(r.x + 150, r.z))
		end
	elseif f > 60 and f % 15 == 0 then
		for _, r in ipairs(rows) do
			if r.id and not r.dead then local h = Spring.GetUnitHealth(r.id); if h then r.low = math.min(r.low, h); local x, y, z = Spring.GetUnitPosition(r.id); local near = 1e9; for _, t in ipairs(Spring.GetUnitsInCylinder(x, z, 1500)) do if Spring.GetUnitTeam(t) == 1 then near = math.min(near, Spring.GetUnitSeparation(r.id, t)) end end r.at = ("nearest tower %d, height %d, "):format(near, y - Spring.GetGroundHeight(x, z)) end; if f % 60 == 0 then Spring.GiveOrderToUnit(r.id, CMD.FIRE_STATE, { 0 }, 0); Spring.GiveOrderToUnit(r.id, CMD.IDLEMODE, { 0 }, 0); Spring.GiveOrderToUnit(r.id, CMD.MOVE, { r.x + (f % 120 == 0 and 60 or -60), 0, r.z }, 0) end end
		end
		if f >= 1500 then
			local hit = 0
			for _, r in ipairs(rows) do
				local lost = r.dead and r.d.health or r.d.health - r.low
				if lost > 20 then hit = hit + 1 end
				Spring.Echo(("SLAA %s %s lost %d of %d%s (%d metal) %s"):format(lost > 20 and "ok" or not r.id and "NOT SPAWNED" or "NO", (r.at or "") .. r.kind, lost, r.d.health, r.dead and (" dead after %.1fs"):format((r.dead - r.first) / 30) or "", r.d.metalCost, r.d.customParams.i18n_en_humanname))
			end
			Spring.Echo("SLAA done hurt " .. hit .. " of " .. #rows); Spring.SendCommands("quitforce")
		end
	end
end
function widget:UnitCreated(id, ud) local x, _, z = Spring.GetUnitPosition(id); for _, r in ipairs(rows) do if r.d.id == ud and not r.id and r.x and math.abs(r.x - x) + math.abs(r.z - z) < 300 then r.id = id end end end
function widget:UnitDamaged(id, _, _, dmg) for _, r in ipairs(rows) do if r.id == id and not r.first then r.first = Spring.GetGameFrame() end end end
function widget:UnitDestroyed(id) for _, r in ipairs(rows) do if r.id == id then r.dead = Spring.GetGameFrame(); r.first = r.first or r.dead end end end
