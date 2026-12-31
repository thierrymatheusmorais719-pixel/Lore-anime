--!strict
-- CombatAndTrainServer (Script) — ServerScriptService > Combat > CombatAndTrainServer
-- * Treino de Ki (clique e Auto-Train), com cooldown por jogador no servidor.
-- * Inimigos: nascem nas Parts de Workspace.Islands.<Ilha>.EnemySpawns (atributo EnemyId), andam perto do ponto de
--   nascimento, perseguem jogadores próximos, morrem e renascem depois de RespawnTime.
-- * Luta (AttackRequest): sequência de golpes do GameConfig.Chain, com ou sem alvo e Skill em área (SkillRequest): distância, cooldown e dano calculados AQUI.
-- * Auto-Farm: o servidor ataca o inimigo mais perto dentro do alcance; o cliente só anda até ele.
-- * Combo (bônus de dano por acertos seguidos), Crítico (sorteado aqui), Energia + Despertar (tecla Ctrl),
--   Golpe Final (tecla R: raio em linha) e a pancada do boss com aviso. Tudo calculado no servidor.
-- * Poder Infinito Celeste: Véu Infinito (inimigos param antes de encostar), atração, repulsão e domínio.
-- O cliente nunca diz quanto dano deu nem quanto Ki ganhou: ele só pede a ação.

local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local FantasyUi = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FantasyUi"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
local Queda = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Queda"))
local EnemySkin = require(script.Parent:WaitForChild("EnemySkin"))

local ArtesGuerra = require(script.Parent:WaitForChild("ArtesGuerra"))
local Tripulacao = require(script.Parent:WaitForChild("Tripulacao"))
local Duelo = require(script.Parent:WaitForChild("Duelo"))
local Linha = require(ServerScriptService:WaitForChild("Combat"):WaitForChild("Linha"))
local Aereo = require(script.Parent:WaitForChild("Aereo"))
local Reacoes = require(script.Parent:WaitForChild("Reacoes"))
local Bencao = require(script.Parent:WaitForChild("Bencao"))
local Guarda = require(script.Parent:WaitForChild("Guarda"))
local Elementos = require(script.Parent:WaitForChild("Elementos"))
local Vigia = require(script.Parent:WaitForChild("VigiaCampo"))
local Imperfeito = require(script.Parent:WaitForChild("ImperfeitoCampo"))
local Guardiao = require(script.Parent:WaitForChild("GuardiaoCampo"))
local Sabio = require(script.Parent:WaitForChild("SabioCampo"))
local RoupaSabio = require(script.Parent:WaitForChild("RoupaSabio"))
local Carga = require(script.Parent:WaitForChild("Carga"))
local CargaConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CargaConfig"))
local Stamina = require(script.Parent:WaitForChild("Stamina"))
local Legiao = require(script.Parent:WaitForChild("Legiao"))
local PowerConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PowerConfig"))
local Hitbox = require(script.Parent:WaitForChild("Hitbox"))
local Crateras = require(ServerScriptService:WaitForChild("World"):WaitForChild("Crateras"))
local StatusEffect = require(script.Parent:WaitForChild("StatusEffect"))
local MoveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MoveConfig"))
local Feras = require(script.Parent:WaitForChild("Feras"))
local Montaria = require(script.Parent:WaitForChild("Montaria"))
local FoxBoss = require(ServerScriptService:WaitForChild("Combat"):WaitForChild("FoxBoss"))
local SeaCreatures = require(ServerScriptService:WaitForChild("World"):WaitForChild("Sea"):WaitForChild("SeaCreatures"))

local TrainRequest = DataManager.remote("TrainRequest", "RemoteEvent") :: RemoteEvent
local AttackRequest = DataManager.remote("AttackRequest", "RemoteEvent") :: RemoteEvent
local SkillRequest = DataManager.remote("SkillRequest", "RemoteEvent") :: RemoteEvent
local SetAutoTrain = DataManager.remote("SetAutoTrain", "RemoteEvent") :: RemoteEvent
local SetAutoFarm = DataManager.remote("SetAutoFarm", "RemoteEvent") :: RemoteEvent
local DamageIndicator = DataManager.remote("DamageIndicator", "RemoteEvent") :: RemoteEvent
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent
local AwakenRequest = DataManager.remote("AwakenRequest", "RemoteEvent") :: RemoteEvent
local UltimateRequest = DataManager.remote("UltimateRequest", "RemoteEvent") :: RemoteEvent
local TechniqueRequest = DataManager.remote("TechniqueRequest", "RemoteEvent") :: RemoteEvent
local CrewEffect = DataManager.remote("CrewEffect", "RemoteEvent") :: RemoteEvent -- efeitos da Tripulação e do aviso de golpe
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local rng = Random.new()

local Training = GameConfig.Training
local Combat = GameConfig.Combat
local Awakening = GameConfig.Awakening
local BossSlam = GameConfig.BossSlam

--------------------------------------------------------------------------------
-- ESTADO DE COMBATE POR JOGADOR (combo, energia, despertar, golpe final)
-- Publicado em Attributes do Player para a HUD: Combo, Energy, Awakened, AwakenedUntil, UltimateReadyAt
--------------------------------------------------------------------------------
type Fighter = { combo: number, lastHitAt: number, energy: number, awakenUntil: number, ultReadyAt: number, vigia: boolean }
local fighters: { [Player]: Fighter } = {}

local function fighter(player: Player): Fighter
	local f = fighters[player]
	if not f then
		f = { combo = 0, lastHitAt = 0, energy = 0, awakenUntil = 0, ultReadyAt = 0, vigia = false }
		fighters[player] = f
	end
	return f
end

local function isAwakened(player: Player): boolean
	local f = fighters[player]
	return f ~= nil and os.clock() < f.awakenUntil
end

-- Multiplicador do momento: combo (antes deste acerto) e despertar
local function momentMultiplier(player: Player): number
	local f = fighter(player)
	local combo = (os.clock() - f.lastHitAt <= Combat.ComboWindow) and f.combo or 0
	local bonus = math.min(combo * Combat.ComboBonusPerHit, Combat.ComboMaxBonus)
	local data = DataManager.get(player)
	return (1 + bonus) * (isAwakened(player) and Awakening.DamageMultiplier or 1) * ArtesGuerra.eyeBonus(player, data and data.EquippedPower) * Sabio.bonus(player) * Bencao.power(player)
end

-- Registra uma ação que acertou: soma o combo e a energia (a energia não enche durante o despertar)
local function registerHit(player: Player, energy: number)
	local f = fighter(player)
	local now = os.clock()
	if now - f.lastHitAt > Combat.ComboWindow then
		f.combo = 0
	end
	f.combo += 1
	f.lastHitAt = now
	player:SetAttribute("Combo", f.combo)
	DataManager.record(player, "Combo", f.combo)
	local clock = workspace:GetServerTimeNow()
	if clock - ((player:GetAttribute("FightAt") or 0) :: number) > 1 then
		player:SetAttribute("FightAt", clock) -- a música de combate acompanha esta hora
	end
	-- o Shinra desperto continua juntando energia: a barra cheia outra vez chama o segundo Despertar
	local second = player:GetAttribute("EquippedPower") == GameConfig.Banshoman.Power and player:GetAttribute(GameConfig.Banshoman.Attribute) ~= true
	if (not isAwakened(player) or second) and energy > 0 then
		f.energy = math.min(Awakening.MaxEnergy, f.energy + energy)
		player:SetAttribute("Energy", f.energy)
	end
end

--------------------------------------------------------------------------------
-- UTILIDADES
--------------------------------------------------------------------------------
local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Ilha em que o jogador está (definida pelo GachaAndRebirthServer ao viajar).
local function currentIsland(player: Player): string
	local id = player:GetAttribute("CurrentIsland")
	return type(id) == "string" and id or GameConfig.Islands[1].Id
end

-- `physical` = soco (Força); sem ele, poder (Espírito)
local function hitDamage(player: Player, physical: boolean?): number
	local data = DataManager.get(player)
	if not data then
		return 0
	end
	local powerMult, rebirthMult = DataManager.multipliers(player)
	local dmg = (Combat.BaseDamage + data.Ki * Combat.KiToDamage) * powerMult * rebirthMult * DataManager.statDamage(player, physical == true) * Legiao.bonus(player)
	return math.clamp(math.floor(dmg), 1, Combat.MaxDamagePerHit)
end

--------------------------------------------------------------------------------
-- TREINO DE KI
--------------------------------------------------------------------------------
local lastTrain: { [Player]: number } = {}
local lastAutoTrain: { [Player]: number } = {}

local function kiPerTrain(player: Player): number
	local powerMult, rebirthMult = DataManager.multipliers(player)
	local awake = isAwakened(player) and Awakening.KiMultiplier or 1
	return Training.BaseKiPerTrain * powerMult * rebirthMult * GameConfig.kiMultiplierAt(currentIsland(player)) * awake
end

TrainRequest.OnServerEvent:Connect(function(player: Player)
	if not RemoteGuard.allow(player, "TrainRequest") then
		return
	end
	if not DataManager.get(player) then
		return
	end
	local now = os.clock()
	if now - (lastTrain[player] or 0) < Training.TrainCooldown then
		return -- autoclicker: pedidos rápidos demais são ignorados
	end
	lastTrain[player] = now
	DataManager.addKi(player, kiPerTrain(player))
end)

SetAutoTrain.OnServerEvent:Connect(function(player: Player, enabled: any)
	if not RemoteGuard.allow(player, "SetAutoTrain", enabled) then
		return
	end
	if type(enabled) ~= "boolean" then
		return
	end
	player:SetAttribute("AutoTrain", enabled)
end)

SetAutoFarm.OnServerEvent:Connect(function(player: Player, enabled: any)
	if not RemoteGuard.allow(player, "SetAutoFarm", enabled) then
		return
	end
	if type(enabled) ~= "boolean" then
		return
	end
	player:SetAttribute("AutoFarm", enabled)
end)

--------------------------------------------------------------------------------
-- INIMIGOS
--------------------------------------------------------------------------------
type EnemyState = {
	config: GameConfig.Enemy,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	spawnPart: BasePart,
	health: number,
	alive: boolean,
	damageBy: { [Player]: number },
	nextThink: number,
	healthFill: Frame?,
	healthText: TextLabel?,
	nextSlam: number, -- (bosses) próxima pancada
	enraged: boolean, -- (bosses) abaixo de 50% de vida
	aloft: any?, -- voando depois de ser lançado (módulo Aereo)
	heldUntil: number, -- preso (puxado, empurrado ou dentro de um domínio) até este instante
	moveId: number, -- só o último empurrão/puxão vale
	nextRipple: number, -- próxima onda do Véu Infinito
	asleep: boolean, -- sem ninguém por perto: não pensa nem usa física
	nextLook: number, -- próxima vez que confere se tem alguém por perto
	nextSwing: number, -- próximo golpe em jogador
	slow: number?, -- veneno e gelo
}

local enemiesFolder = workspace:FindFirstChild("Enemies")
if not enemiesFolder then
	local f = Instance.new("Folder")
	f.Name = "Enemies"
	f.Parent = workspace
	enemiesFolder = f
