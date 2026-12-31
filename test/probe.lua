-- Prints what the game ended up with, then leaves.
function widget:GetInfo() return { name = "SL probe", desc = "test", layer = 0, enabled = true } end
function widget:Initialize()
	for id, d in pairs(UnitDefs) do
		local k = d.customParams.sl_key
		if k then Spring.Echo("SLUNIT " .. k .. " " .. d.metalCost .. " " .. d.health .. " " .. d.speed .. " " .. d.name .. " " .. d.customParams.i18n_en_humanname) end
	end
	for id, d in pairs(UnitDefs) do local cp = d.customParams
		if cp.sl_house then Spring.Echo(("SLHOUSE %s %.2f %.2f 0 %.3f %s"):format(d.name, d.metalCost, d.health, d.extractsMetal > 0 and d.extractsMetal * 1000 or d.energyMake > 19 and d.energyMake or 0, cp.i18n_en_humanname)) end
	end
	for id, d in pairs(UnitDefs) do
		local k = d.customParams.sl_con
		if k then
			local m = {}
			for _, b in pairs(d.buildOptions) do local x = UnitDefs[b]; if not (x.buildOptions and #x.buildOptions > 0) then m[#m + 1] = x.name end end
			Spring.Echo("SLCON " .. k .. "." .. (d.name:match("^sl(...)") or d.name:sub(1, 3)) .. " " .. d.metalCost .. " " .. d.health .. " " .. d.speed .. " " .. d.buildSpeed .. " " .. tostring(d.customParams.i18n_en_humanname) .. " |" .. table.concat(m, " "))
		end
	end
	for _, n in ipairs({ "armcom", "armlab", "armck", "armalab", "armack", "armshltx", "slarm2armack", "slarm30" }) do
		local d = UnitDefNames[n]
		if d then
			local o = {}
			for _, b in pairs(d.buildOptions) do local x = UnitDefs[b]; if d.name:find("com") or #d.buildOptions > 13 then if x.buildOptions and #x.buildOptions > 0 then o[#o + 1] = x.name end else o[#o + 1] = x.name end end
			Spring.Echo("SLTREE " .. n .. " (" .. tostring(d.customParams.i18n_en_humanname) .. ", " .. d.metalCost .. "m, bp " .. d.buildSpeed .. "): " .. table.concat(o, " "))
		else Spring.Echo("SLTREE " .. n .. " missing") end
	end
end
function widget:GameFrame(f) if f == 60 then Spring.Echo("SLTEST reached frame " .. f); Spring.SendCommands("quitforce") end end
