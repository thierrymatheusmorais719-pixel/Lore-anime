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

-- QUEDA. u: 0 a 1 caindo (joelho recolhido e a outra perna esticada para baixo); de 1 a 2, o pouso agachado com a mão no chão
function HeroPose.dive(u: number): Pose
	local p: Pose = {}
	local fall, land = bump(u, -0.2, 0.25, 0.92, 1.02), bump(u, 0.96, 1.04, 1.45, 2)
	stance(p, "Left", 14 + land * 44, 12 + land * 16)
	p.RightHip = (p.RightHip :: Vector3):Lerp(V(34, 0, 4), fall)
	p.RightKnee = (p.RightKnee :: Vector3):Lerp(V(-2, 0, 0), fall)
	p.RightAnkle = (p.RightAnkle :: Vector3):Lerp(V(-34, 0, 0), fall)
	p.LeftHip = (p.LeftHip :: Vector3):Lerp(V(96, 0, -8), fall)
	p.LeftKnee = (p.LeftKnee :: Vector3):Lerp(V(-128, 0, 0), fall)
	p.Root = V(14 * fall - 18 * land, 0, 0)
	p.Waist = V(-16 * fall - 34 * land, 24 * fall - 18 * land, 0)
	p.Neck = V(12 * fall + 34 * land, -18 * fall, 0)
	p.RightShoulder = V(-58 * fall + 64 * land, 0, 34 * fall + 12 * land)
	p.RightElbow = V(26 * fall + 8 * land, 0, 0)
	p.RightWrist = V(0, 0, 0)
	p.LeftShoulder = V(70 * fall - 60 * land, 0, -48 * fall - 40 * land)
	p.LeftElbow = V(44 * fall + 18 * land, 0, 0)
	p.LeftWrist = V(0, 0, 0)
	return p
end

-- FINALIZAÇÃO. u: 0 a 1 recolhe o corpo inteiro e solta a palma; de 1 em diante segura a pose, de costas para o que caiu
function HeroPose.finish(u: number): Pose
	local p: Pose = {}
	local wind, hit, turn = bump(u, 0, 0.55, 0.72, 0.98), bump(u, 0.78, 1, 1.5, 1.85), smooth((u - 1.35) / 0.4) * (1 - smooth((u - 2.1) / 0.25))
	stance(p, "Right", 18 + wind * 26 + hit * 16, 14 + hit * 26 - wind * 6)
	p.Root = V(0, wind * -28 + hit * 12, 0)
	p.Waist = V(-10 - wind * 12 - hit * 8, -wind * 46 + hit * 30, 0)
	p.Neck = V(8 - turn * 6, wind * 58 - hit * 36 + turn * 30, 0)
	p.RightShoulder = V(-52 * wind + 108 * hit + 10 * turn, -40 * hit, 16 - 14 * hit) -- o tronco gira e o braço continua reto para o alvo
	p.RightElbow = V(104 * wind + 3 * hit, 0, 0)
	p.RightWrist = V(62 * hit, 0, 0) -- palma aberta
	p.LeftShoulder = V(72 * wind - 36 * hit, 0, -10 - 34 * hit)
	p.LeftElbow = V(30 * wind + 52 * hit, 0, 0)
	p.LeftWrist = V(0, 0, 0)
	return p
end

-- VITÓRIA (t em segundos): abaixa o corpo, ergue o punho e termina de pé, com o punho no peito
HeroPose.VictoryTime = 2.6
function HeroPose.victory(t: number): Pose
	local p: Pose = {}
	local dip, up, calm = bump(t, 0, 0.22, 0.26, 0.46), bump(t, 0.26, 0.5, 1.35, 1.75), smooth((t - 1.4) / 0.4)
	local breath = sin(t * 170) * 1.6
	stance(p, "Left", 10 + dip * 26 - calm * 4, 9 - calm * 3)
	p.Root = V(0, 0, 0)
	p.Waist = V(-22 * dip + 12 * up + 2 * calm + breath * 0.4, -14 * dip + 10 * up, 0)
	p.Neck = V(-16 * dip + 20 * up - 2 * calm, 0, 0)
	p.RightShoulder = V(20 * dip + 172 * up + 42 * calm, 0, 10 - 6 * up - 22 * calm)
	p.RightElbow = V(96 * dip + 14 * up + 104 * calm, 0, 0)
	p.RightWrist = V(0, 0, 0)
	p.LeftShoulder = V(-18 * up + 4 * calm, 0, -12 - 12 * up + breath * 0.5)
	p.LeftElbow = V(30 * dip + 46 * up + 10 * calm, 0, 0)
	p.LeftWrist = V(0, 0, 0)
	return p
