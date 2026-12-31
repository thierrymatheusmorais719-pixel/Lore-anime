--!strict
-- AudioConfig (ModuleScript) — ReplicatedStorage > Modules > AudioConfig
-- Todos os sons e músicas do jogo. Os IDs foram conferidos no catálogo do Roblox: são da própria Roblox (criador 1) ou da APM Music
-- (APMOfficial, músicas que o Roblox libera para qualquer jogo). Para trocar, ponha "rbxassetid://SEU_ID".
-- Cada som é feito de CAMADAS: conjuração (Efeitos), impacto (Efeitos) e grave com eco (Graves).

local AudioConfig = {}

export type Layer = { Id: string, Volume: number, Pitch: number, Delay: number?, Bus: string?, Length: number?, From: number?, Alt: { string }? }

local SLASH, LUNGE, PING = "rbxasset://sounds/swordslash.wav", "rbxasset://sounds/swordlunge.wav", "rbxasset://sounds/electronicpingshort.wav"
local WHOOSH, HEAVY, SPELL = "rbxassetid://15674975792", "rbxassetid://107073250463751", "rbxassetid://108306323478967" -- Roblox_UI_Whoosh_03, Whoosh Heavy Low, Whoosh Magic Spell
local BOOM, DEEP, HIT = "rbxassetid://1837830263", "rbxassetid://1837830248", "rbxassetid://9043338036" -- Deep Boom 12, Deep Boom 09, Big Impact Hit 11
local GLASS, ZAP = "rbxassetid://12222005", "rbxassetid://12222019" -- glassbreak, HalloweenLightning
local ROAR, METAL, SHIMMER = "rbxassetid://9120031442", "rbxassetid://1837829231", "rbxassetid://1841209502" -- Lion Roar Growl, Metal Hit 13, Beautiful Shimmer

-- PACK DE SFX DO DONO DO JOGO: os sons dele que são das bibliotecas liberadas para qualquer jogo (ProSoundEffects, APMOfficial e Roblox), conferidos um a um
local function id(n: string): string
	return "rbxassetid://" .. n
end
local BEEFY, BEEFY2, BOXE, SOCO_AR = id("9117969687"), id("9117969717"), id("9113565281"), id("9120728815") -- Punch Kit Beefy Hit 2 e 3, Boxing Hits 1, Whoosh Heavy Punches 1
local ZUNIDO, SALTO, TACO = id("9120742716"), id("9114890978"), id("9113305311") -- Whoosh Thick Quick, Jump Swish 1, Baseball Bat Swing 3
local TROVAO, TROVAO2, RAJADA = id("9125401975"), id("9125402735"), id("9120705982") -- Boom Impact Deep Distant (dois), Whoosh Explosion 1
local ESTRONDO, DESABA = id("1841354531"), id("9125486602") -- Deep Gaia Extra Oomph Rolling Impact, Destroy Building Long Bursts Of Destruction
local EXPLODE, GRAVE, FEIXE = id("1840977366"), id("9045206449"), id("1841310110") -- Explosive Hit 5, Rocket Punch Bass Drop, Fierce Energy Blast 1
local SINO, CLANGOR, MARRETA, BATIDA = id("1837829449"), id("9125819216"), id("9116908179"), id("9116546968") -- Metallic Ring Hit 01, Metal Clangs, Metal Whomps, Metal Crash 8
local GELO, FAISCA, CARGA_RAIO = id("9114857307"), id("9116278972"), id("9125980459") -- Ice Chunk Drop, Quick Electrical Bursts 45, Electric Charge Up
local SOPRO, SOPRO2, SOPRO3, JATO, JATO2 = id("9116406151"), id("9125639499"), id("9116406375"), id("9120009740"), id("9120009225") -- Magic Poofs (três), Thruster Blast 14 e 5
local SINTE, VENTOSA = id("9119783432"), id("9119668788") -- Synth Blast 3202, Suction Pop 1
local BOLHAS = { id("9113263454"), id("9113263444"), id("9113263649"), id("9113263647") } -- Balloon Pop 1 a 4
local TOQUE_UI, ESCOLHE_UI, PASSA_UI = id("10066936758"), id("10128760939"), id("10128766965") -- RBLX UI Hover 02, Select 01, Swipe

