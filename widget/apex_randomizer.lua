-- Optional helper for Apex Randomizer games. Does nothing in any other game.
-- Posts the seed and a link in chat once the game starts. One player in the game having it is enough.
-- No "https://": the game cuts chat lines at a double slash.
local SITE = "apexearth.github.io/apex-randomizer/#"

function widget:GetInfo()
	return {
		name = "Apex Randomizer",
		desc = "Posts the seed of an Apex Randomizer game",
		author = "Apex Randomizer",
		date = "2026",
		license = "GNU GPL, v2 or later",
		layer = 0,
		enabled = true,
	}
end

local code, said, sayAt

function widget:Initialize()
	for _, com in ipairs({ "armcom", "corcom", "legcom" }) do
		local d = UnitDefNames[com]
		code = code or d and d.customParams.sl_code
	end
	if not code then
		widgetHandler:RemoveWidget()
		return
	end
	-- One player speaks for everyone: the lowest player number that has this widget.
	local me = Spring.GetMyPlayerID()
	local _, _, spec = Spring.GetPlayerInfo(me, false)
	sayAt = 90 + me * 60 + (spec and 1800 or 0)
	if Spring.GetGameFrame() > 0 or Spring.IsReplay() then said = true end
end

function widget:AddConsoleLine(line)
	if line:find("Apex Randomizer: this game's seed", 1, true) then said = true end
end

function widget:GameFrame(f)
	if said or f < sayAt then return end
	said = true
	-- Two lines, because chat drops everything after 128 characters.
	Spring.SendCommands("say Apex Randomizer: this game's seed is " .. code:match("[^%.]+$"), "say Every unit: " .. SITE .. code)
end
