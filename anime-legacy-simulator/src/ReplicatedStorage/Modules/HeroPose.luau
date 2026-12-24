--!strict
-- HeroPose (ModuleScript) — ReplicatedStorage > Modules > HeroPose
-- Poses de luta do jogador (R15), feitas à mão: a sequência de luta (GameConfig.Chain) e a carga do Vazio Roxo.
-- Só a conta, em graus de cada junta; quem aplica no avatar é o HeroMoves. Usa as mesmas juntas do BanditPose.

local BanditPose = require(script.Parent:WaitForChild("BanditPose"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local HeroPose = {}

type Pose = BanditPose.Pose
local V = Vector3.new
local sin, rad = math.sin, math.rad

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function bump(t: number, a: number, b: number, c: number, d: number): number
	return smooth((t - a) / (b - a)) * (1 - smooth((t - c) / (d - c)))
end

-- base de luta: pernas abertas e dobradas, uma na frente (`front` = "Left" ou "Right")
local function stance(p: Pose, front: string, bend: number, reach: number)
	local back = if front == "Left" then "Right" else "Left"
	for side, step in pairs({ [front] = reach, [back] = -reach }) do
		local out = if side == "Right" then 7 else -7
		p[side .. "Hip"] = V(bend + step, 0, out)
		p[side .. "Knee"] = V(-bend * 2, 0, 0)
		p[side .. "Ankle"] = V(bend - step * 0.75, 0, -out)
	end
	p.Move = V(0, -1.7 * (1 - math.cos(rad(bend + reach * 0.35))), 0)
end
local function guard(p: Pose, side: string, k: number) -- mão recolhida protegendo o queixo
	p[side .. "Shoulder"] = V(38 * k, 0, if side == "Right" then 12 else -12)
	p[side .. "Elbow"] = V(112 * k, 0, 0)
	p[side .. "Wrist"] = V(0, 0, 0)
end

-- soco reto: `wind` puxa o punho até a cintura, `hit` estica
local function straight(p: Pose, side: string, wind: number, hit: number, twist: number)
	local s = if side == "Right" then 1 else -1
	p.Waist = V(-12 - hit * 14, s * (-wind * twist + hit * twist * 1.15), 0)
	p.Neck = V(8 + hit * 8, s * (wind * twist - hit * twist) * 0.85, 0)
	p[side .. "Shoulder"] = V(-42 * wind + 120 * hit + 26 * (1 - wind) * (1 - hit), 0, s * (16 - 12 * hit))
	p[side .. "Elbow"] = V(100 * (1 - hit) + 3 * hit, 0, 0)
	p[side .. "Wrist"] = V(0, 0, 0)
end

HeroPose.ComboTime = 0.42
-- golpes simples: 1 direto, 2 cruzado, 3 gancho, 4 ascendente; u de 0 a 1
function HeroPose.combo(step: number, u: number): Pose
	local p: Pose = {}
	local wind, hit = bump(u, -0.1, 0.12, 0.14, 0.3), bump(u, 0.12, 0.32, 0.55, 1)
	if step == 1 then -- direto de esquerda
		stance(p, "Left", 20, 14 + hit * 14)
		guard(p, "Right", 1)
		straight(p, "Left", wind, hit, 30)
	elseif step == 2 then -- cruzado de direita, com o corpo todo
		stance(p, "Right", 22, 12 + hit * 22)
		guard(p, "Left", 1)
		straight(p, "Right", wind, hit, 52)
	elseif step == 3 then -- gancho de esquerda: o braço varre de lado
		stance(p, "Left", 26, 16)
		guard(p, "Right", 1)
		p.Waist = V(-14, wind * 48 - hit * 62, hit * 10)
		p.Neck = V(8, -wind * 38 + hit * 46, 0)
		p.LeftShoulder = V(100 * math.max(wind, hit), wind * 62 - hit * 48, -12)
		p.LeftElbow = V(64 - hit * 14, 0, 0)
		p.LeftWrist = V(0, 0, 0)
	else -- de baixo para cima, saindo do chão
		stance(p, "Right", 40 * wind + 14, 16 + hit * 8)
		guard(p, "Left", 1 - hit * 0.7)
		p.Move = (p.Move :: Vector3) + V(0, hit * 0.75, -hit * 0.3)
		p.Waist = V(-26 * wind + 14 * hit, -wind * 44 + hit * 40, -hit * 6)
		p.Neck = V(20 * wind - 22 * hit, wind * 32 - hit * 26, 0)
		p.RightShoulder = V(-34 * wind + 158 * hit, 0, 10)
		p.RightElbow = V(88 - hit * 44, 0, 0)
		p.RightWrist = V(0, 0, 0)
	end
	p.Root = p.Root or Vector3.zero
	return p
end

-- soco `n` da rajada (troca de mão a cada um); `power` = quanto o corpo gira
function HeroPose.barrage(n: number, u: number, power: number): Pose
	local p: Pose = {}
	local side, other = if n % 2 == 1 then "Right" else "Left", if n % 2 == 1 then "Left" else "Right"
	local hit = bump(u, 0, 0.35, 0.55, 1)
	stance(p, "Left", 28, 26)
	straight(p, side, 1 - hit, hit, 34 * power)
	p[other .. "Shoulder"] = V(-30, 0, if other == "Right" then 20 else -20)
	p[other .. "Elbow"] = V(106, 0, 0)
	p[other .. "Wrist"] = V(0, 0, 0)
	p.Root = V(0, 0, sin(n * 1.7) * 3)
	return p
end

-- final do Punho Relâmpago: agacha, salta e desce com o punho no chão. u: 0 a 1 até bater; de 1 a 2, a queda e a pose final
function HeroPose.meteor(u: number): Pose
	local p: Pose = {}
	local crouch, air, slam = bump(u, 0, 0.25, 0.28, 0.45), bump(u, 0.28, 0.6, 0.78, 0.98), bump(u, 0.8, 1, 1.45, 2)
	stance(p, "Left", 24 + crouch * 30 + slam * 34, 12 + slam * 26)
	p.Move = (p.Move :: Vector3) + V(0, air * 6.2, -air * 0.6)
	p.Root = V(-slam * 14, 0, 0)
	p.Waist = V(-crouch * 34 + air * 22 - slam * 44, -air * 46 + slam * 30, 0)
	p.Neck = V(16 + slam * 20, air * 30, 0)
	p.RightShoulder = V(-50 * crouch + 176 * air + 74 * slam, 0, 16)
	p.RightElbow = V(80 * crouch + 72 * air + 4 * slam, 0, 0)
	p.RightWrist = V(0, 0, 0)
	p.LeftShoulder = V(-40 * crouch + 60 * air - 34 * slam, 0, -20 - air * 44 - slam * 34)
	p.LeftElbow = V(40, 0, 0)
	p.LeftWrist = V(0, 0, 0)
	return p
end

-- pose do golpe `step` da sequência no segundo t, e quanto tempo ela dura
function HeroPose.golpe(move: GameConfig.Blow, step: number, t: number): Pose
	if move.Radius > 0 then
		return HeroPose.meteor(if t < move.Delay then t / move.Delay else 1 + (t - move.Delay) / 0.7)
	elseif move.Hits > 1 then
		return HeroPose.barrage(math.floor(t / move.Interval) + 1, t % move.Interval / move.Interval, 1.2)
	end
	return HeroPose.combo(math.min(step, 4), t / HeroPose.ComboTime)
end
function HeroPose.golpeTime(move: GameConfig.Blow): number
	return if move.Radius > 0 then move.Delay + 0.5 elseif move.Hits > 1 then move.Hits * move.Interval + 0.06 else HeroPose.ComboTime
end

-- Vazio Roxo. u: 0 a 1 é a carga (mão direita, mão esquerda, juntar); depois de 1, o disparo
function HeroPose.void(u: number): Pose
	local p: Pose = {}
	local right, left = smooth(u / 0.14), smooth((u - 0.22) / 0.14)
	local join, press, fire = smooth((u - 0.52) / 0.28), smooth((u - 0.86) / 0.12), bump(u, 1, 1.05, 1.5, 1.8)
	local shake = sin(u * 190) * (0.4 + join * 1.4) * (1 - fire)
	stance(p, "Left", 10 + join * 12 + press * 12, 10 + join * 8 + fire * 14)
	p.Root = V(0, 0, 0)
	p.Waist = V(4 * right - join * 8 - fire * 16, (left - right) * 10 * (1 - join) + shake * 0.5, 0)
	p.Neck = V(-4 + join * 8 + press * 8, (-right * (1 - left) * 24 + left * 24) * (1 - join), 0)
	for side, k in pairs({ Right = right, Left = left }) do
		local s = if side == "Right" then 1 else -1
		-- braços abertos com a palma para cima; na fusão as mãos se encontram na frente do peito
		p[side .. "Shoulder"] = V(k * 62 + join * 14 - press * 26 * (1 - fire) + fire * 14 + shake, s * join * 20, s * (k * 34 * (1 - join) + 6))
		p[side .. "Elbow"] = V(k * 26 + join * 14 + press * 40 * (1 - fire) - fire * 34, 0, 0)
		p[side .. "Wrist"] = V(-k * 30 * (1 - join) + join * 40, 0, 0)
	end
	return p
end

-- Sinal de mão da expansão de domínio (ver HandSign). t em segundos, `charge` = quando o domínio abre
function HeroPose.sign(kind: string, t: number, charge: number): Pose
	local p: Pose = {}
	local up = smooth(t / 0.32)
	local press = bump(t, charge - 0.22, charge, charge + 0.35, charge + 0.7) -- aperta o sinal na hora de abrir
	local shake = sin(t * 170) * 0.7 * smooth((t - 0.4) / (charge - 0.4)) * (1 - press)
	stance(p, "Left", 8 + press * 12, 8)
	p.Waist = V(-3 * up - press * 5, (if kind == "Selo" then 0 else 10) * up, 0)
	p.Neck = V((if kind == "Selo" then -8 else -5) * up, (if kind == "Selo" then 0 else -8) * up, 0)
	if kind == "Selo" then -- as duas mãos juntas na frente do peito
		p.RightShoulder, p.LeftShoulder = V(45 * up + shake, 33 * up, -34 * up), V(45 * up + shake, -29 * up, 38 * up)
		p.RightElbow, p.LeftElbow = V(57 * up, 0, 0), V(56 * up, 0, 0)
		p.RightWrist, p.LeftWrist = V(30, 85, 60) * up, V(31, -87, -59) * up
	else -- mão direita erguida ao lado do rosto, a esquerda solta
		p.RightShoulder, p.RightElbow, p.RightWrist = V(40 * up + shake + press * 5, 50 * up, 15 * up), V(95 * up, 0, 0), V(-13, 95, 41) * up
		p.LeftShoulder, p.LeftElbow, p.LeftWrist = V(-12 * up, 0, -14 * up), V(22 * up, 0, 0), V(0, 0, 0)
	end
	return p
end

-- Flutuando dentro do Colosso: peito aberto, braços abaixados e as pernas soltas. `up` = até onde o corpo sobe (na medida do HeroMoves)
function HeroPose.hover(t: number, up: Vector3): Pose
	local p: Pose = {}
	local k, sway = smooth(t / 0.5), sin(t * 1.9)
	p.Move = up * smooth(t / 0.9 + 0.35) + V(0, sway * 0.12 * k, 0)
	p.Root = V(0, 0, 0)
	p.Waist = V(4 * k, 0, 0)
	p.Neck = V(-4 * k + sway, 0, 0)
	for side, s in pairs({ Right = 1, Left = -1 }) do
		p[side .. "Shoulder"] = V(-16 * k + sway * 2, 0, s * (30 * k + sway * 2))
		p[side .. "Elbow"] = V(34 * k, 0, 0)
		p[side .. "Wrist"] = V(0, 0, 0)
		p[side .. "Hip"] = V((if s == 1 then 24 else 6) * k, 0, s * 5)
		p[side .. "Knee"] = V((if s == 1 then -44 else -18) * k, 0, 0)
		p[side .. "Ankle"] = V(-22 * k, 0, 0)
	end
	return p
end

return HeroPose
