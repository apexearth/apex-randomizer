-- For replays: every mobile constructor that jumps, is carried, cloaks, sinks, or goes without being killed.
function widget:GetInfo() return { name = "SL vanish", desc = "test", layer = 1, enabled = true } end
local T, F = {}, 0
local function say(id, t, what) Spring.Echo(("SLVAN f%d %s %d %s (%s) at %d,%d h%d: %s"):format(F, t.who, id, t.name, t.hn, t.x or -1, t.z or -1, (t.y or 0) - (t.x and Spring.GetGroundHeight(t.x, t.z) or 0), what)) end
local function add(id, ud, team)
	local d = UnitDefs[ud]
	if not d.isMobileBuilder or d.customParams.iscommander or #d.buildOptions < 8 then return end
	local _, leader, _, ai = Spring.GetTeamInfo(team, false)
	T[id] = { d = d, name = d.name, hn = d.customParams.i18n_en_humanname or d.name, who = ai and ("AI" .. team) or Spring.GetPlayerInfo(leader, false) or "?" }
end
function widget:UnitFinished(id, ud, team) add(id, ud, team) end
function widget:UnitGiven(id, ud, team) if T[id] then say(id, T[id], "given to team " .. team); add(id, ud, team) end end
function widget:UnitLoaded(id, _, _, by) if T[id] then say(id, T[id], "picked up by " .. UnitDefs[Spring.GetUnitDefID(by)].name) end end
function widget:UnitUnloaded(id) if T[id] then say(id, T[id], "set down") end end
function widget:UnitCloaked(id) if T[id] then say(id, T[id], "cloaked") end end
function widget:UnitDecloaked(id) if T[id] then say(id, T[id], "decloaked") end end
function widget:UnitDestroyed(id, _, _, by, byDef) local t = T[id]; if t then
	local h = t.h or 0
	say(id, t, (by or byDef) and "killed by " .. (byDef and UnitDefs[byDef].name or "?") or ("GONE with no killer, last health %d%%"):format(h * 100)); T[id] = nil end end
function widget:GameFrame(f)
	F = f
	if f % 10 ~= 0 then return end
	for id, t in pairs(T) do
		local x, y, z = Spring.GetUnitPosition(id)
		if x then
			local h, m = Spring.GetUnitHealth(id); t.h = h and h / m
			if t.x then
				local far = math.sqrt((x - t.x) ^ 2 + (z - t.z) ^ 2)
				local ox, oy, oz = t.x, t.y, t.z
				if far > 60 + t.d.speed * 0.7 then say(id, t, ("JUMPED %d to %d,%d"):format(far, x, z)) end
				if not t.d.canFly and math.abs(y - oy) > 90 then say(id, t, ("height went from %d to %d"):format(oy, y)) end
				local out = x < 0 or z < 0 or x > Game.mapSizeX or z > Game.mapSizeZ
				if out and not t.out then say(id, t, "LEFT THE MAP") end; t.out = out
				local under = not t.d.canFly and y < Spring.GetGroundHeight(x, z) - 25
				if under and not t.under then say(id, t, "UNDER THE GROUND") end; t.under = under
				local hid = Spring.GetUnitNoDraw and Spring.GetUnitNoDraw(id)
				if hid ~= t.hid then say(id, t, "drawing turned " .. (hid and "OFF" or "on")) end; t.hid = hid
			end
			t.x, t.y, t.z = x, y, z
		end
	end
end
