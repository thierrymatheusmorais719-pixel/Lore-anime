--!strict
-- SeaCreatures (ModuleScript) — ServerScriptService > World > Sea > SeaCreatures
-- Corpo e cérebro dos inimigos do mar (tubarões e Boss Kraken). O CombatAndTrainServer cuida de vida, dano recebido e
-- recompensa; aqui ficam o movimento e os golpes deles. Todo dano em jogador é decidido aqui, com a posição que o
-- servidor vê na hora do impacto. O desenho e a animação são feitos no cliente (SeaLifeClient e KrakenClient).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local Guarda = require(ServerScriptService:WaitForChild("Combat"):WaitForChild("Guarda"))
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent

local SeaCreatures = {}
local WATER = SeaConfig.Water
local FLAT = Vector3.new(1, 0, 1)
local Shark, Kraken = SeaLifeConfig.Shark, SeaLifeConfig.Kraken

-- o que o combate empresta: o resto do estado do inimigo é dele
export type Creature = { model: Model, root: BasePart, config: GameConfig.Enemy, alive: boolean, enraged: boolean, heldUntil: number }
type Brain = {
	yaw: number, orbit: number, nextBite: number, last: number, shores: { any }, -- tubarão
	awake: boolean, risen: number, lastSeen: number, nextSlam: number, nextInk: number, nextRoar: number, -- kraken
}
local brains: { [Model]: Brain } = setmetatable({}, { __mode = "k" }) :: any -- o combate guarda o modelo; sumiu lá, some aqui

function SeaCreatures.is(config: GameConfig.Enemy): boolean
	return config.IslandId == "Mar"
end

-- pontos de nascimento (peças invisíveis com o atributo EnemyId, como nas ilhas)
function SeaCreatures.spawns(parent: Instance): { BasePart }
	local list = {}
	local function put(id: string, at: Vector3)
		local p = Instance.new("Part")
		p.Name = id .. "Spawn"
		p.Size = Vector3.one
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Position = Vector3.new(at.X, WATER, at.Z)
		p:SetAttribute("EnemyId", id)
		p.Parent = parent
		table.insert(list, p)
	end
	for _, home in ipairs(Shark.Homes) do
		put("Tubarao", home)
	end
	put("BossKraken", Kraken.Lair)
	return list
end

