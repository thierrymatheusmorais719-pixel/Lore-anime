--!strict
-- VigiaAlado (ModuleScript) — ReplicatedStorage > Modules > VigiaAlado
-- Vigia da Tempestade: o guardião do Sasuke de corpo inteiro: quimono, quatro braços, duas asas de demônio e duas espadas (malhas de
-- tools/fauna/vigia.py). Sobe do chão em volta do dono e FICA em campo até o Despertar acabar: acompanha, anda pisando no chão, corta e crava as
-- duas lâminas. Sem as malhas, quem aparece é o guardião de ossos (GuardiaoOsso). Só desenho, só no CLIENTE: tempo e dano são do servidor
-- (GameConfig.Vigia); quem liga isto ao jogador é o VigiaCliente.

local RunService = game:GetService("RunService")

local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local HeroPose = require(script.Parent:WaitForChild("HeroPose"))
local kit = Vfx.kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin = math.rad, math.sin

local VfxFormas = require(script.Parent:WaitForChild("VfxFormas"))

local VigiaAlado = {}
VigiaAlado.step = nil :: ((pos: Vector3, power: number) -> ())? -- chamado a cada pisada
VigiaAlado.Height = 9.9 -- até o alto do crânio, na medida da escultura
VigiaAlado.Lilac, VigiaAlado.Pale, VigiaAlado.Deep = Color3.fromRGB(162, 108, 246), Color3.fromRGB(228, 206, 255), Color3.fromRGB(84, 36, 176)
local BLADES = { -- a espada de cima fica na mão esquerda e a de baixo na direita, como na folha
	{ name = "ERaio", hand = "EMao", grip = V(-2.46, 4.53, -0.16) },
	{ name = "DRaio", hand = "DMaoB", grip = V(2.32, 4.2, -0.18) },
}
local ANKLE = 0.62
-- 120 metros até o alto do cabelo (1 stud = 0,28 m, medida do Roblox): a escultura tem 11,4 unidades
VigiaAlado.Meters = 120
VigiaAlado.Scale = VigiaAlado.Meters / 0.28 / 11.4
VigiaAlado.Reach = 7.35 -- distância, em unidades, do meio dos pés até onde as lâminas batem
VigiaAlado.Core = V(0, 7.05, -1.35)
local CORE = VigiaAlado.Core -- encostado na frente do peito: ali flutua quem usou
local CLEAR = 0 -- corpo sólido, como na folha: meio transparente, o peito e a saia sumiam contra o céu

type Pose = { [string]: Vector3 }
type Key = { at: number, pose: Pose, cut: boolean? }
type Limb = { part: BasePart, name: string, parent: string?, joint: Vector3, center: Vector3, size: Vector3 }
type Leg = { side: number, hip: Vector3, knee: Vector3, ankle: Vector3, thigh: number, shin: number, y: number, goal: number, seen: number, down: boolean }
type Giant = {
	model: Model, host: BasePart, limbs: { Limb }, parts: { BasePart }, frames: { CFrame }, trails: { Trail }, rim: Highlight, mist: ParticleEmitter, legs: { Leg },
	where: () -> CFrame?, scale: number, born: number, rise: number, finish: number, leaveAt: number?, base: CFrame, yaw: number, speed: number, turning: number, stride: number, core: Vector3, shown: number,
	pose: Pose, start: Pose, keys: { Key }?, moveAt: number, last: number, hits: { number }, blades: { number }, done: number, low: boolean, onHit: ((number, Vector3) -> ())?, rider: Model?,
}
local giants: { [Model]: Giant } = {}

-- os dois lados com os mesmos números: o esquerdo é o espelho do direito. Graus: X = para a frente, Y = girar, Z = para o lado
local function both(p: Pose): Pose
	local out: Pose = {}
	for name, a in pairs(p) do
		out[name] = a
		if string.sub(name, 1, 1) == "D" then
			local other = "E" .. string.sub(name, 2)
			out[other] = p[other] or V(a.X, -a.Y, -a.Z)
		end
	end
	return out
