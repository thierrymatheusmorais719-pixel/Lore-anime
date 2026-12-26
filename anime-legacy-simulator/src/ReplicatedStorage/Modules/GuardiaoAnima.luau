--!strict
-- GuardiaoAnima (ModuleScript) — ReplicatedStorage > Modules > GuardiaoAnima
-- O movimento dos guardiões da tecla G: os ossos e a armadura. Só conta, sem criar nada; quem desenha é o GuardiaoOsso.
-- Cada junta tem um alvo (respiração + andar + golpe) e chega nele por uma mola: o tronco puxa, o ombro segue, a mão chega por último e passa um pouco do ponto.
-- Por isso nada para seco e um golpe emenda no outro de onde o braço estiver.
-- Ângulos em graus: pitch + levanta o que aponta para a frente, yaw + vira para a esquerda, roll + sobe o lado direito. push e lift nas medidas do modelo.

local GuardiaoAnima = {}
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, clamp, exp = math.rad, math.sin, math.cos, math.clamp, math.exp
local TAU = math.pi * 2
local CHANNELS = 5 -- pitch, yaw, roll, push (Z), lift (Y)

type Pose = { [string]: { number } }
type Key = { at: number, pose: Pose, power: number }
type Joint = { name: string, freq: number, damp: number, late: number } -- freq em Hz; damp < 1 balança; late = atraso em segundos
export type Rig = { joints: { Joint }, blows: { { { Key } } }, arms: { [string]: number } } -- blows[passo][variação]; arms = lado de cada braço
export type State = {
	rig: Rig, x: { number }, v: { number }, goal: { number }, count: { number }, clip: { Key }?, clipAt: number, hit: number,
	pivot: Vector3, drift: Vector3, yaw: number, spin: number, last: Vector3, lastYaw: number, speed: Vector3, turn: number, stride: number, base: CFrame, started: boolean,
}

local function heading(at: CFrame): number
	local look = at.LookVector
	return math.atan2(-look.X, -look.Z)
end
local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- `at` é fração do tempo da batida (1 = o servidor acerta). power: < 1 chega freando, > 1 chega acelerando, 0 = sai e chega macio
local function blow(pull: Pose, strike: Pose, past: number): { Key }
	local beyond: Pose, settle: Pose = {}, {}
	for name, p in pairs(strike) do
		beyond[name], settle[name] = table.create(CHANNELS, 0), table.create(CHANNELS, 0)
		for i = 1, CHANNELS do
			beyond[name][i] = (p[i] or 0) * past
			settle[name][i] = (p[i] or 0) * 0.32
		end
	end
	return { { at = 0.46, pose = pull, power = 0.6 }, { at = 0.94, pose = strike, power = 1.9 }, { at = 1.35, pose = beyond, power = 0.6 }, { at = 2.1, pose = settle, power = 0 }, { at = 3, pose = {}, power = 0 } }
end

