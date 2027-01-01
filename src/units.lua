-- Builds the rolled units and puts them in the labs' existing unit slots, so AIs and widgets that know those names still work.
local core, floor, max, min = SL.core, math.floor, math.max, math.min
local code = SL_SETUP
local c = core.decode(code)
-- The engine gives every player the same random numbers here.
c.seed = c.seed or core.newSeed()
if c.legion and not UnitDefs.legcom then
	-- The lobby has Legion off: do without its parts, and say so in the code that is announced.
	if c.n[10] > 2 then c.n[10], c.factions = 2, 2 end
	c.n[11], c.legion = c.n[11] - c.n[11] % 32 + c.n[11] % 16, false
end
-- The same for the unit packs, whose units exist only when the lobby loads them.
if c.extra and not UnitDefs.armmeatball then c.n[11], c.extra = c.n[11] - 64, false end
if c.scav and not UnitDefs.armrattet4 then c.n[11], c.scav = c.n[11] - 128, false end
code = core.encode(c)
Spring.Echo("[Apex Randomizer] " .. code)

local function copy(t) if type(t) ~= "table" then return t end local o = {} for k, v in pairs(t) do o[k] = copy(v) end return o end
local function n0(v, d) return tonumber(v) or d or 0 end
local orig = {}
-- The game finds icons and pictures by unit name unless told, so every copy says whose it wears.
local function get(id)
	if not orig[id] and UnitDefs[id] then
		local d = copy(UnitDefs[id])
		d.icontype, d.buildpic = d.icontype or id, d.buildpic or id .. ".dds"
		orig[id] = d
	end
	return orig[id]
end
local function mul(t, k, m) if t[k] then t[k] = n0(t[k]) * m end end
-- A shot costs energy in step with what it does, so a gun is as thrifty on its new owner as it was on the old one.
local function hurt(w, m, pay)
	if w.damage then for k, v in pairs(w.damage) do w.damage[k] = n0(v) * m end end
	if (w.customparams or {}).carried_unit then return end   -- the price of a drone, and drones stay as they are
	mul(w, "energypershot", pay or m); mul(w, "metalpershot", pay or m)
end

local AIR = { "airstrafe", "hoverattack", "cruisealtitude", "wingdrag", "wingangle", "maxaileron", "maxelevator", "maxrudder", "maxbank", "maxpitch", "speedtofront", "turnradius", "usesmoothmesh", "attackrunlength", "mygravity", "frontospeed", "crashdrag", "loadingradius", "airhoverfactor" }
local WATER = { "floater", "waterline", "minwaterdepth", "sonardistance", "sonardistancejam", "cansubmerge" }

local function fly(d)
	d.canfly, d.hoverattack, d.airstrafe, d.collide, d.blocking = true, true, true, true, false
	d.movementclass, d.turninplace, d.turninplaceanglelimit, d.turninplacespeedlimit, d.upright = nil, nil, nil, nil, true
	for i = 1, #WATER do d[WATER[i]] = nil end
	d.cruisealtitude, d.maxslope, d.maxwaterdepth, d.maxacc, d.maxdec = 105, 10, 0, 0.18, 0.4
	d.turnrate = max(500, n0(d.turnrate))
	d.bankingallowed, d.usesmoothmesh, d.stealth = false, true, d.stealth
	d.nochasecategory = "VTOL"
end
local function hover(d)
	for i = 1, #AIR do d[AIR[i]] = nil end
	for i = 1, #WATER do d[WATER[i]] = nil end
	d.canfly, d.blocking, d.collide = nil, nil, nil
	local f = max(n0(d.footprintx, 2), n0(d.footprintz, 2))
	local s = f <= 2 and 2 or f <= 3 and 3 or 4
	d.footprintx, d.footprintz = s, s
	d.movementclass = s == 4 and "HHOVER4" or "HOVER" .. s
	d.maxwaterdepth = 0   -- anything more makes the game call it a ship and refuse to build it on a dry map
	d.maxslope, d.maxacc, d.maxdec = 16, max(0.05, min(0.1, n0(d.maxacc, 0.08))), 0.12
	d.turninplace, d.turninplaceanglelimit, d.turninplacespeedlimit = true, 90, nil
	d.turnrate = max(350, min(900, n0(d.turnrate, 500)))
