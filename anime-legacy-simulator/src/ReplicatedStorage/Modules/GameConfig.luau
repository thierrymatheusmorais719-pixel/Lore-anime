--!strict
-- GameConfig (ModuleScript) — ReplicatedStorage > Modules > GameConfig
-- Tabela central do Anime Legacy Simulator. Servidor e cliente leem daqui.
-- Para adicionar um poder, inimigo ou ilha: acrescente uma entrada na tabela correspondente.
-- O servidor confere a tabela ao iniciar (GameConfig.validate) e avisa no Output se algo estiver errado.

local SeaConfig = require(script.Parent:WaitForChild("SeaConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))

local GameConfig = {}

--------------------------------------------------------------------------------
-- TIPOS
--------------------------------------------------------------------------------
export type Rarity = "Comum" | "Raro" | "Épico" | "Lendário" | "Mítico" | "Secreto"

export type Power = {
	Id: string,
	Name: string,
	Rarity: Rarity,
	Chance: number, -- porcentagem (todas as chances somam 100)
	KiMultiplier: number, -- multiplica o Ki ganho no treino e o dano
	AuraColor: Color3,
	SkillName: string,
	SkillCooldown: number, -- segundos (o servidor aplica)
	SkillDamageMultiplier: number, -- dano da Skill = dano do golpe x este valor
	SkillRadius: number, -- raio da área (studs)
	SkillWindup: number?, -- segundos parado antes de a Skill sair (sem isto sai na hora)
	SecondaryColor: Color3, -- segunda cor dos efeitos (núcleo do raio, faíscas)
	SemGolpes: boolean?, -- lutador que ainda não tem habilidades: só a luta comum
	CorNormal: { Color3 }?, -- { cor, miolo } de quem luta com outra cor antes do Despertar (Ichigo: azul; a Bankai é vermelha)
	UltimateName: string, -- golpe final (tecla R): raio na direção em que o jogador olha
	UltimateCooldown: number, -- segundos
	UltimateDamageMultiplier: number, -- dano = dano do golpe x este valor
	UltimateLength: number, -- alcance do raio (studs)
	UltimateWidth: number, -- largura do raio (studs)
	-- só para poderes especiais (opcionais)
	Weapon: string?, -- arma na mão ("Espada"): muda a luta e os efeitos (módulo Espada)
	Saque: boolean?, -- espada reta na bainha: só vai para a mão enquanto corta (módulo Espada)
	Free: boolean?, -- lutador livre: todo jogador já tem (não entra no sorteio; Chance = 0)
	Style: { string }?, -- jeito de lutar e uma frase, para a tela de escolha
	InfinityRadius: number?, -- Véu Infinito: nada chega mais perto que isso (studs)
	Pull: { Ahead: number, Time: number }?, -- a Skill puxa os inimigos para um ponto à frente
	Projectile: { Charge: number, Speed: number, Hold: boolean? }?, -- o Golpe Final carrega e depois viaja; Hold = quem usa fica parado na carga
	Techniques: { Technique }?, -- golpes extras, cada um com a sua tecla
}

-- Artes da Madaro Utchira (regras em ServerScriptService.ArtesGuerra, desenho em Modules.VfxArtes). O que muda em cada campo:
--   Wall   parede que avança: Radius = metade da largura, Range = até onde vai, Speed = studs por segundo
--   Wave   onda em leque: Radius = alcance, Range = abertura em graus; quem é pego queima por Duration, a cada TickInterval
--   Twin   dois meteoros: Speed = segundos de queda, TickInterval = do primeiro impacto ao segundo
--   Counter   Duration = tempo de guarda; bloqueou, a onda sai com o dano dobrado
--   Shades   Range = quantas sombras, Speed = segundos entre golpes, TickInterval = do bote ao dano
--   Gaze   Range = distância do alvo, Duration = tempo preso, Speed = fração desse tempo que vale para bosses
--   Eye   olhos que ligam e desligam: DamageMultiplier = quanto o dano deste poder cresce
--   Legion, Commander, Siege e Reign: o poder Regente do Crepúsculo; os guerreiros e os números deles ficam em LegiaoConfig
--   Drain   Range = máximo de alvos, a cada TickInterval; tudo que bate em você também vira energia
export type ArtKind = "Guardian" | "Wall" | "Wave" | "Twin" | "Counter" | "Shades" | "Gaze" | "Drain" | "Eclipse" | "Eye" | "Slash" | "Cuts" | "Legion" | "Commander" | "Siege" | "Reign" | "Sage" | "Toad"
-- Golpes do Colosso (só com ele em campo; o clique continua sendo a sequência de cortes). Charge = segundos até bater:
--   Arc      leque: Range = alcance, Width = abertura em graus
--   Round    círculo de raio Width, Range studs à frente
--   Lane     onda reta: Range = comprimento, Width = metade da largura, Speed = studs por segundo
--   Dash     avança Range studs a Speed, acertando quem estiver a Width do caminho, e fecha com um corte
--   Supreme  dois cortes durante a carga (SupremeCuts) e a queda das espadas, em círculo como o Round
export type TitanArt = { Id: string, Name: string, Label: string, Key: Enum.KeyCode, Shape: "Arc" | "Round" | "Lane" | "Dash" | "Supreme", Color: Color3, Cooldown: number, DamageMultiplier: number,
	Range: number, Width: number, Speed: number, Charge: number, Push: number }
GameConfig.SupremeCuts = { 1.65, 2.3 } -- segundos dos dois primeiros cortes do Golpe Supremo (iguais aos do ColossoPoses)
GameConfig.DashFinish = 0.05 -- segundos entre o fim da Investida e o corte
-- um corte da arte "Cuts". At = segundo em que ele sai; Range = alcance; Width = metade da largura da faixa; Arc = em vez da faixa, um leque desta abertura (graus)
export type Cut = { At: number, Range: number, Width: number, Arc: number?, Damage: number, Push: number }
export type Technique = {
	Id: string,
	Name: string,
	Label: string, -- texto curto do botão
	Key: Enum.KeyCode,
	Kind: "Repel" | "Domain" | "Titan" | ArtKind,
	Color: Color3,
	Cooldown: number,
	Cost: number?, -- energia (fôlego) gasta ao usar
	DamageMultiplier: number, -- Repel: na explosão; Domain: em cada pulso
	Radius: number, -- Titan: alcance de cada corte
	Range: number, -- Repel: alcance da esfera
	Speed: number, -- Repel: studs por segundo; Titan: segundos entre um corte e outro
	Charge: number, -- segundos até disparar (Domain: tempo do sinal de mão)
	Shielded: boolean?, -- modos: ninguém o machuca durante o Charge (a cena da transformação)
	Signs: number?, -- Repel com sinais de mão: segundos da sequência, já contados dentro de Fall
	Fall: number?, -- Repel com cena de câmera: segundos do pedido até a batida (sem isto, Charge + distância / Speed)
	Sign: string?, -- Domain: sinal de mão, "Cruzados" ou "Selo" (ver HandSign)
	Push: number, -- Repel e Titan: studs que os inimigos são jogados
	Duration: number, -- Domain e Titan
	Awake: boolean?, -- só pode ser usada no Despertar
	TickInterval: number, -- Domain: segundos entre pulsos de dano; Titan: do começo do corte até ele bater
	Cuts: { Cut }?, -- Cuts: os cortes, em ordem
}

export type Enemy = {
	Id: string,
	Name: string,
	IslandId: string, -- ilha principal (Islands) ou ilha do mar (SeaConfig)
	MaxHealth: number,
	YenReward: number,
	KiReward: number, -- Ki bônus por derrotar
	RecommendedKi: number,
	RespawnTime: number, -- segundos
	IsBoss: boolean,
	WalkSpeed: number,
	Scale: number, -- tamanho do modelo gerado quando não há template
	Beast: string?, -- fera de BeastConfig.Beasts em vez de um avatar
	Reach: number?, -- do centro até a borda do corpo, em studs (sem isto vale 2 x Scale)
	ShareByDamage: boolean?, -- true: cada jogador ganha a parte da recompensa igual à parte do dano que deu
	BodyColor: Color3,
}

-- Skin R15 de um inimigo. Items = ids do catálogo do Roblox (o número do link roblox.com/catalog/<id>).
export type EnemySkin = {
	SkinColor: Color3,
	IdleAnimation: number, -- animações oficiais do Roblox
	WalkAnimation: number,
	LookAnimation: number?, -- de vez em quando, parado: olha em volta do jeito dele
	Greet: number?, -- gesto quando alguém chega perto
	Build: { Height: number, Width: number, Head: number? }?, -- altura e largura do R15 (1 = normal)
	Blade: string?, -- "Dagger" ou "Cutlass": arma na mão e as animações próprias de bandido (BanditPose)
	Items: { [string]: number }, -- Head (cabeça animada), Shirt, Pants, Hair, Hat, FaceAccessory, Front, Back
}

export type Island = {
	Id: string,
	Name: string,
	Order: number,
	RebirthsRequired: number, -- Rebirths mínimos para entrar
	YenCost: number, -- Ienes para desbloquear (uma vez)
	KiMultiplier: number, -- bônus de treino nesta ilha
	Center: Vector3, -- lugar no Mar 1
	Radius: number, -- do centro até o penhasco, em studs
}

export type RarityInfo = {
	Color: Color3,
	Order: number,
}

--------------------------------------------------------------------------------
-- RARIDADES (ordem e cor usadas na UI e nos anúncios)
--------------------------------------------------------------------------------
GameConfig.Rarities = {
	["Comum"] = { Color = Color3.fromRGB(200, 200, 200), Order = 1 },
	["Raro"] = { Color = Color3.fromRGB(70, 150, 255), Order = 2 },
	["Épico"] = { Color = Color3.fromRGB(170, 80, 255), Order = 3 },
	["Lendário"] = { Color = Color3.fromRGB(255, 190, 40), Order = 4 },
	["Mítico"] = { Color = Color3.fromRGB(255, 60, 90), Order = 5 },
	["Secreto"] = { Color = Color3.fromRGB(20, 255, 220), Order = 6 },
} :: { [string]: RarityInfo }

--------------------------------------------------------------------------------
-- PODERES / AURAS (Gacha)
-- As chances precisam somar exatamente 100.
--------------------------------------------------------------------------------
GameConfig.Powers = {
	{
		Id = "AuraIniciante",
		Name = "Aura Iniciante",
		Rarity = "Comum",
		Chance = 45.4,
		KiMultiplier = 1.0,
		AuraColor = Color3.fromRGB(235, 235, 235),
		SkillName = "Explosão de Ki",
		SkillCooldown = 8,
		SkillDamageMultiplier = 3,
		SkillRadius = 12,
		SecondaryColor = Color3.fromRGB(140, 200, 255),
		UltimateName = "Onda Espiritual",
		UltimateCooldown = 30,
		UltimateDamageMultiplier = 8,
		UltimateLength = 40,
		UltimateWidth = 6,
	},
	{
		Id = "ChamaAzul",
		Name = "Chama Azul",
		Rarity = "Raro",
		Chance = 25,
		KiMultiplier = 1.5,
		AuraColor = Color3.fromRGB(60, 140, 255),
		SkillName = "Labareda Azul",
		SkillCooldown = 7,
		SkillDamageMultiplier = 4,
		SkillRadius = 14,
		SecondaryColor = Color3.fromRGB(200, 240, 255),
		UltimateName = "Inferno Cerúleo",
		UltimateCooldown = 28,
		UltimateDamageMultiplier = 10,
		UltimateLength = 48,
		UltimateWidth = 7,
	},
	{
		Id = "RelampagoRoxo",
		Name = "Relâmpago Roxo",
		Rarity = "Épico",
		Chance = 10,
		KiMultiplier = 2.5,
		AuraColor = Color3.fromRGB(160, 70, 255),
		SkillName = "Trovão Violeta",
		SkillCooldown = 6,
		SkillDamageMultiplier = 5.5,
		SkillRadius = 16,
		SecondaryColor = Color3.fromRGB(255, 230, 120),
		UltimateName = "Lança do Trovão",
		UltimateCooldown = 26,
		UltimateDamageMultiplier = 13,
		UltimateLength = 56,
		UltimateWidth = 8,
	},
	{
		Id = "InstintoSuperior",
		Name = "Instinto Superior",
		Rarity = "Lendário",
		Chance = 4,
		KiMultiplier = 4.0,
		AuraColor = Color3.fromRGB(200, 230, 255),
		SkillName = "Golpe Instintivo",
		SkillCooldown = 5,
		SkillDamageMultiplier = 7,
		SkillRadius = 18,
		SecondaryColor = Color3.fromRGB(150, 160, 255),
		UltimateName = "Corte Prateado",
		UltimateCooldown = 24,
		UltimateDamageMultiplier = 16,
		UltimateLength = 64,
		UltimateWidth = 9,
	},
	{
		Id = "EnergiaDestruidora",
		Name = "Energia Destruidora",
		Rarity = "Mítico",
		Chance = 1,
		KiMultiplier = 7.0,
		AuraColor = Color3.fromRGB(255, 50, 80),
		SkillName = "Aniquilação",
		SkillCooldown = 5,
		SkillDamageMultiplier = 10,
		SkillRadius = 22,
		SecondaryColor = Color3.fromRGB(255, 200, 60),
		UltimateName = "Ruptura Carmesim",
		UltimateCooldown = 22,
		UltimateDamageMultiplier = 22,
		UltimateLength = 76,
		UltimateWidth = 11,
	},
	{
		Id = "VazioCeleste",
		Name = "Vazio Celeste",
		Rarity = "Secreto",
		Chance = 0.5,
		KiMultiplier = 12.0,
		AuraColor = Color3.fromRGB(20, 255, 220),
		SkillName = "Colapso Estelar",
		SkillCooldown = 4,
		SkillDamageMultiplier = 14,
		SkillRadius = 26,
		SecondaryColor = Color3.fromRGB(255, 80, 230),
		UltimateName = "Horizonte de Eventos",
		UltimateCooldown = 20,
		UltimateDamageMultiplier = 30,
		UltimateLength = 90,
		UltimateWidth = 13,
	},
	{
		Id = "InfinitoCeleste",
		Name = "Infinito Celeste",
		Rarity = "Secreto",
		Chance = 0.2,
		KiMultiplier = 15.0,
		AuraColor = Color3.fromRGB(70, 170, 255),
		SkillName = "Azul",
		SkillCooldown = 5,
		SkillDamageMultiplier = 14,
		SkillRadius = 28,
		SecondaryColor = Color3.fromRGB(170, 80, 255),
		UltimateName = "Vazio Roxo", -- visual em VfxVazio
		UltimateCooldown = 22,
		UltimateDamageMultiplier = 40,
		UltimateLength = 95,
		UltimateWidth = 13,
		InfinityRadius = 8,
		Pull = { Ahead = 15, Time = 0.8 },
		Projectile = { Charge = 2.8, Speed = 80, Hold = true },
		Techniques = {
			{ Id = "Repulsao", Name = "Vermelho", Label = "Vermelho", Key = Enum.KeyCode.X, Kind = "Repel", Color = Color3.fromRGB(230, 45, 60), Cooldown = 7,
				DamageMultiplier = 18, Radius = 15, Range = 55, Speed = 110, Charge = 0.4, Push = 24, Duration = 0, TickInterval = 0 },
			{ Id = "Dominio", Name = "Expansão de Domínio: Vazio Infindo", Label = "Domínio", Key = Enum.KeyCode.G, Kind = "Domain", Color = Color3.fromRGB(110, 50, 200), Cooldown = 60,
				DamageMultiplier = 2.6, Radius = 46, Range = 0, Speed = 0, Charge = 1.25, Sign = "Cruzados", Push = 0, Duration = 16, TickInterval = 0.5 }, -- dura o dobro com pulsos mais fracos: o dano total quase não muda
		} :: { Technique },
	},
	{
		Id = "CeifaLunar",
		Name = "Rei das Maldições",
		Rarity = "Secreto",
		Chance = 0.2,
		KiMultiplier = 16.0,
		AuraColor = Color3.fromRGB(215, 14, 30),
		SkillName = "Desmantelar",
		SkillCooldown = 4,
		SkillDamageMultiplier = 15,
		SkillRadius = 24,
		SecondaryColor = Color3.fromRGB(255, 120, 90),
		UltimateName = "Corte",
		UltimateCooldown = 22,
		UltimateDamageMultiplier = 42,
		UltimateLength = 100,
		UltimateWidth = 12,
		Projectile = { Charge = 0.9, Speed = 130 },
		Techniques = {
			{ Id = "Lanterna", Name = "Fuga", Label = "Fuga", Key = Enum.KeyCode.X, Kind = "Repel", Color = Color3.fromRGB(225, 120, 30), Cooldown = 8,
				DamageMultiplier = 20, Radius = 17, Range = 50, Speed = 60, Charge = 0.35, Push = 12, Duration = 0, TickInterval = 0 },
			{ Id = "Colheita", Name = "Expansão de Domínio: Santuário Malevolente", Label = "Santuário", Key = Enum.KeyCode.G, Kind = "Domain", Color = Color3.fromRGB(130, 10, 22), Cooldown = 90,
				DamageMultiplier = 1.3, Radius = 46, Range = 0, Speed = 0, Charge = 1.25, Sign = "Selo", Push = 0, Duration = 47, TickInterval = 0.5 }, -- o tempo da música do domínio; pulsos mais fracos para o dano total não explodir
		} :: { Technique },
	},
	{
		Id = "GuerraIndigo",
		Name = "Madaro Utchira",
		Rarity = "Secreto",
		Chance = 0.2,
		KiMultiplier = 17.0,
		AuraColor = Color3.fromRGB(62, 104, 246),
		SkillName = "Katon: Mar de Fogo",
		SkillCooldown = 5,
		SkillDamageMultiplier = 16,
		SkillRadius = 30,
		SkillWindup = 1.05, -- sinais de mão e sopro antes do fogo cair
		SecondaryColor = Color3.fromRGB(255, 120, 40),
		UltimateName = "Lâmina do Sussanô",
		UltimateCooldown = 22,
		UltimateDamageMultiplier = 44,
		UltimateLength = 130,
		UltimateWidth = 18,
		Projectile = { Charge = 1.3, Speed = 170, Hold = true },
		Techniques = {
			{ Id = "Estrela", Name = "Tengai Shinsen", Label = "Meteoro", Key = Enum.KeyCode.X, Kind = "Repel", Color = Color3.fromRGB(235, 90, 30), Cooldown = 16,
				DamageMultiplier = 30, Radius = 60, Range = 90, Speed = 90, Charge = 1.5, Signs = 1.9, Fall = 6.5, Push = 26, Duration = 0, TickInterval = 0 },
			{ Id = "Colosso", Name = "Sussanô Perfeito", Label = "Sussanô", Key = Enum.KeyCode.G, Kind = "Titan", Color = Color3.fromRGB(62, 104, 246), Cooldown = 90, -- só no Despertar, por 2 minutos e meio; clique = corte de espada
				DamageMultiplier = 13, Radius = 145, Range = 0, Speed = 1.05, Charge = 1.25, Sign = "Selo", Push = 9, Duration = 150, TickInterval = 0.55, Awake = true },
			-- artes: teclas 1 a 7 (barra pequena no pé da tela)
			{ Id = "Muralha", Name = "Katon: Gouka Mekyaku", Label = "Mekyaku", Key = Enum.KeyCode.One, Kind = "Wall", Color = Color3.fromRGB(240, 92, 24), Cooldown = 12,
				DamageMultiplier = 18, Radius = 26, Range = 95, Speed = 42, Charge = 1.05, Push = 14, Duration = 0, TickInterval = 0 },
			{ Id = "Mare", Name = "Katon: Gouka Meshitsu", Label = "Meshitsu", Key = Enum.KeyCode.Two, Kind = "Wave", Color = Color3.fromRGB(214, 52, 20), Cooldown = 18,
				DamageMultiplier = 20, Radius = 70, Range = 140, Speed = 75, Charge = 1.15, Push = 8, Duration = 3, TickInterval = 0.5 },
			{ Id = "Queda", Name = "Tengai Shinsen: Gêmeos", Label = "Gêmeos", Key = Enum.KeyCode.Three, Kind = "Twin", Color = Color3.fromRGB(168, 70, 40), Cooldown = 45,
				DamageMultiplier = 40, Radius = 56, Range = 95, Speed = 2, Charge = 1.2, Sign = "Selo", Push = 30, Duration = 0, TickInterval = 1.5 },
			{ Id = "Espelho", Name = "Utchira Gaeshi", Label = "Gaeshi", Key = Enum.KeyCode.Four, Kind = "Counter", Color = Color3.fromRGB(70, 150, 240), Cooldown = 14,
				DamageMultiplier = 11, Radius = 30, Range = 0, Speed = 0, Charge = 0, Push = 26, Duration = 1.4, TickInterval = 0 },
			{ Id = "Sombras", Name = "Limbo: Hengokku", Label = "Limbo", Key = Enum.KeyCode.Five, Kind = "Shades", Color = Color3.fromRGB(66, 58, 140), Cooldown = 40,
				DamageMultiplier = 5, Radius = 46, Range = 4, Speed = 0.35, Charge = 0.8, Sign = "Selo", Push = 3, Duration = 10, TickInterval = 0.22 },
			{ Id = "Olhar", Name = "Noite da Lua Rubra", Label = "Lua Rubra", Key = Enum.KeyCode.Six, Kind = "Gaze", Color = Color3.fromRGB(200, 24, 44), Cooldown = 26,
				DamageMultiplier = 26, Radius = 14, Range = 60, Speed = 0.5, Charge = 0.7, Push = 0, Duration = 4, TickInterval = 0 },
			{ Id = "Dreno", Name = "Caminho Pretta", Label = "Pretta", Key = Enum.KeyCode.Seven, Kind = "Drain", Color = Color3.fromRGB(96, 120, 250), Cooldown = 24,
				DamageMultiplier = 2.5, Radius = 28, Range = 6, Speed = 0, Charge = 0.4, Push = 0, Duration = 3, TickInterval = 0.3 },
			-- fios de luz agarram o alvo da mira, um eclipse o ergue e cai junto com ele. Speed = segundos do puxão; Duration = do puxão até a batida; quem está em volta (Radius) leva metade
			{ Id = "QuedaEclipse", Name = "Queda do Eclipse", Label = "Eclipse", Key = Enum.KeyCode.Eight, Kind = "Eclipse", Color = Color3.fromRGB(172, 108, 255), Cooldown = 20,
				DamageMultiplier = 28, Radius = 18, Range = 70, Speed = 0.42, Charge = 0.5, Push = 12, Duration = 1.3, TickInterval = 0 },
			-- liga e desliga os olhos: enquanto acesos, todo dano deste poder é DamageMultiplier vezes maior
			{ Id = "OlhoEterno", Name = "Olho do Eclipse", Label = "Olhos", Key = Enum.KeyCode.Y, Kind = "Eye", Color = Color3.fromRGB(214, 20, 30), Cooldown = 12, -- a mesma cena do Olhar da Tempestade
				DamageMultiplier = 1.15, Radius = 0, Range = 0, Speed = 0, Charge = 8.8, Push = 0, Duration = 0, TickInterval = 0 },
		} :: { Technique },
	},
	{
		-- comanda guerreiros feitos do fim da tarde: guardas de um relógio de sol (LegiaoConfig)
		Id = "RegenteCrepusculo",
		Name = "Regente do Crepúsculo",
		Rarity = "Secreto",
		Chance = 0.2,
		KiMultiplier = 17.0,
		AuraColor = Color3.fromRGB(162, 78, 255),
		SkillName = "Corte do Poente",
		SkillCooldown = 4,
		SkillDamageMultiplier = 15,
		SkillRadius = 10,
		SecondaryColor = Color3.fromRGB(70, 30, 130),
		UltimateName = "Queda do Meio-Dia",
		UltimateCooldown = 24,
		UltimateDamageMultiplier = 40,
		UltimateLength = 34,
		UltimateWidth = 34,
		Techniques = {
			{ Id = "Legiao", Name = "Legião do Crepúsculo", Label = "Legião", Key = Enum.KeyCode.X, Kind = "Legion", Color = Color3.fromRGB(140, 70, 230), Cooldown = 26, Cost = 60,
				DamageMultiplier = 1, Radius = 12, Range = 0, Speed = 0, Charge = 0.75, Push = 0, Duration = 22, TickInterval = 0 },
			{ Id = "Soberania", Name = "Soberania do Crepúsculo", Label = "Soberania", Key = Enum.KeyCode.G, Kind = "Reign", Color = Color3.fromRGB(162, 78, 255), Cooldown = 90, Cost = 140,
				DamageMultiplier = 5, Radius = 44, Range = 0, Speed = 0, Charge = 2.3, Push = 14, Duration = 28, TickInterval = 1 },
			{ Id = "ChamarVesper", Name = "Vésper, a Última Hora", Label = "Vésper", Key = Enum.KeyCode.One, Kind = "Commander", Color = Color3.fromRGB(206, 160, 255), Cooldown = 48, Cost = 90,
				DamageMultiplier = 1, Radius = 10, Range = 0, Speed = 0, Charge = 0.7, Push = 0, Duration = 30, TickInterval = 0 },
			-- o esquadrão inteiro mergulha na sombra e ataca junto quem está na mira; DamageMultiplier = reforço do primeiro golpe
			{ Id = "Cerco", Name = "Cerco das Horas", Label = "Cerco", Key = Enum.KeyCode.Two, Kind = "Siege", Color = Color3.fromRGB(110, 50, 220), Cooldown = 10, Cost = 40,
				DamageMultiplier = 1.8, Radius = 10, Range = 70, Speed = 0, Charge = 0, Push = 0, Duration = 5, TickInterval = 0 },
		} :: { Technique },
	},
} :: { Power }

-- os quatro poderes elementais ficam em PowerConfig, com as habilidades de cada tecla
for _, power in ipairs(PowerConfig.asPowers()) do
	table.insert(GameConfig.Powers, power)
end
-- OLHAR DA TEMPESTADE (tecla Y do ArcoVoltaico): acende os olhos, com a cena inteira (Charge = segundos parado e protegido). Com eles acesos o dano é
-- DamageMultiplier vezes maior e a tecla C do Despertar pode chamar o Vigia. Apagam com a mesma tecla, ao cair ou ao trocar de poder
GameConfig.OlharTempestade = { Id = "OlharTempestade", Name = "Olhar da Tempestade", Label = "Olhos", Key = Enum.KeyCode.Y, Kind = "Eye", Color = Color3.fromRGB(226, 26, 40), Cooldown = 12,
	DamageMultiplier = 1.15, Radius = 0, Range = 0, Speed = 0, Charge = 8.8, Push = 0, Duration = 0, TickInterval = 0 } :: Technique
-- As fases antes da estrela: cada toque na tecla Y acende mais uma gota. Bonus = dano com 1, 2 e 3 gotas; Every = segundos entre um toque e o outro.
-- O toque depois da terceira desperta a estrela (DamageMultiplier acima) e libera os guardiões das teclas G e C
GameConfig.OlharFases = { Bonus = { 1.04, 1.08, 1.11 }, Every = 1.5, Missing = "Desperte os olhos até o fim: aperte Y mais vezes" }
-- GUARDIÃO IMPERFEITO (tecla G, com os olhos acesos): a forma que vem antes do Vigia da tecla C. Charge = segundos até os braços fecharem (a primeira batida, em círculo de
-- raio Radius); Duration = segundos em campo. Com ele, o dano recebido é multiplicado por Guard e o clique vira o soco do braço (ImperfeitoBraco)
GameConfig.Imperfeito = { Id = "GuardiaoImperfeito", Name = "Guardião Imperfeito", Label = "Imperfeito", Key = Enum.KeyCode.G, Kind = "Guardian", Color = Color3.fromRGB(170, 104, 255), Cooldown = 34,
	DamageMultiplier = 7, Radius = 22, Range = 0, Speed = 0, Charge = 1.6, Push = 16, Duration = 25, TickInterval = 0 } :: Technique
GameConfig.ImperfeitoBraco = { Reach = 30, Half = 8, Damage = 2.2, Push = 9, Every = 0.7, Hit = 0.3, Guard = 0.5 }
-- GUARDIÃO DESPERTO (o modelo enviado pelo dono do jogo): a segunda fase da tecla G, depois dos ossos e antes da armadura. Os campos são os mesmos da armadura
GameConfig.ImperfeitoDesperto = { Name = "Guardião Desperto", After = 2.5, Charge = 1.7, Duration = 28, Radius = 26, Blast = 8, Shock = 18, Reach = 40, Half = 10, Damage = 2.8, Push = 11, Every = 0.85, Hit = 0.4, Guard = 0.42 }
-- GUARDIÃO DE ARMADURA: a terceira fase da tecla G, entre o Desperto e o Vigia inteiro. After = segundos com a forma anterior em campo até poder vestir. Charge, Radius, Blast
-- e Shock = a chegada (segundos, raio, dano e empurrão). O clique alterna a palma do fogo negro e a batida do escudo
GameConfig.ImperfeitoArmadura = { Name = "Guardião de Armadura", After = 2.5, Charge = 1.1, Duration = 30, Radius = 30, Blast = 9, Shock = 22, Reach = 50, Half = 12, Damage = 3.75, Push = 14, Every = 1, Hit = 0.5, Guard = 0.35 } -- golpes mais lentos e mais fortes: o dano por segundo é o mesmo
-- quanto do dano passa para quem está dentro do guardião, conforme o atributo ImperfeitoFase (1 = ossos, 3 = desperto, 2 = armadura)
function GameConfig.imperfeitoGuard(owner: Instance): number
	local stage = owner:GetAttribute("ImperfeitoFase")
	return if stage == 2 then GameConfig.ImperfeitoArmadura.Guard elseif stage == 3 then GameConfig.ImperfeitoDesperto.Guard else GameConfig.ImperfeitoBraco.Guard
end
-- O ATAQUE DA BANKAI (tecla G do Ichigo, só no Despertar): a cena do arquivo do dono do jogo. Charge = segundos até o corte (o do arquivo); Radius = metade da largura da onda;
-- Range e Speed = até onde e com que velocidade ela corre; Duration = a cena inteira, com o corpo parado e protegido. Os inimigos na frente dele ficam presos até o corte
GameConfig.GetsugaFinal = { Id = "GetsugaFinal", Name = "Getsuga Tensho da Bankai", Label = "Getsuga", Key = Enum.KeyCode.G, Kind = "Slash", Color = Color3.fromRGB(239, 18, 45), Cooldown = 45,
	DamageMultiplier = 60, Radius = 9, Range = 130, Speed = 200, Charge = 12.08, Push = 34, Duration = 14.1, TickInterval = 0, Awake = true } :: Technique
-- DISMANTLE DUPLO (tecla G do Sukuna, nas duas formas): os dois cortes da animação que o dono do jogo fez no Blender, no tempo dela. O primeiro desce e corre reto para a frente;
-- o segundo gira o corpo e abre um leque largo. Duration = até o corpo ficar livre; os números de cada corte ficam em Cuts (Damage = multiplicador do dano)
GameConfig.CorteDuplo = { Id = "CorteDuplo", Name = "Dismantle Duplo", Label = "Duplo", Key = Enum.KeyCode.G, Kind = "Cuts", Color = Color3.fromRGB(196, 12, 24), Cooldown = 18, Cost = 35,
	DamageMultiplier = 26, Radius = 6, Range = 62, Speed = 0, Charge = 0.53, Push = 24, Duration = 2.05, TickInterval = 0,
	Cuts = { { At = 0.53, Range = 62, Width = 6, Damage = 11, Push = 0 }, { At = 1.83, Range = 34, Width = 0, Arc = 150, Damage = 15, Push = 24 } } } :: Technique
-- MODO SÁBIO (tecla Y do Vendaval): Charge = segundos parado juntando a energia da natureza; Duration = quanto dura. Com ele o dano deste poder é DamageMultiplier vezes maior,
-- as cinco teclas viram os golpes do Modo Sábio (PowerConfig.SageKits) e a tecla G pode chamar o Gamabunta; com ele, Z, X e C são os da natureza (PowerConfig.ToadKits)
GameConfig.ModoSabio = { Id = "ModoSabio", Name = "Modo Sábio", Label = "Sábio", Key = Enum.KeyCode.Y, Kind = "Sage", Color = Color3.fromRGB(96, 206, 104), Cooldown = 100,
	DamageMultiplier = 1.2, Radius = 14, Range = 0, Speed = 0, Charge = 3, Push = 0, Duration = 80, TickInterval = 0 } :: Technique
-- a roupa que cada modo do Vendaval veste (RoupaSabio): itens da loja do Roblox, conferidos no catálogo. Para trocar, basta mudar o número
GameConfig.RoupaModos = { Sabio = {
	Shirt = 2194165473, -- Naruto Uzumaki Sage Mode Top (Naruto Clothing)
	Pants = 6866101182, -- Naruto pants (LOJA DO KODAK)
	Manto = 17837323425, -- Naruto Sage Cloak, 3D (Late UGC)
	MangaDireita = 17837349666, -- Naruto Sage Cloak Right Sleeve, 3D (Late UGC)
	MangaEsquerda = 17837336496, -- Naruto Sage Cloak Left Sleeve, 3D (Late UGC)
}, Rikudou = {
	Shirt = 6408547485, -- Naruto Sage of Six Paths (Fashion House For Beautiful People)
	Pants = 11860158057, -- NARUTO SIX PATHS (DFS_CLOTHES)
	Manto = 94148271655655, -- Naruto Six Paths Jacket GLOWING, 3D (Fijis Domain)
	MangaDireita = 73187951861644, -- (R) Naruto Six Paths Sleeve GLOWING, 3D (Fijis Domain)
	MangaEsquerda = 96595095782033, -- (L) Naruto Six Paths Sleeve GLOWING, 3D (Fijis Domain)
	Rosto = 122387425568912, -- Naruto's Whisker Marks: três listras de cada lado (iEycest)
	Cabelo = 121633646464953, -- Naruto Six Path: cabelo de pontas laranja com a faixa na testa, 3D (Anicore)
} } :: { [string]: { [string]: number } }
-- a roupa que o lutador veste o tempo todo (RoupaLoja traz da loja, RoupaModelo.shop veste). Para trocar, basta mudar o número.
GameConfig.RoupaLutadores = { Ruptura = { -- Sukuna: o kimono claro de gola azul-marinho, faixa desenhada e cachecol
	{ Name = "Kimono", Slot = "Costas", Id = 131680194188466 }, -- Sukuna Robe, 3D (jjk base)
	{ Name = "Manga1", Slot = "Manga", Id = 97703645314580 }, -- Sukuna Robe R6: manga, 3D (jjk base)
	{ Name = "Manga2", Slot = "Manga", Id = 71566406956366 }, -- Sukuna Robe R6: a outra manga, 3D (jjk base)
	{ Name = "Camisa", Slot = "Camisa", Id = 16189439236 }, -- Sukuna Kimono (+) (lnfinity Community)
	{ Name = "Calca", Slot = "Calca", Id = 16189486026 }, -- Sukuna Kimono (-) (lnfinity Community)
}, Umbral = { -- Ichigo. Forma = "Normal" (uniforme preto de shinigami) ou "Desperto" (o casaco rasgado da Bankai); sem Forma, vale nas duas
	{ Name = "Cabelo", Slot = "Cabelo", Id = 14472872375 }, -- Ichigo Hair: laranja, 3D (Face Emporium)
	{ Name = "Manga1", Slot = "Manga", Id = 119367053216973 }, -- Ichigo Shinigami Right R6: manga, 3D (Debi Anime)
	{ Name = "Manga2", Slot = "Manga", Id = 119637815844714 }, -- Ichigo Shinigami Left R6: a outra manga, 3D (Debi Anime)
	{ Name = "Peito", Slot = "Frente", Id = 102932607870669, Forma = "Normal" }, -- Ichigo Shinigami (Base Form): peito com a corrente vermelha, 3D (Debi Anime)
	{ Name = "Hakama", Slot = "Cintura", Id = 134322331725770, Forma = "Normal" }, -- Ichigo Shinigami Waist (Base form): saia e faixa branca, 3D (Debi Anime)
	{ Name = "Casaco", Slot = "Costas", Id = 131604361077716, Forma = "Desperto" }, -- Ichigo Bankai Cloak: casaco preto rasgado, forro vermelho, 3D (Debi Anime)
	{ Name = "Camisa", Slot = "Camisa", Id = 13439163991 }, -- Ichigo Bankai + (Anime Infinite)
	{ Name = "Calca", Slot = "Calca", Id = 13438706852 }, -- Ichigo Bankai - (Anime Infinite)
}, Moncao = { -- Zoro: camisa branca, faixa verde na barriga e calça preta
	{ Name = "Cabelo", Slot = "Cabelo", Id = 87967233668831 }, -- Zoro Hair: verde, com os brincos, 3D (Anicore)
	{ Name = "Peito", Slot = "Frente", Id = 82506751019310 }, -- Zoro: camisa branca e faixa verde, 3D (Late UGC)
	{ Name = "Bandana", Slot = "Manga", Id = 130157760857154 }, -- Zoro: a bandana preta amarrada no braço, 3D (Clarity of Magic)
	{ Name = "Camisa", Slot = "Camisa", Id = 7933695816 }, -- Zoro (Pre-Timeskip) + (Rens Anime)
	{ Name = "Calca", Slot = "Calca", Id = 7933703491 }, -- Zoro (Pre-Timeskip) - (Rens Anime)
}, MolaRubra = { -- Luffy. Forma = "Desperto" é o Gear 5. Fora dele: casaco vermelho aberto, faixa amarela, bermuda azul e chapéu de palha
	{ Name = "Cabelo", Slot = "Cabelo", Id = 94346454082925, Forma = "Normal" }, -- Luffy + One Piece: cabelo com o chapéu de palha, 3D (Anime Shonen UGC)
	{ Name = "Casaco", Slot = "Frente", Id = 17622907975, Forma = "Normal" }, -- Luffy +: casaco aberto de botões dourados, 3D (Clarity of Magic)
	{ Name = "Manga1", Slot = "Manga", Id = 17622903113, Forma = "Normal" }, -- Luffy Sleeve (R), 3D (Clarity of Magic)
	{ Name = "Manga2", Slot = "Manga", Id = 17622896846, Forma = "Normal" }, -- Luffy Sleeve (L), 3D (Clarity of Magic)
	{ Name = "Faixa", Slot = "Cintura", Id = 128309807485881, Forma = "Normal" }, -- Luffy Sash: faixa amarela, 3D (Anime Infinite)
	{ Name = "Camisa", Slot = "Camisa", Id = 17555763162, Forma = "Normal" }, -- luffy Shirt (Anime Uniforms)
	{ Name = "Calca", Slot = "Calca", Id = 7404606676, Forma = "Normal" }, -- LUFFY PANTS ($Niceee$)
	{ Name = "Cabeca5", Slot = "Cabeca", Id = 18433822213, Forma = "Desperto", Rosto = true }, -- Luffy Gear 5: cabelo branco com o rosto sorrindo, 3D (animegodzz)
	{ Name = "Colete5", Slot = "Frente", Id = 18433703624, Forma = "Desperto" }, -- Luffy Gear 5: colete branco aberto, cicatriz no peito e faixa roxa, 3D (animegodzz)
	{ Name = "Manga5D", Slot = "Manga", Id = 18938763263, Forma = "Desperto" }, -- Luffy Gear 5 Right Sleeve, 3D (Late UGC)
	{ Name = "Manga5E", Slot = "Manga", Id = 18938739893, Forma = "Desperto" }, -- Luffy Gear 5 Left Sleeve, 3D (Late UGC)
	{ Name = "Calca5", Slot = "Calca", Id = 11359439857, Forma = "Desperto" }, -- Luffy Gear 5 Pants (Vvurr Studios)
}, RastroSolar = { -- Shinra. Forma = "Normal" (uniforme preto de bombeiro com faixas azuis) ou "Desperto" (o segundo Despertar, Shinra Banshoman)
	{ Name = "Cabelo", Slot = "Cabelo", Id = 127200651176482, Forma = "Normal" }, -- Shinra Hair, 3D (Fijis Domain)
	{ Name = "Jaqueta", Slot = "Costas", Id = 109486929565264, Forma = "Normal" }, -- Fire Force Jacket, 3D (Fijis Domain)
	{ Name = "Manga1", Slot = "Manga", Id = 102584220797909, Forma = "Normal" }, -- (R) Fire Force Sleeve, 3D (Fijis Domain)
	{ Name = "Manga2", Slot = "Manga", Id = 106892613263843, Forma = "Normal" }, -- (L) Fire Force Sleeve, 3D (Fijis Domain)
	{ Name = "Camisa", Slot = "Camisa", Id = 15550041337, Forma = "Normal" }, -- Fire Force [+] (Manga Showdown Anime Clothing)
	{ Name = "Calca", Slot = "Calca", Id = 89764941251461, Forma = "Normal" }, -- Shinra Kusakabe (HUMPHREY)
	{ Name = "Chifres", Slot = "Cabelo", Id = 77769981464801, Forma = "Desperto" }, -- Shinra Banshoman Hair: cabelo branco com os chifres, 3D (shade's empire)
	{ Name = "Rosto", Slot = "Mascara", Id = 99341311112460, Forma = "Desperto" }, -- Shinra Banshoman Face, 3D (shade's empire). A boca que fala é do RostoBansho, por cima
	{ Name = "Corpo", Slot = "Frente", Id = 72242613086597, Forma = "Desperto" }, -- Shinra Banshoman Torso, 3D (shade's empire)
	{ Name = "Braco1", Slot = "Manga", Id = 125024339947547, Forma = "Desperto" }, -- Shinra Banshoman Right Shoulder, 3D (shade's empire)
	{ Name = "Braco2", Slot = "Manga", Id = 90233398123857, Forma = "Desperto" }, -- Shinra Banshoman Left Shoulder, 3D (shade's empire)
	{ Name = "Saia", Slot = "Cintura", Id = 126661846587356, Forma = "Desperto" }, -- Shinra Banshoman Waist Cloak, 3D (shade's empire)
	{ Name = "CalcaPreta", Slot = "Calca", Id = 17700207560, Forma = "Desperto" }, -- Black Formal Pants (fire clothing fr): as pernas pretas, a loja não tem as dele
}, Sho = { -- não é lutador: é o irmão do Shinra, que aparece só na cena do Shinra Banshoman (AtoresBansho)
	{ Name = "Cabelo", Slot = "Cabelo", Id = 78322791636440, Rosto = true }, -- Sho Kusakabe: cabelo branco com o rosto, 3D (Afterglow Of The Calamity)
	{ Name = "Capa", Slot = "Costas", Id = 121407160521123 }, -- Sho Kusakabe's Cape: capa branca com a cruz, 3D (Mangacat)
	{ Name = "Camisa", Slot = "Camisa", Id = 6212542956 }, -- Sho Kusakabe + (+ unnormal club -)
	{ Name = "Calca", Slot = "Calca", Id = 6212543370 }, -- Sho Kusakabe - (+ unnormal club -)
}, ShinraGrito = { -- o rosto do Shinra na tela dividida da mesma cena
	{ Name = "Rosto", Slot = "Mascara", Id = 116599916658413 }, -- Shinra Kusakabe Angry: gritando, com os dentes em ponta, 3D (Sapturnal)
}, Fornalha = { -- Benimaru: kimono azul-escuro com um ombro de fora
	{ Name = "Cabelo", Slot = "Cabelo", Id = 18608458957 }, -- Benimaru Hair, 3D (Blazy UGC)
	{ Name = "Kimono", Slot = "Frente", Id = 75878844327024 }, -- Benimaru Shirt, 3D (Fijis Domain)
	{ Name = "Manga1", Slot = "Manga", Id = 77970857831944 }, -- (L) Benimaru Sleeve, 3D (Fijis Domain)
	{ Name = "Camisa", Slot = "Camisa", Id = 14635388233 }, -- Benimaru + (Anime Vein)
	{ Name = "Calca", Slot = "Calca", Id = 17159752877 }, -- Benimaru (ZaspadaClothingTM)
}, Estuario = { -- Tanjiro: casaco xadrez verde e preto sobre o uniforme
	{ Name = "Cabelo", Slot = "Cabelo", Id = 16372226010 }, -- Tanjiro: cabelo vinho com os brincos, 3D (Anime Infinite)
	{ Name = "Casaco", Slot = "Costas", Id = 111632754924528 }, -- Tanjiro Haori: casaco com o uniforme e o cinto, 3D (Fijis Domain)
	{ Name = "Manga1", Slot = "Manga", Id = 81662291537125 }, -- (R) Tanjiro Haori Sleeve, 3D (Fijis Domain)
	{ Name = "Manga2", Slot = "Manga", Id = 131941757546587 }, -- (L) Tanjiro Haori Sleeve, 3D (Fijis Domain)
	{ Name = "Camisa", Slot = "Camisa", Id = 129764433803364 }, -- Tanjiro Shirt [+] (Salvatory)
	{ Name = "Calca", Slot = "Calca", Id = 17555935816 }, -- Tanjiro Pants (Anime Uniforms)
}, Berserque = { -- Guts: a armadura preta e a capa rasgada. O espadão está na mão: é o do arquivo do dono do jogo (Espada.Skins)
	{ Name = "Cabelo", Slot = "Cabelo", Id = 120859189677320 }, -- Guts: preto com a mecha branca, 3D (Cosplay Culture)
	{ Name = "Peito", Slot = "Frente", Id = 121422593470141 }, -- Guts Berserker Armor Chestplate, 3D (Smooths Medieval Fortress)
	{ Name = "Manga1", Slot = "Manga", Id = 110789016179796 }, -- Guts Berserker Armor Right Shoulder, 3D (Smooths Medieval Fortress)
	{ Name = "Manga2", Slot = "Manga", Id = 111576908533094 }, -- Guts Berserker Armor Left Shoulder, 3D (Smooths Medieval Fortress)
	{ Name = "Cinto", Slot = "Cintura", Id = 73160896918131 }, -- Guts Berserker Armor Waist, 3D (Smooths Medieval Fortress)
	{ Name = "Capa", Slot = "Costas", Id = 107871806207982 }, -- Guts Berserker Cape: só a capa, 3D (Smooths Medieval Fortress)
	{ Name = "Calca", Slot = "Calca", Id = 5661272183 }, -- Guts (Pants)
}, Algoz = { -- Toji: camiseta preta, calça clara, a maldição no ombro e a adaga na cintura
	{ Name = "Cabelo", Slot = "Cabelo", Id = 116400922002083 }, -- Toji Hair, 3D (rhulk)
	{ Name = "Peito", Slot = "Frente", Id = 16259574490 }, -- Toji / Gojo Shirt Torso, 3D (Underscore Z)
	{ Name = "Manga1", Slot = "Manga", Id = 16259590708 }, -- Toji / Gojo Shirt Right Sleeve, 3D (Underscore Z)
	{ Name = "Manga2", Slot = "Manga", Id = 16259581308 }, -- Toji / Gojo Shirt Left Sleeve, 3D (Underscore Z)
	{ Name = "Calca3D", Slot = "Cintura", Id = 82571593390503 }, -- Toji/Gojo Fushiguro [Pants], 3D (Debi Anime)
	{ Name = "Adaga", Slot = "Cintura", Id = 18921742486 }, -- Toji Dagger [Right], 3D (Kens UGCs)
	{ Name = "Maldicao", Slot = "Manga", Id = 126684714382930 }, -- Toji Worm: a maldição que guarda as armas, 3D (Taka)
	{ Name = "Camisa", Slot = "Camisa", Id = 6554446483 }, -- Toji Fushiguro (Kaitou's Designs!)
	{ Name = "Calca", Slot = "Calca", Id = 14046356547 }, -- Toji Fushiguro - (Vincendus' Designs)
}, Cavaleira = { -- Saber: o vestido azul de armadura. A Excalibur está na mão: é a do arquivo do dono do jogo (Espada.Skins)
	{ Name = "Cabelo", Slot = "Cabelo", Id = 80821187405229 }, -- Artoria Pendragon Hair: loiro, trança e laço, 3D (Sapturnal)
	{ Name = "Vestido", Slot = "Costas", Id = 71985029733054 }, -- Artoria Pendragon Dress: armadura e saia, 3D (Sapturnal)
	{ Name = "Manga1", Slot = "Manga", Id = 132976570901465 }, -- Artoria Pendragon Right, 3D (Sapturnal)
	{ Name = "Manga2", Slot = "Manga", Id = 80534184065629 }, -- Artoria Pendragon Left, 3D (Sapturnal)
	{ Name = "Camisa", Slot = "Camisa", Id = 4604437006 }, -- Saber | Fate (Koi Productions)
	{ Name = "Calca", Slot = "Calca", Id = 16035007008 }, -- Saber (Fate) (-) (Anime Store)
}, Hipnose = { -- Aizen. "Normal" = o capitão de óculos; "Desperto" = cabelo para trás, roupa branca e a Hogyoku no peito, sem óculos (ele joga fora na cena). A espada está na mão e na bainha
	{ Name = "Cabelo", Slot = "Cabelo", Id = 15837229676, Forma = "Normal" }, -- Aizen Disguised Hair, 3D
	{ Name = "Oculos", Slot = "Mascara", Id = 115728597126510, Forma = "Normal" }, -- Sosuke Aizen Glasses, 3D
	{ Name = "Haori", Slot = "Costas", Id = 99698804226687, Forma = "Normal" }, -- o haori branco de capitão, 3D
	{ Name = "Camisa", Slot = "Camisa", Id = 18137212004, Forma = "Normal" }, -- Shihakusho +
	{ Name = "Calca", Slot = "Calca", Id = 18137215216, Forma = "Normal" }, -- Shihakusho -
	{ Name = "CabeloDesperto", Slot = "Cabelo", Id = 102676386795379, Forma = "Desperto" }, -- Aizen: para trás com a mecha, 3D
	{ Name = "Manto", Slot = "Costas", Id = 129253986293846, Forma = "Desperto" }, -- a roupa branca, 3D
	{ Name = "Hogyoku", Slot = "Frente", Id = 132746349719523, Forma = "Desperto" }, -- a Hogyoku no peito, 3D
	{ Name = "CamisaDesperta", Slot = "Camisa", Id = 14533255339, Forma = "Desperto" }, -- Arrancar branca +
	{ Name = "CalcaDesperta", Slot = "Calca", Id = 14533239682, Forma = "Desperto" }, -- Arrancar branca -
}, Penumbra = { -- Sung Jinwoo: o casaco preto comprido
	{ Name = "Cabelo", Slot = "Cabelo", Id = 125146532897960 }, -- Sung Jin Woo Hair, 3D (Fijis Domain)
	{ Name = "Casaco", Slot = "Costas", Id = 16188991498 }, -- Solo Sung Hooded Coat, 3D (chikn ugc)
	{ Name = "Manga1", Slot = "Manga", Id = 16019808447 }, -- Sung Jinwoo Right Sleeve, 3D (smellyFartUGC)
	{ Name = "Manga2", Slot = "Manga", Id = 16019933983 }, -- Sung Jinwoo Left Sleeve, 3D (smellyFartUGC)
	{ Name = "Camisa", Slot = "Camisa", Id = 11295639594 }, -- All Black Shirt (unknown dark)
	{ Name = "Calca", Slot = "Calca", Id = 17700207560 }, -- Black Formal Pants (fire clothing fr)
} } :: { [string]: { { Name: string, Slot: string, Id: number, Forma: string? } } }
-- SEGUNDO DESPERTAR DO SHINRA (tecla Ctrl já desperto, com a barra cheia outra vez). O atributo do Player com este nome diz que ele está ligado; acaba junto com o Despertar.
-- As fitas das costas são do FitasBansho (com física): as da loja (107370773074074 e 77257098938508) são duras e não balançam. A voz fica em ReplicatedStorage > SonsDoShinra
-- a cor da pele que combina com as peças da forma desperta que mostram o corpo
GameConfig.PeleDesperta = { RastroSolar = Color3.fromRGB(66, 76, 79), MolaRubra = Color3.fromRGB(214, 168, 136), Estuario = Color3.fromRGB(230, 184, 144) } :: { [string]: Color3 }
GameConfig.Banshoman = { Power = "RastroSolar", Attribute = "Banshoman", Time = 98, Scene = 17.6, Swap = 9.8 }
-- a cor da pele enquanto o modo está ligado; por cima dela o SabioCliente põe a pele acesa (rosto, mãos e pés) e a calça 3D (malhas SeaMeshes.Rikudou)
GameConfig.PeleModos = { Rikudou = Color3.fromRGB(255, 214, 64) } :: { [string]: Color3 }
-- GAMABUNTA (tecla G, só com o Modo Sábio): o sapo do arquivo do dono do jogo cai do céu e leva você na cabeça. Os números dele estão em GameConfig.Guardioes.Gamabunta
GameConfig.Gamabunta = { Id = "Gamabunta", Name = "Gamabunta", Label = "Gamabunta", Key = Enum.KeyCode.G, Kind = "Toad", Color = Color3.fromRGB(226, 96, 78), Cooldown = 70,
	DamageMultiplier = 1, Radius = 42, Range = 0, Speed = 0, Charge = 1.1, Push = 26, Duration = 45, TickInterval = 0 } :: Technique
-- MODO RIKUDOU (tecla P do Vendaval): o segundo modo, mais forte e mais demorado de voltar. Os dois modos não ficam ligados juntos: ligar um desliga o outro.
-- As teclas Z, X e C viram os golpes dourados (PowerConfig.SunKits) e a tecla G passa a chamar a Kurama
GameConfig.ModoRikudou = { Id = "ModoRikudou", Name = "Modo Rikudou", Label = "Rikudou", Key = Enum.KeyCode.P, Kind = "Sage", Color = Color3.fromRGB(255, 186, 46), Cooldown = 140,
	DamageMultiplier = 1.35, Radius = 18, Range = 0, Speed = 0, Charge = 2.6, Push = 0, Duration = 100, TickInterval = 0 } :: Technique
-- KURAMA (tecla G, só com o Modo Rikudou): a raposa dourada do arquivo do dono do jogo. Os números dela estão em GameConfig.Guardioes.Kurama
GameConfig.Kurama = { Id = "Kurama", Name = "Kurama", Label = "Kurama", Key = Enum.KeyCode.G, Kind = "Toad", Color = Color3.fromRGB(255, 212, 74), Cooldown = 100,
	DamageMultiplier = 1, Radius = 60, Range = 0, Speed = 0, Charge = 1.6, Push = 28, Duration = 75, TickInterval = 0 } :: Technique
-- QUATRO CAUDAS (tecla 4 do Vendaval): o corpo do arquivo do dono do jogo toma o lugar do personagem, de quatro patas (QuatroCaudas). As cinco teclas viram os golpes da fera
-- (PowerConfig.TailKits) e a Bijudama sai da boca dela. Também não fica ligado junto com os outros modos; nele a tecla G não chama ninguém
GameConfig.ModoQuatroCaudas = { Id = "ModoQuatroCaudas", Shielded = true, Name = "Quatro Caudas", Label = "4 Caudas", Key = Enum.KeyCode.Four, Kind = "Sage", Color = Color3.fromRGB(224, 28, 30), Cooldown = 120,
	DamageMultiplier = 1.28, Radius = 16, Range = 0, Speed = 0, Charge = 8.6, Push = 0, Duration = 90, TickInterval = 0 } :: Technique
-- os modos do Vendaval: o Id da técnica -> o atributo do Player que diz que ele está ligado (com "Carga" e "Until" no fim, a preparação e a hora de acabar)
GameConfig.Modos = { ModoSabio = "Sabio", ModoRikudou = "Rikudou", ModoQuatroCaudas = "QuatroCaudas" } :: { [string]: string }
function GameConfig.modeOf(player: Instance): string? -- "Sabio", "Rikudou", "QuatroCaudas" ou nil
	for _, name in pairs(GameConfig.Modos) do
		if player:GetAttribute(name) == true then
			return name
		end
	end
	return nil
end
-- quais golpes estão nas teclas: os do modo ligado ou, no Modo Sábio com o Gamabunta em campo, os que ele dá junto
function GameConfig.kitOf(player: Instance): string? -- "Sabio", "Gamabunta", "Rikudou", "QuatroCaudas" ou nil
	local mode = GameConfig.modeOf(player)
	local till = player:GetAttribute("GuardiaoUntil")
	if mode == "Sabio" and player:GetAttribute("Guardiao") == "Gamabunta" and type(till) == "number" and till > workspace:GetServerTimeNow() then
		return "Gamabunta"
	end
	if not mode and player:GetAttribute(GameConfig.Banshoman.Attribute) == true then
		return "Banshoman"
	end
	return mode
end
for _, power in ipairs(GameConfig.Powers) do
	if power.Id == "ArcoVoltaico" then
		power.Techniques = { GameConfig.OlharTempestade, GameConfig.Imperfeito }
	elseif power.Id == "Umbral" then
		power.Techniques = { GameConfig.GetsugaFinal }
	elseif power.Id == "Ruptura" then
		power.Techniques = { GameConfig.CorteDuplo }
	elseif power.Id == "Vendaval" then
		power.Techniques = { GameConfig.ModoSabio, GameConfig.ModoRikudou, GameConfig.ModoQuatroCaudas, GameConfig.Gamabunta, GameConfig.Kurama }
	end
end

-- PODERES APOSENTADOS: saíram do jogo porque já existe o personagem novo. Ninguém sorteia, escolhe ou recebe; quem tinha um deles
-- equipado volta ao poder inicial. A ficha fica guardada aqui (as técnicas são usadas pelos testes); para voltar, apague o Id desta lista.
local RETIRED = { InfinitoCeleste = true, CeifaLunar = true, RegenteCrepusculo = true }
GameConfig.Retired = {} :: { Power }
for i = #GameConfig.Powers, 1, -1 do
	local p = GameConfig.Powers[i]
	if RETIRED[p.Id] then
		table.insert(GameConfig.Retired, p)
		table.remove(GameConfig.Powers, i)
		GameConfig.Powers[1].Chance += p.Chance -- o sorteio continua somando 100
	end
end

-- Poder dado a todo jogador novo (precisa existir em Powers).
GameConfig.DefaultPowerId = "AuraIniciante"

-- Só dentro do Roblox Studio: quem entra no teste já recebe este poder. No jogo publicado não faz nada.
-- Coloque aqui o Id de qualquer poder (ex.: "GuerraIndigo", "ArcoVoltaico"), ou deixe "" para testar como um jogador novo.
GameConfig.StudioTestPower = "MolaRubra"

--------------------------------------------------------------------------------
-- ILHAS (desbloqueadas por Rebirths + Ienes). A primeira é sempre liberada.
--------------------------------------------------------------------------------
GameConfig.Islands = {
	{ Id = "Vila", Name = "Vila Inicial", Order = 1, RebirthsRequired = 0, YenCost = 0, KiMultiplier = 1, Center = Vector3.new(0, 0, 0), Radius = 340 },
	{ Id = "Floresta", Name = "Floresta Ninja", Order = 2, RebirthsRequired = 1, YenCost = 25_000, KiMultiplier = 2, Center = Vector3.new(3500, 0, -1500), Radius = 240 },
	{ Id = "Templo", Name = "Templo Espiritual", Order = 3, RebirthsRequired = 3, YenCost = 500_000, KiMultiplier = 4, Center = Vector3.new(-2050, 0, -3450), Radius = 240 },
	{ Id = "Palacio", Name = "Palácio Imperial", Order = 4, RebirthsRequired = 6, YenCost = 10_000_000, KiMultiplier = 8, Center = Vector3.new(3500, 0, -3300), Radius = 250 },
} :: { Island }

--------------------------------------------------------------------------------
-- INIMIGOS E BOSSES
-- O modelo vem de ServerStorage > EnemyTemplates > [Id]; sem template, usa a skin R15 de GameConfig.EnemySkins.
--------------------------------------------------------------------------------
GameConfig.Enemies = {
	{
		Id = "Bandido",
		Name = "Bandido",
		IslandId = "Vila",
		MaxHealth = 150,
		YenReward = 25,
		KiReward = 5,
		RecommendedKi = 0,
		RespawnTime = 5,
		IsBoss = false,
		WalkSpeed = 10,
		Scale = 1,
		BodyColor = Color3.fromRGB(150, 110, 80),
	},
	{
		Id = "NinjaRenegado",
		Name = "Ninja Renegado",
		IslandId = "Floresta",
		MaxHealth = 4_000,
		YenReward = 600,
		KiReward = 60,
		RecommendedKi = 2_500,
		RespawnTime = 8,
		IsBoss = false,
		WalkSpeed = 14,
		Scale = 1,
		BodyColor = Color3.fromRGB(40, 40, 60),
	},
	{
		Id = "CapitaoEspiritual",
		Name = "Capitão Espiritual",
		IslandId = "Templo",
		MaxHealth = 90_000,
		YenReward = 12_000,
		KiReward = 900,
		RecommendedKi = 60_000,
		RespawnTime = 12,
		IsBoss = false,
		WalkSpeed = 12,
		Scale = 1.3,
		BodyColor = Color3.fromRGB(230, 230, 255),
	},
	{
		Id = "BossImperador",
		Name = "Boss Imperador",
		IslandId = "Palacio",
		MaxHealth = 5_000_000,
		YenReward = 750_000,
		KiReward = 40_000,
		RecommendedKi = 2_000_000,
		RespawnTime = 60,
		IsBoss = true,
		WalkSpeed = 8,
		Scale = 3,
		BodyColor = Color3.fromRGB(120, 20, 40),
	},
	-- ilhas do mar (SeaConfig), da mais fácil para a mais difícil
	{
		Id = "Pirata",
		Name = "Pirata Encalhado",
		IslandId = "Naufragio",
		MaxHealth = 600,
		YenReward = 90,
		KiReward = 12,
		RecommendedKi = 300,
		RespawnTime = 6,
		IsBoss = false,
		WalkSpeed = 11,
		Scale = 1,
		BodyColor = Color3.fromRGB(150, 60, 50),
	},
	-- Bosque Selvagem
	{
		Id = "LoboSelvagem",
		Name = "Lobo Selvagem",
		IslandId = "Bosque",
		MaxHealth = 900,
		YenReward = 130,
		KiReward = 16,
		RecommendedKi = 500,
		RespawnTime = 6,
		IsBoss = false,
		WalkSpeed = 17,
		Scale = 1,
		Beast = "Lobo",
		Reach = 4,
		BodyColor = Color3.fromRGB(74, 72, 78),
	},
	{
		Id = "Cacador",
		Name = "Caçador Furtivo",
		IslandId = "Bosque",
		MaxHealth = 1_300,
		YenReward = 190,
		KiReward = 21,
		RecommendedKi = 800,
		RespawnTime = 7,
		IsBoss = false,
		WalkSpeed = 12,
		Scale = 1,
		BodyColor = Color3.fromRGB(96, 84, 58),
	},
	{
		Id = "TigreListrado",
		Name = "Tigre Listrado",
		IslandId = "Bosque",
		MaxHealth = 1_700,
		YenReward = 240,
		KiReward = 26,
		RecommendedKi = 1_000,
		RespawnTime = 7,
		IsBoss = false,
		WalkSpeed = 19,
		Scale = 1.2,
		Beast = "Tigre",
		Reach = 5,
		BodyColor = Color3.fromRGB(222, 134, 52),
	},
	{
		Id = "UrsoPardo",
		Name = "Urso Pardo",
		IslandId = "Bosque",
		MaxHealth = 2_600,
		YenReward = 370,
		KiReward = 38,
		RecommendedKi = 1_500,
		RespawnTime = 8,
		IsBoss = false,
		WalkSpeed = 14,
		Scale = 1.4,
		Beast = "Urso",
		Reach = 5.5,
		BodyColor = Color3.fromRGB(136, 90, 64),
	},
	{
		Id = "BossUrso",
		Name = "Boss Urso Ancião",
		IslandId = "Bosque",
		MaxHealth = 40_000,
		YenReward = 9_000,
		KiReward = 700,
		RecommendedKi = 12_000,
		RespawnTime = 60,
		IsBoss = true,
		WalkSpeed = 12,
		Scale = 2.6,
		Beast = "UrsoAnciao",
		Reach = 11,
		BodyColor = Color3.fromRGB(110, 74, 54),
	},
	{
		Id = "GuardiaoSelva",
		Name = "Guardião da Selva",
		IslandId = "Selva",
		MaxHealth = 2_000,
		YenReward = 280,
		KiReward = 30,
		RecommendedKi = 1_200,
		RespawnTime = 7,
		IsBoss = false,
		WalkSpeed = 14,
		Scale = 1.05,
		BodyColor = Color3.fromRGB(120, 150, 70),
	},
	{
		Id = "Gladiador",
		Name = "Gladiador",
		IslandId = "Arena",
		MaxHealth = 14_000,
		YenReward = 1_800,
		KiReward = 170,
		RecommendedKi = 8_000,
		RespawnTime = 8,
		IsBoss = false,
		WalkSpeed = 13,
		Scale = 1.15,
		BodyColor = Color3.fromRGB(190, 150, 70),
	},
	{
		Id = "Saqueador",
		Name = "Saqueador das Dunas",
		IslandId = "Dunas",
		MaxHealth = 35_000,
		YenReward = 4_500,
		KiReward = 380,
		RecommendedKi = 20_000,
		RespawnTime = 9,
		IsBoss = false,
		WalkSpeed = 14,
		Scale = 1.1,
		BodyColor = Color3.fromRGB(200, 160, 100),
	},
	{
		Id = "NinjaErrante",
		Name = "Ninja Errante",
		IslandId = "Folhas",
		MaxHealth = 90_000,
		YenReward = 11_500,
		KiReward = 900,
		RecommendedKi = 55_000,
		RespawnTime = 10,
		IsBoss = false,
		WalkSpeed = 15,
		Scale = 1.1,
		BodyColor = Color3.fromRGB(70, 90, 80),
	},
	-- boss com corpo e cérebro próprios (golpes em FoxConfig); a recompensa é dividida pelo dano de cada um
	{
		Id = "BossRaposa",
		Name = "ENKO, A RAPOSA DAS NOVE CHAMAS",
		IslandId = "Toca",
		MaxHealth = 9_000_000,
		YenReward = 2_400_000,
		KiReward = 130_000,
		RecommendedKi = 2_200_000,
		RespawnTime = 180,
		IsBoss = true,
		WalkSpeed = 0,
		Scale = 9,
		Reach = 95,
		ShareByDamage = true,
		BodyColor = Color3.fromRGB(224, 104, 96),
	},
	{
		Id = "SamuraiErrante",
		Name = "Samurai Errante",
		IslandId = "Wano",
		MaxHealth = 900_000,
		YenReward = 95_000,
		KiReward = 7_500,
		RecommendedKi = 620_000,
		RespawnTime = 12,
		IsBoss = false,
		WalkSpeed = 15,
		Scale = 1.15,
		BodyColor = Color3.fromRGB(150, 52, 60),
	},
	{
		Id = "GuerreiroGlacial",
		Name = "Guerreiro Glacial",
		IslandId = "Pico",
		MaxHealth = 220_000,
		YenReward = 28_000,
		KiReward = 2_200,
		RecommendedKi = 140_000,
		RespawnTime = 12,
		IsBoss = false,
		WalkSpeed = 12,
		Scale = 1.3,
		BodyColor = Color3.fromRGB(170, 210, 240),
	},
	{
		Id = "SoldadoMare",
		Name = "Soldado da Maré",
		IslandId = "Forte",
		MaxHealth = 450_000,
		YenReward = 60_000,
		KiReward = 4_500,
		RecommendedKi = 300_000,
		RespawnTime = 12,
		IsBoss = false,
		WalkSpeed = 13,
		Scale = 1.2,
		BodyColor = Color3.fromRGB(240, 240, 250),
	},
	{
		Id = "BossAlmirante",
		Name = "Boss Almirante da Maré",
		IslandId = "Forte",
		MaxHealth = 12_000_000,
		YenReward = 1_600_000,
		KiReward = 90_000,
		RecommendedKi = 4_000_000,
		RespawnTime = 90,
		IsBoss = true,
		WalkSpeed = 9,
		Scale = 2.8,
		BodyColor = Color3.fromRGB(40, 70, 130),
	},
	{
		Id = "SentinelaCeleste",
		Name = "Sentinela Celeste",
		IslandId = "Jardins",
		MaxHealth = 1_000_000,
		YenReward = 130_000,
		KiReward = 10_000,
		RecommendedKi = 700_000,
		RespawnTime = 13,
		IsBoss = false,
		WalkSpeed = 13,
		Scale = 1.35,
		BodyColor = Color3.fromRGB(255, 240, 200),
	},
	{
		Id = "ForjadorMagma",
		Name = "Forjador de Magma",
		IslandId = "Caldeira",
		MaxHealth = 1_900_000,
		YenReward = 240_000,
		KiReward = 18_000,
		RecommendedKi = 1_200_000,
		RespawnTime = 14,
		IsBoss = false,
		WalkSpeed = 12,
		Scale = 1.45,
		BodyColor = Color3.fromRGB(200, 70, 40),
	},
	-- MAR: tubarões e o Boss Kraken (comportamento e golpes em SeaLifeConfig)
	{
		Id = "Tubarao",
		Name = "Tubarão-branco",
		IslandId = "Mar",
		MaxHealth = 3_000,
		YenReward = 420,
		KiReward = 45,
		RecommendedKi = 1_800,
		RespawnTime = 40,
		IsBoss = false,
		WalkSpeed = 0,
		Scale = 1.8,
		Reach = 10,
		BodyColor = Color3.fromRGB(92, 112, 130),
	},
	{
		Id = "BossKraken",
		Name = "KRAKEN, O TERROR DO ABISMO",
		IslandId = "Mar",
		MaxHealth = 25_000_000,
		YenReward = 4_000_000,
		KiReward = 200_000,
		RecommendedKi = 6_000_000,
		RespawnTime = 240,
		IsBoss = true,
		WalkSpeed = 0,
		Scale = 14,
		Reach = 66,
		BodyColor = Color3.fromRGB(112, 24, 28),
	},
} :: { Enemy }

-- Para trocar a roupa de alguém: abra o item no site do Roblox e copie o número do link para cá.
GameConfig.EnemySkins = {
	Cacador = {
		Blade = "Cutlass",
		SkinColor = Color3.fromRGB(204, 142, 105),
		IdleAnimation = 750781874, -- Pirate_Idle
		WalkAnimation = 750785693, -- Pirate Walk
		Items = { -- peças já usadas por outros inimigos, combinadas de outro jeito
			Head = 96378158776724,
			Shirt = 1993190167, -- Bandit +
			Pants = 8473029970,
			Hair = 8035045018, -- Spiky Brown Anime Hair
			Hat = 134830859388638,
		},
	},
	Bandido = {
		Blade = "Dagger",
		SkinColor = Color3.fromRGB(204, 142, 105),
		IdleAnimation = 750781874, -- Pirate_Idle
		WalkAnimation = 750785693, -- Pirate Walk
		Items = {
			Head = 96296240695607, -- Swaggy Anime Boy Smirk Face
			Shirt = 1993190167, -- Bandit +
			Pants = 1993185865, -- Bandit -
			Hair = 8035045018, -- Spiky Brown Anime Hair
		},
	},
	NinjaRenegado = {
		SkinColor = Color3.fromRGB(234, 184, 146),
		IdleAnimation = 656117400, -- Ninja_Idle
		WalkAnimation = 656118852, -- Ninja_Run
		Items = {
			Head = 83905868917193, -- fanged smirk red anime boy face
			Shirt = 5981949759, -- Ninja
			Pants = 5839114155, -- Ninja
			Hair = 11203098913, -- Spiky Anime Black Hair
			FaceAccessory = 5231192146, -- Black Mouth Mask
			Back = 10076288934, -- Dual Sheathed Back Katanas (Black)
		},
	},
	CapitaoEspiritual = {
		SkinColor = Color3.fromRGB(255, 221, 190),
		IdleAnimation = 657595757, -- Knight_Idle
		WalkAnimation = 657552124, -- Knight_Walk
		Items = {
			Head = 118500795911769, -- fanged smirk blue anime boy face
			Shirt = 101613121151124, -- Royal Emperor White Gold Suit
			Pants = 97080270281766, -- Royal White Gold Embroidery Pants
			Hair = 16070013526, -- Long Flowy Anime Hair w/ Bangs (White)
		},
	},
	BossImperador = {
		SkinColor = Color3.fromRGB(190, 130, 105),
		IdleAnimation = 616111295, -- SuperHero_Idle
		WalkAnimation = 616122287, -- SuperHero_Walk
		Items = {
			Head = 96378158776724, -- Serious Anime Face Glowing Orange Eye
			Shirt = 12124747023, -- Red Samurai Armor Top
			Pants = 12124768105, -- Red Samurai Armor Bottom
			Hair = 14282300628, -- Super Spikey Anime Hair (black)
			Hat = 14953378270, -- Gold Emperor Crown
			Back = 7550747484, -- Red Royal Cape
		},
	},
	Pirata = {
		Blade = "Cutlass",
		SkinColor = Color3.fromRGB(204, 142, 105),
		IdleAnimation = 750781874,
		WalkAnimation = 750785693,
		Items = {
			Head = 96296240695607, -- Swaggy Anime Boy Smirk Face
			Shirt = 7430050158, -- Pirate Shirt
			Pants = 7430053304, -- Pirate Pants
			Hair = 8035045018, -- Spiky Brown Anime Hair
			Hat = 16333714206, -- Pirate Hat
		},
	},
	GuardiaoSelva = {
		SkinColor = Color3.fromRGB(160, 104, 74),
		IdleAnimation = 656117400,
		WalkAnimation = 656118852,
		Items = {
			Head = 83905868917193, -- fanged smirk red anime boy face
			Shirt = 1388992532, -- Tribal
			Pants = 8473029970, -- tribal
			Hair = 11203098913, -- Spiky Anime Black Hair
			FaceAccessory = 129677237844140, -- Tribal Warrior Face Markings Red
		},
	},
	Gladiador = {
		SkinColor = Color3.fromRGB(196, 136, 100),
		IdleAnimation = 657595757,
		WalkAnimation = 657552124,
		Items = {
			Head = 96378158776724, -- Serious Anime Face Glowing Orange Eye
			Shirt = 1993190167, -- Bandit +
			Pants = 5840831803, -- Viking Pants
			Hat = 81220218121267, -- Gladiator Helmet
			Front = 135093713581151, -- Leather Brown Roman Gladiator Body Armor
		},
	},
	Saqueador = {
		SkinColor = Color3.fromRGB(178, 120, 84),
		IdleAnimation = 656117400,
		WalkAnimation = 656118852,
		Items = {
			Head = 83905868917193, -- fanged smirk red anime boy face
			Shirt = 127795334197205, -- Desert Warrior [+]
			Pants = 2784440540, -- desert warrior -
			Hat = 134830859388638, -- Turban
			FaceAccessory = 5231192146, -- Black Mouth Mask
		},
	},
	GuerreiroGlacial = {
		SkinColor = Color3.fromRGB(236, 206, 190),
		IdleAnimation = 657595757,
		WalkAnimation = 657552124,
		Items = {
			Head = 118500795911769, -- fanged smirk blue anime boy face
			Shirt = 17606802466, -- Viking Shirt
			Pants = 5840831803, -- Viking Pants
			Hair = 16070013526, -- Long Flowy Anime Hair w/ Bangs (White)
			Hat = 138473773575755, -- Viking Helmet
		},
	},
	SoldadoMare = {
		SkinColor = Color3.fromRGB(234, 184, 146),
		IdleAnimation = 657595757,
		WalkAnimation = 657552124,
		Items = {
			Head = 118500795911769, -- fanged smirk blue anime boy face
			Shirt = 101613121151124, -- Royal Emperor White Gold Suit
			Pants = 97080270281766, -- Royal White Gold Embroidery Pants
			Hair = 8035045018, -- Spiky Brown Anime Hair
			Hat = 117669487853458, -- Navy Captain Hat
		},
	},
	BossAlmirante = {
		SkinColor = Color3.fromRGB(224, 172, 136),
		IdleAnimation = 616111295,
		WalkAnimation = 616122287,
		Items = {
			Head = 96378158776724, -- Serious Anime Face Glowing Orange Eye
			Shirt = 101613121151124, -- Royal Emperor White Gold Suit
			Pants = 97080270281766, -- Royal White Gold Embroidery Pants
			Hair = 11203098913, -- Spiky Anime Black Hair
			Hat = 1098283, -- Navy Captain Hat (Roblox)
			Back = 7550747484, -- Red Royal Cape
		},
	},
	NinjaErrante = {
		SkinColor = Color3.fromRGB(234, 184, 146),
		IdleAnimation = 656117400,
		WalkAnimation = 656118852, -- Ninja_Run
		Items = {
			Head = 96378158776724, -- Serious Anime Face Glowing Orange Eye
			Shirt = 5981949759,
			Pants = 5839114155,
			Hair = 14282300628, -- Super Spikey Anime Hair (black)
			Back = 10076288934,
		},
	},
	SamuraiErrante = {
		SkinColor = Color3.fromRGB(224, 172, 136),
		IdleAnimation = 656117400,
		WalkAnimation = 656118852, -- Ninja_Run
		Items = {
			Head = 96378158776724, -- Serious Anime Face Glowing Orange Eye
			Shirt = 6238966041, -- White Samurai Robe
			Pants = 3905873202, -- Samurai Hakama with Haori
			Hair = 343584973,
			Hat = 6869986319, -- Devil Straw Samurai Hat
		},
	},
	SentinelaCeleste = {
		SkinColor = Color3.fromRGB(255, 226, 200),
		IdleAnimation = 657595757,
		WalkAnimation = 657552124,
		Items = {
			Head = 118500795911769, -- fanged smirk blue anime boy face
			Shirt = 101613121151124, -- Royal Emperor White Gold Suit
			Pants = 97080270281766, -- Royal White Gold Embroidery Pants
			Hair = 16070013526, -- Long Flowy Anime Hair w/ Bangs (White)
			Front = 133296010508998, -- Golden Sun Roman Gladiator Body Armor
		},
	},
	ForjadorMagma = {
		SkinColor = Color3.fromRGB(150, 84, 64),
		IdleAnimation = 616111295,
		WalkAnimation = 616122287,
		Items = {
			Head = 96378158776724, -- Serious Anime Face Glowing Orange Eye
			Shirt = 12124747023, -- Red Samurai Armor Top
			Pants = 8872131583, -- Lava Pants
			Hair = 14282300628, -- Super Spikey Anime Hair (black)
			Front = 114330838870900, -- Doom Bringer Armor (Lava)
		},
	},
} :: { [string]: EnemySkin }

-- Golpes oficiais do Roblox, alternados a cada ataque (o avatar do jogador pode ser R15 ou R6)
GameConfig.Animations = {
	AttackR15 = { 522635514, 522638767 }, -- R15 Sword Slash, R15 Sword Lunge
	AttackR6 = { 129967390, 129967478 }, -- Slash, Lunge
}

--------------------------------------------------------------------------------
-- TREINO DE KI (validado no servidor)
--------------------------------------------------------------------------------
GameConfig.Training = {
	BaseKiPerTrain = 1, -- Ki por treino antes dos multiplicadores
	TrainCooldown = 0.25, -- intervalo mínimo entre treinos aceitos (anti-autoclicker)
	AutoTrainInterval = 1.0, -- o Auto-Train treina sozinho a cada X segundos (no servidor)
	AutoTrainEfficiency = 0.5, -- o Auto-Train rende metade do clique manual
}

--------------------------------------------------------------------------------
-- COMBATE (validado no servidor)
--------------------------------------------------------------------------------
GameConfig.Combat = {
	AttackCooldown = 0.34, -- intervalo mínimo entre golpes aceitos (cada golpe da sequência tem o seu Time)
	AttackRange = 12, -- studs entre o jogador e o inimigo
	BaseDamage = 10,
	KiToDamage = 0.1, -- cada 10 de Ki soma 1 de dano
	SkillKey = Enum.KeyCode.E,
	SkillAltKey = Enum.KeyCode.Z,
	UltimateKey = Enum.KeyCode.R,
	AwakenKey = Enum.KeyCode.LeftControl, -- o Q é do dash (MoveConfig.Dash)
	CritChance = 0.12, -- 12% dos golpes e Skills são críticos (sorteio no servidor)
	CritMultiplier = 2.5,
	ChainReset = 1.2, -- segundos sem bater até a sequência voltar ao primeiro golpe
	HitStun = 0.45, -- segundos que o inimigo comum fica parado ao apanhar
	ComboWindow = 1.6, -- segundos sem acertar até o combo zerar
	ComboBonusPerHit = 0.03, -- +3% de dano por acerto no combo...
	ComboMaxBonus = 0.75, -- ...até +75% (25 acertos)
	AutoFarmInterval = 0.5, -- o Auto-Farm ataca o inimigo mais perto a cada X segundos
	AutoFarmRange = 40, -- raio de busca do Auto-Farm
	MaxDamagePerHit = 1e15, -- teto de segurança
}

--------------------------------------------------------------------------------
-- SEQUÊNCIA DE LUTA: é o combate normal do jogo, no clique (ou segurando). Todo jogador tem, com qualquer poder, sem
-- gastar fôlego e sem recarga de habilidade. O servidor conta a sequência e confere tempo, alcance e dano.
--------------------------------------------------------------------------------
export type Blow = {
	Name: string,
	Time: number, -- segundos até o próximo golpe poder sair
	Damage: number, -- dano do golpe x este valor (em cada soco)
	Hits: number, -- socos dentro do golpe
	Interval: number, -- segundos entre eles
	Delay: number, -- segundos até o primeiro soco bater
	Push: number, -- studs que o inimigo é jogado
	Radius: number, -- 0 = só o alvo; maior = explosão que pega todos em volta
}
GameConfig.Chain = {
	{ Name = "Direto", Time = 0.34, Damage = 1, Hits = 1, Interval = 0, Delay = 0, Push = 0, Radius = 0 },
	{ Name = "Cruzado", Time = 0.34, Damage = 1, Hits = 1, Interval = 0, Delay = 0, Push = 0, Radius = 0 },
	{ Name = "Gancho", Time = 0.4, Damage = 1.1, Hits = 1, Interval = 0, Delay = 0, Push = 0, Radius = 0 },
	{ Name = "Rajada", Time = 0.8, Damage = 0.35, Hits = 6, Interval = 0.11, Delay = 0, Push = 0, Radius = 0 },
	{ Name = "Ascendente", Time = 0.46, Damage = 1.4, Hits = 1, Interval = 0, Delay = 0, Push = 4, Radius = 0 },
	{ Name = "Punho Relâmpago", Time = 1.15, Damage = 3, Hits = 1, Interval = 0, Delay = 0.5, Push = 16, Radius = 14 },
} :: { Blow }

-- QUEDA (clicar no ar): mergulha até o chão e acerta quem estiver embaixo. Depois dela a sequência recomeça do primeiro golpe
GameConfig.Aerial = {
	MinHeight = 4, -- studs entre os pés e o chão
	MaxHeight = 70,
	Speed = 110, -- studs por segundo descendo
	Damage = 2.6, -- dano do golpe x este valor
	Radius = 10,
	Push = 9,
	Cooldown = 2.5,
	Forward = 5, -- cai um pouco à frente
}
-- FINALIZAÇÃO: do terceiro golpe da sequência em diante, inimigo comum com pouca vida cai num golpe só (nunca chefe nem jogador)
-- COMBATE NO AR: o quinto golpe lança o inimigo; pule atrás e clique
GameConfig.Aereo = {
	Lift = 13, Rise = 0.4, -- altura (studs) e segundos subindo
	Float = 0.75, HitFloat = 0.6, -- segundos parado no ar depois de subir e depois de cada golpe
	MaxTime = 2.8, MaxHits = 3, HitEvery = 0.28, HitDamage = 0.9, -- limites da sequência no ar
	SlamSpeed = 90, Gravity = 110,
	Down = 0.95, -- segundos caído antes de levantar
	Rest = 5, -- segundos até o mesmo inimigo poder ser lançado ou derrubado de novo
	Reach = 13,
	RivalLift = 62, RivalStun = 0.55, -- contra jogadores (PvP)
}
GameConfig.Finisher = { Life = 0.2, FromStep = 3, Delay = 0.34, Time = 0.8, Cooldown = 4 }

-- FÔLEGO (barra verde)
GameConfig.Stamina = {
	Max = 300,
	Regen = 34, -- por segundo
	RestDelay = 0.9, -- segundos parado de gastar até começar a voltar
	SprintCost = 24, -- por segundo correndo
	SprintSpeed = 1.65, -- a velocidade normal x este valor
	SprintMin = 20, -- fôlego mínimo para começar a correr
	SprintKey = Enum.KeyCode.LeftShift,
}

--------------------------------------------------------------------------------
-- DESPERTAR (tecla Ctrl): a energia enche ao acertar inimigos; cheia, libera 15 s de poder total
--------------------------------------------------------------------------------
GameConfig.Awakening = {
	MaxEnergy = 100,
	EnergyPerHit = 4, -- por golpe que acerta
	EnergyPerSkillHit = 3, -- por inimigo atingido pela Skill ou pelo golpe final
	Duration = 15, -- segundos
	Gear5Duration = 150,
	Long = { RastroSolar = 60, MolaRubra = 150, Umbral = 60, ArcoVoltaico = 150, Berserque = 60, Hipnose = 60, Estuario = 60, Trovoada = 100, Miragem = 100, Corvos = 100 } :: { [string]: number }, -- quem fica desperto por mais tempo
	BankaiSwap = 3.43, -- segundo da cena em que a espada selada e o uniforme viram os da Bankai
	AizenSwap = 3.25, -- segundo da cena do Aizen, com a tela escura, em que a roupa de capitão vira a branca
	TanjiroSwap = 1.07, -- segundo da cena do Tanjiro em que os olhos abrem e a marca aparece
	BankaiScene = 9.92, -- duração da cena do Ichigo (CenaBankai), a do arquivo do dono: o corpo fica parado e protegido durante ela
	Cenas = { Umbral = 9.92, Berserque = 6.25, Hipnose = 7.45, Estuario = 3.85 } :: { [string]: number }, -- cenas tiradas dos arquivos do dono (CenaBankai, CenaGuts, CenaAizen, CenaTanjiro): segundos de corpo parado e protegido
	AzulScene = 2.1, -- segundos da cena das chamas azuis do Shinra (CenaBansho.azul)
	Gear5Swap = 2.6, -- segundo da cena do Gear 5 em que a nuvem estoura e aparecem a roupa branca, o cabelo e a nuvem
	Gear5Scene = 8.4, -- duração da cena (CenaGear5): o corpo fica parado e protegido durante ela
	DamageMultiplier = 2, -- dano x2 enquanto desperto
	KiMultiplier = 2, -- treino x2 enquanto desperto
	UltimateCooldownMultiplier = 0.5, -- recarga do golpe final pela metade
}

-- segundos de Despertar de cada poder
function GameConfig.awakenTime(powerId: string): number
	return GameConfig.Awakening.Long[powerId] or GameConfig.Awakening.Duration
end

--------------------------------------------------------------------------------
-- GUARDIÕES DO DESPERTAR (Kakashi, Shisui e Ituchi): os modelos dos arquivos do dono do jogo. Vêm com a tecla Ctrl e ficam até o Despertar acabar; cada clique vira um
-- golpe deles. Scale = studs por medida do arquivo. Back = quanto o meio do corpo fica atrás do dono. Ride = o dono aparece na testa (só o desenho sobe).
-- Charge, Radius, Blast e Shock = a chegada (segundos, raio, dano e empurrão). Guard = quanto do dano passa
--------------------------------------------------------------------------------
export type Guardian = { Species: string, Name: string, Index: number, Scale: number, Height: number, Hover: number, Back: number, Ride: Vector3?, Lift: number, Zoom: { number }, Color: Color3, Pale: Color3,
	Charge: number, Radius: number, Blast: number, Shock: number, Reach: number, Half: number, Damage: number, Push: number, Every: number, Hit: number, Guard: number,
	Power: string?, Needs: string?, Time: number?, Toad: boolean? } -- Power = de quem ele é (sem dizer, o Id da lista); Needs = o atributo que o mantém em campo (sem dizer, "Awakened"); Time = quanto fica; Toad = é de carne e osso: cai do céu e anda aos pulos
GameConfig.Guardioes = {
	Trovoada = { Species = "GuardiaoKakashi", Name = "Guardião Celeste", Index = 13, Scale = 13.54, Height = 160.7, Hover = 0, Back = 16, Ride = Vector3.new(0, 11.45, -1.2), Lift = 108, Zoom = { 70, 205, 420 }, Color = Color3.fromRGB(60, 170, 235), Pale = Color3.fromRGB(196, 244, 255),
		Charge = 1.5, Radius = 60, Blast = 10, Shock = 28, Reach = 100, Half = 22, Damage = 4.6, Push = 18, Every = 1.25, Hit = 0.6, Guard = 0.36 }, -- 45 metros (1 stud = 0,28 m), como o guardião alado do Sasuke
	Miragem = { Species = "GuardiaoShisui", Name = "Guardião Esmeralda", Index = 14, Scale = 3.3, Height = 30, Hover = 0, Back = 15, Lift = 20, Zoom = { 34, 62, 150 }, Color = Color3.fromRGB(24, 190, 104), Pale = Color3.fromRGB(176, 255, 214),
		Charge = 1, Radius = 32, Blast = 9, Shock = 20, Reach = 54, Half = 14, Damage = 3.1, Push = 11, Every = 0.82, Hit = 0.38, Guard = 0.42 },
	Corvos = { Species = "GuardiaoItuchi", Name = "Guardião Rubro", Index = 15, Scale = 2.8, Height = 42, Hover = 0, Back = 17, Lift = 24, Zoom = { 38, 70, 170 }, Color = Color3.fromRGB(240, 84, 24), Pale = Color3.fromRGB(255, 206, 130),
		Charge = 1.1, Radius = 34, Blast = 10, Shock = 22, Reach = 58, Half = 15, Damage = 3.5, Push = 13, Every = 0.95, Hit = 0.45, Guard = 0.32 },
	Gamabunta = { Species = "Gamabunta", Name = "Gamabunta", Index = 0, Scale = 4.2, Height = 38, Hover = 0, Back = 4, Ride = Vector3.new(0, 9.7, -2.6), Lift = 30, Zoom = { 40, 74, 180 }, Color = Color3.fromRGB(226, 96, 78), Pale = Color3.fromRGB(236, 224, 200),
		Charge = 1.1, Radius = 42, Blast = 12, Shock = 26, Reach = 58, Half = 17, Damage = 3.8, Push = 18, Every = 1, Hit = 0.46, Guard = 0.36, Power = "Vendaval", Needs = "Sabio", Time = 45, Toad = true },
	Kurama = { Species = "Kurama", Name = "Kurama", Index = 17, Scale = 2.5, Height = 90, Hover = 0, Back = 52, Ride = Vector3.new(0, 25.2, -20), Lift = 65, Zoom = { 70, 330, 470 }, Color = Color3.fromRGB(255, 212, 74), Pale = Color3.fromRGB(255, 243, 180),
		Charge = 1.6, Radius = 60, Blast = 13, Shock = 28, Reach = 80, Half = 20, Damage = 5, Push = 20, Every = 1.15, Hit = 0.55, Guard = 0.32, Power = "Vendaval", Needs = "Rikudou", Time = 75 }, -- 53,5 metros do focinho à garupa (1 stud = 0,28 m): 70% do arquivo do dono, a pedido dele. O alcance da patada acompanha
} :: { [string]: Guardian }
function GameConfig.guardianGuard(owner: Instance): number
	local id = owner:GetAttribute("Guardiao")
	local g = if type(id) == "string" then GameConfig.Guardioes[id] else nil
	return if g then g.Guard else 1
end

--------------------------------------------------------------------------------
-- VIGIA DA TEMPESTADE (tecla C do ArcoVoltaico no Despertar): o gigante fica em campo e cada clique vira um corte de espada
--------------------------------------------------------------------------------
GameConfig.Vigia = {
	Time = 150, -- segundos em campo: 2 minutos e meio, o mesmo tempo do Despertar
	Fist = { Reach = 90, Half = 20, Damage = 3, Push = 18 }, -- sem as espadas o clique é soco: alcança menos, bate um pouco mais fraco e empurra mais
	Reach = 102, -- studs dos pés até onde as lâminas batem (VigiaAlado.Reach x Scale)
	Half = 16, -- studs para cada lado da linha das lâminas
	Damage = 4, -- cada corte = 4 socos
	Push = 9,
	Every = 1.25, -- segundos entre um corte e outro
	Hit = 0.62, -- do clique até a lâmina bater
	MaxHeight = 60,
	Arrive = 5.6, -- primeira vez em campo: segundos da chegada inteira (as costelas, ele crescendo, as asas) até a primeira batida
	Birth = 1.4, -- e em que segundo dela o gigante nasce
}
-- Golpes próprios dele, só com ele em campo (teclas 1 a 6). Mesmos campos do Arsenal, na medida de quem tem 45 metros:
-- Arc = leque a partir dos pés · Round e Supreme = círculo de raio Width, Range studs à frente · Lane = reta que corre a Speed
GameConfig.VigiaArsenal = {
	{ Id = "CruzTormenta", Name = "Cruz da Tormenta", Label = "Cruz", Key = Enum.KeyCode.One, Shape = "Arc", Color = Color3.fromRGB(178, 128, 255), Cooldown = 9, DamageMultiplier = 14, Range = 112, Width = 110, Speed = 0, Charge = 1.35, Push = 16 },
	{ Id = "PisadaTrovao", Name = "Pisada do Trovão", Label = "Pisada", Key = Enum.KeyCode.Two, Shape = "Round", Color = Color3.fromRGB(228, 206, 255), Cooldown = 12, DamageMultiplier = 14, Range = 8, Width = 50, Speed = 0, Charge = 1.05, Push = 26 },
	{ Id = "VendavalAsas", Name = "Vendaval das Asas", Label = "Asas", Key = Enum.KeyCode.Three, Shape = "Arc", Color = Color3.fromRGB(196, 186, 255), Cooldown = 14, DamageMultiplier = 8, Range = 132, Width = 90, Speed = 0, Charge = 0.9, Push = 60 },
	{ Id = "LancaRelampago", Name = "Lança Relâmpago", Label = "Lança", Key = Enum.KeyCode.Four, Shape = "Lane", Color = Color3.fromRGB(150, 110, 255), Cooldown = 13, DamageMultiplier = 20, Range = 232, Width = 10, Speed = 271, Charge = 1.5, Push = 14 },
	{ Id = "MergulhoAlado", Name = "Mergulho Alado", Label = "Mergulho", Key = Enum.KeyCode.Five, Shape = "Round", Color = Color3.fromRGB(206, 120, 255), Cooldown = 18, DamageMultiplier = 22, Range = 145, Width = 38, Speed = 0, Charge = 2.2, Push = 28 },
	{ Id = "JuizoTempestade", Name = "Juízo da Tempestade", Label = "Juízo", Key = Enum.KeyCode.Six, Shape = "Supreme", Color = Color3.fromRGB(240, 226, 255), Cooldown = 60, DamageMultiplier = 45, Range = 110, Width = 55, Speed = 0, Charge = 4, Push = 34 },
} :: { TitanArt }
-- Tecla 7: pega e guarda as espadas. Não é golpe: não dá dano. Ele chega de mãos vazias
GameConfig.VigiaLaminas = { Id = "LaminasTormenta", Name = "Espadas da Tormenta", Label = "Espadas", Key = Enum.KeyCode.Seven, Color = Color3.fromRGB(196, 140, 255), Cooldown = 1.2 }

--------------------------------------------------------------------------------
-- ATAQUE DO BOSS (pancada no chão com aviso: círculo vermelho e depois onda que empurra)
--------------------------------------------------------------------------------
GameConfig.BossSlam = {
	Interval = 7, -- segundos entre pancadas
	Warning = 1.4, -- tempo do círculo de aviso
	Radius = 28, -- studs
	Knockback = 90, -- velocidade do empurrão
}

--------------------------------------------------------------------------------
-- GACHA (roleta de poderes)
--------------------------------------------------------------------------------
GameConfig.Gacha = {
	SpinCost = 500, -- Ienes por giro
	SpinCooldown = 1.5, -- segundos entre giros
	AnnounceFromRarity = "Lendário", -- anuncia no chat do servidor a partir desta raridade
}

--------------------------------------------------------------------------------
-- REBIRTH (custo progressivo em Ki; zera Ki e Ienes, mantém poderes e ilhas)
--------------------------------------------------------------------------------
GameConfig.Rebirth = {
	BaseKiCost = 10_000, -- custo do 1º Rebirth
	CostGrowth = 2.5, -- cada Rebirth custa 2,5x o anterior
	MultiplierPerRebirth = 0.5, -- cada Rebirth soma +50% em Ki e dano
	Cooldown = 3,
}

-- Custo em Ki do próximo Rebirth para quem já tem `rebirths`.
function GameConfig.getRebirthCost(rebirths: number): number
	local r = GameConfig.Rebirth
	return math.floor(r.BaseKiCost * (r.CostGrowth ^ rebirths))
end

-- Multiplicador total de quem tem `rebirths`.
function GameConfig.getRebirthMultiplier(rebirths: number): number
	return 1 + rebirths * GameConfig.Rebirth.MultiplierPerRebirth
end

GameConfig.Arsenal = {
	{ Id = "CorteColossal", Name = "Corte Colossal", Label = "Colossal", Key = Enum.KeyCode.One, Shape = "Arc", Color = Color3.fromRGB(96, 140, 255), Cooldown = 9, DamageMultiplier = 26, Range = 150, Width = 150, Speed = 0, Charge = 0.95, Push = 16 },
	{ Id = "ImpactoTerrestre", Name = "Impacto Terrestre", Label = "Terra", Key = Enum.KeyCode.Two, Shape = "Round", Color = Color3.fromRGB(214, 160, 90), Cooldown = 14, DamageMultiplier = 30, Range = 20, Width = 68, Speed = 0, Charge = 1.15, Push = 24 },
	{ Id = "CorteHorizontal", Name = "Corte Horizontal", Label = "Horizontal", Key = Enum.KeyCode.Three, Shape = "Lane", Color = Color3.fromRGB(110, 200, 255), Cooldown = 11, DamageMultiplier = 22, Range = 260, Width = 46, Speed = 190, Charge = 0.9, Push = 14 },
	{ Id = "CorteVertical", Name = "Corte Vertical", Label = "Vertical", Key = Enum.KeyCode.Four, Shape = "Lane", Color = Color3.fromRGB(150, 130, 255), Cooldown = 11, DamageMultiplier = 34, Range = 290, Width = 14, Speed = 320, Charge = 1.05, Push = 10 },
	{ Id = "Investida", Name = "Investida do Sussanô", Label = "Investida", Key = Enum.KeyCode.Five, Shape = "Dash", Color = Color3.fromRGB(255, 190, 90), Cooldown = 13, DamageMultiplier = 26, Range = 80, Width = 34, Speed = 100, Charge = 0.65, Push = 20 },
	{ Id = "GolpeSupremo", Name = "Golpe Supremo", Label = "Supremo", Key = Enum.KeyCode.Six, Shape = "Supreme", Color = Color3.fromRGB(255, 214, 120), Cooldown = 60, DamageMultiplier = 70, Range = 80, Width = 100, Speed = 0, Charge = 4, Push = 34 },
} :: { TitanArt }

-- PvP opcional (regras em ServerScriptService.Duelo): só entre quem ligou no Menu
GameConfig.Pvp = {
	Share = 0.009, -- parte da vida por ponto de DamageMultiplier (x30 = 27%)
	MinShare = 0.03, MaxShare = 0.38,
	BurstShare = 0.55, BurstTime = 2.5, -- limite de vida perdida em poucos segundos
	StunFactor = 0.35, -- quanto do tempo de atordoar vale contra jogadores
	LeaveTime = 8, -- segundos sem lutar para poder desligar
}

--------------------------------------------------------------------------------
-- DADOS SALVOS
--------------------------------------------------------------------------------
GameConfig.DataStoreName = "AnimeLegacySimulator_v1"
GameConfig.AutoSaveInterval = 120 -- segundos

--------------------------------------------------------------------------------
-- BUSCAS (índices montados uma vez)
--------------------------------------------------------------------------------
local powersById: { [string]: Power } = {}
for _, p in ipairs(GameConfig.Powers) do
	powersById[p.Id] = p
end
local enemiesById: { [string]: Enemy } = {}
for _, e in ipairs(GameConfig.Enemies) do
	enemiesById[e.Id] = e
end
local islandsById: { [string]: Island } = {}
for _, i in ipairs(GameConfig.Islands) do
	islandsById[i.Id] = i
end

function GameConfig.getPower(id: string): Power?
	return powersById[id]
end

-- as cores de luta agora: antes do Despertar valem as de CorNormal, se o lutador tiver
function GameConfig.cores(power: Power, awake: boolean): (Color3, Color3)
	local plain = power.CorNormal
	if plain and not awake then
		return plain[1], plain[2]
	end
	return power.AuraColor, power.SecondaryColor or power.AuraColor
end

-- os poderes que todo jogador já tem
function GameConfig.freePowers(): { [string]: boolean }
	local list = { [GameConfig.DefaultPowerId] = true }
	for _, p in ipairs(GameConfig.Powers) do
		if p.Free then
			list[p.Id] = true
		end
	end
	return list
end

function GameConfig.getEnemy(id: string): Enemy?
	return enemiesById[id]
end

-- do centro do inimigo até a borda: os golpes medem o alcance até aqui
function GameConfig.reachOf(enemy: Enemy): number
	return enemy.Reach or 2 * enemy.Scale
end

-- bônus de treino do lugar onde o jogador está (mar aberto e cidade: 1)
function GameConfig.kiMultiplierAt(id: string): number
	local place: any = islandsById[id] or SeaConfig.get(id)
	return if place then place.KiMultiplier else 1
end

function GameConfig.getIsland(id: string): Island?
	return islandsById[id]
end

--------------------------------------------------------------------------------
-- VALIDAÇÃO (o servidor chama ao iniciar; devolve a lista de problemas)
--------------------------------------------------------------------------------
function GameConfig.validate(): { string }
	local problems = {}
	local total = 0
	for _, a in ipairs(table.move(GameConfig.VigiaArsenal, 1, #GameConfig.VigiaArsenal, #GameConfig.Arsenal + 1, table.clone(GameConfig.Arsenal))) do
		if a.Cooldown <= 0 or a.Range <= 0 or a.Width <= 0 or a.Charge <= 0 or ((a.Shape == "Lane" or a.Shape == "Dash") and a.Speed <= 0) then
			table.insert(problems, "Golpe de gigante inválido: " .. a.Id)
		end
	end
	for _, p in ipairs(GameConfig.Powers) do
		total += p.Chance
		if p.Chance <= 0 and not p.Free then
			table.insert(problems, "Poder " .. p.Id .. " com chance <= 0")
		end
		if not GameConfig.Rarities[p.Rarity] then
			table.insert(problems, "Poder " .. p.Id .. " com raridade desconhecida: " .. p.Rarity)
		end
		if not p.SemGolpes and (p.UltimateCooldown <= 0 or p.UltimateLength <= 0 or p.UltimateWidth <= 0) then
			table.insert(problems, "Poder " .. p.Id .. " com golpe final inválido")
		end
		for _, t in ipairs(p.Techniques or {}) do
			if t.Cooldown <= 0 or (t.Radius <= 0 and t.Kind ~= "Eye") or (t.Kind == "Repel" and t.Speed <= 0) or ((t.Kind == "Wall" or t.Kind == "Wave" or t.Kind == "Twin" or t.Kind == "Shades") and t.Speed <= 0)
				or ((t.Kind == "Counter" or t.Kind == "Gaze" or t.Kind == "Legion" or t.Kind == "Commander" or t.Kind == "Siege") and t.Duration <= 0)
				or ((t.Kind == "Domain" or t.Kind == "Reign" or t.Kind == "Titan" or t.Kind == "Wave" or t.Kind == "Shades" or t.Kind == "Drain") and (t.Duration <= 0 or t.TickInterval <= 0)) then
				table.insert(problems, "Poder " .. p.Id .. " com técnica inválida: " .. t.Id)
			end
		end
		if p.SkillCooldown <= 0 then
			table.insert(problems, "Poder " .. p.Id .. " com SkillCooldown <= 0")
		end
	end
	if math.abs(total - 100) > 1e-6 then
		table.insert(problems, string.format("As chances dos poderes somam %.4f (precisam somar 100)", total))
	end
	if not powersById[GameConfig.DefaultPowerId] then
		table.insert(problems, "DefaultPowerId não existe em Powers: " .. GameConfig.DefaultPowerId)
	end
	for _, e in ipairs(GameConfig.Enemies) do
		if e.IslandId ~= "Mar" and not islandsById[e.IslandId] and not SeaConfig.get(e.IslandId) then
			table.insert(problems, "Inimigo " .. e.Id .. " aponta para ilha inexistente: " .. e.IslandId)
		end
		if e.MaxHealth <= 0 or e.RespawnTime <= 0 then
			table.insert(problems, "Inimigo " .. e.Id .. " com vida ou respawn inválidos")
		end
	end
	local seen = {}
	for _, list in ipairs({ GameConfig.Powers, GameConfig.Enemies, GameConfig.Islands } :: { { any } }) do
		for _, entry in ipairs(list) do
			if seen[entry.Id] then
				table.insert(problems, "Id repetido: " .. entry.Id)
			end
			seen[entry.Id] = true
		end
	end
	return problems
end

return GameConfig
