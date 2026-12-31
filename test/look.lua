-- Lines up every rolled land and air unit of faction 1, a row per tier, takes pictures, quits. No widget of ours is loaded.
function widget:GetInfo() return { name = "SL look", desc = "test", layer = 0, enabled = true } end
local X, Z, com = 2300, 2000
local function cam(x, z, h) Spring.SetCameraState({ name = "ta", mode = 1, px = x, py = 0, pz = z, height = h, angle = 0.5, flipped = -1 }, 0) end
function widget:Initialize() Spring.SendCommands("cheat", "globallos", "godmode 3") end
function widget:UnitCreated(id, ud) if UnitDefs[ud].name == "armcom" then com = com or id end end
function widget:GameFrame(f)
	if f == 5 then Spring.SendCommands("team 0", "hideinterface 0")
	elseif f == 40 then
		local rows = {}
		for _, d in pairs(UnitDefs) do
			local fac, t, l, i = (d.customParams.sl_key or ""):match("^(%d)%.(%d)%.(%d)%.(%d+)$")
			if fac == "0" and l ~= "2" then rows[tonumber(t)] = rows[tonumber(t)] or {}; rows[tonumber(t)][l * 20 + i] = d.name end
		end
		for t, r in pairs(rows) do for k, n in pairs(r) do
			local c = math.floor(k / 20) * 8 + k % 20
			Spring.SendCommands(("give 1 %s 0 @%d,240,%d"):format(n, X + c * 210, Z + t * 330))
		end end
	elseif f == 150 then cam(X + 1550, Z + 480, 1750)
	elseif f == 190 then Spring.SendCommands("screenshot png")
	elseif f == 200 and com then Spring.SelectUnitArray({ com })
	elseif f == 240 then Spring.SendCommands("screenshot png")
	elseif f == 270 then Spring.SendCommands("quitforce") end
end