end

local enemies: { [Model]: EnemyState } = {}

local function makeHealthGui(state: EnemyState)
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthGui"
	gui.Size = UDim2.fromOffset(state.config.IsBoss and 260 or 150, state.config.IsBoss and 52 or 40)
	gui.StudsOffset = Vector3.new(0, 4.1 * state.config.Scale + 0.6, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = state.config.IsBoss and 250 or 90
	gui.Adornee = state.root
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0.5, 0)
	name.BackgroundTransparency = 1
	name.Font = FantasyUi.FONT
	name.TextScaled = true
	name.TextColor3 = state.config.IsBoss and Color3.fromRGB(255, 200, 60) or Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.2
	name.Text = state.config.Name
	name.Parent = gui
	local bar = Instance.new("Frame")
	bar.Position = UDim2.new(0, 4, 0.56, 0)
	bar.Size = UDim2.new(1, -8, 0.34, 0)
	bar.BorderSizePixel = 0
	FantasyUi.corner(bar, 4)
	bar.BackgroundColor3 = FantasyUi.C.deep
	FantasyUi.gild(bar, if state.config.IsBoss then 2.5 else 1.5)
	bar.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = state.config.IsBoss and Color3.fromRGB(230, 50, 70) or Color3.fromRGB(90, 220, 90)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	FantasyUi.corner(fill, 4)
	FantasyUi.gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 140))
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = FantasyUi.BODY
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.3
	text.ZIndex = 2
	text.Parent = bar
	gui.Parent = state.model
	state.healthFill = fill
	state.healthText = text
end

local function updateHealthGui(state: EnemyState)
	local frac = math.clamp(state.health / state.config.MaxHealth, 0, 1)
	if state.config.IsBoss then
		state.model:SetAttribute("Life", frac) -- barra de chefe na HUD
	end
	if state.healthFill then
		state.healthFill.Size = UDim2.fromScale(frac, 1)
	end
	if state.healthText then
		state.healthText.Text = DataManager.format(state.health) .. " / " .. DataManager.format(state.config.MaxHealth)
	end
end

local function spawnEnemy(spawnPart: BasePart, config: GameConfig.Enemy)
	local templates = ServerStorage:FindFirstChild("EnemyTemplates")
	local template = templates and templates:FindFirstChild(config.Id)
	local model: Model
	local beast = Feras.of(config) -- lobos, tigres e ursos
	local sea = SeaCreatures.is(config) -- tubarões e Kraken: corpo e cérebro próprios
	if sea then
		model = SeaCreatures.create(config, spawnPart.Position)
	elseif beast then
		model = Feras.create(config)
	elseif template and template:IsA("Model") and template:FindFirstChildOfClass("Humanoid") and template:FindFirstChild("HumanoidRootPart") then
		model = template:Clone() :: Model -- rig pronto (feito no Rig Builder)
	else
		model = EnemySkin.create(config) -- avatar R15 do Roblox (espera carregar na 1ª vez)
	end
	model.Name = config.Id
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	-- a vida "de verdade" fica no servidor (state.health); o Humanoid fica sempre cheio e não recebe dano
	hum.MaxHealth = 100
	hum.Health = 100
	hum.WalkSpeed = config.WalkSpeed
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.BreakJointsOnDeath = false
	model:SetAttribute("EnemyId", config.Id)
	model:SetAttribute("IsBoss", config.IsBoss)
	model:SetAttribute("Alive", true)
	if not sea then
		model:PivotTo(spawnPart.CFrame * CFrame.new(0, 3 * config.Scale, 0))
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- com StreamingEnabled, inimigo e boss existem sempre na tela de todos
	model.Parent = enemiesFolder
	if not sea then
		if not beast then
			EnemySkin.animate(model, config)
		end
		-- física do inimigo fica com o servidor (o cliente não consegue mover/teleportar o NPC)
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	local state: EnemyState = {
		config = config,
		model = model,
		humanoid = hum,
		root = root,
		spawnPart = spawnPart,
		health = config.MaxHealth,
		alive = true,
		damageBy = {},
		nextThink = 0,
		healthFill = nil,
		healthText = nil,
		nextSlam = os.clock() + BossSlam.Interval,
		enraged = false,
		heldUntil = 0,
		moveId = 0,
		nextRipple = 0,
		asleep = false,
		nextLook = 0,
		nextSwing = 0,
		slow = nil,
	}
	enemies[model] = state
	if not (sea and config.IsBoss) then -- a vida do Kraken aparece na barra grande do topo da tela
		makeHealthGui(state)
	end
	updateHealthGui(state)
end

