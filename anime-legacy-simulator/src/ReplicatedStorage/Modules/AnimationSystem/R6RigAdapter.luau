--!strict
-- R6RigAdapter (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > R6RigAdapter
-- Encontra as seis juntas do R6 pelas peças que elas ligam (não pelo nome) e transforma poses em Motor6D.Transform. Nunca mexe em C0
-- ou C1. Também traduz as poses feitas para o R15 (combos, sinais, quedas, habilidades) para as seis peças do R6, e cria mãos e pés
-- invisíveis na ponta dos braços e das pernas, onde a espada, os rastros e os dedos dos sinais se prendem.

local BanditPose = require(script.Parent.Parent:WaitForChild("BanditPose"))
local Adapter = {}
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad

-- posição de cada peça em volta do HumanoidRootPart: tronco e pernas no espaço do personagem; cabeça e braços no espaço do tronco
export type Body = { Torso: CFrame, Head: CFrame, RA: CFrame, LA: CFrame, RL: CFrame, LL: CFrame, RH: CFrame, LH: CFrame }
export type Joint = { motor: Motor6D, before: CFrame, after: CFrame, rest: Vector3 }
export type Rig = { model: Model, root: BasePart, humanoid: Humanoid, scale: number, joints: { [string]: Joint }, hands: { [string]: Weld }, made: { Instance } }

local PARTS = { Torso = "Torso", Head = "Head", RA = "Right Arm", LA = "Left Arm", RL = "Right Leg", LL = "Left Leg" }
local REST = { Torso = V(0, 0, 0), Head = V(0, 1.5, 0), RA = V(1.5, 0, 0), LA = V(-1.5, 0, 0), RL = V(0.5, -2, 0), LL = V(-0.5, -2, 0) }
Adapter.Parts, Adapter.Rest = PARTS, REST

function Adapter.isR6(model: Instance?): boolean
	return model ~= nil and model:FindFirstChild("Torso") ~= nil and model:FindFirstChild("Right Arm") ~= nil and model:FindFirstChild("UpperTorso") == nil
end

-- nil enquanto faltar alguma peça ou junta
function Adapter.find(model: Model): Rig?
	local root, torso, humanoid = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild("Torso"), model:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not torso or not humanoid then
		return nil
	end
	local scale = root.Size.Y / 2
	local joints: { [string]: Joint } = {}
	for _, holder in ipairs({ root, torso } :: { Instance }) do
		for _, motor in ipairs(holder:GetChildren()) do
			if motor:IsA("Motor6D") then
				for key, name in pairs(PARTS) do
					local from: Instance = if key == "Torso" then root else torso
					if motor.Part0 == from and motor.Part1 ~= nil and motor.Part1.Name == name and motor.Part1.Parent == model then
						joints[key] = { motor = motor, before = motor.C0:Inverse(), after = motor.C1, rest = (motor.C0 * motor.C1:Inverse()).Position }
					end
				end
			end
		end
	end
	for key in pairs(PARTS) do
		if not joints[key] then
			return nil
		end
	end
	local rig: Rig = { model = model, root = root, humanoid = humanoid, scale = scale, joints = joints, hands = {}, made = {} }
	for name, spot in pairs({ RightHand = { "Right Arm", "RH" }, LeftHand = { "Left Arm", "LH" }, RightFoot = { "Right Leg", "RF" }, LeftFoot = { "Left Leg", "LF" } }) do
		local limb = model:FindFirstChild(spot[1]) :: BasePart
		local ready = model:FindFirstChild(name) -- a cópia do lobby já vem com as pontas do original
		if ready and ready:GetAttribute("PontaR6") then
			local weld = ready:FindFirstChildOfClass("Weld")
			if weld then
				rig.hands[spot[2]] = weld
			end
			table.insert(rig.made, ready)
		elseif not ready then
			local tip = Instance.new("Part")
			tip.Name = name
			tip.Size = V(limb.Size.X, limb.Size.Y * 0.15, limb.Size.Z)
			tip.Transparency, tip.Color = 1, limb.Color
			tip.CanCollide, tip.CanQuery, tip.CanTouch, tip.Massless, tip.CastShadow = false, false, false, true, false
			tip:SetAttribute("PontaR6", true)
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = limb, tip
			weld.C0 = CF(0, -limb.Size.Y * 0.425, 0)
			tip.CFrame = limb.CFrame * weld.C0
			weld.Parent = tip
			tip.Parent = model
			table.insert(rig.made, tip)
			rig.hands[spot[2]] = weld
		end
	end
	return rig
end

function Adapter.release(rig: Rig)
	for _, joint in pairs(rig.joints) do
		joint.motor.Transform = CFrame.identity
	end
	for _, part in ipairs(rig.made) do
		part:Destroy()
	end
	table.clear(rig.made)
	table.clear(rig.hands)
end

function Adapter.body(): Body
	return { Torso = CFrame.identity, Head = CF(REST.Head), RA = CF(REST.RA), LA = CF(REST.LA), RL = CF(REST.RL), LL = CF(REST.LL), RH = CFrame.identity, LH = CFrame.identity }
end

local function turn(x: number, y: number, z: number): CFrame
	return ANG(0, rad(y), 0) * ANG(rad(x), 0, 0) * ANG(0, 0, rad(z))
end
local HIP, UNHIP, NECK, HEAD = CF(0, -1, 0), CF(0, 1, 0), CF(0, 1, 0), CF(0, 0.5, 0)

-- 24 números -> posição das peças
function Adapter.solve(p: { number }, out: Body): Body
	local whole = CF(p[1], p[2], p[3]) * HIP * turn(p[4], p[5], p[6]) * UNHIP
	out.Head = NECK * turn(p[7], p[8], p[9]) * HEAD
	out.RA = CF(1.25, 0.6, 0) * turn(p[10], p[11], p[12]) * CF(0.25, -0.6, 0)
	out.LA = CF(-1.25, 0.6, 0) * turn(p[13], p[14], p[15]) * CF(-0.25, -0.6, 0)
	local rl = CF(whole * V(0.5, -1, 0)) * turn(p[16], p[17], p[18]) * CF(0, p[19] - 1, 0)
	local ll = CF(whole * V(-0.5, -1, 0)) * turn(p[20], p[21], p[22]) * CF(0, p[23] - 1, 0)
	if math.abs(p[24]) > 0.01 then -- cambalhota em volta da barriga
		local flip = CF(0, -0.4, 0) * ANG(rad(p[24]), 0, 0) * CF(0, 0.4, 0)
		whole, rl, ll = flip * whole, flip * rl, flip * ll
	end
	out.Torso, out.RL, out.LL = whole, rl, ll
	out.RH, out.LH = CFrame.identity, CFrame.identity
	return out
end

-- a rotação mais parecida com `ref` cujo "para baixo" aponta para `dir`
local function align(ref: CFrame, dir: Vector3): CFrame
	local down, goal = -ref.UpVector, dir.Unit
	local axis, dot = down:Cross(goal), math.clamp(down:Dot(goal), -1, 1)
	if axis.Magnitude < 1e-4 then
		return if dot > 0 then ref.Rotation else ref.Rotation * ANG(math.pi, 0, 0)
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(dot)) * ref.Rotation
end

