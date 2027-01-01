-- Reinvented buildings. The roll is the same as house in core.js.
local core, floor, max, min, sqrt = SL.core, math.floor, math.max, math.min, math.sqrt
local c, code, copy, n0, get, mul, build, hurt, fly, hover, power = unpack(SL.k)
local num, hash, filter, nice = SL.num, SL.hash, SL.filter, SL.nice

local WIDE, TIGHT, SPOT = { 50, 65, 80, 100, 125, 160, 200, 250 }, { 65, 80, 90, 100, 110, 125, 140, 160 }, { 80, 90, 100, 110, 125, 140, 110, 125 }
local REACH, NANO, GUNR, EFF = { 70, 80, 90, 110, 125, 140, 160, 180 }, { 75, 100, 100, 125, 150 }, { 75, 85, 100, 100, 115, 130 }, { 85, 90, 100, 100, 110, 120 }
local ECO, WAR = { "shield", "cloak", "regen", "blast", "metal" }, { "shield", "cloak", "regen", "blast", "jam", "twin", "shove", "cluster", "bounce" }

-- Matching buildings of all factions roll together, so nobody opens with a worse economy.
local function family(b)
	if ("mcsnr"):find(b.j) then return b.j .. b.t end
	if b.j == "e" then return (b.id:sub(4):gsub("^uw", ""):gsub("^anaval", ""):gsub("^advgeo", "ageo"):gsub("^fusion", "fus")) end
	return b.id
end