end

-- DERROTA: o corpo inteiro amolece (quem derruba é a física)
function HeroPose.defeat(t: number): Pose
	local p: Pose = {}
	local k = smooth(t / 0.45)
	p.Root = V(0, 0, 0)
	p.Waist = V(-26 * k, 10 * k, 6 * k)
	p.Neck = V(-34 * k, 22 * k, 0)
	p.RightShoulder, p.LeftShoulder = V(28 * k, 0, 34 * k), V(-22 * k, 0, -46 * k)
	p.RightElbow, p.LeftElbow = V(38 * k, 0, 0), V(24 * k, 0, 0)
	p.RightWrist, p.LeftWrist = V(-20 * k, 0, 0), V(-12 * k, 0, 0)
	p.RightHip, p.LeftHip = V(38 * k, 0, 8 * k), V(12 * k, 0, -8 * k)
	p.RightKnee, p.LeftKnee = V(-66 * k, 0, 0), V(-28 * k, 0, 0)
	p.RightAnkle, p.LeftAnkle = V(-18 * k, 0, 0), V(-14 * k, 0, 0)
	return p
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

-- chama a tempestade: a mão direita sobe devagar e fica no alto, tremendo; na hora da batida o braço desce e o corpo vai junto
function HeroPose.storm(t: number, charge: number, hit: number): Pose
	local p: Pose = {}
	local up = smooth(t / (charge * 0.7))
	local pull = smooth((t - hit + 0.3) / 0.22) -- arma um pouco mais para trás antes de descer
	local down = smooth((t - hit + 0.08) / 0.1)
	local gone = smooth((t - hit - 0.3) / 0.4)
	local shake = sin(t * 150) * (0.5 + 1.2 * smooth((t - charge) / (hit - charge))) * up * (1 - down)
	stance(p, "Left", 12 + 6 * up + 22 * down, 12 + 10 * down)
	p.Waist = V(8 * up + 8 * pull * (1 - down) - 44 * down * (1 - gone), -10 * up * (1 - down) + 24 * down * (1 - gone), 0)
	p.Neck = V((24 * up) * (1 - down) + 12 * down, 6 * up * (1 - down), 0)
	p.RightShoulder = V((172 * up + 14 * pull) * (1 - down) + 58 * down * (1 - gone) + shake, 0, 10 * up)
	p.RightElbow = V(8 * up * (1 - down), 0, 0)
	p.RightWrist = V(-28 * up * (1 - down), 0, 0)
	p.LeftShoulder = V(-26 * up + 8 * down, 0, -30 * up * (1 - gone))
	p.LeftElbow = V(44 * up, 0, 0)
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

-- Sequência de sinais: as mãos batem na frente do peito a cada troca (`steps` = { segundo, sinal }) e o corpo acompanha
function HeroPose.seals(t: number, steps: { { any } }, total: number): Pose
	local n, since = 0, 9
	for i, step in ipairs(steps) do
		if t >= step[1] then
			n, since = i, t - step[1]
		end
	end
	local p = HeroPose.sign("Selo", math.min(t, 0.32), 9)
	local up = smooth(t / 0.24)
	local slap = math.exp(-since * 17) * (if n == 0 then 0 else 1) -- bate e assenta
	local side = if n % 2 == 0 then 1 else -1
	local lift = ({ 0, 9, -6, 13, -9, 6, 11, 4 })[(n - 1) % 8 + 1] * up * (1 - slap)
	local hold = if n == #steps then smooth((t - steps[n][1]) / 0.3) else 0 -- no último a energia aperta e os braços tremem
	local shake = math.sin(t * 190) * 1.1 * hold
	stance(p, "Left", 12 + hold * 10, 10 + hold * 6)
	p.Waist = V(-6 * up - 5 * slap - 6 * hold, side * 7 * slap, 0)
	p.Neck = V(-9 * up + 6 * hold, -side * 4 * slap, side * 3 * slap)
	for _, s in ipairs({ "Right", "Left" }) do
		p[s .. "Shoulder"] += V(lift - 11 * slap + shake, 0, 0)
		p[s .. "Elbow"] += V(9 * slap - lift * 0.4, 0, 0)
		p[s .. "Wrist"] += V(0, 0, 0)
	end
	return p
end

