-- Test only: commanders pay for everything.
for _, n in ipairs({ "armcom", "corcom", "legcom" }) do local d = UnitDefs[n]; if d then d.energymake, d.energystorage, d.metalmake, d.metalstorage = 200000, 9000000, 50000, 9000000 end end