local function layer(id: string, volume: number, pitch: number, delay: number?, bus: string?, length: number?): Layer
	return { Id = id, Volume = volume, Pitch = pitch, Delay = delay, Bus = bus, Length = length }
end
-- `from` pula o silêncio do começo do arquivo; `alt` são outros arquivos para sortear, e o golpe não soar sempre igual
local function pack(file: string, volume: number, pitch: number, delay: number?, bus: string?, length: number?, from: number?, alt: { string }?): Layer
	return { Id = file, Volume = volume, Pitch = pitch, Delay = delay, Bus = bus, Length = length, From = from, Alt = alt }
end

AudioConfig.Sounds = {
	-- golpes: o braço cortando o ar, o acerto leve e o acerto pesado (ImpactFx)
	CorteAr = { pack(ZUNIDO, 0.6, 1.1, 0, nil, 0.34, nil, { TACO, SALTO }) },
	Toque = { pack(BOXE, 1, 1.1, 0, nil, 0.4, nil, { BEEFY }), layer(DEEP, 0.26, 1.23, 0.018, "Graves", 0.42) },
	Peso = { pack(BEEFY2, 0.75, 0.9, 0, nil, 0.7, nil, { BEEFY }), layer(DEEP, 0.6, 0.94, 0.018, "Graves", 0.85) },
	Hit = { pack(BEEFY, 0.6, 1.1, 0, nil, 0.45, nil, { BOXE, BEEFY2 }), pack(ZUNIDO, 0.25, 1.4, 0, nil, 0.25) },
	Crit = { pack(BEEFY2, 0.9, 0.82, 0, nil, 0.8), pack(CLANGOR, 0.22, 1.5, 0, nil, 0.4), pack(TROVAO, 0.5, 1.25, 0.01, "Graves", 0.9) },
	Skill = { pack(SOCO_AR, 0.9, 0.9, 0, nil, 0.6, 0.05), pack(RAJADA, 0.4, 1.15, 0.04, nil, 0.9) },
	Ultimate = { pack(RAJADA, 0.75, 0.8), pack(GRAVE, 0.7, 0.9, 0.2, "Graves", 2.6, 0.28), pack(EXPLODE, 0.6, 1, 0.25, nil, 3, 0.27) },
	Awaken = { pack(SINTE, 0.7, 0.75, 0, nil, 2.2, 0.2), pack(TROVAO2, 0.9, 0.85, 0.12, "Graves", 2.6), pack(RAJADA, 0.5, 0.9, 0.1) },
	Train = { layer(PING, 1, 1) },
	Spin = { layer(PING, 1, 1), layer(SHIMMER, 0.3, 1.2) },
	Rebirth = { layer(PING, 1, 1), layer(SHIMMER, 0.7, 0.9), layer(DEEP, 0.6, 1, 0, "Graves") },
	LevelUp = { layer(SHIMMER, 0.9, 1.15) },
	Dash = { pack(SALTO, 0.8, 1, 0, nil, 0.6, nil, { ZUNIDO }) },
	Jump = { pack(SALTO, 0.5, 1.35, 0, nil, 0.45) },
	Parry = { pack(SINO, 0.55, 1.35, 0, nil, 1.5), pack(CLANGOR, 0.3, 1.4, 0, nil, 0.4) },
	Block = { pack(MARRETA, 0.45, 1.3, 0, nil, 0.4), pack(BOXE, 0.5, 0.8, 0, nil, 0.4) },
	Break = { layer(GLASS, 0.8, 0.8), pack(BATIDA, 0.45, 0.95, 0, nil, 1.4, 0.15), pack(TROVAO, 0.5, 1.1, 0, "Graves", 1.4) },
	Impact = { pack(RAJADA, 0.6, 1.05, 0, nil, 1.3), pack(TROVAO, 0.5, 1.15, 0, "Graves", 2) }, -- golpe de poder acertando
	Blast = { pack(EXPLODE, 0.9, 0.9, 0, nil, 4, 0.27), pack(TROVAO2, 0.9, 0.8, 0, "Graves", 2.9), pack(RAJADA, 0.5, 0.75) }, -- explosão grande
	-- a Bijudama estourando: estalo, soco grave, o estrondo que rola pelo chão e as coisas desabando por uns 4 segundos (bibliotecas liberadas: APMOfficial e ProSoundEffects)
	BijudamaExplode = { pack(EXPLODE, 1, 0.8, 0, nil, 4, 0.27), pack(TROVAO2, 1, 0.7, 0, "Graves", 4), pack(ESTRONDO, 1, 0.9, 0.05, "Graves", 7), pack(GRAVE, 0.9, 0.7, 0.45, "Graves", 3, 0.28), pack(DESABA, 0.55, 0.8, 0.6, nil, 3.6) },
	-- os golpes da forma de quatro caudas: pedra arrancada ou se partindo, pancada pesada, garra e broca
	FeraPedra = { pack(DESABA, 0.75, 1.15, 0, nil, 2.2), pack(MARRETA, 0.4, 0.6, 0, nil, 0.8) },
	FeraBate = { pack(BEEFY2, 0.8, 0.7, 0, nil, 0.8), pack(BATIDA, 0.3, 0.7, 0, nil, 1, 0.15), pack(TROVAO, 0.9, 0.95, 0, "Graves", 2.2, nil, { TROVAO2 }) },
	FeraGarra = { pack(ZUNIDO, 0.7, 0.9, 0, nil, 0.4, nil, { TACO }), pack(BOXE, 0.7, 0.95, 0.03, nil, 0.4, nil, { BEEFY }) },
	FeraBroca = { pack(RAJADA, 0.7, 1.25, 0, nil, 1.2), pack(ZUNIDO, 0.5, 0.6, 0.2, nil, 0.9) },
	Slam = { pack(MARRETA, 0.7, 0.7, 0, nil, 1.2), pack(TROVAO, 0.9, 0.85, 0, "Graves", 2.6, nil, { TROVAO2 }) },
	Roar = { layer(ROAR, 1, 0.9), layer(DEEP, 0.7, 0.7, 0.1, "Graves") },
	RugidoRaposa = { layer(ROAR, 1, 0.52), layer(ROAR, 0.7, 0.74, 0.06), layer(DEEP, 0.9, 0.55, 0, "Graves"), pack(ESTRONDO, 0.45, 0.8, 0.1, "Graves", 3) }, -- a Kurama: o rugido bem grave, em duas vozes, e o chão vibrando
	-- sinais de mão: um "tsu" seco por troca; no último as palmas se fecham com peso
	SinalMao = { layer(WHOOSH, 0.9, 2.5, 0, nil, 0.1), layer(SLASH, 0.3, 2.1, 0, nil, 0.08) },
	SinalFim = { layer(WHOOSH, 0.9, 1.9, 0, nil, 0.16), layer(HIT, 0.55, 1.5, 0, nil, 0.3), layer(DEEP, 0.6, 1, 0.02, "Graves", 0.9) },
	-- os olhos despertando: o puxão, o corte e o metal vibrando no agudo
	OlhoAtiva = { layer(SPELL, 0.35, 1.7, 0, nil, 0.5), layer(METAL, 0.85, 2.1, 0.16, nil, 2.2), layer(SHIMMER, 0.35, 1.7, 0.18, nil, 2), layer(DEEP, 0.7, 1.1, 0.16, "Graves", 1.2) },
	-- conjuração de cada elemento
	Fogo = { pack(JATO2, 0.75, 0.9, 0, nil, 1.6, 0.18, { JATO }), pack(SOPRO3, 0.6, 0.8, 0, nil, 0.9) },
	Gelo = { pack(GELO, 1.2, 1.1, 0, nil, 1.4, 0.2), layer(GLASS, 0.35, 1.3), layer(SHIMMER, 0.25, 1.4, 0, nil, 1.4) },
	Raio = { pack(FAISCA, 1, 1, 0, nil, 0.6), layer(ZAP, 0.55, 1.5, 0, nil, 1.2), pack(CARGA_RAIO, 0.7, 1.3, 0.03, nil, 0.8, 0.12) },
	-- o canto agudo dos raios na mão: estalos elétricos e pios curtos, bem rápidos e agudos. Tocado muitas vezes por segundo, vira um bando de pássaros
	RaioPassaro = { pack(FAISCA, 0.55, 2.3, 0, nil, 0.09), layer(PING, 0.32, 3.4, 0, nil, 0.05), layer(PING, 0.24, 4.6, 0.035, nil, 0.04) },
	Besta = { layer(ROAR, 0.6, 1.25, 0, nil, 2.2), layer(HEAVY, 0.5, 1.1) },
	Energia = { pack(FEIXE, 0.45, 1.1, 0, nil, 1.6), pack(SINTE, 0.4, 1.2, 0, nil, 1.2, 0.2) },
	Sombra = { pack(SOPRO3, 1.1, 0.55, 0, nil, 1.6), pack(SINTE, 0.5, 0.5, 0, nil, 2, 0.2), layer(DEEP, 0.7, 0.75, 0.04, "Graves", 1.6) },
	Vento = { pack(SOPRO, 1.2, 0.9, 0, nil, 0.9, nil, { SOPRO2 }), pack(SALTO, 0.7, 0.75, 0.03, nil, 0.8) },
	Lamina = { pack(TACO, 1.1, 1.35, 0, nil, 0.35), pack(SINO, 0.14, 1.9, 0.02, nil, 0.5), layer(SLASH, 0.35, 1.2) }, -- a espada cortando o ar
	-- chão de borracha do Gear 5: a ventosa soltando, a bolha e o ar empurrado
	Borracha = { pack(VENTOSA, 0.9, 0.55, 0, nil, 0.9), pack(BOLHAS[1], 0.4, 0.5, 0.02, nil, 0.7, nil, BOLHAS), pack(TROVAO, 0.35, 1.3, 0, "Graves", 0.9) },
	Mola = { pack(VENTOSA, 0.7, 0.85, 0, nil, 0.6), pack(SALTO, 0.5, 0.8, 0.03, nil, 0.8) },
	-- botões
	BotaoPassa = { pack(TOQUE_UI, 1.6, 1) },
	BotaoClica = { pack(ESCOLHE_UI, 1.6, 1) },
	BotaoTroca = { pack(PASSA_UI, 1.6, 1) },
	Chute = { pack(SOCO_AR, 0.9, 1, 0, nil, 0.5, 0.05), pack(BEEFY2, 0.55, 0.95, 0.05, nil, 0.6), layer(DEEP, 0.5, 1, 0.06, "Graves", 1) },
	-- Regente do Crepúsculo: metal grave, areia de ampulheta e o golpe de um relógio de torre
	RegenteCarga = { layer(SPELL, 0.5, 0.6), layer(DEEP, 0.8, 0.6, 0.1, "Graves"), layer(SHIMMER, 0.25, 0.7, 0.3) },
	RegenteOnda = { layer(BOOM, 1, 0.75, 0, "Graves"), layer(METAL, 0.5, 0.5, 0.02, nil, 2.6), layer(LUNGE, 0.6, 0.8) },
	RegentePortal = { layer(WHOOSH, 0.7, 0.6), layer(DEEP, 0.6, 1.1, 0.05, "Graves", 1.6) },
	RegenteEclipse = { layer(METAL, 0.7, 0.42, 0, nil, 4), layer(DEEP, 1, 0.55, 0.05, "Graves"), layer(SPELL, 0.35, 0.5, 0.2) },
	RegenteLamina = { layer(METAL, 0.9, 1.05, 0, nil, 2.2), layer(SLASH, 0.6, 0.8), layer(HIT, 0.6, 0.9, 0.02, "Graves", 1.2) },
	RegenteCorte = { layer(SLASH, 0.8, 0.82), layer(WHOOSH, 0.5, 0.8, 0, nil, 0.5) },
	RegenteHora = { layer(METAL, 0.6, 0.62, 0, nil, 1.8), layer(DEEP, 0.5, 0.9, 0.01, "Graves", 1) },
} :: { [string]: { Layer } }

