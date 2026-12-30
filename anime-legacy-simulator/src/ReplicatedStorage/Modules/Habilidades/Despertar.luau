--!strict
-- Despertar (ModuleScript) — ReplicatedStorage > Modules > Habilidades > Despertar
-- As quatro habilidades especiais (Z X C V) que entram no lugar das normais enquanto o poder está desperto (tecla Ctrl). Quem lê é o
-- PowerConfig; as formas e os números são os mesmos das normais. Poder que não está aqui continua com as próprias artes.
-- Breaks = quebra a guarda de quem está bloqueando (a tela avisa quem usa e quem está perto).

return function(ability: (slot: any, id: string, name: string, label: string, icon: string, shape: string, values: { [string]: any }) -> any): { [string]: { any } }
	return {
		AuraIniciante = {
			ability("Z", "RajadaKi", "Rajada de Ki", "Rajada", "✨", "Bolt", { Cost = 18, Cooldown = 4, Damage = 1.4, Range = 80, Size = 7, Speed = 140, Hits = 4, Interval = 0.11, Push = 3 }),
			ability("X", "PassoKi", "Passo de Luz", "Passo", "💨", "Blink", { Cost = 22, Cooldown = 5, Damage = 3.5, CastTime = 0, Range = 42, Size = 7 }),
			ability("C", "ColunaKi", "Coluna Espiritual", "Coluna", "🌀", "Burst", { Cost = 40, Cooldown = 10, Damage = 1.3, CastTime = 0.4, HyperArmor = true, Range = 16, Size = 14, Hits = 5, Interval = 0.18, Push = 4 }),
			ability("V", "EstrelaKi", "Estrela do Espírito", "Estrela", "🌟", "Orb", { Cost = 70, Cooldown = 24, Damage = 13, CastTime = 1.2, HyperArmor = true, Range = 100, Size = 26, Speed = 120, Push = 22, Breaks = true }),
		},
		ChamaAzul = {
			ability("Z", "FogosFatuos", "Fogos-Fátuos", "Fátuos", "🔥", "Bolt", { Cost = 18, Cooldown = 4, Damage = 1.7, Range = 80, Size = 8, Speed = 130, Hits = 5, Interval = 0.1, Push = 3, Status = "Queimadura" }),
			ability("X", "VooCeruleo", "Cometa Cerúleo", "Cometa", "☄️", "Dash", { Cost = 26, Cooldown = 6, Damage = 5, Range = 54, Size = 8, Speed = 150, Push = 10, Status = "Queimadura" }),
			ability("C", "SoproAzul", "Sopro do Dragão Azul", "Sopro", "🐉", "Cone", { Cost = 42, Cooldown = 11, Damage = 7, CastTime = 0.45, HyperArmor = true, Range = 40, Size = 90, Push = 16, Status = "Queimadura" }),
			ability("V", "SolAzul", "Sol Cerúleo", "Sol", "🌞", "Burst", { Cost = 80, Cooldown = 28, Damage = 17, CastTime = 1.2, HyperArmor = true, Size = 38, Push = 26, Status = "Queimadura", Breaks = true }),
		},
		RelampagoRoxo = {
			ability("Z", "CadeiaVioleta", "Corrente Violeta", "Corrente", "⚡", "Chain", { Cost = 18, Cooldown = 4, Damage = 4, CastTime = 0.1, Range = 48, Size = 26, Hits = 5, Interval = 0.07, Status = "Eletrificado" }),
			ability("X", "RelampagoVivo", "Relâmpago Vivo", "Relâmpago", "💨", "Blink", { Cost = 24, Cooldown = 5, Damage = 6.5, CastTime = 0, Range = 54, Size = 7, Status = "Eletrificado" }),
			ability("C", "LancaVioleta", "Lança Violeta", "Lança", "🔱", "Lane", { Cost = 42, Cooldown = 10, Damage = 10, CastTime = 0.35, HyperArmor = true, Range = 90, Size = 8, Speed = 260, Push = 14, Status = "Atordoado" }),
			ability("V", "CeuRachado", "Céu Rachado", "Céu", "🌩️", "Burst", { Cost = 90, Cooldown = 28, Damage = 24, CastTime = 1.1, HyperArmor = true, Range = 20, Size = 30, Push = 22, Status = "Eletrificado", Breaks = true }),
		},
		InstintoSuperior = {
			ability("Z", "PalmaVazia", "Palma Vazia", "Palma", "🖐️", "Lane", { Cost = 18, Cooldown = 4, Damage = 7, CastTime = 0.12, Range = 50, Size = 7, Speed = 220, Push = 14 }),
			ability("X", "SemRastro", "Sem Rastro", "Sumir", "💨", "Blink", { Cost = 22, Cooldown = 4, Damage = 7, CastTime = 0, Range = 56, Size = 8 }),
			ability("C", "MilGolpes", "Mil Golpes", "Mil", "👊", "Burst", { Cost = 42, Cooldown = 11, Damage = 1.2, CastTime = 0.2, HyperArmor = true, Range = 9, Size = 14, Hits = 16, Interval = 0.07 }),
			ability("V", "SilencioPrata", "Silêncio Prateado", "Silêncio", "🌙", "Burst", { Cost = 90, Cooldown = 26, Damage = 27, CastTime = 0.9, HyperArmor = true, Size = 34, Push = 24, Status = "Atordoado", Breaks = true }),
		},
		EnergiaDestruidora = {
			ability("Z", "RajadaRuina", "Rajada da Ruína", "Rajada", "🔴", "Bolt", { Cost = 18, Cooldown = 4, Damage = 3.4, Range = 90, Size = 9, Speed = 140, Hits = 4, Interval = 0.12, Push = 6, Status = "Sangramento" }),
			ability("X", "AriteCarmesim", "Aríete Carmesim", "Aríete", "☄️", "Dash", { Cost = 28, Cooldown = 6, Damage = 11, Range = 60, Size = 9, Speed = 160, Push = 18, HyperArmor = true, Breaks = true }),
			ability("C", "CampoRuina", "Campo da Ruína", "Campo", "💥", "Burst", { Cost = 45, Cooldown = 11, Damage = 4, CastTime = 0.5, HyperArmor = true, Size = 26, Hits = 5, Interval = 0.2, Push = 6 }),
			ability("V", "FimCarmesim", "Fim Carmesim", "Fim", "🌑", "Orb", { Cost = 90, Cooldown = 28, Damage = 38, CastTime = 1.6, HyperArmor = true, Range = 130, Size = 36, Speed = 130, Push = 32, Status = "Repulsao", Breaks = true }),
		},
		VazioCeleste = {
			ability("Z", "PoeiraEstelar", "Poeira Estelar", "Poeira", "✨", "Bolt", { Cost = 18, Cooldown = 4, Damage = 3.6, Range = 100, Size = 8, Speed = 160, Hits = 6, Interval = 0.08, Push = 3 }),
			ability("X", "BuracoMinhoca", "Atalho das Estrelas", "Atalho", "🌠", "Blink", { Cost = 26, Cooldown = 4, Damage = 13, CastTime = 0, Range = 72, Size = 10 }),
			ability("C", "ChuvaCometas", "Chuva de Cometas", "Cometas", "☄️", "Strikes", { Cost = 45, Cooldown = 11, Damage = 8, CastTime = 0.4, HyperArmor = true, Range = 24, Size = 38, Hits = 14, Interval = 0.1 }),
			ability("V", "ColisaoGalaxias", "Colisão de Galáxias", "Colisão", "🌌", "Orb", { Cost = 90, Cooldown = 28, Damage = 46, CastTime = 1.8, HyperArmor = true, Range = 130, Size = 42, Speed = 120, Push = 36, Status = "Repulsao", Breaks = true }),
		},
		ImperadorChamas = {
			ability("Z", "BalaFogo", "Rajada Incandescente", "Rajada", "🔥", "Bolt", { Cost = 18, Cooldown = 4, Damage = 3, Range = 80, Size = 8, Speed = 120, Hits = 3, Interval = 0.14, Push = 5, Status = "Queimadura" }),
			ability("X", "CometaIgneo", "Cometa Ígneo", "Cometa", "☄️", "Dash", { Cost = 28, Cooldown = 6, Damage = 8, Range = 62, Size = 9, Speed = 160, Push = 14, HyperArmor = true, Status = "Queimadura" }),
			ability("C", "SoproInferno", "Sopro do Inferno", "Sopro", "🐉", "Cone", { Cost = 45, Cooldown = 11, Damage = 11, CastTime = 0.45, HyperArmor = true, Range = 46, Size = 100, Push = 18, Status = "Queimadura" }),
			ability("V", "Supernova", "Supernova Carmesim", "Supernova", "🌞", "Burst", { Cost = 90, Cooldown = 32, Damage = 25, CastTime = 1.3, HyperArmor = true, Size = 44, Push = 30, Status = "Queimadura", Breaks = true }),
		},
		ZeroAbsoluto = {
			ability("Z", "ChuvaLancas", "Salva Glacial", "Salva", "🧊", "Bolt", { Cost = 18, Cooldown = 4, Damage = 2.3, Range = 90, Size = 7, Speed = 170, Hits = 6, Interval = 0.08, Push = 2, Status = "Congelamento" }),
			ability("X", "Avalanche", "Avalanche", "Avalanche", "🏔️", "Dash", { Cost = 28, Cooldown = 6, Damage = 8, Range = 60, Size = 10, Speed = 140, Push = 10, HyperArmor = true, Status = "Congelamento" }),
			ability("C", "SoproPolar", "Sopro Polar", "Sopro", "❄️", "Cone", { Cost = 45, Cooldown = 11, Damage = 11, CastTime = 0.45, HyperArmor = true, Range = 44, Size = 110, Push = 6, Status = "Congelamento" }),
			ability("V", "InvernoEterno", "Inverno Eterno", "Inverno", "🌨️", "Burst", { Cost = 90, Cooldown = 32, Damage = 26, CastTime = 1.2, HyperArmor = true, Size = 42, Push = 0, Status = "Congelamento", Breaks = true }),
		},
		SenhorTrovao = {
			ability("Z", "TeiaTrovao", "Teia do Trovão", "Teia", "🕸️", "Chain", { Cost = 18, Cooldown = 4, Damage = 6, CastTime = 0.1, Range = 54, Size = 30, Hits = 7, Interval = 0.06, Status = "Eletrificado" }),
			ability("X", "CorpoTrovao", "Corpo de Trovão", "Trovão", "⚡", "Blink", { Cost = 26, Cooldown = 4, Damage = 9, CastTime = 0, Range = 66, Size = 9, Status = "Eletrificado" }),
			ability("C", "MarteloTrovao", "Martelo do Trovão", "Martelo", "🔨", "Burst", { Cost = 45, Cooldown = 11, Damage = 13, CastTime = 0.5, HyperArmor = true, Range = 14, Size = 20, Push = 16, Status = "Atordoado", Breaks = true }),
			ability("V", "TempestadeFinal", "Tempestade Final", "Tempestade", "🌩️", "Strikes", { Cost = 90, Cooldown = 30, Damage = 9, CastTime = 0.9, HyperArmor = true, Range = 22, Size = 44, Hits = 18, Interval = 0.11, Status = "Eletrificado" }),
		},
		BestaInterior = {
			ability("Z", "GarrasLoucas", "Garras Loucas", "Garras", "🐾", "Burst", { Cost = 18, Cooldown = 4, Damage = 1.6, CastTime = 0.1, Range = 8, Size = 13, Hits = 9, Interval = 0.07, Status = "Sangramento" }),
			ability("X", "BoteFera", "Bote da Fera", "Bote", "🦊", "Dash", { Cost = 28, Cooldown = 5, Damage = 13, Range = 66, Size = 10, Speed = 180, Push = 20, HyperArmor = true, Status = "Sangramento", Breaks = true }),
			ability("C", "UivoRubro", "Uivo Rubro", "Uivo", "💢", "Burst", { Cost = 45, Cooldown = 11, Damage = 18, CastTime = 0.5, HyperArmor = true, Size = 34, Push = 28, Status = "Atordoado" }),
			ability("V", "LuaDevorada", "Lua Devorada", "Lua", "🌑", "Orb", { Cost = 90, Cooldown = 28, Damage = 50, CastTime = 1.8, HyperArmor = true, Range = 140, Size = 44, Speed = 130, Push = 38, Status = "Repulsao", Breaks = true }),
		},
		CoracaoSombrio = {
			ability("Z", "LuasNegras", "Luas Negras", "Luas", "🌘", "Bolt", { Cost = 18, Cooldown = 4, Damage = 3.6, Range = 85, Size = 9, Speed = 150, Hits = 4, Interval = 0.1, Push = 5, Status = "Sangramento" }),
			ability("X", "AbracoNoite", "Abraço da Noite", "Abraço", "🌫️", "Blink", { Cost = 26, Cooldown = 5, Damage = 11, CastTime = 0, Range = 60, Size = 9, Status = "Sangramento" }),
			ability("C", "FomeSombria", "Fome Sombria", "Fome", "💀", "Burst", { Cost = 45, Cooldown = 11, Damage = 1.8, CastTime = 0.2, HyperArmor = true, Range = 9, Size = 15, Hits = 12, Interval = 0.08, Status = "Sangramento" }),
			ability("V", "EclipseSombrio", "Eclipse do Coração", "Eclipse", "🌑", "Orb", { Cost = 90, Cooldown = 28, Damage = 48, CastTime = 1.7, HyperArmor = true, Range = 120, Size = 40, Speed = 120, Push = 34, Status = "Repulsao", Breaks = true }),
		},
		LaminaVentania = {
			ability("Z", "TresVentos", "Três Ventos", "Ventos", "🌪️", "Lane", { Cost = 18, Cooldown = 4, Damage = 11, CastTime = 0.15, Range = 80, Size = 11, Speed = 220, Push = 10 }),
			ability("X", "PassoSemSom", "Passo sem Som", "Passo", "💨", "Blink", { Cost = 26, Cooldown = 5, Damage = 11, CastTime = 0, Range = 64, Size = 8, Status = "Sangramento" }),
			ability("C", "JardimLaminas", "Jardim de Lâminas", "Jardim", "🌸", "Burst", { Cost = 45, Cooldown = 11, Damage = 2, CastTime = 0.2, HyperArmor = true, Size = 24, Hits = 14, Interval = 0.08, Status = "Sangramento" }),
			ability("V", "HorizontePartido", "Horizonte Partido", "Horizonte", "🌅", "Lane", { Cost = 90, Cooldown = 28, Damage = 38, CastTime = 1, HyperArmor = true, Range = 130, Size = 20, Speed = 240, Push = 26, Breaks = true }),
		},
	}
end