GuardiaoAnima.Ossos = {
	joints = {
		{ name = "Tronco", freq = 2.6, damp = 0.85, late = 0 }, { name = "Cabeca", freq = 3, damp = 0.72, late = 0.02 }, { name = "Queixo", freq = 4.5, damp = 0.55, late = 0 }, { name = "Glow", freq = 4, damp = 1, late = 0 },
		{ name = "BracoD", freq = 2.4, damp = 0.66, late = 0.02 }, { name = "AnteD", freq = 2.6, damp = 0.55, late = 0.045 }, { name = "BracoE", freq = 2.4, damp = 0.66, late = 0.02 }, { name = "AnteE", freq = 2.6, damp = 0.52, late = 0.045 },
	},
	arms = { BracoD = 1, AnteD = 1, BracoE = -1, AnteE = -1 },
	blows = {
		{
			blow({ Tronco = { 5, -24, -4 }, Cabeca = { -7, 17 }, BracoD = { -46, -20, 18, 0.2 }, AnteD = { 38, -30 }, BracoE = { 20, 8, -8 }, AnteE = { 14 } }, -- direto
				{ Tronco = { -15, 28, 4 }, Cabeca = { 9, -20 }, Queixo = { -20 }, BracoD = { 58, -26, 0, -0.5 }, AnteD = { -10, -48 }, BracoE = { -26, 10, -6 }, AnteE = { 10 } }, 1.1),
			blow({ Tronco = { 13, -12, -7, 0, 0.2 }, Cabeca = { -13, 8 }, BracoD = { 92, -24, 22 }, AnteD = { 24, -40 }, BracoE = { 12, 12, -14 }, AnteE = { 18 } }, -- martelada de cima
				{ Tronco = { -22, 16, 6, 0, -0.3 }, Cabeca = { 16, -10 }, Queixo = { -24 }, BracoD = { 36, -24, 0, -0.5 }, AnteD = { -8, -46 }, BracoE = { -30, 14, -10 }, AnteE = { 6 } }, 1.08),
		},
		{
			blow({ Tronco = { 5, 24, 4 }, Cabeca = { -7, -17 }, BracoE = { -46, 20, -18, 0.2 }, AnteE = { 38, 30 }, BracoD = { 14, -10, 8 }, AnteD = { 10, -16 } }, -- direto de osso
				{ Tronco = { -15, -28, -4 }, Cabeca = { 9, 20 }, Queixo = { -20 }, BracoE = { 36, -8, 0, -0.5 }, AnteE = { -10, -4 }, BracoD = { -18, -12, 6 }, AnteD = { 8, -10 } }, 1.12),
			blow({ Tronco = { 7, 30, 6 }, Cabeca = { -6, -20 }, BracoE = { 34, 46, -40 }, AnteE = { 26, 22 }, BracoD = { 10, -14, 8 }, AnteD = { 6, -18 } }, -- arranhão de lado
				{ Tronco = { -11, -34, -7 }, Cabeca = { 7, 24 }, Queixo = { -22 }, BracoE = { 42, -30, -6, -0.4 }, AnteE = { 2, -22 }, BracoD = { -16, -16, 8 }, AnteD = { 8, -12 } }, 1.16),
		},
	},
} :: Rig

GuardiaoAnima.Armadura = {
	joints = {
		{ name = "Tronco", freq = 1.9, damp = 0.88, late = 0 }, { name = "Cabeca", freq = 2.3, damp = 0.74, late = 0.02 }, { name = "Glow", freq = 4, damp = 1, late = 0 }, { name = "BracoD", freq = 1.9, damp = 0.68, late = 0.02 },
		{ name = "AnteD", freq = 2.1, damp = 0.58, late = 0.045 }, { name = "Dedos", freq = 3, damp = 0.5, late = 0.07 }, { name = "Fogo", freq = 3.2, damp = 0.42, late = 0.07 }, { name = "BracoE", freq = 1.8, damp = 0.72, late = 0.02 }, { name = "Escudo", freq = 1.9, damp = 0.62, late = 0.045 },
	},
	arms = { BracoD = 1, AnteD = 1, BracoE = -1, Escudo = -1 },
	blows = {
		{
			blow({ Tronco = { 6, -25, -4 }, Cabeca = { -6, 18 }, BracoD = { -28, -26, 14, 0.5 }, AnteD = { -16 }, Dedos = { -32 }, BracoE = { 8, 8, -4 }, Escudo = { 4, 8 } }, -- a palma do fogo negro
				{ Tronco = { -15, 28, 4 }, Cabeca = { 10, -21 }, BracoD = { 16, -8, 0, -1.2 }, AnteD = { 14, -6 }, Dedos = { 40 }, Fogo = { 18 }, BracoE = { -10, 14, -6 }, Escudo = { -4, 12 } }, 1.1),
			blow({ Tronco = { 13, -14, -7, 0, 0.2 }, Cabeca = { -13, 9 }, BracoD = { 56, -14, 28, 0.2 }, AnteD = { 30 }, Dedos = { -32 }, BracoE = { 10, 12, -8 }, Escudo = { 6, 10 } }, -- a palma que desce de cima
				{ Tronco = { -21, 18, 6, 0, -0.3 }, Cabeca = { 16, -11 }, BracoD = { 2, -6, 0, -1.1 }, AnteD = { 4 }, Dedos = { 36 }, Fogo = { 22 }, BracoE = { -14, 16, -8 }, Escudo = { -6, 12 } }, 1.08),
		},
		{
			blow({ Tronco = { 6, 23, 4 }, Cabeca = { -7, -16 }, BracoE = { -20, 20, 0, 0.45 }, Escudo = { -8, 14, 0, 0.5 }, BracoD = { 10, -8, 6 }, AnteD = { 8 }, Dedos = { -14 } }, -- a batida do escudo
				{ Tronco = { -14, -26, -4 }, Cabeca = { 9, 20 }, BracoE = { 10, 4, 0, -0.85 }, Escudo = { 6, 20, 0, -1.6 }, BracoD = { -16, -12, 8 }, AnteD = { -6 }, Dedos = { -18 } }, 1.08),
			blow({ Tronco = { 5, -24, -5 }, Cabeca = { -6, 14 }, BracoE = { 6, -14, 6, -0.2 }, Escudo = { 4, -14 }, BracoD = { -10, -12, 10 }, AnteD = { 6 }, Dedos = { -14 } }, -- as costas do escudo, varrendo
				{ Tronco = { -10, 22, 6 }, Cabeca = { 7, -14 }, BracoE = { 14, 14, -10, -0.45 }, Escudo = { 4, -4, -6, -0.7 }, BracoD = { -18, -10, 10 }, AnteD = { -8 }, Dedos = { -18 } }, 1.14),
		},
	},
} :: Rig

