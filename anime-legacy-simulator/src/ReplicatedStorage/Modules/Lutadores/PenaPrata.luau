--!strict
-- PenaPrata (ModuleScript) — ReplicatedStorage > Modules > Lutadores
-- Ficha do lutador: identidade, números e textos. O desenho (poses, efeitos, roupa) fica em LutadoresArte.PenaPrata.

return function(ability: any): any
	return {
		Id = "PenaPrata", Name = "Pena de Prata", Rarity = "Épico", Element = "Vento", Symbol = "pena", Sound = "Lamina", Weapon = "Espada",
		AuraColor = Color3.fromRGB(176, 170, 255), SecondaryColor = Color3.fromRGB(246, 248, 255),
		Style = { "Espada leve  ·  alcance", "Uma lâmina longa e asas de penas prateadas: cortes limpos, voo rasante e muito alcance." },
		Abilities = {
			ability("Z", "CortePluma", "Corte de Pluma", "Pluma", "🪶", "Lane", { Cost = 18, Cooldown = 3.8, Damage = 8.5, CastTime = 0.16, Range = 72, Size = 8, Speed = 190, Push = 6, Status = "Sangramento" }),
			ability("X", "VooRasante", "Voo Rasante", "Rasante", "🕊️", "Dash", { Cost = 26, Cooldown = 5.5, Damage = 6.5, Range = 50, Size = 9, Speed = 150, Push = 8, HyperArmor = true }),
			ability("C", "AsasDuplas", "Asas Duplas", "Asas", "🪽", "Burst", { Cost = 42, Cooldown = 12, Damage = 6, CastTime = 0.45, HyperArmor = true, Range = 9, Size = 17, Hits = 2, Interval = 0.3, Push = 16 }),
			ability("V", "UltimaRevoada", "Última Revoada", "Revoada", "🦢", "Lane", { Cost = 85, Cooldown = 27, Damage = 26, CastTime = 0.9, HyperArmor = true, Range = 105, Size = 15, Speed = 170, Push = 22, Breaks = true }),
			ability("F", "Penugem", "Penugem", "Penugem", "🛡️", "Shield", { Cost = 40, Cooldown = 18, Damage = 5, Size = 16, Hits = 4, Duration = 5, Push = 16 }),
		},
		Awake = {
			ability("Z", "PlumaTripla", "Pluma Tripla", "Tripla", "🪶", "Lane", { Cost = 18, Cooldown = 3.6, Damage = 11, CastTime = 0.16, Range = 85, Size = 12, Speed = 220, Push = 8, Status = "Sangramento" }),
			ability("X", "MergulhoPrata", "Mergulho de Prata", "Mergulho", "🕊️", "Dash", { Cost = 26, Cooldown = 4.8, Damage = 8, Range = 62, Size = 11, Speed = 200, Push = 12, HyperArmor = true }),
			ability("C", "ChuvaPenas", "Chuva de Penas", "Chuva", "🌧️", "Strikes", { Cost = 42, Cooldown = 11, Damage = 5, CastTime = 0.35, HyperArmor = true, Range = 20, Size = 30, Hits = 11, Interval = 0.09, Status = "Sangramento" }),
			ability("V", "GarcaLuz", "Garça de Luz", "Garça", "🦢", "Lane", { Cost = 85, Cooldown = 26, Damage = 34, CastTime = 1, HyperArmor = true, Range = 125, Size = 19, Speed = 150, Push = 26, Breaks = true }),
		},
		Texts = {
			CortePluma = "Um corte que sai da espada em forma de pena.", VooRasante = "Avança rente ao chão com asas abertas.",
			AsasDuplas = "Duas asas enormes batem, uma de cada lado.", UltimaRevoada = "Uma pena gigante de prata corta o caminho inteiro.",
			Penugem = "Penas flutuam em volta e seguram os golpes; quebradas, elas disparam.", PlumaTripla = "Três cortes de pena lado a lado.",
			MergulhoPrata = "Atravessa os inimigos como uma flecha de prata.", ChuvaPenas = "Penas afiadas caem do céu, uma atrás da outra.",
			GarcaLuz = "Uma garça feita de penas voa em linha reta, batendo as asas.",
		},
	}
end