-- sinais da Bola de Fogo do Sasuke: quatro, seguidos do sopro. Devolve a lista e o segundo em que o último fecha
local FOUR = { "Cobra", "Carneiro", "Cavalo", "Selo" }
function HeroPose.fireSeals(charge: number): ({ { any } }, number)
	local close = charge * 0.72
	local steps = {}
	for i, name in ipairs(FOUR) do
		steps[i] = { close * (0.1 + (i - 1) * 0.24), name }
	end
	return steps, close
end
-- ARTES DA GUERRA ÍNDIGO (GameConfig.Techniques). `t` em segundos, `charge` = quando o golpe sai, `last` = quando a arte termina
local function arms(p: Pose, shoulder: Vector3, elbow: number, wrist: Vector3?, left: Vector3?, leftElbow: number?)
	p.RightShoulder, p.RightElbow, p.RightWrist = shoulder, V(elbow, 0, 0), wrist or V(0, 0, 0)
	local w = wrist or V(0, 0, 0)
	p.LeftShoulder, p.LeftElbow, p.LeftWrist = left or V(shoulder.X, -shoulder.Y, -shoulder.Z), V(leftElbow or elbow, 0, 0), V(w.X, -w.Y, -w.Z)
end
-- Katon: sinais de mão, puxa o ar com a mão em concha na boca e sopra o fogo com o corpo para a frente.
-- `signs` = quando os sinais acabam, `charge` = quando o fogo sai, `last` = quando o sopro termina
function HeroPose.katon(t: number, steps: { { any } }, signs: number, charge: number, last: number): Pose
	if t < signs then
		return HeroPose.seals(t, steps, signs)
	end
	local p: Pose = {}
	local inhale, out = smooth((t - signs) / math.max(0.1, charge - signs - 0.08)), smooth((t - charge + 0.08) / 0.12)
	local hold = inhale * (1 - out)
	local gone = smooth((t - last) / 0.3)
	local blow = out * (1 - gone)
	local shake = sin(t * 120) * 0.9 * blow
	stance(p, "Left", 14 + hold * 8 + blow * 16, 12 + blow * 12)
	p.Waist = V(20 * hold - 20 * blow + shake * 0.4, -6 * blow, 0)
	p.Neck = V(16 * hold + 8 * blow, 6 * blow, 0)
	-- a direita em concha na frente da boca; a esquerda segura o último sinal no peito e desce para o quadril
	arms(p, V(56 * inhale * (1 - gone) + shake, 30 * (1 - gone), -30 * (1 - gone)), 112 * inhale * (1 - gone), V(8, 70, 20) * (1 - gone),
		V(45 * (1 - blow) * (1 - gone) - 24 * blow, -29 * (1 - blow) * (1 - gone), 38 * (1 - blow) * (1 - gone) - 14 * blow), 56 * (1 - gone) + 20 * blow)
	return p
