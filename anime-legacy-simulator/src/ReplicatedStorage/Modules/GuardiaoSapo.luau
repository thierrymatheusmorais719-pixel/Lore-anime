--!strict
-- GuardiaoSapo (ModuleScript) — ReplicatedStorage > Modules > GuardiaoSapo
-- O corpo do Gamabunta, que se mexe como um sapo: descansa agachado com as mãos no chão, respira, coaxa balançando a cabeça e pisca; anda aos saltos (encolhe, empurra o chão com as
-- pernas, estica no ar, recolhe e cai com as mãos primeiro) e luta sacando a espada das costas, com a palma, com o corpo e num salto enorme.
-- Só conta, no CLIENTE; quem desenha é o GuardiaoDono. Pés e mãos têm um lugar marcado, e o joelho e o cotovelo saem da conta (dois ossos).
-- Medidas do modelo (tools/fauna/gama_dono.py): frente = -Z, D = lado direito dele = +X.

local GuardiaoSapo = {}
local V, CF = Vector3.new, CFrame.new
local ZERO, UP = Vector3.zero, Vector3.yAxis
local rad, sin, clamp, exp = math.rad, math.sin, math.clamp, math.exp
local TAU = math.pi * 2

local NECK = V(0, 5.6, 0.4)
local SHOULDER, ELBOW, WRIST = V(3.8, 6.1, -1.1), V(5.7, 4.1, -2.9), V(6.45, 2.6, -3.6)
local HIP, KNEE, ANKLE = V(2.2, 1.5, 1.9), V(6.1, 1.9, -1.2), V(3.3, 0.5, 1.9)
local EYE = V(1.54, 7.33, -4.52)
local HAND = V(5.9, 1.5, -4.3) -- o pulso com a mão apoiada no chão
local FOOT = 6.1 -- do tornozelo à ponta dos dedos: com o calcanhar no alto, é a ponta que encosta no chão
local WAIST = V(0, 1.6, 1.4) -- em volta de onde o corpo gira
local PERIOD, STANCE = 1.16, 0.4 -- um salto inteiro, em segundos, e a parte dele com os pés no chão

-- um momento de um golpe. D e E = onde fica cada pulso (E já do lado esquerdo); RD e RE = para onde a mão aponta, em graus; jump = altura do salto
type Pose = { hip: Vector3?, body: Vector3?, head: Vector3?, D: Vector3?, E: Vector3?, RD: Vector3?, RE: Vector3?, jump: number? }
type Key = { t: number, pose: Pose, power: number? } -- t em frações do tempo da batida; power > 1 = chega acelerando
type Move = { keys: { Key }, sword: { number }? } -- sword = de quando a quando a espada está na mão
export type Body = { bones: { [string]: CFrame }, landed: { Vector3 }, gesture: (name: string, hit: number) -> (), step: (at: CFrame, dt: number, now: number) -> CFrame, jolt: (power: number) -> (), armed: boolean, height: number }