local function killEnemy(state: EnemyState, from: Vector3?, heavy: boolean?)
	state.alive = false
	local person = state.model:FindFirstChild("UpperTorso") ~= nil and not Feras.of(state.config) and not SeaCreatures.is(state.config)
	if person then -- o jeito de cair vai antes do aviso, para todos verem a mesma queda (o QuedaClient anima)
		state.model:SetAttribute("Fall", if state.config.IsBoss then "Chefe" else Queda.choose(state.root.CFrame, from, heavy == true, rng:NextInteger(1, 1000)))
		task.spawn(Queda.settle, state.model)
	end
	state.model:SetAttribute("Alive", false)
	StatusEffect.clear(state)
	-- recompensa: quem deu pelo menos 10% da vida ganha a recompensa inteira (justo em grupo)
	-- (ShareByDamage: a recompensa é dividida na proporção do dano de cada um)
	local threshold = state.config.MaxHealth * 0.1
	local shares = if state.config.ShareByDamage then FoxBoss.shares(state.damageBy) else nil
	for player, dealt in pairs(state.damageBy) do
		local share = if shares then shares[player] else 1
		if player.Parent and share and (shares or dealt >= threshold) and DataManager.get(player) then
			local _, rebirthMult = DataManager.multipliers(player)
			rebirthMult *= share
			DataManager.addYen(player, math.floor(state.config.YenReward * rebirthMult))
			DataManager.addKi(player, state.config.KiReward * rebirthMult)
			DataManager.addKill(player, state.config.Id)
			if state.config.IsBoss then
				PowerEffect:FireAllClients(player, "", "Victory", state.root.Position, { Name = state.config.Name, Yen = math.floor(state.config.YenReward * rebirthMult), Ki = state.config.KiReward * rebirthMult })
			end
			local part = if shares then string.format(" (%d%% do dano)", math.floor(share * 100 + 0.5)) else ""
			DataManager.notify(player, string.format("+%s Ienes%s  ·  %s derrotado", DataManager.format(state.config.YenReward * rebirthMult), part, state.config.Name),
				Color3.fromRGB(255, 215, 80))
		end
	end
	PowerEffect:FireAllClients(nil, "", "EnemyDown", state.root.Position)
	-- some e renasce no mesmo ponto
	for _, d in ipairs(state.model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end
	local spawnPart, config, model = state.spawnPart, state.config, state.model
	task.delay(if SeaCreatures.is(config) then 4 elseif person then Queda.Stay[if config.IsBoss then "Boss" else "Enemy"] else 1.2, function() -- bicho do mar afunda antes de sumir
		enemies[model] = nil
		model:Destroy()
	end)
	task.delay(config.RespawnTime, function()
		for _, other in pairs(enemies) do
			if other.spawnPart == spawnPart and other.alive then
				return -- já voltou (menu ADM)
			end
		end
		if spawnPart.Parent then
			spawnEnemy(spawnPart, config)
		end
	end)
end

-- menu ADM (AdminService): derrota todos os inimigos, sem recompensa
task.spawn(function()
	local event = ServerScriptService:WaitForChild("AdminFillEnergy", 60)
	if event and event:IsA("BindableEvent") then
		event.Event:Connect(function(player: Player)
			local again = player:GetAttribute("EquippedPower") == GameConfig.Banshoman.Power and player:GetAttribute(GameConfig.Banshoman.Attribute) ~= true -- o Shinra enche de novo para o segundo Despertar
			if not isAwakened(player) or again then
				local f = fighter(player)
				f.energy = Awakening.MaxEnergy
				player:SetAttribute("Energy", f.energy)
			end
		end)
	end
end)
task.spawn(function()
	local event = ServerScriptService:WaitForChild("AdminClearEnemies", 60)
	if event and event:IsA("BindableEvent") then
		event.Event:Connect(function()
			for _, state in pairs(table.clone(enemies)) do
				if state.alive and SeaCreatures.canHit(state.model) then -- o Kraken dormindo no fundo não conta
					table.clear(state.damageBy)
					killEnemy(state)
				end
			end
		end)
	end
end)

-- menu ADM: Kraken na superfície agora (renasce se estiver derrotado)
local krakenSpawn: BasePart? = nil
task.spawn(function()
	local event = ServerScriptService:WaitForChild("AdminCallKraken", 60)
	if event and event:IsA("BindableEvent") then
		event.Event:Connect(function()
			local config = GameConfig.getEnemy("BossKraken")
			for model, state in pairs(enemies) do
				if state.config == config and state.alive then
					SeaCreatures.rise(model)
					return
				end
			end
			if config and krakenSpawn then
				spawnEnemy(krakenSpawn, config)
			end
		end)
	end
end)

local function enrage(state: EnemyState)
	state.enraged = true
	state.model:SetAttribute("Enraged", true)
	if SeaCreatures.is(state.config) then -- o KrakenClient mostra a fúria dele
		PowerEffect:FireAllClients(nil, "", "BossRage", state.root.Position)
		DataManager.notifyAll(state.config.Name .. " está ENFURECIDO!", Color3.fromRGB(255, 70, 50))
		return
	end
	-- a roupa do catálogo não muda de cor: o contorno vermelho mostra a fúria em qualquer modelo
	local glow = Instance.new("Highlight")
	glow.Name = "RageGlow"
	glow.FillColor = Color3.fromRGB(255, 40, 20)
	glow.FillTransparency = 0.75
	glow.OutlineColor = Color3.fromRGB(255, 90, 40)
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = state.model
	local Fogo = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Fogo"))
	Fogo.burn(state.root, 6 * state.config.Scale, Color3.fromRGB(255, 84, 36))
	PowerEffect:FireAllClients(nil, "", "BossRage", state.root.Position)
	DataManager.notifyAll(state.config.Name .. " está ENFURECIDO!", Color3.fromRGB(255, 70, 50))
end

local lockedNotice: { [Player]: number } = {}

-- Aplica dano de um jogador; `kind` = "hit" | "skill" | "ult". Devolve o dano dado.
-- O crítico é sorteado aqui (o cliente só recebe o resultado para desenhar o número).
-- `tag` = "Heavy", "Rush", "Fire", "Ice" ou "Storm": só muda o efeito do acerto na tela.
local function damageEnemy(player: Player, state: EnemyState, amount: number, kind: string, tag: string?): number
	if not state.alive or amount <= 0 or not SeaCreatures.canHit(state.model) then
		return 0
	end
	if GameConfig.getIsland(state.config.IslandId) and not DataManager.hasIsland(player, state.config.IslandId) then
		local now = os.clock() -- chegou de barco numa ilha que ainda não liberou: pode olhar, mas não lutar
		if now - (lockedNotice[player] or -10) > 4 then
			lockedNotice[player] = now
			DataManager.notify(player, "Libere esta ilha no menu Ilhas para lutar aqui", Color3.fromRGB(255, 120, 120))
		end
		return 0
	end
	local crit = rng:NextNumber() < Combat.CritChance
	if crit then
		amount = math.min(amount * Combat.CritMultiplier, Combat.MaxDamagePerHit)
	end
	amount = math.floor(amount)
	local dealt = math.min(amount, state.health)
	if dealt <= 0 then
		return 0
	end
	state.health -= dealt
	state.damageBy[player] = (state.damageBy[player] or 0) + dealt
	updateHealthGui(state)
	state.model:SetAttribute("Hits", ((state.model:GetAttribute("Hits") or 0) :: number) + 1) -- o BanditMoves mostra o tranco do golpe
	DamageIndicator:FireClient(player, state.root.Position + Vector3.new(0, 2 * state.config.Scale, 0), dealt, kind, crit, state.model, state.root.Position, tag)
	if kind ~= "hit" then
		DataManager.record(player, "Skills", 1)
	end
	if state.health <= 0 then
		local body = player.Character
		killEnemy(state, if body then body:GetPivot().Position else nil, kind ~= "hit" or tag == "Heavy" or tag == "Rush")
	elseif state.config.IsBoss and not state.enraged and state.health < state.config.MaxHealth * 0.5 then
		enrage(state)
	end
	return dealt
end

-- monta todos os pontos de nascimento
local function setupSpawns()
	local islands = workspace:WaitForChild("Islands", 30)
	if not islands then
		warn("[CombatAndTrainServer] Workspace.Islands não encontrado: nenhum inimigo vai nascer.")
		return
	end
	-- carrega todas as skins ao mesmo tempo, para uma lenta não atrasar as outras ilhas
	for _, config in ipairs(GameConfig.Enemies) do
		if not SeaCreatures.is(config) and not Feras.of(config) then
			task.spawn(EnemySkin.load, config)
		end
	end
	local count = 0
	local function populate(island: Instance)
		local spawns = island:FindFirstChild("EnemySpawns")
		for _, p in ipairs(spawns and spawns:GetChildren() or {}) do
			if p:IsA("BasePart") then
				local id = p:GetAttribute("EnemyId")
				local config = type(id) == "string" and GameConfig.getEnemy(id) or nil
				if config then
					spawnEnemy(p, config)
					count += 1
				else
					warn("[CombatAndTrainServer] " .. p:GetFullName() .. " sem EnemyId válido (atributo EnemyId)")
				end
			end
		end
	end
	for _, island in ipairs(islands:GetChildren()) do
		populate(island)
	end
	-- ilhas do mar: o SeaService só entrega a pasta depois que o terreno está pronto
	local sea = workspace:WaitForChild("Sea", 120)
	for _, isle in ipairs(sea and sea:GetChildren() or {}) do
		populate(isle)
	end
	local home = Instance.new("Folder")
	home.Name = "SeaSpawns"
	home.Parent = workspace
	for _, p in ipairs(SeaCreatures.spawns(home)) do
		if p:GetAttribute("EnemyId") == "BossKraken" then
			krakenSpawn = p
		end
		spawnEnemy(p, GameConfig.getEnemy(p:GetAttribute("EnemyId") :: string) :: GameConfig.Enemy)
		count += 1
	end
	print(string.format("[CombatAndTrainServer] %d inimigos criados", count))
end

-- IA simples: persegue o jogador mais perto dentro de 35 studs do ponto de nascimento; senão volta e passeia
local function thinkEnemy(state: EnemyState, now: number)
	if now < state.nextThink or now < state.heldUntil then
		return
	end
	state.nextThink = now + 0.22 + math.random() * 0.1
	local home = state.spawnPart.Position
	-- caiu do mapa ou foi removido: volta ao ponto de nascimento
	if not state.model.Parent or state.root.Position.Y < workspace.FallenPartsDestroyHeight + 20 then
		if state.model.Parent then
			state.model:PivotTo(state.spawnPart.CFrame * CFrame.new(0, 3 * state.config.Scale, 0))
		else
			enemies[state.model] = nil
			spawnEnemy(state.spawnPart, state.config)
		end
		return
	end
	local best, bestDist = nil, 35
	for _, player in ipairs(Players:GetPlayers()) do
		local root = rootOf(player)
		if root and not player:GetAttribute("NoMenu") and (root.Position - home).Magnitude < 45 then
			local d = (root.Position - state.root.Position).Magnitude
			if d < bestDist then
				best, bestDist = root, d
			end
		end
	end
	if best then
		local beast = Feras.of(state.config)
		if bestDist > (if beast then beast.Reach * 0.8 else 4 * state.config.Scale) then
			state.humanoid:MoveTo(best.Position)
		else
			state.humanoid:MoveTo(state.root.Position) -- para na frente do jogador
		end
	elseif (state.root.Position - home).Magnitude > 6 then
		state.humanoid:MoveTo(home)
	elseif math.random() < 0.25 then
		state.humanoid:MoveTo(home + Vector3.new(math.random(-8, 8), 0, math.random(-8, 8)))
	end
end

--------------------------------------------------------------------------------
-- VÉU INFINITO, PUXAR E EMPURRAR
--------------------------------------------------------------------------------
local displace: (state: EnemyState, target: Vector3, time: number) -> ()

-- Quanto mais perto de quem tem o Véu, mais devagar o inimigo anda; no limite ele para. Se você andar para cima
-- dele, ele é afastado.
local function updateSpeed(state: EnemyState, now: number)
	local speed = state.config.WalkSpeed * (state.enraged and 1.5 or 1) * (state.slow or 1)
	if now < state.heldUntil then
		speed = 0
	else
		for _, player in ipairs(Players:GetPlayers()) do
			local data = DataManager.get(player)
			local power = data and GameConfig.getPower(data.EquippedPower)
			local radius = power and power.InfinityRadius
			local root = radius and rootOf(player)
			if radius and root then
				local rel = (state.root.Position - root.Position) * Vector3.new(1, 0, 1)
				local gap = rel.Magnitude - radius - state.config.Scale
				if gap < 8 then
					speed = math.min(speed, state.config.WalkSpeed * math.clamp(gap / 8, 0, 1))
					if gap < -2 then
						local out = rel.Magnitude > 0.1 and rel.Unit or root.CFrame.LookVector
						displace(state, root.Position + out * (radius + state.config.Scale + 1), 0.3)
					end
					if gap < 1 and now >= state.nextRipple then
						state.nextRipple = now + 1.2
						PowerEffect:FireAllClients(player, (power :: GameConfig.Power).Id, "Infinity", root.Position, rel)
					end
				end
			end
		end
	end
	if state.humanoid.WalkSpeed ~= speed then
		state.humanoid.WalkSpeed = speed
	end
end

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Include

-- Leva um inimigo até `target` em `time` segundos (bosses são pesados demais). Para antes de paredes e não
-- passa de 45 studs do ponto de nascimento, para ninguém ser jogado para fora da ilha.
function displace(state: EnemyState, target: Vector3, time: number)
	if state.config.IsBoss or SeaCreatures.is(state.config) or state.aloft then
		return
	end
	local from = state.root.Position
	local home = state.spawnPart.Position
	local rel = Vector3.new(target.X - home.X, 0, target.Z - home.Z)
	if rel.Magnitude > 45 then
		rel = rel.Unit * 45
	end
	local to = Vector3.new(home.X + rel.X, from.Y, home.Z + rel.Z)
	local path = to - from
	if path.Magnitude < 0.5 then
		return
	end
	local solid: { Instance } = { workspace.Terrain }
	for _, name in ipairs({ "Islands", "Sea" }) do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(solid, folder)
		end
	end
	wallParams.FilterDescendantsInstances = solid
	local wall = workspace:Raycast(from, path, wallParams)
	if wall then
		to = from + path.Unit * math.max(0, (wall.Position - from).Magnitude - 2 * state.config.Scale)
	end
	state.moveId += 1
	local id = state.moveId
	local started = os.clock()
	state.heldUntil = math.max(state.heldUntil, started + time + 0.4)
	task.spawn(function()
		while state.alive and state.moveId == id and state.model.Parent do
			local t = math.clamp((os.clock() - started) / time, 0, 1)
			local spot = from:Lerp(to, 1 - (1 - t) * (1 - t))
			state.model:PivotTo(state.model:GetPivot() + (spot - state.root.Position))
			state.root.AssemblyLinearVelocity = Vector3.zero
			if t >= 1 then
				return
			end
			task.wait()
		end
	end)
end

-- Carrega um inimigo pelo ar: vem até `front` em `pull` segundos, sobe `height` e bate no chão aos `total` segundos. Devolve onde ele vai bater, ou nil se ele é
-- pesado demais para ser carregado (chefes e bichos do mar) ou já está no ar. Enquanto dura, nenhum outro golpe empurra nem lança ele
local FALL = 0.14
local function carry(state: EnemyState, front: Vector3, height: number, pull: number, total: number): Vector3?
	if state.config.IsBoss or SeaCreatures.is(state.config) or state.aloft or state.root.Anchored or not state.alive then
		return nil
	end
	local from, home = state.root.Position, state.spawnPart.Position
	local rel = Vector3.new(front.X - home.X, 0, front.Z - home.Z)
	if rel.Magnitude > 45 then
		rel = rel.Unit * 45 -- nunca para fora da ilha
	end
	local to = Vector3.new(home.X + rel.X, from.Y, home.Z + rel.Z)
	local solid: { Instance } = { workspace.Terrain }
	for _, name in ipairs({ "Islands", "Sea" }) do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(solid, folder)
		end
	end
	wallParams.FilterDescendantsInstances = solid
	local wall = if (to - from).Magnitude > 0.5 then workspace:Raycast(from, to - from, wallParams) else nil
	if wall then
		to = from + (to - from).Unit * math.max(0, (wall.Position - from).Magnitude - 2 * state.config.Scale)
	end
	local roof = workspace:Raycast(to, Vector3.new(0, height + 4, 0), wallParams)
	if roof then
		height = math.max(0, roof.Position.Y - to.Y - 4)
	end
	local started = os.clock()
	local flight = { owner = nil, hits = 0, started = started, floatUntil = math.huge, nextHit = math.huge, floor = from.Y }
	state.aloft = flight
	state.moveId += 1 -- cancela empurrões antigos
	state.heldUntil = math.max(state.heldUntil, started + total + 1)
	Reacoes.set(state.model, "Lancado", total)
	task.spawn(function()
		while state.aloft == flight and state.alive and state.model.Parent do
			local t = os.clock() - started
			local come = math.clamp(t / pull, 0, 1)
			local up = math.clamp((t - pull * 0.7) / math.max(0.1, (total - FALL - pull) * 0.6), 0, 1)
			local drop = math.clamp((t - total + FALL) / FALL, 0, 1)
			local spot = from:Lerp(to, come * come * (3 - 2 * come)) + Vector3.new(0, height * (1 - (1 - up) ^ 2) * (1 - drop * drop), 0)
			state.model:PivotTo(state.model:GetPivot() + (spot - state.root.Position))
			state.root.AssemblyLinearVelocity = Vector3.zero
			if t >= total then
				break
			end
			task.wait()
		end
		if state.aloft == flight then
			state.aloft = nil
			if state.alive then
				state.model:SetAttribute("QuedaForte", true)
				Reacoes.set(state.model, "Caido", 1)
			end
		end
	end)
	return to
end

-- o jogador ainda está no jogo? (golpes que demoram a chegar)
local function present(player: Player): boolean
	return player.Parent ~= nil and DataManager.get(player) ~= nil
end

--------------------------------------------------------------------------------
-- GOLPE E SKILL
--------------------------------------------------------------------------------
local lastAttack: { [Player]: number } = {}
local skillReadyAt: { [Player]: number } = {}

local function inRange(root: BasePart, state: EnemyState, range: number): boolean
	-- alcance medido até a borda do inimigo (inimigos grandes contam o tamanho)
	return (root.Position - state.root.Position).Magnitude <= range + GameConfig.reachOf(state.config)
end

-- quem está preso num golpe comprido (carga do Vazio Roxo) não bate
local busy: { [Player]: number } = {}
local function busyUntil(player: Player): number
	if Guarda.stunned(player) or Guarda.blocking(player) then
		return math.huge -- atordoado ou de guarda erguida não ataca
	end
	if not Montaria.ready(player) or player:GetAttribute("NoMenu") then
		return math.huge -- voando na montaria ou ainda na tela inicial
	end
	return busy[player] or 0
end

local chainStep: { [Player]: number } = {}

local function push(state: EnemyState, from: Vector3, distance: number)
	local away = (state.root.Position - from) * Vector3.new(1, 0, 1)
	if distance > 0 and state.alive and away.Magnitude > 0.1 then
		displace(state, state.root.Position + away.Unit * distance, 0.3)
	end
end

local STUN_REST = 1.32 -- segundos até o mesmo inimigo travar de novo: sem isso, clicar sem parar prendia ele para sempre
-- golpe pesado: o inimigo comum vai ao chão e levanta (com descanso entre uma queda e outra)
local function topple(state: EnemyState, now: number)
	local down = GameConfig.Aereo.Down
	if state.alive and not state.config.IsBoss and not state.aloft and not SeaCreatures.is(state.config) and not Feras.of(state.config) and Reacoes.ready(state.model) then
		Reacoes.rest(state.model, GameConfig.Aereo.Rest)
		Reacoes.set(state.model, "Caido", down)
		state.heldUntil = math.max(state.heldUntil, now + down)
	end
end
local lastStun: { [EnemyState]: number } = setmetatable({}, { __mode = "k" }) :: any
local function blow(player: Player, state: EnemyState, amount: number)
	local step = chainStep[player]
	if damageEnemy(player, state, amount, "hit", if step == 6 then "Heavy" elseif step == 4 then "Rush" else nil) <= 0 then
		return
	end
	local now = os.clock()
	if not state.config.IsBoss and now - (lastStun[state] or -5) > STUN_REST then
		lastStun[state] = now
		state.heldUntil = math.max(state.heldUntil, now + Combat.HitStun) -- apanhando não anda
	end
end

-- completa o Despertar até `time` segundos (uma vez em cada um) e devolve a hora em que ele acaba: Vigia da Tempestade e Sussanô Perfeito
local function extendAwake(player: Player, time: number): number
	local f = fighter(player)
	if not f.vigia then
		f.vigia = true
		f.awakenUntil = os.clock() + time
		player:SetAttribute("AwakenedDuration", time)
		player:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + time)
	end
	return f.awakenUntil
