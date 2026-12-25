--!strict
-- PunhoCometa (ModuleScript) — ReplicatedStorage > Modules > Lutadores
-- Ficha do lutador: identidade, números e textos. O desenho (poses, efeitos, roupa) fica em LutadoresArte.PunhoCometa.

return function(ability: any): any
	return {
		Id = "PunhoCometa", Name = "Punho Cometa", Rarity = "Épico", Element = "Energia", Symbol = "estrela5", Sound = "Energia",
		AuraColor = Color3.fromRGB(92, 152, 255), SecondaryColor = Color3.fromRGB(255, 226, 96),
		Style = { "Boxe estelar  ·  combos de perto", "Boxe rápido com luvas de estrela: sequência curta, esquiva e nocaute no fim." },
		Abilities = {
			ability("Z", "JabEstelar", "Jab Estelar", "Jab", "⭐", "Bolt", { Cost = 18, Cooldown = 4, Damage = 2.8, Range = 60, Size = 7, Speed = 150, Hits = 3, Interval = 0.12, Push = 6 }),
			ability("X", "PassoCometa", "Passo Cometa", "Passo", "☄️", "Dash", { Cost = 26, Cooldown = 5.5, Damage = 6.5, Range = 48, Size = 9, Speed = 170, Push = 14, HyperArmor = true }),
			ability("C", "SequenciaOrbita", "Sequência em Órbita", "Órbita", "🪐", "Burst", { Cost = 42, Cooldown = 11, Damage = 1.7, CastTime = 0.2, HyperArmor = true, Range = 8, Size = 13, Hits = 8, Interval = 0.1, Push = 3, Status = "Atordoado" }),
			ability("V", "NocauteMeteoro", "Nocaute Meteoro", "Nocaute", "💫", "Lane", { Cost = 85, Cooldown = 27, Damage = 27, CastTime = 0.9, HyperArmor = true, Range = 90, Size = 16, Speed = 200, Push = 34, Status = "Repulsao", Breaks = true }),
			ability("F", "GuardaCometa", "Guarda do Boxeador", "Guarda", "🥊", "Counter", { Cost = 36, Cooldown = 13, Damage = 10, Size = 16, Push = 20, Duration = 1.4, Status = "Atordoado" }),
		},
		Awake = {
			ability("Z", "JabConstelacao", "Jab Constelação", "Constelação", "✨", "Chain", { Cost = 18, Cooldown = 3.8, Damage = 5.5, CastTime = 0.1, Range = 48, Size = 26, Hits = 6, Interval = 0.08, Push = 4 }),
			ability("X", "PassoGaleria", "Rastro da Galáxia", "Rastro", "🌌", "Dash", { Cost = 26, Cooldown = 4.6, Damage = 8.5, Range = 60, Size = 11, Speed = 210, Push = 16, HyperArmor = true }),
			ability("C", "CemEstrelas", "Cem Estrelas", "Cem", "🌟", "Cone", { Cost = 42, Cooldown = 11, Damage = 14, CastTime = 0.35, HyperArmor = true, Range = 38, Size = 70, Push = 18, Status = "Atordoado" }),
			ability("V", "QuedaCometa", "Queda do Cometa", "Queda", "☄️", "Burst", { Cost = 85, Cooldown = 26, Damage = 36, CastTime = 1.1, HyperArmor = true, Range = 28, Size = 30, Push = 34, Breaks = true }),
		},
		Texts = {
			JabEstelar = "Três jabs que viram estrelas e voam.", PassoCometa = "Entra na guarda do inimigo com um direto.", SequenciaOrbita = "Oito socos girando em volta do alvo.",
			NocauteMeteoro = "Carrega o direto e solta um cometa em linha reta.", GuardaCometa = "Fecha a guarda; se tomar o golpe, responde com um gancho.",
			JabConstelacao = "O soco salta de estrela em estrela entre os inimigos.", PassoGaleria = "Atravessa tudo deixando um rastro de estrelas.",
			CemEstrelas = "Tantos socos que viram uma chuva de estrelas.", QuedaCometa = "Um cometa inteiro cai no lugar marcado.",
		},
	}
end
