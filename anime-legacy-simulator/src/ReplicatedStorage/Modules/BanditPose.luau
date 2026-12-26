--!strict
--!optimize 2
-- BanditPose (ModuleScript) — ReplicatedStorage > Modules > BanditPose
-- As poses do bandido, feitas à mão para este jogo (graus de cada junta do R15). Só a conta; quem aplica é o BanditMoves.
-- Parado: gingado malandro, girando a faca e espiando os lados. Andando: de tocaia, agachado e na ponta dos pés.
-- Correndo: tronco baixo e faca para trás. Perto de alguém: guarda de briga, com fintas e três golpes diferentes.

local BanditPose = {}

export type Pose = { [string]: Vector3 } -- graus (X, Y, Z) de cada junta; "Move" é o deslocamento do corpo em studs
local V = Vector3.new
local sin, cos, rad, clamp = math.sin, math.cos, math.rad, math.clamp

BanditPose.Joints = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm", RightWrist = "RightHand",
	LeftShoulder = "LeftUpperArm", LeftElbow = "LeftLowerArm", LeftWrist = "LeftHand",
	RightHip = "RightUpperLeg", RightKnee = "RightLowerLeg", RightAnkle = "RightFoot",
	LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftAnkle = "LeftFoot",
}

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
-- sobe de a até b, segura e desce de c até d
local function bump(t: number, a: number, b: number, c: number, d: number): number
	return smooth((t - a) / (b - a)) * (1 - smooth((t - c) / (d - c)))
end

-- pernas dobradas com o pé chapado no chão: `bend` = quanto agacha, `front` = coxa para a frente
local function leg(p: Pose, side: string, bend: number, front: number, out: number, lift: number)
	local thigh = bend + front + lift * 0.9
	local shin = -bend * 2 - lift * 1.3
	p[side .. "Hip"] = V(thigh, 0, if side == "Right" then out else -out)
	p[side .. "Knee"] = V(shin, 0, 0)
	p[side .. "Ankle"] = V(-(thigh + shin) - math.max(0, -front) * 0.7, 0, if side == "Right" then -out else out)
end
local function sink(bend: number): number -- quanto o quadril desce com os joelhos dobrados
	return -1.7 * (1 - cos(rad(bend)))
end

function BanditPose.idle(t: number): Pose
	local p: Pose = {}
	local sway = sin(t * 0.9)
	local breath = sin(t * 1.8)
	local look = sin(t * 0.55) * 34 * smooth(math.abs(sin(t * 0.275)) * 2) -- espia um lado, depois o outro
	local spin = t % 5.2 -- a cada 5 segundos gira a faca na mão
	local twirl = bump(spin, 0.2, 0.7, 1.9, 2.4)
	p.Move = V(sway * 0.09, sink(17) + breath * 0.012, 0)
	p.Root = V(0, 14, sway * 2.2)
	p.Waist = V(-15 + breath * 1.6, 4 + sway * 3, -sway * 3.4)
	p.Neck = V(11 - twirl * 9, look * (1 - twirl) - 10 - twirl * 14, sway * 4)
	-- mão direita: faca na altura do quadril; sobe na hora de girar
	p.RightShoulder = V(10 + twirl * 26 + breath * 2, 0, 15 - twirl * 5)
	p.RightElbow = V(48 + twirl * 40, 0, 0)
	p.RightWrist = V(if twirl > 0.5 then (spin - 0.7) * 600 % 360 else 0, 0, 0)
	-- mão esquerda: polegar no cinto
	p.LeftShoulder = V(-12 + breath * 2, 0, -26)
	p.LeftElbow = V(62, 24, 0)
	p.LeftWrist = V(0, 0, 20)
	leg(p, "Right", 17 + sway * 3, -7, 7, 0)
	leg(p, "Left", 17 - sway * 3, 9, 9, 0)
	return p
end

-- `stride`: fase da passada em radianos (anda com a distância percorrida)
function BanditPose.sneak(t: number, stride: number): Pose
	local p: Pose = {}
	local s, c = sin(stride), cos(stride)
	local bob = cos(stride * 2)
	local peek = sin(t * 0.8) * 26
	p.Move = V(s * 0.05, sink(32) + bob * 0.06, 0)
	p.Root = V(0, s * 7, 0)
	p.Waist = V(-30 + bob * 2, -s * 10, 0)
	p.Neck = V(25, peek, 0)
	p.RightShoulder = V(22 - s * 12, 0, 22)
	p.RightElbow = V(64 + s * 8, 0, 0)
	p.RightWrist = V(-14, 0, 0)
	p.LeftShoulder = V(48 + s * 12, 0, -20)
	p.LeftElbow = V(56 - s * 8, 0, 0)
	p.LeftWrist = V(34, 0, 0) -- palma para a frente, como quem pede silêncio
	leg(p, "Right", 32, s * 24, 4, math.max(0, c) * 30)
	leg(p, "Left", 32, -s * 24, 4, math.max(0, -c) * 30)
	return p
end