local SHEATH: Pose = { body = V(2, -16, 0), head = V(0, 14, 0), D = V(5.9, 5.3, 0.2), RD = V(60, -20, 0) }
local MOVES: { [string]: Move } = {
	D = { sword = { 0.3, 2.35 }, keys = { -- saca a espada das costas, ergue alto e desce o corte até o chão
		{ t = 0.3, pose = SHEATH }, { t = 0.62, pose = { hip = V(0, 1.1, 0.5), body = V(16, -14, 0), head = V(-6, 12, 0), D = V(4.8, 10.4, -1.6), RD = V(112, 0, 0), E = V(-6.4, 3.4, -4.4) } },
		{ t = 1, power = 2.4, pose = { hip = V(0, -0.6, -1.5), body = V(-15, 12, 0), head = V(10, -10, 0), D = V(3.4, 3.2, -5.6), RD = V(-4, 8, 0), E = V(-6.6, 2.4, -2.6) } },
		{ t = 1.45, pose = { hip = V(0, -0.7, -1.6), body = V(-17, 14, 0), head = V(12, -12, 0), D = V(3.2, 2.9, -5.6), RD = V(-6, 10, 0), E = V(-6.6, 2.2, -2.4) } },
		{ t = 2.3, pose = SHEATH }, { t = 3, pose = {} } } },
	D2 = { sword = { 0.3, 2.35 }, keys = { -- corte deitado, da direita para a esquerda
		{ t = 0.3, pose = SHEATH }, { t = 0.62, pose = { hip = V(0.4, 0.4, 0.4), body = V(3, -34, 4), head = V(0, 30, 0), D = V(7.6, 5.6, -0.8), RD = V(6, -84, 0), E = V(-6.2, 3.2, -4.8) } },
		{ t = 1, power = 1.8, pose = { hip = V(-0.3, -0.4, -1.4), body = V(-9, 24, -3), head = V(6, -20, 0), D = V(4, 4.2, -5.4), RD = V(-4, 16, 0), E = V(-6.8, 3, -1.8) } },
		{ t = 1.4, pose = { hip = V(-0.4, -0.4, -1.4), body = V(-9, 40, -4), head = V(6, -34, 0), D = V(2.4, 4.4, -5.6), RD = V(-2, 62, 0), E = V(-6.8, 3, -1.4) } },
		{ t = 2.3, pose = SHEATH }, { t = 3, pose = {} } } },
	E = { keys = { -- ergue a mão e esmaga
		{ t = 0.55, pose = { hip = V(0, 0.9, 0.5), body = V(15, 16, 0), head = V(-6, -14, 0), E = V(-5, 10.2, -2.6), RE = V(70, 0, 0) } },
		{ t = 1, power = 2.4, pose = { hip = V(0, -0.8, -1.7), body = V(-17, -14, 0), head = V(12, 12, 0), E = V(-4, 1.7, -5.6), RE = V(20, 0, 0) } },
		{ t = 1.5, pose = { hip = V(0, -0.9, -1.7), body = V(-18, -15, 0), head = V(14, 12, 0), E = V(-4, 1.6, -5.6), RE = V(20, 0, 0) } }, { t = 2.5, pose = {} } } },
	E2 = { keys = { -- encolhe e salta de cabeça
		{ t = 0.5, pose = { hip = V(0, -1, 1), body = V(5, 0, 0), head = V(8, 0, 0) } }, { t = 0.75, pose = { hip = V(0, 0.8, -0.6), body = V(12, 0, 0), head = V(-4, 0, 0), D = V(6.6, 4, -1.2), E = V(-6.6, 4, -1.2), jump = 2.6 } },
		{ t = 1, power = 1.6, pose = { hip = V(0, -0.7, -2.4), body = V(-16, 0, 0), head = V(-10, 0, 0), D = V(6.8, 2.2, -2.2), E = V(-6.8, 2.2, -2.2) } },
		{ t = 1.4, pose = { hip = V(0, -1, -2.2), body = V(-15, 0, 0), head = V(2, 0, 0) } }, { t = 2.4, pose = {} } } },
	Dois = { keys = { -- o salto enorme: some para cima de braços abertos e cai com o corpo inteiro
		{ t = 0.28, pose = { hip = V(0, -1.2, 0.5), body = V(-8, 0, 0), head = V(16, 0, 0) } }, { t = 0.64, pose = { hip = V(0, 0.8, 0), body = V(20, 0, 0), head = V(-4, 0, 0), D = V(8, 7.6, -2.6), E = V(-8, 7.6, -2.6), jump = 7.5 } },
		{ t = 1, power = 2, pose = { hip = V(0, -1.3, -1.2), body = V(-12, 0, 0), head = V(10, 0, 0), D = V(6.6, 1.5, -4.6), E = V(-6.6, 1.5, -4.6) } },
		{ t = 1.6, pose = { hip = V(0, -1.4, -1.2), body = V(-13, 0, 0), head = V(14, 0, 0), D = V(6.6, 1.5, -4.6), E = V(-6.6, 1.5, -4.6) } }, { t = 2.8, pose = {} } } },
}
GuardiaoSapo.Moves = MOVES

local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function side(p: Vector3, s: number): Vector3
	return V(p.X * s, p.Y, p.Z)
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
local function frame(from: Vector3, to: Vector3, pole: Vector3): CFrame -- base de um osso: olha para a ponta, com o joelho para cima
	local dir = to - from
	return if dir.Magnitude > 1e-3 then CFrame.lookAt(from, to, pole) else CF(from)
end
-- dois ossos: do começo A até o alvo; devolve o meio e a ponta. `bend` = para que lado a junta aponta
local function reach(a: Vector3, goal: Vector3, one: number, two: number, bend: Vector3): (Vector3, Vector3)
	local way = goal - a
	local long = clamp(way.Magnitude, math.abs(one - two) + 0.05, one + two - 0.02)
	local dir = if way.Magnitude > 1e-3 then way.Unit else -UP
	local along = (one * one - two * two + long * long) / (2 * long)
	local out = bend - dir * bend:Dot(dir)
	out = if out.Magnitude > 1e-3 then out.Unit else UP
	return a + dir * along + out * math.sqrt(math.max(0, one * one - along * along)), a + dir * long
