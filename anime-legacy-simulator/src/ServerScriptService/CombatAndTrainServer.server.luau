--!strict
-- CombatAndTrainServer (Script) — ServerScriptService > CombatAndTrainServer
-- * Treino de Ki (clique e Auto-Train), com cooldown por jogador no servidor.
-- * Inimigos: nascem nas Parts de Workspace.Islands.<Ilha>.EnemySpawns (atributo EnemyId), andam perto do ponto de
--   nascimento, perseguem jogadores próximos, morrem e renascem depois de RespawnTime.
-- * Golpe (AttackRequest) e Skill em área (SkillRequest): distância, cooldown e dano calculados AQUI.
-- * Auto-Farm: o servidor ataca o inimigo mais perto dentro do alcance; o cliente só anda até ele.
-- O cliente nunca diz quanto dano deu nem quanto Ki ganhou: ele só pede a ação.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local TrainRequest = DataManager.remote("TrainRequest", "RemoteEvent") :: RemoteEvent
local AttackRequest = DataManager.remote("AttackRequest", "RemoteEvent") :: RemoteEvent
local SkillRequest = DataManager.remote("SkillRequest", "RemoteEvent") :: RemoteEvent
local SetAutoTrain = DataManager.remote("SetAutoTrain", "RemoteEvent") :: RemoteEvent
local SetAutoFarm = DataManager.remote("SetAutoFarm", "RemoteEvent") :: RemoteEvent
local DamageIndicator = DataManager.remote("DamageIndicator", "RemoteEvent") :: RemoteEvent
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent

local Training = GameConfig.Training
local Combat = GameConfig.Combat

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
	return Training.BaseKiPerTrain * powerMult * rebirthMult * (island and island.KiMultiplier or 1)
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
	local limbs = {
		{ "Left Arm", Vector3.new(-1.5, 0, 0), skin },
		{ "Right Arm", Vector3.new(1.5, 0, 0), skin },
		{ "Left Leg", Vector3.new(-0.5, -2, 0), config.BodyColor:Lerp(Color3.new(0, 0, 0), 0.35) },
		{ "Right Leg", Vector3.new(0.5, -2, 0), config.BodyColor:Lerp(Color3.new(0, 0, 0), 0.35) },
	}
	local function weld(a: BasePart, b: BasePart, offset: Vector3, jointName: string?)
		b.CFrame = a.CFrame * CFrame.new(offset * s)
		local w = Instance.new("Motor6D")
		w.Name = jointName or (b.Name .. "Joint")
		w.Part0 = a
		w.Part1 = b
		w.C0 = CFrame.new(offset * s)
		w.Parent = a
	end
	root.CFrame = CFrame.new()
	weld(root, torso, Vector3.zero)
	weld(torso, head, Vector3.new(0, 1.5, 0), "Neck")
	for _, l in ipairs(limbs) do
		local p = part(l[1] :: string, Vector3.new(1, 2, 1), l[3] :: Color3)
		weld(torso, p, l[2] :: Vector3)
	end
	if config.IsBoss then
		-- coroa do boss
		local crown = part("Crown", Vector3.new(2.2, 0.5, 1.2), Color3.fromRGB(255, 200, 40))
		crown.Material = Enum.Material.Neon
		weld(head, crown, Vector3.new(0, 0.8, 0))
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
	gui.StudsOffset = Vector3.new(0, 3.2 * state.config.Scale + 1, 0)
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
		model = template:Clone()
	else
		model = buildDummy(config)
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

-- Aplica dano de um jogador; devolve o dano dado.
local function damageEnemy(player: Player, state: EnemyState, amount: number, isSkill: boolean): number
	if not state.alive or amount <= 0 then
		return 0
	end
	local dealt = math.min(amount, state.health)
	state.health -= dealt
	state.damageBy[player] = (state.damageBy[player] or 0) + dealt
	updateHealthGui(state)
	DamageIndicator:FireClient(player, state.root.Position + Vector3.new(0, 2 * state.config.Scale, 0), math.floor(amount), isSkill)
	if state.health <= 0 then
		killEnemy(state)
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
	damageEnemy(player, state, hitDamage(player), false)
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
	local dmg = math.clamp(math.floor(hitDamage(player) * power.SkillDamageMultiplier), 1, Combat.MaxDamagePerHit)
	for _, state in pairs(enemies) do
		if state.alive and inRange(root, state, power.SkillRadius) then
			damageEnemy(player, state, dmg, true)
		end
	end
	PowerEffect:FireAllClients(player, power.Id, "Skill", root.Position)
end)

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
	for _, state in pairs(enemies) do
		state.damageBy[player] = nil
	end
end)
