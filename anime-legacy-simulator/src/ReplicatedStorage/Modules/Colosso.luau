--!strict
-- Colosso (ModuleScript) — ReplicatedStorage > Modules > Colosso
-- O guerreiro gigante de energia do poder Madaro Utchira: monta a malha esculpida (SeaMeshes.Colosso), acompanha o dono, anda,
-- corre, respira, bate as asas e luta com duas katanas: elas ficam na cintura e ele só saca na hora do golpe ou da defesa. Os pés ficam presos onde pisam (sem deslizar). Roda no CLIENTE e só desenha: quem conta tempo e dano é o servidor.

local RunService = game:GetService("RunService")
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local ColossoPoses = require(script.Parent:WaitForChild("ColossoPoses"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local VfxFormas = require(script.Parent:WaitForChild("VfxFormas"))
local GuardiaoForma = require(script.Parent:WaitForChild("GuardiaoForma"))
local kit = Vfx.kit
local TEX = kit.TEX

local Colosso = {}
local V, rad, sin = Vector3.new, math.rad, math.sin
local TALL = 12.45 -- altura da escultura, dos pés à ponta do cabelo
Colosso.Meters = 60
local SCALE = Colosso.Meters / 0.28 / TALL -- 1 stud = 0,28 m: 214 studs de altura
local LINE = Color3.fromRGB(196, 240, 255) -- contorno claro do desenho
local CLEAR = 0 -- corpo sólido, como na folha (e mais leve de desenhar que o meio transparente)
local INDIGO, SKY, ICE = Color3.fromRGB(40, 112, 226), Color3.fromRGB(120, 190, 255), Color3.fromRGB(214, 240, 255)
local EMBER = Color3.fromRGB(205, 205, 205)
local CORE = V(0, 11.6, -0.8) -- alto da testa, onde fica o dono
local GRIP = V(1.97, 5.71, -0.02) -- mão direita (a esquerda é o espelho)
Colosso.Height = TALL * SCALE
Colosso.Grow = Colosso.Height / 55 -- quantas vezes maior que na época em que os efeitos foram desenhados

-- quem está na testa dele vê tudo de 200 studs ou mais: o limite normal dos efeitos (350) apagaria os golpes dele
function Colosso.visible(pos: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam == nil or (cam.CFrame.Position - pos).Magnitude < (if Graphics.Current.Effects < 0.6 then 900 else 1500)
end

type Pose = ColossoPoses.Pose
type Foot = { name: string, side: number, at: Vector3, from: Vector3, u: number?, yaw: number, turn: number, tilt: number, heel: number, low: number, goal: number } -- `heel` = graus que o calcanhar levantou; `at` = onde pisa no mundo; `u` = progresso do passo no ar
export type Limb = { part: BasePart, name: string, parent: string?, joint: Vector3, center: Vector3, size: Vector3, late: number }
export type Giant = {
	forge: GuardiaoForma.Forge?,
	limbs: { Limb }, host: BasePart, model: Model, where: () -> CFrame?, born: number, leaveAt: number?, finish: number, base: CFrame, yaw: number, speed: number, stride: number,
	pose: Pose, start: Pose, move: ColossoPoses.Move?, moveAt: number, pace: number, core: Vector3, flames: { ParticleEmitter }, grown: boolean, size: number,
	feet: { Foot }, way: Vector3, lean: Vector3, hipTurn: Vector3, hipNow: Vector3, calm: number, sink: number, blades: { any }, glow: { BasePart }, guard: number, jolt: number, drawn: number, armedTill: number, flaps: { [string]: number }, step: ((pos: Vector3, power: number) -> ())?, nextPulse: number,
}
local giants: { [any]: Giant } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- para que lado um CFrame olha, em volta do eixo Y
local function heading(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

local IDLE = ColossoPoses.Idle
local SHEATHE = 2.5 -- segundos sem golpe até guardar as espadas
-- corpo de baixo: quadril, joelho e tornozelo (escultura parada); as pernas são resolvidas a partir de onde o pé pisa
local HIP, KNEE, ANKLE = V(0.62, 6.1, 0), V(0.92, 3.357, -0.14), V(1.02, 0.6, 0)
local TOE = 0.75 -- do tornozelo até a ponta em que o pé dobra
local THIGH, SHIN = (KNEE - HIP).Magnitude, (ANKLE - KNEE).Magnitude
local BACK = V(0, 0, 1)

-- monta a malha antes da hora (demora cerca de um segundo, dividido em muitos quadros)
function Colosso.preload()
	SeaMesh.pieces("Colosso")
end

function Colosso.active(key: any): boolean
	local g = giants[key]
	return g ~= nil and g.leaveAt == nil
end
-- meio do peito no mundo (nil se não houver colosso)
function Colosso.core(key: any): Vector3?
	local g = giants[key]
	return if g then g.core else nil
end

local LATE: { [string]: number } = { Torso = 0, Head = 0.3, Glow = 0.75, Linha = 0.3, Upper = 0.18, Fore = 0.32, Mao = 0.36, Punho = 0.36, Aba = 0.1, Lado = 0.1, Rabo = 0.1, Bainha = 0.55, Cabo = 0.55, Thigh = 0.12, Shin = 0.22, Foot = 0.26, Wing = 0.5, Sword = 0.6 }
local GROW = 1.15
local FORGE = 1.9 -- segundos se formando peça a peça, quando vem para ficar

local function remove(key: any, g: Giant)
	if giants[key] == g then
		giants[key] = nil
	end
	g.model:Destroy()
	for _, e in ipairs(g.flames) do
		e.Enabled = false
	end
	game:GetService("Debris"):AddItem(g.host, 1.2)
end

-- `step` é chamado a cada pisada (posição, força de 0 a 1). `where` devolve a posição do dono (no chão: o meio do corpo dele); nil = sumiu e o colosso se desfaz
-- `form` = nasce peça a peça dentro do casulo de luz (o golpe rápido do Horizonte só cresce)
function Colosso.summon(key: any, where: () -> CFrame?, time: number, step: ((pos: Vector3, power: number) -> ())?, form: boolean?)
	local start = where()
	if not start then
		return
	end
	local pieces = SeaMesh.pieces("Colosso")
	local old = giants[key]
	if old then
		remove(key, old)
	end
	local ground = start.Position + kit.GROUND
	local yaw = heading(start)
	local base = CFrame.new(ground) * CFrame.Angles(0, yaw, 0)
	local host = kit.anchor(base, time + 4, V(6, 2, 4))
	local model = Instance.new("Model")
	model.Name = "Colosso"
	local limbs: { Limb } = {}
	local function add(piece: SeaMesh.Piece, name: string, parent: string?, joint: Vector3, center: Vector3)
		local part = SeaMesh.clone(piece, SCALE, model)
		part.Name = name
		part.CastShadow = false
		part.Transparency = 1
		local kind = if LATE[name] then name else string.sub(name, 2)
		table.insert(limbs, { part = part, name = name, parent = parent, joint = joint, center = center, size = piece.size, late = LATE[kind] or 0 })
	end
	local order: { any } = {}
	for name, piece in pairs(pieces) do
		if name ~= "Sword" then
			table.insert(order, { name, piece })
		end
	end
	table.sort(order, function(a, b)
		return a[2].order < b[2].order
	end)
	for _, o in ipairs(order) do
		add(o[2], o[1], o[2].parent, o[2].joint, o[2].center)
	end
	local sword = pieces.Sword
	if sword then
		for name, s in pairs({ R = 1, L = -1 }) do
			local grip = GRIP * V(s, 1, 1)
			add(sword, name .. "Sword", name .. "Punho", grip, grip + sword.center)
		end
	end
	-- rastro de luz de verdade: um Trail do cabo à ponta de cada espada, aceso só durante os golpes; e fogo correndo pela lâmina
	local blades: { any } = {}
	local glow: { BasePart } = {}
	for _, l in ipairs(limbs) do
		if l.name == "Glow" then
			table.insert(glow, l.part)
		elseif sword and string.find(l.name, "Sword") then
			local tip, low = kit.at(l.part, V(0, 0, -l.size.Z * 0.48) * SCALE), kit.at(l.part, V(0, 0, -l.size.Z * 0.02) * SCALE)
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = tip, low
			trail.Color = ColorSequence.new(ICE, INDIGO)
			trail.Transparency = kit.seq(0, 0.25, 0.4, 0.6, 1, 1)
			trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.FaceCamera = 0.34, 0.9, 0, false
			trail.Enabled = false
			trail.Parent = l.part
			local fire = kit.emitter(l.part, TEX.glow, SKY, { Color = ColorSequence.new(SKY, INDIGO), Rate = 14, Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(1, 5), Acceleration = V(0, 9, 0), Size = kit.seq(0, 1.5, 1, 0), Transparency = kit.seq(0, 0.2, 1, 1), LightEmission = 1, Brightness = 3 })
			table.insert(blades, { trail = trail, fire = fire })
		end
	end
	-- contorno de energia: deixa a silhueta acesa mesmo de noite
	local rim = Instance.new("Highlight")
	rim.FillColor, rim.FillTransparency = SKY, 0.93
	rim.OutlineColor, rim.OutlineTransparency = LINE, 0
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.Adornee = model
	rim.Parent = model
	model.Parent = host.Parent
	-- labaredas azuis subindo dos ombros, das costas e dos pés
	local flames: { ParticleEmitter } = {}
	for _, f in ipairs({ { V(1.7, 9.5, 0.2), 9, 16 }, { V(-1.7, 9.5, 0.2), 9, 16 }, { V(0, 9.9, 1), 12, 14 }, { V(0, 6, 0.6), 12, 12 }, { V(0, 0.6, 0), 13, 16 } }) do
		local e = kit.emitter(kit.at(host, (f[1] :: Vector3) * SCALE), TEX.energy, INDIGO, { Color = ColorSequence.new(SKY, INDIGO), Rate = f[3], LockedToPart = false, Lifetime = NumberRange.new(0.6, 1.3), Speed = NumberRange.new(6, 20), SpreadAngle = Vector2.new(48, 48), EmissionDirection = Enum.NormalId.Top,
			Acceleration = V(0, 14, 0), Size = kit.seq(0, (f[2] :: number) * 0.5, 0.35, f[2], 1, 0.4), RotSpeed = NumberRange.new(-90, 90), Transparency = kit.seq(0, 1, 0.15, 0.35, 0.6, 0.6, 1, 1), Brightness = 3 })
		table.insert(flames, e)
	end
	local lamp = kit.light(host, INDIGO, 48, time, true)
	lamp.Brightness = 5
	local feet: { Foot } = {}
	for i, name in ipairs({ "RFoot", "LFoot" }) do
		local at = (base * CFrame.new(ANKLE.X * SCALE * (3 - 2 * i), 0, 0)).Position
		feet[i] = { name = name, side = 3 - 2 * i, at = at, from = at, yaw = yaw, turn = yaw, tilt = 0, heel = 0, low = 0, goal = 0 }
	end
	local forge: GuardiaoForma.Forge? = nil
	if form then
		local parts: { BasePart }, centers: { Vector3 }, names: { string } = {}, {}, {}
		for i, l in ipairs(limbs) do
			parts[i], centers[i], names[i] = l.part, l.center, l.name
		end
		forge = GuardiaoForma.begin({ host = host, rim = rim, parts = parts, centers = centers, names = names, color = INDIGO, pale = ICE, tall = Colosso.Height, blow = FORGE, low = Graphics.Current.Effects < 0.6, foot = 0 })
	end
	giants[key] = {
		forge = forge,
		limbs = limbs, host = host, model = model, where = where, born = os.clock(), finish = os.clock() + time, base = base, yaw = yaw, speed = 0, stride = 0, pose = table.clone(IDLE), start = table.clone(IDLE), move = nil, moveAt = 0, pace = 1,
		core = base * (CORE * SCALE), flames = flames, grown = false, size = SCALE, feet = feet, way = base.LookVector, lean = Vector3.zero, hipTurn = Vector3.zero, hipNow = Vector3.zero, sink = 0, calm = 0, blades = blades, glow = glow, guard = 0, jolt = 0, drawn = 0, armedTill = 0, flaps = {}, step = step, nextPulse = 0,
	}
end

-- some em pedaços de luz
function Colosso.finish(key: any)
	local g = giants[key]
	if not g or g.leaveAt then
		return
	end
	g.leaveAt = os.clock()
	kit.embers(g.core, SKY, 90, 60, 16)
	kit.energy(g.core, INDIGO, 26, 44, 9, 12)
end

local function begin(key: any, move: ColossoPoses.Move, dir: Vector3, hit: number)
	local g = giants[key]
	if not g or g.leaveAt then
		return
	end
	g.start = table.clone(g.pose) -- sai da pose em que estiver, mesmo no meio de outro golpe
	g.move, g.moveAt, g.pace = move, os.clock(), move.Hit / hit
	if (dir * V(1, 0, 1)).Magnitude > 0.05 then
		g.yaw = math.atan2(-dir.X, -dir.Z)
	end
end
-- `step` 1 a 3 = sequência do clique, batendo em `hit` segundos; `charge` = corte final (levanta as espadas por `charge` segundos)
function Colosso.strike(key: any, step: number, dir: Vector3, charge: number?, hit: number?)
	if charge then
		begin(key, ColossoPoses.Chop, dir, charge)
	else
		local move = ColossoPoses.Combo[(step - 1) % #ColossoPoses.Combo + 1]
		begin(key, move, dir, hit or move.Hit)
	end
end
-- golpe do arsenal (GameConfig.Arsenal); `hit` = segundo do último impacto
function Colosso.perform(key: any, id: string, dir: Vector3, hit: number)
	local move = ColossoPoses.Arsenal[id]
	if move then
		begin(key, move, dir, hit)
	end
end
-- o gigante defendeu uma pancada: recua com o tranco, as lâminas faíscam e o ar se parte na frente dele
function Colosso.struck(key: any, power: number)
	local g = giants[key]
	if not g or g.leaveAt then
		return
	end
	g.jolt = math.max(g.jolt, power)
	local face = g.base * CFrame.new(V(0, 7.9, -2.6) * g.size) * CFrame.Angles(rad(90), 0, 0)
	kit.sparks(face.Position, SKY, math.floor(18 + power * 30), 60 + power * 50)
	kit.flash(face.Position, SKY, 2 + power * 3)
	VfxMalha.burst("Onda", face, { Color = if power > 0.8 then SKY else SKY, Life = 0.45, From = V(3, 3, 3), To = V(1, 1.5, 1) * (14 + power * 12) * Colosso.Grow, Turn = 1.3, Shade = true })
end
-- ponta de uma espada no mundo (side "R" ou "L")
function Colosso.tip(key: any, side: string): Vector3?
	local g = giants[key]
	local sword = g and g.model:FindFirstChild(side .. "Sword")
	return if sword and sword:IsA("BasePart") then sword.CFrame * V(0, 0, -sword.Size.Z * 0.46) else nil
end
-- quem está na testa faz os mesmos gestos do gigante: soma tronco, cabeça e braços dele na pose do avatar
local MIMIC = { Torso = "Waist", Head = "Neck", RUpper = "RightShoulder", RFore = "RightElbow", LUpper = "LeftShoulder", LFore = "LeftElbow" }
function Colosso.mimic(key: any, pose: { [string]: any })
	local g = giants[key]
	if g and (g.move or g.guard > 0.05) then
		for from, to in pairs(MIMIC) do
			pose[to] = (g.pose[from] or Vector3.zero) * (if from == "Torso" then 0.7 else 0.92)
		end
	end
end

-- o corpo puxa e a ponta vem atrás: cada parte segue o golpe com um atraso, como um chicote pesado
local LAG: { [string]: number } = { Hips = -0.05, Torso = -0.03, RFoot = -0.08, LFoot = -0.08, Head = 0.02, RFore = 0.03, LFore = 0.03, RSword = 0.05, LSword = 0.05, RWing = 0.12, LWing = 0.12 }
local RETURN = 0.65 -- segundos para voltar à guarda

local function acting(g: Giant, rest: Pose, now: number): Pose
	local move = g.move
	if not move then
		return rest
	end
	local clock = (now - g.moveAt) * g.pace
	local keys = move.Keys
	local last = keys[#keys]
	if clock > last.At + RETURN + 0.15 then
		g.move = nil
		return rest
	end
	local out: Pose = {}
	for name, base in pairs(rest) do
		local t = clock - (LAG[name] or 0) + 0.05
		local value: Vector3
		if t >= last.At then
			value = (last.Pose[name] or base):Lerp(base, smooth((t - last.At) / RETURN))
		else
			local from, before = g.start[name] or base, 0
			value = from
			for i, key in ipairs(keys) do
				local to = key.Pose[name] or base
				if t < key.At then
					local u = math.clamp((t - before) / (key.At - before), 0, 1)
					local previous = keys[i - 1]
					-- o corte acelera até bater; o que vem depois herda a velocidade e vai freando
					local k = if key.Cut then u * u * u elseif previous and previous.Cut then 1 - (1 - u) ^ 3 else smooth(u)
					value = from:Lerp(to, k)
					break
				end
				from, before = to, key.At
				value = to
			end
		end
		out[name] = value
	end
	return out
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
local FLAT = V(1, 0, 1)
-- eixos de um osso: Y aponta da ponta para a raiz, Z para trás
local function bone(dir: Vector3): CFrame
	local up = -dir.Unit
	local right = up:Cross(BACK).Unit
	return CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
end

-- PÉS: cada um fica preso no lugar do mundo em que pisou até a hora do próximo passo. O comprimento da passada cresce com a velocidade.
local function walkFeet(g: Giant, dt: number, travelled: number, now: number)
	local size = g.size
	local moving = g.speed > 2.5
	local run = math.clamp((g.speed - 19) / 7, 0, 1)
	local duty = 0.62 - 0.2 * run -- parte da passada em que o pé fica no chão
	local cycle = (4.9 + 1.9 * run) * size -- passada comprida, do tamanho da perna: um passo pesado a cada dois segundos
	if moving then
		g.stride = (g.stride + travelled / cycle) % 1
	else
		g.stride = 0
	end
	local facing = heading(g.base)
	for i, f in ipairs(g.feet) do
		local other = g.feet[3 - i]
		local set = g.pose[f.name] or Vector3.zero
		local home = (g.base * CFrame.new((ANKLE.X * f.side + set.X) * size, 0, set.Z * size)).Position
		local phase = (g.stride + (i - 1) * 0.5) % 1
		local swing = 1 - duty
		local target = home
		if moving and phase < swing then
			local u = phase / swing
			if not f.u then
				f.u, f.from, f.turn = 0, f.at, f.yaw
			end
			f.u = math.max(f.u :: number, u)
			f.heel = math.min(f.heel, (20 + 10 * run) * (1 - smooth(u / 0.3)))
			target = home + g.way * ((1 - u) * swing * cycle + duty * cycle * 0.5) -- onde o quadril vai estar na hora de pisar, mais meia passada
		elseif f.u then
			if moving and phase < swing + 0.2 then -- a pisada termina onde foi mirada, não debaixo do corpo
				target = home + g.way * (duty * 0.5 - (phase - swing)) * cycle
			end
			f.u = (f.u :: number) + dt / (if g.move then 0.24 else 0.6)
			f.heel *= math.exp(-dt * 12)
		else
			-- fim do apoio: o calcanhar levanta e o pé empurra o chão com a ponta
			local push = if moving then smooth((phase - 0.8) / 0.2) else 0
			f.heel += (push * (20 + 10 * run) - f.heel) * (1 - math.exp(-dt * 14))
			local far = ((f.at - home) * FLAT).Magnitude / size
			local twist = math.abs(wrap(facing - f.yaw))
			-- parado: ajeita um pé de cada vez; longe demais (virada brusca, viagem): dá um passo já
			if far > 2.6 or twist > 1.2 or (not moving and not other.u and (far > 0.16 or twist > 0.3)) then
				f.u, f.from, f.turn = 0, f.at, f.yaw
			end
		end
		f.low += (f.goal - f.low) * (1 - math.exp(-dt * 8))
		if f.u then
			local u = math.min(f.u :: number, 1)
			-- sobe devagar, passa por cima e DESPENCA: chega ao chão com velocidade, é isso que dá o peso
			local high = if u < 0.52 then smooth(u / 0.52) else 1 - ((u - 0.52) / 0.48) ^ 2.4
			f.at = f.from:Lerp(target, smooth(u / 0.93)) * FLAT + V(0, 1, 0) * (0.78 + 0.35 * run) * size * high
			f.yaw = f.turn + wrap(facing - f.turn) * smooth(u)
			f.tilt = -(26 + 16 * run) * sin(math.min(1, u * 1.6) * math.pi) + 17 * smooth((u - 0.6) / 0.25) * (1 - smooth((u - 0.88) / 0.12)) -- sai pela ponta e chega de calcanhar
			if u >= 1 then
				f.u, f.tilt = nil, 0
				local floor = VfxFormas.land(V(f.at.X, g.base.Position.Y, f.at.Z), 1.2 * size) -- a altura do chão embaixo deste pé (ladeira, calçada, beira do cais)
				f.goal = math.clamp((floor.Y - g.base.Position.Y) / size, -0.7, 0.7)
				local power = math.clamp(0.25 + g.speed / 40 + (if g.move then 0.3 else 0), 0, 1)
				if g.step and now - g.born > 1 then
					g.step(V(f.at.X, floor.Y, f.at.Z), power)
				end
			end
		end
	end
end

-- a saia: cada aba gira na cintura e se apoia na perna que estiver embaixo dela, então a perna nunca atravessa o pano
local FLAPS: { [string]: boolean } = { Aba = true, Lado = true, Rabo = true }
local FLAP_REST, LEG_FAT = rad(11), 0.62
local function skirt(g: Giant, l: Limb, world: { [string]: CFrame }, dt: number): CFrame
	local trunk = world.Torso
	local out = V(l.joint.X, 0, l.joint.Z).Unit
	local along = V(-out.Z, 0, out.X)
	local need = rad(2)
	for _, side in ipairs({ 1, -1 }) do
		local thigh = world[(if side == 1 then "R" else "L") .. "Thigh"]
		local hip, knee = V(HIP.X * side, HIP.Y, HIP.Z), V(KNEE.X * side, KNEE.Y, KNEE.Z)
		for _, k in ipairs({ 0.55, 0.95 }) do
			local r = trunk:PointToObjectSpace(thigh * hip:Lerp(knee, k)) - l.joint
			local far = V(r:Dot(out), r.Y, 0).Magnitude
			local inside = math.clamp((0.95 + LEG_FAT - math.abs(r:Dot(along))) / 0.6, 0, 1)
			local open = math.atan2(r:Dot(out), -r.Y) + math.asin(math.clamp(LEG_FAT / math.max(far, 0.01), 0, 1)) - FLAP_REST
			need = math.max(need, open * inside)
		end
	end
	local now = g.flaps[l.name] or need
	now += (math.min(need, rad(125)) - now) * (1 - math.exp(-dt * (if need > now then 30 else 7))) -- sobe com a perna e cai devagar, como pano
	g.flaps[l.name] = now
	return trunk * CFrame.new(l.joint) * CFrame.fromAxisAngle(V(0, -1, 0):Cross(out), now) * CFrame.new(-l.joint)
end

local function update(key: any, g: Giant, dt: number, now: number)
	local spot = g.where()
	if not g.leaveAt and (not spot or now > g.finish) then
		Colosso.finish(key)
	end
	local gone = if g.leaveAt then (now - (g.leaveAt :: number)) / 0.85 else 0
	if gone >= 1 or not g.host.Parent then
		remove(key, g)
		return
	end
	local age = now - g.born
	-- acompanha o dono com o peso de um gigante
	local travelled = 0
	if spot and not g.leaveAt then
		local target = spot.Position + kit.GROUND
		local before = g.base.Position
		local at = before:Lerp(target, 1 - math.exp(-dt * 12))
		local path = (at - before) * FLAT
		travelled = path.Magnitude
		local quick = g.speed
		g.speed += (travelled / math.max(dt, 1e-3) - g.speed) * (1 - math.exp(-dt * 8))
		if travelled > 0.01 then
			local way = g.way:Lerp(path.Unit, 1 - math.exp(-dt * 7))
			g.way = if way.Magnitude > 0.05 then way.Unit else path.Unit
		end
		if not g.move then
			g.yaw = heading(spot)
		end
		local facing = heading(g.base)
		local turn = wrap(g.yaw - facing) * (1 - math.exp(-dt * (if g.move then 9 else 5.5)))
		g.base = CFrame.new(at) * CFrame.Angles(0, facing + turn, 0)
		-- inércia: inclina para trás ao arrancar, para a frente ao frear e para dentro nas curvas
		local push = math.clamp((g.speed - quick) / math.max(dt, 1e-3) / 60, -1, 1)
		local bank = math.clamp(turn / math.max(dt, 1e-3) / 3, -1, 1) * math.clamp(g.speed / 20, 0, 1)
		g.lean = g.lean:Lerp(V(push * 9, 0, bank * 9), 1 - math.exp(-dt * 5))
		if (at - target).Magnitude > 120 then -- viagem: pisa direto no lugar novo
			for _, f in ipairs(g.feet) do
				f.u = nil
				f.at = (g.base * CFrame.new(ANKLE.X * f.side * g.size, 0, 0)).Position
			end
		end
	end
	local forge = g.forge
	local least = if forge then 0.72 else 0.35
	local size = SCALE * (least + (1 - least) * (1 - (1 - math.clamp(age / GROW, 0, 1)) ^ 4))
	g.size = size
	walkFeet(g, dt, travelled, now)

	-- PARADO, ANDANDO, CORRENDO: tudo misturado pela velocidade, sem troca brusca
	local walk = math.clamp(g.speed / 12, 0, 1)
	local run = math.clamp((g.speed - 19) / 7, 0, 1)
	local still = 1 - walk
	local cyc = g.stride * 2 * math.pi
	local later = sin(cyc - 1.9) -- a espada chega atrasada: é a ponta
	local breath, breathLate, slow = sin(now * 1.3), sin(now * 1.3 - 0.7), sin(now * 0.45)
	-- a guarda de luta entra na hora do golpe; fora dele o gigante relaxa na pose de descanso
	g.calm += ((if g.move or age < GROW + 0.4 then 0 else 1) - g.calm) * (1 - math.exp(-dt * (if g.move then 9 else 2.6)))
	-- AS ESPADAS: saem da cintura num instante quando ele ataca ou defende e voltam uns segundos depois do último golpe
	local arming = g.move ~= nil or g.guard > 0.05
	if arming then
		g.armedTill = now + SHEATHE
	end
	local was = g.drawn
	g.drawn = math.clamp(was + dt / (if now < g.armedTill then 0.09 else -0.3), 0, 1)
	if (was > 0.5) ~= (g.drawn > 0.5) and Colosso.visible(g.core) then -- um clarão em cada punho quando a espada aparece ou some
		for _, side in ipairs({ "R", "L" }) do
			local hand = g.model:FindFirstChild(side .. "Mao")
			if hand and hand:IsA("BasePart") then
				kit.sparks(hand.Position, ICE, 14, 26)
			end
		end
	end
	local rest: Pose = {}
	for name, guard in pairs(IDLE) do
		local calm = guard:Lerp((if g.drawn > 0 then ColossoPoses.Ready[name] else nil) or ColossoPoses.Calm[name] or guard, g.calm)
		local go = ColossoPoses.Walk[name]:Lerp(ColossoPoses.Run[name], run)
		rest[name] = calm:Lerp(go, walk)
	end
	-- a cada 9 segundos parado: levanta a espada do ombro, ajeita e apoia de novo, olhando para o lado
	local turn = now % 9
	local shrug = smooth((turn - 5.4) / 0.7) * (1 - smooth((turn - 6.7) / 0.35)) * still * g.calm * g.drawn
	local thud = math.exp(-math.max(0, turn - 7) * 5) * (if turn > 7 then 1 else 0) * still * g.calm * g.drawn
	local gaze = (smooth((turn - 1) / 0.9) * (1 - smooth((turn - 3.4) / 1.1)) - shrug * 0.7) * still
	-- ANDAR: o pé direito pisa em 0,38 da passada e o esquerdo em 0,88. O peso vai para a perna de apoio, o quadril gira com a perna que
	-- avança, os ombros giram ao contrário e o corpo afunda na pisada e sobe de novo por cima da perna esticada
	local beat = ((g.stride - 0.38) % 0.5) * 2 -- 0 = acabou de pisar, 1 = o próximo pé vai bater
	local hit = smooth(beat / 0.16) * (1 - smooth((beat - 0.16) / 0.5)) * walk
	local over = math.cos(cyc - 1.2) * walk -- +1 no meio do passo do pé direito (apoiado no esquerdo), -1 no do esquerdo
	local lead = math.cos(cyc - 2.5) * walk -- +1 com a perna direita lá na frente
	local late = math.cos(cyc - 2.85) * walk -- os ombros chegam um pouco depois do quadril
	local rise = math.cos(cyc * 2 - 2.6) * walk
	local heavy = 1 - run * 0.4
	g.hipTurn = V(0, lead * (8 + 3 * run), -over * 3.6 * heavy + slow * 1.6 * still)
	rest.Hips += V(-over * 0.3 * heavy - slow * 0.16 * still, (breath * 0.05 - thud * 0.1) * still - (0.24 + run * 0.3) * walk + rise * (0.13 + 0.05 * run) - hit * 0.2, -hit * 0.1)
	rest.Torso += V(breath * 2.4 * still + shrug * 5 - thud * 4 - hit * 5.5 + rise * 1.6, -late * (15 + 5 * run) + slow * 4 * still - shrug * 8, over * 6 * heavy - slow * 3.4 * still) + g.lean
	rest.Head += V(-breath * 1.6 * still + hit * 3.6 - rise * 1.2 + shrug * 6, gaze * 30 + late * 15 - lead * (8 + 3 * run), -over * 2 * heavy + gaze * 4 + slow * 1.6 * still)
	rest.RUpper += V(breath * 2 * still + shrug * 26 - thud * 5 + hit * 2, 0, breath * 2 * still + shrug * 6 + hit * 2)
	rest.LUpper += V(breathLate * 2.6 * still + hit * 2, 0, -breath * 2.4 * still - hit * 2)
	rest.RFore += V(breathLate * 2 * still - shrug * 22, 0, 0) -- andando, os braços não balançam
	rest.LFore += V(breathLate * 4 * still, 0, 0)
	rest.RSword += V(breathLate * 2 * still + shrug * 20 - thud * 7 - later * 8 * walk, 0, 0)
	rest.LSword += V(breathLate * 5 * still + later * 8 * walk, slow * 8 * still, slow * 3 * still)
	local open = smooth((age - 0.5) / 0.6) -- as asas nascem fechadas e se abrem; batem uma vez a cada passo, com atraso
	local flap = sin(now * 1.3 - 1) * 1.2 * still + math.cos(cyc * 2 - 3.3) * 2.5 * walk -- quase firmes: a mão de cada asa segura a bainha
	rest.RWing += V(0, -(1 - open) * 62 + flap, (1 - open) * -30 + flap * 0.5)
	rest.LWing += V(0, (1 - open) * 62 - flap, (1 - open) * 30 - flap * 0.5)
	-- defesa: "Blocking" é o servidor quem liga, enquanto o dono segura o bloqueio
	local shielded = not g.move and typeof(key) == "Instance" and key:GetAttribute("Blocking") == true
	g.guard += ((if shielded then 1 else 0) - g.guard) * (1 - math.exp(-dt * (if shielded then 13 else 6)))
	g.jolt *= math.exp(-dt * 7)
	if g.guard > 0.01 then
		for name, pose in pairs(ColossoPoses.Guard) do
			rest[name] = (rest[name] or pose):Lerp(pose, g.guard)
		end
	end
	rest.Torso += V(g.jolt * 13, 0, 0)
	rest.Head -= V(g.jolt * 8, 0, 0)
	rest.Hips += V(0, -g.jolt * 0.25, g.jolt * 0.55)
	g.pose = acting(g, rest, now)

	-- PERNAS: o quadril desce o que for preciso para os dois pés alcançarem o chão, e o joelho dobra sozinho
	local hips = g.pose.Hips or Vector3.zero
	hips = V(hips.X, hips.Y * (if hips.Y < 0 then 1.5 else 1), hips.Z) -- as poses foram feitas com a perna curta: com a comprida ele agacha mais, e a lâmina continua chegando ao chão
	local spin = g.hipTurn * (1 - math.clamp(g.guard, 0, 1)) * (if g.move then 0 else 1)
	g.hipNow = g.hipNow:Lerp(spin, 1 - math.exp(-dt * 16))
	local pelvis = CFrame.new(hips) * CFrame.new(0, HIP.Y, 0) * CFrame.Angles(0, rad(g.hipNow.Y), 0) * CFrame.Angles(0, 0, rad(g.hipNow.Z)) * CFrame.new(0, -HIP.Y, 0)
	local reach = THIGH + SHIN - 0.02
	local ankles: { Vector3 } = {}
	local drop = 0
	for i, f in ipairs(g.feet) do
		local flat = V(f.at.X, g.base.Position.Y, f.at.Z)
		local at = g.base:PointToObjectSpace(flat) / size
		ankles[i] = V(at.X, ANKLE.Y + f.at.Y / size + f.low, at.Z)
		if f.heel > 0.05 then -- gira em volta da ponta do pé, que continua no lugar
			local toe = V(0, -ANKLE.Y, -TOE)
			ankles[i] += CFrame.Angles(0, wrap(f.yaw - heading(g.base)), 0) * (toe - CFrame.Angles(rad(-f.heel), 0, 0) * toe)
		end
		if not f.u then
			local rel = (ankles[i] - pelvis * V(HIP.X * f.side, HIP.Y, 0))
			local side = math.min((rel * FLAT).Magnitude, reach * 0.82)
			drop = math.max(drop, -rel.Y - math.sqrt(reach * reach - side * side))
		end
	end
	g.sink += (drop - g.sink) * (1 - math.exp(-dt * (if drop > g.sink then 60 else 14))) -- desce já (senão a perna não alcança e o pé escorrega) e sobe macio
	local body = CFrame.new(0, -g.sink, 0) * pelvis
	local world: { [string]: CFrame } = {}
	for i, f in ipairs(g.feet) do
		local hip = body * V(HIP.X * f.side, HIP.Y, 0)
		local rel = ankles[i] - hip
		local far = math.clamp(rel.Magnitude, 0.6, reach)
		local dir = rel.Unit
		local along = (THIGH * THIGH - SHIN * SHIN + far * far) / (2 * far)
		local bend = V(f.side * 0.16, 0, -1) -- joelhos para a frente e um pouco para fora
		bend = (bend - dir * bend:Dot(dir)).Unit
		local knee = hip + dir * along + bend * math.sqrt(math.max(0, THIGH * THIGH - along * along))
		local ankle = hip + dir * far
		local mark = string.sub(f.name, 1, 1)
		local hip0, knee0, ankle0 = V(HIP.X * f.side, HIP.Y, HIP.Z), V(KNEE.X * f.side, KNEE.Y, KNEE.Z), V(ANKLE.X * f.side, ANKLE.Y, ANKLE.Z)
		world[mark .. "Thigh"] = CFrame.new(hip) * bone(knee - hip) * bone(knee0 - hip0):Inverse() * CFrame.new(-hip0)
		world[mark .. "Shin"] = CFrame.new(knee) * bone(ankle - knee) * bone(ankle0 - knee0):Inverse() * CFrame.new(-knee0)
		world[mark .. "Foot"] = CFrame.new(ankle) * CFrame.Angles(0, wrap(f.yaw - heading(g.base)), 0) * CFrame.Angles(rad(f.tilt - f.heel), 0, 0) * CFrame.new(-ankle0)
	end
	-- encaixa peça por peça, da cintura para as pontas
	for i, l in ipairs(g.limbs) do
		local rel = world[l.name]
		local kind = string.sub(l.name, 2)
		if not rel and FLAPS[kind] then
			rel = skirt(g, l, world, dt)
			world[l.name] = rel
		elseif not rel then
			local a = g.pose[l.name] or Vector3.zero
			local up = if l.parent then world[l.parent] or CFrame.identity else body
			rel = up * CFrame.new(l.joint) * CFrame.Angles(0, rad(a.Y), 0) * CFrame.Angles(rad(a.X), 0, 0) * CFrame.Angles(0, 0, rad(a.Z)) * CFrame.new(-l.joint)
			world[l.name] = rel
		end
		local mid = rel * CFrame.new(l.center)
		l.part.CFrame = g.base * CFrame.new(mid.Position * size + V(0, gone * gone * 6, 0)) * mid.Rotation
		if not g.grown then
			l.part.Size = l.size * size
		end
		local shown = smooth((age - l.late) / 0.45) * (1 - smooth(gone))
		if kind == "Punho" or kind == "Sword" then -- mão fechada com a espada, ou mão aberta com ela na cintura
			shown = if g.drawn > 0.5 then shown else 0
		elseif kind == "Mao" or kind == "Cabo" then
			shown = if g.drawn > 0.5 then 0 else shown
		end
		if forge and age < FORGE then
			shown *= forge.seen(i)
		end
		l.part.Transparency = 1 - (1 - CLEAR) * shown
	end
	g.grown = age > GROW + 0.1
	-- energia: os olhos e o contorno pulsam com a respiração e estouram de luz nos golpes; ondas douradas sobem pela armadura
	local move = g.move
	local clock = (now - g.moveAt) * g.pace
	local power, cutting = 0, false
	if move then
		power = math.clamp(clock / move.Hit, 0, 1) * (1 - smooth((clock - move.Hit) / 0.6))
		for i, k in ipairs(move.Keys) do
			if k.Cut and clock > move.Keys[i - 1].At - 0.02 and clock < k.At + 0.24 then
				cutting = true
			end
		end
	end
	local heat = math.clamp(0.3 + breath * 0.2 + power * 0.7, 0, 1)
	for _, b in ipairs(g.blades) do
		b.trail.Enabled = cutting and gone == 0
		b.fire.Rate = if gone > 0 or g.drawn < 0.5 then 0 else 14 + 60 * power
	end
	for _, p in ipairs(g.glow) do
		p.Color = EMBER:Lerp(Color3.new(1, 1, 1), heat) -- olhos vermelhos: a cor vem da malha, aqui só pulsa
	end
	if gone == 0 and age > GROW and now > g.nextPulse and Colosso.visible(g.core) then
		g.nextPulse = now + 0.16
		local list = g.limbs
		local limb = list[math.random(1, #list)]
		local spark = kit.at(kit.anchor(limb.part.CFrame * CFrame.new(limb.part.Size * V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.8), 1.1))
		kit.emitter(spark, TEX.glow, SKY, { Color = ColorSequence.new(ICE, SKY), Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(3, 9), Drag = 1.5, Acceleration = V(0, 12, 0), Size = kit.seq(0, 1.1, 1, 0), Transparency = kit.seq(0, 0.1, 1, 1), LightEmission = 1, Brightness = 4 }):Emit(3)
	end
	local rim = g.model:FindFirstChildOfClass("Highlight")
	if rim then
		rim.OutlineColor = LINE:Lerp(Color3.new(1, 1, 1), power * 0.8)
		rim.FillTransparency = 1 - (0.05 + 0.02 * breath + 0.12 * power) * smooth(age / 0.8) * (1 - gone)
		rim.OutlineTransparency = 1 - smooth(age / 0.5) * (1 - gone)
	end
	if forge then
		forge.step(g.base)
	end
	g.host.CFrame = g.base
	g.core = g.base * ((world.Head * CORE) * size)
end

-- a mesma peça serve para vários donos; sem ninguém invocado o laço não faz nada
RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	for key, g in pairs(giants) do
		update(key, g, math.min(dt, 0.1), now)
	end
end)

return Colosso
