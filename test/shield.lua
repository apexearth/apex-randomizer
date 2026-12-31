-- One shielded unit per shooter type: what do the bubble and the unit under it lose?
function widget:GetInfo() return { name = "SL shield", desc = "test", layer = 0, enabled = true } end
local pick, rows = nil, {}
local S = { "corlevlr", "corstorm", "corak", "armzeus", "armwar", "armjanus" }
function widget:Initialize()
	for id, d in pairs(UnitDefs) do if d.customParams.sl_power == "shield" and not d.canFly and (not pick or d.health > pick.health) then pick = d end end
	Spring.Echo("SLSHIELD unit " .. pick.name .. " " .. pick.customParams.i18n_en_humanname)
	Spring.SendCommands("cheat", "globallos", "godmode 3")
end
function widget:GameFrame(f)
	if f == 30 then
		for i, n in ipairs(S) do
			local x, z = 1500 + (i - 1) % 3 * 2200, 1500 + math.floor((i - 1) / 3) * 2500
			rows[i] = { n = n, x = x, z = z }
			Spring.SendCommands(("give 1 %s 1 @%d,300,%d"):format(pick.name, x, z), ("give 2 tough_%s 0 @%d,300,%d"):format(n, x + 170, z))
		end
	elseif f > 45 and f % 45 == 0 and f <= 1400 then
		for _, id in ipairs(Spring.GetAllUnits()) do
			local x, _, z = Spring.GetUnitPosition(id)
			if Spring.GetUnitTeam(id) == 1 and Spring.GetUnitDefID(id) == pick.id then
				Spring.GiveOrderToUnit(id, CMD.FIRE_STATE, { 0 }, 0)
				for _, r in ipairs(rows) do if math.abs(r.x - x) + math.abs(r.z - z) < 500 then
					local hp, mx = Spring.GetUnitHealth(id)
					local _, p = Spring.GetUnitShieldState(id)
					r.log = (r.log or "") .. (" %d/%d"):format(p or -1, mx - hp)
				end end
			end
		end
	elseif f == 1410 then
		for _, r in ipairs(rows) do Spring.Echo("SLSHIELD " .. r.n .. " [" .. WeaponDefs[UnitDefNames["tough_" .. r.n].weapons[1].weaponDef].type .. "] bubble/damage:" .. (r.log or " none")) end
		Spring.SendCommands("quitforce")
	end
end
