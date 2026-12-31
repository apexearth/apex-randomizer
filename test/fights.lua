-- Counts, for every kind of unit, what was built, what was lost and the enemy value it destroyed. For replays and AI games.
-- Value is metal: damage counts as its share of the target's health times the target's price.
function widget:GetInfo() return { name = "SL fights", desc = "test", layer = 0, enabled = true } end

local T, last, stopped = {}, 0, false
local function row(id) local t = T[id]; if not t then t = { built = 0, lost = 0, dealt = 0, static = 0, taken = 0, kills = 0 }; T[id] = t end return t end
local ally = {}
local function side(team) if ally[team] == nil then ally[team] = select(6, Spring.GetTeamInfo(team, false)) or team end return ally[team] end

local function report()
	if stopped then return end
	stopped = true
	Spring.Echo("SLFIGHT frames " .. last)
	for id, t in pairs(T) do
		local d = UnitDefs[id]
		Spring.Echo(string.format("SLFIGHT %s|%s|%d|%d|%d|%d|%d|%d|%d|%s|%s", d.name, d.customParams.sl_key or "-", d.metalCost, t.built, t.lost, t.dealt, t.static, t.taken, t.kills,
			d.speed > 0 and "mobile" or "building", d.customParams.i18n_en_humanname or d.humanName or d.translatedHumanName or d.name))
	end
end

function widget:Initialize() Spring.SendCommands("specfullview 3", "setmaxspeed 60", "setminspeed 60") end
function widget:UnitFinished(_, id) local t = row(id); t.built = t.built + 1 end
function widget:UnitDamaged(unit, id, team, damage, paralyzer, _, _, _, from, fromTeam)
	if paralyzer or not from or not fromTeam or side(team) == side(fromTeam) then return end
	local hp, max = Spring.GetUnitHealth(unit)
	local d = UnitDefs[id]
	local got = math.min(damage, damage + (hp or 0)) / (max or d.health) * d.metalCost   -- overkill does not count
	if got <= 0 then return end
	local a = row(from)
	if d.speed > 0 then a.dealt = a.dealt + got else a.static = a.static + got end
	row(id).taken = row(id).taken + got
end
function widget:UnitDestroyed(_, id, team, _, from, fromTeam)
	if fromTeam and side(team) ~= side(fromTeam) then row(id).lost = row(id).lost + 1; if from then row(from).kills = row(from).kills + 1 end end
end
function widget:GameFrame(f) last = f; if f == 30 then Spring.SendCommands("specfullview 3", "setmaxspeed 60", "setminspeed 60") end if f % 9000 == 0 then Spring.Echo("SLFIGHT at " .. f) end end
function widget:GameOver() report(); Spring.SendCommands("quitforce") end
function widget:Shutdown() report() end