end

-- COLOSSO (técnica Kind = "Titan"): enquanto ele está em campo, cada clique vira um corte de espada em leque
type Titan = { power: GameConfig.Power, tech: GameConfig.Technique, finish: number, nextAt: number, step: number }
local titans: { [Player]: Titan } = {}
local function titanSlash(player: Player, titan: Titan, root: BasePart, target: EnemyState?): boolean
	local now = os.clock()
	if now < titan.nextAt or now >= titan.finish or now < busyUntil(player) then
		return false
	end
	local tech = titan.tech
	titan.nextAt = now + tech.Speed
	titan.step = titan.step % 3 + 1
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local direction = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	if target and target.alive then
		local gap = (target.root.Position - root.Position) * Vector3.new(1, 0, 1)
		if gap.Magnitude > 0.1 and gap.Magnitude <= tech.Radius + GameConfig.reachOf(target.config) then
			direction = gap.Unit
		end
	end
	PowerEffect:FireAllClients(player, titan.power.Id, "TitanSlash", root.Position, direction, titan.step)
	task.delay(tech.TickInterval, function()
		local here = present(player) and rootOf(player)
		if not here or titans[player] ~= titan then
			return
		end
		Crateras.trample(here.Position + direction * tech.Radius * 0.5, 28)
		local dmg = math.clamp(hitDamage(player) * tech.DamageMultiplier * momentMultiplier(player), 1, Combat.MaxDamagePerHit)
		local hits = 0
		for _, state in pairs(enemies) do
			if state.alive then
				local rel = state.root.Position - here.Position
				local side = rel * Vector3.new(1, 0, 1)
				local pad = GameConfig.reachOf(state.config)
				-- leque de 140 graus na frente, ou colado nos pés do colosso
				local ahead = side.Magnitude <= 24 + pad or side.Unit:Dot(direction) > 0.34
				if ahead and side.Magnitude <= tech.Radius + pad and math.abs(rel.Y) < 60 then
					damageEnemy(player, state, dmg, "skill")
					push(state, here.Position, tech.Push)
					hits += 1
				end
			end
		end
		hits += Duelo.strike(player, here.Position, tech.DamageMultiplier, tech.Push, "skill", function(rel, pad)
			local side = rel * Vector3.new(1, 0, 1)
			return side.Magnitude <= tech.Radius + pad and (side.Magnitude <= 24 or side.Unit:Dot(direction) > 0.34)
		end)
		if hits > 0 then
			registerHit(player, Awakening.EnergyPerHit)
		end
	end)
	return true
end

-- QUEDA: altura dos pés até o chão, medida aqui (o cliente não diz que está no ar)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundUnder(player: Player, at: Vector3): Vector3?
	local skip: { Instance } = { enemiesFolder :: Instance }
	for _, other in ipairs(Players:GetPlayers()) do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	groundParams.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(at, Vector3.new(0, -GameConfig.Aerial.MaxHeight - 3, 0), groundParams)
	return if hit then hit.Position else nil
end
local aerialAt: { [Player]: number } = {}
local dive: (player: Player, root: BasePart, spot: Vector3, now: number) -> number
local finishAt: { [Player]: number } = {}
local function tryAerial(player: Player, root: BasePart, now: number): boolean
	local Aerial = GameConfig.Aerial
	local hum = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if not hum or hum.SeatPart or root.Anchored or hum.FloorMaterial ~= Enum.Material.Air or now < (aerialAt[player] or 0) then
		return false
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local direction = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	local under = groundUnder(player, root.Position)
	if not under or root.Position.Y - 3 - under.Y < Aerial.MinHeight then
		return false
	end
	dive(player, root, groundUnder(player, root.Position + direction * Aerial.Forward) or under, now)
	return true
end
-- desce até `spot` e bate em volta. Devolve em quantos segundos chega
function dive(player: Player, root: BasePart, spot: Vector3, now: number): number
	local Aerial = GameConfig.Aerial
	local time = math.clamp((root.Position.Y - 3 - spot.Y) / Aerial.Speed, 0.08, 0.65)
	aerialAt[player], lastAttack[player], chainStep[player] = now + Aerial.Cooldown, now, #GameConfig.Chain
	PowerEffect:FireAllClients(player, "", "Aerial", root.Position, spot, time)
	task.delay(time, function()
		local here = present(player) and rootOf(player)
		if not here or ((here.Position - spot) * Vector3.new(1, 0, 1)).Magnitude > 24 then
			return -- saiu dali no meio da queda
		end
		local dmg, hits = hitDamage(player, true) * momentMultiplier(player) * Aerial.Damage, 0
		local center = spot + Vector3.new(0, 2, 0)
		for _, state in pairs(enemies) do
			if state.alive and (state.root.Position - center).Magnitude <= Aerial.Radius + GameConfig.reachOf(state.config) then
				blow(player, state, dmg)
				push(state, center, Aerial.Push)
				topple(state, os.clock())
				hits += 1
			end
		end
		hits += Duelo.strike(player, center, Aerial.Damage, Aerial.Push, "hit", function(rel, pad)
			return rel.Magnitude <= Aerial.Radius + pad
		end)
		if hits > 0 then
			registerHit(player, Awakening.EnergyPerHit * 2)
			DataManager.record(player, "Aerials", 1)
		end
	end)
	return time
end

-- NO AR: bate em quem você lançou; depois do último golpe permitido, o clique crava o alvo no chão
local function tryAirCombo(player: Player, root: BasePart, now: number): boolean
	local target = Aereo.target(player, root) :: any
	local hum = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if not target or not hum or hum.SeatPart or root.Anchored or hum.FloorMaterial ~= Enum.Material.Air then
		return false
	end
	local answer = Aereo.strike(target)
	if answer == "golpe" then
		lastAttack[player], chainStep[player] = now, 1
		PowerEffect:FireAllClients(player, "", "AirHit", target.root.Position, target.model, target.aloft.hits)
		task.delay(0.09, function()
			if present(player) and rootOf(player) == root and target.alive and (target.root.Position - root.Position).Magnitude <= GameConfig.Aereo.Reach + 3 then
				blow(player, target, hitDamage(player, true) * momentMultiplier(player) * GameConfig.Aereo.HitDamage)
				registerHit(player, Awakening.EnergyPerHit)
			end
		end)
	elseif answer == "fim" then
		local spot = groundUnder(player, target.root.Position)
		if not spot then
			return true
		end
		Aereo.slam(target, dive(player, root, spot, now))
	end
	return true
end

-- FINALIZAÇÃO: só contra inimigo comum quase sem vida, no meio de uma sequência
local function tryFinish(player: Player, root: BasePart, state: EnemyState, step: number, now: number): boolean
	local Finisher = GameConfig.Finisher
	if step < Finisher.FromStep or state.config.IsBoss or SeaCreatures.is(state.config) or state.health > state.config.MaxHealth * Finisher.Life or now < (finishAt[player] or 0) then
		return false
	elseif GameConfig.getIsland(state.config.IslandId) and not DataManager.hasIsland(player, state.config.IslandId) then
		return false
	end
	finishAt[player], lastAttack[player], chainStep[player] = now + Finisher.Cooldown, now, #GameConfig.Chain
	state.heldUntil = math.max(state.heldUntil, now + Finisher.Delay + 0.3)
	PowerEffect:FireAllClients(player, "", "Finish", state.root.Position, state.model)
	task.delay(Finisher.Delay, function()
		if present(player) and rootOf(player) == root and state.alive and inRange(root, state, Combat.AttackRange + 4) then
			registerHit(player, Awakening.EnergyPerHit * 2)
			DataManager.record(player, "Finishers", 1)
			damageEnemy(player, state, state.health, "hit", "Heavy")
		end
	end)
	return true