end
HeroPose.Artes = {
	Estrela = function(t: number, charge: number, last: number): Pose -- ergue a mão aberta ao céu e arranca o meteoro de lá
		local p: Pose = {}
		local up, pull = smooth(t / 0.4), smooth((t - charge) / math.max(0.2, last - charge)) ^ 3
		local shake = sin(t * 150) * 1.2 * up * (1 - pull)
		stance(p, "Left", 10 + up * 6 + pull * 26, 10 + pull * 18)
		p.Waist = V(12 * up - 44 * pull, -14 * up + 34 * pull, 0)
		p.Neck = V(20 * up - 6 * pull, 8 * up - 16 * pull, 0)
		arms(p, V(178 * up - 108 * pull + shake, 0, 8 - 14 * pull), 14 * up, V(-30 * up + 60 * pull, 0, 0), V(-24 * up, 0, -26 * up), 40 * up)
		return p
	end,
	Queda = function(t: number, charge: number, last: number): Pose -- depois do sinal: os dois braços sobem e descem em cada impacto
		if t < charge then
			return HeroPose.sign("Selo", t, charge)
		end
		local p: Pose = {}
		local up = smooth((t - charge) / 0.35)
		local first, second = bump(t, last - 1.72, last - 1.5, last - 1.35, last - 0.8), smooth((t - last + 0.22) / 0.22)
		local drop = math.max(first * 0.6, second)
		stance(p, "Left", 10 + drop * 30, 10 + drop * 14)
		p.Waist = V(16 * up - 50 * drop, 0, 0)
		p.Neck = V(24 * up - 12 * drop, 0, 0)
		arms(p, V(172 * up - 96 * drop + sin(t * 130) * up, 0, 26 * up - 14 * drop), 18 * up, V(-34 * up + 60 * drop, 0, 0))
		return p
	end,
	Espelho = function(t: number, _charge: number, last: number): Pose -- antebraços cruzados na frente; no fim, abre com força
		local p: Pose = {}
		local up, out = smooth(t / 0.12), smooth((t - last) / 0.1)
		local hold = up * (1 - out)
		stance(p, "Left", 26 * hold + 18 * out, 14)
		p.Waist = V(-14 * hold + 10 * out, 0, 0)
		p.Neck = V(12 * hold - 6 * out, 0, 0)
		arms(p, V(74 * hold + 60 * out, 30 * hold, -22 * hold + 66 * out), 98 * hold + 14 * out)
		return p
	end,
	Sombras = function(t: number, charge: number): Pose -- depois do sinal, estende o braço dando a ordem de ataque
		if t < charge then
			return HeroPose.sign("Selo", t, charge)
		end
		local p: Pose = {}
		local k = bump(t, charge, charge + 0.18, charge + 0.7, charge + 1)
		stance(p, "Right", 14, 14)
		p.Waist, p.Neck = V(-8 * k, 26 * k, 0), V(4 * k, -24 * k, 0)
		arms(p, V(90 * k, 0, 10 * k), 4, V(-10 * k, 0, 0), V(-20 * k, 0, -16 * k), 60 * k)
		return p
	end,
	Olhar = function(t: number, charge: number): Pose -- passa a mão na frente do rosto e revela o olhar
		local p: Pose = {}
		local up, wipe = smooth(t / 0.25), smooth((t - 0.3) / (charge - 0.3))
		stance(p, "Left", 8, 8)
		p.Waist = V(-6 * up, 12 * up - 16 * wipe, 0)
		p.Neck = V(8 * up - 10 * wipe, -8 * up + 12 * wipe, 0)
		arms(p, V(92 * up - 22 * wipe, 40 * up - 70 * wipe, 10 * up + 30 * wipe), 118 * up - 40 * wipe, V(0, 60 * up, 0), V(-14 * up, 0, -12 * up), 20 * up)
		return p
	end,
	QuedaEclipse = function(t: number, charge: number, last: number): Pose -- abre a mão para o alvo, fecha e puxa, ergue o punho e desce com o corpo inteiro. `last` = a batida
		local p: Pose = {}
		local reach, pull = smooth(t / (charge * 0.7)), smooth((t - charge) / 0.22)
		local lift, slam = smooth((t - charge - 0.34) / 0.34), smooth((t - last + 0.16) / 0.14)
		local off = 1 - smooth((t - last - 0.45) / 0.35)
		local shake = sin(t * 60) * 1.6 * lift * (1 - slam)
		local aim, back, high = reach * (1 - pull), pull * (1 - lift), lift * (1 - slam)
		stance(p, "Left", (14 * reach + 6 * pull - 8 * lift + 34 * slam) * off, (14 + 6 * slam) * reach * off)
		p.Waist = V((-6 * aim + 10 * back + 16 * high - 52 * slam) * off, (22 * aim - 34 * back + 6 * high) * off, 0)
		p.Neck = V((4 * aim - 4 * back + 20 * high - 4 * slam) * off, (-20 * aim + 30 * back - 6 * high) * off, 0)
		arms(p, V((94 * aim + 34 * back + 176 * high + 58 * slam) * off + shake, (6 * aim - 20 * back) * off, (4 * aim + 26 * back + 8 * high) * off), (2 * aim + 104 * back + 14 * high + 8 * slam) * off,
			V((26 * aim - 30 * back + 30 * high) * off, 0, 0), V((-22 * reach - 26 * slam) * off, 0, (-20 * reach - 22 * slam) * off), (52 * reach - 20 * slam) * off)
		return p
	end,
	Dreno = function(t: number, charge: number, last: number): Pose -- uma palma puxa, a outra recolhe no peito
		local p: Pose = {}
		local up, off = smooth(t / charge), smooth((t - last + 0.3) / 0.3)
		local pulse = sin(t * 9) * 4 * up
		local k = up * (1 - off)
		stance(p, "Left", 22 * k, 16 * k)
		p.Waist = V(-10 * k + pulse * 0.4, 26 * k, 0)
		p.Neck = V(4 * k, -22 * k, 0)
		arms(p, V(-10 * k + pulse, 0, 28 * k), 108 * k, V(0, 0, 0), V(92 * k - pulse, 8 * k, 0), 10 * k)
		p.LeftWrist = V(-58 * k, 0, 0)
		return p
	end,
} :: { [string]: (t: number, charge: number, last: number) -> Pose }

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
