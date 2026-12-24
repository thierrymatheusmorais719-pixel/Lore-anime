--!strict
-- MovePose (ModuleScript) — ReplicatedStorage > Modules > MovePose
-- Poses de movimento e defesa do avatar R15, feitas à mão para este jogo: esquiva, pulo no ar, pouso pesado, guarda erguida,
-- defesa perfeita e guarda quebrada. Só a conta (graus de cada junta); quem aplica é o HeroMoves.

local BanditPose = require(script.Parent:WaitForChild("BanditPose"))
type Pose = BanditPose.Pose
local V = Vector3.new
local sin, clamp = math.sin, math.clamp
local MovePose = {}

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function bump(t: number, a: number, b: number, c: number, d: number): number
	return smooth((t - a) / (b - a)) * (1 - smooth((t - c) / (d - c)))
end
local function legs(p: Pose, right: number, rightKnee: number, left: number, leftKnee: number)
	p.RightHip, p.RightKnee, p.RightAnkle = V(right, 0, 4), V(-rightKnee, 0, 0), V(math.max(-30, rightKnee - right) * 0.5, 0, 0)
	p.LeftHip, p.LeftKnee, p.LeftAnkle = V(left, 0, -4), V(-leftKnee, 0, 0), V(math.max(-30, leftKnee - left) * 0.5, 0, 0)
end

-- esquiva: corpo baixo e esticado na direção (side: -1 esquerda, 0 frente, 1 direita; back = recuo). u de 0 a 1
function MovePose.dash(u: number, side: number, back: boolean): Pose
	local p: Pose = {}
	local k = bump(u, 0, 0.18, 0.62, 1)
	local lean = if back then 24 else -46
	p.Move = V(0, -0.75 * k, 0)
	p.Root = V((if side ~= 0 then -14 else lean * 0.45) * k, 0, -side * 26 * k)
	p.Waist = V((if side ~= 0 then -16 else lean * 0.5) * k, side * 22 * k, -side * 10 * k)
	p.Neck = V((if back then -10 else 30) * k, -side * 18 * k, 0)
	p.RightShoulder, p.RightElbow, p.RightWrist = V((if back then 58 else -52) * k, 0, 18 * k), V(46 * k, 0, 0), V(0, 0, 0)
	p.LeftShoulder, p.LeftElbow, p.LeftWrist = V((if back then 44 else -40) * k, 0, -22 * k), V(58 * k, 0, 0), V(0, 0, 0)
	legs(p, 54 * k, 78 * k, -26 * k, 30 * k)
	return p
end

-- pulo no ar: encolhe, dá o impulso e abre
function MovePose.airJump(u: number): Pose
	local p: Pose = {}
	local tuck, open = bump(u, 0, 0.16, 0.24, 0.46), bump(u, 0.3, 0.5, 0.75, 1)
	p.Root = V(-10 * tuck + 6 * open, 0, 0)
	p.Waist = V(-26 * tuck + 12 * open, 0, 0)
	p.Neck = V(10 * tuck - 12 * open, 0, 0)
	p.RightShoulder, p.LeftShoulder = V(-34 * tuck - 18 * open, 0, 14 + 52 * open), V(-34 * tuck - 18 * open, 0, -14 - 52 * open)
	p.RightElbow, p.LeftElbow = V(52 * tuck + 16 * open, 0, 0), V(52 * tuck + 16 * open, 0, 0)
	p.RightWrist, p.LeftWrist = V(0, 0, 0), V(0, 0, 0)
	legs(p, 84 * tuck + 26 * open, 108 * tuck + 40 * open, 70 * tuck - 18 * open, 100 * tuck + 12 * open)
	return p
end

-- pouso pesado: joelho e punho no chão
function MovePose.land(u: number, power: number): Pose
	local p: Pose = {}
	local k = bump(u, 0, 0.08, 0.45, 1) * power
	p.Move = V(0, -1.35 * k, 0)
	p.Root = V(-12 * k, 0, 0)
	p.Waist = V(-34 * k, 10 * k, 0)
	p.Neck = V(24 * k, 0, 0)
	p.RightShoulder, p.RightElbow, p.RightWrist = V(52 * k, 0, 8 * k), V(6 * k, 0, 0), V(0, 0, 0)
	p.LeftShoulder, p.LeftElbow, p.LeftWrist = V(-46 * k, 0, -40 * k), V(22 * k, 0, 0), V(0, 0, 0)
	legs(p, -16 * k, 96 * k, 88 * k, 92 * k)
	return p
