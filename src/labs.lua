-- Which lab holds which slot: the game's own labs first, copies of its biggest ones after that.
local LAB = { arm = { { "armlab", "armvp", "armap", "armsy" }, { "armalab", "armavp", "armaap", "armasy" }, { "armshltx" } },
	cor = { { "corlab", "corvp", "corap", "corsy" }, { "coralab", "coravp", "coraap", "corasy" }, { "corgant" } },
	leg = { { "leglab", "legvp", "legap", "legsy" }, { "legalab", "legavp", "legaap", "legadvshipyard" }, { "leggant" } } }
local factory = {}
for name, d in pairs(UnitDefs) do if d.buildoptions and next(d.buildoptions) and not d.speed and (name:find("^arm") or name:find("^cor") or name:find("^leg")) then factory[name] = true end end

-- The game draws jet flames by unit name, and stops drawing any at all if another body sits under one of these.
local JETS = "armpnix armlance armhawk armawac armdfly armblade armstil armliche corape corhurc cortitan corvamp corawac corseah corcrwh legstronghold legmineb legatorpbomber legafigdef legwhisper legfort legphoenix legvenator leganavyheavysub leganavybattlesub legehovertank armaca armatlas armca armcsa armfig armhvytrans armkam armpeep armsb armseap armsfig armthund coraca corbw corca corcsa corcut corfink corhunt corhvytrans corsb corseap corsfig corshad corvalk corveng legaca legatrans legca legcib legfig legkam leglts legmos legspbomber legspcarrier legspcon legspfighter legspradarsonarplane legspsurfacegunship legsptorpgunship"
local jet = {}
for n in JETS:gmatch("%S+") do jet[n] = true end

local rolled = {}
core.roll(c, SL.units(), function(f, t, l, i, u, p) rolled[f .. "." .. t .. "." .. l .. "." .. i] = { u, p } end)

-- Bodies are copied before any constructor changes, and each builder's new menu waits here until the labs are named.
local menus = {}
local known = {}
for _, u in ipairs(SL.units()) do known[u.id] = true end
if c.menus + c.builders > 0 then local _, W = SL.builds() for i = 1, #W do get(W[i].id) end end
local MAIN = { ck = 1, cv = 1, ca = 1, ch = 1, cs = 1, csa = 1, navyconship = 1, spcon = 1, ack = 1, acv = 1, aca = 1, acsub = 1, anavyconsub = 1 }

