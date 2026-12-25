--!strict
-- LegiaoPoses (ModuleScript) — ReplicatedStorage > Modules > LegiaoPoses
-- Animações da Legião do Crepúsculo e do Regente, feitas à mão para este jogo. Só a conta, em graus de cada junta.
-- Guerreiros (LegiaoCorpo): Torso, Head, RUpper, RFore, LUpper, LFore, RThigh..., Weapon, Shield; "Move" = deslocamento do corpo.
--   Braço: X sobe para a frente (90 = esticado à frente, 170 = acima da cabeça), Y vira para a esquerda, Z abre para o lado.
--   Arma: a soma dos X do tronco, braço, antebraço e arma diz para onde ela aponta: 0 = para a frente, 90 = para cima.
-- Cada golpe tem preparo (devagar), corte (Cut: acelera até bater), passagem (freando) e volta à guarda.
-- Regente (HeroMoves): nomes das juntas do R15.

local LegiaoConfig = require(script.Parent:WaitForChild("LegiaoConfig"))
local LegiaoPoses = {}
local V = Vector3.new
local sin, cos, rad, clamp = math.sin, math.cos, math.rad, math.clamp

export type Pose = { [string]: Vector3 }
export type Key = { At: number, Pose: Pose, Cut: boolean? }

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- pernas firmes: `bend` dobra os joelhos, `step` põe o pé esquerdo à frente (negativo = direito); junta com o resto da pose
local function S(bend: number, step: number, pose: Pose, forward: number?): Pose
	pose.LThigh, pose.RThigh = V(bend + step, 0, -6), V(bend - step, 0, 6)
	pose.LShin, pose.RShin = V(-bend * 2, 0, 0), V(-bend * 2, 0, 0)
	pose.LFoot, pose.RFoot = V(bend - step * 0.8, 0, 6), V(bend + step * 0.8, 0, -6)
	pose.Move = V(0, -2.7 * (1 - cos(rad(bend + math.abs(step) * 0.55))), -(forward or 0))
	return pose
end

-- GUARDA de cada um
LegiaoPoses.Rest = {
	Sentinela = S(26, 20, { Torso = V(-20, 26, 0), Head = V(14, -24, 0), RUpper = V(-26, 0, 40), RFore = V(30, 0, 0), Weapon = V(-20, 34, 0), LUpper = V(44, 0, -20), LFore = V(78, 0, 0) }),
	Punho = S(30, 12, { Torso = V(-28, 10, 0), Head = V(24, -8, 0), RUpper = V(26, 0, 42), RFore = V(46, 0, 0), LUpper = V(36, 0, -42), LFore = V(46, 0, 0) }),
	Baluarte = S(14, 14, { Torso = V(-6, 16, 0), Head = V(4, -14, 0), RUpper = V(12, 0, 18), RFore = V(76, 0, 0), Weapon = V(2, 0, 0), LUpper = V(34, 0, -34), LFore = V(50, 20, 0), Shield = V(-84, -14, 0) }),
	Augure = S(4, 4, { Torso = V(-4, 0, 0), Head = V(2, 0, 0), RUpper = V(24, 0, 34), RFore = V(58, 0, 0), Weapon = V(8, 0, 14), LUpper = V(8, 0, -48), LFore = V(34, 0, -14) }),
	Vesper = S(10, 10, { Torso = V(-3, 16, 0), Head = V(0, -14, 0), RUpper = V(40, 0, 20), RFore = V(100, 0, 0), Weapon = V(-6, 0, 0), LUpper = V(4, 0, -20), LFore = V(30, 0, 0), Cape = V(0, 0, 0) }),
} :: { [string]: Pose }

