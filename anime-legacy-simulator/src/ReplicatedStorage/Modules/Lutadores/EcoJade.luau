--!strict
-- EcoJade (ModuleScript) — ReplicatedStorage > Modules > Lutadores
-- Ficha do lutador: identidade, números e textos. O desenho (poses, efeitos, roupa) fica em LutadoresArte.EcoJade.

return function(ability: any): any
	return {
		Id = "EcoJade", Name = "Eco de Jade", Rarity = "Raro", Element = "Vento", Symbol = "folha", Sound = "Vento",
		AuraColor = Color3.fromRGB(46, 204, 138), SecondaryColor = Color3.fromRGB(222, 255, 190),
		Style = { "Chutes e folhas  ·  velocidade", "Luta girando, com lâminas de folha e ecos de luz que confundem o inimigo." },
		Abilities = {
			ability("Z", "FolhasGuia", "Folhas-Guia", "Folhas", "🍃", "Bolt", { Cost = 18, Cooldown = 4, Damage = 1.5, Range = 80, Size = 6, Speed = 130, Hits = 5, Interval = 0.09, Push = 2, Status = "Sangramento" }),
			ability("X", "TrocaEco", "Troca de Eco", "Troca", "💨", "Blink", { Cost = 26, Cooldown = 6.5, Damage = 5, CastTime = 0, Range = 42, Size = 7 }),
			ability("C", "RodaFolhas", "Roda de Folhas", "Roda", "🌀", "Burst", { Cost = 42, Cooldown = 12, Damage = 1.8, CastTime = 0.3, HyperArmor = true, Size = 15, Hits = 7, Interval = 0.13, Push = 3 }),
			ability("V", "LotusMil", "Lótus de Mil Folhas", "Lótus", "🪷", "Burst", { Cost = 85, Cooldown = 27, Damage = 5, CastTime = 0.9, HyperArmor = true, Range = 24, Size = 22, Hits = 5, Interval = 0.2, Push = 12, Breaks = true }),
			ability("F", "CasuloJade", "Casulo de Jade", "Casulo", "🛡️", "Shield", { Cost = 40, Cooldown = 18, Damage = 5, Size = 17, Hits = 5, Duration = 5, Push = 14 }),
		},
		Awake = {
			ability("Z", "EnxameJade", "Enxame de Jade", "Enxame", "🍃", "Bolt", { Cost = 18, Cooldown = 4, Damage = 1.6, Range = 90, Size = 8, Speed = 150, Hits = 7, Interval = 0.06, Push = 2, Status = "Sangramento" }),
			ability("X", "TresEcos", "Três Ecos", "Ecos", "💨", "Dash", { Cost = 26, Cooldown = 5, Damage = 7, Range = 56, Size = 11, Speed = 170, Push = 10, HyperArmor = true }),
			ability("C", "JardimAfiado", "Jardim Afiado", "Jardim", "🌿", "Strikes", { Cost = 42, Cooldown = 11, Damage = 5.5, CastTime = 0.35, HyperArmor = true, Range = 20, Size = 30, Hits = 9, Interval = 0.11, Status = "Sangramento" }),
			ability("V", "BosqueAncestral", "Bosque Ancestral", "Bosque", "🎋", "Lane", { Cost = 80, Cooldown = 25, Damage = 30, CastTime = 0.9, HyperArmor = true, Range = 110, Size = 17, Speed = 130, Push = 24, Breaks = true }),
		},
		Texts = {
			FolhasGuia = "Cinco lâminas de folha abrem em curva e se encontram no alvo.", TrocaEco = "Some e reaparece à frente; o eco que ficou no lugar estoura em folhas.",
			RodaFolhas = "Gira com um anel de folhas afiadas que corta tudo em volta.", LotusMil = "Uma flor gigante se fecha sobre o alvo e abre cortando.",
			CasuloJade = "Folhas grossas seguram os golpes; se quebrarem, saem voando.", EnxameJade = "Uma nuvem de folhas-lâmina, uma atrás da outra.",
			TresEcos = "Avança ao lado de dois ecos, os três cortando juntos.", JardimAfiado = "Folhas gigantes caem de ponta e ficam cravadas no chão.",
			BosqueAncestral = "O chão se abre e um bosque de lâminas cresce até o fim do caminho.",
		},
	}
end