end
local BORN = both({ Tronco = V(-34, 0, 0), Cabeca = V(-24, 0, 0), DBraco = V(34, 24, 6), DMao = V(66, 0, 0), DBracoB = V(48, 20, 0), DMaoB = V(70, 0, 0), DRaio = V(-70, 0, 0), DCoxa = V(62, 0, 8), DCanela = V(-88, 0, 0), DAsaAlta = V(0, -72, -34) })
local WIND = { Tronco = V(10, 36, 0), Cabeca = V(-4, -28, 0), EBraco = V(138, 0, -34), EMao = V(46, 0, 0), ERaio = V(-8, 0, 0), DBraco = V(24, 0, 40), DMao = V(40, 0, 0), DBracoB = V(-24, 0, 24), DMaoB = V(36, 0, 0), DRaio = V(-46, 0, 0), EBracoB = V(26, 0, -22), EMaoB = V(48, 0, 0),
	ECoxa = V(-8, 0, -6), ECanela = V(-16, 0, 0), DCoxa = V(24, 0, 6), DCanela = V(-26, 0, 0), DAsaAlta = V(0, 10, 8), EAsaAlta = V(0, -10, -8) } :: Pose
local SLASH = { Tronco = V(-6, -38, 0), Cabeca = V(10, 26, 0), EBraco = V(56, -24, -26), EMao = V(-1, 0, 0), ERaio = V(-131, -26, 0), DBraco = V(-20, 0, 58), DMao = V(24, 0, 0), DBracoB = V(56, 26, 20), DMaoB = V(22, 0, 0), DRaio = V(-58, 20, 0), EBracoB = V(-14, 0, -26), EMaoB = V(30, 0, 0),
	ECoxa = V(34, 0, -6), ECanela = V(-40, 0, 0), DCoxa = V(-20, 0, 6), DCanela = V(-14, 0, 0), EAsaAlta = V(0, 34, 6), DAsaAlta = V(0, -18, 0) } :: Pose
local RAISE = both({ Tronco = V(15, 0, 0), Cabeca = V(-6, 0, 0), DBraco = V(158, 0, 22), DMao = V(34, 0, 0), ERaio = V(-14, 0, 0), DBracoB = V(30, 0, 52), DMaoB = V(66, 0, 0), DRaio = V(-24, 0, 0), DCoxa = V(-6, 0, 7), DCanela = V(-14, 0, 0), DAsaAlta = V(0, 16, 12) })
local SLAM = both({ Tronco = V(-21, 0, 0), Cabeca = V(22, 0, 0), DBraco = V(74, 10, 14), DMao = V(16, 0, 0), EBraco = V(56, -14, -4), EMao = V(18, 0, 0), ERaio = V(-104, 11, 0), DBracoB = V(56, 16, 6), DMaoB = V(20, 0, 0), DRaio = V(-100, -7, 0), EBracoB = V(30, 0, -34), EMaoB = V(44, 0, 0),
	DCoxa = V(40, 0, 10), DCanela = V(-58, 0, 0), ECoxa = V(-14, 0, -10), ECanela = V(-34, 0, 0), DAsaAlta = V(0, -46, -10) })
local STAND = both({ Tronco = V(0, 0, 0), Cabeca = V(-4, 0, 0), DBraco = V(0, 0, 70), DMao = V(0, -70, 6), EBraco = V(0, 0, -70), EMao = V(0, 90, -4), ERaio = V(0, 0, 0), DBracoB = V(4, 0, 6), DMaoB = V(0, 0, 6), DRaio = V(-42, -62, 0), EBracoB = V(4, 0, -6), EMaoB = V(10, 0, -4),
	DCoxa = V(4, 0, 5), DCanela = V(-6, 0, 0), ECoxa = V(-4, 0, -5), ECanela = V(-4, 0, 0), DAsaAlta = V(0, 4, 2) }) -- a pose da folha
-- em campo, entre um golpe e outro: espadas baixas, mãos de baixo soltas, asas meio fechadas
local CALM = both({ Tronco = V(-2, 0, 0), Cabeca = V(-2, 0, 0), DBraco = V(4, 0, 22), DMao = V(26, 0, -8), EBraco = V(12, 0, -24), EMao = V(24, 0, 4), ERaio = V(-62, -16, 0), DBracoB = V(16, 0, 16), DMaoB = V(22, 0, 0), DRaio = V(-64, 16, 0), EBracoB = V(6, 0, -14), EMaoB = V(30, 0, 0),
	DCoxa = V(5, 0, 5), DCanela = V(-8, 0, 0), ECoxa = V(-3, 0, -5), ECanela = V(-6, 0, 0), DAsaAlta = V(0, -14, -4) })