-- liga o quadril (que mudou de lugar) ao pé, que fica onde estava
-- `gap` = quanto a perna já estava fora do encaixe (as poses do pacote do dono usam isso); `short` = o quanto ela já estava esticada
local function reach(torso: CFrame, side: number, ref: CFrame, foot: Vector3, gap: Vector3?, short: number?): CFrame
	local hip = torso * V(0.5 * side, -1, 0) + (gap or Vector3.zero)
	local way = foot - hip
	local long = way.Magnitude
	if long < 0.05 then
		return CF(hip) * ref.Rotation * CF(0, 0, 0)
	end
	return CF(hip) * align(ref, way) * CF(0, math.clamp(2 - long, math.min(-0.12, short or 0), 1) - 1, 0)
end
local SOLE = V(0, -1, 0)
function Adapter.replant(body: Body, torso: CFrame)
	for side = 1, -1, -2 do
		local leg = if side == 1 then body.RL else body.LL
		local out = leg * UNHIP.Position - body.Torso * V(0.5 * side, -1, 0) -- do quadril até o topo da perna
		local along = out:Dot(leg.UpVector)
		local gap = out - leg.UpVector * along
		local new = reach(torso, side, leg, leg * SOLE, if gap.Magnitude > 0.02 then gap else nil, along - 0.02)
		if side == 1 then
			body.RL = new
		else
			body.LL = new
		end
	end
	body.Torso = torso
