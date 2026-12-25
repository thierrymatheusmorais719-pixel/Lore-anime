--!strict
-- R6AnimationController (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > R6AnimationController
-- O único lugar que escreve nas juntas dos personagens R6. A cada quadro: sente o corpo (velocidade, chão, giro), escolhe o estado,
-- mistura as animações, inclina o corpo e, por cima, põe a camada de golpe, esquiva, bloqueio ou habilidade que o HeroMoves pediu.
-- Cada computador anima todos os personagens a partir do que o Roblox já replica: nada viaja pela rede a cada quadro.

local Players = game:GetService("Players")
local here = script.Parent
local Config = require(here:WaitForChild("AnimationConfig"))
local Library = require(here:WaitForChild("ProceduralPoseLibrary"))
local Adapter = require(here:WaitForChild("R6RigAdapter"))
local Machine = require(here:WaitForChild("AnimationStateMachine"))
local Transition = require(here:WaitForChild("TransitionController"))
local Nado = require(here.Parent:WaitForChild("Nado"))
local Clips = Library.Clips

local Controller = {}
export type Layer = { body: Adapter.Body, weight: number, legs: boolean, name: string }
export type Actor = {
	rig: Adapter.Rig, player: Player?, moves: boolean, memory: Machine.Memory, mixer: Transition.Mixer, senses: Machine.Senses,
	pose: { number }, body: Adapter.Body, phase: number, way: Vector3, yaw: number, spin: number, push: number, speed: number, run: number,
	fight: number, clock: number, skip: number, layer: Layer?, sway: CFrame?, params: RaycastParams, turned: number, born: boolean,
}
local actors: { [Model]: Actor } = {}
Controller.Actors = actors
Controller.Config = Config
Controller.Efeito = nil :: ((kind: string, actor: Actor, power: number) -> ())? -- poeira: quem desenha é o AnimacaoR6

local FLAT = Vector3.new(1, 0, 1)
local buffer, sum = Library.new(), Library.new()

function Controller.isR6(model: Instance?): boolean
	return Adapter.isR6(model)
end

-- `moves` = true: anda, corre, pula. false: só recebe poses prontas (o avatar do lobby)
function Controller.attach(model: Model, player: Player?, moves: boolean): Actor?
	local old = actors[model]
	if old then
		if moves then
			old.moves, old.player = true, player
		end
		return old
	end
	local rig = Adapter.find(model)
	if not rig then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local actor: Actor = {
		rig = rig, player = player, moves = moves, memory = Machine.new(if player then player.UserId % 1009 else 7), mixer = Transition.new("Idle"),
		senses = { speed = 0, forward = 1, side = 0, rise = 0, ground = true, combat = false, ride = false, sit = false, climb = false, swim = false, busy = false },
		pose = Library.pose("Idle"), body = Adapter.body(), phase = 0, way = Vector3.new(0, 0, -1), yaw = 0, spin = 0, push = 0, speed = 0, run = 0,
		fight = 0, clock = 0, skip = 0, layer = nil, sway = nil, params = params, turned = 0, born = true,
	}
	actors[model] = actor
	return actor
end

-- solta o personagem: juntas no lugar e nada guardado
function Controller.detach(model: Model)
	local actor = actors[model]
	if actor then
		actors[model] = nil
		if model.Parent then
			Adapter.release(actor.rig)
		end
	end
end

-- MODO DE COMBATE: chame ao atacar, apanhar ou mirar alguém. `time` = segundos em guarda (0 = sair já)
function Controller.combat(model: Model?, time: number?)
	local actor = model and actors[model]
	if actor then
		actor.fight = if time == 0 then 0 else math.max(actor.fight, os.clock() + (time or Config.Combate))
	end
end

-- o estado atual: "Run", "Fall", "Punch1", "Block"... (nil se este corpo não é animado aqui)
function Controller.state(model: Model?): string?
	local actor = model and actors[model]
	if not actor then
		return nil
	end
	return if actor.layer and actor.layer.weight > 0.5 then actor.layer.name else actor.memory.state
end

--------------------------------------------------------------------------------
-- SENTIR
--------------------------------------------------------------------------------
local function sense(actor: Actor, dt: number)
	local rig, s = actor.rig, actor.senses
	local root, hum, player = rig.root, rig.humanoid, actor.player
	local mine = player ~= nil and player == Players.LocalPlayer
	local v = root.AssemblyLinearVelocity
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -4.1 * rig.scale, 0), actor.params)
	if hit and hit.Instance:IsA("BasePart") and not root.Anchored then -- em cima de algo que anda (barco, plataforma)
		v -= hit.Instance.AssemblyLinearVelocity
	end
	local kind = hum:GetState()
	s.sit = hum.SeatPart ~= nil or kind == Enum.HumanoidStateType.Seated
	s.ride = player ~= nil and player:GetAttribute("Mount") ~= nil or (hum.SeatPart ~= nil and hum.SeatPart.Parent ~= nil and (hum.SeatPart.Parent :: Instance):GetAttribute("Creature") ~= nil)
	s.climb = kind == Enum.HumanoidStateType.Climbing
	s.swim = kind == Enum.HumanoidStateType.Swimming or (if mine then Nado.Active else player ~= nil and Nado.swims(root, hum, player, if hit then root.Position.Y - hit.Position.Y else nil))
	s.ground = root.Anchored or (if mine then hum.FloorMaterial ~= Enum.Material.Air else hit ~= nil and not s.swim)
	s.rise = if root.Anchored then 0 else v.Y
	s.combat = os.clock() < actor.fight
	s.busy = actor.layer ~= nil
	local flat = v * FLAT
	local speed = if root.Anchored then 0 elseif s.swim then math.max(0, v:Dot(root.CFrame.LookVector)) else flat.Magnitude -- nadando para baixo também é nadar
	s.speed = speed
	local k = 1 - math.exp(-dt * Config.SuaveDirecao)
	if speed > Config.Parado then
		local way = root.CFrame:VectorToObjectSpace(flat / speed)
		if math.abs(way.X) < Config.FolgaDirecao then
			way = Vector3.new(0, 0, if way.Z < 0 then -1 else 1)
		end
		-- gira a direção pelo lado mais curto; meia-volta passa pelo passo lateral, nunca pelo zero
		local old, goal = math.atan2(actor.way.X, -actor.way.Z), math.atan2(way.X, -way.Z)
		local gap = (goal - old + math.pi) % (2 * math.pi) - math.pi
		local now = if actor.speed < 2 then goal else old + gap * k
		actor.way = Vector3.new(math.sin(now), 0, -math.cos(now))
	end
	s.forward, s.side = -actor.way.Z, actor.way.X
	-- giro e arranque, para inclinar o corpo
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local turned = (yaw - actor.yaw + math.pi) % (2 * math.pi) - math.pi
	actor.yaw = yaw
	if actor.born then
		actor.born, turned = false, 0
	end
	local slow = 1 - math.exp(-dt * 9)
	actor.spin += (math.clamp(turned / dt, -9, 9) - actor.spin) * slow
	actor.push += (math.clamp((speed - actor.speed) / dt, -120, 120) - actor.push) * slow
	actor.speed = speed
	local runs = math.clamp((speed - Config.CorridaComeca) / (Config.CorridaCheia - Config.CorridaComeca), 0, 1)
	actor.run += (runs * runs * (3 - 2 * runs) - actor.run) * (1 - math.exp(-dt * 8))
