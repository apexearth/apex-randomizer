-- One unit per special power: is the power really there in the running game?
function widget:GetInfo() return { name = "SL powers", desc = "test", layer = 0, enabled = true } end
local pick, unit, grown = {}, {}, {}
function widget:Initialize()
	for id, d in pairs(UnitDefs) do local p = d.customParams.sl_power; if p and d.minWaterDepth <= 0 and not d.canFly and not d.customParams.sl_key:find("^%d%.1") and (not pick[p] or d.name < pick[p].name) then pick[p] = d end end
	Spring.SendCommands("cheat", "globallos", "godmode 3")
end
function widget:UnitCreated(id, ud)
	local d = UnitDefs[ud]
	for p, x in pairs(pick) do if x == d then unit[p] = unit[p] or id end end
	if pick.learn and d.name == pick.learn.customParams.evolution_target then grown[1] = d.customParams.i18n_en_humanname end
end
function widget:GameFrame(f)
	if f == 30 then
		local i = 0
		for p, d in pairs(pick) do i = i + 1; local x, z = 900 + i % 4 * 1500, 900 + math.floor(i / 4) * 1700; Spring.SendCommands(("give 1 %s 0 @%d,300,%d"):format(d.name, x, z), ("give 1 sltarget 1 @%d,300,%d"):format(x + 160, z)) end
	elseif f == 150 and unit.cloak then Spring.GiveOrderToUnit(unit.cloak, 37382, { 1 }, 0); Spring.GiveOrderToUnit(unit.cloak, CMD.FIRE_STATE, { 0 }, 0); Spring.GiveOrderToUnit(unit.cloak, CMD.STOP, {}, 0); Spring.GiveOrderToUnit(unit.cloak, CMD.MOVE, { 4000, 0, 4600 }, 0)
	elseif f == 900 then
		local W = function(d) for _, w in ipairs(d.weapons) do local x = WeaponDefs[w.weaponDef]; if x.type ~= "Shield" then return x end end end
		local say = {
			cloak = function(d) return "cloaked now: " .. tostring(Spring.GetUnitIsCloaked(unit.cloak)) end,
			regen = function(d) return "heals " .. d.autoHeal .. " of " .. d.health end,
			blast = function(d) return "death blast " .. tostring(d.deathExplosion) end,
			jam = function(d) return "jams " .. tostring(Spring.GetUnitSensorRadius(unit.jam, "radarJammer")) end,
			twin = function(d) return "projectiles " .. (function() local s = "" for _, w in ipairs(d.weapons) do s = s .. " " .. WeaponDefs[w.weaponDef].projectiles end return s end)() end,
			shove = function(d) return "impulse " .. tostring(W(d).damages.impulseFactor) end,
			learn = function(d) return "grew into: " .. tostring(grown[1]) end,
			shield = function(d) return "bubble " .. tostring(select(2, Spring.GetUnitShieldState(unit.shield))) end,
			cluster = function(d) return "splits into " .. tostring(W(d).customParams.cluster_number) .. " " .. tostring(W(d).customParams.cluster_def) end,
			bounce = function(d) return "bounces " .. tostring(W(d).numbounce) end,
		}
		for p, fn in pairs(say) do local ok, r = pcall(function() return pick[p].customParams.i18n_en_humanname .. ": " .. fn(pick[p]) end); Spring.Echo("SLPOWER " .. p .. " | " .. tostring(r)) end
		Spring.SendCommands("quitforce")
	end
end