-- SONS CONTÍNUOS (Audio.loop): tocam presos numa peça, em volta, até serem parados. Chidori = som público da loja do Roblox
-- (enviado por outro usuário em 2020; o nome e o acesso público foram conferidos, o som em si precisa ser ouvido no Studio). Para trocar, mude o número aqui
AudioConfig.Loops = { Desliza = "rbxassetid://85997295536139", -- o do arquivo de movimento V2 do dono do jogo
	 Chidori = "rbxassetid://4669616835",
	Rasengan = "rbxassetid://92653885435236", -- "looped pefect rasengan", 5 s (enviado por dominikaras11): a esfera girando na mão
} :: { [string]: string }

-- UM SOM PARA CADA JUTSU DO SASUKE (e os dos olhos do Madara): sons públicos da loja do Roblox, enviados por outros usuários (o nome de cada um está ao lado). O número, o
-- nome e o acesso público foram conferidos; o som em si precisa ser ouvido no Studio. Para trocar um, mude só o Id.
-- Reserva = o som de AudioConfig.Sounds que toca se o arquivo não carregar. Chave = o Id do golpe, ou o nome do momento
export type Jutsu = { Id: string, Volume: number, Reserva: string, Pitch: number? }
AudioConfig.Jutsus = {
	-- MOVIMENTO V2: os sons que vêm no arquivo do dono do jogo
	V2Passo = { Id = id("89531866807365"), Volume = 0.6, Reserva = "Vento" }, -- o passo na grama
	V2Rola = { Id = id("95346889229417"), Volume = 0.7, Reserva = "Vento" }, -- Roll
	V2Passa1 = { Id = id("9120979794"), Volume = 0.7, Reserva = "Vento" }, -- Wrist Grab 36
	V2Passa2 = { Id = id("9120977823"), Volume = 0.7, Reserva = "Vento" }, -- Wrist Grab 6
	V2Beira = { Id = id("86496148560420"), Volume = 0.7, Reserva = "Vento" }, -- a subida normal e a longa
	V2BeiraRapida = { Id = id("136224586361044"), Volume = 0.7, Reserva = "Vento" }, -- Clothes Movement
	V2Parede = { Id = id("88723299056484"), Volume = 0.8, Reserva = "Jump" }, -- hero wall jump
	V2Longo = { Id = id("93462440374228"), Volume = 0.8, Reserva = "Jump" }, -- Wolverine Leap
	SantuarioDominio = { Id = id("8181034930"), Volume = 0.9, Reserva = "Awaken" }, -- o som que vem no arquivo dos quadros do domínio do dono
	-- SABER: os 13 sons dos arquivos day1 a day4 são privados (só tocam na conta de quem os enviou); estes são públicos e parecidos
	-- AIZEN: o arquivo dele veio sem som; estes são públicos
	TanjiroRespira = { Id = id("9114554949"), Volume = 0.8, Reserva = "Vento" }, -- Gasp Deep Inhale And Exhale 4
	TanjiroMarca = { Id = id("103911273184692"), Volume = 0.9, Reserva = "Fogo" }, -- fire_ignite_1
	TanjiroCorte = { Id = id("138329677886038"), Volume = 1, Reserva = "Lamina" }, -- Fire Slash 1
	TanjiroFogo = { Id = id("108425632427225"), Volume = 0.9, Reserva = "Fogo" }, -- Flame vent
	AizenPasso = { Id = id("72563828308412"), Volume = 0.8, Reserva = "Vento" }, -- flash step
	AizenCorte = { Id = id("140180249061198"), Volume = 0.9, Reserva = "Lamina" }, -- Katana Slash Wind 2
	AizenVidro = { Id = id("91948861735135"), Volume = 0.8, Reserva = "Impact" }, -- Glass Shatter
	AizenLuz = { Id = id("118305780403320"), Volume = 0.8, Reserva = "Energia" }, -- light/aether magic charge
	AizenTrovao = { Id = id("138040739274537"), Volume = 0.9, Reserva = "Raio" }, -- Thunder Spell
	AizenEscuro = { Id = id("123008868498692"), Volume = 0.9, Reserva = "Energia" }, -- Dark Magic Opening Sci-fi SFX
	AizenLancas = { Id = id("5696565116"), Volume = 0.8, Reserva = "Impact" }, -- Dark magic hit
	AizenEsmaga = { Id = id("80984191739263"), Volume = 0.9, Reserva = "Blast" }, -- Dark Magic Energy Explosion Sci-fi SFX
	AizenEscudo = { Id = id("135542215299934"), Volume = 0.8, Reserva = "Energia" }, -- Magic shield noise
	AizenSobe = { Id = id("108916200405932"), Volume = 0.8, Reserva = "Energia" }, -- DivineConcentration
	AizenEstrelas = { Id = id("111102990253594"), Volume = 0.8, Reserva = "Energia" }, -- holy
	-- GUTS: os arquivos dele vieram sem som; estes são públicos
	GutsGiro = { Id = id("101266427032050"), Volume = 0.9, Reserva = "Lamina" }, -- Heavy Sword Swing
	GutsCorte = { Id = id("125914564702009"), Volume = 1, Reserva = "Lamina" }, -- Heavy Sword Swing 2
	GutsSalto = { Id = id("134226529265025"), Volume = 0.9, Reserva = "Vento" }, -- Berserker Dash
	GutsPancada = { Id = id("129405412975757"), Volume = 1, Reserva = "Slam" }, -- Mace_smash_ground3
	GutsCanhao = { Id = id("72411732778781"), Volume = 0.9, Reserva = "Blast" }, -- Cannon Fire Shot Sound Effect
	GutsElmo = { Id = id("9116547480"), Volume = 0.8, Reserva = "Impact" }, -- Metal Crash 5 (ProSoundEffects)
	GutsFuria = { Id = id("75709943545394"), Volume = 0.8, Reserva = "Awaken" }, -- Roar_Aggressive_2
	SaberCarga = { Id = id("112278050441304"), Volume = 0.8, Reserva = "Energia" }, -- 1.25s startup charge sfx
	SaberCorte = { Id = id("110594287267319"), Volume = 0.9, Reserva = "Lamina" }, -- sword shing slash sfx impact
	SaberMachados = { Id = id("135147718048141"), Volume = 0.8, Reserva = "Energia" }, -- Magic Holy Light Spell
	SaberRaio = { Id = id("109264260607772"), Volume = 0.9, Reserva = "Raio" }, -- [SFX] Lightning Dash
	SaberGiro = { Id = id("114660109509666"), Volume = 0.9, Reserva = "Lamina" }, -- sword spinning sfx
	SaberChama = { Id = id("131894181879479"), Volume = 0.8, Reserva = "Fogo" }, -- 1.5 second startup flame charge
	SaberChamaFim = { Id = id("105162879278263"), Volume = 0.9, Reserva = "Fogo" }, -- flame burst
	SaberEstocada = { Id = id("105008832925620"), Volume = 0.9, Reserva = "Impact" }, -- stomp ground windup charge swing
	SaberMergulho = { Id = id("123469386106339"), Volume = 0.9, Reserva = "Vento" }, -- Wind Spinning SFX
	SaberPouso = { Id = id("93718042545578"), Volume = 0.8, Reserva = "Slam" }, -- [SFX] Ground Smash 4
	SaberVoto = { Id = id("125077530928044"), Volume = 0.8, Reserva = "Energia" }, -- Holy light spell
	SaberVotoFim = { Id = id("75300135616235"), Volume = 0.7, Reserva = "Awaken" }, -- [SFX] Magic Explosion 2
	IchigoGetsuga = { Id = id("77859653502415"), Volume = 0.9, Reserva = "Lamina" }, -- público: "Getsuga Tenshou TYBW", 5 s. Só toca enquanto o do dono (AudioConfig.Dono) não estiver no lugar
	IchigoScream = { Id = id("17496290473"), Volume = 0.9, Reserva = "Sombra" }, -- público: "Ichigo scream", 5 s. Só toca enquanto o do dono (AudioConfig.Dono) não estiver no lugar
	IchigoCero = { Id = id("77217250852830"), Volume = 0.9, Reserva = "Energia" }, -- público: "Ichigo New Move Cero", 9 s. Só toca enquanto o do dono (AudioConfig.Dono) não estiver no lugar
	Esquiva = { Id = id("79833203443837"), Volume = 0.5, Reserva = "Dash" }, -- o som do dash do arquivo do dono: "speed woosh compressed cloth sfx dash"
	ChidoriGolpe = { Id = id("138216093081324"), Volume = 0.9, Reserva = "Raio" }, -- sasuke_chidori (correndo, toca Loops.Chidori)
	ArcoVoltaicoBaseX = { Id = id("111332839433993"), Volume = 0.9, Reserva = "Fogo" }, -- Sasuke fire style fireball jutsu
	ArcoVoltaicoBaseC = { Id = id("94259165893602"), Volume = 0.9, Reserva = "Raio" }, -- Sasuke chidori stream
	ArcoVoltaicoBaseV = { Id = id("113517313195760"), Volume = 0.9, Reserva = "Dash" }, -- Body flicker
	RetornoCorte = { Id = id("96489352506304"), Volume = 0.9, Reserva = "Raio" }, -- electric_sword_cross
	ArcoVoltaicoAltaZ = { Id = id("122951307323043"), Volume = 0.9, Reserva = "Raio" }, -- Chidori Katana
	ArcoVoltaicoAltaX = { Id = id("1031156241"), Volume = 0.9, Reserva = "Sombra" }, -- Sasuke Uchiha Amaterasu Sound Effect
	SusanooCorte = { Id = id("116399458944102"), Volume = 0.9, Reserva = "Lamina" }, -- SusanooSword1
	ArcoVoltaicoAltaF = { Id = id("78769257422007"), Volume = 0.8, Reserva = "Raio" }, -- SFX_Energy_Blade_Lightning_AirStrike
	KirinDesce = { Id = id("97198084769958"), Volume = 1, Reserva = "Roar" }, -- sasuke kirin
	KirinQueda = { Id = id("118195482769396"), Volume = 1, Reserva = "Raio" }, -- Thunder Strike sound effect
	Sharingan = { Id = id("96944413352190"), Volume = 1, Reserva = "OlhoAtiva" }, -- sharingan_sound_only
	Mangekyou = { Id = id("107532106537669"), Volume = 1, Reserva = "OlhoAtiva" }, -- Sasuke Mangekyou Sharingan Sound Effect
	MangekyouMadara = { Id = id("117219286832043"), Volume = 1, Reserva = "OlhoAtiva" }, -- Mangekyou Sharingan Activation - (Sound Effect)
	Rinnegan = { Id = id("88063845700041"), Volume = 0.8, Reserva = "OlhoAtiva" }, -- Rinnegan Activation
	SusanooImperfeito = { Id = id("136471288492524"), Volume = 1, Reserva = "Awaken" }, -- Naruto - Susanoo 1
	SusanooPerfeito = { Id = id("106566975780710"), Volume = 1, Reserva = "Ultimate" }, -- Uchiha Sasuke Susanoo
	SusanooEspadas = { Id = id("139184198755432"), Volume = 1, Reserva = "Lamina" }, -- Susanoo9
	-- NARUTO: nomes sem indicação de voz; confira ouvindo no Studio
	RasenganGolpe = { Id = id("123663354394349"), Volume = 1, Reserva = "Impact" }, -- Rasengan Sound Effect
	VendavalAltaZ = { Id = id("123439840664538"), Volume = 0.9, Reserva = "Vento" }, -- rasengan sound
	VendavalBaseC = { Id = id("111618118109225"), Volume = 0.9, Reserva = "Vento" }, -- RasenShuriken Casting
	VendavalSenninC = { Id = id("111618118109225"), Volume = 1, Reserva = "Vento" },
	VendavalRikudouV = { Id = id("100282243671099"), Volume = 1, Reserva = "Vento" }, -- Naruto Tailed beast Rasenshuriken SFX
	VendavalBaseX = { Id = id("138194498356995"), Volume = 0.9, Reserva = "Dash" }, -- naruto-shadow-clone-jutsu-free-sound-effect
	VendavalBaseV = { Id = id("138194498356995"), Volume = 1, Reserva = "Dash" },
	BijudamaAnime = { Id = id("140022818065319"), Volume = 1, Reserva = "Blast" }, -- Anime Explosion: toca por cima do BijudamaExplode
} :: { [string]: Jutsu }