end

-- golpe da sequência normal. Sem alvo no alcance o soco sai no ar: todos veem, ninguém leva dano
local LAUNCH_STEP = 5 -- o Ascendente lança para cima
local HIT_DELAY = { 0.09, 0.1, 0.133, 0.067, 0.15 } -- segundos do clique até o punho encostar, em cada golpe da sequência
local function tryAttack(player: Player, target: EnemyState?, byHand: boolean?): boolean -- byHand = foi um clique (não o Auto-Farm)
	local root = rootOf(player)
	local now = os.clock()
	if not root or now < busyUntil(player) or Carga.active(player) then
		return false -- com as mãos ocupadas juntando energia não soca
	end
	local titan = titans[player]
	if titan then
		return titanSlash(player, titan, root, target)
	end
	if Vigia.active(player) then
		return Vigia.slash(player, root, target)
	elseif Imperfeito.active(player) then
		return Imperfeito.punch(player, root, target)
	elseif Guardiao.active(player) then
		return Guardiao.punch(player, root, target)
	end
	if byHand and tryAirCombo(player, root, now) then
		return true
	end
	local last = chainStep[player] or 0
	local wait = if last > 0 then GameConfig.Chain[last].Time else 0
	local since = now - (lastAttack[player] or -100)
	if since < math.max(wait, Combat.AttackCooldown) then
		return false
	elseif byHand and tryAerial(player, root, now) then
		return true
	end
	local state = if target and target.alive and inRange(root, target, Combat.AttackRange) and Linha.clear(root.Position, target.root.Position) then target else nil
	if not state then -- sem alvo escolhido: quem estiver dentro da caixa na frente do punho apanha
		local best = math.huge
		for _, model in ipairs(Hitbox.box(root.CFrame * CFrame.new(0, 0, -5), Vector3.new(8, 8, 10), enemiesFolder :: Instance)) do
			local near = enemies[model]
			local gap = near and (near.root.Position - root.Position).Magnitude or math.huge
			if near and near.alive and gap < best and Linha.clear(root.Position, near.root.Position) then
				state, best = near, gap
			end
		end
	end
	if not state then -- ninguém na caixa: o mais perto dentro do alcance, na frente (ou colado no corpo)
		local best = Combat.AttackRange
		for _, near in pairs(enemies) do
			if near.alive and near.root.Parent and SeaCreatures.canHit(near.model) then
				local delta = near.root.Position - root.Position
				local gap = delta.Magnitude - GameConfig.reachOf(near.config)
				if gap < best and (gap < 4 or delta:Dot(root.CFrame.LookVector) > 0) and Linha.clear(root.Position, near.root.Position) then
					best, state = gap, near
				end
			end
		end
	end
	local step = if since > wait + Combat.ChainReset then 1 else last % #GameConfig.Chain + 1
	if byHand and state and tryFinish(player, root, state, step, now) then
		return true
	end
	local move = GameConfig.Chain[step]
	lastAttack[player], chainStep[player] = now, step
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local direction = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
	if state then
		local gap = (state.root.Position - root.Position) * Vector3.new(1, 0, 1)
		direction = if gap.Magnitude > 0.1 then gap.Unit else direction
	end
	PowerEffect:FireAllClients(player, "", "Hit", if state then state.root.Position else root.Position + direction * 6, step, state ~= nil)
	local function amount(): number
		return hitDamage(player, true) * momentMultiplier(player) * move.Damage
	end
	if move.Radius > 0 then -- final: explosão na frente de quem bate
		task.delay(move.Delay, function()
			local here = present(player) and rootOf(player)
			if not here then
				return
			end
			local center, dmg, hits = here.Position + direction * 5, amount(), 0
			for _, other in pairs(enemies) do
				if other.alive and (other.root.Position - center).Magnitude <= move.Radius + GameConfig.reachOf(other.config) and Linha.clear(here.Position, other.root.Position) then
					blow(player, other, dmg)
					local away = (other.root.Position - here.Position) * Vector3.new(1, 0, 1)
					if other.aloft and away.Magnitude > 0.1 then -- estava no ar: a explosão joga ele longe, contra o chão
						Aereo.slam(other :: any, 0.35, away.Unit * move.Push)
					end
					push(other, here.Position, move.Push)
					topple(other, os.clock())
					if not other.config.IsBoss then
						StatusEffect.apply(player, other :: any, "Atordoado", dmg) -- caiu tonto
					end
					hits += 1
				end
			end
			hits += Duelo.strike(player, center, move.Damage, move.Push, "hit", function(rel, pad)
				return rel.Magnitude <= move.Radius + pad
			end)
			if hits > 0 then
				registerHit(player, Awakening.EnergyPerHit * 2)
			end
		end)
		return true
	end
	if not state then
		local rivals = Duelo.strike(player, root.Position, move.Damage * move.Hits, move.Push, "hit", function(rel, pad)
			local side = rel * Vector3.new(1, 0, 1)
			return side.Magnitude <= Combat.AttackRange + pad and math.abs(rel.Y) < 8 and (side.Magnitude <= 3 or side.Unit:Dot(direction) > 0.4)
		end, step == LAUNCH_STEP)
		if rivals > 0 then
			registerHit(player, Awakening.EnergyPerHit)
		end
		return true
	end
	task.delay(HIT_DELAY[step] or 0.09, function() -- o dano sai quando o punho chega, junto com o efeito na tela
		if not present(player) or rootOf(player) ~= root or not state.alive or not inRange(root, state, Combat.AttackRange + 1) then
			return
		end
		blow(player, state, amount())
		registerHit(player, Awakening.EnergyPerHit)
		local lifted = false
		if byHand and step == LAUNCH_STEP and not state.config.IsBoss and not SeaCreatures.is(state.config) and not Feras.of(state.config) then
			lifted = Aereo.launch(state :: any, player)
			if lifted then
				PowerEffect:FireAllClients(player, "", "Launch", state.root.Position, state.model)
			end
		end
		if not lifted then
			push(state, root.Position, move.Push)
		end
		for _ = 2, move.Hits do
			task.wait(move.Interval)
			local here = present(player) and rootOf(player)
			if not here or not state.alive or not inRange(here, state, Combat.AttackRange) then
				return
			end
			blow(player, state, amount())
		end
	end)
	return true
end

AttackRequest.OnServerEvent:Connect(function(player: Player, target: any)
	if not RemoteGuard.allow(player, "AttackRequest", target) then
		return
	end
	if not DataManager.get(player) then
		return
	end
	if target == nil then -- soco no ar
		tryAttack(player, nil, true)
	elseif typeof(target) == "Instance" and target:IsA("Model") and enemies[target :: Model] then
		tryAttack(player, enemies[target :: Model], true)
	end
end)

local function validDirection(dir: any, root: BasePart): Vector3
	if typeof(dir) == "Vector3" then
		local flat = Vector3.new(dir.X, 0, dir.Z)
		local m = flat.Magnitude
		if m == m and m > 0.05 and m < 1e6 then
			return flat.Unit
		end
	end
	local look = root.CFrame.LookVector
	return Vector3.new(look.X, 0, look.Z).Unit
end

-- habilidade por tecla: a Skill e o Golpe Final dos poderes elementais também passam por aqui
local function useAbility(player: Player, power: GameConfig.Power, ability: PowerConfig.Ability, root: BasePart, dir: any)
	local charge = Carga.take(player, ability.Id, power.Id) -- antes de tudo: usar um golpe sempre encerra a carga
	if os.clock() < busyUntil(player) or titans[player] or root.Anchored then
		return
	end
	if ability.Gigante and player:GetAttribute("Olho") ~= true then
		DataManager.notify(player, GameConfig.OlharFases.Missing, GameConfig.OlharTempestade.Color)
		return
	end
	if Elementos.cast(player, power, ability, root, validDirection(dir, root), charge) then
		if ability.Gigante then
			Imperfeito.leave(player) -- os ossos dão lugar ao guardião inteiro
			Vigia.call(player, power.Id, root)
		end
		local finish = player:GetAttribute(ability.Id .. "ReadyAt")
		if ability.Slot == "Z" then
			player:SetAttribute("SkillReadyAt", finish)
		elseif ability.Slot == "V" then
			player:SetAttribute("UltimateReadyAt", finish)
		end
	end
end

-- prende quem usou no lugar enquanto a energia se junta (não vale sentado, para não travar carro nem barco)
local function hold(player: Player, root: BasePart, direction: Vector3, time: number)
	busy[player] = os.clock() + time
	local hum = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if root.Anchored or not hum or hum.SeatPart then
		return
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + direction) -- todos veem para onde a pessoa aponta
	root.Anchored = true
	task.delay(time, function()
		if root.Parent then
			root.Anchored = false
		end
	end)
end

