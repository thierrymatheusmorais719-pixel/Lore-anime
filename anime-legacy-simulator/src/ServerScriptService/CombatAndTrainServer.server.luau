--!strict
-- CombatAndTrainServer (Script) — ServerScriptService > CombatAndTrainServer
-- * Treino de Ki (clique e Auto-Train), com cooldown por jogador no servidor.
-- * Inimigos: nascem nas Parts de Workspace.Islands.<Ilha>.EnemySpawns (atributo EnemyId), andam perto do ponto de
--   nascimento, perseguem jogadores próximos, morrem e renascem depois de RespawnTime.
-- * Golpe (AttackRequest) e Skill em área (SkillRequest): distância, cooldown e dano calculados AQUI.
-- * Auto-Farm: o servidor ataca o inimigo mais perto dentro do alcance; o cliente só anda até ele.
-- * Combo (bônus de dano por acertos seguidos), Crítico (sorteado aqui), Energia + Despertar (tecla Q),
--   Golpe Final (tecla R: raio em linha) e a pancada do boss com aviso. Tudo calculado no servidor.
-- O cliente nunca diz quanto dano deu nem quanto Ki ganhou: ele só pede a ação.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local EnemyRig = require(script.Parent:WaitForChild("EnemyRig"))

local TrainRequest = DataManager.remote("TrainRequest", "RemoteEvent") :: RemoteEvent
local AttackRequest = DataManager.remote("AttackRequest", "RemoteEvent") :: RemoteEvent
local SkillRequest = DataManager.remote("SkillRequest", "RemoteEvent") :: RemoteEvent
local SetAutoTrain = DataManager.remote("SetAutoTrain", "RemoteEvent") :: RemoteEvent
local SetAutoFarm = DataManager.remote("SetAutoFarm", "RemoteEvent") :: RemoteEvent
local DamageIndicator = DataManager.remote("DamageIndicator", "RemoteEvent") :: RemoteEvent
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent
local AwakenRequest = DataManager.remote("AwakenRequest", "RemoteEvent") :: RemoteEvent
local UltimateRequest = DataManager.remote("UltimateRequest", "RemoteEvent") :: RemoteEvent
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
type Fighter = { combo: number, lastHitAt: number, energy: number, awakenUntil: number, ultReadyAt: number }
local fighters: { [Player]: Fighter } = {}

local function fighter(player: Player): Fighter
	local f = fighters[player]
	if not f then
		f = { combo = 0, lastHitAt = 0, energy = 0, awakenUntil = 0, ultReadyAt = 0 }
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
	return (1 + bonus) * (isAwakened(player) and Awakening.DamageMultiplier or 1)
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
	if not isAwakened(player) and energy > 0 then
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

local function hitDamage(player: Player): number
	local data = DataManager.get(player)
	if not data then
		return 0
	end
	local powerMult, rebirthMult = DataManager.multipliers(player)
	local dmg = (Combat.BaseDamage + data.Ki * Combat.KiToDamage) * powerMult * rebirthMult
	return math.clamp(math.floor(dmg), 1, Combat.MaxDamagePerHit)
end

--------------------------------------------------------------------------------
-- TREINO DE KI
--------------------------------------------------------------------------------
local lastTrain: { [Player]: number } = {}
local lastAutoTrain: { [Player]: number } = {}

local function kiPerTrain(player: Player): number
	local powerMult, rebirthMult = DataManager.multipliers(player)
	local island = GameConfig.getIsland(currentIsland(player))
	local awake = isAwakened(player) and Awakening.KiMultiplier or 1
	return Training.BaseKiPerTrain * powerMult * rebirthMult * (island and island.KiMultiplier or 1) * awake
end

TrainRequest.OnServerEvent:Connect(function(player: Player)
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
	if type(enabled) ~= "boolean" then
		return
	end
	player:SetAttribute("AutoTrain", enabled)
end)

SetAutoFarm.OnServerEvent:Connect(function(player: Player, enabled: any)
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
}

local enemiesFolder = workspace:FindFirstChild("Enemies")
if not enemiesFolder then
	local f = Instance.new("Folder")
	f.Name = "Enemies"
	f.Parent = workspace
	enemiesFolder = f
end

local enemies: { [Model]: EnemyState } = {}

