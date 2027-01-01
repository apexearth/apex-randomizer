-- The roll, same as core.js. Whole numbers below 2^23 for every choice: this Lua has 24-bit numbers.
local floor, sqrt, min, max, abs = math.floor, math.sqrt, math.min, math.max, math.abs
local SIZES = { 50, 60, 70, 80, 90, 100, 115, 130, 150, 175, 200, 250, 300, 350, 400 }
local CUBE = { 13, 22, 34, 51, 73, 100, 152, 220, 338, 536, 800, 1563, 2700, 4288, 6400 }
local WANT = { 9, 10, 11, 12, 13, 15, 16, 18, 20, 22, 25, 28, 31, 35, 39, 44 }
local POWERS = { "cloak", "regen", "blast", "jam", "twin", "shove", "learn", "shield", "cluster", "bounce" }
local PWORD = { cloak = "Ghost", regen = "Healing", blast = "Volatile", jam = "Jammer", twin = "Twin", shove = "Slamming", learn = "Rising", shield = "Shielded", cluster = "Cluster", bounce = "Bouncing" }
local MWORD = { air = "Flying", hover = "Hover", sea = "Floating" }
-- Bubbles: personal, wide or a dome; see core.js.
local BUBBLE, SHIELDWORD = { 1.15, 1.35, 1.6, 1.6 }, { "Shielded", "Guardian", "Dome", "Aegis" }
local function bubble(n) n = n % 100 return n < 60 and 1 or n < 85 and 2 or 3 end
function SL.pay(u) return u.pow and BUBBLE[u.bub or 1] or 1 end
local function pword(u) return u.pow == "shield" and SHIELDWORD[u.bub] or PWORD[u.pow] end
local SIDES = { "arm", "cor", "leg" }
local function words(s) local o = {} for w in s:gmatch("%S+") do o[#o + 1] = w end return o end
local S1 = words("rusty brave loud tiny angry lucky sleepy golden feral crooked salty wobbly dusty cosmic humble jolly mighty nimble polite rowdy silent spicy stubborn velvet wicked zesty frosty grumpy hollow itchy jumpy kindly")
local S2 = words("otter tick bulldog comet pawn toaster walrus turnip hornet anvil goose kettle badger cactus dagger ember falcon goblin hammer igloo jackal kraken lantern mango noodle oyster pickle quarry rocket saddle teapot vulture")

local function div(a, b) return (a - a % b) / b end
local function round(x) return floor(x + 0.5) end
-- Prices and health a person would have picked: 87, 435, 1230, 23400.
local function nice(x)
	x = round(x)
	local s = x < 100 and 1 or x < 1000 and 5 or x < 10000 and 10 or 100
	return round(x / s) * s
end
SL.nice = nice
local function hash(st, s)
	local a, b, c, d = st[1], st[2], st[3], st[4]
	for i = 1, #s + 4 do
		local ch = s:byte(i) or 7
		a = (a * 33 + ch + d) % 2039; b = (b * 37 + a + ch) % 2029; c = (c * 41 + b) % 2027; d = (d * 43 + c + 1) % 2017
	end
	return { a, b, c, d }
end
local function num(st) return st[1] * 2039 + st[2] end
local function filter(t, f) local o = {} for i = 1, #t do if f(t[i]) then o[#o + 1] = t[i] end end return o end

local core = {}
local function has(c, x) if x.pk == 1 then return c.extra elseif x.pk == 2 then return c.scav end return true end
SL.has = has
-- The labs of every tier: 0 bots (or all land units), 1 vehicles and hovercraft, 2 aircraft, 3 ships.
local function sort(u) return u.mv == "air" and 2 or u.mv == "sea" and 3 or u.mv == "bot" and 0 or 1 end
function core.kinds(c) local o = { 0 } if c.labs > 1 then o[#o + 1] = 1 end if c.air then o[#o + 1] = 2 end if c.water then o[#o + 1] = 3 end return o end
-- What a lab always has, by place in it; see core.js.
local ROLE = { function(u) return u.aa == 1 end, function(u, l) return u.aa == 0 and (l == 2 and u.w == "Bomb" or l == 3 and u.w == "Torpedo" or l < 2 and u.r >= 600) end, function(u, l) return l == 2 and u.aa == 0 and u.w ~= "Bomb" end }
function core.newSeed() return S1[math.random(1, 32)] .. "-" .. S2[math.random(1, 32)] .. "-" .. math.random(100, 999) end

function core.decode(s)
	local n = {}
	local seed = s:match("([a-z0-9%-]+)$")
	for d in s:gsub("^SL1%.", ""):gmatch("(%d+)%.") do n[#n + 1] = tonumber(d) end
	local b = n[11]
	return { n = n, tiers = n[1], power = n[2], weapons = n[3], moves = n[4], powers = n[5], spread = n[6], size = n[7] * 10, per = n[8], labs = min(2, n[9]), factions = n[10],
		mix = b % 2 >= 1, fair = b % 4 >= 2, water = b % 8 >= 4, color = b % 16 >= 8, air = b % 64 >= 32, extra = b % 128 >= 64, scav = b % 256 >= 128, legion = b % 32 >= 16 or n[10] > 2, menus = n[12] or 0, builders = n[13] or 0, shields = n[14] or 0, houses = n[15] or 0, pace = n[16] or 100, seed = seed ~= "surprise" and seed or nil }
end

function core.encode(c) return "SL1." .. table.concat(c.n, ".") .. "." .. c.seed end

-- Tier strength, and bringing units that are far off back towards what the normal game gives; see lift in core.js.
local KIND = { aa = 2.48, Bomb = 2.91, Stun = 2.83, Torpedo = 1.04 }
local function lift(c, m, hp, dps, g, sp, mv, p0, t)
	local E, R, V = 168 * (m / 130) ^ 0.866, g.w == "Bomb" and 1 or max(100, g.r) / 450, max(10, sp) / 70
	local y = (c.power / 10) ^ (1.05 * t) * m / p0 * 168 / E * R ^ 0.4 * V ^ 0.15
	if dps <= 0 then return max(0.4, min(5, y)) end
	local x = E * (KIND[g.aa == 1 and "aa" or g.w] or 1) * R ^ -0.8 * V ^ -0.3 * (mv == "air" and 0.8 or 1) / sqrt(hp * dps)
	return max(0.3, min(5, y * (x < 1 and max(0.35, x ^ 0.9) or min(1.5, x ^ 0.6))))
end
local function stats(c, u, p0)
	local b, g = u.body, u.gun
	local k, x = u.k / 100, u.luck
	local L = x >= 0 and 1 + x / 8000 or 1 / (1 - x / 8000)
	local q = sqrt(L)
	local flew, fell = u.mv == "air" and b.mv ~= "air", u.mv ~= "air" and b.mv == "air"
	u.flew, u.fell, u.q = flew, fell, q
	u.metal = max(10, nice(b.m * k * (c.fair and L * SL.pay(u) or 1)))
	local n = b.m * k / g.m
	if n > 4 then n = 4 + (n - 4) * 0.3 end
	-- Cheap units get more for their metal than dear ones; see core.js.
	local function less(x, p) return x < 1 and x ^ p or x end
	u.spk = (flew and 2 or fell and 0.4 or u.mv == "hover" and b.mv ~= "hover" and 1.2 or 1)
	local hpk, gk = less(k, 0.9) * (flew and 0.6 or fell and 1.6 or 1), g == b and less(k, 0.75) or less(n, 0.75)
	local F = q * lift(c, b.m * k, b.hp * hpk, g.dps * gk, g, b.sp * u.spk, u.mv, p0, tonumber(u.key:match("^%d+%.(%d+)")))
	u.ownk, u.gunk, u.hpk = less(k, 0.75) * F, gk * F, hpk * F
	if u.bub == 4 then u.gunk, u.ownk = u.gunk / 4, u.ownk / 4 end
end

local function unit(c, base, key, p0, all, used)
	local st = hash(base, key)
	local function r(k) return num(hash(st, k)) end
	local l, slot = key:match("(%d+)%.(%d+)$")
	l, slot = tonumber(l), tonumber(slot)
	local land = l == 0 and c.labs < 2
	local function mine(u) if land then return sort(u) < 2 end return sort(u) == l end
	local pool, role, moved = filter(all, mine), false, false
	if slot < 3 then
		local x = filter(pool, function(u) return ROLE[slot + 1](u, l) end)
		if #x > 0 then pool, role = x, true end
	end
	if not role and (l == 1 or l == 2 or land) and r("move") % 100 < c.moves then
		local x = filter(all, function(u) return not mine(u) and sort(u) ~= 2 and not u.sub and u.w ~= "Torpedo" end)
		if #x > 0 then pool, moved = x, true end
	end
	local here = key:match("^(.*)%.%d+$") .. ":"
	local function fresh(list) local x = filter(list, function(u) return not used[here .. u.id] end) return #x > 0 and x or list end
	local want = div(p0 * WANT[r("want") % 16 + 1], 20)
	local top = c.size
	local lo = max(50, div(10000, top))
	local fit, near, best, lend
	local function measure(list)
	fit, near, best = {}, {}, 0
	for i = 1, #list do
		local b = list[i]
		local need = min(100000, max(5, div(want * 20, b.m) * 5))
		local s
		for j = 1, 15 do if SIZES[j] >= lo and SIZES[j] <= top then s = j; if CUBE[j] * 6 >= need * 5 then break end end end
		local k = CUBE[s]
		if k * 3 >= need * 2 and k * 2 <= need * 3 then fit[#fit + 1] = { b = b, s = s, k = k }
		else
			local d = need > k and div(need * 10, k) or div(k * 10, need)
			near[#near + 1] = { b = b, s = s, k = k, d = d }
			if best == 0 or d < best then best = d end
		end
	end
	end
	measure(fresh(pool))
	if role and slot == 0 and #fit == 0 then
		local a, b, d = fit, near, best
		measure(fresh(filter(all, function(u) return mine(u) and not u.na and not u.sub end)))
		if #fit > 0 then lend = true else fit, near, best = a, b, d end
	end
	if #fit == 0 then fit = filter(near, function(x) return x.d * 2 <= best * 3 end) end
	local plain = filter(fit, function(x) return x.k == 100 end)
	if #plain > 0 and r("odd") % 100 >= div(top * 2, 5) - 30 then fit = plain end
	local pick
	for i = 0, 3 do
		local x = fit[r("body" .. i) % #fit + 1]
		if not pick or (used[x.b.id] or 0) < (used[pick.b.id] or 0) then pick = x end
		if not used[pick.b.id] then break end
	end
	local body = pick.b
	used[body.id] = (used[body.id] or 0) + 1
	used[here .. body.id] = 1
	local gun = body
	local mv = moved and (l == 2 and "air" or "hover") or body.mv
	local chance = used[body.id] > 1 and max(c.weapons, 60) or c.weapons
	if lend and body.aa == 0 then
		local cand = filter(all, function(g) return g.g and g.aa == 1 and (l ~= 3 or g.mv == "sea") end)
		local big = filter(cand, function(g) return g.m * 8 >= body.m end)
		if #big > 0 then cand = big end
		if #cand > 0 then gun = cand[r("which") % #cand + 1] end
	elseif not body.na and not (body.sub and mv == "sea") and not (role and slot == 1) and r("gun") % 100 < chance then
		local wild, odd = not role and r("wild") % 100 < c.weapons, c.weapons > 50
		local cand = filter(all, function(g)
			return g.g and g.w ~= body.w and g.w ~= "Torpedo" and (g.w ~= "Bomb" or l == 2 and not role) and (l ~= 3 or g.mv == "sea")
				and (wild or g.aa == body.aa and abs(g.r - body.r) < 160) and (odd or g.m <= body.m * 4 and g.m * 6 >= body.m)
		end)
		if #cand > 0 then gun = cand[r("which") % #cand + 1] end
	end
	local pow
	if r("pow") % 100 < c.powers then
		local w = gun.w
		local list = filter(POWERS, function(p)
			if p == "cluster" or p == "bounce" then return w == "Cannon" elseif p == "twin" then return w ~= "Beam" and w ~= "Flame" and w ~= "Bomb"
			elseif p == "shove" then return w ~= "Stun" and w ~= "Beam" end
			return true
		end)
		pow = list[r("kind") % #list + 1]
	end
	local bub = pow == "shield" and bubble(r("bub")) or nil
	if gun.w ~= "Bomb" and r("aegis") % 100 < c.shields then pow, bub = "shield", 4 end
	local u = { key = key, body = body, gun = gun, mv = mv, S = SIZES[pick.s], k = pick.k, pow = pow, luck = (r("l1") % 101 + r("l2") % 101 - 100) * c.spread, hue = r("hue") % 360, bub = bub }
	stats(c, u, p0)
	local s = u.S
	local n = { s >= 300 and "Titan" or s >= 175 and "Mighty" or s >= 130 and "Heavy" or s <= 60 and "Flimsy" or s <= 80 and "Light" or nil }
	n[#n + 1] = pword(u)
	if mv ~= body.mv then n[#n + 1] = MWORD[mv] end
	if gun ~= body then n[#n + 1] = gun.aa == 1 and "Flak" or gun.w end
	n[#n + 1] = body.n
	u.name = table.concat(n, " ")
	return u
end

-- Calls each(f, t, l, i, unit) for every slot.
function core.roll(c, U, each)
	local base = hash({ 1, 2, 3, 4 }, c.seed)
	for f = 0, c.factions - 1 do
		local side = not c.mix and SIDES[f + 1]
		local function of(test) return filter(U, function(u) return test(u) and (side and u.id:sub(1, 3) == side or not side and (c.legion or u.id:sub(1, 3) ~= "leg")) end) end
		local all = of(function(u) return has(c, u) and (u.mv == "sea" or u.w ~= "Torpedo") end)
		local used, p, step = {}, 130, c.power
		for t = 0, c.tiers - 1 do
			for _, l in ipairs(core.kinds(c)) do
				for i = 0, c.per - 1 do each(f, t, l, i, unit(c, base, f .. "." .. t .. "." .. l .. "." .. i, p, all, used), p) end
			end
			p = min(100000, div(p * step, 10))
		end
	end
end

local QUICK, CONPOW = { 60, 75, 90, 100, 115, 130, 160, 200 }, { "cloak", "regen", "jam", "shield" }
-- The main constructor of a lab and what it builds; see builder in core.js. own: its name; list: what it builds now.
function core.builder(c, f, t, l, own, list)
	local st = hash(hash({ 1, 2, 3, 4 }, c.seed), "con" .. f .. "." .. t .. "." .. l)
	local function r(k) return num(hash(st, k)) end
	local B, W = SL.builds()
	local function from(id) local s = id:sub(1, 3) if c.mix then return c.legion or s ~= "leg" end return s == SIDES[f + 1] end
	local u = { body = own, q = 100 }
	for i = 1, #W do if W[i].id == own then u.mv, u.was = W[i].mv, W[i].mv end end
	if r("odd") % 100 < c.builders then
		if u.mv ~= "air" then
			local pool = filter(W, function(b) return from(b.id) and (sort(b) == l or l == 0 and c.labs < 2 and sort(b) < 2) end)
			local b = pool[r("body") % #pool + 1]
			u.body, u.mv = b.id, b.mv
		end
		local mv = u.mv
		u.q = QUICK[r("quick") % 8 + 1]
		if mv == "tank" and r("move") % 100 < 35 then u.mv, u.moved = "hover", true end
		if r("pow") % 100 < 35 then u.pow = CONPOW[r("kind") % 4 + 1]; u.bub = u.pow == "shield" and bubble(r("bub")) or nil end
	end
	u.odd = u.body ~= own or u.q ~= 100 or u.pow or u.mv ~= u.was
	local T, have, by, mine, menu = t < 1 and 1 or 2, {}, {}, {}, {}
	for i = 1, #B do by[B[i].id] = B[i] end
	for i = 1, #list do local b = by[list[i]] if b then mine[#mine + 1] = b; have[b.id] = true end end
	for j = 1, #mine do
		local b = mine[j]
		local k = j - 1
		menu[j] = b
		if not b.must and r(k .. "x") % 100 < c.menus then
			local tier = r(k .. "t") % 10 < 7 and T or 3 - T
			local cand = filter(B, function(x) return from(x.id) and has(c, x) and not x.must and x.wet == b.wet and x.t == tier and (T > 1 or not x.big) and not have[x.id] end)
			if r(k .. "j") % 10 < 5 then
				local like = filter(cand, function(x) return x.j == b.j end)
				if #like > 0 then cand = like end
			end
			if #cand > 0 then menu[j] = cand[r(k .. "p") % #cand + 1]; have[menu[j].id] = true end
		end
	end
	for _, j in ipairs({ "g", "a", "g", "a" }) do for w = 0, 1 do
		local function is(x) return x.j == j and x.wet == (w == 1) end
		if #filter(menu, is) == 0 then for i = 1, #mine do if is(mine[i]) then menu[i] = mine[i]; break end end end
	end end
	u.menu = {}
	for i = 1, #menu do u.menu[i] = menu[i].id end
	return u
end
function core.conName(u, t, name)
	local w = name:gsub("^Legion ", ""):gsub("^Advanced ", "")
	local n = { "Tier " .. (t + 1), u.q > 150 and "Hasty" or u.q > 110 and "Quick" or u.q < 80 and "Lazy" or nil }
	n[#n + 1] = pword(u)
	if u.moved then n[#n + 1] = MWORD[u.mv] end
	n[#n + 1] = w:find("Constr") and w or w .. " Builder"
	return table.concat(n, " ")
end
SL.core, SL.num, SL.hash, SL.filter, SL.bubble, SL.pword = core, num, hash, filter, bubble, pword
