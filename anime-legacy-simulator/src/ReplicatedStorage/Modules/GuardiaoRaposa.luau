--!strict
-- GuardiaoRaposa (ModuleScript) — ReplicatedStorage > Modules > GuardiaoRaposa
-- O corpo da Kurama dourada (SeaMeshes/Kurama*), a forma gigante do Modo Rikudou: quadril, tronco, cabeça, mandíbula, braço, antebraço, mão, garras, coxa, canela, pé e nove caudas
-- de seis gomos. Parada e nos golpes ela fica de pé, como no arquivo do dono do jogo; para andar ela desce e vai nas quatro patas, e se levanta de novo quando para.
-- Cada pata fica pregada no chão enquanto o corpo passa por cima dela (Passadas); o tronco, os braços, a cabeça e as caudas vão por molas,
-- cada parte um pouco depois da outra; nas caudas uma onda nasce na base e chega na ponta por último. Só conta, no CLIENTE; quem desenha é o GuardiaoDono.
-- Medidas do modelo (tools/fauna/kurama_dono.py): frente = -Z, D = lado direito dela = +X.

local Passadas = require(script.Parent:WaitForChild("Passadas"))
local J = require(script.Parent:WaitForChild("KuramaJuntas")) :: { [string]: Vector3 }
local V, CF = Vector3.new, CFrame.new
local ZERO, UP = Vector3.zero, Vector3.yAxis
local rad, sin, cos, clamp, exp = math.rad, math.sin, math.cos, math.clamp, math.exp
local TAU = math.pi * 2

local GuardiaoRaposa = {}
local LONGER = V(0, 1.5, 0) -- o quanto o corpo foi esticado (kurama_dono.py, LONGER): ombros, braços e cabeça sobem isto
GuardiaoRaposa.Mouth = V(0.15, 8.35, -4.7) + LONGER -- na frente da boca, onde a Bijudama se junta

-- um momento de um golpe. hip = lugar do quadril; pelvis, body e head = giros; D e E = onde fica cada pulso (medido no tronco); RD e RE = giro da mão; grip = garras fechadas (D, E, 0);
-- jaw = abertura da boca; tails = (para cima e para a frente, abertas em leque, força da onda)
type Pose = { hip: Vector3?, pelvis: Vector3?, body: Vector3?, head: Vector3?, jaw: Vector3?, D: Vector3?, E: Vector3?, RD: Vector3?, RE: Vector3?, grip: Vector3?, tails: Vector3? }
type Key = { t: number, pose: Pose, power: number? } -- t em frações do tempo da batida; power > 1 = chega acelerando
export type Body = { bones: { [string]: CFrame }, landed: { Vector3 }, gesture: (name: string, hit: number) -> (), step: (at: CFrame, dt: number, now: number) -> CFrame, jolt: (power: number) -> () }

local HAND = { D = V(3.75, 6.5, -3), E = V(-3.75, 6.5, -3) } -- de pé: os braços caem na frente do corpo, dobrados, com as garras prontas
-- NAS QUATRO PATAS: quanto o quadril e o tronco se deitam (graus), para onde o quadril vai e onde cada pata descansa no chão
local LEAN, STOOP, SINK = -30, -70, V(0, -1.05, 2.1)
local BACK, FRONT = V(2.75, 0, 2.3), V(2.5, 0, -3)
local WRIST = { D = 2.3, E = 1.94 } -- altura do pulso com os dedos apoiados no chão, como pata de raposa
-- giro que deita a mão: a palma vira para baixo e os dedos para a frente, um pouco inclinados (as duas mãos do arquivo estão em poses diferentes)
local function frame(fingers: Vector3, palm: Vector3): CFrame
	local back = -fingers.Unit
	local up = -(palm - fingers.Unit * palm:Dot(fingers.Unit)).Unit
	return CFrame.fromMatrix(ZERO, up:Cross(back), up, back)
end
local FLATHAND = {
	D = frame(V(0.1, -1.4, -1), V(0, -1, 0)) * frame(V(1.4, -0.48, -1.59), V(-0.67, 0.11, -0.73)):Inverse(),
	E = frame(V(-0.1, -1.4, -1), V(0, -1, 0)) * frame(V(-1.4, -0.19, -0.53), V(0.39, 0.12, -0.91)):Inverse(),
}
local function mirror(p: Pose): Pose -- o mesmo momento com o outro lado do corpo
	local function flip(v: Vector3?): Vector3?
		return if v then V(-v.X, v.Y, v.Z) else nil
	end
	local function spin(v: Vector3?): Vector3?
		return if v then V(v.X, -v.Y, -v.Z) else nil
	end
	return { hip = flip(p.hip), pelvis = spin(p.pelvis), body = spin(p.body), head = spin(p.head), jaw = p.jaw, D = flip(p.E), E = flip(p.D), RD = spin(p.RE), RE = spin(p.RD), grip = if p.grip then V(p.grip.Y, p.grip.X, 0) else nil, tails = p.tails }
