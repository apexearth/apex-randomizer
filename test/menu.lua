-- Opens build menus and the zoomed-out icon view, takes pictures, quits.
function widget:GetInfo() return { name = "SL menu", desc = "test", layer = 0, enabled = true } end
local ids = {}
local function cam(h) Spring.SetCameraState({ name = "ta", mode = 1, px = 3600, py = 0, pz = 2800, height = h, angle = 0.4, flipped = -1 }, 0) end
function widget:Initialize() Spring.SendCommands("cheat", "globallos", "godmode 3") end
function widget:UnitFinished(id, ud, t) ids[UnitDefs[ud].name] = id end
function widget:UnitCreated(id, ud, t) ids[UnitDefs[ud].name] = id end
function widget:GameFrame(f)
	if f == 5 then Spring.SendCommands("team 0")
	elseif f == 40 then
		for i, n in ipairs({ "armlab", "armalab", "armack", "slarm2armack" }) do Spring.SendCommands(("give 1 %s 0 @%d,240,%d"):format(n, 3000 + i * 260, 2700)) end
		local i = 0
		for _, o in ipairs(UnitDefNames.armshltx.buildOptions) do i = i + 1; Spring.SendCommands(("give 1 %s 0 @%d,240,%d"):format(UnitDefs[o].name, 2900 + i % 6 * 250, 3000 + math.floor(i / 6) * 250)) end
	elseif f == 90 then cam(1600); Spring.SelectUnitArray({ ids.armlab })
	elseif f == 130 then Spring.SendCommands("screenshot png")
	elseif f == 140 then Spring.SelectUnitArray({ ids.slarm2armack })
	elseif f == 180 then Spring.SendCommands("screenshot png")
	elseif f == 190 then cam(6500)
	elseif f == 230 then Spring.SendCommands("screenshot png")
	elseif f == 260 then Spring.SendCommands("quitforce") end
end