SkillRequest.OnServerEvent:Connect(function(player: Player)
	if not RemoteGuard.allow(player, "SkillRequest") then
		return
	end
	local data = DataManager.get(player)
	local root = rootOf(player)
	if not data or not root then
		return
	end
	local power = GameConfig.getPower(data.EquippedPower)
	if not power or power.SemGolpes then
		return
	end
	local quick = PowerConfig.slot(power.Id, "Z", isAwakened(player), GameConfig.kitOf(player))
	if quick then -- poder elemental: a Skill é a habilidade da tecla Z
		useAbility(player, power, quick, root, nil)
		return
	end
	local charge = Carga.take(player, "Skill", power.Id)
	local grow, force = CargaConfig.size(charge), CargaConfig.damage(charge)
	local radius = power.SkillRadius * grow
	local now = os.clock()
	if now < (skillReadyAt[player] or 0) or now < busyUntil(player) then
		return -- ainda em recarga
	end
	skillReadyAt[player] = now + power.SkillCooldown
	player:SetAttribute("SkillReadyAt", workspace:GetServerTimeNow() + power.SkillCooldown)
	local dmg = math.clamp(hitDamage(player) * power.SkillDamageMultiplier * force * momentMultiplier(player), 1, Combat.MaxDamagePerHit)
	local hits = 0
	local pull = power.Pull
	if pull then
		-- Atração: puxa todos para um ponto à frente e causa o dano quando a esfera implode
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		local center = root.Position + (flat.Magnitude > 0.05 and flat.Unit or Vector3.new(0, 0, -1)) * pull.Ahead
		local caught: { EnemyState } = {}
		for _, state in pairs(enemies) do
			if state.alive and (state.root.Position - center).Magnitude <= radius + GameConfig.reachOf(state.config) then
				table.insert(caught, state)
				local away = state.root.Position - center
				local side = Vector3.new(away.X, 0, away.Z)
				displace(state, center + (side.Magnitude > 0.1 and side.Unit * math.min(2.5, side.Magnitude) or Vector3.zero), pull.Time)
			end
		end
		PowerEffect:FireAllClients(player, power.Id, "Pull", center, nil, nil, nil, charge)
		task.delay(pull.Time, function()
			if not present(player) then
				return
			end
			for _, state in ipairs(caught) do
				damageEnemy(player, state, dmg, "skill")
			end
			Duelo.strike(player, center, power.SkillDamageMultiplier * force, 0, "skill", function(rel, pad)
				return rel.Magnitude <= radius + pad
			end)
			if #caught > 0 then
				registerHit(player, Awakening.EnergyPerSkillHit * #caught)
			end
		end)
		return
	end
	local function land()
		for _, state in pairs(enemies) do
			if state.alive and inRange(root, state, radius) then
				damageEnemy(player, state, dmg, "skill")
				hits += 1
			end
		end
		hits += Duelo.strike(player, root.Position, power.SkillDamageMultiplier * force, 8, "skill", function(rel, pad)
			return rel.Magnitude <= radius + pad
		end)
		if hits > 0 then
			registerHit(player, Awakening.EnergyPerSkillHit * hits)
		end
	end
	local windup = power.SkillWindup
	if windup then -- faz os sinais parado; o fogo sai depois
		hold(player, root, root.CFrame.LookVector, windup + 0.3)
		task.delay(windup, function()
			local mine = DataManager.get(player)
			if mine and mine.EquippedPower == power.Id and rootOf(player) == root then
				land()
			end
		end)
	else
		land()
	end
	PowerEffect:FireAllClients(player, power.Id, "Skill", root.Position, nil, nil, nil, charge)
end)

--------------------------------------------------------------------------------
-- DESPERTAR (Ctrl) e GOLPE FINAL (R)
--------------------------------------------------------------------------------
AwakenRequest.OnServerEvent:Connect(function(player: Player)
	if not RemoteGuard.allow(player, "AwakenRequest") then
		return
	end
	local data = DataManager.get(player)
	local root = rootOf(player)
	if not data or not root then
		return
	end
	local chosen = GameConfig.getPower(data.EquippedPower)
	if chosen and chosen.SemGolpes then
		return
	end
	local f = fighter(player)
	local bansho = GameConfig.Banshoman
	local second = isAwakened(player) and data.EquippedPower == bansho.Power and player:GetAttribute(bansho.Attribute) ~= true
	if (isAwakened(player) and not second) or f.energy < Awakening.MaxEnergy then
		return -- energia não está cheia (o cliente não decide isso)
	end
	f.energy = 0
	local gear=data.EquippedPower=="MolaRubra"
	local bankai=Awakening.Cenas[data.EquippedPower] -- cena de arquivo: segundos, ou nada
	local stage=if gear then Awakening.Gear5Scene elseif bankai then bankai elseif second then bansho.Scene elseif data.EquippedPower == bansho.Power then Awakening.AzulScene else 1.2 -- segundos de cena
	local duration = if second then bansho.Time else GameConfig.awakenTime(data.EquippedPower)
	f.vigia = false
	f.awakenUntil = os.clock() + duration
	player:SetAttribute("AwakenedDuration",duration)
	if (gear or bankai or data.EquippedPower == bansho.Power) and not root.Anchored and not titans[player] then
		local direction=root.CFrame.LookVector*Vector3.new(1,0,1)
		if direction.Magnitude>.01 then hold(player,root,direction.Unit,stage) end
	end
	player:SetAttribute("Energy", 0)
	player:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + duration)
	Guarda.evade(player, stage) -- a cena da câmera dura isto: ninguém apanha sem enxergar
	player:SetAttribute("Awakened", true) -- o AuraClient de cada jogador desenha a aura
	if second then
		player:SetAttribute("BanshomanAt", workspace:GetServerTimeNow()) -- antes do outro: quem escuta a troca já lê a hora dela
		player:SetAttribute(bansho.Attribute, true)
	end
	PowerEffect:FireAllClients(player, data.EquippedPower, if second then "Awaken2" else "Awaken", root.Position)
	Guardiao.call(player, data.EquippedPower, root, duration) -- Kakashi, Shisui e Ituchi: o guardião vem junto
end)

-- quem está no meio de um golpe comprido não começa outro

UltimateRequest.OnServerEvent:Connect(function(player: Player, dir: any)
	if not RemoteGuard.allow(player, "UltimateRequest", dir) then
		return
	end
	local data = DataManager.get(player)
	local root = rootOf(player)
	if not data or not root then
		return
	end
	local power = GameConfig.getPower(data.EquippedPower)
	if not power or power.SemGolpes then
		return
	end
	local supreme = PowerConfig.slot(power.Id, "V", isAwakened(player))
	if supreme then
		useAbility(player, power, supreme, root, dir)
		return
	end
	local charge = Carga.take(player, "Ultimate", power.Id)
	local force = CargaConfig.damage(charge)
	local width = power.UltimateWidth * CargaConfig.size(charge)
	local f = fighter(player)
	local now = os.clock()
	if now < f.ultReadyAt or now < busyUntil(player) then
		return
	end
	local cooldown = power.UltimateCooldown * (isAwakened(player) and Awakening.UltimateCooldownMultiplier or 1)
	f.ultReadyAt = now + cooldown
	player:SetAttribute("UltimateReadyAt", workspace:GetServerTimeNow() + cooldown)
	local direction = validDirection(dir, root)
	local origin = root.Position
	local dmg = math.clamp(hitDamage(player) * power.UltimateDamageMultiplier * force * momentMultiplier(player), 1, Combat.MaxDamagePerHit)
	local shot = power.Projectile
	-- atinge quem está na faixa do golpe; com projétil, cada um leva o dano quando a esfera passa por ele
	local function strike()
		local hits = 0
		for _, state in pairs(enemies) do
			if state.alive then
				local rel = state.root.Position - origin
				local flat = Vector3.new(rel.X, 0, rel.Z)
				local along = flat:Dot(direction)
				local side = (flat - direction * along).Magnitude
				local pad = GameConfig.reachOf(state.config)
				if along >= -pad and along <= power.UltimateLength + pad and side <= width / 2 + pad and math.abs(rel.Y) < 30 then
					hits += 1
					if shot then
						task.delay(math.max(0, along) / shot.Speed, function()
							if present(player) then
								damageEnemy(player, state, dmg, "ult")
							end
						end)
					else
						damageEnemy(player, state, dmg, "ult")
					end
				end
			end
		end
		for _, rival in ipairs(Duelo.each(player, origin, function(rel, pad)
			local flat = rel * Vector3.new(1, 0, 1)
			local along = flat:Dot(direction)
			return along >= -pad and along <= power.UltimateLength + pad and (flat - direction * along).Magnitude <= width / 2 + pad and math.abs(rel.Y) < 30
		end)) do
			hits += 1
			local there = rootOf(rival)
			task.delay(if shot and there then (there.Position - origin).Magnitude / shot.Speed else 0, function()
				if present(player) and Duelo.hit(player, rival, power.UltimateDamageMultiplier * force, "ult") then
					Duelo.shove(rival, origin, 16)
				end
			end)
		end
		if hits > 0 then
			registerHit(player, Awakening.EnergyPerSkillHit * hits)
		end
	end
	if shot then
		if shot.Hold then
			hold(player, root, direction, shot.Charge + 0.25)
		end
		PowerEffect:FireAllClients(player, power.Id, "Merge", origin, direction, nil, nil, charge)
		task.delay(shot.Charge, function()
			if present(player) then
				strike()
			end
		end)
		return
	end
	strike()
	PowerEffect:FireAllClients(player, power.Id, "Ultimate", origin, direction, nil, nil, charge)
end)

--------------------------------------------------------------------------------
-- TÉCNICAS EXTRAS (poderes com Techniques: Repulsão e Domínio)
--------------------------------------------------------------------------------
local techniqueReadyAt: { [Player]: { [string]: number } } = {}

-- Esfera que voa até o primeiro inimigo da linha (ou até o fim do alcance), explode e joga todos para longe
local function castRepel(player: Player, power: GameConfig.Power, tech: GameConfig.Technique, root: BasePart, direction: Vector3, charge: number)
	local radius, force = tech.Radius * CargaConfig.size(charge), CargaConfig.damage(charge)
	local origin = root.Position
	local dist = tech.Range
	for _, state in pairs(enemies) do
		if state.alive then
			local rel = state.root.Position - origin
			local flat = Vector3.new(rel.X, 0, rel.Z)
			local along = flat:Dot(direction)
			if along > 0 and along < dist and (flat - direction * along).Magnitude <= 2 + GameConfig.reachOf(state.config) and math.abs(rel.Y) < 20 then
				dist = math.max(1, along - (state.config.Reach or 0)) -- bicho enorme: explode na borda dele
			end
		end
	end
	dist = math.max(dist, 5)
	local dmg = math.clamp(hitDamage(player) * tech.DamageMultiplier * force * momentMultiplier(player), 1, Combat.MaxDamagePerHit)
	local duration = tech.Fall or tech.Charge + dist / tech.Speed
	local pit = if tech.Fall then Crateras.prepare(origin + direction * dist, tech.Radius) else nil -- meteoro: abre um buraco no chão
	PowerEffect:FireAllClients(player, power.Id, tech.Id, origin, direction * dist, workspace:GetServerTimeNow(), duration, charge)
	task.delay(duration, function()
		Crateras.open(pit)
		if not present(player) then
			return
		end
		local center = origin + direction * dist
		local hits = 0
		for _, state in pairs(enemies) do
			local rel = state.root.Position - center
			if state.alive and rel.Magnitude <= radius + GameConfig.reachOf(state.config) then
				local flat = Vector3.new(rel.X, 0, rel.Z)
				-- para fora da explosão e sempre para longe de quem atirou (o inimigo pode ter andado para a frente dela)
				local out = (flat.Magnitude > 1 and flat.Unit or Vector3.zero) + direction * 1.5
				displace(state, state.root.Position + out.Unit * tech.Push, 0.45)
				damageEnemy(player, state, dmg, "skill")
				hits += 1
			end
		end
		hits += Duelo.strike(player, center, tech.DamageMultiplier * force, tech.Push, "skill", function(rel, pad)
			return rel.Magnitude <= radius + pad
		end)
		if hits > 0 then
			registerHit(player, Awakening.EnergyPerSkillHit * hits)
		end
	end)
end