local function roll(b, U)
	local st = hash(hash({ 1, 2, 3, 4 }, c.seed), "house" .. family(b))
	local function r(k) return num(hash(st, k)) end
	local j = b.j
	local arms = j == "g" or j == "a" or j == "t"
	local u = { b = b, q = 100, rng = 100, eff = 100, luck = 0, L = 1 }
	if j == "k" or j == "b" or arms and not b.slots or r("odd") % 100 >= c.houses then return end
	local wind = b.id:sub(4) == "win"
	if j == "r" or j == "u" then u.rng = REACH[r("q") % 8 + 1]
	elseif j == "m" then u.q = SPOT[r("q") % 8 + 1]
	else u.q = (b.t == 1 and not arms and TIGHT or WIDE)[r("q") % 8 + 1] end
	if wind then u.q = max(100, u.q) end
	if j == "c" then u.eff = EFF[r("eff") % 6 + 1] elseif j == "n" then u.rng = NANO[r("rng") % 5 + 1] end
	if arms then
		u.gun = b
		u.rng = GUNR[r("rng") % 6 + 1]
		u.luck = (r("l1") % 101 + r("l2") % 101 - 100) * c.spread
		u.L = u.luck >= 0 and 1 + u.luck / 8000 or 1 / (1 - u.luck / 8000)
		if not b.high and r("gun") % 2 == 0 then
			local cand = filter(U, function(g) return g.g and SL.has(c, g) and g.w ~= "Bomb" and (g.w == "Torpedo") == (j == "t") and (g.aa == 1) == (j == "a") and g.w ~= b.w and g.r * 5 >= b.r * 3 and g.r * 5 <= b.r * 8 and g.m <= b.m * 6
				and (c.legion or g.id:sub(1, 3) ~= "leg") end)
			if #cand > 0 then u.gun = cand[r("which") % #cand + 1] end
		end
	end
	if j ~= "w" and r("pow") % 100 < 35 then
		local w = arms and u.gun.w
		local list = arms and filter(WAR, function(p)
			if p == "cluster" or p == "bounce" then return w == "Cannon" elseif p == "twin" then return w ~= "Beam" and w ~= "Flame" elseif p == "shove" then return w ~= "Stun" and w ~= "Beam" end
			return true
		end) or filter(ECO, function(p) return p ~= "metal" or j == "e" end)
		u.pow = list[r("kind") % #list + 1]
		if u.pow == "shield" then u.bub = SL.bubble(r("bub")) end
	end
	local q, g = u.q / 100, u.rng / 100
	u.pay = ((j == "r" or j == "u") and g ^ 1.2 or (arms or j == "w") and q or (q > 1 and q ^ 0.75 or q) * (j == "n" and g ^ 0.5 or 1)) * u.eff / 100 * (u.pow == "metal" and 1.2 or (arms or u.pow == "shield") and SL.pay(u) or 1) * (c.fair and u.L or 1)
	return u
end

-- What a building is called and what changed, in a few words.
local function words(u, dps)
	local b, n, s = u.b, {}, max(u.q, (u.b.j == "r" or u.b.j == "u") and u.rng or 0)
	if b.j == "r" or b.j == "u" then s = u.rng end
	n[1] = s >= 200 and "Grand" or s >= 125 and "Rich" or s <= 65 and "Tiny" or s <= 80 and "Small" or nil
	if u.gun then
		n[1] = s >= 200 and "Mighty" or s >= 125 and "Heavy" or s <= 65 and "Flimsy" or s <= 80 and "Light" or nil
		if u.rng > 100 then n[#n + 1] = "Long" elseif u.rng < 100 then n[#n + 1] = "Short" end
	end
	n[#n + 1] = u.pow == "metal" and "Golden" or SL.pword(u)
	if u.gun and u.gun ~= b then n[#n + 1] = u.gun.aa == 1 and "Flak" or u.gun.w end
	n[#n + 1] = b.n
	return table.concat(n, " ")
end
local JOB = { m = "metal", c = "conversion", s = "storage", n = "build speed", e = "energy", w = "health", g = "strength", a = "strength", t = "strength", r = "reach", u = "reach" }

local function stretch(w, g)
	if g == 1 or w.weapontype == "Shield" then return end
	mul(w, "range", g); w.range = floor(n0(w.range) + 0.5)
	if g > 1 then
		if w.weapontype == "Cannon" then mul(w, "weaponvelocity", sqrt(g) * 1.02) end
		mul(w, "flighttime", g); mul(w, "weapontimer", g)
	end
end

local function make(u)
	local b, j = u.b, u.b.j
	local o = get(b.id)
	local q, g, d = u.q / 100, u.rng / 100, nil
	u.metal = max(1, nice(n0(o.metalcost) * u.pay))
	local name = words(u)
	if u.gun then
		local keep = o.customparams
		local dps = b.dps * q * u.L * g ^ -0.8 * (u.gun ~= b and max(0.5, min(1.5, (b.r / u.gun.r) ^ 0.8)) * (u.gun.w == "Stun" and 0.5 or 1) or 1)
		d = build({ fix = true, body = b, gun = u.gun, mv = b.wet and "sea" or "fix", k = u.pay * 100, metal = u.metal, hpk = q ^ 0.9 * u.L, ownk = dps / b.dps, gunk = dps / u.gun.dps, spk = 1, pow = u.pow, bub = u.bub, hue = u.hue, name = name, key = b.id }, b.t - 1)
		for _, w in pairs(d.weapondefs) do stretch(w, g); local x = w.customparams if x and x.speceffect_def then x.speceffect_def = b.id .. "_slsplit" end end
		d.customparams.unitgroup, d.customparams.armordef = keep.unitgroup, keep.armordef
	else
		d = copy(o)
		d.metalcost = u.metal
		mul(d, "energycost", u.pay); mul(d, "buildtime", u.pay)
		mul(d, "health", (j == "w" or j == "m") and q or q ^ 0.9)
		local cp = d.customparams
		if j == "m" then mul(d, "extractsmetal", q); mul(d, "energyupkeep", q); mul(d, "metalstorage", q)
		elseif j == "c" then cp.energyconv_capacity = floor(n0(cp.energyconv_capacity) * q + 0.5); cp.energyconv_efficiency = n0(cp.energyconv_efficiency) * u.eff / 100
		elseif j == "s" then mul(d, "energystorage", q); mul(d, "metalstorage", q)
		elseif j == "n" then mul(d, "workertime", q); mul(d, "builddistance", g)
		elseif j == "e" then
			local out = max(0, n0(d.energymake)) + max(0, -n0(d.energyupkeep))
			mul(d, "energymake", q); mul(d, "tidalgenerator", q); mul(d, "energystorage", q)
			if n0(d.energyupkeep) < 0 then mul(d, "energyupkeep", q) end
			if n0(d.windgenerator) > 0 then d.energymake = 12 * (q - 1); out = 12 elseif n0(d.tidalgenerator) > 0 then out = 18 end
			if u.pow == "metal" then d.metalmake = max(0.1, floor(out * q * 0.06 + 0.5) / 10) end
		elseif j == "r" or j == "u" then
			for _, k in ipairs({ "radardistance", "radardistancejam", "sonardistance", "seismicdistance" }) do if n0(d[k]) > 0 then d[k] = floor(n0(d[k]) * g / 10 + 0.5) * 10 end end
			if n0(d.energyupkeep) > 0 then mul(d, "energyupkeep", g) end
			for _, w in pairs(d.weapondefs or {}) do if w.shield then
				local s = w.shield
				s.radius = floor(n0(s.radius) * g + 0.5); w.range = n0(w.range) > 0 and floor(n0(w.range) * g + 0.5) or nil
				s.power, s.startingpower, s.powerregen, s.powerregenenergy = nice(n0(s.power) * g), nice(n0(s.startingpower) * g), n0(s.powerregen) * g, n0(s.powerregenenergy) * g
				cp.shield_radius, cp.shield_power = s.radius, s.power
			end end
		end
		d.weapons, d.weapondefs = d.weapons or {}, d.weapondefs or {}
		if u.pow and power[u.pow] and not (u.pow == "shield" and cp.shield_radius) then d.health = nice(d.health); power[u.pow](d, u, nil, b.t - 1) end
		SL.tidy(d)
		d.health, d.metalcost = max(1, d.health), max(1, d.metalcost)
	end
	if u.pow == "cloak" then d.cloakcost, d.cloakcostmoving = max(3, floor(u.metal / 70)), nil end
	local cp = d.customparams
	local s = (j == "r" or j == "u") and u.rng or u.q
	local t = { s .. "% of the usual " .. JOB[j] }
	if (u.gun or j == "n") and u.rng ~= 100 then t[#t + 1] = u.rng .. "% range" end
	if u.eff ~= 100 then t[#t + 1] = u.eff .. "% as thrifty" end
	if u.gun and u.gun ~= b then t[#t + 1] = u.gun.w:lower() .. " from " .. u.gun.n end
	if u.pow then t[#t + 1] = u.pow == "metal" and "also makes metal" or SL.ptext(u) end
	d.name, cp.i18n_en_humanname, cp.i18n_en_tooltip, cp.sl_house, cp.sl_key = name, name, b.n .. ": " .. table.concat(t, ", "), "yes", nil
	return d
end

if c.houses > 0 then
	local B, U, new = SL.houses(), SL.units(), {}
	for i = 1, #B do
		local u = UnitDefs[B[i].id] and SL.has(c, B[i]) and (c.legion or B[i].id:sub(1, 3) ~= "leg") and roll(B[i], U)
		if u then u.hue = num(hash({ 1, 2, 3, 4 }, B[i].id)) % 360; new[B[i].id] = make(u) end
	end
	for id, d in pairs(new) do UnitDefs[id] = d end
end
-- Normally anti-air guns do nothing to a shield, because no aircraft has one. Here some do.
for _, d in pairs(UnitDefs) do for _, w in pairs(d.weapondefs or {}) do
	local m = w.damage
	if m and n0(m.vtol) > 2 * n0(m.default) and n0(m.vtol) > n0(m.shields) then m.shields = m.vtol end
end end
-- Pace: everything costs and takes less (or more). Wrecks follow, because the game works them out from the price.
if c.pace ~= 100 then
	for id, d in pairs(UnitDefs) do
		if not (d.customparams and d.customparams.iscommander) then
			for _, k in ipairs({ "metalcost", "energycost", "buildtime" }) do if n0(d[k]) > 0 then d[k] = max(1, nice(n0(d[k]) * 100 / c.pace)) end end
		end
	end
end
-- The option that loads the unit packs also adds their plain units to labs and builders after this. Menus are finished: refuse.
for _, d in pairs(UnitDefs) do if d.buildoptions then setmetatable(d.buildoptions, { __newindex = function() end }) end end
Spring.Echo("[Apex Randomizer] ready, seed " .. c.seed)