-- Boneco simples de blocos (usado quando não há template em ServerStorage.EnemyTemplates).
local function buildDummy(config: GameConfig.Enemy): Model
	local s = config.Scale
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * s
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local skin = Color3.fromRGB(240, 200, 160)
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), config.BodyColor)
	root.Transparency = 1
	root.CanCollide = false
	local torso = part("Torso", Vector3.new(2, 2, 1), config.BodyColor)
	local head = part("Head", Vector3.new(2, 1, 1), skin)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = head
	local dark = config.BodyColor:Lerp(Color3.new(0, 0, 0), 0.35)
	local limbs: { [string]: BasePart } = {
		Head = head,
		["Left Arm"] = part("Left Arm", Vector3.new(1, 2, 1), skin),
		["Right Arm"] = part("Right Arm", Vector3.new(1, 2, 1), skin),
		["Left Leg"] = part("Left Leg", Vector3.new(1, 2, 1), dark),
		["Right Leg"] = part("Right Leg", Vector3.new(1, 2, 1), dark),
	}
	root.CFrame = CFrame.new()
	torso.CFrame = CFrame.new()
	for name, p in pairs(limbs) do
		p.CFrame = EnemyRig.restCFrame(name, s)
	end
	EnemyRig.join(root, torso, limbs, s)
	if config.IsBoss then
		-- coroa do boss
		local crown = part("Crown", Vector3.new(2.2, 0.5, 1.2), Color3.fromRGB(255, 200, 40))
		crown.Material = Enum.Material.Neon
		crown.CFrame = head.CFrame * CFrame.new(0, 0.8 * s, 0)
		EnemyRig.attach(head, crown)
	end
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.RequiresNeck = false -- o boneco de blocos nunca "morre" pelo Humanoid; a vida real fica no servidor
	hum.Parent = model
	model.PrimaryPart = root
	return model
end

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
	name.Font = Enum.Font.GothamBlack
	name.TextScaled = true
	name.TextColor3 = state.config.IsBoss and Color3.fromRGB(255, 200, 60) or Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.2
	name.Text = state.config.Name
	name.Parent = gui
	local bar = Instance.new("Frame")
	bar.Position = UDim2.new(0, 0, 0.55, 0)
	bar.Size = UDim2.new(1, 0, 0.4, 0)
	bar.BackgroundColor3 = Color3.fromRGB(30, 20, 30)
	bar.BorderSizePixel = 0
	bar.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = state.config.IsBoss and Color3.fromRGB(230, 50, 70) or Color3.fromRGB(90, 220, 90)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local c2 = corner:Clone()
	c2.Parent = fill
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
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
	if template and template:IsA("Model") and template:FindFirstChildOfClass("Humanoid") and template:FindFirstChild("HumanoidRootPart") then
		model = template:Clone() :: Model -- rig pronto (feito no Rig Builder)
	else
		-- skin importada de modelos/<Id>.glb: o EnemyRig monta o personagem; sem skin, boneco de blocos
		model = (template and EnemyRig.assemble(template, config.Scale)) or buildDummy(config)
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
	model:PivotTo(spawnPart.CFrame * CFrame.new(0, 3 * config.Scale, 0))
	model.Parent = enemiesFolder
	-- física do inimigo fica com o servidor (o cliente não consegue mover/teleportar o NPC)
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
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
	}
	enemies[model] = state
	makeHealthGui(state)
	updateHealthGui(state)
end

