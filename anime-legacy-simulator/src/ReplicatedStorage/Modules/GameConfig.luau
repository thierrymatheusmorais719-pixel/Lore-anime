--!strict
-- GameConfig (ModuleScript) — ReplicatedStorage > Modules > GameConfig
-- Tabela central do Anime Legacy Simulator. Servidor e cliente leem daqui.
-- Para adicionar um poder, inimigo ou ilha: acrescente uma entrada na tabela correspondente.
-- O servidor confere a tabela ao iniciar (GameConfig.validate) e avisa no Output se algo estiver errado.

local GameConfig = {}

--------------------------------------------------------------------------------
-- TIPOS
--------------------------------------------------------------------------------
export type Rarity = "Comum" | "Raro" | "Épico" | "Lendário" | "Mítico"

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
}

export type Enemy = {
	Id: string,
	Name: string,
	IslandId: string,
	MaxHealth: number,
	YenReward: number,
	KiReward: number, -- Ki bônus por derrotar
	RecommendedKi: number,
	RespawnTime: number, -- segundos
	IsBoss: boolean,
	WalkSpeed: number,
	Scale: number, -- tamanho do modelo gerado quando não há template
	BodyColor: Color3,
}

export type Island = {
	Id: string,
	Name: string,
	Order: number,
	RebirthsRequired: number, -- Rebirths mínimos para entrar
	YenCost: number, -- Ienes para desbloquear (uma vez)
	KiMultiplier: number, -- bônus de treino nesta ilha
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
		Chance = 60,
		KiMultiplier = 1.0,
		AuraColor = Color3.fromRGB(235, 235, 235),
		SkillName = "Explosão de Ki",
		SkillCooldown = 8,
		SkillDamageMultiplier = 3,
		SkillRadius = 12,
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
	},
} :: { Power }

-- Poder dado a todo jogador novo (precisa existir em Powers).
GameConfig.DefaultPowerId = "AuraIniciante"

--------------------------------------------------------------------------------
-- ILHAS (desbloqueadas por Rebirths + Ienes). A primeira é sempre liberada.
--------------------------------------------------------------------------------
GameConfig.Islands = {
	{ Id = "Vila", Name = "Vila Inicial", Order = 1, RebirthsRequired = 0, YenCost = 0, KiMultiplier = 1 },
	{ Id = "Floresta", Name = "Floresta Ninja", Order = 2, RebirthsRequired = 1, YenCost = 25_000, KiMultiplier = 2 },
	{ Id = "Templo", Name = "Templo Espiritual", Order = 3, RebirthsRequired = 3, YenCost = 500_000, KiMultiplier = 4 },
	{ Id = "Palacio", Name = "Palácio Imperial", Order = 4, RebirthsRequired = 6, YenCost = 10_000_000, KiMultiplier = 8 },
} :: { Island }

--------------------------------------------------------------------------------
-- INIMIGOS E BOSSES
-- O modelo vem de ServerStorage > EnemyTemplates > [Id]; sem template, o servidor monta um boneco simples.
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
} :: { Enemy }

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
	AttackCooldown = 0.35, -- intervalo mínimo entre golpes aceitos
	AttackRange = 12, -- studs entre o jogador e o inimigo
	BaseDamage = 10,
	KiToDamage = 0.1, -- cada 10 de Ki soma 1 de dano
	SkillKey = Enum.KeyCode.E,
	SkillAltKey = Enum.KeyCode.F,
	AutoFarmInterval = 0.5, -- o Auto-Farm ataca o inimigo mais perto a cada X segundos
	AutoFarmRange = 40, -- raio de busca do Auto-Farm
	MaxDamagePerHit = 1e15, -- teto de segurança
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

--------------------------------------------------------------------------------
-- SONS (caminhos internos do Roblox, existem em qualquer Studio).
-- Troque por "rbxassetid://SEU_ID" para usar seus próprios sons.
--------------------------------------------------------------------------------
GameConfig.Sounds = {
	Hit = "rbxasset://sounds/swordslash.wav",
	Skill = "rbxasset://sounds/swordlunge.wav",
	Train = "rbxasset://sounds/electronicpingshort.wav",
	Spin = "rbxasset://sounds/electronicpingshort.wav",
	Rebirth = "rbxasset://sounds/electronicpingshort.wav",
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

function GameConfig.getEnemy(id: string): Enemy?
	return enemiesById[id]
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
	for _, p in ipairs(GameConfig.Powers) do
		total += p.Chance
		if p.Chance <= 0 then
			table.insert(problems, "Poder " .. p.Id .. " com chance <= 0")
		end
		if not GameConfig.Rarities[p.Rarity] then
			table.insert(problems, "Poder " .. p.Id .. " com raridade desconhecida: " .. p.Rarity)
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
		if not islandsById[e.IslandId] then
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
