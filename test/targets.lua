-- Test only: things to shoot at that never die or shoot back.
local function copy(t) if type(t) ~= "table" then return t end local o = {} for k, v in pairs(t) do o[k] = copy(v) end return o end
for name, from in pairs({ sltarget = "corlab", sltargetair = "armkam", sltargetsea = "corsy" }) do
	local d = copy(SL.k[5](from)) -- the original: the shuffle may have turned this name into something else
	d.health, d.autoheal, d.weapons, d.weapondefs, d.buildoptions, d.metalcost, d.corpse = 9000000, 0, {}, {}, {}, 5000, nil
	d.customparams = {}
	d.footprintx, d.footprintz, d.yardmap = 4, 4, nil
	d.builder, d.canfly = nil, d.canfly
	UnitDefs[name] = d
end
-- Plenty of energy, so a silent gun is a broken gun.
for _, n in ipairs({ "armcom", "corcom", "legcom" }) do local d = UnitDefs[n]; if d then d.energymake, d.energystorage = 100000, 1000000 end end
