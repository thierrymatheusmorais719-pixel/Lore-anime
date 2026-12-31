--!strict
-- HeroMoves (ModuleScript) — ReplicatedStorage > Modules > HeroMoves
-- Aplica as poses do HeroPose por cima da animação do avatar, com entrada e saída suaves. Roda no CLIENTE de cada jogador,
-- para o próprio avatar e para os dos outros. No R15 escreve nas juntas; no R6 vira uma camada do R6AnimationController, que traduz a pose
-- para as seis peças e é o único que escreve nelas. HeroMoves.clip toca os clipes feitos no Blender só para o R6.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local BanditPose = require(script.Parent:WaitForChild("BanditPose"))
local System = script.Parent:WaitForChild("AnimationSystem")
local Animador = require(System:WaitForChild("R6AnimationController"))
local Adapter = require(System:WaitForChild("R6RigAdapter"))
local Library = require(System:WaitForChild("ProceduralPoseLibrary"))
local PRIORITY = require(System:WaitForChild("AnimationConfig")).Prioridade

local HeroMoves = {}
export type Sampler = (t: number) -> BanditPose.Pose

type Act = { model: Model, joints: { [string]: any }, actor: Animador.Actor?, clips: { string }?, name: string, rank: number, scale: number, pose: BanditPose.Pose, sample: Sampler, start: number, time: number, weight: number, legs: boolean, root: BasePart, frozen: number?, last: boolean? }
local acts: { [Model]: Act } = {}
local RIDE = "Vigia" -- nome da pose de quem está dentro do Vigia da Tempestade
local LEGS = { Root = true, RightHip = true, RightKnee = true, RightAnkle = true, LeftHip = true, LeftKnee = true, LeftAnkle = true }

local target = Adapter.body()