-- o corte da outra espada, a de baixo (cliques alternados)
local WINDB = { Tronco = V(8, -34, 0), Cabeca = V(-4, 28, 0), DBracoB = V(120, 0, 38), DMaoB = V(44, 0, 0), DRaio = V(-10, 0, 0), DBraco = V(26, 0, 40), DMao = V(40, 0, 0), EBraco = V(-16, 0, -30), EMao = V(34, 0, 0), ERaio = V(-46, 0, 0), EBracoB = V(20, 0, -24), EMaoB = V(44, 0, 0), DAsaAlta = V(0, 10, 8) } :: Pose
local SLASHB = { Tronco = V(-6, 38, 0), Cabeca = V(10, -26, 0), DBracoB = V(56, 24, 26), DMaoB = V(-1, 0, 0), DRaio = V(-131, 26, 0), DBraco = V(-14, 0, 50), DMao = V(24, 0, 0), EBraco = V(-24, 0, -44), EMao = V(28, 0, 0), ERaio = V(-52, 0, 0), EBracoB = V(-14, 0, -26), EMaoB = V(30, 0, 0), DAsaAlta = V(0, -28, 0) } :: Pose
-- os mesmos cortes para o clique: com as pernas em pé, é o tronco que se dobra até a ponta tocar o chão
local function with(p: Pose, more: Pose): Pose
	local out = table.clone(p)
	for name, a in pairs(more) do
		out[name] = a
	end
	return out
end
local CUTA = with(SLASH, { Tronco = V(-15, -38, 0), EBraco = V(53, -24, -26), ERaio = V(-119, -28, 0) })
local CUTB = with(SLASHB, { Tronco = V(-14, 38, 0), DBracoB = V(54, 23, 26), DMaoB = V(2, 0, 0), DRaio = V(-120, 31, 0) })
local CUTC = with(SLAM, { Tronco = V(-31, 0, 0), EBraco = V(59, -14, -4), EMao = V(19, 0, 0), ERaio = V(-100, 8, 0), DBracoB = V(62, 16, 6), DMaoB = V(16, 0, 0), DRaio = V(-95, -4, 0) })
VigiaAlado.Poses = { CUTA = CUTA, CUTB = CUTB, CUTC = CUTC, BORN = BORN, WIND = WIND, SLASH = SLASH, RAISE = RAISE, SLAM = SLAM, STAND = STAND, CALM = CALM, WINDB = WINDB, SLASHB = SLASHB }
-- a ponta chega depois do corpo: as asas e as lâminas seguem com atraso
local LATE: { [string]: number } = { Cabeca = 0.02, BracoB = 0.03, Mao = 0.02, MaoB = 0.05, Raio = 0.035, AsaAlta = 0.09 }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
local function heading(cf: CFrame): number
	return math.atan2(-cf.LookVector.X, -cf.LookVector.Z)
end
local FLAT, BACK = V(1, 0, 1), V(0, 0, 1)
-- eixos de um osso da perna: Y vai da ponta para a raiz, Z para trás
local function bone(dir: Vector3): CFrame
	local up = -dir.Unit
	local right = up:Cross(BACK).Unit
	return CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
end

local ready = false
function VigiaAlado.preload()
	local pieces = SeaMesh.pieces("Vigia")
	local trunk = pieces.Tronco
	ready = trunk ~= nil and trunk.part:IsA("MeshPart")
end
function VigiaAlado.ready(): boolean
	return ready
end
function VigiaAlado.active(rider: Model?): boolean
	local g = rider and giants[rider]
	return g ~= nil and g.leaveAt == nil
end
function VigiaAlado.core(rider: Model?): Vector3?
	local g = rider and giants[rider]
	return if g then g.core else nil
end