-- GOLPES: na ordem de LegiaoConfig.Units[tipo].Moves; o fim de cada Cut é a hora do acerto (Hits)
LegiaoPoses.Moves = {
	Sentinela = {
		{ { At = 0.22, Pose = S(26, 4, { Torso = V(-4, -46, 0), Head = V(4, 40, 0), RUpper = V(92, -58, 20), RFore = V(82, 0, 0), Weapon = V(-40, -20, 0), LUpper = V(60, 0, -10), LFore = V(50, 0, 0) }, -0.3) },
			{ At = 0.36, Cut = true, Pose = S(30, 26, { Torso = V(-20, 40, -6), Head = V(12, -30, 0), RUpper = V(84, 34, 0), RFore = V(8, 0, 0), Weapon = V(-70, 30, 0), LUpper = V(-34, 0, -40), LFore = V(30, 0, 0) }, 1) },
			{ At = 0.52, Pose = S(32, 28, { Torso = V(-24, 62, -8), Head = V(14, -46, 0), RUpper = V(58, 70, -8), RFore = V(20, 0, 0), Weapon = V(-50, 40, 0), LUpper = V(-40, 0, -46), LFore = V(36, 0, 0) }, 1.1) } },
		{ { At = 0.2, Pose = S(34, 10, { Torso = V(-22, 70, 0), Head = V(14, -44, 0), RUpper = V(70, 60, 0), RFore = V(60, 0, 0), Weapon = V(-60, 20, 0), LUpper = V(40, 0, -30), LFore = V(70, 0, 0), Spin = V(0, 40, 0) }) },
			{ At = 0.34, Cut = true, Pose = S(26, 20, { Torso = V(-12, -30, 0), Head = V(8, 10, 0), RUpper = V(86, -50, 14), RFore = V(6, 0, 0), Weapon = V(-80, -20, 0), LUpper = V(20, 0, -80), LFore = V(20, 0, 0), Spin = V(0, -150, 0) }) },
			{ At = 0.58, Cut = true, Pose = S(36, 26, { Torso = V(-20, -40, 0), Head = V(10, 20, 0), RUpper = V(80, -60, 16), RFore = V(8, 0, 0), Weapon = V(-70, -20, 0), LUpper = V(10, 0, -84), LFore = V(24, 0, 0), Spin = V(0, -360, 0) }) },
			{ At = 0.74, Pose = S(34, 24, { Torso = V(-22, -50, 0), Head = V(12, 30, 0), RUpper = V(60, -70, 22), RFore = V(20, 0, 0), Weapon = V(-60, -20, 0), LUpper = V(10, 0, -60), LFore = V(40, 0, 0), Spin = V(0, -360, 0) }) } },
		{ { At = 0.24, Pose = S(44, -6, { Torso = V(-26, -40, 0), Head = V(18, 34, 0), RUpper = V(-40, -10, 22), RFore = V(104, 0, 0), Weapon = V(-40, 0, 0), LUpper = V(76, 0, -6), LFore = V(16, 0, 0) }, -0.5) },
			{ At = 0.42, Cut = true, Pose = S(24, 48, { Torso = V(-34, 34, 0), Head = V(26, -26, 0), RUpper = V(112, 4, 0), RFore = V(4, 0, 0), Weapon = V(-84, 0, 0), LUpper = V(-50, 0, -34), LFore = V(16, 0, 0) }, 0.9) },
			{ At = 0.62, Pose = S(28, 46, { Torso = V(-36, 36, 0), Head = V(28, -28, 0), RUpper = V(108, 4, 0), RFore = V(10, 0, 0), Weapon = V(-80, 0, 0), LUpper = V(-46, 0, -36), LFore = V(22, 0, 0) }, 1) } },
	},
	Punho = {
		{ { At = 0.18, Pose = S(32, 8, { Torso = V(-8, -46, 0), Head = V(6, 40, 0), RUpper = V(28, -50, 48), RFore = V(96, 0, 0), LUpper = V(70, 0, -10), LFore = V(80, 0, 0) }, -0.3) },
			{ At = 0.32, Cut = true, Pose = S(30, 30, { Torso = V(-22, 52, 0), Head = V(14, -44, 0), RUpper = V(94, 40, 10), RFore = V(34, 0, 0), LUpper = V(20, 0, -40), LFore = V(100, 0, 0) }, 1.2) },
			{ At = 0.5, Pose = S(32, 30, { Torso = V(-26, 70, -6), Head = V(16, -54, 0), RUpper = V(84, 66, 0), RFore = V(48, 0, 0), LUpper = V(12, 0, -44), LFore = V(100, 0, 0) }, 1.2) } },
		{ { At = 0.2, Pose = S(48, -6, { Torso = V(-34, 44, 12), Head = V(24, -36, 0), LUpper = V(-30, 0, -26), LFore = V(70, 0, 0), RUpper = V(60, 0, 14), RFore = V(90, 0, 0) }) },
			{ At = 0.34, Cut = true, Pose = S(6, -16, { Torso = V(16, -40, 0), Head = V(-14, 28, 0), LUpper = V(136, -14, -4), LFore = V(60, 0, 0), RUpper = V(10, 0, 34), RFore = V(100, 0, 0) }, 0.9) },
			{ At = 0.52, Pose = S(4, -14, { Torso = V(20, -46, 0), Head = V(-18, 34, 0), LUpper = V(164, -10, -4), LFore = V(44, 0, 0), RUpper = V(6, 0, 36), RFore = V(96, 0, 0) }, 0.8) } },
		{ { At = 0.4, Pose = S(8, 6, { Torso = V(22, 0, 0), Head = V(-18, 0, 0), RUpper = V(182, 0, 14), RFore = V(54, 0, 0), LUpper = V(182, 0, -14), LFore = V(54, 0, 0), Up = V(0, 1.6, 0) }) },
			{ At = 0.6, Cut = true, Pose = S(56, 16, { Torso = V(-58, 0, 0), Head = V(40, 0, 0), RUpper = V(76, 0, 12), RFore = V(10, 0, 0), LUpper = V(76, 0, -12), LFore = V(10, 0, 0), Up = V(0, 0, 0) }, 0.6) },
			{ At = 0.9, Pose = S(58, 16, { Torso = V(-62, 0, 0), Head = V(46, 0, 0), RUpper = V(70, 0, 14), RFore = V(16, 0, 0), LUpper = V(70, 0, -14), LFore = V(16, 0, 0), Up = V(0, 0, 0) }, 0.6) } },
	},
	Baluarte = {
		{ { At = 0.26, Pose = S(28, -8, { Torso = V(-6, -50, 0), Head = V(6, 44, 0), RUpper = V(-34, -10, 26), RFore = V(108, 0, 0), Weapon = V(-68, 0, 0), LUpper = V(62, 20, 0), LFore = V(50, 20, 0), Shield = V(-100, -10, 0) }, -0.4) },
			{ At = 0.42, Cut = true, Pose = S(28, 36, { Torso = V(-20, 32, 0), Head = V(14, -26, 0), RUpper = V(102, 0, 4), RFore = V(6, 0, 0), Weapon = V(-88, 0, 0), LUpper = V(10, 0, -30), LFore = V(70, 30, 0), Shield = V(-70, -10, 0) }, 1.3) },
			{ At = 0.58, Pose = S(30, 34, { Torso = V(-20, 30, 0), Head = V(14, -24, 0), RUpper = V(96, 0, 6), RFore = V(18, 0, 0), Weapon = V(-92, 0, 0), LUpper = V(14, 0, -28), LFore = V(70, 30, 0), Shield = V(-72, -10, 0) }, 1.2) } },
		{ { At = 0.2, Pose = S(36, -4, { Torso = V(-16, 48, 0), Head = V(10, -40, 0), LUpper = V(20, 40, 0), LFore = V(104, 0, 0), Shield = V(-104, 0, 0), RUpper = V(10, 0, 30), RFore = V(70, 0, 0), Weapon = V(6, 0, 0) }, -0.4) },
			{ At = 0.36, Cut = true, Pose = S(22, -32, { Torso = V(-24, -44, 0), Head = V(16, 38, 0), LUpper = V(88, -10, -6), LFore = V(20, 0, 0), Shield = V(-82, 6, 0), RUpper = V(-20, 0, 36), RFore = V(60, 0, 0), Weapon = V(20, 0, 0) }, 1.5) },
			{ At = 0.54, Pose = S(24, -30, { Torso = V(-24, -50, 0), Head = V(16, 42, 0), LUpper = V(84, -16, -8), LFore = V(28, 0, 0), Shield = V(-84, 8, 0), RUpper = V(-16, 0, 36), RFore = V(64, 0, 0), Weapon = V(16, 0, 0) }, 1.4) } },
		{ { At = 0.22, Pose = S(46, 10, { Torso = V(-30, 10, 0), Head = V(24, -8, 0), LUpper = V(74, 20, 0), LFore = V(44, 0, 0), Shield = V(-92, -10, 0), RUpper = V(4, 0, 22), RFore = V(96, 0, 0), Weapon = V(-74, 0, 0) }, -0.6) },
			{ At = 0.5, Cut = true, Pose = S(30, -44, { Torso = V(-38, -20, 0), Head = V(30, 16, 0), LUpper = V(92, 0, -4), LFore = V(24, 0, 0), Shield = V(-78, 0, 0), RUpper = V(100, 0, 8), RFore = V(10, 0, 0), Weapon = V(-74, 0, 0) }, 1.2) },
			{ At = 0.74, Pose = S(36, -40, { Torso = V(-36, -16, 0), Head = V(28, 12, 0), LUpper = V(86, 0, -8), LFore = V(34, 0, 0), Shield = V(-84, 0, 0), RUpper = V(90, 0, 12), RFore = V(24, 0, 0), Weapon = V(-80, 0, 0) }, 1.1) } },
	},
	Augure = {
		{ { At = 0.32, Pose = S(6, 4, { Torso = V(10, -26, 0), Head = V(-4, 24, 0), RUpper = V(120, -24, 14), RFore = V(70, 0, 0), Weapon = V(-70, 0, 0), LUpper = V(64, 0, -20), LFore = V(40, 0, 0), Up = V(0, 0.4, 0) }) },
			{ At = 0.5, Cut = true, Pose = S(10, 10, { Torso = V(-16, 22, 0), Head = V(10, -18, 0), RUpper = V(92, 8, 4), RFore = V(6, 0, 0), Weapon = V(-76, 0, 0), LUpper = V(-20, 0, -44), LFore = V(30, 0, 0), Up = V(0, 0, 0) }, 0.6) },
			{ At = 0.7, Pose = S(10, 10, { Torso = V(-14, 20, 0), Head = V(8, -16, 0), RUpper = V(96, 8, 6), RFore = V(18, 0, 0), Weapon = V(-70, 0, 0), LUpper = V(-14, 0, -42), LFore = V(34, 0, 0), Up = V(0, 0.2, 0) }, 0.5) } },
		{ { At = 0.18, Pose = S(16, 6, { Torso = V(-6, 40, 0), Head = V(4, -30, 0), RUpper = V(80, 40, 0), RFore = V(50, 0, 0), Weapon = V(-90, 0, 0), LUpper = V(70, 0, -10), LFore = V(60, 0, 0), Spin = V(0, 30, 0) }) },
			{ At = 0.34, Cut = true, Pose = S(16, 10, { Torso = V(-10, -20, 0), Head = V(6, 10, 0), RUpper = V(84, -30, 20), RFore = V(8, 0, 0), Weapon = V(-86, 0, 0), LUpper = V(30, 0, -80), LFore = V(10, 0, 0), Spin = V(0, -170, 0), Up = V(0, 0.8, 0) }) },
			{ At = 0.6, Cut = true, Pose = S(20, 12, { Torso = V(-14, -20, 0), Head = V(8, 10, 0), RUpper = V(80, -30, 24), RFore = V(8, 0, 0), Weapon = V(-86, 0, 0), LUpper = V(20, 0, -84), LFore = V(10, 0, 0), Spin = V(0, -360, 0), Up = V(0, 0.2, 0) }) } },
		{ { At = 0.55, Pose = S(2, 2, { Torso = V(16, 0, 0), Head = V(-20, 0, 0), RUpper = V(166, 0, 16), RFore = V(20, 0, 0), Weapon = V(-96, 0, 0), LUpper = V(160, 0, -26), LFore = V(24, 0, 0), Up = V(0, 1.8, 0) }) },
			{ At = 0.8, Cut = true, Pose = S(14, 8, { Torso = V(-26, 0, 0), Head = V(18, 0, 0), RUpper = V(64, 0, 14), RFore = V(20, 0, 0), Weapon = V(6, 0, 0), LUpper = V(70, 0, -20), LFore = V(8, 0, 0), Up = V(0, 0, 0) }) },
			{ At = 1.1, Pose = S(14, 8, { Torso = V(-28, 0, 0), Head = V(20, 0, 0), RUpper = V(60, 0, 16), RFore = V(26, 0, 0), Weapon = V(4, 0, 0), LUpper = V(64, 0, -22), LFore = V(14, 0, 0), Up = V(0, 0.2, 0) }) } },
	},
	Vesper = {
		{ { At = 0.24, Pose = S(26, 4, { Torso = V(4, -48, 0), Head = V(0, 42, 0), RUpper = V(150, -34, 24), RFore = V(66, 0, 0), Weapon = V(-60, 0, 0), LUpper = V(70, 0, -20), LFore = V(60, 0, 0), Cape = V(10, 0, 0) }, -0.3) },
			{ At = 0.4, Cut = true, Pose = S(32, 34, { Torso = V(-26, 42, -8), Head = V(16, -34, 0), RUpper = V(76, 30, -6), RFore = V(6, 0, 0), Weapon = V(-52, 24, 0), LUpper = V(-36, 0, -46), LFore = V(24, 0, 0), Cape = V(-42, 0, 10) }, 1.4) },
			{ At = 0.56, Pose = S(34, 34, { Torso = V(-30, 64, -10), Head = V(18, -50, 0), RUpper = V(54, 64, -14), RFore = V(18, 0, 0), Weapon = V(-34, 34, 0), LUpper = V(-40, 0, -50), LFore = V(30, 0, 0), Cape = V(-30, 0, 16) }, 1.5) } },
		{ { At = 0.2, Pose = S(38, 14, { Torso = V(-22, 66, 0), Head = V(12, -50, 0), RUpper = V(64, 74, -6), RFore = V(50, 0, 0), Weapon = V(-70, 30, 0), LUpper = V(50, 0, -16), LFore = V(80, 0, 0), Cape = V(-14, 0, 10) }) },
			{ At = 0.36, Cut = true, Pose = S(28, -30, { Torso = V(-14, -46, 8), Head = V(8, 38, 0), RUpper = V(90, -44, 16), RFore = V(6, 0, 0), Weapon = V(-74, -24, 0), LUpper = V(10, 0, -72), LFore = V(24, 0, 0), Cape = V(-46, 0, -14) }, 1.5) },
			{ At = 0.52, Pose = S(28, -28, { Torso = V(-8, -64, 10), Head = V(4, 52, 0), RUpper = V(104, -66, 26), RFore = V(22, 0, 0), Weapon = V(-64, -24, 0), LUpper = V(6, 0, -70), LFore = V(34, 0, 0), Cape = V(-30, 0, -18) }, 1.4) } },
		{ { At = 0.34, Pose = S(8, -10, { Torso = V(20, -8, 0), Head = V(-14, 6, 0), RUpper = V(176, 6, 8), RFore = V(58, 0, 0), Weapon = V(-40, 0, 0), LUpper = V(164, 24, -4), LFore = V(66, 0, 0), Up = V(0, 1.2, 0), Cape = V(16, 0, 0) }) },
			{ At = 0.52, Cut = true, Pose = S(46, 34, { Torso = V(-48, 6, 0), Head = V(34, -4, 0), RUpper = V(84, 8, -4), RFore = V(4, 0, 0), Weapon = V(-52, 0, 0), LUpper = V(82, 26, 0), LFore = V(20, 0, 0), Up = V(0, 0, 0), Cape = V(-60, 0, 0) }, 1.2) },
			{ At = 0.8, Pose = S(50, 34, { Torso = V(-52, 6, 0), Head = V(40, -4, 0), RUpper = V(78, 8, -4), RFore = V(8, 0, 0), Weapon = V(-46, 0, 0), LUpper = V(76, 26, 0), LFore = V(24, 0, 0), Cape = V(-24, 0, 0) }, 1.2) } },
		{ { At = 0.24, Pose = S(56, 8, { Torso = V(-36, -20, 0), Head = V(30, 16, 0), RUpper = V(-30, 0, 30), RFore = V(40, 0, 0), Weapon = V(-20, 0, 0), LUpper = V(50, 0, -20), LFore = V(50, 0, 0) }) },
			{ At = 0.54, Pose = S(50, -20, { Torso = V(28, 0, 0), Head = V(-16, 0, 0), RUpper = V(188, 0, 8), RFore = V(50, 0, 0), Weapon = V(-20, 0, 0), LUpper = V(180, 20, 0), LFore = V(56, 0, 0), Up = V(0, 9, 0), Cape = V(-70, 0, 0) }) },
			{ At = 0.78, Cut = true, Pose = S(62, 30, { Torso = V(-56, 0, 0), Head = V(42, 0, 0), RUpper = V(84, 6, 0), RFore = V(4, 0, 0), Weapon = V(-46, 0, 0), LUpper = V(84, 24, 0), LFore = V(16, 0, 0), Up = V(0, 0, 0), Cape = V(-110, 0, 0) }, 0.8) },
			{ At = 1.1, Pose = S(62, 30, { Torso = V(-58, 0, 0), Head = V(46, 0, 0), RUpper = V(80, 6, 0), RFore = V(8, 0, 0), Weapon = V(-42, 0, 0), LUpper = V(80, 24, 0), LFore = V(20, 0, 0), Up = V(0, 0, 0), Cape = V(-14, 0, 0) }, 0.8) } },
		-- Ocaso: duas voltas com a lâmina aberta e a queda do sol
		{ { At = 0.3, Pose = S(40, 10, { Torso = V(-16, 56, 0), Head = V(10, -40, 0), RUpper = V(70, 60, 0), RFore = V(40, 0, 0), Weapon = V(-80, 20, 0), LUpper = V(40, 0, -30), LFore = V(60, 0, 0), Spin = V(0, 50, 0) }) },
			{ At = 0.5, Cut = true, Pose = S(30, 20, { Torso = V(-12, -30, 0), Head = V(8, 10, 0), RUpper = V(86, -40, 16), RFore = V(4, 0, 0), Weapon = V(-78, -14, 0), LUpper = V(20, 0, -84), LFore = V(14, 0, 0), Spin = V(0, -180, 0), Cape = V(-70, 0, 0) }) },
			{ At = 0.8, Cut = true, Pose = S(34, 20, { Torso = V(-14, -30, 0), Head = V(8, 10, 0), RUpper = V(84, -44, 18), RFore = V(4, 0, 0), Weapon = V(-76, -14, 0), LUpper = V(20, 0, -84), LFore = V(14, 0, 0), Spin = V(0, -540, 0), Cape = V(-76, 0, 0) }) },
			{ At = 1.2, Pose = S(6, -8, { Torso = V(24, 0, 0), Head = V(-20, 0, 0), RUpper = V(182, 6, 8), RFore = V(30, 0, 0), Weapon = V(-14, 0, 0), LUpper = V(172, 22, 0), LFore = V(40, 0, 0), Spin = V(0, -720, 0), Up = V(0, 2.4, 0), Cape = V(10, 0, 0) }) },
			{ At = 1.45, Cut = true, Pose = S(58, 32, { Torso = V(-56, 0, 0), Head = V(42, 0, 0), RUpper = V(82, 6, 0), RFore = V(4, 0, 0), Weapon = V(-44, 0, 0), LUpper = V(82, 24, 0), LFore = V(18, 0, 0), Spin = V(0, -720, 0), Up = V(0, 0, 0), Cape = V(-90, 0, 0) }, 1) },
			{ At = 1.8, Pose = S(58, 32, { Torso = V(-58, 0, 0), Head = V(46, 0, 0), RUpper = V(78, 6, 0), RFore = V(8, 0, 0), Weapon = V(-40, 0, 0), LUpper = V(78, 24, 0), LFore = V(22, 0, 0), Spin = V(0, -720, 0), Up = V(0, 0, 0), Cape = V(-10, 0, 0) }, 1) } },
	},
} :: { [string]: { { Key } } }

