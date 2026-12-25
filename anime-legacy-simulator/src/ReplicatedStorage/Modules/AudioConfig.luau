--!strict
-- AudioConfig (ModuleScript) — ReplicatedStorage > Modules > AudioConfig
-- Todos os sons e músicas do jogo. Os IDs foram conferidos no catálogo do Roblox: são da própria Roblox (criador 1) ou da APM Music
-- (APMOfficial, músicas que o Roblox libera para qualquer jogo). Para trocar, ponha "rbxassetid://SEU_ID".
-- Cada som é feito de CAMADAS: conjuração (Efeitos), impacto (Efeitos) e grave com eco (Graves).

local AudioConfig = {}

export type Layer = { Id: string, Volume: number, Pitch: number, Delay: number?, Bus: string?, Length: number? }

local SLASH, LUNGE, PING = "rbxasset://sounds/swordslash.wav", "rbxasset://sounds/swordlunge.wav", "rbxasset://sounds/electronicpingshort.wav"
local WHOOSH, HEAVY, SPELL = "rbxassetid://15674975792", "rbxassetid://107073250463751", "rbxassetid://108306323478967" -- Roblox_UI_Whoosh_03, Whoosh Heavy Low, Whoosh Magic Spell
local BOOM, DEEP, HIT = "rbxassetid://1837830263", "rbxassetid://1837830248", "rbxassetid://9043338036" -- Deep Boom 12, Deep Boom 09, Big Impact Hit 11
local CANNON, GLASS, ZAP, ROCKET = "rbxassetid://3149249837", "rbxassetid://12222005", "rbxassetid://12222019", "rbxassetid://12222132" -- Cannon_Explode, glassbreak, HalloweenLightning, Shoulder fired rocket
local ROAR, METAL, SHIMMER, PUNCH = "rbxassetid://9120031442", "rbxassetid://1837829231", "rbxassetid://1841209502", "rbxassetid://9043183024" -- Lion Roar Growl, Metal Hit 13, Beautiful Shimmer, Punch And Bass Swell

local function layer(id: string, volume: number, pitch: number, delay: number?, bus: string?, length: number?): Layer
	return { Id = id, Volume = volume, Pitch = pitch, Delay = delay, Bus = bus, Length = length }
end

