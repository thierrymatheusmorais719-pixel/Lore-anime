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
local FoxBoss = require(ServerScriptService:WaitForChild("Combat"):WaitForChild("FoxBoss"))
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent

local SeaCreatures = {}
local WATER = SeaConfig.Water
local FLAT = Vector3.new(1, 0, 1)
local Shark, Kraken = SeaLifeConfig.Shark, SeaLifeConfig.Kraken

-- o que o combate empresta: o resto do estado do inimigo é dele
export type Creature = { model: Model, root: BasePart, config: GameConfig.Enemy, alive: boolean, enraged: boolean, heldUntil: number }
type Strike = { from: Vector3, goal: Vector3, at: number, hit: boolean, boat: boolean } -- bote em andamento
type Brain = {
	yaw: number, orbit: number, nextBite: number, last: number, shores: { any }, since: number, away: boolean, strike: Strike?, -- tubarão
	awake: boolean, risen: number, lastSeen: number, nextAct: number, step: number, slams: number, ready: { [string]: number }, -- kraken
}
local brains: { [Model]: Brain } = setmetatable({}, { __mode = "k" }) :: any -- o combate guarda o modelo; sumiu lá, some aqui

function SeaCreatures.is(config: GameConfig.Enemy): boolean
	return config.IslandId == "Mar" or FoxBoss.is(config) -- a raposa também tem corpo e cérebro próprios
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
	if FoxBoss.is(config) then
		return FoxBoss.create(config, at)
	end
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
	brains[model] = { yaw = math.random() * 6.28, orbit = math.random() * 6.28, nextBite = 0, last = now, since = now, away = false, strike = nil, shores = SeaTerrain.shoresNear(at.X, at.Z, Shark.Leash + 100),
		awake = false, risen = 0, lastSeen = now, nextAct = 0, step = 0, slams = 0, ready = {} }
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

local function hurt(root: BasePart, amount: number, light: boolean?)
	Guarda.hurt(root, amount, { heavy = not light })
end

--------------------------------------------------------------------------------
-- TUBARÃO: ronda a própria área em água funda; persegue quem nada e circula barcos; avisa e dá o bote; depois volta para casa
--------------------------------------------------------------------------------
local function beginStrike(state: Creature, brain: Brain, target: BasePart, boat: boolean, now: number)
	local c = Shark.Strike
	local at = state.root.Position * FLAT + Vector3.new(0, WATER, 0)
	local rel = (target.Position + target.AssemblyLinearVelocity * FLAT * 0.35 - at) * FLAT
	local dir = if rel.Magnitude > 1 then rel.Unit else CFrame.Angles(0, brain.yaw, 0).LookVector
	local long = if boat then Shark.Ram.Length else c.Length
	while long > 12 do -- não encalha na praia
		local p = at + dir * long
		if SeaTerrain.coastDistance(p.X, p.Z, brain.shores) >= Shark.Coast * 0.6 then
			break
		end
		long -= 6
	end
	brain.yaw = math.atan2(-dir.X, -dir.Z)
	brain.strike = { from = at, goal = at + dir * long, at = now, hit = false, boat = boat }
	state.model:SetAttribute("Bites", ((state.model:GetAttribute("Bites") or 0) :: number) + 1) -- o cliente mostra o bote
	PowerEffect:FireAllClients(nil, "", "SharkCharge", at + dir * long, Vector3.new(at.X, c.Width, at.Z))
end

-- quem está na faixa quando ele passa: nadador leva a mordida, barco leva a cabeçada
local function landStrike(strike: Strike)
	local c = Shark.Strike
	local line = (strike.goal - strike.from) * FLAT
	if line.Magnitude < 1 then
		return
	end
	local dir = line.Unit
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local rel = (root.Position - strike.from) * FLAT
			local along = rel:Dot(dir)
			if along > -6 and along < line.Magnitude + 6 and (rel - dir * along).Magnitude < c.Width / 2 then
				local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
				local seated = humanoid ~= nil and humanoid.SeatPart ~= nil
				if seated and strike.boat and root.Position.Y < WATER + 45 then
					hurt(root, Shark.Ram.Damage)
				elseif not seated and root.Position.Y < WATER + 8 then
					hurt(root, c.Damage)
				end
			end
		end
	end
end

