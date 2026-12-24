--!strict
-- LobbyPose (ModuleScript) — ReplicatedStorage > Modules > LobbyPose
-- As poses do personagem na tela inicial (R15), feitas à mão: cada herói tem o seu jeito de esperar, respira, troca o peso de perna,
-- olha em volta e de tempos em tempos faz um gesto. Só a conta, em graus de cada junta; quem aplica no avatar é o HeroMoves.

local BanditPose = require(script.Parent:WaitForChild("BanditPose"))
local LobbyPose = {}
type Pose = BanditPose.Pose
local V = Vector3.new
local sin, cos, rad = math.sin, math.cos, math.rad

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function bump(t: number, a: number, b: number, c: number, d: number): number
	return smooth((t - a) / (b - a)) * (1 - smooth((t - c) / (d - c)))
end

-- uma perna com o pé chapado: `bend` dobra o joelho, `step` leva a coxa para a frente, `out` abre
local function leg(p: Pose, side: string, bend: number, step: number, out: number)
	local s = if side == "Right" then 1 else -1
	p[side .. "Hip"] = V(bend + step, 0, out * s)
	p[side .. "Knee"] = V(-bend * 2, 0, 0)
	p[side .. "Ankle"] = V(bend - step, 0, -out * s)
end
local function drop(bend: number): number
	return -1.7 * (1 - cos(rad(bend)))
end

LobbyPose.Gesture = 9 -- segundos entre um gesto e outro
-- `look`: para onde o mouse chama o olhar (-1 a 1 nos dois eixos)
function LobbyPose.idle(t: number, hero: number, look: Vector2): Pose
	local p: Pose = {}
	local breath, sway = sin(t * 1.7), sin(t * 0.62)
	local wander = sin(t * 0.31) * 11 + sin(t * 0.77 + 1.3) * 5
	local since = t % LobbyPose.Gesture
	local act = if t < LobbyPose.Gesture then 0 else bump(since, 0.2, 0.9, 2.2, 3)
	-- o peso passa de uma perna para a outra: o quadril vai, os ombros compensam
	leg(p, "Right", 5 + sway * 2.4, -2, 6)
	leg(p, "Left", 9 - sway * 3.4, 6, 8)
	p.Move = V(sway * 0.07, drop(9) + breath * 0.014, 0)
	p.Root = V(0, -8 + sway * 2, sway * 1.8)
	p.Waist = V(-3 + breath * 1.5, 5 + sway * 2.4, -sway * 2.8)
	p.Neck = V(2 - breath * 0.9 + look.Y * 11, wander * (1 - act) - look.X * 24, sway * 2.2)

	if hero == 1 then -- KAORI: mão na cintura; no gesto, ergue o punho e o encara
		p.LeftShoulder = V(-40 + breath * 1.6, -61, -13) -- a mão pousa no osso do quadril, cotovelo para fora
		p.LeftElbow = V(97, 0, 0)
		p.LeftWrist = V(-18, 0, 0)
		p.RightShoulder = V(5 + breath * 2 + act * 52, act * 26, 10 - act * 6)
		p.RightElbow = V(18 + breath * 2 + act * 84, 0, 0)
		p.RightWrist = V(-6 + act * 10 * sin(t * 9) * 0.3, 0, 0)
		p.Neck += V(-9 * act, 10 * act, 0)
	elseif hero == 2 then -- NILO: braços cruzados, quase imóvel; no gesto, olha para o portal por cima do ombro
		p.RightShoulder = V(9 + breath * 1.8, 88, 37)
		p.RightElbow = V(96 + breath * 1.5, 0, 0)
		p.RightWrist = V(0, 0, 8)
		p.LeftShoulder = V(8 + breath * 1.8, -86, -24)
		p.LeftElbow = V(82 + breath * 1.5, 0, 0)
		p.LeftWrist = V(0, 0, -8)
		p.Waist += V(0, 22 * act, 0)
		p.Neck += V(5 * act, 52 * act, 0)
	else -- YUNA: pronta para lutar, energia girando na palma; no gesto, joga a faísca para o alto
		local hum = sin(t * 3.1) * 3
		leg(p, "Right", 15 + sway * 2, -14, 10)
		leg(p, "Left", 17 - sway * 2, 13, 9)
		p.Move = V(sway * 0.05, drop(20) + breath * 0.014, 0)
		p.Root = V(0, -20, sway * 1.4)
		p.RightShoulder = V(46 + breath * 2 + act * 78, 14, 14 + act * 8)
		p.RightElbow = V(72 + hum - act * 46, 0, 0)
		p.RightWrist = V(-34 + act * 20, 0, 0)
		p.LeftShoulder = V(-24 + breath * 2, 0, -20)
		p.LeftElbow = V(46, 0, 0)
		p.LeftWrist = V(0, 0, 0)
		p.Neck += V(16 * act, 12, 0)
	end
	return p
end

LobbyPose.CheerTime = 1.5
-- comemoração curta ao escolher um herói: agacha, estica o corpo com o braço no alto e volta
function LobbyPose.cheer(t: number, hero: number, look: Vector2): Pose
	local p = LobbyPose.idle(0, hero, look)
	local dip, up = bump(t, 0, 0.18, 0.2, 0.42), bump(t, 0.24, 0.5, 0.95, 1.45)
	local q: Pose = {}
	leg(q, "Right", 6 + 26 * dip, -8, 9)
	leg(q, "Left", 6 + 26 * dip, 8, 9)
	q.Move = V(0, drop(7 + 26 * dip), 0)
	q.Root = V(0, -14 * up, 0)
	q.Waist = V(-20 * dip + 7 * up, 26 * dip - 18 * up, 0)
	q.Neck = V(8 * dip + 14 * up, 10 * up, 0)
	q.RightShoulder = V(-30 * dip + 168 * up, 0, 12 + 6 * up)
	q.RightElbow = V(80 * dip + 10 * up + 10, 0, 0)
	q.RightWrist = V(0, 0, 0)
	q.LeftShoulder = V(24 * dip - 26 * up, 0, -14 - 14 * up)
	q.LeftElbow = V(70 * dip + 62 * up + 10, 0, 0)
	q.LeftWrist = V(0, 0, 0)
	BanditPose.blend(p, q, math.max(smooth(t / 0.16) * (1 - smooth((t - 1.05) / 0.4)), 0))
	return p
end

-- corrida até o portal e, a partir de `jump`, o salto com o corpo esticado
function LobbyPose.rush(t: number, jump: number): Pose
	local p = BanditPose.run(t, t * 15)
	for _, side in ipairs({ "Right", "Left" }) do -- os dois braços para trás, como quem corta o vento
		local s = if side == "Right" then 1 else -1
		p[side .. "Shoulder"] = V(-58, 0, 20 * s)
		p[side .. "Elbow"] = V(12, 0, 0)
		p[side .. "Wrist"] = V(0, 0, 0)
	end
	local air: Pose = { Move = Vector3.zero, Root = V(-24, 0, 0), Waist = V(-10, 0, 0), Neck = V(26, 0, 0), RightShoulder = V(158, 0, 10), RightElbow = V(8, 0, 0), LeftShoulder = V(-40, 0, -24), LeftElbow = V(20, 0, 0),
		RightHip = V(48, 0, 4), RightKnee = V(-84, 0, 0), RightAnkle = V(-20, 0, 0), LeftHip = V(-24, 0, -4), LeftKnee = V(-16, 0, 0), LeftAnkle = V(-24, 0, 0) }
	BanditPose.blend(p, air, smooth((t - jump) / 0.18))
	return p
end

return LobbyPose