function GuardiaoAnima.new(rig: Rig, at: CFrame, back: number): State
	local n = #rig.joints * CHANNELS
	local pivot = (at * CF(0, 0, -back)).Position
	local yaw = heading(at)
	return { rig = rig, x = table.create(n, 0), v = table.create(n, 0), goal = table.create(n, 0), count = { 0, 0 }, clip = nil, clipAt = -9, hit = 0.3,
		pivot = pivot, drift = Vector3.zero, yaw = yaw, spin = 0, last = pivot, lastYaw = yaw, speed = Vector3.zero, turn = 0, stride = 0, base = at, started = false }
end

-- começa um golpe; cada braço alterna entre os dois jeitos dele
function GuardiaoAnima.strike(s: State, step: number, clock: number, hit: number)
	local kinds = s.rig.blows[step]
	s.count[step] += 1
	s.clip, s.clipAt, s.hit = kinds[(s.count[step] - 1) % #kinds + 1], clock, hit
end

-- um tranco: o corpo cede para trás e volta sozinho pela mola
function GuardiaoAnima.jolt(s: State, power: number)
	local side = if s.stride % 2 < 1 then 1 else -1
	for j, joint in ipairs(s.rig.joints) do
		local o = (j - 1) * CHANNELS
		if joint.name == "Tronco" then
			s.v[o + 1] += 95 * power
			s.v[o + 2] += 60 * power * side
			s.v[o + 4] += 2.2 * power
		elseif joint.name == "Cabeca" then
			s.v[o + 1] += 150 * power
			s.v[o + 3] += 70 * power * side
		elseif s.rig.arms[joint.name] then
			s.v[o + 1] -= 70 * power
		end
	end
end

local function sample(clip: { Key }, u: number, name: string, i: number): number
	local before, from = 0, 0
	for _, key in ipairs(clip) do
		local p = key.pose[name]
		local value = p and p[i] or 0
		if u < key.at then
			local t = clamp((u - before) / (key.at - before), 0, 1)
			t = if key.power == 0 then smooth(t) elseif key.power < 1 then 1 - (1 - t) ^ (1 / key.power) else t ^ key.power
			return from + (value - from) * t
		end
		before, from = key.at, value
	end
	return from
end

-- olha para um lado, fica um pouco, olha para o outro: vai e vem com parada, sem repetir igual
local function glance(c: number): number
	return clamp((sin(c * 0.52) + 0.6 * sin(c * 0.31 + 1.7)) * 1.5, -1, 1)
end

-- o alvo de repouso da junta neste instante (respirar, olhar, andar, virar, cair)
local function rest(s: State, joint: Joint, i: number, clock: number, open: number, roar: number, walk: number, calm: number): number
	local name, heavy = joint.name, s.rig == GuardiaoAnima.Armadura
	local c = clock - joint.late * 9 -- a respiração começa no tronco e chega na mão depois
	local breath, sway = sin(c * (if heavy then 1.55 else 1.9)), sin(c * 0.83 + 0.4)
	local step, bob = sin(s.stride - joint.late * 7), cos(s.stride * 2 - joint.late * 7)
	local ahead, aside, fall, turn = s.speed.Z, s.speed.X, s.speed.Y, s.turn -- já medidos de -1 a 1
	local side = s.rig.arms[name]
	if name == "Tronco" then
		if i == 1 then
			return 7 * open - 5 * roar + breath * 1.7 * calm - 9 * ahead + bob * 1.6 * walk
		elseif i == 2 then
			return (glance(clock - 0.35) * 4 + sway * 1.4) * calm + step * 6 * walk - turn * 7
		elseif i == 3 then
			return sway * 1.3 * calm - 7 * aside + step * 2.6 * walk + turn * 4
		elseif i == 5 then
			return breath * 0.07 * calm + bob * 0.09 * walk
		end
	elseif name == "Cabeca" then
		if i == 1 then
			return -15 * open + 13 * roar - breath * 1.5 * calm + 6 * ahead - bob * 1.4 * walk
		elseif i == 2 then
			return glance(clock) * (if heavy then 9 else 12) * calm - step * 5 * walk + turn * 11 -- a cabeça vira antes do corpo
		elseif i == 3 then
			return sin(c * 0.67 + 2) * 2.2 * calm + 4 * aside - glance(clock) * 1.8 * calm
		end
	elseif name == "Queixo" then
		return if i == 1 then -26 * roar - 2.5 - breath * 2.2 else 0
	elseif name == "Dedos" then
		return if i == 1 then 16 * open - 14 * roar + sin(c * 1.55 + 0.6) * 6 * calm + sin(c * 0.47) * 5 * calm - 8 * ahead else 0
	elseif name == "Fogo" then
		return if i == 1 then sin(c * 6.1) * 4 - 12 * ahead elseif i == 3 then cos(c * 5.3) * 4 + 12 * aside + turn * 8 elseif i == 5 then sin(c * 3.7) * 0.05 else 0
	elseif side then
		local upper = name == "BracoD" or name == "BracoE"
		local swing = step * side -- os braços alternam ao andar
		if upper then
			if i == 1 then
				return (if heavy then 22 else 27) * open + breath * 1.8 * calm + swing * 9 * walk - 7 * ahead + 9 * fall
			elseif i == 2 then
				return side * -30 * open - turn * 9
			elseif i == 3 then
				return side * (22 * open + 4 * roar + breath * 1.5 * calm + 11 * math.abs(fall) + 2.5 * walk) - 4 * aside
			end
		elseif i == 1 then
			return (if name == "Escudo" then 9 else 24) * open + sin(c * 1.55 + 0.5) * 2.4 * calm + swing * 6 * walk - 8 * ahead + 6 * fall
		elseif i == 2 then
			return (if name == "Escudo" then 24 elseif name == "AnteD" then (if heavy then -20 else -60) else 10) * open + sway * 1.7 * calm - turn * 10
		elseif i == 3 then
			return side * breath * 1.1 * calm - 4 * aside
		end
	end
	return 0
end

-- anda a animação `dt` segundos. `at` = onde ele deveria estar agora; `back` = a distância até quem chama (ele gira em volta do dono, não de si mesmo).
-- `open` e `roar` de 0 a 1 = abrir os braços na chegada e gritar; `k` = tamanho do modelo
function GuardiaoAnima.step(s: State, dt: number, at: CFrame, back: number, clock: number, open: number, roar: number, k: number)
	dt = clamp(dt, 1 / 240, 0.1)
	local pivot = (at * CF(0, 0, -back)).Position
	local yaw = heading(at)
	if not s.started or (pivot - s.last).Magnitude > 30 then -- nasceu agora ou foi teleportado: sem arrastar o corpo pelo mapa
		s.started, s.pivot, s.drift, s.yaw, s.spin, s.last, s.lastYaw = true, pivot, Vector3.zero, yaw, 0, pivot, yaw
	end
	local since = clock - s.clipAt
	local u = since / s.hit
	local busy = if s.clip and u < 3.3 then 1 - smooth((u - 1.7) / 1.4) else 0
	-- quanto o dono anda e vira, em proporção
	local blend = 1 - exp(-dt * 9)
	local moved = ANG(0, yaw, 0):VectorToObjectSpace((pivot - s.last) / dt)
	s.speed = s.speed:Lerp(V(clamp(moved.X / 22, -1, 1), clamp(-moved.Y / 40, -1, 1), clamp(-moved.Z / 22, -1, 1)), blend)
	local flat = V(s.speed.X, 0, s.speed.Z).Magnitude
	s.turn += (clamp(((yaw - s.lastYaw + math.pi) % TAU - math.pi) / dt / 6, -1, 1) - s.turn) * blend
	s.last, s.lastYaw = pivot, yaw
	local walk = clamp(flat * 1.5, 0, 1) * (1 - busy)
	s.stride += dt * (3.2 + 4.5 * flat) * (if walk > 0.03 then 1 else 0)
	local calm = (1 - 0.75 * walk) * (1 - 0.8 * busy) * (1 - 0.7 * open)
	local joints, goal, x, v = s.rig.joints, s.goal, s.x, s.v
	for j, joint in ipairs(joints) do
		local o = (j - 1) * CHANNELS
		for i = 1, CHANNELS do
			local g = rest(s, joint, i, clock, open, roar, walk, calm)
			if s.clip and u < 3.3 then
				g += sample(s.clip, (since - joint.late) / s.hit, joint.name, i)
			end
			goal[o + i] = g
		end
	end
	-- o golpe endurece as molas para a mão chegar na hora; depois elas afrouxam e o corpo balança até parar
	local snap = if s.clip and u < 1.35 then 1 else busy * 0.5
	local n = math.ceil(dt * 100)
	local h = dt / n
	for _ = 1, n do
		for j, joint in ipairs(joints) do
			local w = TAU * (joint.freq + (10 - joint.freq) * snap + 2.5 * math.max(open, roar))
			local d = joint.damp + (0.9 - joint.damp) * snap
			local o = (j - 1) * CHANNELS
			for c = o + 1, o + CHANNELS do
				v[c] += ((goal[c] - x[c]) * w * w - 2 * d * w * v[c]) * h
				x[c] += v[c] * h
			end
		end
		-- o corpo inteiro vai atrás do dono: chega um pouco depois e assenta
		local wp = TAU * 3.4
		s.drift += ((pivot - s.pivot) * wp * wp - s.drift * 2 * 0.85 * wp) * h
		s.pivot += s.drift * h
		local wy = TAU * (2.6 + 5 * snap)
		s.spin += (((yaw - s.yaw + math.pi) % TAU - math.pi) * wy * wy - s.spin * 2 * 0.8 * wy) * h
		s.yaw += s.spin * h
	end
	local gap = s.pivot - pivot -- nunca longe a ponto de o dono sair de dentro da guarda
	local most = 0.75 * k
	if gap.Magnitude > most then
		s.pivot = pivot + gap.Unit * most
	end
	local off = (s.yaw - yaw + math.pi) % TAU - math.pi
	s.yaw = yaw + clamp(off, -0.6, 0.6)
	s.base = CF(s.pivot) * ANG(0, s.yaw, 0) * CF(0, 0, back)
end

-- o giro da junta `j` (na ordem de `rig.joints`) agora
function GuardiaoAnima.pose(s: State, j: number, k: number): CFrame
	local o, x = (j - 1) * CHANNELS, s.x
	return CF(0, x[o + 5] * k, x[o + 4] * k) * ANG(rad(x[o + 1]), rad(x[o + 2]), rad(x[o + 3]))
end

return GuardiaoAnima