local function block(name: string, size: Vector3, solid: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Transparency = 1
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = solid
	p.CanQuery = true -- o clique do jogador acerta aqui
	return p
end

function SeaCreatures.create(config: GameConfig.Enemy, at: Vector3): Model
	local model = Instance.new("Model")
	local boss = config.IsBoss
	local root = block("HumanoidRootPart", if boss then Vector3.new(4, 4, 4) else Vector3.new(6, 6, 26) * Shark.Size, false)
	root.CanQuery = not boss
	root.CFrame = CFrame.new(at.X, WATER + (if boss then 20 else -2), at.Z)
	root.Parent = model
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid") -- só para o combate reconhecer: não anda nem morre sozinho
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	if boss then
		local body = block("Body", Vector3.new(90, Kraken.Body * 2, Kraken.Body * 2), false)
		body.Shape = Enum.PartType.Cylinder
		body.CFrame = CFrame.new(at.X, WATER + 35, at.Z) * CFrame.Angles(0, 0, math.rad(90))
		body.CanQuery = false
		body.Parent = model
		model:SetAttribute("Risen", 0) -- hora do servidor em que começou a subir; 0 = no fundo
	else
		for i, home in ipairs(Shark.Homes) do -- cada ponto de ronda tem sempre a mesma aparência
			if ((home - at) * FLAT).Magnitude < 1 then
				model:SetAttribute("Skin", Shark.Skins[(i - 1) % #Shark.Skins + 1])
			end
		end
	end
	local now = os.clock()
	brains[model] = { yaw = math.random() * 6.28, orbit = math.random() * 6.28, nextBite = 0, last = now, shores = SeaTerrain.shoresNear(at.X, at.Z, Shark.Leash + 100),
		awake = false, risen = 0, lastSeen = now, nextSlam = 0, nextInk = 0, nextRoar = 0 }
	return model
end

-- o Kraken só leva dano depois de sair da água
function SeaCreatures.canHit(model: Model): boolean
	local brain = brains[model]
	return not brain or model:GetAttribute("Risen") == nil or (brain.awake and os.clock() >= brain.risen)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function hurt(root: BasePart, amount: number)
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		local owner = Players:GetPlayerFromCharacter(root.Parent :: Model)
		if owner and Guarda.block(owner) then
			return -- Espelho de Guerra ou Dreno de Ki: o golpe não entra
		end
		if owner and ((owner:GetAttribute("TitanUntil") or 0) :: number) > workspace:GetServerTimeNow() then
			amount *= 0.4 -- a armadura do Colosso segura boa parte
		end
		humanoid:TakeDamage(amount) -- respeita o ForceField de quem acabou de nascer
	end
end

--------------------------------------------------------------------------------
-- TUBARÃO: ronda a própria área; persegue quem está nadando; em volta de barco só circula
--------------------------------------------------------------------------------
local function thinkShark(state: Creature, brain: Brain, home: Vector3, roots: { BasePart }, now: number)
	local dt = math.min(now - brain.last, 0.3)
	brain.last = now
	if now < state.heldUntil then
		return
	end
	local at = state.root.Position
	local prey, best, swims = nil, Shark.Sight, false
	for _, root in ipairs(roots) do
		local p = root.Position
		local d = flatDistance(p, at)
		if d < best and flatDistance(p, home) < Shark.Leash then
			local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
			local seated = humanoid ~= nil and humanoid.SeatPart ~= nil
			local wet = not seated and p.Y < WATER + 6
			if wet or (seated and p.Y < WATER + 45) then
				prey, best, swims = root, d, wet
			end
		end
	end
	brain.orbit += dt * (if prey then 0.55 else Shark.PatrolSpeed / Shark.Patrol)
	local ring = Vector3.new(math.cos(brain.orbit), 0, math.sin(brain.orbit))
	local goal, speed = home + ring * Shark.Patrol, Shark.PatrolSpeed
	if prey then
		speed = Shark.ChaseSpeed
		goal = if swims then prey.Position else prey.Position + ring * Shark.CircleBoat
	end
	local to = (goal - at) * FLAT
	if to.Magnitude > 1 then
		local want = math.atan2(-to.X, -to.Z)
		local turn = (want - brain.yaw + math.pi) % (2 * math.pi) - math.pi
		brain.yaw += math.clamp(turn, -Shark.Turn * dt, Shark.Turn * dt)
	end
	local heading = CFrame.Angles(0, brain.yaw, 0)
	local nextAt = at + heading.LookVector * speed * dt
	if SeaTerrain.coastDistance(nextAt.X, nextAt.Z, brain.shores) < Shark.Coast then -- raso demais: volta para casa
		local back = (home - at) * FLAT
		brain.yaw = math.atan2(-back.X, -back.Z)
		nextAt = at + (if back.Magnitude > 0.1 then back.Unit else Vector3.zero) * speed * dt
	end
	state.root.CFrame = CFrame.new(nextAt.X, WATER - 2, nextAt.Z) * CFrame.Angles(0, brain.yaw, 0)
	state.model:SetAttribute("Chase", prey ~= nil)
	if prey and swims and best < Shark.BiteRange and now >= brain.nextBite then
		brain.nextBite = now + Shark.BiteInterval
		state.model:SetAttribute("Bites", ((state.model:GetAttribute("Bites") or 0) :: number) + 1) -- o cliente mostra o bote
		local target = prey
		task.delay(0.3, function()
			if state.alive and target.Parent and flatDistance(target.Position, state.root.Position) < Shark.BiteRange + 3 and target.Position.Y < WATER + 8 then
				hurt(target, Shark.BiteDamage)
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- KRAKEN
--------------------------------------------------------------------------------
-- acerta quem está no círculo quando o golpe chega; o empurrão (barco ou pessoa) é aplicado pelo cliente de cada um
local function land(state: Creature, spot: Vector3, hit: SeaLifeConfig.Hit)
	task.delay(hit.Warning, function()
		if not state.alive or os.clock() < state.heldUntil then -- um domínio segura o golpe
			return
		end
		for _, player in ipairs(Players:GetPlayers()) do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and flatDistance(root.Position, spot) <= hit.Radius and math.abs(root.Position.Y - WATER) < 60 then
				hurt(root, hit.Damage)
			end
		end
	end)
end

-- onde o alvo vai estar quando o golpe cair (metade do caminho: dá para escapar)
local function ahead(root: BasePart, time: number): Vector3
	local v = root.AssemblyLinearVelocity * FLAT
	if v.Magnitude > 200 then
		v = v.Unit * 200
	end
	return root.Position + v * time * 0.5
end

local function thinkKraken(state: Creature, brain: Brain, home: Vector3, roots: { BasePart }, now: number): boolean
	local model = state.model
	local close: { BasePart } = {}
	local nearest = math.huge
	for _, root in ipairs(roots) do
		local d = flatDistance(root.Position, home)
		nearest = math.min(nearest, d)
		if d < Kraken.Ink.Range then
			table.insert(close, root)
		end
	end
	if nearest < (if brain.awake then Kraken.Sleep else Kraken.Wake) then
		brain.lastSeen = now
	end
	if not brain.awake then
		if nearest < Kraken.Wake then
			SeaCreatures.rise(model)
		end
		return false
	end
	if now - brain.lastSeen > Kraken.SleepTime then -- todos foram embora: volta para o fundo
		brain.awake = false
		model:SetAttribute("Risen", 0)
		local body = model:FindFirstChild("Body") :: BasePart
		body.CanCollide, body.CanQuery = false, false
		return true
	end
	if now < brain.risen or now < state.heldUntil or #close == 0 then
		return false
	end
	local pace = if state.enraged then Kraken.Rage else 1
	-- rugido: empurra quem chegou perto demais
	if now >= brain.nextRoar and nearest < Kraken.Roar.Trigger then
		brain.nextRoar = now + Kraken.Roar.Interval * pace
		brain.nextSlam = math.max(brain.nextSlam, now + Kraken.Roar.Warning + 1)
		PowerEffect:FireAllClients(nil, "", "KrakenRoar", home, Vector3.new(Kraken.Roar.Radius, Kraken.Roar.Push, Kraken.Roar.Warning))
		land(state, home, Kraken.Roar)
		return false
	end
	if now >= brain.nextSlam then
		local count, used = if state.enraged then 2 else 1, {}
		for i = #close, 2, -1 do -- embaralha, para não mirar sempre na mesma pessoa
			local j = math.random(i)
			close[i], close[j] = close[j], close[i]
		end
		for _, root in ipairs(close) do
			local rel = (ahead(root, Kraken.Slam.Warning) - home) * FLAT
			if count > 0 and rel.Magnitude > 1 and rel.Magnitude < Kraken.Slam.MaxReach + Kraken.Slam.Radius then
				local arm = math.floor((math.deg(math.atan2(-rel.X, -rel.Z)) % 360) / 45) + 1 -- o tentáculo daquele lado
				if not used[arm] then
					used[arm] = true
					count -= 1
					local spot = home + rel.Unit * math.clamp(rel.Magnitude, Kraken.Slam.MinReach, Kraken.Slam.MaxReach)
					PowerEffect:FireAllClients(nil, "", "KrakenSlam", spot, Vector3.new(arm, Kraken.Slam.Radius, Kraken.Slam.Warning))
					land(state, spot, Kraken.Slam)
				end
			end
		end
		brain.nextSlam = now + (if next(used) then Kraken.Slam.Interval * pace else 0.5)
	end
	if now >= brain.nextInk then
		brain.nextInk = now + Kraken.Ink.Interval * pace
		for i = 1, Kraken.Ink.Balls do
			local root = close[(i - 1) % #close + 1]
			local spread = if i <= #close then Vector3.zero else Vector3.new(math.random(-40, 40), 0, math.random(-40, 40))
			local spot = (ahead(root, Kraken.Ink.Warning) + spread) * FLAT + Vector3.new(0, WATER, 0)
			PowerEffect:FireAllClients(nil, "", "KrakenInk", spot, Vector3.new(i, Kraken.Ink.Radius, Kraken.Ink.Warning))
			land(state, spot, Kraken.Ink)
		end
	end
	return false
end

-- sobe à superfície (alguém chegou perto, ou o menu ADM chamou)
function SeaCreatures.rise(model: Model): boolean
	local brain = brains[model]
	if not brain or brain.awake then
		return false
	end
	local now = os.clock()
	brain.awake = true
	brain.risen = now + Kraken.RiseTime
	brain.lastSeen = now + 20
	brain.nextSlam, brain.nextInk, brain.nextRoar = brain.risen + 1.5, brain.risen + 4, brain.risen + 6
	model:SetAttribute("Risen", workspace:GetServerTimeNow())
	DataManager.notifyAll("O KRAKEN emergiu ao norte da vila!", Color3.fromRGB(255, 140, 60))
	task.delay(Kraken.RiseTime * 0.6, function()
		local body = model:FindFirstChild("Body")
		if body and body:IsA("BasePart") and brain.awake then
			body.CanCollide, body.CanQuery = true, true
		end
	end)
	return true
end

-- um passo do cérebro. Devolve true quando o Kraken volta a dormir (o combate enche a vida dele de novo)
function SeaCreatures.think(state: Creature, home: Vector3, roots: { BasePart }, now: number): boolean
	local brain = brains[state.model]
	if not brain then
		return false
	elseif state.config.IsBoss then
		return thinkKraken(state, brain, home, roots, now)
	end
	thinkShark(state, brain, home, roots, now)
	return false
end

return SeaCreatures
