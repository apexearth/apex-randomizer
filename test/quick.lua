-- Test only: buildings go up ten times as fast.
for _, d in pairs(UnitDefs) do if not d.speed or tonumber(d.speed) == 0 then d.buildtime = (tonumber(d.buildtime) or 100) / 10 end end