AudioConfig.Sounds = {
	-- golpes: o braço cortando o ar, o acerto leve e o acerto pesado (ImpactFx)
	CorteAr = { layer(WHOOSH, 0.78, 1, 0, nil, 0.33) },
	Toque = { layer(HIT, 0.64, 1.2, 0, nil, 0.37), layer(DEEP, 0.26, 1.23, 0.018, "Graves", 0.42) },
	Peso = { layer(HIT, 0.81, 1.06, 0, nil, 0.54), layer(DEEP, 0.6, 0.94, 0.018, "Graves", 0.85) },
	Hit = { layer(SLASH, 0.8, 1), layer(PUNCH, 0.35, 1.5, 0, nil, 0.4) },
	Crit = { layer(SLASH, 1, 1), layer(HIT, 0.4, 1.4, 0, "Graves", 1) },
	Skill = { layer(LUNGE, 1, 1), layer(HEAVY, 0.4, 1.3) },
	Ultimate = { layer(LUNGE, 1, 1), layer(SPELL, 0.5, 1), layer(BOOM, 0.8, 1, 0.25, "Graves") },
	Awaken = { layer(PING, 0.6, 1), layer(SPELL, 0.6, 0.8), layer(DEEP, 0.9, 0.9, 0.1, "Graves") },
	Train = { layer(PING, 1, 1) },
	Spin = { layer(PING, 1, 1), layer(SHIMMER, 0.3, 1.2) },
	Rebirth = { layer(PING, 1, 1), layer(SHIMMER, 0.7, 0.9), layer(DEEP, 0.6, 1, 0, "Graves") },
	LevelUp = { layer(SHIMMER, 0.9, 1.15) },
	Dash = { layer(WHOOSH, 0.7, 1.1) },
	Jump = { layer(WHOOSH, 0.5, 1.4) },
	Parry = { layer(METAL, 0.9, 1.3, 0, nil, 1.6) },
	Block = { layer(METAL, 0.4, 0.8, 0, nil, 0.6) },
	Break = { layer(GLASS, 0.9, 0.8), layer(HIT, 0.6, 1, 0, "Graves", 1.4) },
	Impact = { layer(HIT, 0.6, 1.2, 0, nil, 1.2), layer(DEEP, 0.4, 1.2, 0, "Graves", 2.4) }, -- golpe de poder acertando
	Blast = { layer(CANNON, 0.9, 0.9), layer(BOOM, 0.9, 0.8, 0, "Graves") }, -- explosão grande
	Slam = { layer(HIT, 0.9, 0.8, 0, nil, 2), layer(BOOM, 0.8, 0.9, 0, "Graves") },
	Roar = { layer(ROAR, 1, 0.9), layer(DEEP, 0.7, 0.7, 0.1, "Graves") },
	-- sinais de mão: um "tsu" seco por troca; no último as palmas se fecham com peso
	SinalMao = { layer(WHOOSH, 0.9, 2.5, 0, nil, 0.1), layer(SLASH, 0.3, 2.1, 0, nil, 0.08) },
	SinalFim = { layer(WHOOSH, 0.9, 1.9, 0, nil, 0.16), layer(HIT, 0.55, 1.5, 0, nil, 0.3), layer(DEEP, 0.6, 1, 0.02, "Graves", 0.9) },
	-- os olhos despertando: o puxão, o corte e o metal vibrando no agudo
	OlhoAtiva = { layer(SPELL, 0.35, 1.7, 0, nil, 0.5), layer(METAL, 0.85, 2.1, 0.16, nil, 2.2), layer(SHIMMER, 0.35, 1.7, 0.18, nil, 2), layer(DEEP, 0.7, 1.1, 0.16, "Graves", 1.2) },
	-- conjuração de cada elemento
	Fogo = { layer(ROCKET, 0.7, 0.8), layer(HEAVY, 0.6, 1) },
	Gelo = { layer(GLASS, 0.6, 1.2), layer(SHIMMER, 0.3, 1.4, 0, nil, 1.6) },
	Raio = { layer(ZAP, 0.8, 1.5, 0, nil, 1.4), layer(WHOOSH, 0.5, 1.3) },
	Besta = { layer(ROAR, 0.6, 1.25, 0, nil, 2.2), layer(HEAVY, 0.5, 1.1) },
	Energia = { layer(SPELL, 0.5, 1.2, 0, nil, 3) },
	Sombra = { layer(SPELL, 0.55, 0.62, 0, nil, 2.4), layer(DEEP, 0.7, 0.75, 0.04, "Graves", 1.6), layer(WHOOSH, 0.5, 0.6, 0, nil, 0.5) },
	Vento = { layer(WHOOSH, 0.8, 0.8, 0, nil, 0.6), layer(WHOOSH, 0.5, 1.5, 0.07, nil, 0.3) },
	Lamina = { layer(SLASH, 0.75, 1.15), layer(METAL, 0.22, 1.9, 0.02, nil, 0.7) }, -- a espada cortando o ar
	Chute = { layer(WHOOSH, 0.8, 0.85, 0, nil, 0.35), layer(HIT, 0.6, 0.85, 0.05, nil, 0.7), layer(DEEP, 0.5, 1, 0.06, "Graves", 1) },
	-- Regente do Crepúsculo: metal grave, areia de ampulheta e o golpe de um relógio de torre
	RegenteCarga = { layer(SPELL, 0.5, 0.6), layer(DEEP, 0.8, 0.6, 0.1, "Graves"), layer(SHIMMER, 0.25, 0.7, 0.3) },
	RegenteOnda = { layer(BOOM, 1, 0.75, 0, "Graves"), layer(METAL, 0.5, 0.5, 0.02, nil, 2.6), layer(LUNGE, 0.6, 0.8) },
	RegentePortal = { layer(WHOOSH, 0.7, 0.6), layer(DEEP, 0.6, 1.1, 0.05, "Graves", 1.6) },
	RegenteEclipse = { layer(METAL, 0.7, 0.42, 0, nil, 4), layer(DEEP, 1, 0.55, 0.05, "Graves"), layer(SPELL, 0.35, 0.5, 0.2) },
	RegenteLamina = { layer(METAL, 0.9, 1.05, 0, nil, 2.2), layer(SLASH, 0.6, 0.8), layer(HIT, 0.6, 0.9, 0.02, "Graves", 1.2) },
	RegenteCorte = { layer(SLASH, 0.8, 0.82), layer(WHOOSH, 0.5, 0.8, 0, nil, 0.5) },
	RegenteHora = { layer(METAL, 0.6, 0.62, 0, nil, 1.8), layer(DEEP, 0.5, 0.9, 0.01, "Graves", 1) },
} :: { [string]: { Layer } }

