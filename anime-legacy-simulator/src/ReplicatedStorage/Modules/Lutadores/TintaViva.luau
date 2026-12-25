--!strict
-- TintaViva (ModuleScript) — ReplicatedStorage > Modules > Lutadores
-- Ficha do lutador: identidade, números e textos. O desenho (poses, efeitos, roupa) fica em LutadoresArte.TintaViva.

return function(ability: any): any
	return {
		Id = "TintaViva", Name = "Pincel Vivo", Rarity = "Lendário", Element = "Sombra", Symbol = "carpa", Sound = "Sombra",
		AuraColor = Color3.fromRGB(70, 86, 168), SecondaryColor = Color3.fromRGB(255, 92, 104),
		Style = { "Tinta e pincel  ·  controle", "Pinta os golpes no ar: carpas de tinta, traços que cortam e poças que prendem." },
		Abilities = {
			ability("Z", "TracoRapido", "Traço Rápido", "Traço", "🖌️", "Lane", { Cost = 18, Cooldown = 3.8, Damage = 8.5, CastTime = 0.16, Range = 64, Size = 9, Speed = 170, Push = 6, Status = "Sangramento" }),
			ability("X", "PocoTinta", "Poço de Tinta", "Poço", "🕳️", "Blink", { Cost = 26, Cooldown = 6.5, Damage = 5.5, CastTime = 0, Range = 44, Size = 8 }),
			ability("C", "LagoCarpas", "Lago das Carpas", "Lago", "🎏", "Strikes", { Cost = 42, Cooldown = 12, Damage = 5, CastTime = 0.4, HyperArmor = true, Range = 18, Size = 24, Hits = 7, Interval = 0.15, Push = 5 }),
			ability("V", "GrandeCarpa", "A Grande Carpa", "Carpa", "🐟", "Lane", { Cost = 85, Cooldown = 28, Damage = 27, CastTime = 1, HyperArmor = true, Range = 105, Size = 17, Speed = 120, Push = 22, Breaks = true }),
			ability("F", "BiomboTinta", "Biombo de Tinta", "Biombo", "🛡️", "Shield", { Cost = 40, Cooldown = 18, Damage = 6, Size = 17, Hits = 5, Duration = 5, Push = 12 }),
		},
		Awake = {
			ability("Z", "TresTracos", "Três Traços", "Traços", "🖌️", "Lane", { Cost = 18, Cooldown = 3.8, Damage = 11.5, CastTime = 0.16, Range = 78, Size = 13, Speed = 190, Push = 8, Status = "Sangramento" }),
			ability("X", "NadoCarpa", "Nado da Carpa", "Nado", "🎏", "Dash", { Cost = 26, Cooldown = 5, Damage = 8, Range = 58, Size = 11, Speed = 150, Push = 12, HyperArmor = true }),
			ability("C", "BorraoVivo", "Borrão Vivo", "Borrão", "🫧", "Burst", { Cost = 42, Cooldown = 11, Damage = 4, CastTime = 0.4, HyperArmor = true, Range = 14, Size = 22, Hits = 5, Interval = 0.15, Status = "Atordoado" }),
			ability("V", "QuadroFinal", "Quadro Final", "Quadro", "🖼️", "Burst", { Cost = 85, Cooldown = 27, Damage = 36, CastTime = 1.2, HyperArmor = true, Range = 28, Size = 32, Push = 26, Breaks = true }),
		},
		Texts = {
			TracoRapido = "Um traço de tinta que corta o que estiver na frente.", PocoTinta = "Mergulha numa poça e sai de outra mais à frente.",
			LagoCarpas = "Abre um lago de tinta; carpas saltam de dentro dele.", GrandeCarpa = "Uma carpa enorme, pintada na hora, atravessa o campo.",
			BiomboTinta = "Pinceladas em volta seguram os golpes e respingam.", TresTracos = "Três traços de uma vez.", NadoCarpa = "Avança dentro de um cardume.",
			BorraoVivo = "A mancha cresce e puxa cinco pancadas de tinta.", QuadroFinal = "Pinta um círculo em volta do alvo e o carimba no chão.",
		},
	}
end