end

-- guarda erguida: antebraços cruzados na frente do rosto. `shake` treme quando um golpe bate nela (0 a 1)
function MovePose.block(t: number, shake: number): Pose
	local p: Pose = {}
	local up = smooth(t / 0.1)
	local breath = sin(t * 3) * 1.2
	local j = sin(t * 90) * 4 * shake
	p.Move = V(0, -0.22 * up, 0.35 * shake)
	p.Root = V(0, 16 * up, 0)
	p.Waist = V((-9 + breath - shake * -14) * up, j, 0)
	p.Neck = V(8 * up, -16 * up, 0)
	p.RightShoulder, p.RightElbow, p.RightWrist = V((74 + breath + j) * up, -26 * up, 4 * up), V(96 * up, 0, 0), V(0, 0, 0)
	p.LeftShoulder, p.LeftElbow, p.LeftWrist = V((66 + breath - j) * up, 30 * up, -4 * up), V(100 * up, 0, 0), V(0, 0, 0)
	legs(p, 6 * up, 26 * up, 30 * up, 28 * up)
	return p
end

-- defesa perfeita: o braço varre para fora e desvia o golpe
function MovePose.parry(u: number): Pose
	local p: Pose = {}
	local k = bump(u, 0, 0.12, 0.5, 1)
	p.Root = V(0, -10 * k, 0)
	p.Waist = V(4 * k, -38 * k, 0)
	p.Neck = V(0, 34 * k, 0)
	p.RightShoulder, p.RightElbow, p.RightWrist = V(82 * k, 58 * k, 34 * k), V(24 * k, 0, 0), V(-20 * k, 0, 0)
	p.LeftShoulder, p.LeftElbow, p.LeftWrist = V(-18 * k, 0, -18 * k), V(74 * k, 0, 0), V(0, 0, 0)
	legs(p, -14 * k, 14 * k, 34 * k, 36 * k)
	return p
end

-- guarda quebrada / atordoado: braços jogados para trás, corpo mole, cabeça girando
function MovePose.broken(t: number, time: number): Pose
	local p: Pose = {}
	local hit, daze = bump(t, 0, 0.08, 0.25, 0.6), bump(t, 0.2, 0.5, time - 0.25, time)
	local w = t * 5
	p.Move = V(sin(w) * 0.1 * daze, -0.2 * daze, 0.3 * hit)
	p.Root = V(8 * hit, 0, sin(w) * 4 * daze)
	p.Waist = V(26 * hit - 20 * daze, sin(w * 0.7) * 8 * daze, math.cos(w) * 7 * daze)
	p.Neck = V(-22 * hit - 14 * daze, sin(w) * 14 * daze, math.cos(w) * 16 * daze)
	p.RightShoulder, p.LeftShoulder = V(-20 * hit + 8 * daze, 0, 78 * hit + 10 * daze), V(-20 * hit + 8 * daze, 0, -78 * hit - 10 * daze)
	p.RightElbow, p.LeftElbow = V(20 * hit + 14 * daze, 0, 0), V(20 * hit + 14 * daze, 0, 0)
	p.RightWrist, p.LeftWrist = V(0, 0, 0), V(0, 0, 0)
	legs(p, -10 * hit + 10 * daze, 14 * hit + 24 * daze, 22 * hit + 14 * daze, 14 * hit + 30 * daze)
	return p
end

-- CONJURAR (PowerConfig): `t` em segundos, `cast` = tempo parado antes de sair. Quatro jeitos, um para cada tipo de habilidade
local function arms(p: Pose, right: Vector3, rightElbow: number, left: Vector3, leftElbow: number)
	p.RightShoulder, p.RightElbow, p.RightWrist = right, V(rightElbow, 0, 0), V(0, 0, 0)
	p.LeftShoulder, p.LeftElbow, p.LeftWrist = left, V(leftElbow, 0, 0), V(0, 0, 0)
