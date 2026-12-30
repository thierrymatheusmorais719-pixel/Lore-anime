--!strict
-- GuardiaoRaposa (ModuleScript) — ReplicatedStorage > Modules > GuardiaoRaposa
-- O corpo da Kurama dourada (SeaMeshes/Kurama*), a forma gigante do Modo Rikudou, com o esqueleto do arquivo do dono do jogo: sempre nas quatro patas.
-- Por baixo de tudo toca a animação "Alerta" do arquivo. Por cima dela: cada pata fica pregada no chão enquanto o corpo passa (Passadas), a coluna serpenteia, a cabeça
-- fica firme, as nove caudas ondulam da raiz para a ponta e cada golpe é uma pose do corpo todo, puxada por molas. Onde dois ossos dividem a pele, as fatias
-- (Dobra*) giram aos poucos de um para o outro. Só conta, no CLIENTE; quem desenha é o GuardiaoDono.
-- Medidas do modelo (tools/fauna/kurama_chakra.py): 1 = 1 metro do arquivo; frente = -Z, D = lado direito dela = +X.

local Passadas = require(script.Parent:WaitForChild("Passadas"))
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))
local Juntas = require(script.Parent:WaitForChild("KuramaJuntas"))
local J: { [string]: Vector3 } = Juntas.At
local V, CF = Vector3.new, CFrame.new
local ZERO = Vector3.zero
local rad, sin, cos, clamp, exp = math.rad, math.sin, math.cos, math.clamp, math.exp
local TAU = math.pi * 2

local GuardiaoRaposa = {}
GuardiaoRaposa.Mouth = V(0, 9.5, -42) -- na frente da boca, onde a Bijudama se junta

-- um momento de um golpe. hip = para onde o quadril vai; pelvis, chest, neck e head = giros (x + ergue a frente, y + vira para a esquerda dela); jaw = abertura da boca;
-- D e E = para onde a pata da frente vai, contado do lugar dela no chão (sem dizer, ela fica plantada); RD e RE = giro da pata; tails = (por cima do corpo, abertas em leque, força da onda)
type Pose = { hip: Vector3?, pelvis: Vector3?, chest: Vector3?, neck: Vector3?, head: Vector3?, jaw: Vector3?, D: Vector3?, E: Vector3?, RD: Vector3?, RE: Vector3?, free: Vector3?, tails: Vector3? }
type Key = { t: number, pose: Pose, power: number? } -- t em frações do tempo da batida; power > 1 = chega acelerando
export type Body = { bones: { [string]: CFrame }, landed: { Vector3 }, gesture: (name: string, hit: number) -> (), step: (at: CFrame, dt: number, now: number) -> CFrame, jolt: (power: number) -> () }

local function mirror(p: Pose): Pose -- o mesmo momento com o outro lado do corpo
	local function flip(v: Vector3?): Vector3?
		return if v then V(-v.X, v.Y, v.Z) else nil
	end
	local function spin(v: Vector3?): Vector3?
		return if v then V(v.X, -v.Y, -v.Z) else nil
	end
	return { hip = flip(p.hip), pelvis = spin(p.pelvis), chest = spin(p.chest), neck = spin(p.neck), head = spin(p.head), jaw = p.jaw, D = flip(p.E), E = flip(p.D), RD = spin(p.RE), RE = spin(p.RD), tails = p.tails }
end
local function other(keys: { Key }): { Key }
	local out = {}
	for i, k in ipairs(keys) do
		out[i] = { t = k.t, power = k.power, pose = mirror(k.pose) }
	end
	return out
