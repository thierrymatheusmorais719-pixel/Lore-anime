--!strict
-- PosePoderes (ModuleScript) — ReplicatedStorage > Modules > PosePoderes
-- Uma animação para CADA golpe de cada poder, feita à mão para este jogo (graus das juntas do R15). Roda no CLIENTE, pelo HeroMoves.
-- Cada animação é uma lista de chaves { quando, pose, corte }:
--   quando de 0 a 1 = fração da preparação (1 = o golpe sai, na mesma hora do efeito e do dano); acima de 1 = segundos depois disso + 1
--   corte = o trecho que termina nesta chave é o golpe: acelera até bater, e o seguinte sai freando
-- Tronco: X negativo inclina para a frente, Y positivo gira para a esquerda. Ombro: X sobe para a frente (90 = reto, 170 = acima da cabeça),
-- Y vira para a esquerda, Z abre para o lado (positivo na direita, negativo na esquerda). As artes da Guerra Índigo ficam no HeroPose e
-- as do Regente no LegiaoPoses.

local BanditPose = require(script.Parent:WaitForChild("BanditPose"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local PRIORITY = require(script.Parent:WaitForChild("AnimationSystem"):WaitForChild("AnimationConfig")).Prioridade
local HeroPose = require(script.Parent:WaitForChild("HeroPose"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local RastroMaos = require(script.Parent:WaitForChild("RastroMaos"))
local LegiaoPoses = require(script.Parent:WaitForChild("LegiaoPoses"))
local PoseChao = require(script.Parent:WaitForChild("PoseChao"))

local PosePoderes = {}
type Pose = BanditPose.Pose
type Key = { any } -- { quando, pose, corte }
export type Info = { Hits: number?, Interval: number? } -- golpes em sequência
type Move = { Keys: { Key }, Shake: number?, Legs: boolean?, Back: number? } -- Shake = tremor de esforço na carga; Legs = as pernas também atuam

local V = Vector3.new
local sin, cos, rad = math.sin, math.cos, math.rad

-- pernas: `bend` dobra os joelhos, `step` põe o pé esquerdo à frente (negativo = o direito). b = { tronco, pescoço, ombro D, cotovelo D, ombro E, cotovelo E }
type More = { rw: Vector3?, lw: Vector3?, up: number?, ahead: number?, root: Vector3?, rh: Vector3?, rk: number?, lh: Vector3?, lk: number? }
local function P(bend: number, step: number, waist: Vector3, neck: Vector3, rs: Vector3, re: number, ls: Vector3, le: number, more: More?): Pose
	local m: More = more or {}
	local p: Pose = {}
	p.LeftHip, p.RightHip = m.lh or V(bend + step, 0, -7), m.rh or V(bend - step, 0, 7)
	p.LeftKnee, p.RightKnee = V(-(m.lk or bend * 2), 0, 0), V(-(m.rk or bend * 2), 0, 0)
	p.LeftAnkle = if m.lh then V(-20, 0, 0) else V(bend - step * 0.75, 0, 7)
	p.RightAnkle = if m.rh then V(-20, 0, 0) else V(bend + step * 0.75, 0, -7)
	p.Move = V(0, -1.7 * (1 - cos(rad(bend + math.abs(step) * 0.4))) + (m.up or 0), -(m.ahead or 0))
	p.Root, p.Waist, p.Neck = m.root or Vector3.zero, waist, neck
	p.RightShoulder, p.RightElbow, p.RightWrist = rs, V(re, 0, 0), m.rw or Vector3.zero
	p.LeftShoulder, p.LeftElbow, p.LeftWrist = ls, V(le, 0, 0), m.lw or Vector3.zero
	return p
end
-- os dois braços iguais, um espelho do outro
local function D(bend: number, step: number, waist: Vector3, neck: Vector3, arm: Vector3, elbow: number, wrist: number?, more: More?): Pose
	local m: More = more or {}
	m.rw, m.lw = V(wrist or 0, 0, 0), V(wrist or 0, 0, 0)
	return P(bend, step, waist, neck, arm, elbow, V(arm.X, -arm.Y, -arm.Z), elbow, m)
end
PosePoderes.P, PosePoderes.D = P, D -- as quedas (Queda) usam o mesmo jeito de escrever
local REST = P(5, 4, V(0, 0, 0), V(0, 0, 0), V(0, 0, 6), 10, V(0, 0, -6), 10)

local MOVES: { [string]: { [string]: Move } } = {}
PosePoderes.Moves = MOVES

--------------------------------------------------------------------------------
-- INFINITO CELESTE: calmo e preciso. Quase não mexe os pés; quem trabalha são as mãos
--------------------------------------------------------------------------------
MOVES.InfinitoCeleste = {
	-- AZUL: estende a palma para cima, os dedos se fecham devagar e a mão puxa tudo contra o peito
	Skill = { Shake = 0.8, Keys = {
		{ 0.14, P(6, 8, V(2, 18, 0), V(-4, -14, 0), V(40, 20, 0), 96, V(-10, 0, -10), 24, { rw = V(-20, 0, 0) }) },
		{ 0.32, P(8, 12, V(-6, 30, 0), V(0, -26, 0), V(98, 0, 4), 6, V(-16, 0, -14), 30, { rw = V(-62, 0, 0) }), true },
		{ 0.86, P(12, 14, V(-8, 26, 0), V(2, -22, 0), V(92, -4, 8), 20, V(-18, 0, -16), 36, { rw = V(-20, 0, 0) }) },
		{ 1, P(18, 16, V(6, -28, 0), V(-2, 26, 0), V(26, 26, 12), 122, V(-24, 0, -22), 44, { rw = V(30, 0, 0) }), true },
		{ 1.3, P(14, 14, V(6, -24, 0), V(-2, 22, 0), V(28, 26, 12), 112, V(-22, 0, -20), 40, { rw = V(26, 0, 0) }) } } },
	-- VERMELHO: junta a energia na ponta do dedo, ao lado do rosto, aponta e o recuo joga o braço para cima
	Repulsao = { Shake = 1.4, Keys = {
		{ 0.45, P(12, -10, V(4, -34, 0), V(-4, 30, 0), V(62, 30, 30), 128, V(58, 10, -8), 20, { lw = V(-50, 0, 0) }) },
		{ 0.8, P(16, -12, V(6, -40, 0), V(-4, 36, 0), V(66, 34, 32), 134, V(50, 10, -10), 34, { lw = V(-40, 0, 0) }) },
		{ 1, P(20, -24, V(-10, 40, 0), V(4, -36, 0), V(96, -4, 0), 2, V(-34, 0, -22), 46), true },
		{ 1.1, P(16, -20, V(6, 22, 0), V(-6, -20, 0), V(132, -6, 10), 34, V(-28, 0, -26), 40), true },
		{ 1.42, P(12, -14, V(2, 20, 0), V(-2, -18, 0), V(104, -4, 8), 22, V(-20, 0, -18), 30) } } },
	-- BARREIRA: só ergue a mão aberta, sem pressa
	EscudoInfinito = { Keys = {
		{ 1, P(4, 6, V(3, 12, 0), V(-6, -10, 0), V(78, 0, 14), 40, V(-8, 0, -8), 14, { rw = V(-70, 0, 0) }), true },
		{ 1.55, P(4, 6, V(2, 10, 0), V(-5, -8, 0), V(74, 0, 16), 46, V(-8, 0, -8), 16, { rw = V(-66, 0, 0) }) } } },
}

--------------------------------------------------------------------------------
-- REI DAS MALDIÇÕES: arrogante e cruel. Cortes largos com a mão aberta
--------------------------------------------------------------------------------
MOVES.CeifaLunar = {
	-- DESMANTELAR: três cortes seguidos com os braços, um para cada lado e o último de cima
	Skill = { Legs = true, Keys = {
		{ 1, P(18, -20, V(-6, 48, 0), V(2, -40, 0), V(88, 40, 0), 8, V(-20, 0, -40), 40, { rw = V(0, 40, 0) }), true },
		{ 1.13, P(20, 18, V(-6, -46, 0), V(2, 38, 0), V(60, -50, 40), 12, V(92, -40, 0), 8, { lw = V(0, -40, 0) }), true },
		{ 1.26, P(30, 22, V(-34, 0, 0), V(24, 0, 0), V(52, 10, 14), 10, V(52, -10, -14), 10, { rw = V(-20, 0, 0), lw = V(-20, 0, 0) }), true },
		{ 1.55, P(28, 20, V(-30, 0, 0), V(24, 0, 0), V(44, 0, 26), 16, V(44, 0, -26), 16) } } },
	-- FUGA: vira de lado, o braço esquerdo segura o arco de fogo e o direito puxa a corda até o rosto
	Lanterna = { Shake = 1.6, Keys = {
		{ 0.5, P(16, 18, V(0, -50, 0), V(0, 46, 0), V(92, 40, 0), 40, V(94, 44, 0), 12) },
		{ 0.9, P(20, 24, V(4, -66, 0), V(-2, 62, 0), V(88, -24, 40), 128, V(92, 62, 0), 2, { lw = V(-20, 0, 0) }) },
		{ 1, P(20, 24, V(2, -60, 0), V(0, 56, 0), V(70, -60, 70), 70, V(92, 58, 0), 2, { lw = V(-20, 0, 0) }), true },
		{ 1.5, P(14, 18, V(2, -48, 0), V(0, 46, 0), V(44, -40, 64), 40, V(78, 46, 0), 14) } } },
	-- CORTE: ergue a mão com o queixo alto, espera, e desce o braço inteiro
	Merge = { Shake = 1.8, Keys = {
		{ 0.3, P(4, 6, V(8, -10, 0), V(-14, 8, 0), V(120, 0, 24), 30, V(-10, 0, -22), 60) },
		{ 0.82, P(6, 8, V(16, -24, 0), V(-8, 20, 0), V(186, 0, 10), 12, V(-14, 0, -26), 70, { rw = V(-20, 0, 0) }) },
		{ 1, P(34, 28, V(-38, 26, 0), V(28, -20, 0), V(48, 10, 0), 2, V(-46, 0, -34), 30), true },
		{ 1.5, P(32, 26, V(-36, 30, 0), V(30, -24, 0), V(34, 20, 0), 8, V(-42, 0, -34), 34) } } },
	EscudoLunar = { Keys = {
		{ 1, P(10, 8, V(4, 0, 0), V(-10, 0, 0), V(30, 0, 62), 30, V(30, 0, -62), 30, { rw = V(-50, 0, 0), lw = V(-50, 0, 0) }), true },
		{ 1.5, P(8, 8, V(2, 0, 0), V(-8, 0, 0), V(22, 0, 50), 36, V(22, 0, -50), 36, { rw = V(-40, 0, 0), lw = V(-40, 0, 0) }) } } },
}

--------------------------------------------------------------------------------
-- IMPERADOR DAS CHAMAS: explosivo, usa o corpo inteiro
--------------------------------------------------------------------------------
MOVES.ImperadorChamas = {
	-- PILAR: soca o chão com os dois punhos e arranca o fogo de lá para cima
	PilarFogo = { Shake = 2, Legs = true, Keys = {
		{ 0.3, D(10, 6, V(16, 0, 0), V(-6, 0, 0), V(166, 0, 18), 40, 0, { up = 0.4 }) },
		{ 0.6, D(52, 14, V(-56, 0, 0), V(34, 0, 0), V(64, 0, 6), 10), true },
		{ 0.86, D(54, 14, V(-58, 0, 0), V(30, 0, 0), V(60, 0, 8), 18) },
		{ 1, D(8, 10, V(18, 0, 0), V(-22, 0, 0), V(150, 0, 34), 26, -40, { up = 0.35 }), true },
		{ 1.8, D(12, 12, V(14, 0, 0), V(-20, 0, 0), V(140, 0, 44), 34, -46) } } },
	-- SUPERNOVA: sustenta o sol com as duas mãos, o corpo cede com o peso e então o arremessa no chão
	Supernova = { Shake = 2.6, Legs = true, Keys = {
		{ 0.2, D(20, 4, V(-18, 0, 0), V(-6, 0, 0), V(40, 0, 40), 60, -60) },
		{ 0.45, D(6, 6, V(12, 0, 0), V(20, 0, 0), V(168, 0, 22), 10, -70, { up = 0.5 }) },
		{ 0.84, D(30, 10, V(18, 0, 0), V(16, 0, 0), V(172, 0, 26), 46, -80) },
		{ 1, D(50, 22, V(-52, 0, 0), V(34, 0, 0), V(70, 0, 16), 4, -30), true },
		{ 1.6, D(48, 20, V(-48, 0, 0), V(34, 0, 0), V(58, 0, 30), 16, -20) } } },
	-- ASAS: agacha e abre os braços de uma vez, como quem bate asas
	AsasBrasa = { Keys = {
		{ 0.6, D(44, 8, V(-40, 0, 0), V(14, 0, 0), V(20, 30, 0), 80) },
		{ 1, D(2, 4, V(18, 0, 0), V(-18, 0, 0), V(-30, 0, 74), 8, -30, { up = 0.5 }), true },
		{ 1.5, D(4, 4, V(12, 0, 0), V(-12, 0, 0), V(-20, 0, 60), 16, -20, { up = 0.2 }) } } },
	-- ARRANQUE: joelho na frente, punho recolhido, envolto em fogo
	ArranqueIgneo = { Legs = true, Keys = {
		{ 0.22, P(20, 0, V(-20, -24, 0), V(16, 20, 0), V(-50, 0, 18), 110, V(70, 0, -10), 60, { root = V(-16, 0, 0), lh = V(98, 0, -4), lk = 110, rh = V(-24, 0, 4), rk = 20 }) },
		{ 0.85, P(20, 0, V(-22, -30, 0), V(18, 26, 0), V(-54, 0, 20), 112, V(76, 0, -8), 50, { root = V(-20, 0, 0), lh = V(104, 0, -4), lk = 118, rh = V(-30, 0, 4), rk = 14 }) },
		{ 1, P(26, -34, V(-20, 44, 0), V(12, -38, 0), V(98, 0, 2), 2, V(-40, 0, -24), 70), true },
		{ 1.3, P(26, -30, V(-20, 40, 0), V(12, -34, 0), V(90, 4, 4), 14, V(-34, 0, -24), 66) } } },
}

--------------------------------------------------------------------------------
-- ZERO ABSOLUTO: movimentos longos e frios
--------------------------------------------------------------------------------
MOVES.ZeroAbsoluto = {
	-- TRILHA: patina abaixado, uma perna esticada para trás e os braços abertos
	TrilhaGlacial = { Legs = true, Keys = {
		{ 0.2, P(30, 0, V(-34, 16, 0), V(30, -12, 0), V(-40, 0, 46), 12, V(50, 0, -40), 20, { up = -0.9, root = V(-10, 0, -8), lh = V(92, 0, -6), lk = 100, rh = V(-34, 0, 12), rk = 6 }) },
		{ 0.9, P(30, 0, V(-36, -14, 0), V(32, 12, 0), V(46, 0, 44), 18, V(-44, 0, -46), 12, { up = -0.9, root = V(-10, 0, 8), rh = V(92, 0, 6), rk = 100, lh = V(-34, 0, -12), lk = 6 }) },
		{ 1, P(34, 20, V(-10, -46, 0), V(6, 40, 0), V(70, -40, 50), 10, V(-30, 0, -50), 20), true },
		{ 1.32, P(26, 18, V(-8, -40, 0), V(6, 34, 0), V(56, -36, 48), 18, V(-24, 0, -44), 24) } } },
	-- CAMPO: levanta o joelho e pisa; o gelo sai do pé
	CampoCongelante = { Shake = 1, Legs = true, Keys = {
		{ 0.7, P(8, 0, V(10, -10, 0), V(-4, 8, 0), V(60, 0, 60), 40, V(60, 0, -60), 40, { rh = V(104, 0, 6), rk = 100, lh = V(6, 0, -4), lk = 10, rw = V(-40, 0, 0), lw = V(-40, 0, 0) }) },
		{ 1, D(34, -20, V(-26, 0, 0), V(20, 0, 0), V(16, 0, 34), 6, -70), true },
		{ 1.55, D(28, -18, V(-18, 0, 0), V(14, 0, 0), V(20, 0, 44), 12, -60) } } },
	-- ERA GLACIAL: recolhe o frio ao lado do corpo e varre os dois braços de baixo para cima
	EraGlacial = { Shake = 2, Legs = true, Keys = {
		{ 0.3, P(24, -14, V(-14, -40, 0), V(6, 34, 0), V(-10, 0, 24), 70, V(56, 50, 0), 70) },
		{ 0.82, P(46, -18, V(-32, -62, 0), V(18, 52, 0), V(-36, 0, 26), 50, V(40, 74, 0), 60) },
		{ 1, P(16, 30, V(4, 20, 0), V(-6, -16, 0), V(126, 0, 20), 6, V(112, 0, -24), 10, { rw = V(-50, 0, 0), lw = V(-50, 0, 0) }), true },
		{ 1.75, P(18, 28, V(0, 14, 0), V(-2, -12, 0), V(108, 0, 24), 16, V(100, 0, -28), 18, { rw = V(-56, 0, 0), lw = V(-56, 0, 0) }) } } },
	-- ARMADURA: braços cruzados no peito, ombros duros, e o gelo fecha por cima
	ArmaduraGelo = { Shake = 1.2, Keys = {
		{ 0.5, D(22, 6, V(-18, 0, 0), V(-8, 0, 0), V(62, 44, 0), 104) },
		{ 1, D(14, 12, V(6, 0, 0), V(-6, 0, 0), V(20, 0, 34), 62), true },
		{ 1.6, D(12, 12, V(4, 0, 0), V(-4, 0, 0), V(18, 0, 30), 58) } } },
}

--------------------------------------------------------------------------------
-- SENHOR DO TROVÃO: rápido e seco; aponta e o raio obedece
--------------------------------------------------------------------------------
MOVES.SenhorTrovao = {
	-- CADEIA: estala o braço para a frente como um chicote
	FaiscaCadeia = { Keys = {
		{ 0.6, P(16, -12, V(2, -40, 0), V(0, 36, 0), V(120, -30, 40), 100, V(50, 0, -14), 60) },
		{ 1, P(18, -26, V(-14, 44, 0), V(6, -38, 0), V(94, 0, 0), 2, V(-40, 0, -30), 40, { rw = V(20, 0, 0) }), true },
		{ 1.12, P(16, -24, V(-8, 36, 0), V(4, -32, 0), V(106, 4, 4), 22, V(-36, 0, -30), 44), true },
		{ 1.4, P(14, -20, V(-6, 30, 0), V(2, -26, 0), V(84, 4, 8), 30, V(-28, 0, -26), 44) } } },
	-- PASSO: sai como um velocista e freia de lado
	PassoRelampago = { Legs = true, Keys = {
		{ 0.5, P(30, 0, V(-40, 20, 0), V(38, -16, 0), V(70, 0, 8), 90, V(-60, 0, -14), 80, { root = V(-14, 0, 0), lh = V(80, 0, -4), lk = 96, rh = V(-34, 0, 4), rk = 30 }), true },
		{ 1, P(34, -28, V(-10, -34, 0), V(4, 32, 0), V(-20, 0, 50), 20, V(40, 0, -50), 20, { root = V(6, -30, 0) }), true },
		{ 1.3, P(24, -22, V(-6, -26, 0), V(2, 24, 0), V(-14, 0, 40), 24, V(30, 0, -42), 26, { root = V(4, -22, 0) }) } } },
	-- JULGAMENTO: um braço chama o céu; a outra mão marca o lugar; os dois descem juntos
	JulgamentoCeu = { Shake = 2.4, Legs = true, Keys = {
		{ 0.25, P(12, 8, V(-4, 20, 0), V(6, -16, 0), V(60, 0, 20), 80, V(80, 0, -8), 10, { lw = V(-50, 0, 0) }) },
		{ 0.5, P(4, 10, V(14, 16, 0), V(18, -8, 0), V(178, 0, 6), 4, V(70, 0, -14), 16, { lw = V(-60, 0, 0), up = 0.15 }), true },
		{ 0.86, P(8, 12, V(18, 6, 0), V(20, 0, 0), V(184, 0, 4), 22, V(60, 0, -20), 26, { lw = V(-60, 0, 0) }) },
		{ 1, P(40, 26, V(-42, 26, 0), V(30, -20, 0), V(62, 0, 0), 2, V(-40, 0, -40), 20), true },
		{ 1.65, P(38, 24, V(-38, 28, 0), V(30, -22, 0), V(52, 6, 0), 10, V(-34, 0, -40), 24) } } },
	-- CONTRA: base baixa de lado, mão no quadril, esperando o golpe
	ContraChoque = { Legs = false, Keys = {
		{ 1, P(34, 26, V(-22, -36, 0), V(14, 34, 0), V(-20, 20, 10), 84, V(30, 40, 0), 80), true },
		{ 1.9, P(38, 28, V(-26, -42, 0), V(16, 40, 0), V(-26, 20, 10), 88, V(26, 44, 0), 84) } } },
}

--------------------------------------------------------------------------------
-- BESTA INTERIOR: corpo baixo, garras abertas, ataca como um animal
--------------------------------------------------------------------------------
MOVES.BestaInterior = {
	CorteDistancia = { Legs = true, Keys = {
		{ 0.7, P(34, -8, V(-22, -50, 0), V(18, 44, 0), V(130, -40, 50), 70, V(30, 0, -40), 60, { rw = V(-40, 0, 0) }) },
		{ 1, P(38, -34, V(-38, 52, 0), V(30, -40, 0), V(62, 50, 0), 14, V(-40, 0, -44), 50, { rw = V(30, 0, 0) }), true },
		{ 1.35, P(38, -32, V(-40, 60, 0), V(32, -46, 0), V(44, 62, 0), 24, V(-36, 0, -44), 56, { rw = V(30, 0, 0) }) } } },
	-- INVESTIDA: deitado no ar, as duas garras na frente
	InvestidaBesta = { Legs = true, Keys = {
		{ 0.12, D(50, 10, V(-50, 0, 0), V(44, 0, 0), V(20, 0, 40), 70) },
		{ 0.35, D(10, 0, V(-20, 0, 0), V(40, 0, 0), V(150, 0, 20), 30, -40, { root = V(-46, 0, 0), up = 0.2, lh = V(-20, 0, -8), lk = 40, rh = V(-34, 0, 8), rk = 20 }), true },
		{ 0.88, D(10, 0, V(-22, 0, 0), V(44, 0, 0), V(156, 0, 26), 40, -50, { root = V(-50, 0, 0), up = 0.1, lh = V(-10, 0, -8), lk = 50, rh = V(-30, 0, 8), rk = 24 }) },
		{ 1, D(48, 18, V(-40, 0, 0), V(36, 0, 0), V(36, 30, 0), 20, 30), true },
		{ 1.35, D(46, 18, V(-38, 0, 0), V(36, 0, 0), V(20, 0, 30), 40, 20) } } },
	-- RUGIDO: encolhe, enche o peito e joga a cabeça para a frente
	RugidoBesta = { Shake = 3, Legs = true, Keys = {
		{ 0.45, D(48, 8, V(-46, 0, 0), V(-14, 0, 0), V(30, 36, 0), 116) },
		{ 0.85, D(16, 10, V(26, 0, 0), V(30, 0, 0), V(-40, 0, 40), 60, -20) },
		{ 1, D(40, 16, V(-34, 0, 0), V(46, 0, 0), V(-34, 0, 66), 30, -40, { ahead = 0.4 }), true },
		{ 1.65, D(38, 16, V(-30, 0, 0), V(44, 0, 0), V(-30, 0, 60), 36, -40, { ahead = 0.4 }) } } },
	-- MANTO: curva-se, as garras quase no chão
	MantoBesta = { Shake = 2, Keys = {
		{ 0.6, D(36, 6, V(-30, 0, 0), V(-20, 0, 0), V(40, 40, 0), 118) },
		{ 1, D(44, 14, V(-44, 0, 0), V(44, 0, 0), V(26, 0, 44), 26, 30), true },
		{ 1.7, D(42, 14, V(-42, 0, 0), V(42, 0, 0), V(24, 0, 38), 34, 24) } } },
	-- ESFERA: junta a massa acima da cabeça com as pernas abertas e a cospe para a frente com os dois braços
	EsferaBesta = { Shake = 3, Legs = true, Keys = {
		{ 0.15, D(46, 8, V(-44, 0, 0), V(36, 0, 0), V(20, 0, 50), 50, -30) },
		{ 0.35, D(26, 10, V(16, 0, 0), V(24, 0, 0), V(160, 0, 36), 24, -60) },
		{ 0.88, D(40, 14, V(24, 0, 0), V(22, 0, 0), V(168, 0, 40), 60, -70) },
		{ 1, D(36, 30, V(-42, 0, 0), V(38, 0, 0), V(100, 0, 10), 4, -60, { ahead = 0.5 }), true },
		{ 1.6, D(36, 28, V(-38, 0, 0), V(36, 0, 0), V(84, 0, 20), 18, -50, { ahead = 0.4 }) } } },
}

--------------------------------------------------------------------------------
-- PODERES ANTIGOS. Skill = Z, Ultimate = V
--------------------------------------------------------------------------------
MOVES.AuraIniciante = {
	Skill = { Legs = true, Keys = { -- explode a energia para fora, com os punhos fechados
		{ 0.5, D(34, 6, V(-30, 0, 0), V(-6, 0, 0), V(44, 30, 0), 112) }, { 1, D(22, 8, V(14, 0, 0), V(-20, 0, 0), V(-26, 0, 50), 34), true },
		{ 1.4, D(20, 8, V(12, 0, 0), V(-16, 0, 0), V(-22, 0, 44), 40) } } },
	Ultimate = { Shake = 1.4, Legs = true, Keys = { -- recolhe com a direita e empurra com a palma, a esquerda segurando o pulso
		{ 0.75, P(30, 10, V(-6, -46, 0), V(4, 40, 0), V(-30, 0, 14), 96, V(30, 52, 0), 70) },
		{ 1, P(26, -30, V(-20, 24, 0), V(10, -20, 0), V(94, 6, 0), 2, V(86, 34, 0), 34, { rw = V(-64, 0, 0) }), true },
		{ 1.7, P(28, -30, V(-14, 22, 0), V(6, -18, 0), V(92, 6, 0), 14, V(80, 36, 0), 42, { rw = V(-62, 0, 0) }) } } },
	AvancoKi = { Legs = true, Keys = { -- ombro na frente
		{ 0.25, P(24, 0, V(-30, 50, 0), V(20, -44, 0), V(20, 40, 0), 110, V(-40, 0, -20), 60, { root = V(-14, 0, 0), rh = V(70, 0, 4), rk = 84, lh = V(-30, 0, -4), lk = 24 }) },
		{ 0.9, P(24, 0, V(-32, 56, 0), V(22, -50, 0), V(24, 44, 0), 114, V(-44, 0, -20), 60, { root = V(-16, 0, 0), rh = V(60, 0, 4), rk = 74, lh = V(-34, 0, -4), lk = 18 }) },
		{ 1, P(28, -34, V(-24, 30, 0), V(14, -24, 0), V(80, 0, 0), 30, V(-30, 0, -24), 60), true }, { 1.3, P(24, -28, V(-18, 24, 0), V(10, -20, 0), V(60, 0, 6), 50, V(-24, 0, -22), 56) } } },
	OndaKi = { Shake = 1, Legs = true, Keys = { -- as duas palmas no chão
		{ 0.55, D(8, 6, V(14, 0, 0), V(-4, 0, 0), V(160, 0, 14), 30, -30, { up = 0.3 }) }, { 1, D(54, 12, V(-54, 0, 0), V(36, 0, 0), V(66, 0, 14), 6, -60), true },
		{ 1.45, D(52, 12, V(-50, 0, 0), V(36, 0, 0), V(62, 0, 16), 14, -56) } } },
	EscudoKi = { Keys = { -- empurra o ar para os dois lados
		{ 0.5, D(20, 6, V(-14, 0, 0), V(0, 0, 0), V(70, 40, 0), 110) }, { 1, D(14, 8, V(4, 0, 0), V(-6, 0, 0), V(64, 0, 78), 10, -70), true }, { 1.5, D(12, 8, V(3, 0, 0), V(-4, 0, 0), V(56, 0, 64), 24, -60) } } },
}
MOVES.ChamaAzul = {
	Skill = { Legs = true, Keys = { -- giro com os braços abertos: a labareda sai em volta
		{ 0.4, P(30, 10, V(-16, 60, 0), V(8, -44, 0), V(60, 60, 0), 50, V(-20, 40, -20), 50) }, { 1, P(20, 14, V(4, -40, 0), V(-4, 34, 0), V(80, -40, 60), 6, V(80, -10, -70), 6, { root = V(0, -30, 0), rw = V(-40, 0, 0), lw = V(-40, 0, 0) }), true },
		{ 1.4, P(18, 14, V(4, -46, 0), V(-4, 40, 0), V(66, -40, 60), 18, V(66, -10, -64), 18, { root = V(0, -34, 0) }) } } },
	Ultimate = { Shake = 1.8, Legs = true, Keys = { -- mãos em concha na boca e o corpo inteiro vai para a frente
		{ 0.8, D(24, 6, V(20, 0, 0), V(10, 0, 0), V(62, 34, 0), 124) }, { 1, D(32, 28, V(-32, 0, 0), V(24, 0, 0), V(94, 0, 12), 6, -60), true }, { 1.75, D(32, 26, V(-28, 0, 0), V(22, 0, 0), V(88, 0, 16), 16, -54) } } },
	SaltoCeruleo = { Legs = true, Keys = { -- mergulha girando, braços colados
		{ 0.2, D(10, 0, V(-14, 0, 0), V(30, 0, 0), V(170, 0, 4), 6, 0, { root = V(-50, 0, 0), up = 0.4, lh = V(-10, 0, -2), lk = 10, rh = V(-16, 0, 2), rk = 14 }), true },
		{ 0.88, D(10, 0, V(-14, 0, 0), V(30, 0, 0), V(172, 0, 2), 4, 0, { root = V(-54, 0, 20), up = 0.3, lh = V(-12, 0, -2), lk = 8, rh = V(-18, 0, 2), rk = 10 }) },
		{ 1, P(40, 24, V(-34, 30, 0), V(26, -24, 0), V(70, 10, 0), 4, V(-40, 0, -40), 24), true }, { 1.32, P(34, 22, V(-28, 28, 0), V(22, -22, 0), V(54, 10, 6), 16, V(-30, 0, -36), 30) } } },
	PilarAzul = { Shake = 1.6, Legs = true, Keys = { -- um punho só, do chão ao céu
		{ 0.7, P(50, 16, V(-46, 34, 0), V(30, -26, 0), V(50, 0, 4), 10, V(20, 0, -40), 60) }, { 1, P(6, -10, V(16, -24, 0), V(16, 20, 0), V(176, 0, 6), 6, V(-24, 0, -30), 50, { up = 0.5 }), true },
		{ 1.75, P(8, -10, V(12, -20, 0), V(16, 18, 0), V(170, 0, 8), 14, V(-20, 0, -26), 50) } } },
	AsasAzuis = MOVES.ImperadorChamas.AsasBrasa,
}
MOVES.RelampagoRoxo = {
	Skill = { Legs = true, Keys = { -- salta e crava o punho no chão
		{ 0.45, P(16, 6, V(12, -30, 0), V(0, 24, 0), V(160, 0, 20), 70, V(40, 0, -40), 30, { up = 0.9 }) }, { 1, P(54, 26, V(-50, 24, 0), V(38, -18, 0), V(66, 0, 6), 4, V(-50, 0, -50), 20), true },
		{ 1.45, P(52, 26, V(-46, 24, 0), V(38, -18, 0), V(62, 0, 8), 10, V(-44, 0, -50), 24) } } },
	Ultimate = { Shake = 1.6, Legs = true, Keys = { -- arremesso de lança
		{ 0.75, P(18, 26, V(12, -58, 0), V(-6, 52, 0), V(150, -50, 50), 80, V(84, 40, 0), 6) }, { 1, P(26, -36, V(-34, 46, 0), V(24, -38, 0), V(92, 0, 0), 2, V(-50, 0, -30), 30), true },
		{ 1.5, P(26, -34, V(-36, 56, 0), V(26, -46, 0), V(58, 34, 0), 10, V(-46, 0, -30), 34) } } },
	PassoVioleta = MOVES.SenhorTrovao.PassoRelampago,
	ContraVioleta = { Keys = { -- palmas abertas, um braço à frente e o outro acima da cabeça
		{ 1, P(30, 24, V(-6, -30, 0), V(2, 28, 0), V(140, -10, 30), 60, V(80, 30, 0), 20, { rw = V(-50, 0, 0), lw = V(-60, 0, 0) }), true },
		{ 1.8, P(34, 26, V(-8, -36, 0), V(2, 34, 0), V(136, -10, 34), 66, V(74, 34, 0), 28, { rw = V(-50, 0, 0), lw = V(-60, 0, 0) }) } } },
}
MOVES.InstintoSuperior = { -- sem esforço: relaxado até o último instante
	Skill = { Keys = {
		{ 0.4, P(4, 4, V(2, -20, 0), V(-2, 18, 0), V(10, 0, 10), 40, V(-6, 0, -8), 16) }, { 1, P(12, -22, V(-6, 34, 0), V(2, -30, 0), V(88, 0, 0), 4, V(-20, 0, -14), 24, { rw = V(-70, 0, 0) }), true },
		{ 1.4, P(6, -10, V(0, 18, 0), V(-2, -16, 0), V(56, 0, 8), 40, V(-10, 0, -10), 20, { rw = V(-30, 0, 0) }) } } },
	Ultimate = { Legs = true, Keys = { -- saque de mão aberta: da cintura ao outro lado
		{ 0.8, P(26, 16, V(-14, 52, 0), V(6, -46, 0), V(10, 60, 0), 40, V(-14, 30, 0), 50) }, { 1, P(22, -26, V(-4, -48, 0), V(2, 42, 0), V(90, -50, 40), 2, V(-30, 0, -30), 30, { rw = V(0, -20, 0) }), true },
		{ 1.6, P(10, -14, V(4, -40, 0), V(-4, 36, 0), V(76, -50, 44), 10, V(-16, 0, -16), 20) } } },
	PassoPrateado = { Legs = true, Keys = { -- desliza de pé, mãos atrás
		{ 0.5, P(12, 0, V(-10, 20, 0), V(6, -18, 0), V(-30, -20, 8), 40, V(-30, 20, -8), 40, { root = V(-8, 24, 0), lh = V(24, 0, -4), lk = 30, rh = V(-14, 0, 4), rk = 12 }) },
		{ 1, P(8, 6, V(4, -14, 0), V(-4, 12, 0), V(-22, -20, 8), 44, V(-22, 20, -8), 44, { root = V(0, -14, 0) }), true }, { 1.25, P(5, 4, V(2, -8, 0), V(-2, 8, 0), V(-10, -8, 8), 30, V(-10, 8, -8), 30) } } },
	ContraPrateado = { Keys = { -- olhos baixos, só a mão da frente aberta
		{ 1, P(6, 12, V(2, -26, 0), V(-14, 20, 0), V(-14, 0, 8), 30, V(56, 26, 0), 40, { lw = V(-60, 0, 0) }), true }, { 2.2, P(7, 12, V(2, -28, 0), V(-16, 22, 0), V(-14, 0, 8), 32, V(54, 28, 0), 44, { lw = V(-58, 0, 0) }) } } },
}
MOVES.EnergiaDestruidora = { -- bruto: força nos dois braços
	Skill = { Legs = true, Keys = {
		{ 0.5, D(40, 8, V(-40, 0, 0), V(10, 0, 0), V(20, 0, 14), 90) }, { 1, D(16, 12, V(22, 0, 0), V(-16, 0, 0), V(120, 0, 58), 20, -50), true }, { 1.5, D(18, 12, V(18, 0, 0), V(-14, 0, 0), V(110, 0, 62), 28, -50) } } },
	Ultimate = { Shake = 2.4, Legs = true, Keys = { -- um braço esticado, a outra mão trava o antebraço para aguentar o recuo
		{ 0.75, P(30, -10, V(8, -44, 0), V(-2, 38, 0), V(30, -20, 40), 110, V(70, 40, 0), 60) }, { 1, P(32, -34, V(-12, 36, 0), V(4, -32, 0), V(94, 0, 0), 0, V(84, 46, 0), 60, { rw = V(-70, 0, 0) }), true },
		{ 1.2, P(34, -36, V(4, 30, 0), V(-6, -26, 0), V(104, 0, 4), 12, V(88, 46, 0), 70, { rw = V(-70, 0, 0) }), true }, { 1.8, P(34, -34, V(-4, 32, 0), V(0, -28, 0), V(96, 0, 2), 6, V(84, 46, 0), 64, { rw = V(-70, 0, 0) }) } } },
	InvestidaCarmesim = { Legs = true, Keys = { -- voa com os dois punhos na frente
		{ 0.25, D(10, 0, V(-16, 0, 0), V(36, 0, 0), V(160, 0, 8), 8, 0, { root = V(-52, 0, 0), up = 0.2, lh = V(-8, 0, -4), lk = 20, rh = V(-20, 0, 4), rk = 12 }), true },
		{ 0.9, D(10, 0, V(-18, 0, 0), V(38, 0, 0), V(164, 0, 6), 6, 0, { root = V(-56, 0, 0), up = 0.1, lh = V(-12, 0, -4), lk = 14, rh = V(-22, 0, 4), rk = 10 }) },
		{ 1, D(34, 30, V(-30, 0, 0), V(24, 0, 0), V(96, 0, 6), 2), true }, { 1.35, D(30, 26, V(-24, 0, 0), V(20, 0, 0), V(80, 0, 12), 22) } } },
	EsferaRuina = { Shake = 2, Legs = true, Keys = { -- ergue com uma mão e arremessa por cima do ombro
		{ 0.5, P(14, 14, V(14, -36, 0), V(14, 28, 0), V(168, 0, 24), 14, V(60, 30, 0), 20, { rw = V(-70, 0, 0) }) }, { 0.85, P(26, 20, V(20, -48, 0), V(10, 38, 0), V(160, -20, 40), 44, V(70, 40, 0), 14, { rw = V(-80, 0, 0) }) },
		{ 1, P(30, -36, V(-36, 44, 0), V(26, -36, 0), V(92, 0, 0), 4, V(-44, 0, -30), 40, { rw = V(-50, 0, 0) }), true }, { 1.5, P(28, -32, V(-34, 50, 0), V(26, -40, 0), V(62, 26, 0), 16, V(-38, 0, -30), 44) } } },
	EscudoCarmesim = MOVES.ZeroAbsoluto.ArmaduraGelo,
}
MOVES.VazioCeleste = {
	Skill = { Legs = true, Keys = { -- fecha as mãos uma sobre a outra: tudo desaba no meio
		{ 0.45, D(10, 8, V(10, 0, 0), V(-8, 0, 0), V(84, 0, 70), 10, -20) }, { 1, P(22, 12, V(-20, 0, 0), V(14, 0, 0), V(84, 34, 0), 60, V(58, -34, 0), 74, { rw = V(40, 0, 0), lw = V(-60, 0, 0) }), true },
		{ 1.45, P(20, 12, V(-16, 0, 0), V(10, 0, 0), V(80, 34, 0), 64, V(56, -34, 0), 78, { rw = V(40, 0, 0), lw = V(-60, 0, 0) }) } } },
	Ultimate = { Shake = 1.8, Legs = true, Keys = { -- desenha um círculo com as duas mãos e o empurra
		{ 0.4, P(14, 8, V(4, 0, 0), V(-4, 0, 0), V(160, 0, 20), 30, V(10, 0, -20), 40) }, { 0.8, P(20, 8, V(6, 0, 0), V(-4, 0, 0), V(40, 24, 0), 100, V(80, -24, 0), 100) },
		{ 1, P(26, 26, V(-24, 0, 0), V(18, 0, 0), V(104, 0, 4), 4, V(80, 0, -4), 4, { rw = V(-60, 0, 0), lw = V(-60, 0, 0) }), true }, { 1.7, P(26, 24, V(-20, 0, 0), V(14, 0, 0), V(100, 0, 8), 14, V(76, 0, -8), 14, { rw = V(-60, 0, 0), lw = V(-60, 0, 0) }) } } },
	DobraEstelar = { Legs = true, Keys = { -- gira o corpo e some; reaparece com o braço aberto
		{ 0.5, P(16, 0, V(-10, 60, 0), V(4, -40, 0), V(70, 60, 0), 60, V(40, -40, 0), 80, { root = V(0, 90, 0) }), true }, { 1, P(18, 14, V(4, -30, 0), V(-4, 26, 0), V(84, -30, 50), 6, V(-20, 0, -30), 30, { root = V(0, 0, 0), rw = V(-40, 0, 0) }), true },
		{ 1.3, P(14, 12, V(2, -26, 0), V(-2, 22, 0), V(66, -26, 46), 20, V(-16, 0, -26), 30) } } },
	EscudoEstelar = MOVES.AuraIniciante.EscudoKi,
}
MOVES.GuerraIndigo = { VooIndigo = MOVES.ImperadorChamas.AsasBrasa }
MOVES.RegenteCrepusculo = { MantoPenumbra = MOVES.CeifaLunar.EscudoLunar }

-- PUNHO INCANDESCENTE: recua o ombro até o fogo juntar e atravessa com o quadril inteiro
MOVES.ImperadorChamas.PunhoIncandescente = { Shake = 2, Legs = true, Keys = {
	{ 0.35, P(30, -8, V(6, -54, 0), V(-2, 46, 0), V(-44, 0, 26), 118, V(70, 20, 0), 24) },
	{ 0.86, P(36, -12, V(10, -62, 0), V(-4, 54, 0), V(-56, 0, 30), 124, V(78, 24, 0), 16) },
	{ 1, P(34, -38, V(-26, 50, 0), V(18, -42, 0), V(94, 4, 0), 0, V(-46, 0, -30), 60, { ahead = 0.7 }), true },
	{ 1.42, P(30, -34, V(-20, 44, 0), V(14, -36, 0), V(84, 4, 2), 12, V(-36, 0, -28), 60, { ahead = 0.6 }) } } }
-- CHUTE EXPLOSIVO: gira nas costas e a perna direita varre no alto
MOVES.ImperadorChamas.ChuteExplosivo = { Shake = 1.2, Legs = true, Keys = {
	{ 0.45, P(34, 10, V(-14, 60, 0), V(6, -50, 0), V(60, 40, 0), 80, V(40, -20, -30), 60, { root = V(0, 40, 0) }) },
	{ 0.75, P(18, 6, V(6, 40, 0), V(0, -30, 0), V(30, 0, 60), 40, V(20, 0, -70), 40, { root = V(0, 150, 0), rh = V(70, 0, 20), rk = 110, lh = V(6, 0, -4), lk = 14 }) },
	{ 1, P(8, 0, V(26, -20, 0), V(-14, 20, 0), V(-30, 0, 54), 20, V(40, 0, -80), 30, { root = V(16, 330, 14), up = 0.35, rh = V(104, 0, 26), rk = 4, lh = V(-6, 0, -4), lk = 10 }), true },
	{ 1.4, P(20, -14, V(4, -20, 0), V(0, 16, 0), V(10, 0, 40), 40, V(40, 0, -50), 50, { root = V(0, 350, 0) }) } } }
MOVES.InfinitoCeleste.Deslocamento = MOVES.InstintoSuperior.PassoPrateado

--------------------------------------------------------------------------------
-- CORAÇÃO SOMBRIO: curvado, solto, golpes curtos que explodem no fim
--------------------------------------------------------------------------------
MOVES.CoracaoSombrio = {
	CorteSombrio = { Legs = true, Keys = { -- a mão aberta rasga o ar de baixo para cima
		{ 0.6, P(36, 12, V(-26, -48, 0), V(20, 40, 0), V(-10, 0, 40), 40, V(40, 20, 0), 60) }, { 1, P(22, 26, V(6, 40, 0), V(-4, -34, 0), V(132, 20, 0), 6, V(-40, 0, -40), 30, { rw = V(-30, 0, 0), ahead = 0.3 }), true },
		{ 1.4, P(22, 24, V(4, 46, 0), V(-4, -38, 0), V(118, 30, 0), 20, V(-34, 0, -36), 36, { rw = V(-20, 0, 0) }) } } },
	ImpactoAmaldicoado = { Shake = 2, Legs = true, Keys = { -- agacha torto e o soco sai do quadril, curto
		{ 0.5, P(48, 16, V(-30, -56, 0), V(22, 48, 0), V(-34, 0, 18), 108, V(56, 34, 0), 60) },
		{ 1, P(38, -34, V(-22, 46, 0), V(18, -40, 0), V(86, 8, 0), 18, V(-50, 0, -26), 80, { ahead = 0.7 }), true },
		{ 1.12, P(40, -36, V(-28, 54, 0), V(22, -46, 0), V(92, 8, 0), 2, V(-54, 0, -26), 84, { ahead = 0.9 }), true },
		{ 1.5, P(34, -30, V(-20, 44, 0), V(14, -36, 0), V(74, 8, 0), 26, V(-40, 0, -24), 70, { ahead = 0.8 }) } } },
	Ruptura = { Shake = 3.4, Legs = true, Keys = { -- abraça a si mesmo, afunda, e abre tudo
		{ 0.4, D(40, 6, V(-40, 0, 0), V(-20, 0, 0), V(70, 60, 0), 120) }, { 0.88, D(58, 8, V(-56, 0, 0), V(-26, 0, 0), V(74, 66, 0), 128) },
		{ 1, D(18, 12, V(28, 0, 0), V(-34, 0, 0), V(20, 0, 96), 8, -50, { up = 0.4 }), true }, { 1.7, D(20, 12, V(22, 0, 0), V(-28, 0, 0), V(16, 0, 84), 18, -46) } } },
	PeleSombria = MOVES.BestaInterior.MantoBesta,
	AbracoNoite = MOVES.VazioCeleste.DobraEstelar,
	EclipseSombrio = MOVES.BestaInterior.EsferaBesta,
}

--------------------------------------------------------------------------------
-- LÂMINA DA VENTANIA: espadachim. A mão esquerda procura a bainha ou o cabo; o punho direito guia a lâmina
--------------------------------------------------------------------------------
MOVES.LaminaVentania = {
	CorteVeloz = { Legs = true, Keys = { -- saque: corpo baixo, mão na cintura, e o corte já passou
		{ 0.3, P(50, 20, V(-40, 50, 0), V(30, -40, 0), V(20, 66, 0), 70, V(-10, 20, -10), 60, { rw = V(0, -20, 0) }) },
		{ 0.62, P(44, 34, V(-34, -40, 0), V(24, 34, 0), V(88, -50, 40), 2, V(-40, 0, -40), 30, { rw = V(-22, 0, 0), ahead = 0.6 }), true },
		{ 1, P(46, 36, V(-36, -50, 0), V(26, 42, 0), V(76, -60, 52), 6, V(-44, 0, -40), 30, { rw = V(-22, 0, 0), ahead = 0.6 }) },
		{ 1.45, P(20, 14, V(-4, -20, 0), V(2, 18, 0), V(20, -10, 30), 30, V(0, 0, -12), 24) } } },
	InvestidaVento = { Legs = true, Keys = { -- estocada: a ponta na frente e o corpo atrás dela
		{ 0.2, P(40, -14, V(-16, -56, 0), V(8, 50, 0), V(66, -40, 20), 110, V(84, 30, 0), 10, { rw = V(20, 0, 0) }) },
		{ 0.4, P(16, 0, V(-22, 40, 0), V(24, -34, 0), V(94, 2, 0), 0, V(-60, 0, -30), 16, { root = V(-26, 0, 0), rw = V(-18, 0, 0), lh = V(50, 0, -4), lk = 60, rh = V(-34, 0, 4), rk = 16 }), true },
		{ 0.92, P(16, 0, V(-24, 44, 0), V(26, -38, 0), V(96, 2, 0), 0, V(-64, 0, -30), 14, { rw = V(-18, 0, 0), root = V(-28, 0, 0), lh = V(40, 0, -4), lk = 50, rh = V(-40, 0, 4), rk = 12 }) },
		{ 1.05, P(40, 34, V(-22, 40, 0), V(16, -34, 0), V(92, 4, 0), 4, V(-44, 0, -34), 30, { rw = V(-20, 0, 0), ahead = 0.4 }), true }, { 1.45, P(26, 20, V(-10, 20, 0), V(6, -16, 0), V(60, 10, 4), 40, V(-10, 0, -20), 40) } } },
	OndaLamina = { Shake = 2, Legs = true, Keys = { -- as duas mãos no cabo, a espada atrás da cabeça, e desce
		{ 0.4, P(26, 14, V(6, -30, 0), V(0, 24, 0), V(120, -10, 20), 100, V(96, 40, 0), 90, { rw = V(40, 0, 0) }) },
		{ 0.86, P(12, 16, V(22, -10, 0), V(8, 8, 0), V(178, 6, 6), 80, V(172, -16, 0), 88, { rw = V(54, 0, 0), up = 0.3 }) },
		{ 1, P(46, 34, V(-46, 6, 0), V(34, 0, 0), V(54, 10, 0), 2, V(52, 26, 0), 14, { rw = V(30, 0, 0), ahead = 0.7 }), true },
		{ 1.7, P(42, 32, V(-40, 6, 0), V(30, 0, 0), V(46, 10, 0), 10, V(44, 26, 0), 22, { rw = V(32, 0, 0), ahead = 0.6 }) } } },
	ReflexoAco = { Keys = { -- a lâmina deitada na frente dos olhos
		{ 1, P(24, 22, V(-6, -26, 0), V(2, 24, 0), V(96, 30, 10), 76, V(84, 30, 0), 60, { rw = V(0, -60, 0) }), true },
		{ 2, P(26, 22, V(-8, -30, 0), V(2, 28, 0), V(94, 32, 10), 80, V(82, 32, 0), 64, { rw = V(0, -60, 0) }) } } },
}
MOVES.LaminaVentania.TresVentos = MOVES.LaminaVentania.CorteVeloz
MOVES.LaminaVentania.PassoSemSom = MOVES.InstintoSuperior.PassoPrateado
MOVES.LaminaVentania.HorizontePartido = MOVES.LaminaVentania.OndaLamina

-- especiais do Despertar: a animação do golpe mais parecido, no tempo da habilidade nova
for power, list in pairs({
	AuraIniciante = { PassoKi = MOVES.InstintoSuperior.PassoPrateado, ColunaKi = MOVES.ChamaAzul.PilarAzul, EstrelaKi = MOVES.EnergiaDestruidora.EsferaRuina },
	ChamaAzul = { VooCeruleo = MOVES.ChamaAzul.SaltoCeruleo, SoproAzul = MOVES.ChamaAzul.Ultimate, SolAzul = MOVES.ImperadorChamas.Supernova },
	RelampagoRoxo = { CadeiaVioleta = MOVES.SenhorTrovao.FaiscaCadeia, RelampagoVivo = MOVES.SenhorTrovao.PassoRelampago, LancaVioleta = MOVES.RelampagoRoxo.Ultimate, CeuRachado = MOVES.SenhorTrovao.JulgamentoCeu },
	InstintoSuperior = { PalmaVazia = MOVES.InstintoSuperior.Skill, SemRastro = MOVES.InstintoSuperior.PassoPrateado, SilencioPrata = MOVES.InstintoSuperior.Ultimate },
	EnergiaDestruidora = { AriteCarmesim = MOVES.EnergiaDestruidora.InvestidaCarmesim, CampoRuina = MOVES.EnergiaDestruidora.Skill, FimCarmesim = MOVES.EnergiaDestruidora.EsferaRuina },
	VazioCeleste = { BuracoMinhoca = MOVES.VazioCeleste.DobraEstelar, ColisaoGalaxias = MOVES.VazioCeleste.Ultimate },
	ImperadorChamas = { CometaIgneo = MOVES.ImperadorChamas.ArranqueIgneo, SoproInferno = MOVES.ChamaAzul.Ultimate },
	ZeroAbsoluto = { Avalanche = MOVES.ZeroAbsoluto.TrilhaGlacial, SoproPolar = MOVES.ChamaAzul.Ultimate, InvernoEterno = MOVES.ZeroAbsoluto.CampoCongelante },
	SenhorTrovao = { TeiaTrovao = MOVES.SenhorTrovao.FaiscaCadeia, CorpoTrovao = MOVES.SenhorTrovao.PassoRelampago, MarteloTrovao = MOVES.RelampagoRoxo.Skill },
	BestaInterior = { BoteFera = MOVES.BestaInterior.InvestidaBesta, UivoRubro = MOVES.BestaInterior.RugidoBesta, LuaDevorada = MOVES.BestaInterior.EsferaBesta },
}) do
	for id, move in pairs(list) do
		MOVES[power][id] = move
	end
end

-- DESPERTAR (todos): encolhe segurando a energia e a solta com o corpo inteiro
-- Gear 5: 1 = a cena inteira (GameConfig.Awakening.Gear5Scene); os momentos são os mesmos do CenaGear5
local BALL = D(120, 0, V(-62, 0, 0), V(-30, 0, 0), V(92, -20, 10), 100, 0, { up = 11 })
local GEAR_RISE: Move = { Legs = true, Shake = 0.4, Back = 0.4, Keys = {
	{ 0.05, D(30, 10, V(-16, 0, 0), V(-10, 0, 0), V(-20, 0, 34), 30) },
	{ 0.155, D(74, 14, V(-40, 0, 0), V(16, 0, 0), V(-46, 0, 30), 24, 0, { up = -0.5 }) },
	{ 0.2, D(4, 6, V(12, 0, 0), V(20, 0, 0), V(168, 0, 10), 8, 0, { up = 5 }), true },
	{ 0.285, D(14, 18, V(8, 0, 0), V(6, 0, 0), V(150, 0, 30), 20, 0, { up = 11 }) },
	{ 0.33, BALL }, { 0.43, BALL },
	{ 0.45, D(12, 34, V(20, 0, 0), V(18, 0, 0), V(96, 0, 82), 6, 0, { up = 11.4 }), true },
	{ 0.56, D(18, 30, V(12, 10, 0), V(8, 0, 0), V(104, 0, 74), 12, 0, { up = 11 }) },
	{ 0.6, D(66, 10, V(-30, 0, 0), V(20, 0, 0), V(150, 0, 24), 30, 0, { up = 10 }) },
	{ 0.643, D(80, 22, V(-34, 0, 0), V(20, 0, 0), V(24, 0, 58), 20, 0, { up = -0.6 }), true },
	{ 0.69, D(14, 20, V(10, 16, 0), V(4, 0, 0), V(120, 0, 50), 16, 0, { up = 3.2 }) },
	{ 0.743, D(52, 16, V(-20, 0, 0), V(10, 0, 0), V(20, 0, 44), 24, 0, { up = -0.3 }), true },
	{ 0.78, D(12, 14, V(8, -14, 0), V(4, 0, 0), V(80, 0, 54), 20, 0, { up = 1.4 }) },
	{ 0.814, D(36, 12, V(-12, 0, 0), V(6, 0, 0), V(20, 0, 34), 24) },
	{ 0.886, P(16, 20, V(10, -18, 0), V(4, 16, 0), V(158, 0, 26), 14, V(-24, 0, -40), 74), true },
	{ 1, P(14, 20, V(8, -16, 0), V(4, 14, 0), V(152, 0, 24), 18, V(-22, 0, -38), 76) },
} }

local AWAKEN: Move = { Shake = 2.6, Legs = true, Back = 0.5, Keys = {
	{ 0.6, D(50, 6, V(-50, 0, 0), V(-14, 0, 0), V(46, 36, 0), 120) }, { 1, D(18, 10, V(26, 0, 0), V(-26, 0, 0), V(-30, 0, 62), 26, -20, { up = 0.6 }), true },
	{ 1.6, D(20, 10, V(22, 0, 0), V(-24, 0, 0), V(-26, 0, 56), 34, -20, { up = 0.2 }) } } }

--------------------------------------------------------------------------------
-- GOLPES EM SEQUÊNCIA: um braço para cada tiro ou raio, montados na hora com o número de golpes do PowerConfig
--------------------------------------------------------------------------------
-- { braço recolhido, braço solto, tronco }: cada elemento joga de um jeito
local THROW: { [string]: { any } } = {
	BalaFogo = { V(-30, 0, 20), 110, V(94, 0, 0), 4, -20, 44, -60 }, -- direto, de baixo do ombro
	LancasGelo = { V(140, 0, 36), 96, V(84, 0, 4), 4, -26, 38, 10 }, -- por cima, como quem lança um dardo
}
local function throws(id: string, hits: number, interval: number): Move
	local w = THROW[id]
	local keys: { Key } = {}
	for i = 1, hits do
		local right = i % 2 == 1
		local s = if right then 1 else -1
		local cocked, ce = w[1] :: Vector3, w[2] :: number
		local out, oe = w[3] :: Vector3, w[4] :: number
		local function pose(turn: number, a: Vector3, ae: number, b: Vector3, be: number, wrist: number): Pose
			local A, B = V(a.X, a.Y * s, a.Z * s), V(b.X, -b.Y * s, -b.Z * s)
			local m: More = if right then { rw = V(wrist, 0, 0) } else { lw = V(wrist, 0, 0) }
			return if right then P(22, -18 * s, V(w[5] :: number, turn * s, 0), V(12, -turn * 0.85 * s, 0), A, ae, B, be, m) else P(22, -18 * s, V(w[5] :: number, turn * s, 0), V(12, -turn * 0.85 * s, 0), B, be, A, ae, m)
		end
		if i == 1 then
			table.insert(keys, { 0.6, pose(-(w[6] :: number) * 0.8, cocked, ce, V(40, 0, 10), 70, 0) })
		end
		table.insert(keys, { 1 + (i - 1) * interval, pose(w[6] :: number, out, oe, cocked, ce, w[7] :: number), true })
	end
	local last = keys[#keys]
	table.insert(keys, { (last[1] :: number) + 0.22, last[2] })
	return { Keys = keys, Legs = false }
end
-- chama a chuva do céu: o braço sobe na carga e desce a cada raio, trocando de lado, como um maestro
local function conduct(hits: number, interval: number): Move
	local keys: { Key } = { { 0.7, D(8, 8, V(12, 0, 0), V(16, 0, 0), V(168, 0, 20), 16, -30) } }
	for i = 1, hits do
		local r = i % 2 == 1
		local down, high = V(74, 0, 24), V(156, 0, 26)
		table.insert(keys, { 1 + (i - 1) * interval, P(18, if r then -14 else 14, V(-12, if r then 20 else -20, 0), V(10, if r then -14 else 14, 0), if r then down else high, if r then 6 else 40,
			if r then V(high.X, 0, -high.Z) else V(down.X, 0, -down.Z), if r then 40 else 6), i == 1 })
	end
	table.insert(keys, { 1 + hits * interval + 0.12, D(26, 12, V(-24, 0, 0), V(18, 0, 0), V(50, 0, 30), 10, -30), true })
	return { Keys = keys, Shake = 1.2 }
end

-- espada: estocada, corte de volta e corte de cima, repetidos no ritmo da habilidade (a sequência de cliques usa as mesmas)
PosePoderes.Flurry = {
	P(28, 26, V(-16, 40, 0), V(8, -34, 0), V(92, 6, 0), 2, V(-30, 0, -30), 50, { rw = V(18, 0, 0), ahead = 0.5 }),
	P(28, 20, V(-10, -30, 0), V(6, 26, 0), V(104, -40, 34), 16, V(-20, 0, -30), 50, { rw = V(20, 0, 0) }),
	P(30, 24, V(-20, 46, 0), V(10, -40, 0), V(70, 50, 0), 10, V(-30, 0, -30), 46, { rw = V(-10, 0, 0), ahead = 0.4 }),
}
local function blades(hits: number, interval: number): Move
	local keys: { Key } = { { 0.7, P(34, 16, V(-14, 50, 0), V(8, -42, 0), V(70, 66, 0), 60, V(-10, 0, -20), 50, { rw = V(20, 0, 0) }) } }
	for i = 1, hits do
		table.insert(keys, { 1 + (i - 1) * interval, PosePoderes.Flurry[(i - 1) % 3 + 1], true })
	end
	table.insert(keys, { 1 + hits * interval + 0.1, P(28, -26, V(-10, -44, 0), V(6, 38, 0), V(88, -54, 40), 4, V(-34, 0, -40), 30, { rw = V(-22, 0, 0), ahead = 0.4 }), true })
	table.insert(keys, { 1 + hits * interval + 0.4, P(24, -22, V(-6, -52, 0), V(4, 44, 0), V(76, -60, 50), 20, V(-26, 0, -34), 40, { rw = V(-22, 0, 0), ahead = 0.4 }) })
	return { Keys = keys, Legs = true }
end

-- LUFFY NO DESPERTAR: os momentos são os mesmos do CenaPunho (1 = o soco sai no Z; 1 = a batida no V)
local PUNHO: { [string]: Move } = {
	MolaRubraAltaZ = { Shake = 0.6, Legs = true, Back = 0.3, Keys = {
		{ 0.5, P(28, 26, V(-6, -44, 0), V(2, 38, 0), V(-80, 0, 26), 4, V(74, 0, -8), 36) },
		{ 1, P(30, 32, V(-20, 40, 0), V(6, -34, 0), V(94, 0, 0), 0, V(-54, 0, -22), 50), true }, { 1.42, P(28, 30, V(-16, 36, 0), V(4, -30, 0), V(92, 0, 0), 2, V(-50, 0, -20), 46) },
		{ 1.56, D(66, 8, V(-34, 0, 0), V(14, 0, 0), V(40, 0, 16), 40, 0, { up = -0.4 }) },
		{ 1.8, P(20, 30, V(26, -14, 0), V(-4, 10, 0), V(196, 0, 8), 6, V(60, 0, -46), 20, { up = 8 }) },
		{ 2, P(48, 22, V(-54, 26, 0), V(24, -14, 0), V(58, 0, 0), 0, V(-46, 0, -40), 30, { up = 8.4 }), true }, { 2.36, P(40, 20, V(-46, 22, 0), V(22, -12, 0), V(56, 0, 0), 2, V(-40, 0, -36), 30, { up = 7 }) },
		{ 2.62, D(52, 14, V(-24, 0, 0), V(8, 0, 0), V(20, 0, 40), 26, 0, { up = -0.3 }) },
	} },
	MolaRubraAltaV = { Shake = 0.5, Legs = true, Back = 0.3, Keys = {
		{ 0.045, D(74, 14, V(-42, 0, 0), V(18, 0, 0), V(-52, 0, 28), 20, 0, { up = -0.5 }) }, { 0.07, D(2, 4, V(14, 0, 0), V(24, 0, 0), V(172, 0, 8), 4, 0, { up = 3 }), true },
		{ 0.19, D(12, 16, V(6, 0, 0), V(6, 0, 0), V(150, 0, 26), 16, 0, { up = 26 }) },
		{ 0.215, D(36, 12, V(-34, 0, 0), V(-8, 0, 0), V(64, 30, 0), 74, 0, { up = 26 }) }, { 0.325, D(40, 10, V(-40, 0, 0), V(-4, 0, 0), V(66, 34, 0), 84, 0, { up = 26 }) },
		{ 0.36, D(6, 10, V(26, 0, 0), V(26, 0, 0), V(-30, 0, 66), 10, 0, { up = 26.4 }), true }, { 0.44, D(10, 16, V(18, 0, 0), V(20, 0, 0), V(-24, 0, 74), 12, 0, { up = 26 }) },
		{ 0.5, P(26, 34, V(10, -46, 0), V(2, 40, 0), V(-64, 0, 40), 4, V(86, 0, -10), 14, { up = 26 }) }, { 0.6, P(30, 36, V(16, -48, 0), V(4, 42, 0), V(-120, 0, 40), 4, V(92, 0, -8), 8, { up = 26.2 }) },
		{ 0.82, P(34, 40, V(22, -46, 0), V(0, 40, 0), V(-168, 0, 26), 2, V(98, 0, -6), 6, { up = 26.6 }) }, { 0.86, P(40, 46, V(32, -54, 0), V(-6, 46, 0), V(-176, 0, 30), 2, V(104, 0, -10), 10, { up = 27.4 }) },
		{ 0.93, P(30, 34, V(-10, 6, 0), V(6, -4, 0), V(150, 0, 6), 2, V(10, 0, -40), 30, { up = 26 }) }, { 1, P(46, 26, V(-58, 34, 0), V(26, -20, 0), V(62, 0, 0), 0, V(-60, 0, -44), 26, { up = 23 }), true },
		{ 1.8, P(40, 24, V(-52, 30, 0), V(24, -18, 0), V(60, 0, 0), 0, V(-54, 0, -40), 28, { up = 22 }) }, { 2.12, D(60, 0, V(-40, 0, 0), V(-10, 0, 0), V(70, 0, 20), 70, 0, { up = 15 }) },
		{ 2.4, D(70, 16, V(-34, 0, 0), V(18, 0, 0), V(16, 0, 50), 22, 0, { up = -0.5 }) },
	} },
}
local BUILT: { [string]: (Info) -> Move } = {
	BalaFogo = function(i) return throws("BalaFogo", i.Hits or 3, i.Interval or 0.14) end,
	DancaLaminas = function(i) return blades(i.Hits or 8, i.Interval or 0.11) end,
	JardimLaminas = function(i) return blades(i.Hits or 14, i.Interval or 0.08) end,
	LancasGelo = function(i) return throws("LancasGelo", i.Hits or 4, i.Interval or 0.11) end,
	ChuvaLancas = function(i) return throws("LancasGelo", i.Hits or 6, i.Interval or 0.08) end,
	RajadaKi = function(i) return throws("BalaFogo", i.Hits or 4, i.Interval or 0.11) end,
	FogosFatuos = function(i) return throws("BalaFogo", i.Hits or 5, i.Interval or 0.1) end,
	RajadaRuina = function(i) return throws("BalaFogo", i.Hits or 4, i.Interval or 0.12) end,
	PoeiraEstelar = function(i) return throws("LancasGelo", i.Hits or 6, i.Interval or 0.08) end,
	LuasNegras = function(i) return throws("BalaFogo", i.Hits or 4, i.Interval or 0.1) end,
	ChuvaCometas = function(i) return conduct(i.Hits or 14, i.Interval or 0.1) end,
	TempestadeFinal = function(i) return conduct(i.Hits or 18, i.Interval or 0.11) end,
	ChuvaRaios = function(i) return conduct(i.Hits or 8, i.Interval or 0.13) end,
	RaiosVioleta = function(i) return conduct(i.Hits or 6, i.Interval or 0.14) end,
	ChuvaEstelar = function(i) return conduct(i.Hits or 9, i.Interval or 0.12) end,
}

--------------------------------------------------------------------------------
-- USO
--------------------------------------------------------------------------------
local SHORT = 0.1 -- golpe sem preparação: tempo mínimo para o corpo chegar na pose

-- devolve a pose de cada segundo e a duração; nil se este golpe não tem animação aqui
function PosePoderes.get(powerId: string, id: string, cast: number, info: Info?): (((t: number) -> Pose)?, number, boolean)
	local data: Info = info or {}
	if id == "CemGolpes" or id == "MilGolpes" or id == "SequenciaDestrutiva" or id == "FomeSombria" or id == "GarrasLoucas" then -- a rajada de socos do combate, no ritmo do golpe
		local step = data.Interval or 0.09
		local total = cast + (data.Hits or 10) * step
		return function(t: number): Pose
			return if t < cast then HeroPose.barrage(1, 0, 1.2) else HeroPose.barrage(math.floor((t - cast) / step) + 1, (t - cast) % step / step, 1.4)
		end, total + 0.1, false
	end
	if id == "ArcoVoltaicoBaseX" then -- sinais de mão, ar para dentro e o sopro
		local steps, close = HeroPose.fireSeals(cast)
		return function(t: number): Pose
			return HeroPose.katon(t, steps, close, cast, cast + 0.35)
		end, cast + 0.7, true
	elseif id == "ParalaxeAltaC" then
		return function(t: number): Pose
			return HeroPose.void(if t < cast then t / cast else 1 + (t - cast))
		end, cast + 1, true
	elseif id == "ArcoVoltaicoAltaV" then
		return function(t: number): Pose -- a mão sobe para o céu, fica lá a cena inteira e desce junto com o Kirin
			return HeroPose.storm(t, 1.4, cast)
		end, cast + 0.9, true
	end
	local move = if id=="Awaken" and powerId=="MolaRubra" then GEAR_RISE elseif id == "Awaken" then AWAKEN elseif PUNHO[id] then PUNHO[id] elseif BUILT[id] then BUILT[id](data) else MOVES[powerId] and MOVES[powerId][id]
	if type(move) == "function" then -- golpes em sequência dos lutadores
		move = (move :: any)(data)
	end
	if not move then
		return nil, 0, false
	end
	local wait = math.max(cast, SHORT)
	local keys = {}
	for i, key in ipairs(move.Keys) do
		local at = key[1] :: number
		PoseChao.seat(key[2])
		keys[i] = { At = if at <= 1 then at * wait else wait + at - 1, Pose = key[2], Cut = key[3] == true }
	end
	local shake, back = move.Shake or 0, move.Back or 0.32
	local pose: Pose = {}
	local total = keys[#keys].At + back
	return function(t: number): Pose
		LegiaoPoses.sample(keys, t, REST, back, pose)
		if shake > 0 and t < wait then -- esforço: treme cada vez mais até soltar
			local k = shake * (t / wait) ^ 2
			local a, b = sin(t * 83) * k, sin(t * 97 + 1) * k
			pose.RightShoulder += V(a, 0, b * 0.5)
			pose.LeftShoulder += V(b, 0, a * 0.5)
			pose.Waist += V(a * 0.3, b * 0.3, 0)
		end
		return pose
	end, total, move.Legs == true
end

-- toca a animação do golpe. false = não há animação para ele ou o avatar é R6 (quem chama usa a antiga)
-- golpes com animação própria do dono do jogo (GolpePack): já traz a soltura no CastTime da habilidade
local CLIPES: { [string]: string } = { ZeniteBaseV = "Kamehameha", ZeniteAltaZ = "KamehamehaRapido",
	RupturaBaseZ = "SukunaDesmantelar", RupturaBaseX = "SukunaCleave", RupturaBaseC = "SukunaComboLento", RupturaAltaZ = "SukunaCleaveRapido", RupturaAltaX = "SukunaCombo", -- as do Sukuna: SukunaPack
	UmbralAltaZ = "IchigoGetsuga", UmbralBaseX = "ZangetsuGiro", UmbralAltaX = "IchigoScream", UmbralAltaV = "IchigoCero" } -- as do Ichigo: IchigoPack e ZangetsuPack
function PosePoderes.play(model: Model?, powerId: string, id: string, cast: number, info: Info?): boolean
	if CLIPES[id] and HeroMoves.clip(model, CLIPES[id], nil, true, PRIORITY.Habilidade) then
		return true
	end
	local sample, total, legs = PosePoderes.get(powerId, id, cast, info)
	if not sample or not HeroMoves.play(model, sample, total, legs) then
		return false
	end
	local power = GameConfig.getPower(powerId)
	if power and id ~= "Awaken" then
		RastroMaos.play(model, (GameConfig.cores(power, model ~= nil and string.find(id, "Base") == nil)), math.min(total, cast + 0.6, 6)) -- a mão risca o ar na cor do poder
	end
	return true
end

return PosePoderes
