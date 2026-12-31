function widget:GetInfo() return { name = "SL quit", desc = "ends a test early", layer = 0, enabled = true } end
local n = 0
function widget:GameFrame(f) n = f; if f >= 30 then Spring.Echo("SLTEST reached frame " .. f); Spring.SendCommands("quitforce") end end
