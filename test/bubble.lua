-- A storage stands beside a shielded unit while rocket bots outside shoot it. How much does the bubble soak up?
function widget:GetInfo() return { name = "SL bubble", desc = "test", layer = 0, enabled = true } end
local rows = {}
function widget:Initialize()
	local by = {}
	for id, d in pairs(UnitDefs) do local cp = d.customParams
		if cp.sl_power == "shield" and not d.canFly and d.minWaterDepth <= 0 then
			local h = cp.i18n_en_humanname .. " "
			local k = h:find("Aegis ") and 4 or h:find("Dome ") and 3 or h:find("Guardian ") and 2 or 1
			by[k] = by[k] or {}; table.insert(by[k], d)
		end
	end
	for k = 1, 4 do local t = by[k] or {}; table.sort(t, function(a, b) return a.metalCost < b.metalCost end)
		for i = 1, math.min(6, #t) do rows[#rows + 1] = { d = t[math.floor((i - 1) * #t / math.min(6, #t)) + 1], k = k } end end
	rows[#rows + 1] = { k = 0 }
	Spring.SendCommands("cheat", "globallos", "godmode 3")
end
function widget:GameFrame(f)
	if f == 30 then
		for i, r in ipairs(rows) do
			r.x, r.z = 700 + (i - 1) % 5 * 1500, 700 + math.floor((i - 1) / 5) * 1300
			r.r = r.d and tonumber(r.d.customParams.shield_radius) or 100
			r.off = math.min(130, r.r * 0.8)
			if r.d then Spring.SendCommands(("give 1 %s 1 @%d,300,%d"):format(r.d.name, r.x, r.z)) end
			Spring.SendCommands(("give 1 armestor 1 @%d,300,%d"):format(r.x + 130, r.z), ("give 3 tough_corstorm 0 @%d,300,%d"):format(r.x + 560, r.z))
		end
	elseif f > 60 and f % 30 == 0 then
		for _, id in ipairs(Spring.GetAllUnits()) do
			local x, _, z = Spring.GetUnitPosition(id); local n = UnitDefs[Spring.GetUnitDefID(id)].name
			for _, r in ipairs(rows) do if math.abs(r.x + 200 - x) < 640 and math.abs(r.z - z) < 500 then
				if n == "armestor" then r.box = id elseif n == "tough_corstorm" then if f % 150 == 0 and r.box then Spring.GiveOrderToUnit(id, CMD.ATTACK, { r.box }, 0) end
				elseif r.d and n == r.d.name then r.unit = id; Spring.GiveOrderToUnit(id, CMD.FIRE_STATE, { 0 }, 0); Spring.GiveOrderToUnit(id, CMD.MOVE_STATE, { 0 }, 0); local _, p = Spring.GetUnitShieldState(id); r.low = math.min(r.low or 1e9, p or 1e9) end
			end end
		end
		for _, r in ipairs(rows) do if r.box and not r.hurt then local h, m = Spring.GetUnitHealth(r.box); if not h or h < m - 5 then r.hurt = f end end end
		if f >= 2400 then
			for _, r in ipairs(rows) do Spring.Echo(("SLBUB %s radius %d power %s lowest %s neighbour %s | %s"):format(({ [0] = "none", "personal", "wide", "dome", "aegis" })[r.k], r.r, r.d and r.d.customParams.shield_power or 0, r.low and math.floor(r.low) or "-", r.hurt and ("hurt after %.0fs"):format((r.hurt - 150) / 30) or "never hurt", r.d and r.d.metalCost .. "m " .. r.d.customParams.i18n_en_humanname or "")) end
			Spring.SendCommands("quitforce")
		end
	end
end