-- devolve true quando chega em casa depois de uma perseguição (o combate recupera a vida dele)
local function thinkShark(state: Creature, brain: Brain, home: Vector3, roots: { BasePart }, now: number): boolean
	local dt = math.min(now - brain.last, 0.3)
	brain.last = now
	if now < state.heldUntil then
		brain.strike = nil
		return false
	end
	local strike = brain.strike
	if strike then
		local c = Shark.Strike
		local t = now - strike.at
		local k = math.clamp((t - c.Warning) / c.Time, 0, 1)
		local p = strike.from:Lerp(strike.goal, k)
		state.root.CFrame = CFrame.new(p.X, WATER - 2, p.Z) * CFrame.Angles(0, brain.yaw, 0)
		if not strike.hit and t >= c.Warning + c.Time * 0.5 then
			strike.hit = true
			landStrike(strike)
		end
		if t >= c.Warning + c.Time + c.Rest then
			brain.strike = nil
		end
		return false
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
			if not brain.away and (wet or (seated and p.Y < WATER + 45)) then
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
	if not prey then
		brain.since = now
		local far = flatDistance(nextAt, home)
		if far > Shark.Leash * 0.6 then
			brain.away = true -- foi longe demais atrás de alguém: volta sem atacar
		elseif brain.away and far < Shark.Patrol + Shark.Heal then
			brain.away = false
			return true
		end
	elseif swims then
		if best < Shark.Strike.Range and now >= brain.nextBite then
			brain.nextBite = now + Shark.Strike.Every
			beginStrike(state, brain, prey, false, now)
		end
	elseif best < Shark.CircleBoat + 30 and now - brain.since > Shark.Ram.After and now >= brain.nextBite then
		brain.nextBite = now + Shark.Ram.Every
		beginStrike(state, brain, prey, true, now)
	end
	return false
end

--------------------------------------------------------------------------------
-- KRAKEN
--------------------------------------------------------------------------------
local TAU = 2 * math.pi
-- um domínio segura o golpe; morto ou dormindo, ele não acontece
local function fighting(state: Creature): boolean
	local brain = brains[state.model]
	return state.alive and os.clock() >= state.heldUntil and brain ~= nil and brain.awake
end

local function eachRoot(fn: (root: BasePart) -> ())
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			fn(root)
		end
	end
end

-- acerta quem está no círculo quando o golpe chega; o empurrão (barco ou pessoa) é aplicado pelo cliente de cada um
local function land(state: Creature, spot: Vector3, radius: number, damage: number, warning: number, after: (() -> ())?)
	task.delay(warning, function()
		if not fighting(state) then
			return
		end
		eachRoot(function(root)
			if flatDistance(root.Position, spot) <= radius and math.abs(root.Position.Y - WATER) < 60 then
				hurt(root, damage)
			end
		end)
		if after then
			after()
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

local function announce(kind: string, at: Vector3, extra: Vector3)
	PowerEffect:FireAllClients(nil, "", "Kraken" .. kind, at, extra)
end
local function yawOf(rel: Vector3): number
	return math.atan2(-rel.X, -rel.Z)
end

-- GOLPES: cada um devolve quantos segundos ocupa, ou nil quando não alcança ninguém
type Fight = { state: Creature, brain: Brain, home: Vector3, close: { BasePart }, nearest: number, now: number }
local Acts: { [string]: (f: Fight) -> number? } = {}

local function slamAt(f: Fight, rel: Vector3, warning: number)
	local c = Kraken.Slam
	local spot = f.home + rel.Unit * math.clamp(rel.Magnitude, c.MinReach, c.MaxReach)
	local arm = math.floor((math.deg(yawOf(rel)) % 360) / 45) + 1 -- o tentáculo daquele lado
	announce("Slam", spot, Vector3.new(arm, c.Radius, warning))
	land(f.state, spot, c.Radius, c.Damage, warning)
	return arm
end

function Acts.Slam(f: Fight): number?
	local c, brain = Kraken.Slam, f.brain
	local reach: { Vector3 } = {}
	for _, root in ipairs(f.close) do
		local rel = (ahead(root, c.Warning) - f.home) * FLAT
		if rel.Magnitude > 1 and rel.Magnitude < c.MaxReach + c.Radius then
			table.insert(reach, rel)
		end
	end
	if #reach == 0 then
		return nil
	end
	brain.slams += 1
	if f.state.enraged and brain.slams % 2 == 0 then -- os oito em sequência, começando por quem está mais perto do alvo
		local storm = Kraken.Storm
		local first = yawOf(reach[1])
		for i = 0, 7 do
			local yaw = first + i * TAU / 8
			local far = if i % 2 == 0 then storm.Far else storm.Near
			slamAt(f, Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) * far, c.Warning + i * storm.Every)
		end
		return c.Warning + 7 * storm.Every + 0.8
	end
	local left, used = if f.state.enraged then 2 else 1, {}
	for _, rel in ipairs(reach) do
		local arm = math.floor((math.deg(yawOf(rel)) % 360) / 45) + 1
		if left > 0 and not used[arm] then
			used[arm] = true
			left -= 1
			slamAt(f, rel, c.Warning)
		end
	end
	return c.Warning + 0.7