end
local function other(keys: { Key }): { Key }
	local out = {}
	for i, k in ipairs(keys) do
		out[i] = { t = k.t, power = k.power, pose = mirror(k.pose) }
	end
	return out
end
local RAKE: { Key } = { -- ergue a garra atrás da cabeça e rasga de cima até o outro lado
	{ t = 0.6, pose = { hip = V(0.3, 0.1, 0.5), pelvis = V(4, -12, 0), body = V(10, -26, -6), head = V(-4, 32, 0), jaw = V(4, 0, 0), D = V(5.4, 12.4, 0.8), E = V(-5.2, 6.6, -3.4), RD = V(0, -20, 30), grip = V(-22, 10, 0), tails = V(-3, 6, 1) } },
	{ t = 1, power = 2.4, pose = { hip = V(-0.4, -0.8, -1.3), pelvis = V(-8, 12, 0), body = V(-24, 30, 6), head = V(18, -34, 0), jaw = V(12, 0, 0), D = V(0.2, 5.2, -5.2), E = V(-6.4, 7.2, 1), RD = V(0, 30, -10), grip = V(34, -10, 0), tails = V(3, -3, 1.5) } },
	{ t = 1.35, pose = { hip = V(-0.5, -0.9, -1.3), pelvis = V(-9, 16, 0), body = V(-26, 40, 8), head = V(20, -44, 0), jaw = V(6, 0, 0), D = V(-1.4, 4.6, -4.4), E = V(-6.6, 7, 1.2), RD = V(0, 34, -14), grip = V(40, -6, 0), tails = V(2, -2, 1.4) } }, { t = 2.5, pose = {} } }
local UPPER: { Key } = { -- junta a garra embaixo e sobe rasgando
	{ t = 0.55, pose = { hip = V(0.3, -1, 0.4), pelvis = V(-6, -14, 0), body = V(-14, -30, 6), head = V(12, 34, 0), D = V(5.8, 4.4, 0.6), E = V(-5.4, 7.8, -2.8), RD = V(0, -24, -20), grip = V(-16, 6, 0), tails = V(1, -2, 1) } },
	{ t = 1, power = 2, pose = { hip = V(-0.3, 0.2, -1.2), pelvis = V(2, 12, 0), body = V(6, 28, -8), head = V(-4, -26, 0), jaw = V(12, 0, 0), D = V(3, 10.4, -4.8), E = V(-6.3, 6.2, 1.4), RD = V(0, 16, 26), grip = V(30, -14, 0), tails = V(-4, 4, 1.4) } },
	{ t = 1.4, pose = { hip = V(-0.3, 0.4, -1.2), pelvis = V(4, 16, 0), body = V(12, 34, -10), head = V(-8, -32, 0), jaw = V(8, 0, 0), D = V(1.8, 12, -3.6), E = V(-6.4, 6, 1.6), RD = V(0, 20, 30), grip = V(34, -14, 0), tails = V(-3, 4, 1.3) } }, { t = 2.5, pose = {} } }
