--!strict
-- LanternaFesta (ModuleScript) — ReplicatedStorage > Modules > Lutadores
-- Ficha do lutador: identidade, números e textos. O desenho (poses, efeitos, roupa) fica em LutadoresArte.LanternaFesta.

return function(ability: any): any
	return {
		Id = "LanternaFesta", Name = "Mestre das Lanternas", Rarity = "Épico", Element = "Fogo", Symbol = "lanternaPapel", Sound = "Fogo",
		AuraColor = Color3.fromRGB(255, 84, 58), SecondaryColor = Color3.fromRGB(255, 206, 92),
		Style = { "Fogo de festa  ·  explosões", "Lanternas de papel, pavios e fogos de artifício: enche o campo e estoura tudo." },
		Abilities = {
			ability("Z", "LanternasGuia", "Lanternas-Guia", "Lanternas", "🏮", "Bolt", { Cost = 18, Cooldown = 4.5, Damage = 2.7, Range = 75, Size = 8, Speed = 90, Hits = 3, Interval = 0.14, Push = 4, Status = "Queimadura" }),
			ability("X", "SaltoRojao", "Salto do Rojão", "Rojão", "🧨", "Dash", { Cost = 26, Cooldown = 6, Damage = 6.5, Range = 50, Size = 10, Speed = 140, Push = 10, HyperArmor = true, Status = "Queimadura" }),
			ability("C", "RodaFogo", "Roda de Fogos", "Roda", "🎡", "Burst", { Cost = 42, Cooldown = 12, Damage = 2.4, CastTime = 0.4, HyperArmor = true, Size = 17, Hits = 5, Interval = 0.16, Push = 6, Status = "Queimadura" }),
			ability("V", "GrandeFinal", "Grande Final", "Final", "🎆", "Strikes", { Cost = 85, Cooldown = 28, Damage = 6.5, CastTime = 0.9, HyperArmor = true, Range = 24, Size = 36, Hits = 14, Interval = 0.12, Status = "Queimadura" }),
			ability("F", "RodaLanternas", "Roda de Lanternas", "Guarda", "🛡️", "Shield", { Cost = 40, Cooldown = 18, Damage = 7, Size = 18, Hits = 4, Duration = 5, Push = 14, Status = "Queimadura" }),
		},
		Awake = {
			ability("Z", "CortejoLuz", "Cortejo de Luz", "Cortejo", "🏮", "Bolt", { Cost = 18, Cooldown = 4, Damage = 2.4, Range = 85, Size = 9, Speed = 120, Hits = 5, Interval = 0.1, Push = 4, Status = "Queimadura" }),
			ability("X", "RabiolaFogo", "Rabiola de Fogo", "Rabiola", "🪁", "Dash", { Cost = 26, Cooldown = 5, Damage = 8, Range = 60, Size = 12, Speed = 170, Push = 12, HyperArmor = true, Status = "Queimadura" }),
			ability("C", "SoproFesta", "Sopro da Festa", "Sopro", "🎇", "Cone", { Cost = 42, Cooldown = 11, Damage = 13, CastTime = 0.4, HyperArmor = true, Range = 42, Size = 90, Push = 16, Status = "Queimadura" }),
			ability("V", "LanternaSol", "Lanterna-Sol", "Sol", "☀️", "Orb", { Cost = 85, Cooldown = 27, Damage = 36, CastTime = 1.5, HyperArmor = true, Range = 115, Size = 34, Speed = 100, Push = 28, Status = "Queimadura", Breaks = true }),
		},
		Texts = {
			LanternasGuia = "Três lanternas acesas flutuam até o alvo e estouram.", SaltoRojao = "Acende o rojão nos pés e se joga para a frente.",
			RodaFogo = "Uma roda de fogos de artifício gira em volta do corpo.", GrandeFinal = "O céu inteiro vira queima de fogos em cima dos inimigos.",
			RodaLanternas = "Lanternas em roda seguram os golpes e explodem.", CortejoLuz = "Um cortejo de lanternas, uma atrás da outra.",
			RabiolaFogo = "Corre deixando uma fita de fogo e faíscas.", SoproFesta = "Um leque de fogos na altura do peito.",
			LanternaSol = "Uma lanterna do tamanho de uma casa, com um sol dentro.",
		},
	}
end