end
-- palma para a frente (projétil, raio, corte)
function MovePose.palm(t: number, cast: number): Pose
	local p: Pose = {}
	local wind = smooth(t / math.max(cast, 0.08))
	local out = smooth((t - cast) / 0.07) * (1 - smooth((t - cast - 0.35) / 0.25))
	local w = wind * (1 - smooth((t - cast) / 0.07))
	p.Move = V(0, -0.35 * math.max(w, out), 0)
	p.Waist = V(-8 * w - 14 * out, -34 * w + 36 * out, 0)
	p.Neck = V(8 * out, 28 * w - 30 * out, 0)
	arms(p, V(-28 * w + 94 * out, 0, 14 * w + 4 * out), 96 * w + 2 * out, V(70 * w - 26 * out, 0, -14 * w - 18 * out), 20 * w + 70 * out)
	p.RightWrist = V(-58 * out, 0, 0)
	legs(p, -20 * math.max(w, out), 16 * out, 34 * math.max(w, out), 38 * math.max(w, out))
	return p
end
-- braços para o céu e golpe para baixo (pilar, raios do céu, supernova, era glacial)
function MovePose.raise(t: number, cast: number): Pose
	local p: Pose = {}
	local up = smooth(t / math.max(cast * 0.45, 0.1)) * (1 - smooth((t - cast) / 0.1))
	local down = smooth((t - cast) / 0.1) * (1 - smooth((t - cast - 0.4) / 0.35))
	local shake = sin(t * 70) * 1.6 * up
	p.Move = V(0, 0.15 * up - 0.95 * down, 0)
	p.Waist = V(16 * up - 44 * down, 0, 0)
	p.Neck = V(26 * up + 16 * down, 0, 0)
	arms(p, V(164 * up + 58 * down + shake, 0, 26 * up + 8 * down), 14 * up, V(164 * up + 58 * down - shake, 0, -26 * up - 8 * down), 14 * up)
	p.RightWrist, p.LeftWrist = V(-30 * up - 40 * down, 0, 0), V(-30 * up - 40 * down, 0, 0)
	legs(p, 6 * up - 14 * down, 10 * up + 54 * down, 10 * up + 58 * down, 12 * up + 62 * down)
	return p
end
-- encolhe e abre o peito (rugido, onda em volta, escudo, contra-golpe)
function MovePose.roar(t: number, cast: number): Pose
	local p: Pose = {}
	local tuck = smooth(t / math.max(cast * 0.6, 0.08)) * (1 - smooth((t - cast) / 0.08))
	local open = smooth((t - cast) / 0.08) * (1 - smooth((t - cast - 0.5) / 0.3))
	local shake = sin(t * 80) * 2.2 * open
	p.Move = V(0, -0.8 * tuck - 0.45 * open, 0)
	p.Waist = V(-38 * tuck + 20 * open, shake, 0)
	p.Neck = V(-14 * tuck + 30 * open, 0, 0)
	arms(p, V(48 * tuck - 34 * open, 34 * tuck, 58 * open), 108 * tuck + 38 * open + shake, V(48 * tuck - 34 * open, -34 * tuck, -58 * open), 108 * tuck + 38 * open - shake)
	legs(p, 26 * tuck - 12 * open, 58 * tuck + 28 * open, 34 * tuck + 30 * open, 62 * tuck + 36 * open)
	return p
end
-- segura uma esfera acima da cabeça e arremessa
function MovePose.hurl(t: number, cast: number): Pose
	local p: Pose = {}
	local up = smooth(t / 0.4) * (1 - smooth((t - cast) / 0.14))
	local throw = smooth((t - cast) / 0.14) * (1 - smooth((t - cast - 0.5) / 0.35))
	local strain = sin(t * 60) * (1 + 2 * clamp(t / math.max(cast, 0.1), 0, 1)) * up
	p.Move = V(0, -0.5 * up - 0.5 * throw, 0)
	p.Waist = V(20 * up - 40 * throw, 0, strain * 0.4)
	p.Neck = V(34 * up + 18 * throw, 0, 0)
	arms(p, V(170 * up + 84 * throw + strain, 0, 16 * up), 22 * up, V(170 * up + 84 * throw - strain, 0, -16 * up), 22 * up)
	p.RightWrist, p.LeftWrist = V(-54 * up - 40 * throw, 0, 0), V(-54 * up - 40 * throw, 0, 0)
	legs(p, -22 * up - 26 * throw, 24 * up + 14 * throw, 36 * up + 48 * throw, 46 * up + 56 * throw)
	return p
end

return MovePose
