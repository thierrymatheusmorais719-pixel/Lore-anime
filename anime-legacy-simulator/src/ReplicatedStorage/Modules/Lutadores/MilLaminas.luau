--!strict
-- MilLaminas (ModuleScript) — ReplicatedStorage > Modules > Lutadores
-- Ficha do lutador: identidade, números e textos. O desenho (poses, efeitos, roupa) fica em LutadoresArte.MilLaminas.

return function(ability: any): any
	return {
		Id = "MilLaminas", Name = "Dança das Mil Lâminas", Rarity = "Épico", Element = "Vento", Symbol = "espada", Sound = "Lamina",
		AuraColor = Color3.fromRGB(255, 178, 64), SecondaryColor = Color3.fromRGB(255, 240, 200),
		Style = { "Espadas no ar  ·  controle de área", "Não segura arma nenhuma: comanda espadas flutuantes com gestos das mãos." },
		Abilities = {
			ability("Z", "ChuvaAco", "Chuva de Aço", "Aço", "🗡️", "Bolt", { Cost = 18, Cooldown = 4.2, Damage = 1.5, Range = 85, Size = 6, Speed = 160, Hits = 6, Interval = 0.08, Push = 2 }),
			ability("X", "PonteAco", "Ponte de Aço", "Ponte", "🌉", "Dash", { Cost = 26, Cooldown = 6, Damage = 6, Range = 52, Size = 9, Speed = 130, Push = 8, HyperArmor = true }),
			ability("C", "RosaAco", "Rosa de Aço", "Rosa", "🌹", "Burst", { Cost = 42, Cooldown = 12, Damage = 2, CastTime = 0.35, HyperArmor = true, Size = 17, Hits = 6, Interval = 0.14, Push = 5, Status = "Sangramento" }),
			ability("V", "TronoLaminas", "Trono de Lâminas", "Trono", "👑", "Burst", { Cost = 85, Cooldown = 28, Damage = 26, CastTime = 1, HyperArmor = true, Range = 26, Size = 24, Push = 24, Breaks = true }),
			ability("F", "MuralhaAco", "Muralha de Aço", "Muralha", "🛡️", "Shield", { Cost = 40, Cooldown = 18, Damage = 6, Size = 17, Hits = 5, Duration = 5, Push = 14 }),
		},
		Awake = {
			ability("Z", "Salva", "Salva de Cem", "Salva", "🗡️", "Bolt", { Cost = 18, Cooldown = 4, Damage = 1.5, Range = 95, Size = 8, Speed = 190, Hits = 8, Interval = 0.05, Push = 2 }),
			ability("X", "CavalgadaAco", "Cavalgada de Aço", "Cavalgada", "🏇", "Dash", { Cost = 26, Cooldown = 5, Damage = 8, Range = 64, Size = 11, Speed = 170, Push = 12, HyperArmor = true }),
			ability("C", "JuizoAco", "Juízo de Aço", "Juízo", "⚔️", "Strikes", { Cost = 42, Cooldown = 11, Damage = 6, CastTime = 0.4, HyperArmor = true, Range = 22, Size = 30, Hits = 9, Interval = 0.12 }),
			ability("V", "EspiralLaminas", "Espiral das Mil Lâminas", "Espiral", "🌀", "Lane", { Cost = 85, Cooldown = 27, Damage = 33, CastTime = 1, HyperArmor = true, Range = 115, Size = 17, Speed = 140, Push = 26, Breaks = true }),
		},
		Texts = {
			ChuvaAco = "Seis espadas saem de trás de você e voam no alvo.", PonteAco = "Desliza em cima de uma espada e corta o caminho.",
			RosaAco = "Espadas abrem em pétalas e giram em volta.", TronoLaminas = "Uma espada enorme cai do céu e o chão se enche de lâminas.",
			MuralhaAco = "Espadas em pé cercam o corpo e seguram os golpes.", Salva = "Uma salva cerrada de espadas.",
			CavalgadaAco = "Avança com uma tropa de espadas dos dois lados.", JuizoAco = "Espadas gigantes caem de ponta, uma por vez.",
			EspiralLaminas = "Um túnel de espadas girando atravessa tudo pela frente.",
		},
	}
end
