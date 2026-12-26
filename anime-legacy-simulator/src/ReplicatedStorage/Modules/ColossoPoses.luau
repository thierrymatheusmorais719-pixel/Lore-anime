--!strict
-- ColossoPoses (ModuleScript) — ReplicatedStorage > Modules > ColossoPoses
-- Movimentos do Sussanô Perfeito, feitos à mão: pose parada, sequência de cortes e os golpes do arsenal (GameConfig.Arsenal).
-- Cada junta em graus: X = para a frente, Y = girar, Z = para o lado. Hips, RFoot e LFoot são distâncias (nas medidas da
-- escultura, 12,45 de altura): quanto o quadril desce ou avança e onde cada pé vai pisar. Só a conta; quem desenha é o Colosso.

local ColossoPoses = {}
local V = Vector3.new
export type Pose = { [string]: Vector3 }
-- Cut = o trecho que termina aqui é o golpe: acelera até bater, e o seguinte sai freando
export type Key = { At: number, Pose: Pose, Cut: boolean? }
export type Move = { Hit: number, Keys: { Key } } -- Hit = segundo do (último) impacto

-- os dois lados com os mesmos números: o esquerdo é o espelho do direito
local function both(p: Pose): Pose
	local out: Pose = {}
	for name, a in pairs(p) do
		out[name] = a
		if string.sub(name, 1, 1) == "R" then
			local other = "L" .. string.sub(name, 2)
			out[other] = p[other] or (if name == "RFoot" then V(-a.X, a.Y, a.Z) else V(a.X, -a.Y, -a.Z))
		end
	end
	return out
end

ColossoPoses.Idle = both({ Torso = V(-3, 0, 0), Head = V(2, 0, 0), RUpper = V(14, 0, 16), RFore = V(34, 0, 0), RSword = V(-62, -14, 0), RWing = Vector3.zero, RFoot = Vector3.zero, Hips = Vector3.zero })

-- PARADO: em pé como na folha, mãos abertas ao lado do corpo e as espadas na cintura
ColossoPoses.Calm = both({ Torso = V(1, 0, 0), Head = V(-1, 0, 0), Hips = V(0, -0.06, 0), RUpper = V(3, 0, 13), RFore = V(9, 0, -3), RSword = V(-60, 0, 0), RWing = Vector3.zero, RFoot = V(0.04, 0, 0) })
-- PRONTO (espadas na mão, entre um golpe e outro): um pé à frente, a espada direita apoiada no ombro e a esquerda com a ponta para o chão
ColossoPoses.Ready = { Torso = V(2, 14, 0), Head = V(-2, -12, 0), Hips = V(0.06, -0.3, 0.05), RUpper = V(44, -6, 20), RFore = V(108, 0, 0), RSword = V(-16, 6, 0), LUpper = V(6, 0, -24), LFore = V(26, 0, 0), LSword = V(-102, 0, 0),
	RWing = V(0, 6, 4), LWing = V(0, -6, -4), RFoot = V(0.24, 0, 0.5), LFoot = V(-0.16, 0, -0.4) } :: Pose
-- ANDANDO: peito aberto e braços soltos, sem balançar; se as espadas estiverem na mão, vão baixas e para trás
ColossoPoses.Walk = both({ Torso = V(-7, 0, 0), Head = V(6, 0, 0), RUpper = V(-6, 0, 16), RFore = V(14, 0, 0), RSword = V(-112, 0, 10), RWing = V(0, -12, 4), RFoot = Vector3.zero, Hips = Vector3.zero })
-- CORRENDO: tronco baixo e as duas espadas esticadas para trás
ColossoPoses.Run = both({ Torso = V(-27, 0, 0), Head = V(23, 0, 0), RUpper = V(-46, 0, 26), RFore = V(20, 0, 0), RSword = V(-134, 0, 8), RWing = V(0, -38, -6), RFoot = Vector3.zero, Hips = Vector3.zero })