local KNEEL: Pose = { Torso = V(-20, 0, 0), Head = V(-16, 0, 0), RUpper = V(62, 14, 0), RFore = V(34, 0, 0), Weapon = V(-166, 0, 0), LUpper = V(34, 0, -10), LFore = V(56, 30, 0), Cape = V(14, 0, 0),
	LThigh = V(90, 0, -8), LShin = V(-90, 0, 0), LFoot = V(0, 0, 0), RThigh = V(2, 0, 4), RShin = V(-88, 0, 0), RFoot = V(-24, 0, 0), Move = V(0, -1.4, 0) }
-- CHEGADA: tempo de 0 a 1 dentro de Rise. O corpo sobe do mostrador já se armando
LegiaoPoses.Rise = {
	Sentinela = { { At = 0, Pose = S(74, 0, { Torso = V(-50, 0, 0), Head = V(-10, 0, 0), RUpper = V(30, -40, 0), RFore = V(100, 0, 0), Weapon = V(-90, 0, 0), LUpper = V(50, 40, 0), LFore = V(100, 0, 0) }) },
		{ At = 0.6, Pose = S(60, 20, { Torso = V(-36, -20, 0), Head = V(20, 16, 0), RUpper = V(60, 50, 0), RFore = V(80, 0, 0), Weapon = V(-80, 0, 0), LUpper = V(20, 0, -40), LFore = V(60, 0, 0) }) },
		{ At = 0.78, Cut = true, Pose = S(20, 20, { Torso = V(-6, -36, 0), Head = V(4, 30, 0), RUpper = V(70, -60, 30), RFore = V(6, 0, 0), Weapon = V(-90, 0, 0), LUpper = V(0, 0, -40), LFore = V(40, 0, 0) }) } },
	Punho = { { At = 0, Pose = S(70, 0, { Torso = V(-60, 0, 0), Head = V(30, 0, 0), RUpper = V(60, 0, 10), RFore = V(30, 0, 0), LUpper = V(60, 0, -10), LFore = V(30, 0, 0) }) },
		{ At = 0.55, Pose = S(24, 0, { Torso = V(14, 0, 0), Head = V(-20, 0, 0), RUpper = V(20, 0, 80), RFore = V(90, 0, 0), LUpper = V(20, 0, -80), LFore = V(90, 0, 0) }) },
		{ At = 0.75, Cut = true, Pose = S(30, 6, { Torso = V(-18, 0, 0), Head = V(12, 0, 0), RUpper = V(76, 40, 0), RFore = V(80, 0, 0), LUpper = V(76, -40, 0), LFore = V(80, 0, 0) }) } }, -- bate um punho no outro
	Baluarte = { { At = 0, Pose = S(60, 10, { Torso = V(-30, 0, 0), Head = V(10, 0, 0), LUpper = V(70, 10, 0), LFore = V(40, 0, 0), Shield = V(-90, 0, 0), RUpper = V(30, 0, 14), RFore = V(80, 0, 0), Weapon = V(-20, 0, 0) }) },
		{ At = 0.6, Pose = S(10, 6, { Torso = V(8, 0, 0), Head = V(-8, 0, 0), LUpper = V(40, 10, -20), LFore = V(60, 0, 0), Shield = V(-100, 0, 0), RUpper = V(110, 0, 16), RFore = V(30, 0, 0), Weapon = V(-50, 0, 0) }) },
		{ At = 0.8, Cut = true, Pose = S(18, 14, { Torso = V(-8, 0, 0), Head = V(4, 0, 0), LUpper = V(60, 10, 0), LFore = V(50, 0, 0), Shield = V(-96, 0, 0), RUpper = V(30, 0, 16), RFore = V(62, 0, 0), Weapon = V(2, 0, 0) }) } }, -- finca a lança
	Augure = { { At = 0, Pose = S(4, 0, { Torso = V(-20, 0, 0), Head = V(-24, 0, 0), RUpper = V(20, 40, 0), RFore = V(110, 0, 0), Weapon = V(-20, 0, 0), LUpper = V(20, -40, 0), LFore = V(110, 0, 0) }) },
		{ At = 0.7, Pose = S(2, 0, { Torso = V(12, 0, 0), Head = V(-10, 0, 0), RUpper = V(50, 0, 70), RFore = V(20, 0, 0), Weapon = V(20, 0, 0), LUpper = V(50, 0, -70), LFore = V(20, 0, 0), Up = V(0, 1.2, 0) }) } },
	-- Vésper sobe de braço erguido, apanha no ar o montante que cai do eclipse, risca um arco, finca a lâmina e se ajoelha; depois se levanta
	Vesper = { { At = 0, Pose = S(6, 0, { Torso = V(10, 0, 0), Head = V(-26, 0, 0), RUpper = V(170, 0, 6), RFore = V(6, 0, 0), Weapon = V(-96, 0, 0), LUpper = V(-6, 0, -30), LFore = V(20, 0, 0) }) },
		{ At = 0.43, Pose = S(6, 4, { Torso = V(12, -6, 0), Head = V(-24, 4, 0), RUpper = V(174, 0, 8), RFore = V(4, 0, 0), Weapon = V(-100, 0, 0), LUpper = V(-10, 0, -34), LFore = V(24, 0, 0) }) },
		{ At = 0.5, Pose = S(30, 8, { Torso = V(-6, -20, 0), Head = V(0, 16, 0), RUpper = V(140, -20, 20), RFore = V(70, 0, 0), Weapon = V(-70, 0, 0), LUpper = V(30, 0, -40), LFore = V(50, 0, 0) }) },
		{ At = 0.58, Cut = true, Pose = S(28, 30, { Torso = V(-18, 40, 0), Head = V(10, -34, 0), RUpper = V(80, 40, 0), RFore = V(6, 0, 0), Weapon = V(-66, 20, 0), LUpper = V(-30, 0, -50), LFore = V(20, 0, 0), Cape = V(-50, 0, 0) }) },
		{ At = 0.71, Pose = KNEEL }, { At = 0.84, Pose = KNEEL } },
} :: { [string]: { Key } }
-- PARTIDA: ergue a arma para o sol e se desfaz
LegiaoPoses.Leave = S(6, 0, { Torso = V(10, 0, 0), Head = V(-24, 0, 0), RUpper = V(150, 0, 16), RFore = V(20, 0, 0), Weapon = V(-80, 0, 0), LUpper = V(0, 0, -30), LFore = V(20, 0, 0) })