local MOVES: { [string]: { Key } } = {
	D = RAKE, E = other(RAKE), D2 = UPPER, E2 = other(UPPER),
	Dois = { -- as duas garras do alto até o chão
		{ t = 0.6, pose = { hip = V(0, 0.3, 0.6), pelvis = V(8, 0, 0), body = V(20, 0, 0), head = V(-10, 0, 0), jaw = V(10, 0, 0), D = V(4.6, 13, 0.4), E = V(-4.6, 13, 0.4), grip = V(-20, -20, 0), tails = V(-4, 6, 1) } },
		{ t = 1, power = 2.6, pose = { hip = V(0, -1.3, -1.3), pelvis = V(-14, 0, 0), body = V(-38, 0, 0), head = V(34, 0, 0), jaw = V(14, 0, 0), D = V(2.4, 4.8, -5.2), E = V(-2.4, 4.8, -5.2), grip = V(34, 34, 0), tails = V(5, 0, 1.6) } },
		{ t = 1.6, pose = { hip = V(0, -1.4, -1.3), pelvis = V(-14, 0, 0), body = V(-40, 0, 0), head = V(34, 0, 0), D = V(2.4, 4.6, -5.2), E = V(-2.4, 4.6, -5.2), grip = V(36, 36, 0), tails = V(4, 0, 1.3) } }, { t = 2.8, pose = {} } },
	Caudas = { -- as nove caudas passam por cima dos ombros e cravam na frente
		{ t = 0.5, pose = { hip = V(0, -0.5, 0.3), pelvis = V(6, 0, 0), body = V(6, 0, 0), head = V(4, 0, 0), D = V(6.2, 6, 0.2), E = V(-6.2, 6, 0.2), grip = V(-14, -14, 0), tails = V(-6, 9, 1.2) } },
		{ t = 1, power = 1.8, pose = { hip = V(0, -1.1, -0.8), pelvis = V(-10, 0, 0), body = V(-22, 0, 0), head = V(20, 0, 0), jaw = V(12, 0, 0), D = V(5.4, 5, -2.8), E = V(-5.4, 5, -2.8), tails = V(22, -16, 0.6) } },
		{ t = 2.6, pose = { hip = V(0, -1.1, -0.8), pelvis = V(-10, 0, 0), body = V(-20, 0, 0), head = V(18, 0, 0), jaw = V(8, 0, 0), D = V(5.4, 5, -2.8), E = V(-5.4, 5, -2.8), tails = V(20, -13, 2.4) } }, { t = 4.2, pose = {} } },
	Bijudama = { -- joga a cabeça para trás, junta a esfera na boca com as caudas apontadas para ela e dispara
		{ t = 0.22, pose = { hip = V(0, -0.4, 0.4), pelvis = V(4, 0, 0), body = V(12, 0, 0), head = V(12, 0, 0), jaw = V(16, 0, 0), D = V(4.4, 5.2, -2.2), E = V(-4.4, 5.2, -2.2), grip = V(-20, -20, 0), tails = V(4, 7, 1) } },
		{ t = 0.88, pose = { hip = V(0, -0.7, 0.6), pelvis = V(5, 0, 0), body = V(14, 0, 0), head = V(6, 0, 0), jaw = V(20, 0, 0), D = V(4.4, 4.8, -2), E = V(-4.4, 4.8, -2), grip = V(20, 20, 0), tails = V(8, 5, 0.6) } },
		{ t = 1, power = 2, pose = { hip = V(0, -0.9, -1.2), pelvis = V(-8, 0, 0), body = V(-20, 0, 0), head = V(16, 0, 0), jaw = V(22, 0, 0), D = V(4.9, 5, -0.4), E = V(-4.9, 5, -0.4), grip = V(-20, -20, 0), tails = V(-6, 8, 1.8) } },
		{ t = 1.3, pose = { hip = V(0, -0.6, 0.5), pelvis = V(2, 0, 0), body = V(-8, 0, 0), head = V(8, 0, 0), jaw = V(14, 0, 0), D = V(4.6, 5.2, -1.4), E = V(-4.6, 5.2, -1.4), tails = V(-3, 5, 1.6) } }, { t = 1.9, pose = {} } },
	Carrega = { -- enquanto a Bijudama é segurada: finca as patas, abre a boca e aponta as nove caudas para a esfera
		{ t = 0.5, pose = { hip = V(0, -0.7, 0.4), pelvis = V(4, 0, 0), body = V(2, 0, 0), head = V(6, 0, 0), jaw = V(20, 0, 0), D = V(4.4, 5, -2.2), E = V(-4.4, 5, -2.2), grip = V(-16, -16, 0), tails = V(6, 6, 0.8) } },
		{ t = 3, pose = { hip = V(0, -1.1, 0.8), pelvis = V(6, 0, 0), body = V(4, 0, 0), head = V(4, 0, 0), jaw = V(24, 0, 0), D = V(4.6, 4.6, -2), E = V(-4.6, 4.6, -2), grip = V(24, 24, 0), tails = V(9, 4, 1.4) } },
		{ t = 6.2, pose = { hip = V(0, -1.1, 0.8), pelvis = V(6, 0, 0), body = V(4, 0, 0), head = V(4, 0, 0), jaw = V(24, 0, 0), D = V(4.6, 4.6, -2), E = V(-4.6, 4.6, -2), grip = V(24, 24, 0), tails = V(9, 4, 1.4) } }, { t = 6.6, pose = {} } },
	Solta = { { t = 0.5, pose = {} } }, -- desistiu
	Chegada = { -- nasce encolhida, com as caudas em volta do corpo; abre tudo de uma vez e ruge
		{ t = 0.01, pose = { hip = V(0, -1.6, 0.2), pelvis = V(-14, 0, 0), body = V(-44, 0, 0), head = V(-16, 0, 0), D = V(3, 6, -4.6), E = V(-3, 6, -4.6), grip = V(30, 30, 0), tails = V(15, -7, 0.2) } },
		{ t = 0.66, pose = { hip = V(0, -1.6, 0.2), pelvis = V(-14, 0, 0), body = V(-44, 0, 0), head = V(-16, 0, 0), D = V(3, 6, -4.6), E = V(-3, 6, -4.6), grip = V(30, 30, 0), tails = V(15, -7, 0.2) } },
		{ t = 1, power = 1.6, pose = { hip = V(0, 0.2, 0), pelvis = V(4, 0, 0), body = V(16, 0, 0), head = V(14, 0, 0), jaw = V(20, 0, 0), D = V(6.6, 10.6, 0.6), E = V(-6.6, 10.6, 0.6), grip = V(-24, -24, 0), tails = V(-3, 8, 1.8) } },
		{ t = 1.7, pose = { hip = V(0, 0.1, 0), pelvis = V(4, 0, 0), body = V(17, 0, 0), head = V(16, 0, 0), jaw = V(22, 0, 0), D = V(6.7, 10.2, 0.8), E = V(-6.7, 10.2, 0.8), grip = V(-20, -20, 0), tails = V(-2, 7, 2.2) } }, { t = 2.7, pose = {} } },
}
for _, keys in pairs(MOVES) do -- os pulsos foram medidos no corpo antes de esticar
	for _, k in ipairs(keys) do
		k.pose.D = if k.pose.D then k.pose.D + LONGER else nil
		k.pose.E = if k.pose.E then k.pose.E + LONGER else nil
	end