-- DEFESA (o dono segura o bloqueio): joelhos dobrados, espadas cruzadas na frente do peito e as asas fechadas como um escudo
ColossoPoses.Guard = both({ Torso = V(-12, 0, 0), Head = V(8, 0, 0), Hips = V(0, -0.75, 0.25), RUpper = V(62, 30, 14), RFore = V(74, 0, 0), RSword = V(-40, 42, 0), RWing = V(0, 76, -6), RFoot = V(0.3, 0, 0.15) })

-- SEQUÊNCIA DE CORTES (clique): 1 direita na diagonal, 2 esquerda na volta, 3 as duas cruzando
ColossoPoses.Combo = {
	{ Hit = 0.55, Keys = {
		{ At = 0.38, Pose = { Torso = V(6, -40, 0), Head = V(0, 30, 0), Hips = V(0.12, -0.3, 0.25), RUpper = V(168, 0, 26), RFore = V(62, 0, 0), RSword = V(-4, 0, 0), LUpper = V(34, 0, -34), LFore = V(48, 0, 0), LFoot = V(0, 0, -0.5), RFoot = V(0.1, 0, 0.6), RWing = V(0, -14, 0), LWing = V(0, -10, 0) } },
		{ At = 0.55, Cut = true, Pose = { Torso = V(-24, 32, 0), Head = V(12, -22, 0), Hips = V(-0.1, -0.75, -0.6), RUpper = V(66, 26, -8), RFore = V(6, 0, 0), RSword = V(-72, 0, 0), LUpper = V(-28, 0, -42), LFore = V(36, 0, 0), LFoot = V(0, 0, -1.1), RFoot = V(0.1, 0, 0.7), RWing = V(0, 6, 0), LWing = V(0, 20, 0) } },
		{ At = 0.85, Pose = { Torso = V(-30, 50, 0), Head = V(16, -36, 0), Hips = V(-0.1, -0.85, -0.7), RUpper = V(26, 50, -16), RFore = V(16, 0, 0), RSword = V(-54, 0, 0), LUpper = V(-20, 0, -36), LFore = V(40, 0, 0), LFoot = V(0, 0, -1.1), RFoot = V(0.1, 0, 0.7) } },
	} },
	{ Hit = 0.55, Keys = {
		{ At = 0.38, Pose = { Torso = V(6, 42, 0), Head = V(0, -30, 0), Hips = V(-0.12, -0.35, 0.2), LUpper = V(168, 0, -26), LFore = V(62, 0, 0), LSword = V(-4, 0, 0), RUpper = V(34, 0, 34), RFore = V(48, 0, 0), RFoot = V(0, 0, -0.5), LFoot = V(-0.1, 0, 0.6), LWing = V(0, -18, 0) } },
		{ At = 0.55, Cut = true, Pose = { Torso = V(-24, -32, 0), Head = V(12, 22, 0), Hips = V(0.1, -0.75, -0.6), LUpper = V(66, -26, 8), LFore = V(6, 0, 0), LSword = V(-72, 0, 0), RUpper = V(-28, 0, 42), RFore = V(36, 0, 0), RFoot = V(0, 0, -1.1), LFoot = V(-0.1, 0, 0.7), LWing = V(0, 14, 0), RWing = V(0, 8, 0) } },
		{ At = 0.85, Pose = { Torso = V(-30, -50, 0), Head = V(16, 36, 0), Hips = V(0.1, -0.85, -0.7), LUpper = V(26, -50, 16), LFore = V(16, 0, 0), LSword = V(-54, 0, 0), RUpper = V(-20, 0, 36), RFore = V(40, 0, 0), RFoot = V(0, 0, -1.1), LFoot = V(-0.1, 0, 0.7) } },
	} },
	{ Hit = 0.55, Keys = {
		{ At = 0.4, Pose = both({ Torso = V(16, 0, 0), Head = V(-10, 0, 0), Hips = V(0, -0.4, 0.4), RUpper = V(84, -82, 0), RFore = V(24, 0, 0), RSword = V(-80, 0, 0), RWing = V(0, -21, 0), RFoot = V(0.3, 0, 0.1) }) },
		{ At = 0.55, Cut = true, Pose = both({ Torso = V(-24, 0, 0), Head = V(12, 0, 0), Hips = V(0, -0.8, -0.5), RUpper = V(80, 22, 0), RFore = V(10, 0, 0), RSword = V(-84, 16, 0), RWing = V(0, 11, 0), RFoot = V(0.4, 0, -0.2) }) },
		{ At = 0.9, Pose = both({ Torso = V(-28, 0, 0), Head = V(14, 0, 0), Hips = V(0, -0.9, -0.6), RUpper = V(68, 50, 0), RFore = V(28, 0, 0), RSword = V(-80, 20, 0), RFoot = V(0.4, 0, -0.2) }) },
	} },
} :: { Move }