end

function Acts.Sweep(f: Fight): number?
	local c, state, home = Kraken.Sweep, f.state, f.home
	local middle: number? = nil
	for _, root in ipairs(f.close) do
		local rel = (root.Position - home) * FLAT
		if rel.Magnitude < c.Outer + 10 then
			middle = yawOf(rel)
			break
		end
	end
	if not middle then
		return nil
	end
	local way = if math.random() < 0.5 then -1 else 1
	announce("Sweep", home, Vector3.new(middle, way, c.Warning))
	task.delay(c.Warning, function()
		local began, hit = os.clock(), {}
		while true do
			local t = os.clock() - began
			if not fighting(state) then
				return
			end
			local at = (middle :: number) + SeaLifeConfig.sweep(t) * c.Half * way
			eachRoot(function(root)
				local rel = (root.Position - home) * FLAT
				local off = (yawOf(rel) - at + math.pi) % TAU - math.pi
				local d = rel.Magnitude
				if not hit[root] and d > c.Inner and d < c.Outer and math.abs(off) < c.Thick + 4 / d and root.Position.Y < WATER + c.Over then
					hit[root] = true
					hurt(root, c.Damage)
				end
			end)
			if t >= c.Time then
				return
			end
			task.wait()
		end
	end)
	return c.Warning + c.Time + 0.5
end

function Acts.Ink(f: Fight): number?
	local c, state = Kraken.Ink, f.state
	local balls = c.Balls + (if state.enraged then 2 else 0)
	for i = 1, balls do
		local root = f.close[(i - 1) % #f.close + 1]
		local spread = if i <= #f.close then Vector3.zero else Vector3.new(math.random(-40, 40), 0, math.random(-40, 40))
		local warning = c.Warning + (i - 1) * c.Gap
		local spot = (ahead(root, warning) + spread) * FLAT + Vector3.new(0, WATER, 0)
		announce("Ink", spot, Vector3.new(i, c.Radius, warning))
		land(state, spot, c.Radius, c.Damage, warning, function() -- a mancha continua queimando quem fica nela
			for _ = 1, math.floor(c.Stain / c.Tick) do
				task.wait(c.Tick)
				if not fighting(state) then
					return
				end
				eachRoot(function(near)
					if flatDistance(near.Position, spot) <= c.Radius * 0.8 and near.Position.Y < WATER + 30 then
						hurt(near, c.Burn, true)
					end
				end)
			end
		end)
	end
	return c.Warning + (balls - 1) * c.Gap + 0.4
end

function Acts.Gulp(f: Fight): number?
	local c = Kraken.Gulp
	if f.nearest > c.Reach then
		return nil
	end
	announce("Gulp", f.home, Vector3.new(c.Reach, c.Radius, c.Warning))
	land(f.state, f.home, c.Radius, c.Damage, c.Warning)
	return c.Warning + 1.2
end

-- rugido: empurra quem chegou perto demais; não entra na fila
function Acts.Roar(f: Fight): number?
	local c = Kraken.Roar
	if f.nearest > c.Trigger then
		return nil
	end
	announce("Roar", f.home, Vector3.new(c.Radius, c.Push, c.Warning))
	land(f.state, f.home, c.Radius, c.Damage, c.Warning)
	return c.Warning + 1.2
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
	if now < brain.nextAct then
		return false
	end
	for i = #close, 2, -1 do -- embaralha, para não mirar sempre na mesma pessoa
		local j = math.random(i)
		close[i], close[j] = close[j], close[i]
	end
	local fight: Fight = { state = state, brain = brain, home = home, close = close, nearest = nearest, now = now }
	local function try(name: string): boolean
		if now < (brain.ready[name] or 0) then
			return false
		end
		local busy = Acts[name](fight)
		if not busy then
			return false
		end
		brain.ready[name] = now + ((Kraken :: any)[name].Every or 0) * pace
		brain.nextAct = now + busy + Kraken.Rest * pace
		return true
	end
	if try("Roar") then
		return false
	end
	for _ = 1, #Kraken.Order do
		brain.step = brain.step % #Kraken.Order + 1
		if try(Kraken.Order[brain.step]) then
			return false
		end
	end
	brain.nextAct = now + 0.5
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
	brain.nextAct, brain.step, brain.slams, brain.ready = brain.risen + 1.5, 0, 0, { Roar = brain.risen + 6 }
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
	if FoxBoss.is(state.config) then
		return FoxBoss.think(state, home, roots, now)
	end
	local brain = brains[state.model]
	if not brain then
		return false
	elseif state.config.IsBoss then
		return thinkKraken(state, brain, home, roots, now)
	end
	return thinkShark(state, brain, home, roots, now)
end

return SeaCreatures