end

local BLAST = { "largeexplosiongenericselfd", "explosiont3", "bantha", "korgexplosion" }
local power = {}
function power.cloak(d, u) d.cancloak, d.cloakcost, d.cloakcostmoving, d.mincloakdistance = true, floor(u.metal / 20) + 3, floor(u.metal / 7) + 6, 75 end
function power.regen(d) d.autoheal, d.idleautoheal, d.idletime = d.health / 60, d.health / 40, 150 end
function power.blast(d, u, p, t) d.explodeas = BLAST[min(4, t + 1)]; d.selfdestructas = d.explodeas end
function power.jam(d) d.radardistancejam, d.stealth, d.sonarstealth, d.activatewhenbuilt = 450, true, true, true end
function power.twin(d, u, w) w.projectiles = n0(w.projectiles, 1) * 2; w.sprayangle = n0(w.sprayangle) + 500; hurt(w, 0.65, 1.3) end
function power.shove(d, u, w) w.impulsefactor, w.impulseboost, w.cratermult = 2.5, 1, 0 end
function power.shield(d, u)
	local r = max(n0(d.footprintx, 2), n0(d.footprintz, 2)) * 9
	for x in tostring(d.collisionvolumescales or ""):gmatch("[%d%.]+") do r = max(r, n0(x) * 0.62) end
	r = floor(max(50, min(220, r + 12)))
	r = u.bub == 4 and max(400, r + 150) or u.bub == 3 and max(320, r + 120) or u.bub == 2 and max(170, r + 60) or r
	local hp = SL.nice((d.health * 0.5 + 100) * (u.bub == 4 and 3 or u.bub == 3 and 1.6 or u.bub == 2 and 1.25 or 1))
	d.weapondefs.slshield = { name = "Bubble", weapontype = "Shield", range = r, damage = { default = 100 }, shield = {
		alpha = 0.25, force = 2.5, intercepttype = 511, power = hp, powerregen = (d.health * 0.5 + 100) / 25, powerregenenergy = 0, energyupkeep = 0, radius = r, repulser = false, smart = true, startingpower = hp, visible = true, visiblerepulse = false, visiblehitframes = 70, badcolor = { 1, 0.2, 0.2, 0.2 }, goodcolor = { 0.2, 1, 0.2, 0.17 } } }
	local n = 0
	for k in pairs(d.weapons) do n = max(n, k) end
	d.weapons[n + 1] = { def = "slshield" }
	d.customparams.shield_power, d.customparams.shield_radius = hp, r
	d.activatewhenbuilt = true
end
function power.cluster(d, u, w)
	d.weapondefs.slfrag = { name = "Fragment", weapontype = "Cannon", areaofeffect = 40, craterareaofeffect = 0, cratermult = 0, craterboost = 0, edgeeffectiveness = 0.3, explosiongenerator = "custom:genericshellexplosion-small", range = 90, reloadtime = 1, weaponvelocity = 240, turret = true, size = 2, impulsefactor = 0.12, noselfdamage = true, collidefriendly = false, avoidfriendly = false, soundhit = "xplosml3", damage = copy(w.damage) }
	hurt(d.weapondefs.slfrag, 0.22)
	w.customparams.cluster_def, w.customparams.cluster_number = "slfrag", 5
	hurt(w, 0.75, 1)
end
function power.bounce(d, u, w) w.groundbounce, w.numbounce, w.bouncerebound, w.bounceslip = true, 3, 0.7, 0.9; w.weapontimer = nil end
function power.learn() end

local function tint(h)
	local function f(n) local k = (n + h / 60) % 6; return string.format("%.2f", 1 - max(0, min(k, 4 - k, 1))) end
	return f(5) .. " " .. f(3) .. " " .. f(1)