-- CORTE FINAL (R): levanta as duas espadas durante a carga e desce tudo
local RAISE = both({ Torso = V(14, 0, 0), Head = V(-10, 0, 0), Hips = V(0, -0.15, 0.2), RUpper = V(172, 8, 6), RFore = V(34, 0, 0), RSword = V(-4, 0, 0), RWing = V(0, -22, 10), RFoot = V(0.2, 0, 0.1) })
local STRAIN = both({ Torso = V(20, 0, 0), Head = V(-16, 0, 0), Hips = V(0, 0.05, 0.35), RUpper = V(186, 8, 4), RFore = V(50, 0, 0), RSword = V(4, 0, 0), RWing = V(0, -27, 14), RFoot = V(0.2, 0, 0.1) })
local CHOP = both({ Torso = V(-40, 0, 0), Head = V(24, 0, 0), Hips = V(0, -1.05, -0.5), RUpper = V(76, 6, -4), RFore = V(2, 0, 0), RSword = V(-66, 0, 0), RWing = V(0, 12, -8), RFoot = V(0.35, 0, -0.3) })
local SETTLE = both({ Torso = V(-43, 0, 0), Head = V(28, 0, 0), Hips = V(0, -1.2, -0.55), RUpper = V(68, 6, -4), RFore = V(6, 0, 0), RSword = V(-60, 0, 0), RWing = V(0, 5, 0), RFoot = V(0.35, 0, -0.3) })
ColossoPoses.Chop = { Hit = 1, Keys = { { At = 0.55, Pose = RAISE }, { At = 0.84, Pose = STRAIN }, { At = 1, Cut = true, Pose = CHOP }, { At = 1.45, Pose = SETTLE } } } :: Move

