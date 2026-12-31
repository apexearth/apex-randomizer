local core, floor, max, min, abs = SL.core, math.floor, math.max, math.min, math.abs
local c, code, copy, n0, get, mul, build, hurt, fly, hover, power = unpack(SL.k)

-- A constructor in another body. x: the normal one at this tier's price, which keeps its job; u: the roll.
local function wear(x, u, t)
	local d, q, own = copy(get(u.body)), u.q / 100, x.customparams
	local pay = c.fair and q * (u.pow and 1.15 or 1) or 1
	local was, flew = n0(d.metalcost), u.mv == "air" and not d.canfly
	local function slow(m) return m == "air" and 0.6 or 1 end
	u.metal = SL.nice(n0(x.metalcost) * pay)
	local k = u.metal / was
	d.metalcost, d.energycost, d.buildtime = u.metal, n0(x.energycost) * pay, n0(x.buildtime) * pay
	d.workertime = max(5, floor(n0(x.workertime) * q * slow(u.mv) / slow(u.was) + 0.5))
	d.health = SL.nice(n0(d.health) * k ^ 0.9 * (flew and 0.5 or 1))
	d.speed = floor(n0(d.speed) * (flew and 2 or u.moved and 1.2 or 1) + 0.5)
	d.builddistance = max(n0(d.builddistance), n0(x.builddistance))
	for _, y in ipairs({ "energymake", "metalmake", "energystorage", "metalstorage", "energyupkeep", "terraformspeed", "repairspeed", "reclaimspeed", "capturespeed", "resurrectspeed" }) do d[y] = x[y] end
	d.canassist, d.canrepair, d.canreclaim, d.canrestore, d.maxthisunit = nil, nil, nil, nil, nil
	d.weapons, d.weapondefs = d.weapons or {}, d.weapondefs or {}
	for _, w in pairs(d.weapondefs) do hurt(w, k < 1 and k ^ 0.75 or k) end
	if flew then fly(d); d.corpse = nil elseif u.moved then hover(d) end
	if u.pow then power[u.pow](d, u) end
	local cp = d.customparams
	cp.techlevel, cp.unitgroup, cp.sl_body = own.techlevel, own.unitgroup, u.body
	cp.armordef = u.mv == "air" and "vtol" or u.body:find("sub$") and "subs" or "standard"
	cp.i18n_en_humanname = core.conName(u, t, SL.con[u.body])
	cp.i18n_en_tooltip = "Builds Tier " .. (t + 1) .. " structures and labs" .. (u.q ~= 100 and ", " .. abs(u.q - 100) .. "% " .. (u.q > 100 and "faster" or "slower") .. " than usual" or "") .. (u.pow and ". Power: " .. SL.PTEXT[u.pow] or "")
	d.name = cp.i18n_en_humanname
	SL.dry(d, u.mv)
	SL.tidy(d)
	return d
end