local function killEnemy(state: EnemyState)
	state.alive = false
	state.model:SetAttribute("Alive", false)
	-- recompensa: quem deu pelo menos 10% da vida ganha a recompensa inteira (justo em grupo)
	local threshold = state.config.MaxHealth * 0.1
	for player, dealt in pairs(state.damageBy) do
		if player.Parent and dealt >= threshold and DataManager.get(player) then
			local _, rebirthMult = DataManager.multipliers(player)
			DataManager.addYen(player, math.floor(state.config.YenReward * rebirthMult))
			DataManager.addKi(player, state.config.KiReward * rebirthMult)
			DataManager.addKill(player)
			DataManager.notify(player, string.format("+%s Ienes  ·  %s derrotado", DataManager.format(state.config.YenReward * rebirthMult), state.config.Name),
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
	task.delay(1.2, function()
		enemies[model] = nil
		model:Destroy()
	end)
	task.delay(config.RespawnTime, function()
		if spawnPart.Parent then
			spawnEnemy(spawnPart, config)
		end
	end)
end

local function enrage(state: EnemyState)
	state.enraged = true
	state.humanoid.WalkSpeed = state.config.WalkSpeed * 1.5
	state.model:SetAttribute("Enraged", true)
	for _, d in ipairs(state.model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Torso" then
			d.Color = d.Color:Lerp(Color3.fromRGB(255, 30, 30), 0.5)
		end
	end
	-- skin com textura não muda de cor: o contorno vermelho mostra a fúria em qualquer modelo
	local glow = Instance.new("Highlight")
	glow.Name = "RageGlow"
	glow.FillColor = Color3.fromRGB(255, 40, 20)
	glow.FillTransparency = 0.75
	glow.OutlineColor = Color3.fromRGB(255, 90, 40)
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = state.model
	local fire = Instance.new("Fire")
	fire.Color = Color3.fromRGB(255, 60, 30)
	fire.SecondaryColor = Color3.fromRGB(255, 200, 60)
	fire.Size = 6 * state.config.Scale
	fire.Heat = 12
	fire.Parent = state.root
	PowerEffect:FireAllClients(nil, "", "BossRage", state.root.Position)
	DataManager.notifyAll(state.config.Name .. " está ENFURECIDO!", Color3.fromRGB(255, 70, 50))
end

-- Aplica dano de um jogador; `kind` = "hit" | "skill" | "ult". Devolve o dano dado.
-- O crítico é sorteado aqui (o cliente só recebe o resultado para desenhar o número).
local function damageEnemy(player: Player, state: EnemyState, amount: number, kind: string): number
	if not state.alive or amount <= 0 then
		return 0
	end
	local crit = rng:NextNumber() < Combat.CritChance
	if crit then
		amount = math.min(amount * Combat.CritMultiplier, Combat.MaxDamagePerHit)
	end
	amount = math.floor(amount)
	local dealt = math.min(amount, state.health)
	state.health -= dealt
	state.damageBy[player] = (state.damageBy[player] or 0) + dealt
	updateHealthGui(state)
	DamageIndicator:FireClient(player, state.root.Position + Vector3.new(0, 2 * state.config.Scale, 0), amount, kind, crit)
	if state.health <= 0 then
		killEnemy(state)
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
	local count = 0
	for _, island in ipairs(islands:GetChildren()) do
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
	print(string.format("[CombatAndTrainServer] %d inimigos criados", count))
end

-- IA simples: persegue o jogador mais perto dentro de 35 studs do ponto de nascimento; senão volta e passeia
local function thinkEnemy(state: EnemyState, now: number)
	if now < state.nextThink then
		return
	end
	state.nextThink = now + 0.5 + math.random() * 0.3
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
		if root and (root.Position - home).Magnitude < 45 then
			local d = (root.Position - state.root.Position).Magnitude
			if d < bestDist then
				best, bestDist = root, d
			end
		end
	end
	if best then
		if bestDist > 4 * state.config.Scale then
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
-- GOLPE E SKILL
--------------------------------------------------------------------------------
local lastAttack: { [Player]: number } = {}
local skillReadyAt: { [Player]: number } = {}

local function inRange(root: BasePart, state: EnemyState, range: number): boolean
	-- alcance medido até a borda do inimigo (inimigos grandes contam o tamanho)
	return (root.Position - state.root.Position).Magnitude <= range + 2 * state.config.Scale
end

local function tryAttack(player: Player, state: EnemyState): boolean
	local root = rootOf(player)
	if not root or not state.alive or not inRange(root, state, Combat.AttackRange) then
		return false
	end
	local now = os.clock()
	if now - (lastAttack[player] or 0) < Combat.AttackCooldown then
		return false
	end
	lastAttack[player] = now
	damageEnemy(player, state, hitDamage(player) * momentMultiplier(player), "hit")
	registerHit(player, Awakening.EnergyPerHit)
	PowerEffect:FireAllClients(player, "", "Hit", state.root.Position)
	return true
end

AttackRequest.OnServerEvent:Connect(function(player: Player, target: any)
	if typeof(target) ~= "Instance" or not target:IsA("Model") then
		return
	end
	local state = enemies[target :: Model]
	if state and DataManager.get(player) then
		tryAttack(player, state)
	end
end)

SkillRequest.OnServerEvent:Connect(function(player: Player)
	local data = DataManager.get(player)
	local root = rootOf(player)
	if not data or not root then
		return
	end
	local power = GameConfig.getPower(data.EquippedPower)
	if not power then
		return
	end
	local now = os.clock()
	if now < (skillReadyAt[player] or 0) then
		return -- ainda em recarga
	end
	skillReadyAt[player] = now + power.SkillCooldown
	player:SetAttribute("SkillReadyAt", workspace:GetServerTimeNow() + power.SkillCooldown)
	local dmg = math.clamp(hitDamage(player) * power.SkillDamageMultiplier * momentMultiplier(player), 1, Combat.MaxDamagePerHit)
	local hits = 0
	for _, state in pairs(enemies) do
		if state.alive and inRange(root, state, power.SkillRadius) then
			damageEnemy(player, state, dmg, "skill")
			hits += 1
		end
	end
	if hits > 0 then
		registerHit(player, Awakening.EnergyPerSkillHit * hits)
	end
	PowerEffect:FireAllClients(player, power.Id, "Skill", root.Position)
end)

--------------------------------------------------------------------------------
-- DESPERTAR (Q) e GOLPE FINAL (R)
--------------------------------------------------------------------------------
AwakenRequest.OnServerEvent:Connect(function(player: Player)
	local data = DataManager.get(player)
	local root = rootOf(player)
	if not data or not root then
		return
	end
	local f = fighter(player)
	if isAwakened(player) or f.energy < Awakening.MaxEnergy then
		return -- energia não está cheia (o cliente não decide isso)
	end
	f.energy = 0
	f.awakenUntil = os.clock() + Awakening.Duration
	player:SetAttribute("Energy", 0)
	player:SetAttribute("AwakenedUntil", workspace:GetServerTimeNow() + Awakening.Duration)
	player:SetAttribute("Awakened", true) -- o GachaAndRebirthServer deixa a aura mais forte
	PowerEffect:FireAllClients(player, data.EquippedPower, "Awaken", root.Position)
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

UltimateRequest.OnServerEvent:Connect(function(player: Player, dir: any)
	local data = DataManager.get(player)
	local root = rootOf(player)
	if not data or not root then
		return
	end
	local power = GameConfig.getPower(data.EquippedPower)
	if not power then
		return
	end
	local f = fighter(player)
	local now = os.clock()
	if now < f.ultReadyAt then
		return
	end
	local cooldown = power.UltimateCooldown * (isAwakened(player) and Awakening.UltimateCooldownMultiplier or 1)
	f.ultReadyAt = now + cooldown
	player:SetAttribute("UltimateReadyAt", workspace:GetServerTimeNow() + cooldown)
	local direction = validDirection(dir, root)
	local origin = root.Position
	local dmg = math.clamp(hitDamage(player) * power.UltimateDamageMultiplier * momentMultiplier(player), 1, Combat.MaxDamagePerHit)
	local hits = 0
	for _, state in pairs(enemies) do
		if state.alive then
			local rel = state.root.Position - origin
			local flat = Vector3.new(rel.X, 0, rel.Z)
			local along = flat:Dot(direction)
			local side = (flat - direction * along).Magnitude
			local pad = 2 * state.config.Scale
			if along >= -pad and along <= power.UltimateLength + pad and side <= power.UltimateWidth / 2 + pad and math.abs(rel.Y) < 30 then
				damageEnemy(player, state, dmg, "ult")
				hits += 1
			end
		end
	end
	if hits > 0 then
		registerHit(player, Awakening.EnergyPerSkillHit * hits)
	end
	PowerEffect:FireAllClients(player, power.Id, "Ultimate", origin, direction)
end)

--------------------------------------------------------------------------------
-- PANCADA DO BOSS: círculo vermelho de aviso e depois uma onda que empurra (o empurrão é aplicado pelo
-- cliente de cada jogador atingido, que é dono da física do próprio personagem)
--------------------------------------------------------------------------------
local bossFx = Instance.new("Folder")
bossFx.Name = "BossFx"
bossFx.Parent = workspace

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
	task.delay(BossSlam.Warning, function()
		if not state.alive then
			return
		end
		PowerEffect:FireAllClients(nil, "", "BossSlam", Vector3.new(pos.X, groundY, pos.Z), Vector3.new(radius, BossSlam.Knockback, 0))
	end)
end

local function thinkBoss(state: EnemyState, now: number)
	if now < state.nextSlam then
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
			if d <= range + 2 * state.config.Scale and d < bestDist then
				best, bestDist = state, d
			end
		end
	end
	return best
end

task.spawn(setupSpawns)

local lastAutoFarm: { [Player]: number } = {}
task.spawn(function()
	while true do
		task.wait(0.1)
		local now = os.clock()
		for _, state in pairs(enemies) do
			if state.alive then
				thinkEnemy(state, now)
				if state.config.IsBoss then
					thinkBoss(state, now)
				end
			end
		end
		-- combo zera sem acertos; despertar acaba no tempo
		for player, f in pairs(fighters) do
			if f.combo > 0 and now - f.lastHitAt > Combat.ComboWindow then
				f.combo = 0
				player:SetAttribute("Combo", 0)
			end
			if player:GetAttribute("Awakened") == true and now >= f.awakenUntil then
				player:SetAttribute("Awakened", false)
			end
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
	lastAttack[player] = nil
	lastAutoFarm[player] = nil
	skillReadyAt[player] = nil
	fighters[player] = nil
	for _, state in pairs(enemies) do
		state.damageBy[player] = nil
	end
end)
