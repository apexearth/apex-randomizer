-- Logs what the AIs build each minute; quits at the frame in the lobby setting sltest_end.
function widget:GetInfo() return { name = "SL watch", desc = "test", layer = 0, enabled = true } end
local made, kinds = {}, {}
function widget:Initialize() Spring.SendCommands("specfullview 1") end
function widget:UnitFinished(id, ud, team)
	local d = UnitDefs[ud]
	made[team] = made[team] or { labs = {}, n = 0, seen = {}, kinds = 0, cons = 0 }
	local m, hn = made[team], d.customParams.i18n_en_humanname or d.name
	if d.isFactory then m.labs[#m.labs + 1] = hn .. "@" .. math.floor(Spring.GetGameFrame() / 1800)
	elseif d.customParams.sl_key then m.n = m.n + 1; if not m.seen[ud] then m.seen[ud] = true; m.kinds = m.kinds + 1; if m.kinds <= 14 then m.eg = (m.eg and m.eg .. ", " or "") .. hn end end
	elseif d.speed > 0 then m.cons = m.cons + 1 end
end
function widget:GameFrame(f)
	if f % 5400 == 0 and f > 0 then
		for t, m in pairs(made) do Spring.Echo(("SLWATCH min %d team %d: %d shuffled units of %d kinds, %d others, labs: %s"):format(f / 1800, t, m.n, m.kinds, m.cons, table.concat(m.labs, ", "))) end
	end
	if f == (tonumber(Spring.GetModOptions().sltest_end) or 27000) then for t, m in pairs(made) do Spring.Echo("SLWATCH kinds team " .. t .. ": " .. tostring(m.eg)) end Spring.SendCommands("quitforce") end
end