-- OS ÁUDIOS DO DONO DO JOGO para os golpes do Ichigo. Cada um é um objeto Sound em ReplicatedStorage > SonsDoIchigo; basta colar no SoundId dele o número do MP3
-- importado na conta que publica o jogo (o Roblox não toca áudio privado de outra conta: os números que vinham no arquivo dos golpes são privados do autor).
-- Com número, toca este, no volume do Sound e sem mudar o tom; vazio ou bloqueado, toca o de Jutsus
AudioConfig.Dono = { IchigoGetsuga = "getsugatensho", IchigoScream = "ichigoscreamNX", IchigoCero = "ichigocero",
	-- a voz do Shinra na cena do Banshoman: Sound VozTransformacao em ReplicatedStorage > SonsDoShinra. Vazio = cena sem voz, com a boca mexendo do mesmo jeito
	ShinraBanshoVoz = "VozTransformacao" } :: { [string]: string }

-- A MÚSICA DA EXPANSÃO DE DOMÍNIO do Sukuna (Audio.song): toca do momento em que a cúpula fecha até ela quebrar, no lugar da música do lugar.
-- Id = a que o dono do jogo escolheu ("Fukuma Mizushi", de Yoshimasa Terui). Ela não está na loja do Roblox: quem publica o jogo precisa enviar o áudio na própria conta e colar
-- o número aqui, entre as aspas. Reserva = enquanto o Id está vazio ou não carrega: "Malevolent Shrine", de Crocodairu, música pública da loja (número, nome e acesso conferidos)
-- Arquivo = só no Roblox Studio e com o Id vazio: o MP3 do dono, copiado para a pasta content/sounds do Studio no computador dele. No jogo publicado não existe: lá só vale o Id
AudioConfig.Dominio = { Id = "", Arquivo = "rbxasset://sounds/cf84487ad2e22c2af1bdcd0a8a574e0a.mp3", Reserva = "rbxassetid://87832758720863", Volume = 0.7 }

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
	BijudamaExplode = "", -- sons/BijudamaExplode.mp3: a explosão de anime feita para este jogo
	Rasengan = "", -- sons/Rasengan.mp3: a esfera girando na mão, sem voz, emenda sozinha
	RasenganGolpe = "", -- sons/RasenganGolpe.mp3
	Blast = "",
	-- elementos e força
	Fogo = "",
	Gelo = "",
	Raio = "",
	RaioPassaro = "", -- sons/RaioPassaro.ogg: o canto de verdade, feito para este jogo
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
	Toca = "rbxassetid://119934484562593", -- Koto Chill A
	Wano = "rbxassetid://1846310773", -- Minimal Koto
	Mar = "rbxassetid://1836393811", -- Shimmering Waters
} :: { [string]: string }
AudioConfig.Boss = { Calm = "rbxassetid://9046674561", Rage = "rbxassetid://9046414224", RageAt = 0.5 } -- Taiko Thunderstorm / Zengeance: troca com metade da vida
AudioConfig.Fight = { Id = "rbxassetid://1839525927", After = 3, Hold = 7, Boost = 1.1 } -- Sword Fight: entra depois de 3 s de luta e sai 7 s depois do último golpe
AudioConfig.MusicVolume = { Alta = 0.4, Baixa = 0.16, Muda = 0 }
AudioConfig.BossBoost = 1.35
AudioConfig.Fade = 2.5 -- segundos de uma música para a outra

return AudioConfig