end
GuardiaoRaposa.Moves = MOVES

-- as juntas em fatias (tools/fauna/kurama_dono.py, BENDS): as fatias seguem uma curva que sai reta da parte de cima, passa perto da junta e
-- entra reta na parte de baixo, como uma mangueira dobrando
type Bend = { name: string, up: string, low: string, at: Vector3, from: Vector3, mid: Vector3, to: Vector3, t: number, k: number }
local BENDS: { Bend } = {}
for _, side in ipairs({ "D", "E" }) do
	for _, b in ipairs({ { "Braco", "Tronco", 16 }, { "Ante", "Braco", 8 }, { "Mao", "Ante", 6 }, { "Canela", "Coxa", 6 } } :: { { any } }) do
		for k = 1, b[3] do
			local name = "Dobra" .. b[1] .. side .. string.char(96 + k)
			local low = b[1] .. side
			local from, mid, to, at = J["Ini" .. low], J[low], J["Fim" .. low], J[name]
			local p, q, d = (mid - from).Magnitude, (to - mid).Magnitude, (at - from).Magnitude -- em repouso a fatia fica no lugar exato do arquivo
			local t = if math.abs(q - p) < 0.001 then d / (2 * p) else (math.sqrt(p * p + (q - p) * d) - p) / (q - p)
			table.insert(BENDS, { name = name, up = b[2] .. (if b[2] == "Tronco" then "" else side), low = low, at = at, from = from, mid = mid, to = to, t = t, k = t * q / ((1 - t) * p + t * q) })
		end
	end
end
-- quanto `rel` gira em volta do eixo `u` (radianos)
local function twist(rel: CFrame, u: Vector3): number
	local r, t, b = rel.RightVector, rel.UpVector, -rel.LookVector
	return 2 * math.atan2(V(t.Z - b.Y, b.X - r.Z, r.Y - t.X):Dot(u), 1 + r.X + t.Y + b.Z)
end

local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function turn(d: Vector3): CFrame
	return CFrame.fromOrientation(rad(d.X), rad(d.Y), rad(d.Z))
end
local function about(pivot: Vector3, spin: CFrame): CFrame -- gira em volta de um ponto
	return CF(pivot) * spin * CF(-pivot)
end
local function pulse(c: number, every: number, long: number): number
	local t = c % every
	return if t < long then sin(t / long * math.pi) else 0
end
-- valor de um campo do golpe agora: sai do repouso, passa pelos momentos e volta a ele
local function sample(keys: { Key }, field: string, u: number, rest: Vector3): Vector3
	local before, from = 0, rest
	for _, k in ipairs(keys) do
		local to: Vector3 = (k.pose :: any)[field] or rest
		if u < k.t then
			local x = clamp((u - before) / (k.t - before), 0, 1)
			return from:Lerp(to, if k.power then x ^ k.power else smooth(x))
		end
		before, from = k.t, to
	end
	return rest
end

-- as caudas: de cada junta, para onde ela aponta e os dois eixos em que ela dobra
type Tail = { names: { string }, joints: { Vector3 }, lift: Vector3, sway: Vector3, seed: number, side: number, low: number, ends: { Vector3 }, along: { Vector3 } }
local TAILS: { Tail } = {}
for i = 1, 9 do
	local base = "Cauda" .. string.char(64 + i)
	local names, joints = {}, {}
	for g = 1, 6 do
		names[g] = base .. string.char(96 + g)
		joints[g] = J[names[g]]
	end
	local way = (J[base .. "z"] - joints[1]).Unit
	local lift = way:Cross(UP) -- girar nele sobe a ponta
	lift = if lift.Magnitude > 0.1 then lift.Unit else V(1, 0, 0)
	TAILS[i] = { names = names, joints = joints, lift = lift, sway = lift:Cross(way).Unit, seed = i * 2.4, side = clamp(way.X * 1.3, -1, 1), low = clamp(1 - way.Y * 3, 0, 1), ends = table.move(joints, 2, 6, 1, {}), along = {} }
	TAILS[i].ends[6] = J[base .. "z"]
	for g = 1, 6 do -- para onde a cauda corre em cada junta
		TAILS[i].along[g] = (TAILS[i].ends[g] - joints[math.max(1, g - 1)]).Unit
	end