function BanditPose.run(_t: number, stride: number): Pose
	local p: Pose = {}
	local s, c = sin(stride), cos(stride)
	local bob = cos(stride * 2)
	p.Move = V(0, sink(18) + bob * 0.13, 0)
	p.Root = V(0, s * 12, 0)
	p.Waist = V(-27, -s * 20, 0)
	p.Neck = V(22, s * 9, 0)
	p.RightShoulder = V(-38 - s * 16, 0, 24) -- faca escondida atrás do corpo
	p.RightElbow = V(34, 0, 0)
	p.RightWrist = V(-20, 0, 0)
	p.LeftShoulder = V(24 + s * 46, 0, -10)
	p.LeftElbow = V(82, 0, 0)
	p.LeftWrist = V(0, 0, 0)
	leg(p, "Right", 18, s * 44, 2, math.max(0, c) * 62)
	leg(p, "Left", 18, -s * 44, 2, math.max(0, -c) * 62)
	return p
end

function BanditPose.guard(t: number): Pose
	local p: Pose = {}
	local hop = math.abs(sin(t * 3.1))
	local sway = sin(t * 1.55)
	local feint = bump(t % 2.6, 1.7, 1.8, 1.9, 2.15) -- finta: ameaça ir e volta
	p.Move = V(sway * 0.12, sink(26) + hop * 0.09, -feint * 0.35)
	p.Root = V(0, 26, 0)
	p.Waist = V(-17 - feint * 9, 8 - feint * 22, sway * 3)
	p.Neck = V(13, -32 + feint * 12, 0)
	p.RightShoulder = V(18 + feint * 34 + sway * 5, 0, 20)
	p.RightElbow = V(84 - feint * 40, 0, 0)
	p.RightWrist = V(-8, 0, 0)
	p.LeftShoulder = V(66 + sway * 6, 0, -8)
	p.LeftElbow = V(74, 0, 0)
	p.LeftWrist = V(10, 0, 0)
	leg(p, "Right", 26, -17, 8, hop * 5)
	leg(p, "Left", 26, 17, 7, hop * 5)
	return p
end

BanditPose.StrikeTime = 0.62
-- golpe `kind` (1 = corte de fora para dentro, 2 = corte de volta, 3 = estocada); u de 0 a 1
function BanditPose.strike(kind: number, u: number): Pose
	local p: Pose = {}
	local wind = bump(u, 0, 0.26, 0.3, 0.42) -- arma o golpe
	local hit = bump(u, 0.28, 0.44, 0.62, 1) -- solta rápido e segura
	local turn = if kind == 2 then -1 else 1
	p.Move = V(0, sink(28), -hit * 0.75 + wind * 0.2)
	p.Root = V(0, 18 - turn * (wind * 14 - hit * 26), 0)
	leg(p, "Right", 28, -24 * hit - 8, 7, 0)
	leg(p, "Left", 28, 30 * hit + 6, 6, 0)
	p.LeftShoulder = V(48 - hit * 74, 0, -18 - hit * 16)
	p.LeftElbow = V(78 - hit * 24, 0, 0)
	p.LeftWrist = V(0, 0, 0)
	p.Neck = V(12, -18 + turn * (wind * 26 - hit * 24), 0)
	if kind == 3 then
		p.Waist = V(-14 - hit * 20 + wind * 8, -wind * 34 + hit * 34, 0)
		p.RightShoulder = V(-34 * wind + 88 * hit + 14, 0, 14 - hit * 10)
		p.RightElbow = V(104 * wind + 6 * hit + 40 * (1 - hit) * (1 - wind), 0, 0)
		p.RightWrist = V(-78 * hit, 0, 0) -- lâmina aponta para a frente
	else
		p.Waist = V(-16 - hit * 12, turn * (-wind * 44 + hit * 48), -turn * hit * 6)
		p.RightShoulder = V(74 * math.max(wind, hit) + 14, turn * (-wind * 58 + hit * 62), 16 * (1 - hit))
		p.RightElbow = V(74 * wind + 14 * hit + 30 * (1 - hit) * (1 - wind), 0, 0)
		p.RightWrist = V(-40 * hit, 0, 0)
	end
	return p
end

function BanditPose.hurt(): Pose
	local p = BanditPose.guard(0)
	p.Waist = V(20, 24, 8)
	p.Neck = V(-16, 22, -10)
	p.LeftShoulder = V(38, 0, -58)
	p.RightShoulder = V(20, 0, 52)
	p.Move = V(0, sink(26), 0.4)
	return p
end

function BanditPose.blend(into: Pose, from: Pose, k: number)
	for joint, goal in pairs(from) do
		local now = into[joint] or Vector3.zero
		into[joint] = now + (goal - now) * k
	end
end

function BanditPose.cframe(joint: string, pose: Pose, scale: number): CFrame
	local a = pose[joint] or Vector3.zero
	local turn = CFrame.Angles(0, rad(a.Y), 0) * CFrame.Angles(rad(a.X), 0, 0) * CFrame.Angles(0, 0, rad(a.Z))
	if joint == "Root" then
		return CFrame.new((pose.Move or Vector3.zero) * scale) * turn
	end
	return turn
end

return BanditPose