end

--------------------------------------------------------------------------------
-- MISTURAR
--------------------------------------------------------------------------------
local function put(name: string, u: number, k: number)
	if k > 0.001 then
		Library.add(sum, Library.sample(name, u, buffer), k)
	end
end

-- andar e correr em qualquer direção, com os pés no mesmo compasso
local function moving(actor: Actor, k: number, dt: number)
	local f, x, run = -actor.way.Z, actor.way.X, actor.run
	local front, back, side = math.max(0, f) ^ 2, math.max(0, -f) ^ 2, x * x
	local stride = (front * (Clips.Walk.Stride :: number * (1 - run) + Clips.Run.Stride :: number * run) + back * (Clips.Back.Stride :: number) + side * (Clips.SideR.Stride :: number)) * actor.rig.scale
	local pace = Config.CicloCaminhada * (1 - run) + Config.CicloCorrida * run
	local rate = math.clamp(actor.speed / math.max(0.5, stride), Config.CicloMin, Config.CicloMax) * pace
	if actor.mixer.current == "Move" then
		actor.phase = (actor.phase + rate * dt) % 1
	end
	local u = actor.phase
	put("Walk", u, k * front * (1 - run))
	put("Run", u, k * front * run)
	put("Back", u, k * back)
	put(if x > 0 then "SideR" else "SideL", u, k * side)
end

local ARMS = { 10, 11, 12, 13, 14, 15 }
local LEGS = { 16, 18, 20, 22 }
local function gather(actor: Actor, dt: number)
	Library.clear(sum)
	for name, track in pairs(actor.mixer.tracks) do
		if name == "Move" then
			moving(actor, track.weight, dt)
		else
			local clip = Clips[name]
			local start = if name == "RunStart" then 0.6 + 0.4 * actor.run else 1
			put(name, track.t / clip.Time, track.weight * start)
			if start < 1 then
				moving(actor, track.weight * (1 - start), dt)
			end
		end
	end
	local move = actor.mixer.tracks.Move
	if move then
		-- em combate e sem correr, os braços ficam meio em guarda
		local guard = if actor.senses.combat then 0.5 * (1 - actor.run) * move.weight else 0
		if guard > 0.01 then
			Library.sample("CombatIdle", actor.clock / Clips.CombatIdle.Time, buffer)
			for _, n in ipairs(ARMS) do
				sum[n] += (buffer[n] - sum[n]) * guard
			end
		end
		if Config.Bracos ~= 1 or Config.Pernas ~= 1 or Config.Inclinacao ~= 1 or Config.Lateral ~= 1 then
			local m = move.weight
			for _, n in ipairs(ARMS) do
				sum[n] *= 1 + (Config.Bracos - 1) * m
			end
			for _, n in ipairs(LEGS) do
				sum[n] *= 1 + (Config.Pernas - 1) * m
			end
			sum[4] *= 1 + (Config.Inclinacao - 1) * m
			sum[6] *= 1 + (Config.Lateral - 1) * m
		end
	end
	Library.lerp(actor.pose, sum, 1 - math.exp(-dt * 42)) -- tira qualquer resto de salto