end
local RAKE: { Key } = { -- ergue a pata ao lado da cabeça e rasga de cima até o outro lado
	{ t = 0.58, pose = { hip = V(-3, 1, 4), pelvis = V(9, -6, 3), chest = V(7, -14, -8), neck = V(2, 14, 0), head = V(-4, 12, 4), jaw = V(6, 0, 0), D = V(7, 33, 3), RD = V(40, 0, -12), tails = V(-3, 3, 1.2) } },
	{ t = 1, power = 2.4, pose = { hip = V(2, 0.5, -6), pelvis = V(-3, 7, -2), chest = V(-5, 20, 7), neck = V(5, -14, 0), head = V(4, -12, -4), jaw = V(18, 0, 0), D = V(-20, 1.5, -25), RD = V(-14, 34, 0), tails = V(4, -2, 1.6) } },
	{ t = 1.35, pose = { hip = V(2, 0.5, -5), pelvis = V(-3, 9, -2), chest = V(-4, 25, 8), neck = V(5, -18, 0), head = V(4, -14, -4), jaw = V(12, 0, 0), D = V(-29, 4, -17), RD = V(-10, 52, 0), tails = V(3, -2, 1.4) } }, { t = 2.4, pose = {} } }
local SWEEP: { Key } = { -- cruza a pata por baixo do peito e varre para fora
	{ t = 0.55, pose = { hip = V(2, -2, 2), pelvis = V(-2, 6, 0), chest = V(-6, 17, 5), neck = V(8, -12, 0), head = V(0, -8, 0), jaw = V(2, 0, 0), D = V(-25, 7, -9), RD = V(12, 40, 0), tails = V(2, 2, 1) } },
	{ t = 1, power = 2.2, pose = { hip = V(-2, 0, -6), pelvis = V(4, -7, 0), chest = V(5, -18, -7), neck = V(2, 12, 0), head = V(2, 12, 0), jaw = V(18, 0, 0), D = V(3, 9, -29), RD = V(20, -14, 0), tails = V(-3, 5, 1.6) } },
	{ t = 1.35, pose = { hip = V(-2, 0, -4), pelvis = V(5, -9, 0), chest = V(6, -23, -8), neck = V(2, 16, 0), head = V(2, 14, 0), jaw = V(10, 0, 0), D = V(16, 13, -16), RD = V(24, -34, 0), tails = V(-2, 4, 1.4) } }, { t = 2.4, pose = {} } }
