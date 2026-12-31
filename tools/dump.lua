-- Prints every unit as the mod sees it, one line each, for tools/catalog.py.
local function s(v)
	local t = type(v)
	if t == "table" then
		local o = {}
		for k, x in pairs(v) do o[#o + 1] = "[" .. string.format("%q", tostring(k)) .. "]=" .. s(x) end
		return "{" .. table.concat(o, ",") .. "}"
	elseif t == "string" then return (string.format("%q", v):gsub("\\\n", " "))
	end
	return tostring(v)
end
for name, d in pairs(UnitDefs) do
	local c = {}
	for k, v in pairs(d) do if k ~= "featuredefs" and k ~= "sounds" and k ~= "sfxtypes" then c[k] = v end end
	Spring.Echo("SLDUMP " .. name .. " " .. s(c))
end
Spring.Echo("SLDUMPEND")