-- quem chamou flutua diante do peito do gigante, com o próprio avatar. Só o DESENHO sobe (HeroMoves, igual ao Colosso): para o servidor o
-- corpo continua no chão, então distância, colisão e dano não mudam. O avatar repete com os braços o golpe do gigante
local MIMIC = { Tronco = "Waist", Cabeca = "Neck", DBraco = "RightShoulder", DMao = "RightElbow", EBraco = "LeftShoulder", EMao = "LeftElbow" }
local function board(rider: Model, g: Giant)
	local root = rider:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	HeroMoves.play(rider, function(t)
		local now = os.clock()
		local down = if g.leaveAt then smooth((now - g.leaveAt) / 0.5) else 0
		local pose = HeroPose.hover(t * 1.6, root.CFrame:PointToObjectSpace(g.core) / (root.Size.Y / 2) * (1 - down))
		if g.model.Parent == nil then
			pose.Move = Vector3.zero
		end
		for side, s in pairs({ Right = 1, Left = -1 }) do -- braços soltos junto do corpo
			pose[side .. "Shoulder"] = V(-10, 0, s * 9)
		end
		if g.keys then
			for from, to in pairs(MIMIC) do
				pose[to] = (g.pose[from] or Vector3.zero) * (if from == "Tronco" then 0.5 else 0.85)
			end
		end
		return pose
	end, math.huge, true, "Vigia")
end

local function drop(rider: Model, g: Giant)
	if giants[rider] == g then
		giants[rider] = nil
		HeroMoves.stop(rider, "Vigia")
	end
	g.model:Destroy()
	g.mist.Enabled = false
	game:GetService("Debris"):AddItem(g.host, 1.2)
end