local MOVES: { [string]: { Key } } = {
	D = RAKE, E = other(RAKE), D2 = SWEEP, E2 = other(SWEEP),
	Dois = { -- empina e crava as duas patas no chão
		{ t = 0.62, pose = { hip = V(0, 3, 5), pelvis = V(24, 0, 0), chest = V(12, 0, 0), neck = V(-6, 0, 0), head = V(-14, 0, 0), jaw = V(12, 0, 0), D = V(-3, 40, 2), E = V(3, 40, 2), RD = V(30, 0, 0), RE = V(30, 0, 0), tails = V(-4, 6, 1.2) } },
		{ t = 1, power = 2.6, pose = { hip = V(0, -3, -6), pelvis = V(-5, 0, 0), chest = V(-9, 0, 0), neck = V(4, 0, 0), head = V(10, 0, 0), jaw = V(20, 0, 0), D = V(-5, 0, -20), E = V(5, 0, -20), tails = V(7, 0, 1.7) } },
		{ t = 1.6, pose = { hip = V(0, -3.4, -6), pelvis = V(-5, 0, 0), chest = V(-10, 0, 0), neck = V(5, 0, 0), head = V(10, 0, 0), jaw = V(16, 0, 0), D = V(-5, 0, -20), E = V(5, 0, -20), tails = V(5, 0, 1.4) } }, { t = 2.7, pose = {} } },
	Caudas = { -- as nove caudas passam por cima do corpo e cravam na frente
		{ t = 0.5, pose = { hip = V(0, -2, 2), pelvis = V(5, 0, 0), chest = V(3, 0, 0), neck = V(-4, 0, 0), jaw = V(4, 0, 0), tails = V(-9, 8, 1) } },
		{ t = 1, power = 1.8, pose = { hip = V(0, -4, -4), pelvis = V(-9, 0, 0), chest = V(-3, 0, 0), neck = V(5, 0, 0), head = V(8, 0, 0), jaw = V(20, 0, 0), tails = V(27, -13, 0.5) } },
		{ t = 2.6, pose = { hip = V(0, -4, -4), pelvis = V(-9, 0, 0), chest = V(-3, 0, 0), neck = V(5, 0, 0), head = V(8, 0, 0), jaw = V(14, 0, 0), tails = V(24, -10, 2) } }, { t = 4.2, pose = {} } },
	Bijudama = { -- recua com a boca aberta, aperta a esfera e dispara com o corpo todo
		{ t = 0.22, pose = { hip = V(0, -2, 4), pelvis = V(3, 0, 0), chest = V(6, 0, 0), neck = V(10, 0, 0), head = V(4, 0, 0), jaw = V(22, 0, 0), tails = V(8, 6, 1) } },
		{ t = 0.88, pose = { hip = V(0, -3, 6), pelvis = V(3, 0, 0), chest = V(8, 0, 0), neck = V(13, 0, 0), head = V(2, 0, 0), jaw = V(24, 0, 0), tails = V(11, 4, 0.6) } },
		{ t = 1, power = 2, pose = { hip = V(0, 0, -7), pelvis = V(-2, 0, 0), chest = V(-3, 0, 0), neck = V(1, 0, 0), head = V(4, 0, 0), jaw = V(28, 0, 0), tails = V(-8, 7, 2) } },
		{ t = 1.3, pose = { hip = V(0, 1, 5), pelvis = V(3, 0, 0), chest = V(5, 0, 0), neck = V(8, 0, 0), head = V(6, 0, 0), jaw = V(18, 0, 0), tails = V(-3, 5, 1.7) } }, { t = 1.9, pose = {} } },
	Carrega = { -- enquanto a Bijudama é segurada: finca as patas, abre a boca e aponta as nove caudas para a esfera
		{ t = 0.5, pose = { hip = V(0, -2, 3), pelvis = V(2, 0, 0), chest = V(6, 0, 0), neck = V(9, 0, 0), head = V(3, 0, 0), jaw = V(20, 0, 0), tails = V(7, 6, 0.8) } },
		{ t = 3, pose = { hip = V(0, -3.5, 6), pelvis = V(3, 0, 0), chest = V(8, 0, 0), neck = V(12, 0, 0), head = V(1, 0, 0), jaw = V(26, 0, 0), tails = V(12, 3, 1.4) } },
		{ t = 6.2, pose = { hip = V(0, -3.5, 6), pelvis = V(3, 0, 0), chest = V(8, 0, 0), neck = V(12, 0, 0), head = V(1, 0, 0), jaw = V(26, 0, 0), tails = V(12, 3, 1.4) } }, { t = 6.6, pose = {} } },
	Solta = { { t = 0.5, pose = {} } }, -- desistiu
	Chegada = { -- nasce encolhida, com as caudas por cima do corpo; empina, abre tudo de uma vez e ruge
		{ t = 0.01, pose = { hip = V(0, -7, 3), pelvis = V(-3, 0, 0), chest = V(-6, 0, 0), neck = V(-12, 0, 0), head = V(-10, 0, 0), jaw = V(-6, 0, 0), tails = V(20, -9, 0.2) } },
		{ t = 0.62, pose = { hip = V(0, -7, 3), pelvis = V(-3, 0, 0), chest = V(-6, 0, 0), neck = V(-12, 0, 0), head = V(-10, 0, 0), jaw = V(-6, 0, 0), tails = V(20, -9, 0.2) } },
		{ t = 1, power = 1.6, pose = { hip = V(0, 3, 1), pelvis = V(7, 0, 0), chest = V(9, 0, 0), neck = V(14, 0, 0), head = V(6, 0, 0), jaw = V(26, 0, 0), tails = V(-5, 9, 1.8) } },
		{ t = 1.2, pose = { hip = V(0, 2, -4), pelvis = V(4, 0, 0), chest = V(3, 3, 0), neck = V(6, 4, 0), head = V(4, 5, 3), jaw = V(30, 0, 0), tails = V(-6, 10, 2.4) } }, -- joga o rugido para a frente, balançando a cabeça
		{ t = 1.55, pose = { hip = V(0, 2, -4), pelvis = V(4, 0, 0), chest = V(3, -4, 0), neck = V(5, -6, 0), head = V(4, -7, -4), jaw = V(30, 0, 0), tails = V(-6, 9, 2.6) } },
		{ t = 1.95, pose = { hip = V(0, 2, -4), pelvis = V(4, 0, 0), chest = V(4, 3, 0), neck = V(7, 5, 0), head = V(5, 6, 3), jaw = V(29, 0, 0), tails = V(-5, 9, 2.4) } },
		{ t = 2.25, pose = { hip = V(0, 1, -2), pelvis = V(4, 0, 0), chest = V(4, 0, 0), neck = V(6, 0, 0), head = V(4, 0, 0), jaw = V(22, 0, 0), tails = V(-3, 6, 1.8) } }, { t = 3.1, pose = {} } },
}
GuardiaoRaposa.Roar = { 1.02, 2.2 } -- de quando até quando ela ruge na chegada, em tempos da chegada
for _, keys in pairs(MOVES) do
	for _, k in ipairs(keys) do
		k.pose.free = V(if k.pose.D then 1 else 0, if k.pose.E then 1 else 0, 0)
	end