local function jointsOf(model: Model): { [string]: any }?
	local joints = {}
	for joint, limb in pairs(BanditPose.Joints) do
		local part = model:FindFirstChild(limb)
		local found = part and part:FindFirstChild(joint)
		if not found or not (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then
			return nil
		end
		joints[joint] = found
	end
	return joints
end

local function busy(model: Model, rank: number): boolean
	local act = acts[model]
	return act ~= nil and act.time > 0 and act.rank > rank and os.clock() - act.start < act.time
end

local function begin(model: Model?, sample: Sampler, time: number, legs: boolean, name: string, rank: number, clips: { string }?): boolean
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not model or not root or not root:IsA("BasePart") then
		return false
	end
	local old = acts[model]
	if old and old.last then
		return true -- já caiu derrotado: nenhum golpe atrasado levanta o corpo
	elseif old and old.name == RIDE and old.time > 0 and name ~= RIDE and rank < PRIORITY.Morte then
		return true -- no peito do gigante o corpo flutua até ele sumir: soco, corrida e guarda não derrubam essa pose
	end
	local actor = if old then old.actor elseif Animador.isR6(model) then Animador.attach(model, nil, false) else nil
	local joints = if old then old.joints elseif actor then {} else jointsOf(model)
	if not joints then
		return false
	end
	local act: Act = { model = model, joints = joints, actor = actor, clips = clips, name = name, rank = rank, scale = root.Size.Y / 2, pose = if old then old.pose elseif clips then {} else sample(0), sample = sample, start = os.clock(), time = time, weight = if old then old.weight else 0, legs = legs, root = root }
	acts[model] = act
	if actor then
		local layer = actor.layer
		if layer then
			layer.legs, layer.name = legs, name
		else
			actor.layer = { body = if clips then Library.body(clips[1], 0, Adapter.body()) else Adapter.fromR15(act.pose, Adapter.body()), weight = 0, legs = legs, name = name }
		end
	end
	return true
end

-- `sample(t)` devolve a pose no segundo t. legs = false deixa as pernas livres para andar enquanto bate
function HeroMoves.play(model: Model?, sample: Sampler, time: number, legs: boolean, name: string?, rank: number?): boolean
	return begin(model, sample, time, legs, name or "Attack", rank or PRIORITY.Habilidade, nil)
end

-- toca clipes do Blender num corpo R6. Um nome só: o clipe dura `time` segundos. Uma lista: cada um no seu tempo, e o último repete até
-- completar `time`. Devolve false no R15 (quem chama usa a pose antiga). `rank` = AnimationConfig.Prioridade
local function nothing(): BanditPose.Pose
	return {}
end
function HeroMoves.clip(model: Model?, names: string | { string }, time: number?, legs: boolean, rank: number?): boolean
	if not model or not Animador.isR6(model) then
		return false
	end
	local list = if type(names) == "string" then { names } else names
	local level = rank or PRIORITY.Ataque
	if busy(model, level) then
		return true -- algo mais importante está acontecendo: este gesto fica de fora
	end
	local last = list[#list]
	list = if #list == 1 then { Library.pick(last) } else list
	return begin(model, nothing, time or Library.Clips[list[1]].Time, legs, last, level, list)
end
function HeroMoves.r6(model: Model?): boolean
	return model ~= nil and Animador.isR6(model)
end
function HeroMoves.busy(model: Model): boolean
	return busy(model, -1)
end

-- a queda de quem foi derrotado: depois dela, nada mais mexe neste corpo
function HeroMoves.fall(model: Model, sample: Sampler): boolean
	local done = HeroMoves.play(model, sample, math.huge, true, "Morte", PRIORITY.Morte)
	if done then
		acts[model].last, acts[model].name, acts[model].rank = true, "Morte", PRIORITY.Morte
	end
	return done
end

-- pausa de impacto: a pose para no ar por `time` segundos e continua de onde estava
-- `till` = até quando fica parado (padrão: `time` a partir de agora)
function HeroMoves.freeze(model: Model, time: number, till: number?)
	local act = acts[model]
	if act and act.name ~= RIDE then -- quem está no gigante vai junto com ele: parar no ar o deixaria flutuando
		act.start += time
		act.frozen = till or os.clock() + time
	end
end

-- `name` = encerra só se for esta pose. A de quem está no gigante só para quando é pedida pelo nome
function HeroMoves.stop(model: Model, name: string?)
	local act = acts[model]
	if act and not act.last and (act.name == name or (name == nil and act.name ~= RIDE)) then
		act.time = 0
	end
end

local function sampleClips(act: Act, t: number)
	local clips = act.clips :: { string }
	local name, u = clips[1], 0
	if #clips == 1 then
		u = if Library.Clips[name].Loop then t / Library.Clips[name].Time elseif act.time > 0 then t / act.time else 1 -- encerrada no meio: some pela última pose
	else
		for i, step in ipairs(clips) do
			name = step
			local long = Library.Clips[step].Time
			u = t / long
			if u < 1 or i == #clips then
				break
			end
			t -= long
		end
	end
	Library.body(name, u, target)
end

-- Stepped roda depois das animações do Roblox e antes da física: a nossa pose fica por cima
RunService.Stepped:Connect(function(_, dt: number)
	local now = os.clock()
	for model, act in pairs(acts) do
		local t = math.max(0, now - act.start)
		local held = act.frozen ~= nil and now < (act.frozen :: number)
		local leaving = t >= act.time
		act.weight = math.clamp(act.weight + (if leaving then -dt / 0.16 else dt / 0.05), 0, 1)
		if not model.Parent or not act.root.Parent or (leaving and act.weight <= 0) then
			acts[model] = nil
			if act.actor then
				act.actor.layer = nil
			end
			continue
		end
		local layer = act.actor and act.actor.layer
		if layer then -- R6: só prepara a camada; quem escreve nas juntas é o Animador, logo abaixo
			layer.weight = act.weight
			if not held then
				if act.clips then
					sampleClips(act, math.min(t, act.time))
				else
					Adapter.fromR15(act.sample(math.min(t, act.time)), target)
				end
				Adapter.mix(layer.body, target, 1 - math.exp(-dt * (if act.clips then 60 else 34)), true)
			end
			continue
		end
		if not held then
			BanditPose.blend(act.pose, act.sample(math.min(t, act.time)), 1 - math.exp(-dt * 34))
		end
		local k = act.weight * act.weight * (3 - 2 * act.weight)
		-- andando, as pernas ficam com a animação normal
		local still = act.legs or (act.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude < 3
		for joint, motor in pairs(act.joints) do
			if still or not LEGS[joint] then
				motor.Transform = motor.Transform:Lerp(BanditPose.cframe(joint, act.pose, act.scale), k)
			end
		end
	end
	Animador.step(dt)
end)

Players.PlayerRemoving:Connect(function(player)
	if player.Character then
		acts[player.Character] = nil
		Animador.detach(player.Character)
	end
end)

return HeroMoves