end

local HIP, UNHIP = CFrame.new(0, -1, 0), CFrame.new(0, 1, 0)
-- o corpo deita na curva, pesa ao arrancar e frear e respira; os pés não saem do lugar
local function lean(actor: Actor)
	local s, fade = actor.senses, 1 - (if actor.layer then actor.layer.weight else 0)
	local free = if s.ride or s.sit or s.climb or s.swim then 0 else fade
	local go = math.min(1, actor.speed / 14)
	local side = math.clamp(actor.spin * actor.speed * Config.Curva * 1, -Config.CurvaMax, Config.CurvaMax) * free * Config.Lateral
	local push = math.clamp(actor.push * Config.Arranco, -Config.ArrancoMax, Config.ArrancoMax) * free * (if s.ground then 1 else 0.3) * s.forward
	local breath = math.sin(actor.clock * 2 * math.pi / Config.RespiracaoTempo) * Config.Respiracao * (1 - go * 0.7) * free
	local look = math.clamp(actor.spin / 6, -1, 1) * Config.CabecaNaCurva * free
	local body = actor.body
	if math.abs(side) + math.abs(push) + math.abs(breath) > 0.05 then
		Adapter.replant(body, body.Torso * HIP * CFrame.Angles(math.rad(breath * 0.5 - push), 0, math.rad(side)) * UNHIP)
		body.RA *= CFrame.Angles(0, 0, math.rad(breath * 0.8))
		body.LA *= CFrame.Angles(0, 0, math.rad(-breath * 0.8))
	end
	if s.ride and actor.sway then -- balança junto com a montaria, pernas e tudo
		local move = HIP * actor.sway * UNHIP
		body.Torso, body.RL, body.LL = move * body.Torso, move * body.RL, move * body.LL
	end
	if math.abs(look) > 0.2 or math.abs(side) > 0.2 then
		body.Head = CFrame.new(0, 1, 0) * CFrame.Angles(0, math.rad(look), math.rad(-side * 0.6)) * CFrame.new(0, -1, 0) * body.Head
	end
	if Config.Efeitos and Controller.Efeito and s.ground and actor.run > 0.5 and math.abs(actor.spin) > 5.5 and actor.clock - actor.turned > 0.7 then
		actor.turned = actor.clock
		Controller.Efeito("Curva", actor, math.abs(actor.spin) / 9)
	end
end

local function animate(actor: Actor, dt: number)
	actor.clock += dt
	if actor.moves and actor.rig.humanoid.Health > 0 then
		sense(actor, dt)
		local fell = -actor.memory.fall
		local state, changed = Machine.step(actor.memory, actor.senses, dt)
		if changed and state == "LandHard" and Controller.Efeito and Config.Efeitos then
			Controller.Efeito("Pouso", actor, math.clamp((fell - Config.PousoForte) / 50, 0.15, 1))
		end
		local node = Machine.node(state)
		if changed and state == "RunStart" then
			actor.phase = 0.5 -- sai da arrancada já no passo certo
		end
		Transition.step(actor.mixer, node, dt)
	else
		Transition.step(actor.mixer, "Idle", dt)
	end
	gather(actor, dt)
	Adapter.solve(actor.pose, actor.body)
	if actor.moves then
		lean(actor)
	end
	local layer = actor.layer
	if layer and layer.weight > 0.001 then
		local k = layer.weight * layer.weight * (3 - 2 * layer.weight)
		-- andando enquanto bate, as pernas continuam a passada
		local legs = layer.legs or actor.speed < 3 and not (actor.senses.ride or actor.senses.sit)
		local before = actor.body.Torso
		Adapter.mix(actor.body, layer.body, k, legs)
		if not legs then
			local torso = actor.body.Torso
			actor.body.Torso = before
			Adapter.replant(actor.body, torso)
		end
	end
	if actor.senses.ground then
		Adapter.floor(actor.body)
	end
	Adapter.apply(actor.rig, actor.body)
end

-- chamado uma vez por quadro pelo HeroMoves (a única conexão)
function Controller.step(dt: number)
	if dt <= 0 then
		return
	end
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else nil
	for model, actor in pairs(actors) do
		local root = actor.rig.root
		if not model.Parent or not root.Parent then
			actors[model] = nil
			continue
		end
		if not actor.moves and not actor.layer then
			continue -- só recebe poses prontas e não há nenhuma agora: não encosta nas juntas
		end
		local far = if eye then (root.Position - eye).Magnitude else 0
		actor.skip += dt
		if far > Config.MuitoLonge and not actor.layer then
			actor.skip = 0
		elseif far < Config.Longe or actor.layer or actor.skip > 0.045 then
			animate(actor, math.min(actor.skip, 0.1))
			actor.skip = 0
		end
	end
end

return Controller