-- SONS FEITOS PARA ESTE JOGO (arquivos na pasta sons/, gerados por tools/sons/sons.py). O Roblox só toca áudio enviado à conta de quem
-- publica o jogo: envie o arquivo (Criar > Áudio) e cole aqui o "rbxassetid://NUMERO". Vazio = usa as camadas de cima.
AudioConfig.Proprios = {
	SinalMao = "",
	SinalFim = "",
	OlhoAtiva = "",
	MeteoroQueda = "",
	MeteoroExplosao = "",
	-- golpes
	CorteAr = "",
	Toque = "",
	Peso = "",
	Hit = "",
	Crit = "",
	Dash = "",
	Block = "",
	Parry = "",
	Break = "",
	-- pancadas grandes
	Impact = "",
	Slam = "",
	Blast = "",
	-- elementos e força
	Fogo = "",
	Gelo = "",
	Raio = "",
	Energia = "",
	Sombra = "",
	Vento = "",
	Lamina = "",
	Chute = "",
	Awaken = "",
	LevelUp = "",
} :: { [string]: string }

AudioConfig.Distance = { Near = 24, Far = 320 } -- começa a baixar em Near; some em Far
AudioConfig.MaxVoices = 28 -- sons ao mesmo tempo

-- música de cada ilha (Mar = longe de todas)
AudioConfig.Music = {
	Menu = "rbxassetid://119934484562593", -- Koto Chill A (tela inicial)
	Vila = "rbxassetid://71364450485297", -- Koto Chill D
	Floresta = "rbxassetid://1843006342", -- Night Ninja (Underscore)
	Templo = "rbxassetid://1846310773", -- Minimal Koto
	Palacio = "rbxassetid://9046674761", -- Taiko Thunderstorm (Underscore)
	Naufragio = "rbxassetid://1837275525", -- Pirate Island
	Bosque = "rbxassetid://1840267767", -- The Eternal Forest
	Selva = "rbxassetid://1836017217", -- Atmospheric Jungle
	Arena = "rbxassetid://1839525927", -- Sword Fight
	Dunas = "rbxassetid://9040296745", -- Desert Trails
	Pico = "rbxassetid://1838438057", -- Frostbite
	Forte = "rbxassetid://1835322551", -- Pirate King (Orchestra)
	Jardins = "rbxassetid://1840267767", -- The Eternal Forest
	Caldeira = "rbxassetid://1843728105", -- Heavy Drone 13
	Folhas = "rbxassetid://119934484562593", -- Koto Chill A
	Mar = "rbxassetid://1836393811", -- Shimmering Waters
} :: { [string]: string }
AudioConfig.Boss = { Calm = "rbxassetid://9046674561", Rage = "rbxassetid://9046414224", RageAt = 0.5 } -- Taiko Thunderstorm / Zengeance: troca com metade da vida
AudioConfig.Fight = { Id = "rbxassetid://1839525927", After = 3, Hold = 7, Boost = 1.1 } -- Sword Fight: entra depois de 3 s de luta e sai 7 s depois do último golpe
AudioConfig.MusicVolume = { Alta = 0.4, Baixa = 0.16, Muda = 0 }
AudioConfig.BossBoost = 1.35
AudioConfig.Fade = 2.5 -- segundos de uma música para a outra

return AudioConfig