end

type Spring = { x: Vector3, v: Vector3, freq: number, damp: number }
local FIELDS = { -- os campos que um golpe pode mudar
	 "hip", "pelvis", "body", "head", "jaw", "D", "E", "RD", "RE", "grip", "tails" }

-- `scale` = studs por unidade do modelo; `blow` = segundos da chegada
function GuardiaoRaposa.new(at: CFrame, scale: number, blow: number): Body
	local walk = Passadas.new(at, { { home = V(J.PeD.X, 0, 0) * scale, turn = 0 }, { home = V(J.PeE.X, 0, 0) * scale, turn = 0.5 },
		{ home = FRONT * scale, turn = 0.75 }, { home = FRONT * V(-1, 1, 1) * scale, turn = 0.25 } }, -- pés e depois mãos: D, E, D, E
		{ reach = 1.35 * scale, lift = 0.95 * scale, duty = 0.62, girth = 3.6 * scale, slow = 0.6, fast = 1.6 })
	local bones: { [string]: CFrame } = {}
	local springs: { [string]: Spring } = {}
	local keys: { Key }?, struck, hitTime = MOVES.Chegada, os.clock(), blow
	local function spring(name: string, freq: number, damp: number)
		local rest = if name == "D" then HAND.D elseif name == "E" then HAND.E elseif name == "tails" then V(0, 0, 1) else ZERO
		springs[name] = { x = (MOVES.Chegada[1].pose :: any)[name] or rest, v = ZERO, freq = freq, damp = damp } -- já nasce encolhida
	end
	spring("hip", 2.6, 0.7) -- o quadril puxa; o tronco, a cabeça e as mãos chegam depois e passam um pouco do ponto
	spring("pelvis", 2.4, 0.7)
	spring("body", 2.1, 0.6)
	spring("head", 2, 0.55)
	spring("jaw", 4, 0.6)
	spring("D", 2, 0.58)
	spring("E", 1.9, 0.58)
	spring("RD", 2.2, 0.5)
	spring("RE", 2.2, 0.5)
	spring("grip", 2.8, 0.5)
	spring("tails", 1.5, 0.6)
	spring("low", 0.95, 0.72) -- o quanto ela está nas quatro patas (X = quadril, Y = tronco, Z = cabeça): o tronco desce um pouco depois e passa do ponto
	springs.low.x = ZERO
	local self = { bones = bones, landed = {} } :: any
	local sideStep: { [string]: number } = { D = 0, E = 0 }
	local heading: number? = nil
	local last, soft, swirl, drag, dip = at.Position, ZERO, 0, ZERO, 0
	local wave = 0
	local raise = table.create(9, 0)
	local loose = 0 -- 1 = braços à vontade, com a pata virada para baixo; 0 = no meio de um golpe
	local down, moved, chest = 0, -10, 0 -- 0 = de pé, 1 = nas quatro patas; a última hora em que andou; o peso caindo nas mãos

	self.gesture = function(name: string, hit: number)
		if name == "D" or name == "E" then -- cada garra alterna entre dois golpes
			sideStep[name] += 1
			name = if sideStep[name] % 2 == 0 then name .. "2" else name
		end
		keys, struck, hitTime = MOVES[name] or MOVES.Dois, os.clock(), math.max(0.15, hit)
	end
	self.jolt = function(power: number)
		springs.body.v += V(40 * power, 0, 24 * power * (if walk.phase < 0.5 then 1 else -1))
		springs.head.v += V(60 * power, 0, 0)
		springs.hip.v += V(0, -3 * power, 2 * power)
	end
	self.step = function(goal: CFrame, dt: number, now: number): CFrame
		dt = clamp(dt, 1 / 240, 0.1)
		-- o corpo vira macio, em vez de girar duro com o dono
		local look = goal.LookVector
		local want = math.atan2(-look.X, -look.Z)
		local facing = heading or want
		local off = (want - facing + math.pi) % TAU - math.pi
		facing += off * (1 - exp(-dt * 6))
		heading = facing
		swirl += (clamp(off * 1.6, -1, 1) - swirl) * (1 - exp(-dt * 5))
		local root = CF(goal.Position) * CFrame.Angles(0, facing, 0)
		local raw = (goal.Position - last) / dt
		last = goal.Position
		if raw.Magnitude > 1500 then -- teleporte
			raw = ZERO
		end
		soft = soft:Lerp(raw, 1 - exp(-dt * 6))
		local flow = root:VectorToObjectSpace(soft) / scale -- em medidas do modelo por segundo
		local rush = clamp((flow.Magnitude - 2) / 3, 0, 1)
		local u = (now - struck) / hitTime
		if keys and u >= keys[#keys].t then
			keys = nil
		end
		-- andou: desce para as quatro patas. Parou (ou vai golpear): fica de pé
		if walk.speed > 0.3 * scale then
			moved = now
		end
		local fours = if keys and u < keys[#keys].t * 0.7 then 0 elseif now - moved < 0.7 then 1 else 0
		down += (fours - down) * (1 - exp(-dt * (if keys then 9 else 4)))
		local settle = smooth(down)
		loose += ((if keys and keys ~= MOVES.Carrega and keys ~= MOVES.Bijudama and keys ~= MOVES.Caudas then 0 else 1) - loose) * (1 - exp(-dt * 7))
		for i, s in ipairs({ 1, -1 }) do -- de pé as pernas ficam abertas; nas quatro patas os pés vão para trás e mais para perto
			walk.feet[i].home = V(J.PeD.X * s, 0, 0):Lerp(BACK * V(s, 1, 1), settle) * scale
			walk.feet[i + 2].turn = (if i == 1 then 0.75 else 0.25) - 0.25 * rush -- andando, uma pata de cada vez; correndo, em diagonal
		end
		Passadas.step(walk, root, dt)
		table.clear(self.landed)
		for _, f in ipairs(walk.landed) do
			if f == walk.feet[1] or f == walk.feet[2] then
				table.insert(self.landed, f.plant)
				dip = 1 -- o peso cai em cima da perna
			elseif down > 0.6 then
				table.insert(self.landed, f.plant)
				chest = 1
			end
		end
		dip *= exp(-dt * 5)
		chest *= exp(-dt * 5)
		local going = clamp(walk.speed / (0.9 * scale), 0, 1)

		-- parada: respira fundo, muda o peso de perna, olha em volta, e de vez em quando rosna. Andando: o quadril gira com a passada e o tronco volta ao contrário
		local calm = 1 - going
		local a = walk.phase * TAU
		local breath, drift = sin(now * 1.35), sin(now * 0.47)
		local growl = pulse(now, 7.3, 1.3) * calm
		local swing = sin(a - 0.5) * going
		local aim: { [string]: Vector3 } = {
			hip = V(0.4 * drift * calm - 0.3 * cos(a - 0.6) * going, -0.2 + 0.13 * breath - 0.2 * going + 0.12 * cos(a * 2 - 0.5) * going - 0.28 * dip, 0),
			pelvis = V(-3 * going - 4 * rush, 7 * sin(a) * going + 4 * drift * calm, -3 * cos(a - 0.6) * going + 3 * drift * calm - clamp(flow.X, -4, 4)),
			body = V(-13 + 4 * breath - 6 * going - 9 * rush - 3 * dip + 3 * growl, -11 * swing - 8 * drift * calm + 6 * swirl, 3 * cos(a - 0.9) * going - 4.5 * drift * calm - 4 * swirl),
			head = V(11 - 2 * breath + 7 * going + 11 * rush + 4 * dip - 5 * growl, 5 * swing + 15 * sin(now * 0.39) * calm + 14 * swirl, 4 * sin(now * 0.31) * calm),
			jaw = V(-3 + 2 * breath + 9 * growl, 0, 0),
			D = HAND.D + V(-0.2 * going + 0.25 * sin(now * 0.8) * calm, 0.55 * sin(now * 1.35 - 0.7) * calm - 0.5 * going, -0.1 * breath + 1.1 * swing), -- cada braço vai com a perna do outro lado
			E = HAND.E + V(0.3 * going, 0.55 * sin(now * 1.35 - 1.3) * calm - 1.3 * going, -0.9 * swing - 0.5 * going),
			RD = V(4 * sin(now * 0.9), 6 * sin(now * 1.35 - 0.9), 5 * breath), RE = V(4 * sin(now * 0.8 + 1), -6 * sin(now * 1.35 - 1.2), -5 * breath),
			grip = V(5 + 9 * sin(now * 1.1), 5 + 9 * sin(now * 0.95 + 2), 0),
			tails = V(-0.4 + 0.9 * breath - 1.4 * rush, 2.4 * sin(now * 0.6), 1.35 + 0.35 * going),
			low = V(fours, fours, fours),
		}
		if settle > 0.001 then
			-- NAS QUATRO PATAS: o quadril balança de um lado para o outro, a coluna serpenteia ao contrário dele, o peito afunda em cada mão que pisa e a cabeça fica firme olhando
			-- para a frente. Correndo, a coluna encolhe e estica
			local flex = sin(a * 2 + 0.6) * rush
			local prowl: { [string]: Vector3 } = {
				hip = SINK * springs.low.x.X + V(-0.34 * cos(a - 0.6) * going, 0.13 * cos(a * 2 - 0.5) * going - 0.22 * dip + 0.25 * flex, 0.2 * flex),
				pelvis = V(5 * flex + 2 * dip, 10 * sin(a) * going - 5 * swirl, -6 * cos(a - 0.6) * going),
				body = V(-8 * flex - 5 * chest + 1.5 * breath, -17 * swing + 13 * swirl, 7 * cos(a - 1.1) * going - 5 * swirl),
				head = V(5 * chest + 4 * flex - 3 * cos(a * 2 - 1.4) * going - 2 * breath, 8 * swing + 20 * swirl + 5 * sin(now * 0.7), -4 * cos(a - 1.5) * going + 7 * swirl),
				jaw = V(2 + 3 * breath + 7 * rush, 0, 0),
				grip = V(-42, -42, 0), -- os dedos se abrem para trás: pisam deitados
				tails = V(-5 - 3 * rush, 8 + 3 * sin(now * 0.8) + 5 * rush, 1.5 + 0.7 * rush),
			}
			for field, v in pairs(prowl) do
				aim[field] = aim[field]:Lerp(v, settle)
			end
		end
		if keys then
			for _, field in ipairs(FIELDS) do
				aim[field] = sample(keys, field, u, aim[field])
			end
		end
		local snap = if keys and u < 1.1 then 1 else 0 -- no golpe as molas endurecem, para bater na hora
		local n = math.ceil(dt * 120)
		local h = dt / n
		for name, s in pairs(springs) do
			local tail = name == "tails" or name == "low"
			local w = TAU * (s.freq + ((if tail then 4.5 else 8) - s.freq) * snap)
			local d = s.damp + (0.92 - s.damp) * snap
			for _ = 1, n do
				s.v += ((aim[name] - s.x) * w * w - s.v * (2 * d * w)) * h
				s.x += s.v * h
			end
		end

		-- de dentro para fora
		-- o quanto ela se deita fica por baixo dos outros giros: assim virar e balançar continuam em volta do que está em pé no mundo
		local lie = springs.low.x
		local tilt, bow, gaze = CFrame.Angles(rad(LEAN * lie.X), 0, 0), CFrame.Angles(rad(STOOP * lie.Y), 0, 0), CFrame.Angles(rad(-4 * lie.Z), 0, 0)
		local hips = CF(springs.hip.x) * about(J.Quadril, turn(springs.pelvis.x) * tilt)
		local torso = hips * about(J.Tronco, tilt:Inverse() * turn(springs.body.x) * bow)
		local head = torso * about(J.Cabeca, bow:Inverse() * turn(springs.head.x) * gaze)
		local hold = smooth((down - 0.3) / 0.6) -- o quanto as mãos já são patas
		bones.Quadril, bones.Tronco, bones.Cabeca = hips, torso, head
		bones.Queixo = head * about(J.Queixo, turn(V(-clamp(springs.jaw.x.X, -4, 24), 0, 0)))
		for i, name in ipairs({ "D", "E" }) do
			local s = if i == 1 then 1 else -1
			local paw = walk.feet[i + 2]
			local reachOut, bent = torso * springs[name].x, torso:VectorToWorldSpace(V(0.45 * s, -0.35, 0.8))
			local shoulder, flick = torso * J["Braco" .. name], 0
			if hold > 0 then
				local k = paw.swing
				local spot = root:PointToObjectSpace(paw.at) / scale
				flick = if k > 0 then (-48 * sin(math.pi * math.min(1, k * 1.5)) * (1 - k) + 26 * math.max(0, sin(math.pi * (k * 1.6 - 0.6)))) * math.min(1, paw.lift / (0.2 * scale)) else 0 -- no ar os dedos caem; antes de pisar eles abrem para a frente
				reachOut = reachOut:Lerp(spot + V(0, WRIST[name] + 0.012 * math.max(0, -flick), 0), hold)
				bent = bent:Lerp(V(0.55 * s, 0.15, 1), hold)
				shoulder += V(0, 0, clamp((spot.Z - FRONT.Z) * 0.16, -0.3, 0.3) * hold) -- a omoplata escorrega junto com o braço
				local gap = reachOut - shoulder
				local long = ((J["Ante" .. name] - J["Braco" .. name]).Magnitude + (J["Mao" .. name] - J["Ante" .. name]).Magnitude) * 0.985
				if gap.Magnitude > long then -- o passo ficou longe: o ombro cede um pouco, em vez de a pata sair do chão
					shoulder += gap.Unit * math.min(0.6, gap.Magnitude - long) * hold
				end
			end
			local upper, fore, tip = Passadas.limb(torso, J["Braco" .. name], J["Ante" .. name], J["Mao" .. name], shoulder, reachOut, bent)
			bones["Braco" .. name], bones["Ante" .. name] = upper, fore
			local wrist = fore.Rotation * turn(springs["R" .. name].x)
			wrist = wrist:Lerp(turn(springs["R" .. name].x) * FLATHAND[name], loose) -- de pé, as costas da pata ficam para a frente e as garras para baixo
			wrist = if hold > 0 then wrist:Lerp(turn(V(flick, 0, 0)) * FLATHAND[name], hold) else wrist
			local hand = CF(tip) * wrist * CF(-J["Mao" .. name])
			bones["Mao" .. name] = hand
			local along = (J["Mao" .. name] - J["Ante" .. name]).Unit
			bones["Ante" .. name] = fore * about(J["Ante" .. name], CFrame.fromAxisAngle(along, twist(fore.Rotation:Inverse() * wrist, along) * 0.55)) -- o antebraço gira junto com a mão
			local grip = if i == 1 then springs.grip.x.X else springs.grip.x.Y
			bones["Dedos" .. name] = hand * about(J["Dedos" .. name], turn(V(0, s * grip, 0)))
			-- perna: o pé fica plantado no mundo; ao sair do chão o calcanhar sobe primeiro e a ponta por último
			local foot, hock = walk.feet[i], J["Pe" .. name]
			local spot = root:PointToObjectSpace(foot.at) / scale
			local k = foot.swing
			local roll = if k > 0 then (-30 * sin(math.pi * math.min(1, k * 1.7)) * (1 - k) + 14 * math.max(0, sin(math.pi * (k * 1.5 - 0.5)))) * math.min(1, foot.lift / (0.2 * scale)) else 0
			local heel = V(0, hock.Y, hock.Z) -- do ponto no chão até o tornozelo
			local toe = V(0, 0, -1.2)
			local ankle = spot + toe + turn(V(roll, 0, 0)) * (heel - toe)
			local thigh, shin, reach = Passadas.limb(hips, J["Coxa" .. name], J["Canela" .. name], hock, hips * J["Coxa" .. name], ankle, (hips:VectorToWorldSpace(V(0.75 * s, 0.35, -0.85))):Lerp(V(0.5 * s, 0.2, -1), settle))
			bones["Coxa" .. name], bones["Canela" .. name] = thigh, shin
			bones["Pe" .. name] = CF(reach) * turn(V(roll, 0, 0)) * CF(-hock)
		end

		for _, b in ipairs(BENDS) do
			local up, low = bones[b.up], bones[b.low]
			bones[b.name] = CF((up * b.from):Lerp(up * b.mid, b.t):Lerp((low * b.mid):Lerp(low * b.to, b.t), b.t)) * up.Rotation:Lerp(low.Rotation, b.k) * CF(-b.at)
		end

		-- as caudas: a onda corre da base para a ponta; ao andar e virar elas ficam para trás e chegam depois
		local curl, fan, force = springs.tails.x.X, springs.tails.x.Y, clamp(springs.tails.x.Z, 0, 3)
		wave += dt * (1.5 + 0.9 * going + 0.8 * math.max(0, force - 1))
		drag = drag:Lerp(V(clamp(-flow.X * 1.4, -5, 5) - 5 * swirl, clamp(flow.Z * -0.6, -3, 3), 0), 1 - exp(-dt * 2.4))
		for i, t in ipairs(TAILS) do
			local up, floor = hips, 99
			for g, name in ipairs(t.names) do
				local joint, late = t.joints[g], wave - g * 0.62 + t.seed
				local swell = 0.55 + 0.16 * g -- a ponta mexe mais que a base
				local bend = (3.6 * sin(late) + 1.6 * sin(late * 1.7 + 1)) * swell * force
				local side = (5.2 * sin(late * 0.83 + t.seed) + 2 * sin(late * 1.4)) * swell * force
				bend = bend * (1 - 0.6 * t.low) + (1.6 + math.max(0, -springs.hip.x.Y) * 1.7) * t.low -- as de baixo não entram no chão
				bend += raise[i]
				local open = if g <= 3 then fan * t.side else 0
				local spin = t.lift * bend + t.sway * side + V(-curl + drag.Y, drag.X * 0.5 - open, 0)
				spin -= t.along[g] * spin:Dot(t.along[g]) -- dobra sem torcer em volta de si mesma: a faixa escura continua reta de um gomo para o outro
				local much = spin.Magnitude
				up = up * CF(joint) * (if much > 1e-3 then CFrame.fromAxisAngle(spin / much, rad(much)) else CFrame.identity) * CF(-joint)
				bones[name] = up
				floor = math.min(floor, (up * t.ends[g]).Y - (if g < #t.names then 0.75 else 0.2)) -- a grossura da cauda
			end
			raise[i] = clamp(raise[i] + (0.25 - floor) * 14 * dt, 0, 16) -- chegando perto do chão, a cauda inteira se ergue aos poucos
		end
		return root
	end
	return self
end

return GuardiaoRaposa
