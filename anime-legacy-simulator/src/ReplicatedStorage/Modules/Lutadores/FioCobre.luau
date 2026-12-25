--!strict
-- FioCobre (ModuleScript) — ReplicatedStorage > Modules > Lutadores
-- Ficha do lutador: identidade, números e textos. O desenho (poses, efeitos, roupa) fica em LutadoresArte.FioCobre.

return function(ability: any): any
	return {
		Id = "FioCobre", Name = "Fio de Cobre", Rarity = "Raro", Element = "Raio", Symbol = "bobina", Sound = "Raio",
		AuraColor = Color3.fromRGB(255, 126, 62), SecondaryColor = Color3.fromRGB(255, 120, 220),
		Style = { "Raio em linha reta  ·  mobilidade", "Monta circuitos no ar: bobinas de cobre, viradas retas e choques em sequência." },
		Abilities = {
			ability("Z", "AgulhasCobre", "Agulhas de Cobre", "Agulhas", "📍", "Bolt", { Cost = 18, Cooldown = 4, Damage = 2.2, Range = 85, Size = 5, Speed = 210, Hits = 4, Interval = 0.07, Status = "Eletrificado" }),
			ability("X", "CurtoCircuito", "Curto-Circuito", "Curto", "⚡", "Blink", { Cost = 26, Cooldown = 6, Damage = 5, CastTime = 0, Range = 48, Size = 7, Status = "Eletrificado" }),
			ability("C", "MalhaViva", "Malha Viva", "Malha", "🔌", "Burst", { Cost = 42, Cooldown = 12, Damage = 2.4, CastTime = 0.4, HyperArmor = true, Range = 14, Size = 17, Hits = 5, Interval = 0.16, Status = "Atordoado" }),
			ability("V", "BobinaFinal", "Bobina Final", "Bobina", "🗼", "Burst", { Cost = 85, Cooldown = 28, Damage = 25, CastTime = 1, HyperArmor = true, Range = 26, Size = 22, Push = 22, Status = "Atordoado", Breaks = true }),
			ability("F", "ParaRaio", "Para-Raio", "Para-raio", "🌀", "Counter", { Cost = 38, Cooldown = 14, Damage = 9, Size = 18, Push = 14, Duration = 1.3, Status = "Atordoado" }),
		},
		Awake = {
			ability("Z", "TrilhaCondutora", "Trilha Condutora", "Trilha", "🔗", "Chain", { Cost = 18, Cooldown = 4, Damage = 5, CastTime = 0.1, Range = 52, Size = 28, Hits = 6, Interval = 0.07, Status = "Eletrificado" }),
			ability("X", "LinhaViva", "Linha Viva", "Linha", "⚡", "Dash", { Cost = 26, Cooldown = 4.5, Damage = 8, Range = 60, Size = 10, Speed = 240, Push = 10, HyperArmor = true, Status = "Eletrificado" }),
			ability("C", "GaiolaCobre", "Gaiola de Cobre", "Gaiola", "🥅", "Strikes", { Cost = 42, Cooldown = 11, Damage = 5.5, CastTime = 0.4, HyperArmor = true, Range = 20, Size = 28, Hits = 9, Interval = 0.11, Status = "Eletrificado" }),
			ability("V", "Sobrecarga", "Sobrecarga", "Sobrecarga", "🧲", "Orb", { Cost = 85, Cooldown = 27, Damage = 34, CastTime = 1.5, HyperArmor = true, Range = 120, Size = 32, Speed = 130, Push = 28, Status = "Atordoado", Breaks = true }),
		},
		Texts = {
			AgulhasCobre = "Quatro agulhas quase instantâneas que deixam o alvo eletrificado.", CurtoCircuito = "Vira corrente e reaparece à frente por um caminho de cantos retos.",
			MalhaViva = "Uma malha de fios acende no chão e pulsa cinco vezes.", BobinaFinal = "Ergue uma torre de bobinas e descarrega tudo de uma vez.",
			ParaRaio = "Espera o golpe e devolve a descarga em volta.", TrilhaCondutora = "A corrente salta de inimigo em inimigo.",
			LinhaViva = "Atravessa tudo em linha reta, quase sem tempo de reação.", GaiolaCobre = "Hastes de cobre caem e prendem a área numa gaiola elétrica.",
			Sobrecarga = "Junta toda a carga em anéis girando e lança um núcleo que explode.",
		},
	}
end