end

-- Shots that split in flight name a second weapon, on the unit they came from. Bring it along; labs.lua adds the new owner's name.
local function splitshot(w, from, d, m)
	local ref = w.customparams.speceffect_def
	if not ref then return end
	for name, x in pairs(from.weapondefs) do
		if ref:lower():sub(-#name - 1) == "_" .. name:lower() then
			x = copy(x)
			if m then hurt(x, m) end
			d.weapondefs.slsplit = x
			w.customparams.speceffect_def = "slsplit"
			return
		end
	end
end

local function near(x) return x < 1 and floor(x * 100 + 0.5) / 100 or x < 10 and floor(x * 10 + 0.5) / 10 or floor(x + 0.5) end
-- No fractions where a player reads the number.
function SL.tidy(d)
	for _, k in ipairs({ "metalcost", "energycost", "buildtime", "health" }) do if d[k] then d[k] = SL.nice(n0(d[k])) end end
	for _, k in ipairs({ "speed", "mass", "workertime", "autoheal", "idleautoheal", "sightdistance" }) do if d[k] then d[k] = near(n0(d[k])) end end
	for _, k in ipairs({ "energyupkeep", "energymake", "energystorage", "metalmake", "metalstorage", "cloakcost", "cloakcostmoving" }) do if d[k] then d[k] = near(n0(d[k])) end end
	for _, w in pairs(d.weapondefs or {}) do for _, k in ipairs({ "energypershot", "metalpershot" }) do if w[k] then w[k] = near(n0(w[k])) end end for k, v in pairs(w.damage or {}) do if n0(v) > 0.01 then w.damage[k] = near(n0(v)) end end end
end

-- Off the water, nothing may count as a ship: the game refuses to build those on a map without water.
function SL.dry(d, mv)
	if mv == "sea" then return end
	if mv == "hover" then d.maxwaterdepth = 0 end
	local cp = d.customparams
	if (cp.restrictions_inclusion or ""):find("_nosea_") then cp.restrictions_inclusion = nil end
end

local function build(u, t)
	local b = u.body
	local d, k = copy(get(b.id)), u.k / 100
	local cp = d.customparams
	d.metalcost = u.metal
	mul(d, "energycost", k); mul(d, "buildtime", k); mul(d, "health", u.hpk); d.health = SL.nice(d.health); mul(d, "speed", u.spk); mul(d, "mass", k)
	for _, x in ipairs({ "energyupkeep", "energymake", "energystorage", "metalmake", "metalstorage", "cloakcost", "cloakcostmoving" }) do mul(d, x, k) end
	d.maxthisunit = nil
	local main = b.slots[1]
	-- Every gun on it keeps its share, then the main one is swapped if another was drawn.
	for name, w in pairs(d.weapondefs) do hurt(w, u.ownk); w.customparams = w.customparams or {} end
	local key = tostring(d.weapons[main].def):lower()
	local w
	for name, x in pairs(d.weapondefs) do if name:lower() == key then w = x end end
	for _, x in pairs(copy(d.weapondefs)) do if x.customparams.speceffect_def then for _, own in pairs(d.weapondefs) do splitshot(own, d, d) end break end end
	if u.gun ~= b then
		local g = get(u.gun.id)
		local ge = g.weapons[u.gun.slots[1]]
		for name, x in pairs(g.weapondefs) do if name:lower() == tostring(ge.def):lower() then w = copy(x) end end
		w.customparams = w.customparams or {}
		w.turret = true
		w.tolerance, w.firetolerance = max(6000, n0(w.tolerance)), nil
		hurt(w, u.gunk * #u.gun.slots / #b.slots)
		d.weapondefs.slgun = w
		local frag = w.customparams.cluster_def
		if frag then
			for name, x in pairs(g.weapondefs) do if name:lower() == frag:lower() then x = copy(x); hurt(x, u.gunk); d.weapondefs.slfrag = x; w.customparams.cluster_def = "slfrag" end end
		end
		splitshot(w, g, d, u.gunk)
		for i = 1, #b.slots do local e = d.weapons[b.slots[i]]; e.def, e.onlytargetcategory, e.badtargetcategory = "slgun", ge.onlytargetcategory, ge.badtargetcategory end
		cp.maxrange, cp.unitgroup = nil, not u.fix and g.customparams.unitgroup or cp.unitgroup
		d.sightdistance = max(n0(d.sightdistance), min(900, n0(w.range) * 0.9))
		if u.gun.w ~= "Bomb" and d.canfly and not u.fell then d.hoverattack = true; d.airstrafe = true end
	end
	if u.flew then fly(d) elseif u.mv == "hover" and b.mv ~= "hover" then hover(d) end
	-- Fighters only shoot while switched on, which the engine otherwise does at takeoff.
	if u.fell then d.activatewhenbuilt = true end
	if u.flew or u.fell then
		for _, e in pairs(d.weapons) do e.maindir, e.maxangledif = nil, nil end
		for _, x in pairs(d.weapondefs) do if x.weapontype ~= "AircraftBomb" and x.weapontype ~= "Shield" then x.turret = true end end
	end
	if u.gun.w == "Bomb" and u.gun ~= b then
		-- Bombs only fall from planes that make passes.
		d.hoverattack, d.airstrafe, d.collide = false, nil, false
		d.wingdrag, d.wingangle, d.maxacc, d.maxdec, d.maxaileron, d.maxelevator, d.maxrudder, d.maxbank, d.maxpitch, d.speedtofront, d.turnradius = 0.135, 0.063, 0.06, 0.05, 0.0144, 0.0107, 0.0062, 0.8, 0.625, 0.063, 64
		d.speed = max(150, n0(d.speed))
		d.cruisealtitude = max(150, n0(d.cruisealtitude))
	end
	if u.flew then d.corpse = nil end
	if d.canfly and (u.flew or u.gun ~= b) and u.gun.w ~= "Bomb" and u.gun.aa ~= 1 then d.cruisealtitude = max(40, min(n0(d.cruisealtitude, 105), floor(n0(w.range) * 0.35))) end
	if u.pow then power[u.pow](d, u, w, t); cp.sl_power = u.pow end
	if c.color and (u.gun ~= b or u.pow) and w.weapontype ~= "Flame" then w.rgbcolor = tint(u.hue); if w.rgbcolor2 then w.rgbcolor2 = tint(u.hue + 40) end end
	cp.i18n_en_humanname, cp.sl_key, cp.sl_body = u.name, u.key, b.id
	-- The game knows aircraft and submarines by a list of names, and anti-air guns do next to nothing to any other name.
	cp.armordef = u.mv == "air" and "vtol" or u.mv == "sea" and b.sub and "subs" or "standard"
	cp.i18n_en_tooltip = (u.mv == "air" and "Flies" or u.mv == "hover" and "Hovers" or u.mv == "sea" and "Sails" or "Ground") .. ", " .. (u.gun.aa == 1 and "anti-air" or u.gun.w:lower()) .. (u.gun ~= b and " from " .. u.gun.n or "") .. (u.pow and ". Power: " .. SL.ptext(u) or "")
	d.name = u.name
	if not u.fix then SL.dry(d, u.mv) end
	SL.tidy(d)
	return d
end

SL.PTEXT = { cloak = "cloaks", regen = "heals itself", blast = "huge death blast", jam = "jams radar", twin = "double shots", shove = "knocks things back", learn = "grows into a next-tier unit after destroying about twice its cost", shield = "carries a shield", cluster = "shells split", bounce = "shells bounce" }
function SL.ptext(u) return u.bub == 4 and "shield carrier: a weak gun, and a strong dome over the whole group" or u.bub == 3 and "a dome that shields a whole group" or u.bub == 2 and "a wide shield that covers its neighbours" or SL.PTEXT[u.pow] end
SL.k = { c, code, copy, n0, get, mul, build, hurt, fly, hover, power }
