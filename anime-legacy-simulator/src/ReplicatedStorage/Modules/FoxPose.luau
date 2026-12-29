--!strict
-- FoxPose (ModuleScript) — ReplicatedStorage > Modules > FoxPose
-- Monta a raposa Enko no CLIENTE com o modelo do arquivo .blend enviado pelo dono do jogo (SeaMeshes/Raposa*) e toca a animação que veio
-- nele (RaposaMovimento). Cada osso do esqueleto é uma peça. Por cima dela: as quatro patas pisam no chão uma de cada vez (Passadas), a coluna acompanha, o pescoço e a
-- mandíbula têm giro próprio e as nove caudas ondulam da raiz para a ponta. Cada golpe é uma pose do corpo todo (POSE).
-- A raposa anterior está guardada em guardado/raposa_antiga.

local Modules = script.Parent
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))
local FoxConfig = require(Modules:WaitForChild("FoxConfig"))
local Movimento = require(Modules:WaitForChild("RaposaMovimento"))
local CarMesh = require(Modules:WaitForChild("CarMesh"))
local Passadas = require(Modules:WaitForChild("Passadas"))

local FoxPose = {}
local A, rad, V, CF = CFrame.Angles, math.rad, Vector3.new, CFrame.new

export type State = {
	walk: number, phase: number, -- força e fase do passo
	jaw: number, crouch: number, air: number, rear: number, slam: number, -- boca aberta, agachada, no ar, de pé, e as patas cravadas no chão
	gulp: number, roar: number, charge: number, spit: number, -- puxa o ar, ruge, junta a esfera e arremessa
	dash: number, rage: number, sleep: number, fall: number,
	look: number, nod: number, -- para onde a cabeça vira
	aim: number, kick: number, -- segura a esfera pronta, e o tranco do disparo
}
export type Rig = { Folder: Folder, Parts: { BasePart }, Offsets: { CFrame }, Owners: { number }, Bones: { [string]: { n: number } }, Tails: { { first: number } }, Frames: { [string]: CFrame }, Size: number, Clock: number, Last: number, Walk: Passadas.Walk?, Beat: number, Landed: { Vector3 } }

local OPEN = 61 / 24 -- segundo da animação do arquivo em que a boca está aberta (quadro 62)
local FANG = V(0, 8, -53) -- na frente da boca

local slot: { [string]: number } = {}
for i, name in ipairs(Movimento.Bones) do
	slot[name] = i
