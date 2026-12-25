--!strict
-- HeroMoves (ModuleScript) — ReplicatedStorage > Modules > HeroMoves
-- Aplica as poses do HeroPose por cima da animação do avatar, com entrada e saída suaves. Roda no CLIENTE de cada jogador,
-- para o próprio avatar e para os dos outros. Só funciona em R15; play devolve false no R6 (quem chama usa a animação antiga).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local BanditPose = require(script.Parent:WaitForChild("BanditPose"))

local HeroMoves = {}
export type Sampler = (t: number) -> BanditPose.Pose

type Act = { model: Model, joints: { [string]: any }, scale: number, pose: BanditPose.Pose, sample: Sampler, start: number, time: number, weight: number, legs: boolean, root: BasePart, frozen: number?, last: boolean? }
local acts: { [Model]: Act } = {}
local LEGS = { Root = true, RightHip = true, RightKnee = true, RightAnkle = true, LeftHip = true, LeftKnee = true, LeftAnkle = true }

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

-- `sample(t)` devolve a pose no segundo t. legs = false deixa as pernas livres para andar enquanto bate
function HeroMoves.play(model: Model?, sample: Sampler, time: number, legs: boolean): boolean
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not model or not root or not root:IsA("BasePart") then
		return false
	end
	local old = acts[model]
	if old and old.last then
		return true -- já caiu derrotado: nenhum golpe atrasado levanta o corpo
	end
	local joints = if old then old.joints else jointsOf(model)
	if not joints then
		return false
	end
	acts[model] = { model = model, joints = joints, scale = root.Size.Y / 2, pose = if old then old.pose else sample(0), sample = sample, start = os.clock(), time = time, weight = if old then old.weight else 0, legs = legs, root = root }
	return true
end

-- a queda de quem foi derrotado: depois dela, nada mais mexe neste corpo
function HeroMoves.fall(model: Model, sample: Sampler): boolean
	local done = HeroMoves.play(model, sample, math.huge, true)
	if done then
		acts[model].last = true
	end
	return done
end

-- pausa de impacto: a pose para no ar por `time` segundos e continua de onde estava
-- `till` = até quando fica parado (padrão: `time` a partir de agora)
function HeroMoves.freeze(model: Model, time: number, till: number?)
	local act = acts[model]
	if act then
		act.start += time
		act.frozen = till or os.clock() + time
	end
end

function HeroMoves.stop(model: Model)
	local act = acts[model]
	if act and not act.last then
		act.time = 0
	end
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
end)

Players.PlayerRemoving:Connect(function(player)
	if player.Character then
		acts[player.Character] = nil
	end
end)

return HeroMoves
