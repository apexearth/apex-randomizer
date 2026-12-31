-- Test only: growing needs almost no experience.
for _, d in pairs(UnitDefs) do local cp = d.customparams; if cp and cp.sl_key and cp.evolution_target then cp.evolution_xp_threshold = 0.000001 end end