end
local ARM1, ARM2 = (ELBOW - SHOULDER).Magnitude, (WRIST - ELBOW).Magnitude
local LEG1, LEG2 = (KNEE - HIP).Magnitude, (ANKLE - KNEE).Magnitude

-- valor de um campo do golpe agora: sai do repouso, passa pelos momentos e volta a ele. O segundo número é quanto o golpe manda (0 = repouso)
local function sample(keys: { Key }, field: string, u: number, rest: any): any
	local before, from = 0, rest
	for _, k in ipairs(keys) do
		local to = (k.pose :: any)[field]
		if to == nil then
			to = rest
		end
		if u < k.t then
			local x = clamp((u - before) / (k.t - before), 0, 1)
			x = if k.power then x ^ k.power else smooth(x)
			return if typeof(rest) == "number" then from + (to - from) * x else from:Lerp(to, x)
		end
		before, from = k.t, to
	end
	return rest
end

type Spring = { x: Vector3, v: Vector3, freq: number, damp: number }
function GuardiaoSapo.new(at: CFrame, scale: number, blow: number): Body
	local bones: { [string]: CFrame } = {}
	local springs: { [string]: Spring } = {}
	local function spring(name: string, x: Vector3, freq: number, damp: number)
		springs[name] = { x = x, v = ZERO, freq = freq, damp = damp }
	end
	spring("hip", ZERO, 3.4, 0.5) -- o corpo é pesado e gelatinoso: passa do ponto e volta
	spring("body", ZERO, 3, 0.55)
	spring("head", ZERO, 2.6, 0.45)
	spring("D", V(7.6, 6.6, -2.4), 4.6, 0.7)
	spring("E", V(-7.6, 6.6, -2.4), 4.6, 0.7)
	spring("RD", ZERO, 4, 0.6)
	spring("RE", ZERO, 4, 0.6)
	local self = { bones = bones, landed = {}, armed = false, height = 0 } :: any
	local born, last = os.clock(), at.Position
	local cycle, speed, swirl = 0, 0, 0
	local move: Move? = nil
	local struck, hitTime, turnSide = -10, 0.4, { D = 0, E = 0 }
	local airborne, first = true, true
	local feet: { [string]: Vector3 } = {} -- onde cada pé está plantado, no mundo
	local kept: { [string]: Vector3 } = {} -- o tornozelo no quadro anterior: do chão para o ar ele não dá salto
	local heading: number? = nil

	self.gesture = function(name: string, hit: number)
		if name == "D" or name == "E" then -- cada mão alterna entre dois golpes
			turnSide[name] += 1
			name = if turnSide[name] % 2 == 0 then name .. "2" else name
		end
		move, struck, hitTime = MOVES[name] or MOVES.Dois, os.clock(), math.max(0.12, hit)
	end
	self.jolt = function(power: number)
		springs.body.v += V(70 * power, 0, 40 * power * (if cycle % 2 < 1 then 1 else -1))
		springs.hip.v += V(0, -7 * power, 4 * power)
	end
	self.step = function(goal: CFrame, dt: number, now: number): CFrame
		table.clear(self.landed)
		dt = clamp(dt, 1 / 240, 0.1)
		-- para onde ele olha: o corpo vira macio, em vez de girar duro com o dono
		local look = goal.LookVector
		local want = math.atan2(-look.X, -look.Z)
		local facing = heading or want
		local off = (want - facing + math.pi) % TAU - math.pi
		facing += off * (1 - exp(-dt * 7))
		heading = facing
		swirl += (clamp(off * 2, -1, 1) - swirl) * (1 - exp(-dt * 6))
		local root = CF(goal.Position) * CFrame.Angles(0, facing, 0)
		local moved = ((goal.Position - last) * V(1, 0, 1)).Magnitude
		last = goal.Position
		if moved > 60 then -- teleporte
			table.clear(feet)
			moved = 0
		end
		speed += (moved / dt - speed) * (1 - exp(-dt * 8))
		local u = (now - struck) / hitTime
		local keys = move and move.keys
		if keys and u >= keys[#keys].t then
			move, keys = nil, nil
		end

		-- a chegada: cai do céu de pernas esticadas
		local since = (now - born) / blow
		local fall = math.max(0, 1 - since * since) * 130 / scale
		local height, squash, pitch, tuck, stretch = 0, 0, 0, 0, 0
		if fall > 0 then
			height = fall
			pitch, stretch = 10, 0.7
		elseif not keys and (speed > 3 or cycle % 1 > 0.02) then -- o salto
			local before = cycle % 1
			cycle += dt / PERIOD
			local c = cycle % 1
			if speed <= 3 and (c < before or c < STANCE) then -- parou: não começa outro salto
				cycle, c = 0, 0
			end
			if c < STANCE then
				local k = c / STANCE
				squash = -1.2 * sin(clamp(k / 0.75, 0, 1) * math.pi) + 1.5 * smooth((k - 0.7) / 0.3) -- cede na queda, encolhe e empurra
				pitch = -9 * (1 - smooth(k / 0.6)) - 15 * smooth((k - 0.6) / 0.4) -- quem pula para a frente se joga para a frente
			else
				local k = (c - STANCE) / (1 - STANCE)
				height = 4 * k * (1 - k) * (1.8 + 2 * clamp(speed / 26, 0, 1))
				squash = 1.5 * (1 - smooth(k / 0.6))
				pitch = -15 - 9 * sin(k * math.pi) + 6 * smooth((k - 0.6) / 0.4)
				stretch = 1 - smooth((k - 0.12) / 0.6)
				tuck = sin(k * math.pi)
			end
		end
		if not keys and fall <= 0 then -- o corpo fica no lugar enquanto encolhe e avança no ar, em vez de deslizar sempre igual
			local c, mid = cycle % 1, STANCE / 2
			root = CF(root.LookVector * (-0.85 * speed * PERIOD * (sin(TAU * (c - mid)) + sin(TAU * mid)) / TAU)) * root
		end
		local jump = if keys then sample(keys, "jump", u, 0) else 0
		if jump > 0.05 then
			height += jump
			tuck = clamp(jump / 5, 0, 1) * 0.6
			stretch = 0.5
		end
		local air = height > 0.12
		self.height = height
		if airborne and not air then -- pousou
			table.insert(self.landed, (root * CF(0, 0, -1 * scale)).Position)
			springs.hip.v += V(0, if first then -16 else -9, 0)
			springs.head.v += V(-70, 0, 0)
			first = false
		end
		airborne = air

		-- o descanso: respira pela barriga, coaxa, olha em volta e ajeita o peso
		local calm = if keys then 0.2 else 1 - 0.8 * clamp(speed / 8, 0, 1)
		local breath, slow = sin(now * 1.7), sin(now * 0.55)
		local croak = (pulse(now, 5.2, 0.55) + pulse(now - 0.62, 5.2, 0.75)) * calm
		local aim: { [string]: Vector3 } = {
			hip = V(slow * 0.18 * calm, breath * 0.13 * calm - 0.1 + squash, 0),
			body = V(-4 + breath * 1.3 * calm + pitch, slow * 2.5 * calm + swirl * 8, -slow * 1.6 * calm - swirl * 5),
			head = V(2 - breath * 1.6 * calm + 5 * croak - pitch * 0.55, sin(now * 0.43) * 12 * calm + swirl * 14, sin(now * 0.31) * 3 * calm),
			D = HAND, E = side(HAND, -1), RD = ZERO, RE = ZERO,
		}
		if air and not keys then -- no ar as mãos recolhem e depois vão buscar o chão
			local down = if fall > 0 then smooth((since - 0.55) / 0.45) else smooth((cycle % 1 - 0.62) / 0.3)
			for name, s in pairs({ D = 1, E = -1 }) do
				aim[name] = side(V(5.9, 2.7, -1.6):Lerp(V(5, 2.7, -6), down), s)
				aim["R" .. name] = V(-30 + 62 * down, 0, 0)
			end
			if fall > 0 then
				aim.D, aim.E = V(8, 7.4, -2.4):Lerp(aim.D, down), V(-8, 7.4, -2.4):Lerp(aim.E, down)
			end
		end
		if keys then
			for _, field in ipairs({ "hip", "body", "head", "D", "E", "RD", "RE" }) do
				aim[field] = sample(keys, field, u, aim[field])
			end
		end
		local sword = move and move.sword
		self.armed = sword ~= nil and u > sword[1] and u < sword[2]
		local snap = if keys and u < 1.15 then 1 else 0 -- no golpe as molas endurecem, para bater na hora
		local n = math.ceil(dt * 120)
		local h = dt / n
		for name, s in pairs(springs) do
			local w = TAU * (s.freq + (10 - s.freq) * snap)
			local d = s.damp + (0.95 - s.damp) * snap
			for _ = 1, n do
				s.v += ((aim[name] - s.x) * w * w - s.v * (2 * d * w)) * h
				s.x += s.v * h
			end
		end

		-- o corpo
		local lift = V(0, height, 0)
		local torso = CF(springs.hip.x + lift) * about(WAIST, turn(springs.body.x))
		bones.Corpo, bones.Cabo = torso, torso
		local head = torso * about(NECK, turn(springs.head.x))
		bones.Cabeca = head
		local shut = math.max(pulse(now, 3.7, 0.24), pulse(now - 0.3, 11.1, 0.24), if height > 0.5 and fall <= 0 then 0.25 else 0)
		for name, s in pairs({ D = 1, E = -1 }) do
			bones["Palpebra" .. name] = head * about(side(EYE, s), turn(V(38 - 142 * shut, 0, 0)))
			-- braço: apoiado, a mão fica no chão enquanto o corpo respira; no golpe ela vai com o corpo
			local shoulder = torso * side(SHOULDER, s)
			local planted = aim[name] == side(HAND, s) and not air
			local wrist = if planted then springs[name].x else torso * springs[name].x
			wrist = V(wrist.X, math.max(wrist.Y, (if self.armed and name == "D" then 1.5 else 1.4)), wrist.Z)
			local elbow, tip = reach(shoulder, wrist, ARM1, ARM2, V(s * 0.9, 0.1, 0.75))
			local pole = V(s, 0, 0)
			bones["Braco" .. name] = frame(shoulder, elbow, pole) * frame(side(SHOULDER, s), side(ELBOW, s), pole):Inverse()
			bones["Ante" .. name] = frame(elbow, tip, pole) * frame(side(ELBOW, s), side(WRIST, s), pole):Inverse()
			local palm = (if planted then CFrame.identity else torso.Rotation) * turn(springs["R" .. name].x)
			bones["Mao" .. name] = CF(tip) * palm * CF(-side(WRIST, s))
			if name == "D" then
				bones.Espada = bones.MaoD
			end
			-- perna: o pé fica plantado no mundo; no ar estica para trás, recolhe e volta para a frente
			local home = side(ANKLE, s)
			local ankle: Vector3
			local toes = 0
			if air then
				feet[name] = nil
				ankle = home + lift * 1 + (if fall > 0 then V(s * 0.3, -2.4 * (1 - smooth((since - 0.6) / 0.4)), 0.8) else V(0, -2.4 * stretch - 1.3 * (1 - stretch) * tuck, 6 * stretch + 1.4 * (1 - stretch) * tuck))
				toes = -34 * stretch - 8 * tuck
				local was = kept[name] or ankle
				ankle = was + (ankle - was) * (1 - exp(-dt * 15))
				kept[name] = ankle
				ankle = V(ankle.X, math.max(ankle.Y, home.Y + FOOT * sin(rad(-toes))), ankle.Z)
			else
				local spot = feet[name] or root * (home * scale)
				local rel = root:PointToObjectSpace(spot) / scale - home
				rel = V(rel.X, 0, rel.Z)
				if rel.Magnitude > (if speed > 3 then 3.4 else 1.1) or speed <= 3 and rel.Magnitude > 0.05 and not keys then -- parado ou virando, ajeita o pé
					rel *= if rel.Magnitude > 4 then 0.2 else exp(-dt * 9)
				end
				feet[name] = root * ((home + rel) * scale)
				ankle = home + rel
				toes = -34 * smooth((cycle % 1 / STANCE - 0.66) / 0.34) * (if keys or cycle % 1 <= 0.02 then 0 else 1)
				ankle += V(0, FOOT * sin(rad(-toes)), -FOOT * (1 - math.cos(rad(toes))))
				kept[name] = ankle
			end
			local hip = torso * side(HIP, s)
			local knee, heel = reach(hip, ankle, LEG1, LEG2, V(s, 0.35 - 0.3 * tuck, -0.75 + 0.35 * tuck))
			bones["Coxa" .. name] = frame(hip, knee, UP) * frame(side(HIP, s), side(KNEE, s), UP):Inverse()
			bones["Canela" .. name] = frame(knee, heel, UP) * frame(side(KNEE, s), home, UP):Inverse()
			bones["Pe" .. name] = CF(heel) * turn(V(toes, 0, 0)) * CF(-home)
		end
		return root
	end
	return self
end

return GuardiaoSapo
