-- Test only: untouched copies of normal units for test/duel.lua to fight against, and commanders with plenty of energy.
for _, n in ipairs({ "armpw", "armstump", "armrock", "armsam", "armzeus", "armbull", "corstorm", "armyork", "corcan" }) do
	local d = SL.k[3](SL.k[5](n))
	if d then d.customparams = d.customparams or {}; d.customparams.i18n_en_humanname = "Reference " .. n; UnitDefs["slref" .. n] = d else Spring.Echo("no reference " .. n) end
end
for _, n in ipairs({ "armcom", "corcom", "legcom" }) do local d = UnitDefs[n]; if d then d.energymake, d.energystorage = 100000, 1000000 end end