-- `where` = o corpo de quem chamou (nil: saiu ou caiu, e o gigante se desfaz). `life` = segundos em campo. `size` muda só a escala (fotos e testes)
function VigiaAlado.summon(rider: Model, where: () -> CFrame?, life: number, size: number?, rise: number?)
	local at = where()
	if not at then
		return
	end
	local scale = size or VigiaAlado.Scale
	local old = giants[rider]
	if old then
		drop(rider, old)
	end
	local pieces = SeaMesh.pieces("Vigia")
	local low = Graphics.Current.Effects < 0.6
	local yaw = heading(at)
	local base = CF(at.Position + kit.GROUND) * ANG(0, yaw, 0)
	local model = Instance.new("Model")
	model.Name = "Vigia"
	local host = kit.anchor(base * CF(0, 6 * scale, 0), life + 4)
	local limbs: { Limb } = {}
	local function add(piece: SeaMesh.Piece, name: string, parent: string?, joint: Vector3, center: Vector3)
		local part = SeaMesh.clone(piece, scale, model)
		part.Name, part.CastShadow, part.Transparency = name, not low, 1 -- a sombra no chão dá peso
		table.insert(limbs, { part = part, name = name, parent = parent, joint = joint, center = center, size = piece.size })
	end
	local order: { { name: string, piece: SeaMesh.Piece } } = {}
	for name, piece in pairs(pieces) do
		if name ~= "Raio" then
			table.insert(order, { name = name, piece = piece })
		end
	end
	table.sort(order, function(a, b)
		return a.piece.order < b.piece.order
	end)
	for _, o in ipairs(order) do
		add(o.piece, o.name, o.piece.parent, o.piece.joint, o.piece.center)
	end
	local trails: { Trail } = {}
	for _, b in ipairs(BLADES) do
		local blade = pieces.Raio
		add(blade, b.name, b.hand, b.grip, b.grip + blade.center)
		local part = limbs[#limbs].part
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = kit.at(part, V(0, 0, -blade.size.Z * 0.47) * scale), kit.at(part, V(0, 0, -blade.size.Z * 0.04) * scale)
		trail.Color = ColorSequence.new(VigiaAlado.Pale, VigiaAlado.Deep)
		trail.Transparency = kit.seq(0, 0.3, 0.4, 0.62, 1, 1)
		trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.FaceCamera, trail.Enabled = 0.26, 0.8, 0, false, false
		trail.Parent = part
		table.insert(trails, trail)
	end
	local rim = Instance.new("Highlight") -- contorno aceso: a silhueta aparece mesmo de noite
	rim.FillColor, rim.FillTransparency, rim.OutlineColor, rim.OutlineTransparency = VigiaAlado.Deep, 1, VigiaAlado.Pale, 1
	rim.DepthMode, rim.Adornee = Enum.HighlightDepthMode.Occluded, model
	rim.Parent = model
	model.Parent = host.Parent
	local lamp = kit.light(host, VigiaAlado.Lilac, math.min(14 * scale, 60), life + 3, true)
	lamp.Brightness = 1.5
	local mist = kit.emitter(host, kit.TEX.energy, VigiaAlado.Lilac, { Rate = if low then 5 else 14, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(3, 9), Acceleration = V(0, 10, 0), SpreadAngle = Vector2.new(180, 180),
		Size = kit.seq(0, math.min(scale, 6) * 0.6, 0.4, math.min(scale, 6) * 1.5, 1, 0), Transparency = kit.seq(0, 1, 0.25, 0.7, 1, 1) })
	local legs: { Leg } = {}
	for i, m in ipairs({ "D", "E" }) do
		local hip, knee, ankle = pieces[m .. "Coxa"].joint, pieces[m .. "Canela"].joint, pieces[m .. "Garra"].joint
		legs[i] = { side = 3 - 2 * i, hip = hip, knee = knee, ankle = ankle, thigh = (knee - hip).Magnitude, shin = (ankle - knee).Magnitude, y = 0, goal = 0, seen = 0, down = true }
	end
	local parts = table.create(#limbs)
	for i, l in ipairs(limbs) do
		parts[i] = l.part
	end
	local now = os.clock()
	local g: Giant = {
		model = model, host = host, limbs = limbs, parts = parts, frames = table.create(#limbs, CFrame.identity), trails = trails, rim = rim, mist = mist, legs = legs, where = where, scale = scale, born = now, rise = rise or 0.8, finish = now + life,
		base = base, yaw = yaw, speed = 0, turning = 0, stride = 0, core = (base * CF(CORE * scale)).Position, shown = -1, pose = table.clone(BORN), start = table.clone(BORN), keys = { { at = 0.9, pose = CALM } }, moveAt = now, last = 0.9, hits = {}, blades = {}, done = 0, low = false,
	}
	giants[rider] = g
	board(rider, g)
end

-- some em pedaços de luz
function VigiaAlado.finish(rider: Model?)
	local g = rider and giants[rider]
	if not g or g.leaveAt then
		return
	end
	g.leaveAt = os.clock()
	kit.embers(g.core, VigiaAlado.Pale, 90, 90, 14)
	kit.energy(g.core, VigiaAlado.Lilac, 26, 70, 14, 12)
end

local function begin(g: Giant, keys: { Key }, dir: Vector3, hits: { number }, blades: { number }, low: boolean, onHit: ((number, Vector3) -> ())?)
	g.start = table.clone(g.pose) -- sai da pose em que estiver, mesmo no meio de outro golpe
	g.keys, g.moveAt, g.last, g.hits, g.blades, g.done, g.low, g.onHit = keys, os.clock(), keys[#keys].at, hits, blades, 0, low, onHit
	if (dir * FLAT).Magnitude > 0.05 then
		g.yaw = math.atan2(-dir.X, -dir.Z)
	end
end
-- O GOLPE DA TECLA C: corte e depois as duas lâminas cravadas. `hits` = segundos de cada um; `onHit(i, ponta da lâmina)`
function VigiaAlado.strike(rider: Model?, dir: Vector3, hits: { number }, onHit: ((number, Vector3) -> ())?)
	local g = rider and giants[rider]
	if not g or g.leaveAt then
		return
	end
	local first, last = hits[1], hits[#hits]
	local keys: { Key } = { { at = first * 0.7, pose = WIND }, { at = first - 0.05, pose = SLASH, cut = true } }
	if #hits > 1 then
		table.insert(keys, { at = first + (last - first) * 0.68, pose = RAISE })
		table.insert(keys, { at = last - 0.07, pose = SLAM, cut = true }) -- as lâminas seguem com atraso: saem antes para cravar na hora certa
	end
	table.insert(keys, { at = last + 0.45, pose = keys[#keys].pose }) -- segura a batida
	begin(g, keys, dir, hits, { 1, 1 }, true, onHit)
end
-- O CLIQUE: `step` 1 = a espada de cima, 2 = a de baixo, 3 = as duas. `hit` = segundo em que bate. As pernas continuam livres para andar
function VigiaAlado.slash(rider: Model?, step: number, dir: Vector3, hit: number, onHit: ((number, Vector3) -> ())?)
	local g = rider and giants[rider]
	if not g or g.leaveAt then
		return
	end
	local wind, cut = if step == 1 then WIND elseif step == 2 then WINDB else RAISE, if step == 1 then CUTA elseif step == 2 then CUTB else CUTC
	begin(g, { { at = hit * 0.58, pose = wind }, { at = hit - 0.05, pose = cut, cut = true }, { at = hit + 0.22, pose = cut } }, dir, { hit }, { if step == 2 then 2 else 1 }, false, onHit)
end

local RETURN = 0.8 -- segundos para voltar à pose de descanso
local LEGS = { DCoxa = true, ECoxa = true, DCanela = true, ECanela = true }
local function acting(g: Giant, name: string, base: Vector3, clock: number): Vector3
	local keys = g.keys
	if not keys or (LEGS[name] and not g.low) then
		return base
	end
	local t = clock - (LATE[name] or LATE[string.sub(name, 2)] or 0)
	if t >= g.last then
		return (keys[#keys].pose[name] or base):Lerp(base, smooth((t - g.last) / RETURN))
	end
	local from, before, cut = g.start[name] or base, 0, false
	for _, key in ipairs(keys) do
		local to = key.pose[name] or base
		if t < key.at then
			local u = math.clamp((t - before) / math.max(0.01, key.at - before), 0, 1)
			return from:Lerp(to, if key.cut then u * u * u elseif cut then 1 - (1 - u) ^ 3 else smooth(u))
		end
		from, before, cut = to, key.at, key.cut == true
	end
	return from
end

local DUTY = 0.62 -- parte da passada em que o pé fica no chão
local function update(rider: Model, g: Giant, dt: number, now: number)
	local spot = g.where()
	if not g.leaveAt and (not spot or now > g.finish) then
		VigiaAlado.finish(rider)
	end
	local gone = if g.leaveAt then (now - g.leaveAt) / 0.85 else 0
	if gone >= 1 or not g.host.Parent or not rider.Parent then
		drop(rider, g)
		return
	end
	local scale, age = g.scale, now - g.born
	local clock = now - g.moveAt
	if g.keys and clock > g.last + RETURN + 0.12 then
		g.keys, g.low = nil, false
	end

	-- ACOMPANHA O DONO: anda com ele e vira devagar, com o peso de um gigante
	if spot and not g.leaveAt then
		local target = spot.Position + kit.GROUND
		local before = g.base.Position
		local at = if (target - before).Magnitude > 120 then target else before:Lerp(target, 1 - math.exp(-dt * 10))
		local travelled = ((at - before) * FLAT).Magnitude
		g.speed += (math.min(travelled / math.max(dt, 1e-3), 60) - g.speed) * (1 - math.exp(-dt * 6))
		if not g.keys then
			g.yaw = heading(spot)
		end
		local facing = heading(g.base)
		local turn = wrap(g.yaw - facing) * (1 - math.exp(-dt * (if g.keys and clock < g.last then 9 else 2.4)))
		g.turning += (math.clamp(math.abs(turn) / math.max(dt, 1e-3) / 0.8, 0, 1) - g.turning) * (1 - math.exp(-dt * 6))
		g.base = CF(at) * ANG(0, facing + turn, 0)
		local reach = 0.5 + 0.4 * math.clamp((g.speed - 16) / 12, 0, 1)
		local cycle = 2 * reach / DUTY * scale -- em contato, o pé anda para trás na mesma medida em que o corpo vai para a frente: não desliza
		local busy = math.max(math.clamp(g.speed / 6, 0, 1), g.turning)
		g.stride = if busy > 0.04 then (g.stride + (travelled + g.turning * dt * 14) / cycle) % 1 else g.stride
	end
	local walk, moving = math.clamp(g.speed / 6, 0, 1), math.max(math.clamp(g.speed / 6, 0, 1), g.turning)
	local half = (0.5 + 0.4 * math.clamp((g.speed - 16) / 12, 0, 1)) * walk
	local wave = g.stride * 2 * math.pi
	local s, c2 = sin(wave), math.cos(wave * 2)
	local breath, slow = sin(now * 1.3), sin(now * 0.45)

	local pose = g.pose
	for _, l in ipairs(g.limbs) do
		local name = l.name
		local rest = CALM[name] or Vector3.zero
		if name == "Tronco" then
			rest += V(breath * 1.2 - 3 * walk + c2 * 1.4 * moving, s * 7 * walk + slow * 3 * (1 - walk), s * 2.5 * moving)
		elseif name == "Cabeca" then
			rest += V(-breath - c2 * 1.2 * moving + 2 * walk, slow * 16 * (1 - walk) - s * 6 * walk, -s * 1.8 * moving)
		elseif name == "DBraco" or name == "DBracoB" then
			rest += V(-s * 12 * walk + breath * 1.4, 0, breath)
		elseif name == "EBraco" or name == "EBracoB" then
			rest += V(s * 12 * walk + breath * 1.4, 0, -breath)
		end
		pose[name] = acting(g, name, rest, clock)
	end
	local flap = sin(now * 1.5) * 6 + c2 * 5 * walk
	pose.DAsaAlta += V(0, flap, flap * 0.5)
	pose.EAsaAlta -= V(0, flap, flap * 0.5)
	for i, m in ipairs({ "D", "E" }) do -- a ombreira acompanha só uma parte do braço
		local arm = pose[m .. "Braco"]
		pose[m .. "Ombro"] = V(arm.X * 0.12, 0, (arm.Z - (3 - 2 * i) * 60) * 0.35)
	end

	-- PERNAS: nos golpes da tecla C quem manda é a pose; andando ou parado, cada tornozelo segue a passada e o joelho dobra sozinho
	local plant = if g.low and g.keys then 1 - math.max(moving * 0.8, smooth((clock - g.last) / RETURN)) else 0
	local rise = 1 - (1 - math.clamp(age / g.rise, 0, 1)) ^ 3
	local ankles, deep = {}, 0
	local posed, low = {}, math.huge
	for i, leg in ipairs(g.legs) do
		local m = if i == 1 then "D" else "E"
		local a, b = pose[m .. "Coxa"], pose[m .. "Canela"]
		local rel = CF(leg.hip) * ANG(rad(a.X), 0, 0) * ANG(0, 0, rad(a.Z)) * CF(-leg.hip) * CF(leg.knee) * ANG(rad(b.X), 0, 0) * CF(-leg.knee)
		posed[i] = rel * leg.ankle
		low = math.min(low, posed[i].Y)
	end
	for i, leg in ipairs(g.legs) do
		local phase = (g.stride + (i - 1) * 0.5) % 1
		local swing = 1 - DUTY
		local z, lift
		if phase < swing then -- no ar: de trás para a frente
			local u = phase / swing
			z, lift = half - 2 * half * smooth(u), sin(u * math.pi) ^ 0.8 * (0.34 + 0.2 * walk) * moving
			leg.down = false
		else
			z, lift = -half + 2 * half * (phase - swing) / DUTY, 0
			if not leg.down then
				leg.down = true
				if VigiaAlado.step and age > 1.2 and not g.leaveAt and moving > 0.3 then
					VigiaAlado.step((g.base * CF(V(leg.ankle.X, 0, z) * scale)).Position, 0.45 + 0.4 * walk)
				end
			end
		end
		if now >= leg.seen then -- a altura do chão embaixo de cada pé (ladeira, calçada, beira do cais)
			leg.seen = now + 0.2
			local foot = (g.base * CF(V(leg.ankle.X, 0, z) * scale)).Position
			local floor = VfxFormas.land(foot, 26)
			leg.goal = math.clamp((floor.Y - foot.Y) / scale, -0.7, 0.7)
		end
		leg.y += (leg.goal - leg.y) * (1 - math.exp(-dt * 6))
		local home = V(leg.ankle.X * 1.06, ANKLE + lift + leg.y * (1 - lift), z)
		local held = posed[i] + V(0, ANKLE - low, 0)
		ankles[i] = home:Lerp(held, plant)
		deep = math.max(deep, -leg.y)
	end
	local sink = (0.1 + 0.05 * moving + deep + (0.04 + 0.05 * c2) * walk) * (1 - plant) + (low - ANKLE) * plant
	local body = CF(-s * 0.1 * moving * (1 - plant), -sink, 0)
	local world: { [string]: CFrame } = {}
	for i, leg in ipairs(g.legs) do
		local m = if i == 1 then "D" else "E"
		local hip = body * leg.hip
		local rel = ankles[i] - hip
		local far = math.clamp(rel.Magnitude, 0.8, leg.thigh + leg.shin - 0.015)
		local way = rel.Unit
		local along = (leg.thigh ^ 2 - leg.shin ^ 2 + far * far) / (2 * far)
		local bend = V(leg.side * 0.2, 0, -1) -- joelho para a frente e um pouco para fora
		bend = (bend - way * bend:Dot(way)).Unit
		local knee = hip + way * along + bend * math.sqrt(math.max(0, leg.thigh ^ 2 - along * along))
		local ankle = hip + way * far
		world[m .. "Coxa"] = CF(hip) * bone(knee - hip) * bone(leg.knee - leg.hip):Inverse() * CF(-leg.hip)
		world[m .. "Canela"] = CF(knee) * bone(ankle - knee) * bone(leg.ankle - leg.knee):Inverse() * CF(-leg.knee)
		local phase = (g.stride + (i - 1) * 0.5) % 1
		local tilt = if phase < 1 - DUTY then -sin(math.min(1, phase / (1 - DUTY) * 1.5) * math.pi) * 20 * walk * (1 - plant) else 0
		world[m .. "Garra"] = CF(ankle) * ANG(rad(tilt), 0, 0) * CF(-leg.ankle) -- a sola fica reta no chão
	end

	-- encaixa peça por peça, da cintura para as pontas
	local base = g.base * CF(0, (-7 * (1 - rise) + gone * gone * 0.6) * scale, 0)
	for i, l in ipairs(g.limbs) do
		local rel = world[l.name]
		if not rel then
			local a = pose[l.name] or Vector3.zero
			rel = (if l.parent then world[l.parent] or body else body) * CF(l.joint) * ANG(0, rad(a.Y), 0) * ANG(rad(a.X), 0, 0) * ANG(0, 0, rad(a.Z)) * CF(-l.joint)
			world[l.name] = rel
		end
		local mid = rel * CF(l.center)
		g.frames[i] = base * (CF(mid.Position * scale) * mid.Rotation)
	end
	g.core = (base * CF((world.Tronco * CORE) * scale)).Position
	g.host.CFrame = base * CF(0, 6 * scale, 0)
	workspace:BulkMoveTo(g.parts, g.frames, Enum.BulkMoveMode.FireCFrameChanged)
	local shown = smooth(age / (g.rise * 0.7)) * (1 - smooth(gone))
	if shown ~= g.shown then
		g.shown = shown
		for _, p in ipairs(g.parts) do
			p.Transparency = 1 - (1 - CLEAR) * shown
		end
		g.rim.FillTransparency, g.rim.OutlineTransparency = 1 - 0.14 * shown, 1 - 0.7 * shown
	end

	local cutting = false
	for i, hit in ipairs(g.hits) do
		cutting = cutting or (clock > hit - 0.16 and clock < hit + 0.1)
		if clock >= hit and g.done < i and not g.leaveAt then
			g.done = i
			if g.onHit then
				local blade = g.trails[g.blades[i] or 1].Parent :: BasePart
				task.spawn(g.onHit, i, blade.CFrame * V(0, 0, -blade.Size.Z * 0.42))
			end
		end
	end
	for _, trail in ipairs(g.trails) do
		trail.Enabled = cutting and gone == 0
	end
	g.mist.Enabled = gone == 0
end

-- a mesma peça serve para vários donos; sem ninguém em campo o laço não faz nada
RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	for rider, g in pairs(giants) do
		update(rider, g, math.min(dt, 0.1), now)
	end
end)

return VigiaAlado