end

-- no chão, nem o pé nem a quina da sola passam para baixo dele: a perna encolhe um pouco para dentro do tronco
local function above(leg: CFrame): CFrame
	local low = (leg * SOLE).Y - 0.5 * (math.abs(leg.RightVector.Y) + math.abs(leg.LookVector.Y))
	if low >= -3.07 then
		return leg
	end
	return leg * CF(0, math.min(0.8, (-3.07 - low) / math.max(0.35, leg.UpVector.Y)), 0)
end
function Adapter.floor(body: Body)
	body.RL, body.LL = above(body.RL), above(body.LL)
end

local function about(at: Vector3, joint: string, pose: BanditPose.Pose): CFrame
	return CF(at) * BanditPose.cframe(joint, pose, 1) * CF(-at)
end
-- pose de 15 juntas -> as seis peças: o tronco segue o peito, cada braço aponta para onde a mão ia ficar e cada perna para o pé
function Adapter.fromR15(pose: BanditPose.Pose, out: Body): Body
	local lower = about(V(0, -1, 0), "Root", pose)
	local upper = lower * about(V(0, -0.6, 0), "Waist", pose)
	out.Torso = upper
	out.Head = NECK * BanditPose.cframe("Neck", pose, 1) * HEAD
	for side = 1, -1, -2 do
		local name = if side == 1 then "Right" else "Left"
		local a = about(V(1.25 * side, 0.6, 0), name .. "Shoulder", pose)
		local b = a * about(V(1.5 * side, 0.1, 0), name .. "Elbow", pose)
		local c = b * about(V(1.5 * side, -0.7, 0), name .. "Wrist", pose)
		local start = a * V(1.5 * side, 0.6, 0)
		local way = c * V(1.5 * side, -1, 0) - start
		local long = way.Magnitude
		way -= a.UpVector * math.max(0, 0.8 - long) -- cotovelo todo dobrado: a direção vem mais do braço
		local rot = align(a:Lerp(b, 0.5), way)
		local arm = CF(1.25 * side, 0.6, 0) * rot * CF(0.25 * side, math.clamp(1.6 - long, 0, 0.6) - 0.6, 0)
		local hand = rot:Inverse() * c.Rotation
		local hip = lower * about(V(0.5 * side, -1, 0), name .. "Hip", pose)
		local foot = hip * about(V(0.5 * side, -1.9, 0), name .. "Knee", pose) * about(V(0.5 * side, -2.7, 0), name .. "Ankle", pose) * V(0.5 * side, -3, 0)
		local leg = reach(upper, side, hip, foot)
		if side == 1 then
			out.RA, out.RH, out.RL = arm, hand, leg
		else
			out.LA, out.LH, out.LL = arm, hand, leg
		end
	end
	return out
end

local KEYS = { "Torso", "Head", "RA", "LA", "RL", "LL", "RH", "LH" }
function Adapter.mix(into: Body, goal: Body, k: number, legs: boolean)
	local to, from = into :: any, goal :: any
	for _, key in ipairs(KEYS) do
		if legs or (key ~= "RL" and key ~= "LL") then
			to[key] = to[key]:Lerp(from[key], k)
		end
	end
end

local function set(rig: Rig, key: string, at: CFrame)
	local j = rig.joints[key]
	local spot = j.rest + (at.Position - REST[key]) * rig.scale
	j.motor.Transform = j.before * CF(spot) * at.Rotation * j.after
end
local lastHand: { [Weld]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local function hold(rig: Rig, key: string, turned: CFrame)
	local weld = rig.hands[key]
	if weld and lastHand[weld] ~= turned then
		lastHand[weld] = turned
		weld.C0 = CF(0, -0.85 * rig.scale, 0) * turned
	end
end
-- escreve a pose nas juntas (uma vez por quadro)
function Adapter.apply(rig: Rig, body: Body)
	local inside = body.Torso:Inverse()
	set(rig, "Torso", body.Torso)
	set(rig, "Head", body.Head)
	set(rig, "RA", body.RA)
	set(rig, "LA", body.LA)
	set(rig, "RL", inside * body.RL)
	set(rig, "LL", inside * body.LL)
	hold(rig, "RH", body.RH)
	hold(rig, "LH", body.LH)
end

return Adapter