end
GuardiaoRaposa.Moves = MOVES

-- a animação do arquivo
local order: { string } = Juntas.Bones
local slot: { [string]: number } = {}
for i, name in ipairs(order) do
	slot[name] = i
end
local clip = Juntas.Clip
local frames: { { CFrame } } = {}
do
	local data, at = CarMesh.decode(clip.Data), 0
	for f = 1, clip.Frames do
		local pose = table.create(#order)
		for i = 1, #order do
			local function read(k: number): number
				return buffer.readi16(data, at + k * 2)
			end
			pose[i] = CF(read(0) / 200, read(1) / 200, read(2) / 200, read(3) / 32767, read(4) / 32767, read(5) / 32767, read(6) / 32767)
			at += 14
		end
		frames[f] = pose
	end
end

-- as fatias entre dois ossos
type Slice = { name: string, up: string, low: string, at: Vector3, k: number }
local SLICES: { Slice } = {}
for low, n in pairs(Juntas.Slices) do
	for k = 1, n - 1 do
		table.insert(SLICES, { name = "Dobra" .. low .. string.char(96 + k), up = Juntas.Up[low], low = low, at = J[low], k = k / n })
	end
end

local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function turn(d: Vector3): CFrame
	return CFrame.fromOrientation(rad(d.X), rad(d.Y), rad(d.Z))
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

-- as patas: traseira direita, dianteira direita, traseira esquerda, dianteira esquerda. rest = onde pisa parada (como no arquivo), walk = onde pisa andando (mais para baixo do corpo)
type Leg = { up: string, low: string, heel: string?, foot: string, from: string, side: number, front: boolean, rest: Vector3, walk: Vector3, turn: number, trot: number, bend: Vector3, bent: Vector3 }
local LEGS: { Leg } = {}
for _, l in ipairs({ { "D", false, 0, 0 }, { "D", true, 0.75, 0.5 }, { "E", false, 0.5, 0.5 }, { "E", true, 0.25, 0 } }) do
	local q, front = l[1] :: string, l[2] :: boolean
	local side = if q == "D" then 1 else -1
	local foot, heel = (if front then "Mao" else "Pe") .. q, if front then nil else "Tarso" .. q
	local up, low = (if front then "Braco" else "Coxa") .. q, (if front then "Antebraco" else "Perna") .. q
	table.insert(LEGS, { up = up, low = low, heel = heel, foot = foot, from = if front then "Torax" else "Quadril", side = side, front = front, turn = l[3] :: number, trot = l[4] :: number,
		rest = J[foot] * V(1, 0, 1), walk = if front then V(12.5 * side, 0, -17) else V(11.5 * side, 0, 32),
		bend = (J[low] - (J[up] + J[heel or foot]) / 2).Unit, bent = if front then V(0.8 * side, 0.75, 0.75).Unit else V(0.35 * side, 0.15, -1).Unit }) -- para que lado o joelho aponta: parada (como no arquivo) e andando
end

-- as caudas
type Tail = { names: { string }, ends: { Vector3 }, side: number, low: number, seed: number }
local TAILS: { Tail } = {}
for i = 1, 9 do
	local base = "Cauda" .. string.char(64 + i)
	local names, ends = {}, {}
	for g = 1, 5 do
		names[g] = base .. string.char(96 + g)
		ends[g] = J[base .. (if g < 5 then string.char(97 + g) else "z")]
	end
	local way = (ends[5] - J[names[1]]).Unit
	TAILS[i] = { names = names, ends = ends, side = clamp(way.X * 1.2, -1, 1), low = clamp(1 - way.Y * 2, 0, 1), seed = i * 1.37 }
end

type Spring = { x: Vector3, v: Vector3, freq: number, damp: number }
local FIELDS = { "hip", "pelvis", "chest", "neck", "head", "jaw", "D", "E", "RD", "RE", "free", "tails" } -- o que um golpe pode mudar
local REACH, LIFT = 7, 5.5

-- `scale` = studs por unidade do modelo; `blow` = segundos da chegada; `back` = quanto o meio do corpo fica atrás do dono (o corpo vira em volta do dono)
function GuardiaoRaposa.new(at: CFrame, scale: number, blow: number, back: number): Body
	local homes = {}
	for n, l in ipairs(LEGS) do
		homes[n] = { home = l.rest * scale, turn = l.turn }
	end
	local walk = Passadas.new(at, homes, { reach = REACH * scale, lift = LIFT * scale, duty = 0.7, girth = 26 * scale, slow = 0.42, fast = 1.7 })
	local bones: { [string]: CFrame } = {}
	local springs: { [string]: Spring } = {}
	local keys: { Key }?, struck, hitTime = MOVES.Chegada, os.clock(), blow
	local function spring(name: string, freq: number, damp: number)
		local rest = if name == "tails" then V(0, 0, 1) else ZERO
		springs[name] = { x = (MOVES.Chegada[1].pose :: any)[name] or rest, v = ZERO, freq = freq, damp = damp } -- já nasce encolhida
	end
	spring("hip", 2.2, 0.7) -- o quadril puxa; o peito, o pescoço e a cabeça chegam depois, um de cada vez, e passam um pouco do ponto
	spring("pelvis", 2.1, 0.7)
	spring("chest", 1.9, 0.62)
	spring("neck", 1.8, 0.56)
	spring("head", 1.9, 0.52)
	spring("jaw", 3.6, 0.6)
	spring("D", 2.2, 0.66)
	spring("E", 2.2, 0.66)
	spring("RD", 2.2, 0.55)
	spring("RE", 2.2, 0.55)
	spring("free", 3, 0.95)
	spring("tails", 1.3, 0.6)
	local self = { bones = bones, landed = {} } :: any
	local sideStep: { [string]: number } = { D = 0, E = 0 }
	local heading: number? = nil
	local last, soft, swirl, drag, dip, chestDip = at.Position, ZERO, 0, ZERO, 0, 0
	local wave, clock, stand = 0, 0, 0
	local raise = table.create(9, 0)
	local extra: { [string]: CFrame } = {}

	self.gesture = function(name: string, hit: number)
		if name == "D" or name == "E" then -- cada pata alterna entre dois golpes
			sideStep[name] += 1
			name = if sideStep[name] % 2 == 0 then name .. "2" else name
		end
		keys, struck, hitTime = MOVES[name] or MOVES.Dois, os.clock(), math.max(0.15, hit)
	end
	self.jolt = function(power: number)
		springs.chest.v += V(30 * power, 0, 40 * power * (if walk.phase < 0.5 then 1 else -1))
		springs.neck.v += V(60 * power, 0, 0)
		springs.hip.v += V(0, -10 * power, 14 * power)
	end
	self.step = function(goal: CFrame, dt: number, now: number): CFrame
		dt = clamp(dt, 1 / 240, 0.1)
		-- o corpo vira macio em volta do dono, em vez de girar duro com ele
		local look = goal.LookVector
		local want = math.atan2(-look.X, -look.Z)
		local facing = heading or want
		local off = (want - facing + math.pi) % TAU - math.pi
		facing += off * (1 - exp(-dt * 4))
		heading = facing
		swirl += (clamp(off * 1.3, -1, 1) - swirl) * (1 - exp(-dt * 4))
		local pivot = goal * V(0, 0, -back)
		local root = CF(pivot) * CFrame.Angles(0, facing, 0) * CF(0, 0, back)
		local raw = (pivot - last) / dt
		last = pivot
		if raw.Magnitude > 1500 then -- teleporte
			raw = ZERO
		end
		soft = soft:Lerp(raw, 1 - exp(-dt * 6))
		local flow = root:VectorToObjectSpace(soft) / scale -- em medidas do modelo por segundo
		local rush = clamp((flow.Magnitude - 9) / 9, 0, 1)
		local u = (now - struck) / hitTime
		if keys and u >= keys[#keys].t then
			keys = nil
		end

		-- as patas: parada, abertas como no arquivo; andando, embaixo do corpo. Uma de cada vez; correndo, em diagonal
		stand += ((if walk.speed > 1.5 * scale then 1 else 0) - stand) * (1 - exp(-dt * 2.6))
		local up = smooth(stand)
		walk.rules.duty = 0.7 - 0.12 * rush
		for n, l in ipairs(LEGS) do
			walk.feet[n].home = l.rest:Lerp(l.walk, up) * scale
			walk.feet[n].turn = l.turn + ((if l.trot == 0 and l.turn > 0 then 0 else l.trot) - l.turn) * rush
		end
		Passadas.step(walk, root, dt)
		table.clear(self.landed)
		for _, f in ipairs(walk.landed) do
			table.insert(self.landed, f.plant)
			if f == walk.feet[1] or f == walk.feet[3] then
				dip = 1 -- o peso cai em cima da perna
			else
				chestDip = 1
			end
		end
		dip *= exp(-dt * 5)
		chestDip *= exp(-dt * 5)
		local going = clamp(walk.speed / (4 * scale), 0, 1)
		local calm = 1 - going

		-- parada: a animação do arquivo, mais o peso mudando de lado, a cabeça olhando em volta e um rosnado de vez em quando.
		-- Andando: o quadril balança para a pata que está no chão, o peito responde ao contrário e a cabeça fica firme. Correndo, a coluna encolhe e estica
		local a = walk.phase * TAU
		local breath, drift = sin(now * 1.35), sin(now * 0.47)
		local growl = pulse(now, 7.3, 1.3) * calm
		local sway = sin(a - 0.4) * going
		local flex = sin(a * 2 + 0.6) * rush
		local aim: { [string]: Vector3 } = {
			hip = V(1.2 * sway + 1.1 * drift * calm, 7.5 * up - 0.5 * calm + 0.4 * breath * calm + 0.7 * cos(a * 2) * going - 0.9 * dip + 1.1 * flex, -0.8 * flex),
			pelvis = V(1.6 * sin(a * 2 - 0.6) * going + 5 * flex + 1.5 * dip, 4 * sway + 1.5 * drift * calm - 3 * swirl, 3 * sway - 1.6 * drift * calm),
			chest = V(-1.8 * sin(a * 2 - 1.2) * going - 7 * flex - 2.5 * chestDip + 1.2 * breath * calm, -6.5 * sway + 7 * swirl, -4 * sway - 3 * swirl),
			neck = V(2 * sin(a * 2 - 1.9) * going + 4 * flex + 1.8 * chestDip + 3 * growl + 3 * up, 2 * sway + 7 * sin(now * 0.39) * calm + 14 * swirl, 2 * sway),
			head = V(-1.4 * sin(a * 2 - 2.3) * going + 3 * flex - 2 * growl, 2.5 * sway + 6 * sin(now * 0.39 - 0.5) * calm + 12 * swirl, 3 * sin(now * 0.31) * calm + 5 * swirl),
			jaw = V(-5 + 1.5 * breath + 13 * growl + 5 * rush, 0, 0),
			tails = V(0.6 * breath - 4 * rush, 2 * sin(now * 0.6) - 3 * rush, 1 + 0.35 * going + 0.5 * rush),
		}
		for _, field in ipairs(FIELDS) do
			aim[field] = aim[field] or ZERO
			if keys then
				aim[field] = sample(keys, field, u, aim[field])
			end
		end
		local snap = if keys and u < 1.1 then 1 else 0 -- no golpe as molas endurecem, para bater na hora
		local n = math.ceil(dt * 120)
		local h = dt / n
		for name, s in pairs(springs) do
			local w = TAU * (s.freq + ((if name == "tails" then 4 else 7.5) - s.freq) * snap)
			local d = s.damp + (0.92 - s.damp) * snap
			for _ = 1, n do
				s.v += ((aim[name] - s.x) * w * w - s.v * (2 * d * w)) * h
				s.x += s.v * h
			end
		end

		-- a animação do arquivo por baixo
		clock = (clock + dt * (1 + 0.4 * rush)) % clip.Time
		local x = clock / clip.Time * clip.Frames
		local i = math.floor(x)
		local from, to, mix = frames[i % clip.Frames + 1], frames[(i + 1) % clip.Frames + 1], x - i
		local function rest(name: string): CFrame
			return from[slot[name]]:Lerp(to[slot[name]], mix)
		end
		-- de dentro para fora: cada osso gira na junta dele, já levado por quem o carrega
		local function spin(name: string, r: CFrame, base: CFrame?)
			local own = rest(name)
			local q = own * J[name]
			local more = (base or extra[Juntas.Up[name]]) * CF(q) * r * CF(-q)
			extra[name] = more
			bones[name] = more * own
		end
		extra.Raiz = CF(springs.hip.x)
		bones.Raiz = extra.Raiz * rest("Raiz")
		spin("Quadril", turn(springs.pelvis.x))
		spin("Torax", turn(springs.chest.x))
		spin("Pescoco", turn(springs.neck.x))
		spin("Cabeca", turn(springs.head.x))
		spin("Mandibula", turn(V(-clamp(springs.jaw.x.X, -9, 30), 0, 0)))
		local pin = 10 * clamp((springs.jaw.x.X - 8) / 14, 0, 1) + 5 * rush -- orelhas para trás quando ataca
		local twitch = math.max(0, sin(now * 0.8) - 0.93) * 90 * sin(now * 30) * calm
		spin("OrelhaD", turn(V(pin, twitch * 0.2, 0)))
		spin("OrelhaE", turn(V(pin, 0, 0)))
		bones.Olhos = bones.Cabeca

		for k, l in ipairs(LEGS) do
			local f = walk.feet[k]
			local base = bones[l.from]
			local ankle, hip = J[l.foot], base * J[l.up]
			local spot = root:PointToObjectSpace(f.at) / scale
			local air = math.min(1, f.lift / (0.25 * LIFT * scale))
			local behind = clamp((spot.Z - f.home.Z / scale) / REACH, -1.4, 1.4) -- quanto a pata está para trás do lugar dela
			local roll = if f.down then -14 * math.max(0, behind) * going else (-46 * sin(math.pi * math.min(1, f.swing * 1.5)) * (1 - f.swing) + 20 * math.max(0, sin(math.pi * (f.swing * 1.6 - 0.6)))) * air -- sai pela ponta, cai no ar e abre para pisar
			local spinPaw = turn(V(roll, 0, 0))
			local goalAt = spot + V(0, ankle.Y + 6 * sin(rad(clamp(-roll, 0, 80))), 0)
			if l.front then
				local name = if l.side > 0 then "D" else "E"
				local loose = clamp(if l.side > 0 then springs.free.x.X else springs.free.x.Y, 0, 1)
				goalAt = goalAt:Lerp(l.rest + V(0, ankle.Y, 0) + springs[name].x, loose)
				spinPaw = spinPaw:Lerp(turn(springs["R" .. name].x), loose)
			end
			local bend = l.bend:Lerp(l.bent, up)
			local first = J[l.heel or l.foot]
			local tilt, full = CFrame.identity, (first - J[l.up]).Magnitude
			local aimed = goalAt
			if l.heel then -- pata de trás: o calcanhar inclina quando a pata fica para trás, e cede se o corpo está baixo, em vez de a coxa dobrar toda
				local lean = roll * 0.8 - 9 * behind * going
				for more = 0, 7 do
					tilt = turn(V(lean + more * 7, 0, 0))
					aimed = goalAt + tilt * (first - ankle)
					if (aimed - hip).Magnitude >= full * 0.93 then
						break
					end
				end
			end
			local limit = ((J[l.low] - J[l.up]).Magnitude + (first - J[l.low]).Magnitude) * 0.985
			local gap = aimed - hip
			if gap.Magnitude > limit then -- passo longe demais: o ombro cede um pouco, em vez de a pata sair do lugar
				hip += gap.Unit * math.min(3.5, gap.Magnitude - limit)
			end
			local upper, lower, reached = Passadas.limb(base, J[l.up], J[l.low], first, hip, aimed, base:VectorToWorldSpace(bend))
			bones[l.up], bones[l.low] = upper, lower
			if l.heel then
				bones[l.heel] = CF(reached) * tilt * CF(-first)
				bones[l.foot] = CF(reached + tilt * (ankle - first)) * turn(V(roll * 0.6, 0, 0)) * CF(-ankle)
			else
				bones[l.foot] = CF(reached) * spinPaw * CF(-ankle)
			end
		end

		-- as caudas: a onda corre da base para a ponta; ao andar e virar elas ficam para trás e chegam depois
		local curl, fan, force = springs.tails.x.X, springs.tails.x.Y, clamp(springs.tails.x.Z, 0, 3)
		wave += dt * (1.15 + 0.7 * going + 0.8 * math.max(0, force - 1))
		drag = drag:Lerp(V(clamp(-flow.X * 0.5, -5, 5) - 5 * swirl, clamp(flow.Z * -0.16, -3, 3), 0), 1 - exp(-dt * 2.4))
		for t, tail in ipairs(TAILS) do
			local floor = 99
			for g, name in ipairs(tail.names) do
				local late = wave - g * 0.75 + tail.seed
				local swell = (0.5 + 0.24 * g) * force -- a ponta mexe mais que a base
				local px = 3.4 * swell * sin(late * 1.3) - curl * (if g == 1 then 0.7 else 1) + drag.Y - raise[t] * (if g <= 2 then 1 else 0.4)
				local py = 3 * swell * sin(late + tail.seed * 0.7) + drag.X * 0.6 + (if g <= 2 then fan * tail.side else 0)
				spin(name, turn(V(px, py, 0)))
				floor = math.min(floor, (bones[name] * tail.ends[g]).Y - (if g < 5 then 4 else 1)) -- a grossura da cauda
			end
			raise[t] = clamp(raise[t] + (1 - floor) * 5 * dt, 0, 14) -- chegando perto do chão, a cauda inteira se ergue aos poucos
		end

		for _, s in ipairs(SLICES) do
			local one, two = bones[s.up], bones[s.low]
			bones[s.name] = CF((one * s.at):Lerp(two * s.at, s.k)) * one.Rotation:Lerp(two.Rotation, s.k) * CF(-s.at)
		end
		return root
	end
	return self
end

return GuardiaoRaposa
