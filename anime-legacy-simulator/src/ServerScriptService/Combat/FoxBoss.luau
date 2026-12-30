--!strict
-- FoxBoss (ModuleScript) — ServerScriptService > Combat > FoxBoss
-- Corpo e cérebro da raposa Enko. Mesmo formato do SeaCreatures: o CombatAndTrainServer cuida da vida e da recompensa; aqui ficam
-- o movimento e os golpes. O servidor decide o acerto com a posição que ELE vê na hora do impacto; o cliente só desenha (FoxClient).
-- Avisos para o cliente (RemoteEvent PowerEffect): FoxClaw, FoxRoar, FoxLeap, FoxCharge, FoxMark, FoxShot, FoxBurst, FoxGather, FoxSpit, FoxPop, FoxSky, FoxDrop, FoxSweep e FoxDash.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local FoxConfig = require(Modules:WaitForChild("FoxConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Crateras = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("Crateras"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local Guarda = require(script.Parent:WaitForChild("Guarda"))
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent

local FoxBoss = {}
local FLAT = Vector3.new(1, 0, 1)
local random = Random.new()
local isle = SeaConfig.get(FoxConfig.Isle) :: SeaConfig.Isle

type State = { model: Model, root: BasePart, config: GameConfig.Enemy, alive: boolean, enraged: boolean, heldUntil: number }
-- um golpe em andamento: `steps` roda cada parte na hora marcada
type Action = { name: string, finish: number, at: number, steps: { { time: number, run: () -> () } }, move: ((number) -> ())? }
type Brain = { yaw: number, last: number, awake: boolean, lastSeen: number, action: Action?, next: { [string]: number }, prior: string, blast: string, breath: number, raging: boolean } -- next = quando cada golpe volta; prior e blast = o último golpe e a última Bijudama
local brains: { [Model]: Brain } = setmetatable({}, { __mode = "k" }) :: any

function FoxBoss.is(config: GameConfig.Enemy): boolean
	return config.Id == FoxConfig.Id
end

local function floorAt(p: Vector3): Vector3
	local c = isle.Center
	return Vector3.new(p.X, SeaTerrain.ground(isle, p.X - c.X, p.Z - c.Z), p.Z)
end

function FoxBoss.create(_: GameConfig.Enemy, at: Vector3): Model
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3, solid: boolean, click: boolean): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Transparency = 1
		p.Anchored = true
		p.CanTouch, p.CanCollide, p.CanQuery = false, solid, click
		p.Parent = model
		return p
	end
	local foot = floorAt(at)
	local yaw = 0 -- olha para o cais
	local root = part("HumanoidRootPart", Vector3.new(4, 4, 4), false, false)
	root.CFrame = CFrame.new(foot + Vector3.new(0, FoxConfig.BodyHeight, 0)) * CFrame.Angles(0, yaw, 0)
	local body = part("Body", FoxConfig.Body * FoxConfig.Size, false, true)
	body.CFrame = root.CFrame
	model.PrimaryPart = root
	local humanoid = Instance.new("Humanoid") -- só para o combate reconhecer
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	model:SetAttribute("Fox", "Dorme") -- Dorme, Anda ou o nome do golpe
	local now = os.clock()
	brains[model] = { yaw = yaw, last = now, awake = false, lastSeen = now, action = nil, next = {}, prior = "", blast = "", breath = 0, raging = false }
	return model
end

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function place(state: State, brain: Brain, foot: Vector3, lift: number)
	local cf = CFrame.new(foot + Vector3.new(0, FoxConfig.BodyHeight + lift, 0)) * CFrame.Angles(0, brain.yaw, 0)
	state.root.CFrame = cf
	local body = state.model:FindFirstChild("Body")
	if body and body:IsA("BasePart") then
		body.CFrame = cf
	end
end

local function footOf(state: State): Vector3
	return floorAt(state.root.Position)
end

-- quem está no círculo leva o golpe; `height` = até que altura do chão pega (pular alto escapa do rugido e da garra)
local function strike(spot: Vector3, hit: any, height: number)
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and flatDistance(root.Position, spot) <= hit.Radius and math.abs(root.Position.Y - spot.Y) < height then
			Guarda.hurt(root, hit.Damage, { heavy = true, from = spot })
		end
	end
end

local function send(kind: string, pos: Vector3, extra: Vector3)
	PowerEffect:FireAllClients(nil, "", kind, pos, extra)
end

local function begin(state: State, brain: Brain, name: string, now: number, length: number, steps: { { time: number, run: () -> () } }, move: ((number) -> ())?)
	brain.action = { name = name, at = now, finish = now + length, steps = steps, move = move }
	state.model:SetAttribute("Fox", name)
end

--------------------------------------------------------------------------------
-- GOLPES
--------------------------------------------------------------------------------
local ATTACKS: { [string]: (State, Brain, BasePart, number, number) -> () } = {}

function ATTACKS.Claw(state, brain, target, now, pace)
	local c = FoxConfig.Claw
	local foot = footOf(state)
	local rel = (target.Position - foot) * FLAT
	if rel.Magnitude > 1 then
		brain.yaw = math.atan2(-rel.X, -rel.Z)
	end
	local spot = floorAt(foot + CFrame.Angles(0, brain.yaw, 0).LookVector * c.Reach)
	local warning = c.Warning * pace
	send("FoxClaw", spot, Vector3.new(brain.yaw, c.Radius, warning))
	begin(state, brain, "Garra", now, warning + c.Rest * pace, { { time = warning, run = function()
		strike(spot, c, 24)
		Crateras.trample(spot, c.Radius * 0.7)
	end } })
end

function ATTACKS.Roar(state, brain, _, now, pace)
	local c = FoxConfig.Roar
	local foot = footOf(state)
	local warning = c.Warning * pace
	send("FoxRoar", foot, Vector3.new(0, c.Radius, warning))
	begin(state, brain, "Rugido", now, warning + c.Rest * pace, { { time = warning, run = function()
		strike(foot, c, 40)
	end } })
end

-- agacha, sobe e cai em cima do lugar marcado
function ATTACKS.Leap(state, brain, target, now, pace)
	local c = FoxConfig.Leap
	local from = footOf(state)
	local home = state.model:GetAttribute("Home") :: Vector3
	local want = target.Position + target.AssemblyLinearVelocity * FLAT * 0.4
	local rel = (want - home) * FLAT
	if rel.Magnitude > FoxConfig.Arena then
		rel = rel.Unit * FoxConfig.Arena
	end
	local spot = floorAt(home + rel)
	local dir = (spot - from) * FLAT
	if dir.Magnitude > 1 then
		brain.yaw = math.atan2(-dir.X, -dir.Z)
	end
	local warning, crouch = c.Warning * pace, c.Crouch * pace
	send("FoxLeap", spot, Vector3.new(crouch, c.Radius, warning))
	begin(state, brain, "Salto", now, warning + c.Rest * pace, { { time = warning, run = function()
		place(state, brain, spot, 0)
		strike(spot, c, 30)
		Crateras.trample(spot, c.Radius * 0.8)
	end } }, function(t: number)
		local k = math.clamp((t - crouch) / (warning - crouch), 0, 1)
		place(state, brain, from:Lerp(spot, k), 4 * k * (1 - k) * c.Height)
	end)
end

-- esfera: cresce na boca, a mira trava, voa reto e explode no primeiro jogador do caminho ou no fim da linha
function ATTACKS.Sphere(state, brain, target, now, _)
	local c = FoxConfig.Sphere
	local model = state.model
	local foot = footOf(state)
	local aim = target.Position
	send("FoxCharge", foot, Vector3.new(brain.yaw, c.Core, c.Charge))
	local function mouth(): Vector3
		return (CFrame.new(foot) * CFrame.Angles(0, brain.yaw, 0) * FoxConfig.Mouth) :: Vector3
	end
	begin(state, brain, "Esfera", now, c.Charge + c.Rest, {
		{ time = c.Lock, run = function()
			if target.Parent then
				aim = target.Position
			end
			local rel = (aim - foot) * FLAT
			if rel.Magnitude > 1 then
				brain.yaw = math.atan2(-rel.X, -rel.Z)
				place(state, brain, foot, 0)
			end
			model:SetAttribute("Aim", brain.yaw)
			send("FoxMark", floorAt(aim), Vector3.new(0, c.Radius, c.Charge - c.Lock + (aim - mouth()).Magnitude / c.Speed))
		end },
		{ time = c.Charge, run = function()
			local from = mouth()
			local dir = (aim - from)
			dir = if dir.Magnitude > 1 then dir.Unit else CFrame.Angles(0, brain.yaw, 0).LookVector
			-- até onde ela vai: o chão, alguém no caminho ou o alcance máximo
			local reach = c.Range
			for d = 6, c.Range, 4 do
				local p = from + dir * d
				if p.Y <= floorAt(p).Y + 2 then
					reach = d
					break
				end
			end
			for _, player in ipairs(Players:GetPlayers()) do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					local along = (root.Position - from):Dot(dir)
					if along > 0 and along < reach and (root.Position - (from + dir * along)).Magnitude < c.Core * 0.7 then
						reach = along
					end
				end
			end
			local goal = from + dir * reach
			local time = reach / c.Speed
			send("FoxShot", goal, Vector3.new(from.X, from.Y, from.Z))
			task.delay(time, function()
				local ground = floorAt(goal)
				send("FoxBurst", ground, Vector3.new(0, c.Radius, c.Crater))
				if state.alive then
					strike(ground, c, 34)
				end
			end)
		end },
	}, function(t: number)
		if t < c.Lock and target.Parent then -- acompanha o alvo com a cabeça e o corpo até travar
			local rel = (target.Position - foot) * FLAT
			if rel.Magnitude > 1 then
				brain.yaw = math.atan2(-rel.X, -rel.Z)
				place(state, brain, foot, 0)
			end
		end
	end)
end

-- uma explosão pequena das Bijudamas menores: o servidor acerta quem ainda está no círculo
local function pop(state: State, ground: Vector3, c: any, core: number)
	send("FoxPop", ground, Vector3.new(core, c.Radius, c.Crater))
	if state.alive then
		strike(ground, c, 30)
	end
end
-- um lugar dentro da clareira
local function inside(state: State, spot: Vector3): Vector3
	local home = state.model:GetAttribute("Home") :: Vector3
	local rel = (spot - home) * FLAT
	return floorAt(home + (if rel.Magnitude > FoxConfig.Arena then rel.Unit * FoxConfig.Arena else rel))
end
local function lead(target: BasePart, time: number): Vector3
	return target.Position + target.AssemblyLinearVelocity * FLAT * time
end

-- rajada: várias Bijudamas pequenas em fila, cada uma no lugar onde o alvo está
function ATTACKS.Volley(state, brain, target, now, pace)
	local c = FoxConfig.Volley
	local foot = footOf(state)
	local gap = c.Gap * pace
	send("FoxGather", foot, Vector3.new(c.Charge, gap, c.Count))
	local steps = {}
	local spots: { Vector3 } = {}
	local function mouth(): Vector3
		return (CFrame.new(foot) * CFrame.Angles(0, brain.yaw, 0) * FoxConfig.Mouth) :: Vector3
	end
	for i = 1, c.Count do
		local fire = c.Charge + (i - 1) * gap
		table.insert(steps, { time = fire - c.Lock, run = function()
			local spot = inside(state, if target.Parent then lead(target, 0.35) else spots[i - 1] or foot)
			spots[i] = spot
			send("FoxMark", spot, Vector3.new(0, c.Radius, c.Lock + (spot - mouth()).Magnitude / c.Speed))
		end })
		table.insert(steps, { time = fire, run = function()
			local from, spot = mouth(), spots[i]
			send("FoxSpit", spot, from)
			task.delay((spot - from).Magnitude / c.Speed, pop, state, spot, c, c.Core)
		end })
	end
	table.sort(steps, function(a, b)
		return a.time < b.time
	end)
	begin(state, brain, "Rajada", now, c.Charge + (c.Count - 1) * gap + c.Rest, steps, function()
		if target.Parent then -- acompanha o alvo com o corpo
			local rel = (target.Position - foot) * FLAT
			if rel.Magnitude > 1 then
				local turn = (math.atan2(-rel.X, -rel.Z) - brain.yaw + math.pi) % (2 * math.pi) - math.pi
				brain.yaw += math.clamp(turn, -0.12, 0.12)
				place(state, brain, foot, 0)
			end
		end
	end)
end

-- chuva: a esfera sobe, estoura lá em cima e cai em pedaços em volta de quem está lutando
function ATTACKS.Rain(state, brain, target, now, pace)
	local c = FoxConfig.Rain
	local foot = footOf(state)
	local gap = c.Gap * pace
	local count = if state.enraged then c.Rage else c.Count
	send("FoxSky", foot, Vector3.new(brain.yaw, FoxConfig.Sphere.Core * 0.8, c.Charge))
	local steps = {}
	for i = 1, count do
		table.insert(steps, { time = c.Charge + c.Up + (i - 1) * gap, run = function()
			local around = if target.Parent then target.Position else foot
			local spot
			if i % 3 == 1 and target.Parent then -- uma em cada três vai em cima de alguém
				spot = lead(target, 0.5)
			else
				local a, far = random:NextNumber(0, 2 * math.pi), c.Spread * math.sqrt(random:NextNumber(0.08, 1))
				spot = around + Vector3.new(math.cos(a) * far, 0, math.sin(a) * far)
			end
			spot = inside(state, spot)
			send("FoxMark", spot, Vector3.new(0, c.Radius, c.Fall))
			send("FoxDrop", spot, Vector3.new(0, c.Core, c.Fall))
			task.delay(c.Fall, pop, state, spot, c, c.Core)
		end })
	end
	begin(state, brain, "Chuva", now, c.Charge + c.Up + count * gap + c.Rest, steps)
end

-- raio: a Bijudama sai como um jato contínuo que varre o chão num arco; o arco inteiro é avisado antes
function ATTACKS.Beam(state, brain, target, now, _)
	local c = FoxConfig.Beam
	local foot = footOf(state)
	local rel = (target.Position - foot) * FLAT
	local center = if rel.Magnitude > 1 then math.atan2(-rel.X, -rel.Z) else brain.yaw
	local far = math.clamp(rel.Magnitude, c.Min, c.Far)
	local half = math.rad(c.Arc / 2) * (if random:NextNumber() < 0.5 then -1 else 1) -- começa de um lado ou do outro
	brain.yaw = center
	place(state, brain, foot, 0)
	send("FoxSweep", foot, Vector3.new(center - half, center + half, far))
	local steps = {}
	for i = 1, c.Points do
		local k = (i - 1) / (c.Points - 1)
		local spot = floorAt(foot + CFrame.Angles(0, center - half + 2 * half * k, 0).LookVector * far)
		send("FoxMark", spot, Vector3.new(0, c.Radius, c.Charge + c.Sweep * k))
		table.insert(steps, { time = c.Charge + c.Sweep * k, run = function()
			pop(state, spot, c, c.Width)
		end })
	end
	begin(state, brain, "Feixe", now, c.Charge + c.Sweep + c.Rest, steps, function(t: number)
		local k = math.clamp((t - c.Charge) / c.Sweep, 0, 1)
		brain.yaw = center + half * (2 * k - 1) * 0.5 * math.clamp(t / 0.8, 0, 1) -- metade da virada é do corpo, metade da cabeça
		place(state, brain, foot, 0)
	end)
end

-- três investidas seguidas; cada uma mira de novo e mostra a faixa no chão
function ATTACKS.Dash(state, brain, target, now, _)
	local c = FoxConfig.Dash
	local home = state.model:GetAttribute("Home") :: Vector3
	local from, goal = footOf(state), footOf(state)
	local started = 0
	local steps = {}
	local each = c.Warning + c.Time
	for i = 1, c.Count do
		local t0 = (i - 1) * each
		table.insert(steps, { time = t0, run = function()
			from = footOf(state)
			local rel = ((if target.Parent then target.Position else home) - from) * FLAT
			local dir = if rel.Magnitude > 1 then rel.Unit else CFrame.Angles(0, brain.yaw, 0).LookVector
			local long = c.Length
			while long > 20 and flatDistance(from + dir * long, home) > FoxConfig.Arena do -- não sai da clareira
				long -= 4
			end
			goal = floorAt(from + dir * long)
			brain.yaw = math.atan2(-dir.X, -dir.Z)
			started = t0
			place(state, brain, from, 0)
			send("FoxDash", goal, Vector3.new(from.X, c.Width, from.Z))
		end })
		table.insert(steps, { time = t0 + c.Warning + c.Time * 0.5, run = function() -- acerta quem está na faixa quando ela passa
			local line = (goal - from) * FLAT
			local dir = line.Unit
			for _, player in ipairs(Players:GetPlayers()) do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					local rel = (root.Position - from) * FLAT
					local along = rel:Dot(dir)
					if along > -20 and along < line.Magnitude + 150 and (rel - dir * along).Magnitude < c.Width / 2 and math.abs(root.Position.Y - from.Y) < 26 then
						Guarda.hurt(root, c.Damage, { heavy = true, from = from })
					end
				end
			end
		end })
	end
	begin(state, brain, "Investida", now, each * c.Count + c.Rest, steps, function(t: number)
		local k = math.clamp((t - started - c.Warning) / c.Time, 0, 1)
		place(state, brain, from:Lerp(goal, k), 0)
	end)
end

-- reveza corpo e Bijudama. Bijudama: qualquer uma pronta e no alcance, menos a última que saiu; corpo: investida, rugido, salto ou garra
local BLASTS: { [string]: boolean } = { Sphere = true, Volley = true, Rain = true, Beam = true }
local function choose(state: State, brain: Brain, far: number, now: number): string?
	local function ready(name: string): boolean
		return now >= (brain.next[name] or 0)
	end
	local blasts = {}
	if now >= brain.breath then
		for _, name in ipairs({ "Sphere", "Volley", "Rain", "Beam" }) do
			if ready(name) and far >= (FoxConfig :: any)[name].Min and name ~= brain.blast and (name ~= "Beam" or state.enraged) then
				table.insert(blasts, name)
			end
		end
	end
	local blast = if #blasts > 0 then blasts[random:NextInteger(1, #blasts)] else nil
	if blast and not BLASTS[brain.prior] then
		return blast
	end
	if state.enraged and ready("Dash") then
		return "Dash"
	elseif ready("Roar") and far < FoxConfig.Roar.Radius * 0.7 then
		return "Roar"
	elseif ready("Leap") and far > 120 then
		return "Leap"
	elseif far < FoxConfig.Claw.Range and (brain.prior ~= "Claw" or not blast) then
		return "Claw"
	end
	return blast
end

--------------------------------------------------------------------------------
-- CÉREBRO: um passo a cada 0,1 s. Devolve true quando desiste da luta (o combate enche a vida dela)
--------------------------------------------------------------------------------
function FoxBoss.think(state: State, home: Vector3, roots: { BasePart }, now: number): boolean
	local brain = brains[state.model]
	if not brain then
		return false
	end
	local dt = math.min(now - brain.last, 0.3)
	brain.last = now
	home = floorAt(home)
	state.model:SetAttribute("Home", home)
	local target, best = nil, math.huge
	for _, root in ipairs(roots) do
		local inArena = flatDistance(root.Position, home)
		if inArena < (if brain.awake then FoxConfig.Arena + 25 else FoxConfig.Wake) and math.abs(root.Position.Y - home.Y) < 220 then
			local d = flatDistance(root.Position, state.root.Position)
			if d < best then
				target, best = root, d
			end
		end
	end
	if target then
		brain.lastSeen = now
		if not brain.awake then
			brain.awake = true
			brain.next = { Roar = now, Leap = now + 5 }
			brain.prior, brain.blast, brain.breath = "", "", now + 4
			state.model:SetAttribute("Fox", "Anda")
			DataManager.notifyAll("ENKO acordou na Toca da Raposa!", Color3.fromRGB(255, 140, 60))
		end
	end
	if now < state.heldUntil then -- presa por um domínio: perde o golpe
		brain.action = nil
		state.model:SetAttribute("Fox", "Presa")
		return false
	end
	local action = brain.action
	if action then
		local t = now - action.at
		if action.move then
			action.move(t)
		end
		while action.steps[1] and t >= action.steps[1].time do
			local step = table.remove(action.steps, 1)
			if step then
				step.run()
			end
		end
		if now >= action.finish then
			brain.action = nil
			state.model:SetAttribute("Fox", "Anda")
		end
		return false
	end
	if not brain.awake then
		return false
	end
	if state.enraged and not brain.raging then -- começo da fase 2
		brain.raging = true
		begin(state, brain, "Furia", now, FoxConfig.RageTime, {})
		brain.next.Beam, brain.next.Dash, brain.breath = 0, now + FoxConfig.RageTime + 6, 0
		brain.prior, brain.blast = "", "" -- a fúria já começa com uma Bijudama
		return false
	end
	local pace = if state.enraged then FoxConfig.RagePace else 1
	local foot = footOf(state)
	if not target then
		if now - brain.lastSeen > FoxConfig.Forget then
			local rel = (home - foot) * FLAT
			if rel.Magnitude < 3 then
				brain.awake, brain.raging = false, false
				state.model:SetAttribute("Fox", "Dorme")
				return true
			end
			brain.yaw = math.atan2(-rel.X, -rel.Z)
			place(state, brain, floorAt(foot + rel.Unit * math.min(rel.Magnitude, FoxConfig.Walk * dt)), 0)
		end
		return false
	end
	-- escolhe o golpe
	local pick = choose(state, brain, best, now)
	if pick then
		brain.next[pick] = now + ((FoxConfig :: any)[pick].Every or 0) * pace
		ATTACKS[pick](state, brain, target, now, pace)
		brain.prior = pick
		if BLASTS[pick] then
			brain.blast = pick
			local started = brain.action
			brain.breath = (if started then started.finish else now) + FoxConfig.Breath * pace
		end
		return false
	end
	-- anda até o alvo, virando aos poucos
	local rel = (target.Position - foot) * FLAT
	local want = math.atan2(-rel.X, -rel.Z)
	local turn = (want - brain.yaw + math.pi) % (2 * math.pi) - math.pi
	brain.yaw += math.clamp(turn, -FoxConfig.Turn * dt, FoxConfig.Turn * dt)
	local speed = if state.enraged then FoxConfig.Run else FoxConfig.Walk
	local step = if best > FoxConfig.Near then CFrame.Angles(0, brain.yaw, 0).LookVector * speed * dt else Vector3.zero
	local spot = foot + step
	if flatDistance(spot, home) > FoxConfig.Arena then
		spot = foot
	end
	place(state, brain, floorAt(spot), 0)
	return false
end

-- parte da recompensa de cada jogador = parte do dano que deu (soma 1 entre todos)
function FoxBoss.shares(damageBy: { [Player]: number }): { [Player]: number }
	local total = 0
	for _, dealt in pairs(damageBy) do
		total += dealt
	end
	local list = {}
	for player, dealt in pairs(damageBy) do
		if total > 0 and dealt / total >= FoxConfig.MinShare then
			list[player] = dealt / total
		end
	end
	return list
end

return FoxBoss