ColossoPoses.Arsenal = {
	-- a espada direita vem de trás do ombro e atravessa a frente inteira
	CorteColossal = { Hit = 0.95, Keys = {
		{ At = 0.45, Pose = { Torso = V(4, -44, -4), Head = V(0, 36, 0), Hips = V(0.2, -0.5, 0.3), RUpper = V(98, -58, 40), RFore = V(46, 0, 0), RSword = V(-30, 0, 0), LUpper = V(62, 20, -10), LFore = V(60, 0, 0), RFoot = V(0.25, 0, 0.7), LFoot = V(-0.1, 0, -0.6), RWing = V(0, -20, 6) } },
		{ At = 0.76, Pose = { Torso = V(8, -62, -6), Head = V(0, 50, 0), Hips = V(0.3, -0.65, 0.45), RUpper = V(106, -74, 46), RFore = V(58, 0, 0), RSword = V(-18, 0, 0), LUpper = V(70, 26, -6), LFore = V(66, 0, 0), RFoot = V(0.25, 0, 0.7), LFoot = V(-0.1, 0, -0.6), RWing = V(0, -26, 8) } },
		{ At = 0.95, Cut = true, Pose = { Torso = V(-20, 34, 4), Head = V(8, -24, 0), Hips = V(-0.25, -0.95, -0.7), RUpper = V(82, 22, 0), RFore = V(4, 0, 0), RSword = V(-84, 4, 0), LUpper = V(-34, 0, -54), LFore = V(30, 0, 0), RFoot = V(0.25, 0, 0.8), LFoot = V(-0.2, 0, -1.3), RWing = V(0, 8, 0), LWing = V(0, 26, 0) } },
		{ At = 1.45, Pose = { Torso = V(-26, 68, 4), Head = V(12, -50, 0), Hips = V(-0.3, -1.05, -0.8), RUpper = V(66, 74, -10), RFore = V(30, 0, 0), RSword = V(-70, 10, 0), LUpper = V(-30, 0, -46), LFore = V(34, 0, 0), RFoot = V(0.25, 0, 0.8), LFoot = V(-0.2, 0, -1.3) } },
	} },
	-- ergue as espadas de ponta para baixo e crava as duas no chão
	ImpactoTerrestre = { Hit = 1.15, Keys = {
		{ At = 0.55, Pose = both({ Torso = V(10, 0, 0), Head = V(-8, 0, 0), Hips = V(0, -0.25, 0.1), RUpper = V(150, 10, 14), RFore = V(70, 0, 0), RSword = V(-150, 0, 0), RWing = V(0, -26, 16), RFoot = V(0.35, 0, 0) }) },
		{ At = 0.95, Pose = both({ Torso = V(20, 0, 0), Head = V(-18, 0, 0), Hips = V(0, 0.1, 0.2), RUpper = V(172, 10, 10), RFore = V(82, 0, 0), RSword = V(-158, 0, 0), RWing = V(0, -32, 24), RFoot = V(0.35, 0, 0) }) },
		{ At = 1.15, Cut = true, Pose = both({ Torso = V(-46, 0, 0), Head = V(26, 0, 0), Hips = V(0, -1.65, -0.2), RUpper = V(84, 4, 2), RFore = V(18, 0, 0), RSword = V(-138, 0, 0), RWing = V(0, 14, -14), RFoot = V(0.5, 0, -0.35) }) },
		{ At = 1.75, Pose = both({ Torso = V(-49, 0, 0), Head = V(32, 0, 0), Hips = V(0, -1.75, -0.2), RUpper = V(82, 4, 2), RFore = V(20, 0, 0), RSword = V(-136, 0, 0), RWing = V(0, 6, 0), RFoot = V(0.5, 0, -0.35) }) },
	} },
	-- as duas espadas juntas do lado direito, varrendo rente ao chão
	CorteHorizontal = { Hit = 0.9, Keys = {
		{ At = 0.42, Pose = { Torso = V(-6, -50, 0), Head = V(4, 42, 0), Hips = V(0.25, -0.7, 0.2), RUpper = V(58, -60, 24), RFore = V(26, 0, 0), RSword = V(-76, -20, 0), LUpper = V(70, 48, 10), LFore = V(44, 0, 0), LSword = V(-70, 30, 0), RFoot = V(0.4, 0, 0.5), LFoot = V(-0.3, 0, -0.5) } },
		{ At = 0.72, Pose = { Torso = V(-4, -66, 0), Head = V(4, 56, 0), Hips = V(0.4, -0.85, 0.3), RUpper = V(62, -74, 26), RFore = V(34, 0, 0), RSword = V(-72, -24, 0), LUpper = V(74, 60, 14), LFore = V(54, 0, 0), LSword = V(-66, 34, 0), RFoot = V(0.4, 0, 0.5), LFoot = V(-0.3, 0, -0.5) } },
		{ At = 0.9, Cut = true, Pose = { Torso = V(-22, 30, 0), Head = V(12, -20, 0), Hips = V(-0.3, -1.15, -0.4), RUpper = V(72, 10, 0), RFore = V(4, 0, 0), RSword = V(-86, 0, 0), LUpper = V(66, -34, -16), LFore = V(8, 0, 0), LSword = V(-82, 0, 0), RFoot = V(0.5, 0, 0.5), LFoot = V(-0.5, 0, -0.8), LWing = V(0, 22, 0) } },
		{ At = 1.35, Pose = { Torso = V(-20, 62, 0), Head = V(12, -44, 0), Hips = V(-0.35, -1.1, -0.45), RUpper = V(62, 56, -6), RFore = V(18, 0, 0), RSword = V(-80, 8, 0), LUpper = V(48, -66, -26), LFore = V(20, 0, 0), LSword = V(-74, 0, 0), RFoot = V(0.5, 0, 0.5), LFoot = V(-0.5, 0, -0.8) } },
	} },
	-- a espada direita sobe reta e parte tudo no meio
	CorteVertical = { Hit = 1.05, Keys = {
		{ At = 0.5, Pose = { Torso = V(12, -10, 0), Head = V(-6, 8, 0), Hips = V(0.05, -0.2, 0.3), RUpper = V(174, -8, 2), RFore = V(30, 0, 0), RSword = V(0, 0, 0), LUpper = V(48, 24, -6), LFore = V(84, 0, 0), LSword = V(-40, -30, 0), LFoot = V(0, 0, -0.5), RFoot = V(0.1, 0, 0.6), RWing = V(0, -16, 10), LWing = V(0, -22, -10) } },
		{ At = 0.86, Pose = { Torso = V(22, -14, 0), Head = V(-14, 12, 0), Hips = V(0.05, 0.05, 0.45), RUpper = V(192, -10, 0), RFore = V(48, 0, 0), RSword = V(10, 0, 0), LUpper = V(54, 26, -6), LFore = V(90, 0, 0), LSword = V(-40, -30, 0), LFoot = V(0, 0, -0.5), RFoot = V(0.1, 0, 0.6), RWing = V(0, -26, 16), LWing = V(0, -34, -16) } },
		{ At = 1.05, Cut = true, Pose = { Torso = V(-42, 14, 0), Head = V(22, -10, 0), Hips = V(-0.05, -1.35, -0.8), RUpper = V(78, 0, -8), RFore = V(0, 0, 0), RSword = V(-70, 0, 0), LUpper = V(-40, 0, -34), LFore = V(24, 0, 0), LSword = V(-50, 0, 0), LFoot = V(0, 0, -1.5), RFoot = V(0.1, 0, 0.9), RWing = V(0, 10, -8), LWing = V(0, 26, 8) } },
		{ At = 1.6, Pose = { Torso = V(-46, 16, 0), Head = V(28, -12, 0), Hips = V(-0.05, -1.5, -0.85), RUpper = V(70, 0, -8), RFore = V(4, 0, 0), RSword = V(-62, 0, 0), LUpper = V(-34, 0, -34), LFore = V(28, 0, 0), LSword = V(-50, 0, 0), LFoot = V(0, 0, -1.5), RFoot = V(0.1, 0, 0.9) } },
	} },
	-- agacha, dispara de espadas para trás e cruza as duas no fim (o deslocamento é do dono)
	Investida = { Hit = 1.3, Keys = {
		{ At = 0.55, Pose = both({ Torso = V(-34, 0, 0), Head = V(28, 0, 0), Hips = V(0, -1.35, 0.4), RUpper = V(-46, 10, 26), RFore = V(20, 0, 0), RSword = V(-40, 0, 0), RWing = V(0, -26, -10), RFoot = V(0.15, 0, 0.5), LFoot = V(-0.15, 0, -0.6) }) },
		{ At = 0.75, Pose = both({ Torso = V(-52, 0, 0), Head = V(44, 0, 0), Hips = V(0, -0.85, -0.6), RUpper = V(-62, 12, 30), RFore = V(14, 0, 0), RSword = V(-30, 0, 0), RWing = V(0, -36, -14) }) },
		{ At = 1.1, Pose = both({ Torso = V(-40, 0, 0), Head = V(34, 0, 0), Hips = V(0, -0.7, -0.5), RUpper = V(80, -84, 10), RFore = V(30, 0, 0), RSword = V(-70, 0, 0), RWing = V(0, -30, -6) }) },
		{ At = 1.3, Cut = true, Pose = both({ Torso = V(-30, 0, 0), Head = V(18, 0, 0), Hips = V(0, -1.2, -0.7), RUpper = V(76, 26, 0), RFore = V(6, 0, 0), RSword = V(-84, 14, 0), RWing = V(0, 12, 0), RFoot = V(0.3, 0, 0.7), LFoot = V(-0.3, 0, -1.1) }) },
		{ At = 1.75, Pose = both({ Torso = V(-32, 0, 0), Head = V(20, 0, 0), Hips = V(0, -1.3, -0.75), RUpper = V(58, 56, 0), RFore = V(30, 0, 0), RSword = V(-76, 20, 0), RFoot = V(0.3, 0, 0.7), LFoot = V(-0.3, 0, -1.1) }) },
	} },
	-- corte da direita, corte da esquerda, sobe tudo, segura e desce
	GolpeSupremo = { Hit = 4, Keys = {
		{ At = 0.9, Pose = both({ Torso = V(10, 0, 0), Head = V(-22, 0, 0), Hips = V(0, -0.3, 0), RUpper = V(60, 0, 78), RFore = V(20, 0, 0), RSword = V(-20, 0, 0), RWing = V(0, -33, 22), RFoot = V(0.4, 0, 0) }) },
		{ At = 1.45, Pose = { Torso = V(8, -62, -6), Head = V(0, 50, 0), Hips = V(0.3, -0.65, 0.45), RUpper = V(140, -50, 36), RFore = V(58, 0, 0), RSword = V(-10, 0, 0), LUpper = V(60, 24, -10), LFore = V(66, 0, 0), RFoot = V(0.25, 0, 0.7), LFoot = V(-0.1, 0, -0.6) } },
		{ At = 1.65, Cut = true, Pose = { Torso = V(-24, 40, 4), Head = V(10, -28, 0), Hips = V(-0.25, -0.95, -0.7), RUpper = V(66, 34, -6), RFore = V(4, 0, 0), RSword = V(-78, 4, 0), LUpper = V(20, 0, -60), LFore = V(60, 0, 0), RFoot = V(0.25, 0, 0.8), LFoot = V(-0.2, 0, -1.3) } },
		{ At = 2.1, Pose = { Torso = V(2, 60, 4), Head = V(4, -46, 0), Hips = V(-0.3, -0.7, -0.2), LUpper = V(142, 50, -36), LFore = V(58, 0, 0), LSword = V(-10, 0, 0), RUpper = V(10, 30, 30), RFore = V(50, 0, 0), RFoot = V(0.2, 0, 0.6), LFoot = V(-0.2, 0, -0.9) } },
		{ At = 2.3, Cut = true, Pose = { Torso = V(-24, -40, -4), Head = V(10, 28, 0), Hips = V(0.25, -0.95, -0.7), LUpper = V(66, -34, 6), LFore = V(4, 0, 0), LSword = V(-78, -4, 0), RUpper = V(-20, 0, 60), RFore = V(50, 0, 0), RFoot = V(0.2, 0, -1.2), LFoot = V(-0.25, 0, 0.7) } },
		{ At = 3.05, Pose = RAISE },
		{ At = 3.75, Pose = STRAIN },
		{ At = 4, Cut = true, Pose = both({ Torso = V(-48, 0, 0), Head = V(26, 0, 0), Hips = V(0, -1.75, -0.5), RUpper = V(74, 6, -4), RFore = V(2, 0, 0), RSword = V(-72, 0, 0), RWing = V(0, 16, -14), RFoot = V(0.5, 0, -0.4) }) },
		{ At = 5, Pose = both({ Torso = V(-51, 0, 0), Head = V(32, 0, 0), Hips = V(0, -1.9, -0.5), RUpper = V(68, 6, -4), RFore = V(6, 0, 0), RSword = V(-66, 0, 0), RWing = V(0, 6, 0), RFoot = V(0.5, 0, -0.4) }) },
	} },
} :: { [string]: Move }

return ColossoPoses