local KIND = { [0] = c.labs > 1 and "Bot Lab" or "Land Lab", "Vehicle Lab", "Air Lab", "Shipyard" }
for si, side in ipairs({ "arm", "cor", "leg" }) do
	if UnitDefs[side .. "com"] and UnitDefs[side .. "lab"] then
		local f = (si - 1) % c.factions
		local labname, cons = {}, {}
		for t = 0, c.tiers - 1 do
			labname[t], cons[t] = {}, {}
			for _, l in ipairs(core.kinds(c)) do
				local own = (LAB[side][t + 1] or {})[l + 1]
				local from = own or l > 1 and LAB[side][2][l + 1] or LAB[side][3][1]
				local name = own or ("sl" .. side .. t .. l)
				local d = copy(get(from))
				local builders, names, help = {}, {}, {}
				local src = own and t < 2 and own or LAB[side][2][l + 1]
				for _, o in ipairs(get(src).buildoptions) do
					local x = get(o)
					if x and x.builder and x.workertime then builders[#builders + 1] = o
					-- Transports, radar, spies and scouts stay as they are, where people look for them.
					elseif x and not known[o] then help[#help + 1] = o elseif own and x then names[#names + 1] = o end
				end
				if own and t >= 2 then names = {}; for _, o in ipairs(get(own).buildoptions) do names[#names + 1] = o end end
				local opts = {}
				for _, o in ipairs(builders) do
					local con = o
					if t >= 2 then
						con = "sl" .. side .. t .. o
						if not UnitDefs[con] then
							local x = copy(get(o))
							local m = 2 ^ (t - 1)
							mul(x, "workertime", m); mul(x, "metalcost", m); mul(x, "energycost", m); mul(x, "buildtime", m); mul(x, "health", m); SL.tidy(x)
							x.customparams.i18n_en_humanname = "Tier " .. (t + 1) .. " " .. (SL.con[o] or "Constructor")
							x.customparams.i18n_en_tooltip = "Builds Tier " .. (t + 1) .. " structures and labs"
							UnitDefs[con] = x
						end
					end
					if MAIN[o:sub(4)] and not menus[con] and c.menus + c.builders > 0 then
						local u = core.builder(c, f, t, l, o, get(o).buildoptions)
						menus[con] = u.menu
						local x = u.odd and wear(t >= 2 and UnitDefs[con] or get(o), u, t) or UnitDefs[con]
						x.customparams.sl_con = f .. "." .. t .. "." .. l
						UnitDefs[con] = x
					end
					opts[#opts + 1] = con
					cons[t][#cons[t] + 1] = { con, o }
				end
				local price
				-- A body whose own name is in this lab keeps it. The others share the names left over: BARb only builds names it knows.
				local free, taken, spare = {}, {}, {}
				for _, o in ipairs(names) do free[o] = true end
				for i = 0, c.per - 1 do
					local id = rolled[f .. "." .. t .. "." .. l .. "." .. i][1].body.id
					if free[id] then taken[i], free[id] = id, nil end
				end
				for _, o in ipairs(names) do if free[o] and not jet[o] then spare[#spare + 1] = o end end
				for i = 0, c.per - 1 do
					local slot = rolled[f .. "." .. t .. "." .. l .. "." .. i]
					local un = taken[i] or table.remove(spare, 1) or ("sl" .. side .. t .. l .. "u" .. i)
					local x = build(slot[1], t)
					price = slot[2]
					if slot[1].pow == "learn" then
						local cp = x.customparams
						if t < c.tiers - 1 then cp.sl_next = l .. "." .. i else x.health = SL.nice(x.health * 1.25) end
					end
					slot.names = slot.names or {}
					slot.names[side] = un
					rolled[side .. un] = x
					opts[#opts + 1] = un
				end
				if l == 2 and t > 0 then   -- the plain transports too, so every air lab has one
					local had = {}
					for _, o in ipairs(help) do had[o] = true end
					for _, o in ipairs(get(LAB[side][1][3]).buildoptions) do local x = get(o); if x and n0(x.transportcapacity) > 0 and not had[o] then help[#help + 1] = o end end
				end
				for _, o in ipairs(help) do opts[#opts + 1] = o end
				d.buildoptions = opts
				local base = n0(get(from).metalcost)
				local cost = t == 0 and base or min(60000, floor(price * 5))
				d.energycost, d.buildtime, d.metalcost = n0(d.energycost) * cost / base, n0(d.buildtime) * max(1, cost / base) ^ 0.5, cost
				if t > 0 then d.workertime = max(n0(get(from).workertime), floor(150 * (c.power / 10) ^ (0.65 * t))) end
				local cp = d.customparams
				cp.techlevel = min(3, t + 1)
				cp.i18n_en_humanname = "Tier " .. (t + 1) .. " " .. KIND[l]
				cp.i18n_en_tooltip = "Apex Randomizer, seed " .. c.seed
				labname[t][#labname[t] + 1] = name
				UnitDefs[name] = d
			end
		end
		-- Builders keep everything they had except the old labs, and get the new ones for their tier and the next.
		local function rebuild(id, from, a, b)
			local o = {}
			for _, x in ipairs(menus[id] or get(from).buildoptions or {}) do if not factory[x] then o[#o + 1] = x end end
			for _, t in ipairs({ a, b }) do for _, x in ipairs(labname[t] or {}) do o[#o + 1] = x end end
			UnitDefs[id].buildoptions = o
		end
		for _, com in ipairs({ side .. "com", side .. "comcon" }) do if UnitDefs[com] then rebuild(com, com, 0) end end
		for t = 0, c.tiers - 1 do for _, x in ipairs(cons[t]) do if next(get(x[2]).buildoptions or {}) then rebuild(x[1], x[2], t, t + 1) end end end
		local com = UnitDefs[side .. "com"].customparams
		com.sl_code = code
		com.i18n_en_tooltip = "This game's seed is " .. c.seed
	end
end
-- Towers borrow guns later (houses.lua), from the original units.
if c.houses > 0 then for _, u in ipairs(SL.units()) do if UnitDefs[u.id] then get(u.id) end end end
-- Put the units in last, so nothing above copies a changed one.
for _, slot in pairs(rolled) do
	if slot.names then
		for side, un in pairs(slot.names) do
			local x = rolled[side .. un]
			local cp = x.customparams
			if cp.sl_next then
				local f, t = slot[1].key:match("^(%d+)%.(%d+)")
				cp.evolution_target = rolled[f .. "." .. (t + 1) .. "." .. cp.sl_next].names[side]
				cp.evolution_condition, cp.evolution_xp_threshold, cp.evolution_health_transfer = "xp", 0.12, "percentage"
				cp.sl_next = nil
			end
			for _, w in pairs(x.weapondefs or {}) do
				if w.customparams and w.customparams.speceffect_def then w.customparams.speceffect_def = un .. "_slsplit" end
			end
			UnitDefs[un] = x
		end
	end
end