-- pose no segundo t de uma lista de chaves, saindo de `base` e voltando para ela em `back` segundos
function LegiaoPoses.sample(keys: { Key }, t: number, base: Pose, back: number, into: Pose)
	table.clear(into)
	for name, value in pairs(base) do
		into[name] = value
	end
	local last = keys[#keys]
	local from: Pose, before = base, 0
	local previous: Key? = nil
	for _, key in ipairs(keys) do
		if t < key.At then
			local u = clamp((t - before) / math.max(key.At - before, 0.001), 0, 1)
			local k = if key.Cut then u * u * u elseif previous and previous.Cut then 1 - (1 - u) ^ 3 else smooth(u)
			for name, old in pairs(from) do -- o que a chave nova não cita volta para a guarda
				if not key.Pose[name] then
					into[name] = old:Lerp(base[name] or Vector3.zero, k)
				end
			end
			for name, goal in pairs(key.Pose) do
				into[name] = (from[name] or base[name] or Vector3.zero):Lerp(goal, k)
			end
			return
		end
		from, before, previous = key.Pose, key.At, key
	end
	local k = smooth((t - last.At) / back)
	for name, goal in pairs(last.Pose) do
		local home = base[name] or Vector3.zero
		if name == "Spin" then
			home = V(0, math.round(goal.Y / 360) * 360, 0) -- a volta inteira não se desfaz
		end
		into[name] = goal:Lerp(home, k)
	end
end

-- PARADO E ANDANDO: mistura pela velocidade (0 = parado, 1 = correndo). `stride` em radianos
function LegiaoPoses.motion(kind: string, t: number, stride: number, run: number, into: Pose)
	local rest = LegiaoPoses.Rest[kind]
	local breath, s, c = sin(t * 1.9), sin(stride), cos(stride)
	table.clear(into)
	for name, value in pairs(rest) do
		into[name] = value
	end
	into.Torso = rest.Torso + V(breath * 1.6, 0, 0)
	into.Head = rest.Head + V(-breath, sin(t * 0.6) * 9 * (1 - run), 0)
	into.RUpper += V(breath * 2, 0, breath)
	into.LUpper += V(breath * 2, 0, -breath)
	into.Cape = V(-9 + sin(t * 1.3) * 5 + sin(t * 2.9) * 2, 0, sin(t * 0.9) * 3)
	if kind == "Augure" then -- não pisa: flutua
		into.Up = V(0, 0.45 + sin(t * 1.6) * 0.16, 0)
		into.Torso = into.Torso:Lerp(V(-24, s * 4, 0), run)
		into.Head = into.Head:Lerp(V(18, 0, 0), run)
		into.Hips = V(-16 * run, 0, 0)
		into.Cape = into.Cape:Lerp(V(-50 + sin(t * 8) * 5, 0, s * 4), run)
		return
	end
	if run < 0.02 then
		return
	end
	local heavy = if kind == "Punho" or kind == "Baluarte" then 1 else 0
	local swing, lift = 40 - heavy * 8, 62 - heavy * 14
	local legs: Pose = {
		RThigh = V(16 + s * swing + math.max(0, c) * 24, 0, 3), LThigh = V(16 - s * swing + math.max(0, -c) * 24, 0, -3),
		RShin = V(-24 - math.max(0, c) * lift, 0, 0), LShin = V(-24 - math.max(0, -c) * lift, 0, 0),
		RFoot = V(8 - s * 18, 0, 0), LFoot = V(8 + s * 18, 0, 0), Move = V(0, -0.24 + cos(stride * 2) * (0.12 + heavy * 0.06), 0),
	}
	for name, goal in pairs(legs) do
		into[name] = (rest[name] or Vector3.zero):Lerp(goal, run)
	end
	into.Torso = into.Torso:Lerp(V(-24 + heavy * 6, s * 12, 0), run)
	into.Head = into.Head:Lerp(V(18 - heavy * 4, -s * 8, 0), run)
	if kind == "Sentinela" or kind == "Vesper" then -- arma baixa, para trás
		into.RUpper = into.RUpper:Lerp(V(-44 - s * 8, 0, 26), run)
		into.RFore = into.RFore:Lerp(V(18, 0, 0), run)
		into.Weapon = into.Weapon:Lerp(V(-148, 0, 6), run)
		into.LUpper = into.LUpper:Lerp(V(10 + s * 44, 0, -12), run)
		into.LFore = into.LFore:Lerp(V(74, 0, 0), run)
	elseif kind == "Punho" then
		into.RUpper = into.RUpper:Lerp(V(10 - s * 44, 0, 20), run)
		into.LUpper = into.LUpper:Lerp(V(10 + s * 44, 0, -20), run)
	else -- Baluarte: escudo à frente, lança deitada
		into.RUpper = into.RUpper:Lerp(V(-20 - s * 10, 0, 20), run)
		into.RFore = into.RFore:Lerp(V(80, 0, 0), run)
		into.Weapon = into.Weapon:Lerp(V(-50, 0, 0), run)
	end
	into.Cape = into.Cape:Lerp(V(-60 + sin(t * 9) * 6, 0, s * 4), run)
end

--------------------------------------------------------------------------------
-- REGENTE (o avatar de quem usa)
--------------------------------------------------------------------------------
local function H(bend: number, step: number, pose: Pose, up: number?): Pose
	pose.LeftHip, pose.RightHip = V(bend + step, 0, -7), V(bend - step, 0, 7)
	pose.LeftKnee, pose.RightKnee = V(-bend * 2, 0, 0), V(-bend * 2, 0, 0)
	pose.LeftAnkle, pose.RightAnkle = V(bend - step * 0.75, 0, 7), V(bend + step * 0.75, 0, -7)
	pose.Move = V(0, -1.7 * (1 - cos(rad(bend + math.abs(step) * 0.4))) + (up or 0), 0)
	pose.Root = pose.Root or Vector3.zero
	pose.RightWrist = pose.RightWrist or Vector3.zero
	pose.LeftWrist = pose.LeftWrist or Vector3.zero
	return pose
end
local HERO_REST = H(6, 4, { Waist = V(0, 0, 0), Neck = V(0, 0, 0), RightShoulder = V(0, 0, 6), RightElbow = V(10, 0, 0), LeftShoulder = V(0, 0, -6), LeftElbow = V(10, 0, 0) })
LegiaoPoses.Hero = {
	-- SOBERANIA: recolhe a luz no peito, curva-se com o peso, abre os braços e o corpo se ergue
	Soberania = { { At = 0.45, Pose = H(20, 6, { Waist = V(-16, 0, 0), Neck = V(-12, 0, 0), RightShoulder = V(46, 34, 0), RightElbow = V(112, 0, 0), LeftShoulder = V(46, -34, 0), LeftElbow = V(112, 0, 0) }) },
		{ At = 1.15, Pose = H(38, 10, { Waist = V(-34, 0, 0), Neck = V(-20, 0, 0), RightShoulder = V(40, 46, 0), RightElbow = V(128, 0, 0), LeftShoulder = V(40, -46, 0), LeftElbow = V(128, 0, 0) }) },
		{ At = 1.65, Pose = H(14, 0, { Waist = V(8, 0, 0), Neck = V(4, 0, 0), RightShoulder = V(50, 0, 40), RightElbow = V(80, 0, 0), RightWrist = V(-30, 0, 0), LeftShoulder = V(50, 0, -40), LeftElbow = V(80, 0, 0), LeftWrist = V(-30, 0, 0) }, 0.5) },
		{ At = 2.3, Cut = true, Pose = H(4, 6, { Waist = V(16, 0, 0), Neck = V(-14, 0, 0), RightShoulder = V(24, 0, 94), RightElbow = V(12, 0, 0), RightWrist = V(-40, 0, 0), LeftShoulder = V(24, 0, -94), LeftElbow = V(12, 0, 0), LeftWrist = V(-40, 0, 0) }, 1.5) },
		{ At = 3.1, Pose = H(2, 8, { Waist = V(12, 0, 0), Neck = V(-6, 0, 0), RightShoulder = V(10, 0, 70), RightElbow = V(20, 0, 0), RightWrist = V(-20, 0, 0), LeftShoulder = V(10, 0, -70), LeftElbow = V(20, 0, 0), LeftWrist = V(-20, 0, 0) }, 1.2) } },
	-- LEGIÃO: puxa a sombra do chão com as duas mãos, como quem levanta uma cortina pesada
	Legiao = { { At = 0.4, Pose = H(44, 12, { Waist = V(-46, 0, 0), Neck = V(24, 0, 0), RightShoulder = V(52, 0, 16), RightElbow = V(6, 0, 0), RightWrist = V(40, 0, 0), LeftShoulder = V(52, 0, -16), LeftElbow = V(6, 0, 0), LeftWrist = V(40, 0, 0) }) },
		{ At = 0.75, Cut = true, Pose = H(10, 14, { Waist = V(12, 0, 0), Neck = V(-10, 0, 0), RightShoulder = V(116, 0, 34), RightElbow = V(44, 0, 0), RightWrist = V(-50, 0, 0), LeftShoulder = V(116, 0, -34), LeftElbow = V(44, 0, 0), LeftWrist = V(-50, 0, 0) }) },
		{ At = 1.15, Pose = H(8, 12, { Waist = V(8, 0, 0), Neck = V(-6, 0, 0), RightShoulder = V(104, 0, 44), RightElbow = V(40, 0, 0), RightWrist = V(-40, 0, 0), LeftShoulder = V(104, 0, -44), LeftElbow = V(40, 0, 0), LeftWrist = V(-40, 0, 0) }) } },
	-- VÉSPER: mede a hora com o braço e aponta para o céu
	ChamarVesper = { { At = 0.32, Pose = H(20, -10, { Waist = V(-12, -30, 0), Neck = V(6, 24, 0), RightShoulder = V(20, -20, 20), RightElbow = V(90, 0, 0), LeftShoulder = V(60, 0, -16), LeftElbow = V(50, 0, 0) }) },
		{ At = 0.7, Cut = true, Pose = H(6, 14, { Waist = V(10, 24, 0), Neck = V(-26, -10, 0), RightShoulder = V(172, 0, 8), RightElbow = V(4, 0, 0), LeftShoulder = V(-14, 0, -30), LeftElbow = V(30, 0, 0) }) },
		{ At = 1.3, Pose = H(6, 14, { Waist = V(8, 22, 0), Neck = V(-22, -10, 0), RightShoulder = V(168, 0, 10), RightElbow = V(8, 0, 0), LeftShoulder = V(-12, 0, -30), LeftElbow = V(34, 0, 0) }) } },
	-- CERCO: fecha a mão sobre o alvo
	Cerco = { { At = 0.12, Pose = H(16, -8, { Waist = V(0, -34, 0), Neck = V(0, 30, 0), RightShoulder = V(70, -40, 20), RightElbow = V(80, 0, 0), LeftShoulder = V(20, 0, -20), LeftElbow = V(60, 0, 0) }) },
		{ At = 0.28, Cut = true, Pose = H(20, 24, { Waist = V(-14, 30, 0), Neck = V(6, -26, 0), RightShoulder = V(98, 4, 0), RightElbow = V(4, 0, 0), LeftShoulder = V(-30, 0, -24), LeftElbow = V(50, 0, 0) }) },
		{ At = 0.6, Pose = H(20, 22, { Waist = V(-14, 28, 0), Neck = V(6, -24, 0), RightShoulder = V(92, 4, 4), RightElbow = V(20, 0, 0), LeftShoulder = V(-26, 0, -24), LeftElbow = V(54, 0, 0) }) } },
	-- CORTE DO POENTE: o braço cruza o corpo de baixo para cima
	CortePoente = { { At = 0.11, Pose = H(24, -12, { Waist = V(-14, 46, 0), Neck = V(6, -38, 0), RightShoulder = V(46, 56, 0), RightElbow = V(50, 0, 0), LeftShoulder = V(20, 0, -26), LeftElbow = V(60, 0, 0) }) },
		{ At = 0.2, Cut = true, Pose = H(18, 26, { Waist = V(2, -40, 0), Neck = V(0, 34, 0), RightShoulder = V(104, -46, 20), RightElbow = V(4, 0, 0), LeftShoulder = V(-24, 0, -34), LeftElbow = V(40, 0, 0) }) },
		{ At = 0.4, Pose = H(16, 24, { Waist = V(4, -52, 0), Neck = V(0, 42, 0), RightShoulder = V(112, -64, 26), RightElbow = V(14, 0, 0), LeftShoulder = V(-22, 0, -34), LeftElbow = V(46, 0, 0) }) } },
	-- QUEDA DO MEIO-DIA: segura o sol no alto e o puxa para o chão
	QuedaMeioDia = { { At = 0.45, Pose = H(4, 6, { Waist = V(14, 0, 0), Neck = V(18, 0, 0), RightShoulder = V(172, 0, 16), RightElbow = V(14, 0, 0), RightWrist = V(-30, 0, 0), LeftShoulder = V(172, 0, -16), LeftElbow = V(14, 0, 0), LeftWrist = V(-30, 0, 0) }, 0.3) },
		{ At = 0.86, Pose = H(2, 6, { Waist = V(20, 0, 0), Neck = V(16, 0, 0), RightShoulder = V(180, 0, 8), RightElbow = V(34, 0, 0), RightWrist = V(-40, 0, 0), LeftShoulder = V(180, 0, -8), LeftElbow = V(34, 0, 0), LeftWrist = V(-40, 0, 0) }, 0.6) },
		{ At = 1.1, Cut = true, Pose = H(42, 20, { Waist = V(-44, 0, 0), Neck = V(24, 0, 0), RightShoulder = V(58, 0, 12), RightElbow = V(6, 0, 0), LeftShoulder = V(58, 0, -12), LeftElbow = V(6, 0, 0) }) },
		{ At = 1.45, Pose = H(44, 20, { Waist = V(-46, 0, 0), Neck = V(28, 0, 0), RightShoulder = V(54, 0, 14), RightElbow = V(14, 0, 0), LeftShoulder = V(54, 0, -14), LeftElbow = V(14, 0, 0) }) } },
	-- FIM: a luz volta para dentro e o corpo pousa
	Fim = { { At = 0.35, Pose = H(26, 8, { Waist = V(-26, 0, 0), Neck = V(18, 0, 0), RightShoulder = V(30, 20, 6), RightElbow = V(60, 0, 0), LeftShoulder = V(10, 0, -16), LeftElbow = V(30, 0, 0) }) } },
} :: { [string]: { Key } }
LegiaoPoses.HeroTime = { Soberania = 3.5, Legiao = 1.5, ChamarVesper = 1.6, Cerco = 0.85, CortePoente = 0.6, QuedaMeioDia = 1.7, Fim = 0.8 }

-- pose do Regente no segundo t (uma tabela nova por chamada de HeroMoves.play)
function LegiaoPoses.hero(name: string): (t: number) -> Pose
	local keys, pose = LegiaoPoses.Hero[name], {} :: Pose
	return function(t: number): Pose
		LegiaoPoses.sample(keys, t, HERO_REST, 0.4, pose)
		return pose
	end
end

LegiaoPoses.smooth = smooth
-- confere se cada golpe tem animação e se ela bate na mesma hora que o dano (usado nos testes)
function LegiaoPoses.validate(): { string }
	local wrong = {}
	for kind, info in pairs(LegiaoConfig.Units) do
		for i, move in ipairs(info.Moves) do
			local keys = LegiaoPoses.Moves[kind] and LegiaoPoses.Moves[kind][i]
			if not keys then
				table.insert(wrong, kind .. " " .. i .. ": sem animação")
				continue
			end
			for _, hit in ipairs(move.Hits) do
				local found = false
				for _, key in ipairs(keys) do
					found = found or (key.Cut == true and math.abs(key.At - hit) < 0.011)
				end
				if not found then
					table.insert(wrong, string.format("%s %d: nada bate em %.2f s", kind, i, hit))
				end
			end
		end
	end
	return wrong
end

return LegiaoPoses