end
local clip = Movimento.Clips[1]
local keys: { { CFrame } } = {}
do
	local data, at = CarMesh.decode(clip.Data), 0
	for f = 1, clip.Frames do
		local pose = table.create(#Movimento.Bones)
		for i = 1, #Movimento.Bones do
			local function read(k: number): number
				return buffer.readi16(data, at + k * 2)
			end
			pose[i] = CF(read(0) / 200, read(1) / 200, read(2) / 200, read(3) / 32767, read(4) / 32767, read(5) / 32767, read(6) / 32767)
			at += 14
		end
		keys[f] = pose
	end
end

function FoxPose.blank(): State
	return { walk = 0, phase = 0, jaw = 0, crouch = 0, air = 0, rear = 0, slam = 0, gulp = 0, roar = 0, charge = 0, spit = 0, dash = 0, rage = 0, sleep = 0, fall = 0, look = 0, nod = 0, aim = 0, kick = 0 }
end

function FoxPose.new(size: number, parent: Instance): Rig
	local folder = Instance.new("Folder")
	folder.Name = "Enko"
	local rig: Rig = { Folder = folder, Parts = {}, Offsets = {}, Owners = {}, Bones = {}, Tails = {}, Frames = {}, Size = size, Clock = 0, Last = 0, Walk = nil, Beat = 0, Landed = {} }
	for name, piece in pairs(SeaMesh.pieces("Raposa")) do
		local part, offset = SeaMesh.clone(piece, size, folder)
		part.CastShadow = false -- a do chão é feita por FoxClient; a luz do arquivo já está na pintura
		table.insert(rig.Parts, part)
		table.insert(rig.Offsets, offset)
		local bone = if string.find(name, "Olhos") then "Cabeca" else (string.gsub(name, "^%w+%-", ""))
		table.insert(rig.Owners, slot[bone] or 1)
		if name == bone then
			rig.Bones[bone] = { n = #rig.Parts }
		end
	end
	rig.Bones.Body = rig.Bones.Quadril or { n = 1 }
	for k = 1, FoxConfig.Tails do
		local last = rig.Bones["C0" .. k .. "_5"] or rig.Bones.Body
		rig.Tails[k] = { first = last.n - FoxConfig.TailSegments + 1 }
	end
	folder.Parent = parent
	return rig
end

-- onde a esfera fica: na frente da boca, seguindo a cabeça
function FoxPose.mouth(rig: Rig): Vector3?
	local head = rig.Frames.Cabeca
	return if head then head * (FANG * rig.Size) else nil
end
-- ponta da cauda `i` (de 1 a 9)
function FoxPose.tip(rig: Rig, i: number): Vector3
	local name = "C0" .. i .. "_5"
	local at = rig.Frames[name]
	return if at then at * (Movimento.Joints[name .. "Ponta"] * rig.Size) else Vector3.zero
end

--------------------------------------------------------------------------------
-- ESQUELETO: quem carrega quem
--------------------------------------------------------------------------------
local PARENT: { [string]: string } = { Quadril = "Raiz", Torax = "Quadril", Pescoco = "Torax", Cabeca = "Pescoco", OrelhaD = "Cabeca", OrelhaE = "Cabeca" }
for i = 1, 9 do
	for j = 1, 5 do
		PARENT["C0" .. i .. "_" .. j] = if j == 1 then "Quadril" else "C0" .. i .. "_" .. (j - 1)
	end
end
local J = Movimento.Joints
type Leg = { up: string, low: string, heel: string?, foot: string, from: string, side: number, front: boolean, home: Vector3, turn: number, trot: number }
local LEGS: { Leg } = {} -- ordem do passo: traseira direita, dianteira direita, traseira esquerda, dianteira esquerda; na fúria, em diagonal (trote)
for _, l in ipairs({ { "D", false, 0, 0 }, { "D", true, 0.75, 0.5 }, { "E", false, 0.5, 0.5 }, { "E", true, 0.25, 0 } }) do
	local q, front = l[1] :: string, l[2] :: boolean
	local side = if q == "D" then 1 else -1
	table.insert(LEGS, { up = (if front then "Braco" else "Coxa") .. q, low = (if front then "Antebraco" else "Perna") .. q, heel = if front then nil else "Tarso" .. q, foot = (if front then "Mao" else "Pe") .. q,
		from = if front then "Torax" else "Quadril", side = side, front = front, home = if front then V((if q == "D" then 18.7 else 24) * side, 0, -17) else V(15.2 * side, 0, 36), turn = l[3] :: number, trot = l[4] :: number })
end
local REACH = 7.5
local openJaw: CFrame -- a boca aberta do arquivo, medida a partir da cabeça
do
	local at = math.floor(OPEN / clip.Time * clip.Frames + 0.5) % clip.Frames + 1
	openJaw = keys[at][slot.Cabeca]:Inverse() * keys[at][slot.Mandibula]
end

-- A POSE DE CADA MOMENTO. y e z = o corpo sobe e recua; o resto em graus: + ergue. tail = joga as caudas para trás (+) ou curva por cima do corpo (-); fan = abre o leque
type Whole = { y: number?, z: number?, hips: number?, chest: number?, neck: number?, head: number?, tail: number?, fan: number? }
local POSE: { [string]: Whole } = {
	crouch = { y = -3.3, z = 2.2, hips = 3, chest = -9, neck = 6, head = 9, tail = 5 },
	air = { y = 2, hips = 7, chest = 7, neck = -4, head = -4, tail = 7 },
	rear = { y = 4, z = 2.75, hips = 20, chest = 15, neck = 2, head = -22, tail = -4, fan = 1.25 },
	slam = { y = -3.3, z = -2.75, hips = -4, chest = -13, neck = -5, head = 14, tail = -5 },
	gulp = { y = -1.65, z = 3.3, hips = 3, chest = 9, neck = 17, head = -6, tail = -3 },
	roar = { y = 1, z = -2.75, hips = -2, chest = 3, neck = -9, head = 15, tail = -3, fan = 1.35 },
	charge = { y = -1.65, z = 1.65, hips = 4, chest = 11, neck = 21, head = 15, tail = -10, fan = 1.2 },
	aim = { y = -2.75, z = 3.3, hips = 2, chest = 2, neck = 13, head = -9, tail = -12, fan = 0.8 },
	spit = { y = -1, z = -6, hips = 0, chest = -1, neck = 5, head = 6, tail = 9, fan = 1.3 },
	kick = { y = 1, z = 4.95, hips = 3, chest = 7, neck = 9, head = 5, tail = 5 },
	dash = { y = -2.2, hips = -2, chest = -4, neck = -10, head = 10, tail = 13, fan = 0.55 },
	rage = { y = -1.1, chest = -3, neck = -7, head = 8, tail = -2, fan = 1.15 },
	sleep = { y = -2.75, chest = -5, neck = -13, head = -2, tail = 5, fan = 0.9 },
}

local frames: { CFrame } = {}
local bones: { CFrame } = {}
local extra: { [string]: CFrame } = {} -- o que se soma à animação do arquivo, por osso
-- `foot` = lugar no chão, olhando para a frente; `t` = relógio. Devolve as peças e onde cada uma vai
function FoxPose.pose(rig: Rig, foot: CFrame, t: number, s: State): ({ BasePart }, { CFrame })
	local dt = if rig.Last > 0 then math.clamp(t - rig.Last, 0, 0.1) else 0
	rig.Last = t
	local long, k = clip.Time, rig.Size
	rig.Clock = (rig.Clock + dt * (1 + s.rage * 0.5) * (1 - s.sleep * 0.7) * (1 - s.fall)) % long
	local x = rig.Clock / long * clip.Frames
	local i = math.floor(x)
	local from, to, mix = keys[i % clip.Frames + 1], keys[(i + 1) % clip.Frames + 1], x - i
	local function raw(n: number): CFrame
		return from[n]:Lerp(to[n], mix)
	end

	-- as patas
	local walk = rig.Walk
	if not walk then
		local homes = {}
		for n, l in ipairs(LEGS) do
			homes[n] = { home = l.home * k, turn = l.turn }
		end
		walk = Passadas.new(foot, homes, { reach = REACH * k, lift = 6.5 * k, duty = 0.76, girth = 30 * k, slow = 0.34, fast = 1.3 })
		rig.Walk = walk
	end
	local w = walk :: Passadas.Walk
	w.rules.duty = 0.76 - 0.14 * s.rage
	for n, l in ipairs(LEGS) do
		local f = w.feet[n]
		f.turn = l.turn + ((if l.trot == 0 and l.turn > 0 then 0 else l.trot) - l.turn) * s.rage
		f.home = V(l.home.X + (if l.front then l.side * 3 * (s.charge + s.aim + s.spit + s.roar) else 0), 0, l.home.Z - (if l.front then 13 * s.slam + 4 * (s.charge + s.aim) else 0)) * k
	end
	Passadas.step(w, foot, dt)
	local free = math.clamp(math.max(s.air, s.dash, s.fall) * 1.6, 0, 1) -- sem as patas no chão
	table.clear(rig.Landed)
	if free < 0.3 then
		for _, f in ipairs(w.landed) do
			table.insert(rig.Landed, f.plant)
		end
	end
	local going = math.clamp(w.speed / (6 * k), 0, 1) * (1 - free)
	local a = w.phase * math.pi * 2
	local gallop = t * 11
	local leap = s.dash

	-- a pose do momento
	local y, z, hips, chest, neck, head, tail, fan = 0, 0, 0, 0, 0, 0, 0, 1
	for name, p in pairs(POSE) do
		local power = (s :: any)[name] :: number
		if power > 0.002 then
			y += (p.y or 0) * power
			z += (p.z or 0) * power
			hips += (p.hips or 0) * power
			chest += (p.chest or 0) * power
			neck += (p.neck or 0) * power
			head += (p.head or 0) * power
			tail += (p.tail or 0) * power
			fan += ((p.fan or 1) - 1) * power
		end
	end
	local sin, cos = math.sin, math.cos
	local shake = (s.roar + 0.7 * s.aim + 0.35 * s.charge) * sin(t * 47) * 0.35
	-- andando: o quadril balança para o lado da pata que está no chão, o peito responde ao contrário, a cabeça fica firme
	y += (0.7 * cos(a * 2) - 0.6) * going + 2.4 * sin(gallop) * leap
	hips += 1.6 * sin(a * 2 - 0.6) * going + 7 * sin(gallop + 0.5) * leap
	chest += -1.8 * sin(a * 2 - 1.2) * going - 12 * sin(gallop) * leap
	neck += 2.6 * sin(a * 2 - 1.9) * going + 5 * sin(gallop - 0.6) * leap + s.nod * 10
	head += -1.4 * sin(a * 2 - 2.3) * going + 3 * sin(gallop - 1) * leap
	local sway = sin(a - 0.4) * going
	local turnBack = 0
	do -- ao virar, a cabeça vai na frente e as caudas ficam para trás
		local f = foot:VectorToObjectSpace(w.move)
		turnBack = math.clamp(f.X / (12 * k), -1, 1)
	end
	local body = CF(shake + 1.1 * sway, y, z) * CF(0, 0, 0)
	if s.fall > 0.001 then
		body = CF(0, s.fall * 9, 0) * A(0, 0, rad(s.fall * 82)) * body
	end
	local function spin(name: string, px: number, py: number, pz: number)
		local n = slot[name]
		local parent = PARENT[name]
		local base = if parent then extra[parent] else body
		local q = raw(n) * J[name]
		extra[name] = base * CF(q) * CFrame.fromOrientation(rad(px), rad(py), rad(pz)) * CF(-q)
	end
	extra.Raiz = body
	spin("Quadril", hips, 4.5 * sway, 3.5 * sway)
	spin("Torax", chest - hips * 0.35, -8 * sway, -5 * sway)
	spin("Pescoco", neck, 2.5 * sway + math.deg(s.look) * 0.55 - 8 * turnBack, 1.5 * sway)
	spin("Cabeca", head, 1.5 * sway + math.deg(s.look) * 0.5 - 6 * turnBack, 1.2 * sin(t * 0.9) + shake * 3)
	local ears = -14 * math.min(1, s.rage * 0.5 + s.roar + s.aim) -- orelhas para trás quando ataca
	local twitch = math.max(0, sin(t * 0.8) - 0.93) * 120 * sin(t * 30)
	spin("OrelhaD", -ears, twitch * 0.2, 0)
	spin("OrelhaE", -ears, 0, 0)
	-- as nove caudas: a onda nasce na raiz e chega na ponta depois
	rig.Beat += dt * (1.1 + 0.9 * s.rage + 1.6 * s.roar + 2.2 * s.charge + 2.4 * s.dash + 0.5 * going) * (1 - 0.7 * s.sleep)
	local wave = (3.4 + 1.6 * going + 1.6 * s.rage + 2 * s.roar + 1.4 * s.charge + 4 * s.spit) * (1 - 0.6 * s.sleep) * (1 - 0.9 * s.fall)
	for one = 1, 9 do
		local seat = (5 - one) / 4 -- 1 = a da direita, -1 = a da esquerda
		local own = one * 1.37
		for j = 1, 5 do
			local late = j * 0.75
			local grow = 0.5 + j * 0.22
			local px = tail * (if j == 1 then 0.6 else 1) + wave * grow * sin(rig.Beat * 1.3 - late + own)
			local py = wave * grow * 0.8 * sin(rig.Beat - late + own * 1.7) + 3 * sin(a - late * 0.7) * going + 5 * turnBack
			local pz = if j == 1 then -seat * (fan - 1) * 34 else 0
			spin("C0" .. one .. "_" .. j, px, py, pz)
		end
	end

	-- junta com a animação do arquivo
	local function put(name: string, at: CFrame)
		at = foot * (CF(at.Position * k) * at.Rotation)
		bones[slot[name]] = at
		rig.Frames[name] = at
	end
	for name, more in pairs(extra) do
		put(name, more * raw(slot[name]))
	end
	do
		local skull = raw(slot.Cabeca)
		local jaw = (skull:Inverse() * raw(slot.Mandibula)):Lerp(openJaw, math.clamp(s.jaw, 0, 1))
		put("Mandibula", extra.Cabeca * skull * jaw * CF(J.Mandibula) * A(rad(-9 * math.max(0, s.jaw - 1) / 0.25), 0, 0) * CF(-J.Mandibula))
	end
	for n, l in ipairs(LEGS) do
		local f = w.feet[n]
		local base = extra[l.from] * raw(slot[l.from])
		local ankle = J[l.foot]
		local spot = foot:PointToObjectSpace(f.at) / k
		local raise = f.lift / (6.5 * k)
		local back = math.clamp((spot.Z - f.home.Z / k) / REACH, -1.4, 1.4) -- quanto a pata está para trás do lugar dela
		local roll = if f.down then -16 * math.max(0, back) else -46 * raise * (1 - f.swing) + 18 * raise * f.swing
		local goal = V(spot.X, spot.Y + ankle.Y, spot.Z)
		if l.front then
			local lifted = V(17 * l.side, 33, -34) -- as duas patas no alto, prontas para cravar
			goal = goal:Lerp(lifted, s.rear)
			roll += 50 * s.rear
		end
		if free > 0.01 then -- no ar: esticadas no salto, abrindo e fechando na corrida
			local stretch = s.air * (if l.front then -13 else 12) + leap * (if l.front then -14 * sin(gallop + l.side * 0.25) - 3 else 14 * sin(gallop + 0.4 + l.side * 0.25) + 2)
			local hang = V(13 * l.side, 5 + (if l.front then 5 else 3) * (s.air + leap * (0.5 + 0.5 * cos(gallop))), l.home.Z + stretch)
			if s.fall > 0.01 then
				hang = V(17 * l.side, ankle.Y + 3, l.home.Z)
			end
			goal = goal:Lerp(body * hang, free)
			roll = roll * (1 - free) - 30 * free
		end
		goal += V(0, (if l.front then 7 else 6) * math.sin(rad(math.clamp(-roll, 0, 80))) * (1 - free), 0) -- pata inclinada: o pulso sobe e a garra continua no chão
		local hip = base * J[l.up]
		local bend = J[l.low] - (J[l.up] + (if l.heel then J[l.heel] else ankle)) / 2 -- para que lado o joelho aponta, como no arquivo
		if l.heel then -- pata de trás: o calcanhar inclina quando ela fica para trás, e a perna alcança
			local heel0 = J[l.heel]
			local full = (heel0 - J[l.up]).Magnitude
			local tilt = CFrame.fromOrientation(rad(roll * 0.8), 0, 0)
			for more = 1, 7 do -- corpo baixo: o calcanhar cede para trás, em vez de a coxa dobrar toda
				if (goal + tilt * (heel0 - ankle) - hip).Magnitude >= full * 0.95 then
					break
				end
				tilt = CFrame.fromOrientation(rad(roll * 0.8 + more * 7), 0, 0)
			end
			local up, low, heel = Passadas.limb(base, J[l.up], J[l.low], heel0, hip, goal + tilt * (heel0 - ankle), base:VectorToWorldSpace(bend))
			put(l.up, up)
			put(l.low, low)
			local ankleAt = heel + tilt * (ankle - heel0)
			put(l.heel, CF(heel) * tilt * CF(-heel0))
			put(l.foot, CF(ankleAt) * A(rad(roll * 0.6), 0, 0) * CF(-ankle))
		else
			local up, low, wrist = Passadas.limb(base, J[l.up], J[l.low], ankle, hip, goal, base:VectorToWorldSpace(bend))
			put(l.up, up)
			put(l.low, low)
			put(l.foot, CF(wrist) * A(rad(roll), 0, 0) * CF(-ankle))
		end
	end
	rig.Frames.Head = rig.Frames.Cabeca * CF(Movimento.Joints.Cabeca * k)
	for n, owner in ipairs(rig.Owners) do
		frames[n] = bones[owner] * rig.Offsets[n]
	end
	return rig.Parts, frames
end

function FoxPose.destroy(rig: Rig)
	rig.Folder:Destroy()
end

return FoxPose
