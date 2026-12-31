-- Test only: one tough shooter per weapon type.
local function copy(t) if type(t) ~= "table" then return t end local o = {} for k, v in pairs(t) do o[k] = copy(v) end return o end
for _, n in ipairs({ "corlevlr", "corstorm", "corak", "armzeus", "armbeaver", "armwar", "corjanus", "armjanus", "corpyro_o" }) do
	local s = SL.k[5](n)
	if s then local d = copy(s); d.health = 900000; d.speed = 1; UnitDefs["tough_" .. n] = d end
end