-- Cúpula: quem está dentro não anda nem ataca e leva dano em pulsos. Acaba antes se o dono morrer, sair ou trocar de poder.
local function castDomain(player: Player, power: GameConfig.Power, tech: GameConfig.Technique, root: BasePart, direction: Vector3)
	local center = root.Position
	hold(player, root, direction, tech.Charge + 0.25) -- parado fazendo o sinal de mão
	PowerEffect:FireAllClients(player, power.Id, tech.Id, center, direction)
	task.spawn(function()
		task.wait(tech.Charge)
		local caster = present(player) and rootOf(player)
		local owned = DataManager.get(player)
		if not caster or not owned or owned.EquippedPower ~= power.Id or (caster.Position - center).Magnitude > tech.Radius then
			PowerEffect:FireAllClients(player, power.Id, "DomainEnd", center) -- caiu antes de completar o sinal: não abre
			return
		end
		local finish = os.clock() + tech.Duration
		while os.clock() < finish do
			task.wait(tech.TickInterval)
			local me = present(player) and rootOf(player)
			local data = DataManager.get(player)
			if not me or not data or data.EquippedPower ~= power.Id or (me.Position - center).Magnitude > tech.Radius + 4 then
				PowerEffect:FireAllClients(player, power.Id, "DomainEnd", center)
				return
			end
			local now = os.clock()
			local dmg = math.clamp(hitDamage(player) * tech.DamageMultiplier * momentMultiplier(player), 1, Combat.MaxDamagePerHit)
			local hits = 0
			for _, state in pairs(enemies) do
				if state.alive and (state.root.Position - center).Magnitude <= tech.Radius + (state.config.Reach or 0) then
					state.heldUntil = math.max(state.heldUntil, now + tech.TickInterval + 0.2)
					state.humanoid:MoveTo(state.root.Position)
					damageEnemy(player, state, dmg, "skill")
					hits += 1
				end
			end
			hits += Duelo.strike(player, center, tech.DamageMultiplier * 0.4, 0, "skill", function(rel, pad)
				return rel.Magnitude <= tech.Radius + pad
			end)
			if hits > 0 then
				registerHit(player, 0) -- soma combo, mas não enche a energia
			end
		end
	end)
end

-- Colosso: faz o sinal de mão, invoca e dura até o tempo acabar, o dono morrer, sair ou trocar de poder
local function castTitan(player: Player, power: GameConfig.Power, tech: GameConfig.Technique, root: BasePart, direction: Vector3)
	hold(player, root, direction, tech.Charge + 0.25)
	-- o Despertar passa a acabar junto com o gigante; quem cai e chama de novo no mesmo Despertar fica só com o tempo que restava
	local finish = extendAwake(player, tech.Charge + tech.Duration)
	PowerEffect:FireAllClients(player, power.Id, tech.Id, root.Position, direction)
	task.spawn(function()
		local function fits(): boolean
			local data = DataManager.get(player)
			return present(player) and rootOf(player) ~= nil and data ~= nil and data.EquippedPower == power.Id
		end
		task.wait(tech.Charge)
		if fits() then
			local titan: Titan = { power = power, tech = tech, finish = finish, nextAt = os.clock() + 1, step = 0 }
			titans[player] = titan
			player:SetAttribute("TitanUntil", workspace:GetServerTimeNow() + finish - os.clock()) -- também corta o dano recebido no mar (SeaCreatures)
			while os.clock() < titan.finish and fits() do
				task.wait(0.2)
			end
			if titans[player] == titan then
				titans[player] = nil
			end
		end
		if player.Parent then
			player:SetAttribute("TitanUntil", 0)
		end
		PowerEffect:FireAllClients(player, power.Id, "TitanEnd", root.Position)
	end)
end

StatusEffect.start({ damage = damageEnemy :: any, push = push :: any })
Guarda.onParry = function(player: Player)
	registerHit(player, MoveConfig.Block.ParryEnergy) -- defesa perfeita enche o Despertar
end

-- ARTES (Muralha, Maré, Tengai Shinsen: Gêmeos, Espelho, Sombras, Olhar, Dreno e Queda do Eclipse): as regras ficam no módulo ArtesGuerra
local combatTools: ArtesGuerra.Combat = {
	enemies = enemies :: any,
	effect = PowerEffect,
	root = rootOf,
	hold = hold,
	displace = displace :: any,
	carry = carry :: any,
	push = push :: any,
	damage = damageEnemy :: any,
	registerHit = registerHit,
	amount = function(player: Player, multiplier: number): number
		return math.clamp(hitDamage(player) * multiplier * momentMultiplier(player), 1, Combat.MaxDamagePerHit)
	end,
	owns = function(player: Player, powerId: string): boolean -- ainda no jogo, vivo e com o mesmo poder
		local data = DataManager.get(player)
		return present(player) and rootOf(player) ~= nil and data ~= nil and data.EquippedPower == powerId
	end,
	busy = function(player: Player, time: number)
		busy[player] = math.max(busy[player] or 0, os.clock() + time)
	end,
}
ArtesGuerra.start(combatTools)
Vigia.start({
	enemies = enemies :: any, effect = PowerEffect, hold = hold, amount = combatTools.amount, damage = damageEnemy :: any, push = push :: any,
	root = function(player: Player): BasePart?
		return if present(player) then rootOf(player) else nil
	end,
	busy = function(player: Player): boolean
		return os.clock() < busyUntil(player)
	end,
	landed = function(player: Player)
		registerHit(player, Awakening.EnergyPerHit)
	end,
	extend = extendAwake,
})
Guardiao.start({ effect = PowerEffect, root = function(player: Player): BasePart?
	return if present(player) then rootOf(player) else nil
end, busy = function(player: Player): boolean
	return os.clock() < busyUntil(player)
end })
RoupaSabio.start()
require(script.Parent.Parent:WaitForChild("Social"):WaitForChild("RoupaLoja")).start()
Sabio.start({ hold = hold, root = function(player: Player): BasePart?
	return if present(player) then rootOf(player) else nil
end })
ArtesGuerra.casts.Sage, ArtesGuerra.casts.Toad = Sabio.sage :: any, Sabio.toad :: any
Imperfeito.start({ effect = PowerEffect, hold = hold, armor = Guarda.armor, cool = function(player: Player, time: number)
	local ready = techniqueReadyAt[player] or {}
	techniqueReadyAt[player] = ready
	ready[GameConfig.Imperfeito.Id] = os.clock() + time
	player:SetAttribute(GameConfig.Imperfeito.Id .. "ReadyAt", workspace:GetServerTimeNow() + time)
end, root = function(player: Player): BasePart?
	return if present(player) then rootOf(player) else nil
end, busy = function(player: Player): boolean
	return os.clock() < busyUntil(player)
end })
Elementos.start(combatTools)
Carga.start({ root = rootOf, busy = function(player: Player): boolean
	return os.clock() < busyUntil(player) or titans[player] ~= nil
end, drag = Elementos.drag, spent = function(player: Player, powerId: string, id: string)
	local finish = Elementos.spend(player, powerId, id)
	local ability = PowerConfig.ability(powerId, id)
	if finish and ability and ability.Slot == "Z" then
		player:SetAttribute("SkillReadyAt", finish)
	end
end })
Legiao.start(combatTools)
Tripulacao.start()

TechniqueRequest.OnServerEvent:Connect(function(player: Player, techId: any, dir: any)
	if not RemoteGuard.allow(player, "TechniqueRequest", techId, dir) then
		return
	end
	local data = DataManager.get(player)
	local root = rootOf(player)
	local power = data and GameConfig.getPower(data.EquippedPower)
	if type(techId) ~= "string" or not root or not power then
		return
	end
	local titan = titans[player]
	if titan and titan.power == power then -- com o Colosso em campo valem os golpes dele
		for _, art in ipairs(GameConfig.Arsenal) do
			if art.Id == techId then
				local ready = techniqueReadyAt[player] or {}
				techniqueReadyAt[player] = ready
				local now = os.clock()
				-- espera a chegada dele terminar e o corte anterior bater
				if now < (ready[techId] or 0) or now < busyUntil(player) or now < titan.nextAt - 0.4 then
					return
				end
				if titan.finish - now < art.Charge + 0.3 then -- não daria tempo de acertar: não gasta a recarga
					ready[techId] = now + 0.6
					DataManager.notify(player, "O Sussanô já está partindo", Color3.fromRGB(255, 210, 130))
					return
				end
				ready[techId] = now + art.Cooldown
				player:SetAttribute(techId .. "ReadyAt", workspace:GetServerTimeNow() + art.Cooldown)
				local travel = if art.Shape == "Dash" then art.Range / art.Speed else 0
				titan.nextAt = now + art.Charge + travel + 0.6
				ArtesGuerra.arsenal(player, power, art, root, validDirection(dir, root), function(): boolean
					return present(player) and rootOf(player) ~= nil and titans[player] == titan
				end)
				return
			end
		end
	end
	if Vigia.art(player, power.Id, techId, root, validDirection(dir, root)) then
		return -- com o Vigia da Tempestade em campo valem também os golpes dele
	end
	local ability = PowerConfig.ability(power.Id, techId)
	if ability then -- habilidades por tecla (PowerConfig)
		useAbility(player, power, ability, root, dir)
		return
	end
	for _, tech in ipairs(power.Techniques or {}) do -- só as técnicas do poder equipado
		if tech.Id == techId then
			local ready = techniqueReadyAt[player] or {}
			techniqueReadyAt[player] = ready
			local now = os.clock()
			local art = ArtesGuerra.casts[tech.Kind]
			if now < (ready[techId] or 0) or ((art or tech.Kind == "Repel") and now < busyUntil(player)) or (art and titan) then
				return
			end
			if tech.Kind == "Guardian" then
				local missing = Imperfeito.missing(player)
				if missing or now < busyUntil(player) or titan or root.Anchored then
					ready[techId] = now + 0.6 -- não gasta a recarga
					if missing then
						DataManager.notify(player, missing, tech.Color)
					end
					return
				end
			end
			if tech.Awake and not isAwakened(player) then -- sem gastar a recarga
				ready[techId] = now + 0.6
				DataManager.notify(player, tech.Name .. " só no Despertar (tecla Ctrl)", tech.Color)
				return
			end
			if tech.Kind == "Slash" and (root.Anchored or ((player:GetAttribute("AwakenedUntil") or 0) :: number) - workspace:GetServerTimeNow() < tech.Duration) then
				ready[techId] = now + 0.6 -- a cena não caberia: não gasta a recarga
				DataManager.notify(player, if root.Anchored then "Espere o golpe acabar" else "A Bankai já está acabando", tech.Color)
				return
			end
			if tech.Cost and not Stamina.has(player, tech.Cost) then
				ready[techId] = now + 0.6
				DataManager.notify(player, "Energia insuficiente", Color3.fromRGB(255, 150, 150))
				return
			end
			local charge = Carga.take(player, techId, power.Id)
			ready[techId] = now + tech.Cooldown
			player:SetAttribute(techId .. "ReadyAt", workspace:GetServerTimeNow() + tech.Cooldown)
			if art then
				local done, wait = art(player, power, tech, root, validDirection(dir, root))
				if done and wait then -- passo curto (as fases dos olhos): recarga própria
					ready[techId] = now + wait
					player:SetAttribute(techId .. "ReadyAt", workspace:GetServerTimeNow() + wait)
				end
				if not done then -- sem alvo: não gasta a recarga
					ready[techId] = now + 0.6
					player:SetAttribute(techId .. "ReadyAt", workspace:GetServerTimeNow() + 0.6)
					DataManager.notify(player, if tech.Kind == "Siege" then "Precisa da legião em campo e de um alvo na mira" else "Nenhum alvo na mira", Color3.fromRGB(255, 150, 150))
				elseif tech.Cost then
					Stamina.spend(player, tech.Cost)
				end
			elseif tech.Kind == "Domain" then
				castDomain(player, power, tech, root, validDirection(dir, root))
			elseif tech.Kind == "Guardian" then
				Imperfeito.call(player, power, root, validDirection(dir, root))
			elseif tech.Kind == "Titan" then
				castTitan(player, power, tech, root, validDirection(dir, root))
			else
				castRepel(player, power, tech, root, validDirection(dir, root), charge)
			end
			return
		end
	end
end)

