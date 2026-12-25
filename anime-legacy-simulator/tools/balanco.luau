-- Tabela de equilíbrio dos golpes: dano total, dano por segundo de recarga e alcance de cada poder. Uso: python3 tools/run_sim.py <luau> tools/balanco.luau
local RS = game:GetService("ReplicatedStorage")
local PowerConfig = require(RS.Modules.PowerConfig)
for _, set in ipairs({ { "normal", false }, { "despertar", true } }) do
	print(string.format("\n%-18s %8s %8s %8s %8s  %s", set[1], "total", "dano/s", "maior", "alcance", "golpes (forma: acertos x dano / recarga)"))
	for _, p in ipairs(PowerConfig.Powers) do
		local sum, rate, top, far, words = 0, 0, 0, 0, {}
		for _, slot in ipairs(PowerConfig.Order) do
			local a = PowerConfig.slot(p.Id, slot, set[2])
			if a then
				local d = a.Damage * math.max(1, if a.Shape == "Shield" then 1 else a.Hits)
				sum += d
				rate += d / a.Cooldown
				top = math.max(top, d)
				far = math.max(far, a.Range + a.Size)
				table.insert(words, string.format("%s %s:%dx%g/%g", slot, a.Shape, a.Hits, a.Damage, a.Cooldown))
			end
		end
		print(string.format("%-18s %8.1f %8.2f %8.1f %8.0f  %s", p.Id, sum, rate, top, far, table.concat(words, "  ")))
	end
end
