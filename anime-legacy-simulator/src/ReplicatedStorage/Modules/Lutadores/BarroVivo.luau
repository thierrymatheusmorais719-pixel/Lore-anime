--!strict
-- BarroVivo (ModuleScript) — ReplicatedStorage > Modules > Lutadores
-- Ficha do lutador: identidade, números e textos. O desenho (poses, efeitos, roupa) fica em LutadoresArte.BarroVivo.

return function(ability: any): any
	return {
		Id = "BarroVivo", Name = "Barro Vivo", Rarity = "Raro", Element = "Energia", Symbol = "treino", Sound = "Slam",
		AuraColor = Color3.fromRGB(226, 122, 78), SecondaryColor = Color3.fromRGB(255, 214, 160),
		Style = { "Punhos de barro  ·  força e distância", "Os braços esticam, crescem e endurecem: socos pesados que chegam longe." },
		Abilities = {
			ability("Z", "SocoEsticado", "Soco Esticado", "Esticado", "👊", "Lane", { Cost = 18, Cooldown = 4, Damage = 9, CastTime = 0.18, Range = 48, Size = 8, Speed = 170, Push = 16 }),
			ability("X", "Estilingue", "Estilingue", "Estilingue", "🪃", "Dash", { Cost = 26, Cooldown = 6, Damage = 7, Range = 54, Size = 9, Speed = 140, Push = 14, HyperArmor = true }),
			ability("C", "ChuvaPunhos", "Chuva de Punhos", "Punhos", "🥊", "Strikes", { Cost = 42, Cooldown = 12, Damage = 5, CastTime = 0.35, HyperArmor = true, Range = 18, Size = 24, Hits = 8, Interval = 0.13, Push = 4 }),
			ability("V", "MaoMontanha", "Mão da Montanha", "Montanha", "⛰️", "Burst", { Cost = 85, Cooldown = 28, Damage = 27, CastTime = 1, HyperArmor = true, Range = 24, Size = 23, Push = 24, Status = "Atordoado", Breaks = true }),
			ability("F", "CascaDura", "Casca Dura", "Casca", "🛡️", "Shield", { Cost = 40, Cooldown = 18, Damage = 7, Size = 16, Hits = 6, Duration = 5, Push = 16 }),
		},
		Awake = {
			ability("Z", "SocoDuplo", "Soco Duplo", "Duplo", "👊", "Lane", { Cost = 18, Cooldown = 3.8, Damage = 12, CastTime = 0.18, Range = 60, Size = 11, Speed = 190, Push = 20 }),
			ability("X", "BolaBarro", "Bola de Barro", "Bola", "🏐", "Dash", { Cost = 26, Cooldown = 5, Damage = 9, Range = 60, Size = 11, Speed = 130, Push = 18, HyperArmor = true }),
			ability("C", "RajadaSemFim", "Rajada Sem Fim", "Rajada", "💥", "Cone", { Cost = 42, Cooldown = 11, Damage = 15, CastTime = 0.35, HyperArmor = true, Range = 42, Size = 80, Push = 20 }),
			ability("V", "Colosso", "Punho do Colosso", "Colosso", "🗿", "Lane", { Cost = 85, Cooldown = 27, Damage = 35, CastTime = 1.1, HyperArmor = true, Range = 100, Size = 20, Speed = 130, Push = 32, Breaks = true }),
		},
		Texts = {
			SocoEsticado = "O braço estica e acerta de longe.", Estilingue = "Crava as mãos à frente e se lança como um elástico.", ChuvaPunhos = "Punhos de barro caem do alto na área.",
			MaoMontanha = "Uma mão gigante se ergue atrás de você e esmaga o alvo.", CascaDura = "Placas de barro seco seguram os golpes e estouram.",
			SocoDuplo = "Os dois braços esticam juntos.", BolaBarro = "Vira uma bola de barro e atropela tudo.", RajadaSemFim = "Dezenas de socos esticados em leque.",
			Colosso = "O braço vira o de um gigante e atravessa o campo.",
		},
	}
end