--------------------------------------------------------------------------------
-- PANCADA DO BOSS: círculo vermelho de aviso e depois uma onda que empurra (o empurrão é aplicado pelo
-- cliente de cada jogador atingido, que é dono da física do próprio personagem)
--------------------------------------------------------------------------------
local bossFx = Instance.new("Folder")
bossFx.Name = "BossFx"
bossFx.Parent = workspace

local Swing = MoveConfig.EnemySwing
local function bossSlam(state: EnemyState)
	local pos = state.root.Position
	local groundY = pos.Y - 3 * state.config.Scale
	local radius = BossSlam.Radius * (state.enraged and 1.25 or 1)
	local ring = Instance.new("Part")
	ring.Name = "SlamWarning"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 40, 40)
	ring.Transparency = 0.55
	ring.Size = Vector3.new(0.3, 2, 2)
	ring.CFrame = CFrame.new(pos.X, groundY + 0.6, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = bossFx
	TweenService:Create(ring, TweenInfo.new(BossSlam.Warning, Enum.EasingStyle.Linear), { Size = Vector3.new(0.3, radius * 2, radius * 2) }):Play()
	Debris:AddItem(ring, BossSlam.Warning + 0.1)
	state.humanoid:MoveTo(state.root.Position) -- para enquanto carrega
	if Feras.of(state.config) then
		Feras.slam(state.model, BossSlam.Warning)
	end
	task.delay(math.max(0, BossSlam.Warning - 0.25), function()
		if state.alive then
			EnemySkin.attack(state.model) -- o golpe chega junto com a pancada
		end
	end)
	task.delay(BossSlam.Warning, function()
		if not state.alive or os.clock() < state.heldUntil then -- um domínio cancela a pancada
			return
		end
		for _, player in ipairs(Players:GetPlayers()) do -- esquiva, guarda e defesa perfeita valem contra a onda
			local root = rootOf(player)
			if root and ((root.Position - pos) * Vector3.new(1, 0, 1)).Magnitude <= radius then
				Guarda.hurt(root, Swing.SlamDamage, { from = pos, heavy = true, parried = function()
					state.heldUntil = math.max(state.heldUntil, os.clock() + MoveConfig.Block.ParryStun * MoveConfig.BossHold)
				end })
			end
		end
		PowerEffect:FireAllClients(nil, "", "BossSlam", Vector3.new(pos.X, groundY, pos.Z), Vector3.new(radius, BossSlam.Knockback, 0))
	end)
end

-- GOLPE DO INIMIGO COMUM: avisa (atributo "Windup" = hora em que bate), espera e acerta quem continuar perto.
-- Esquiva, guarda e defesa perfeita valem; a defesa perfeita deixa o inimigo tonto.
local function swingAt(state: EnemyState, now: number, roots: { BasePart })
	if now < state.nextSwing or now < state.heldUntil or (state.config.IsBoss and state.nextSlam - now < Swing.Windup + 0.5) then
		return
	end
	local beast = Feras.of(state.config)
	local reach = if beast then beast.Reach else Swing.Reach + 2.4 * (state.config.Scale - 1)
	local target, best = nil, reach
	for _, root in ipairs(roots) do
		local gap = (root.Position - state.root.Position).Magnitude
		if gap < best then
			target, best = root, gap
		end
	end
	if not target then
		return
	end
	CrewEffect:FireAllClients("Claw", state.root.Position, target.Position, reach)
	state.nextSwing = now + Swing.Every * (0.85 + math.random() * 0.4) * (if state.enraged then 0.7 else 1)
	state.model:SetAttribute("Windup", workspace:GetServerTimeNow() + Swing.Windup)
	EnemySkin.attack(state.model)
	task.delay(Swing.Windup, function()
		if not state.alive or os.clock() < state.heldUntil then
			return -- apanhou no meio do golpe: ele falha
		end
		local root = target :: BasePart
		if not root.Parent or (root.Position - state.root.Position).Magnitude > reach + 2.5 then
			return -- saiu de perto a tempo
		end
		local owner = Players:GetPlayerFromCharacter(root.Parent :: Model)
		local power = owner and GameConfig.getPower(owner:GetAttribute("EquippedPower") :: any)
		if owner and power and power.InfinityRadius then
			return -- o Véu Infinito segura o golpe
		end
		local amount = (if state.config.IsBoss then Swing.BossDamage else Swing.Damage) * (1 + 0.2 * math.max(0, math.log10(state.config.MaxHealth / 100)))
		if owner and owner:GetAttribute("AutoFarm") == true then
			amount *= Swing.AutoFarmShare -- quem está no automático não morre à toa
		end
		Guarda.hurt(root, amount, { from = state.root.Position, heavy = state.config.IsBoss, parried = function()
			state.heldUntil = math.max(state.heldUntil, os.clock() + MoveConfig.Block.ParryStun * (if state.config.IsBoss then MoveConfig.BossHold else 1))
			state.model:SetAttribute("FX_Atordoado", workspace:GetServerTimeNow() + MoveConfig.Block.ParryStun)
		end })
	end)
end

local function thinkBoss(state: EnemyState, now: number)
	if now < state.nextSlam or now < state.heldUntil then
		return
	end
	local interval = BossSlam.Interval * (state.enraged and 0.6 or 1)
	for _, player in ipairs(Players:GetPlayers()) do
		local root = rootOf(player)
		if root and (root.Position - state.root.Position).Magnitude < BossSlam.Radius + 12 then
			state.nextSlam = now + interval
			bossSlam(state)
			return
		end
	end
	state.nextSlam = now + 1
end

--------------------------------------------------------------------------------
-- LAÇOS: IA dos inimigos, Auto-Train e Auto-Farm
--------------------------------------------------------------------------------
local function nearestEnemy(root: BasePart, range: number): EnemyState?
	local best, bestDist = nil, math.huge
	for _, state in pairs(enemies) do
		if state.alive then
			local d = (state.root.Position - root.Position).Magnitude
			if d <= range + GameConfig.reachOf(state.config) and d < bestDist then
				best, bestDist = state, d
			end
		end
	end
	return best
end

-- DORMIR LONGE DOS JOGADORES: inimigo sem ninguém a menos de WAKE studs fica preso no lugar, sem física e sem pensar.
-- É a maior economia do servidor: em cada momento só trabalham os inimigos que alguém consegue ver.
local WAKE, SLEEP = 230, 270
local function rest(state: EnemyState, now: number, roots: { BasePart }): boolean
	if now < state.nextLook then
		return state.asleep
	end
	state.nextLook = now + 0.4 + math.random() * 0.2
	local at, limit = state.root.Position, if state.asleep then WAKE else SLEEP
	local alone = true
	for _, root in ipairs(roots) do
		if (root.Position - at).Magnitude < limit then
			alone = false
			break
		end
	end
	if alone and not state.asleep and state.root.AssemblyLinearVelocity.Magnitude > 0.6 then
		state.humanoid:MoveTo(state.root.Position) -- primeiro para de andar; dorme na próxima conferida
	elseif alone ~= state.asleep then
		state.asleep = alone
		state.root.Anchored = alone
		state.humanoid.EvaluateStateMachine = not alone
		EnemySkin.doze(state.model, alone)
		local gui = state.model:FindFirstChild("HealthGui")
		if gui and gui:IsA("BillboardGui") then
			gui.Enabled = not alone -- a placa de nome só aparece a menos de 250 studs
		end
	end
	return state.asleep
end

task.spawn(setupSpawns)

local lastAutoFarm: { [Player]: number } = {}
task.spawn(function()
	while true do
		task.wait(0.1)
		local now = os.clock()
		local roots: { BasePart } = {}
		for _, player in ipairs(Players:GetPlayers()) do
			local root = rootOf(player)
			if root and not player:GetAttribute("NoMenu") then
				table.insert(roots, root)
			end
		end
		for _, state in pairs(enemies) do
			if SeaCreatures.is(state.config) then
				if state.alive and SeaCreatures.think(state, state.spawnPart.Position, roots, now) then
					state.health, state.enraged = state.config.MaxHealth, false -- o Kraken voltou para o fundo: descansa
					table.clear(state.damageBy)
					state.model:SetAttribute("Enraged", nil)
					updateHealthGui(state)
				end
			elseif state.alive and not rest(state, now, roots) then
				updateSpeed(state, now)
				thinkEnemy(state, now)
				swingAt(state, now, roots)
				if state.config.IsBoss then
					thinkBoss(state, now)
				end
			end
		end
		StatusEffect.step(now)
		Vigia.step(now)
		Imperfeito.step(now)
		Sabio.step(now)
		Guardiao.step(now)
		-- combo zera sem acertos; despertar acaba no tempo
		for player, f in pairs(fighters) do
			if f.combo > 0 and now - f.lastHitAt > Combat.ComboWindow then
				f.combo = 0
				player:SetAttribute("Combo", 0)
			end
			if player:GetAttribute("Awakened") == true and now >= f.awakenUntil then
				player:SetAttribute("Awakened", false)
			end
			local data = DataManager.get(player)
			if player:GetAttribute(GameConfig.Banshoman.Attribute) == true and (player:GetAttribute("Awakened") ~= true or (data and data.EquippedPower) ~= GameConfig.Banshoman.Power) then
				player:SetAttribute(GameConfig.Banshoman.Attribute, false)
			end
			ArtesGuerra.eyeBonus(player, data and data.EquippedPower) -- apaga os olhos de quem trocou de poder
		end
		for _, player in ipairs(Players:GetPlayers()) do
			if DataManager.get(player) then
				if player:GetAttribute("AutoTrain") == true and now - (lastAutoTrain[player] or 0) >= Training.AutoTrainInterval then
					lastAutoTrain[player] = now
					DataManager.addKi(player, kiPerTrain(player) * Training.AutoTrainEfficiency)
				end
				if player:GetAttribute("AutoFarm") == true and now - (lastAutoFarm[player] or 0) >= Combat.AutoFarmInterval then
					lastAutoFarm[player] = now
					local root = rootOf(player)
					local target = root and nearestEnemy(root, Combat.AttackRange)
					if target then
						tryAttack(player, target)
					end
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastTrain[player] = nil
	lastAutoTrain[player] = nil
	lastAttack[player], aerialAt[player], finishAt[player] = nil, nil, nil
	lastAutoFarm[player] = nil
	skillReadyAt[player] = nil
	fighters[player] = nil
	techniqueReadyAt[player] = nil
	titans[player] = nil
	chainStep[player] = nil
	busy[player] = nil
	lockedNotice[player] = nil
	for _, state in pairs(enemies) do
		state.damageBy[player] = nil
	end
end)
