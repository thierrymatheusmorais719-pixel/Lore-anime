--!strict
-- Colosso (ModuleScript) — ReplicatedStorage > Modules > Colosso
-- O guerreiro gigante de energia do poder Guerra Índigo: monta a malha esculpida (SeaMeshes.Colosso), acompanha o dono, anda,
-- respira, bate as asas e luta com duas espadas. Roda no CLIENTE e só desenha: quem conta tempo e dano é o servidor.

local RunService = game:GetService("RunService")
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local kit = Vfx.kit
local TEX = kit.TEX

local Colosso = {}
local V, rad, sin = Vector3.new, math.rad, math.sin
local SCALE = 5 -- a escultura tem 11 unidades: 55 studs de altura
local CLEAR = 0.1 -- transparência do corpo de energia
local INDIGO, SKY, ICE = Color3.fromRGB(62, 104, 246), Color3.fromRGB(120, 190, 255), Color3.fromRGB(214, 240, 255)
local CORE = V(0, 7.02, -0.5) -- abertura do peito, onde o dono flutua
local GRIP = V(1.84, 4.2, 0) -- mão direita (a esquerda é o espelho)
Colosso.Height = 11 * SCALE

type Pose = { [string]: Vector3 } -- graus de cada junta: X = para a frente, Y = girar, Z = para o lado
type Key = { At: number, Pose: Pose }
export type Limb = { part: BasePart, name: string, parent: string?, joint: Vector3, center: Vector3, size: Vector3, late: number }
export type Giant = {
	limbs: { Limb }, host: BasePart, model: Model, where: () -> CFrame?, born: number, leaveAt: number?, finish: number, base: CFrame, yaw: number, speed: number, stride: number,
	pose: Pose, move: { Key }?, moveAt: number, core: Vector3, flames: { ParticleEmitter }, grown: boolean,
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

-- os dois lados com os mesmos números: o esquerdo é o espelho do direito
local function both(p: Pose): Pose
	local out: Pose = {}
	for name, a in pairs(p) do
		out[name] = a
		if string.sub(name, 1, 1) == "R" then
			local other = "L" .. string.sub(name, 2)
			out[other] = p[other] or V(a.X, -a.Y, -a.Z)
		end
	end
	return out
end
local IDLE = both({ Torso = V(-3, 0, 0), Head = V(2, 0, 0), RUpper = V(14, 0, 16), RFore = V(34, 0, 0), RSword = V(-62, -14, 0), RThigh = V(5, 0, 7), RShin = V(-10, 0, -5) })

-- golpes: puxa, corta e volta. O corte passa na frente em HIT segundos (igual ao TickInterval do GameConfig)
local HIT = 0.35
local MOVES: { { Key } } = {
	{ -- 1: direita, de cima para baixo na diagonal
		{ At = 0.2, Pose = { Torso = V(4, -34, 0), Head = V(0, 24, 0), RUpper = V(168, 0, 26), RFore = V(58, 0, 0), RSword = V(-8, 0, 0), LUpper = V(30, 0, -34), LFore = V(48, 0, 0) } },
		{ At = HIT, Pose = { Torso = V(-22, 30, 0), Head = V(12, -20, 0), RUpper = V(66, 26, -8), RFore = V(6, 0, 0), RSword = V(-72, 0, 0), LUpper = V(-26, 0, -40), LFore = V(36, 0, 0), RThigh = V(26, 0, 6), RShin = V(-30, 0, -4), LThigh = V(-18, 0, -8), LShin = V(-14, 0, 4) } },
		{ At = 0.52, Pose = { Torso = V(-26, 44, 0), Head = V(14, -30, 0), RUpper = V(30, 44, -14), RFore = V(14, 0, 0), RSword = V(-58, 0, 0) } },
	},
	{ -- 2: esquerda, a volta
		{ At = 0.2, Pose = { Torso = V(4, 34, 0), Head = V(0, -24, 0), LUpper = V(168, 0, -26), LFore = V(58, 0, 0), LSword = V(-8, 0, 0), RUpper = V(30, 0, 34), RFore = V(48, 0, 0) } },
		{ At = HIT, Pose = { Torso = V(-22, -30, 0), Head = V(12, 20, 0), LUpper = V(66, -26, 8), LFore = V(6, 0, 0), LSword = V(-72, 0, 0), RUpper = V(-26, 0, 40), RFore = V(36, 0, 0), LThigh = V(26, 0, -6), LShin = V(-30, 0, 4), RThigh = V(-18, 0, 8), RShin = V(-14, 0, -4) } },
		{ At = 0.52, Pose = { Torso = V(-26, -44, 0), Head = V(14, 30, 0), LUpper = V(30, -44, 14), LFore = V(14, 0, 0), LSword = V(-58, 0, 0) } },
	},
	{ -- 3: as duas espadas se cruzam na horizontal
		{ At = 0.2, Pose = both({ Torso = V(12, 0, 0), Head = V(-8, 0, 0), RUpper = V(84, -78, 0), RFore = V(20, 0, 0), RSword = V(-80, 0, 0), RWing = V(0, 24, 0) }) },
		{ At = HIT, Pose = both({ Torso = V(-20, 0, 0), Head = V(10, 0, 0), RUpper = V(80, 22, 0), RFore = V(10, 0, 0), RSword = V(-84, 16, 0), RWing = V(0, -26, 0), RThigh = V(12, 0, 10), RShin = V(-24, 0, -6) }) },
		{ At = 0.54, Pose = both({ Torso = V(-22, 0, 0), Head = V(12, 0, 0), RUpper = V(70, 44, 0), RFore = V(24, 0, 0), RSword = V(-80, 20, 0) }) },
	},
}
-- corte final: levanta as duas espadas durante a carga e desce tudo
local function chop(charge: number): { Key }
	return {
		{ At = charge * 0.55, Pose = both({ Torso = V(12, 0, 0), Head = V(-10, 0, 0), RUpper = V(172, 8, 6), RFore = V(34, 0, 0), RSword = V(-4, 0, 0), RWing = V(0, 30, 10) }) },
		{ At = charge * 0.88, Pose = both({ Torso = V(17, 0, 0), Head = V(-14, 0, 0), RUpper = V(184, 8, 4), RFore = V(48, 0, 0), RSword = V(4, 0, 0), RWing = V(0, 34, 14) }) },
		{ At = charge + 0.04, Pose = both({ Torso = V(-38, 0, 0), Head = V(24, 0, 0), RUpper = V(76, 6, -4), RFore = V(2, 0, 0), RSword = V(-66, 0, 0), RWing = V(0, -30, -8), RThigh = V(30, 0, 9), RShin = V(-44, 0, -5) }) },
		{ At = charge + 0.55, Pose = both({ Torso = V(-40, 0, 0), Head = V(26, 0, 0), RUpper = V(70, 6, -4), RFore = V(4, 0, 0), RSword = V(-62, 0, 0), RThigh = V(30, 0, 9), RShin = V(-44, 0, -5) }) },
	}
end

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

local LATE: { [string]: number } = { Torso = 0, Head = 0.3, Glow = 0.75, Upper = 0.18, Fore = 0.32, Thigh = 0.12, Shin = 0.22, Wing = 0.5, Sword = 0.6 }
local GROW = 1.15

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

-- `where` devolve a posição do dono (no chão: o meio do corpo dele); nil = sumiu e o colosso se desfaz
function Colosso.summon(key: any, where: () -> CFrame?, time: number)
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
			add(sword, name .. "Sword", name .. "Fore", grip, grip + sword.center)
		end
	end
	-- contorno de energia: deixa a silhueta acesa mesmo de noite
	local rim = Instance.new("Highlight")
	rim.FillColor, rim.FillTransparency = INDIGO, 0.78
	rim.OutlineColor, rim.OutlineTransparency = ICE, 0.15
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.Adornee = model
	rim.Parent = model
	model.Parent = host.Parent
	-- labaredas azuis subindo dos ombros, das costas e dos pés
	local flames: { ParticleEmitter } = {}
	for _, f in ipairs({ { V(1.7, 8.2, 0.2), 9, 16 }, { V(-1.7, 8.2, 0.2), 9, 16 }, { V(0, 8.6, 1), 12, 14 }, { V(0, 4.6, 0.6), 12, 12 }, { V(0, 0.6, 0), 13, 16 } }) do
		local e = kit.emitter(kit.at(host, (f[1] :: Vector3) * SCALE), TEX.energy, INDIGO, { Color = ColorSequence.new(SKY, INDIGO), Rate = f[3], LockedToPart = false, Lifetime = NumberRange.new(0.6, 1.3), Speed = NumberRange.new(6, 20), SpreadAngle = Vector2.new(48, 48), EmissionDirection = Enum.NormalId.Top,
			Acceleration = V(0, 14, 0), Size = kit.seq(0, (f[2] :: number) * 0.5, 0.35, f[2], 1, 0.4), RotSpeed = NumberRange.new(-90, 90), Transparency = kit.seq(0, 1, 0.15, 0.35, 0.6, 0.6, 1, 1), Brightness = 3 })
		table.insert(flames, e)
	end
	local lamp = kit.light(host, INDIGO, 48, time, true)
	lamp.Brightness = 5
	giants[key] = {
		limbs = limbs, host = host, model = model, where = where, born = os.clock(), finish = os.clock() + time, base = base, yaw = yaw, speed = 0, stride = 0, pose = table.clone(IDLE), move = nil, moveAt = 0,
		core = base * (CORE * SCALE), flames = flames, grown = false,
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

-- `step` 1 a 3 = cortes; `charge` = corte final (levanta as espadas por `charge` segundos)
function Colosso.strike(key: any, step: number, dir: Vector3, charge: number?)
	local g = giants[key]
	if not g or g.leaveAt then
		return
	end
	g.move = if charge then chop(charge) else MOVES[(step - 1) % #MOVES + 1]
	g.moveAt = os.clock()
	if (dir * V(1, 0, 1)).Magnitude > 0.05 then
		g.yaw = math.atan2(-dir.X, -dir.Z)
	end
end

-- pose do golpe no segundo t, misturada com a pose parada; depois do último quadro volta sozinha
local function acting(g: Giant, rest: Pose, t: number): Pose
	local move = g.move
	if not move then
		return rest
	end
	local last = move[#move]
	if t > last.At + 0.4 then
		g.move = nil
		return rest
	end
	local from, to, k = rest, move[1].Pose, 0
	if t >= last.At then
		from, to, k = last.Pose, rest, smooth((t - last.At) / 0.4)
	else
		local before = 0
		for i, key in ipairs(move) do
			if t < key.At then
				to = key.Pose
				from = if i > 1 then move[i - 1].Pose else rest
				local u = (t - before) / (key.At - before)
				k = if i == #move - 1 then u * u else smooth(u) -- o corte acelera até bater
				break
			end
			before = key.At
		end
	end
	local out: Pose = {}
	for name in pairs(g.pose) do
		local base = rest[name] or Vector3.zero
		out[name] = (from[name] or base):Lerp(to[name] or base, k)
	end
	return out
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
	-- acompanha o dono com o peso de um gigante
	if spot and not g.leaveAt then
		local target = spot.Position + kit.GROUND
		local before = g.base.Position
		local at = before:Lerp(target, 1 - math.exp(-dt * 12))
		local flat = ((at - before) * V(1, 0, 1)).Magnitude
		g.speed += (flat / math.max(dt, 1e-3) - g.speed) * (1 - math.exp(-dt * 8))
		g.stride += flat / (SCALE * 1.7)
		if not g.move then
			g.yaw = heading(spot)
		end
		local facing = heading(g.base)
		local turn = (g.yaw - facing + math.pi) % (2 * math.pi) - math.pi
		g.base = CFrame.new(at) * CFrame.Angles(0, facing + turn * (1 - math.exp(-dt * (if g.move then 16 else 7))), 0)
	end
	local walk = math.clamp(g.speed / 14, 0, 1)
	local s, breath = sin(g.stride), sin(now * 1.7)
	local rest: Pose = {}
	for name, a in pairs(IDLE) do
		rest[name] = a
	end
	rest.Torso = V(-3 + breath * 1.2 - walk * 7, s * 5 * walk, 0)
	rest.RThigh, rest.LThigh = IDLE.RThigh + V(s * 27 * walk, 0, 0), IDLE.LThigh + V(-s * 27 * walk, 0, 0)
	rest.RShin, rest.LShin = IDLE.RShin - V(math.max(0, -math.cos(g.stride + 0.6)) * 34 * walk, 0, 0), IDLE.LShin - V(math.max(0, math.cos(g.stride + 0.6)) * 34 * walk, 0, 0)
	rest.RUpper, rest.LUpper = IDLE.RUpper + V(breath * 2 - s * 9 * walk, 0, breath), IDLE.LUpper + V(breath * 2 + s * 9 * walk, 0, -breath)
	local age = now - g.born
	local open = smooth((age - 0.5) / 0.6) -- as asas nascem fechadas e se abrem
	local flap = sin(now * 2.1) * 7
	rest.RWing, rest.LWing = V(0, -(1 - open) * 62 + flap, (1 - open) * -30 + flap * 0.5), V(0, (1 - open) * 62 - flap, (1 - open) * 30 - flap * 0.5)
	rest.Head = V(2 + breath, 0, 0)
	for name in pairs(rest) do
		g.pose[name] = g.pose[name] or Vector3.zero
	end
	g.pose = acting(g, rest, now - g.moveAt)
	-- encaixa peça por peça, da cintura para as pontas
	local size = SCALE * (0.35 + 0.65 * (1 - (1 - math.clamp(age / GROW, 0, 1)) ^ 4))
	local bob = V(0, -math.abs(s) * 0.12 * walk + breath * 0.02, 0)
	local world: { [string]: CFrame } = {}
	for _, l in ipairs(g.limbs) do
		local a = g.pose[l.name] or Vector3.zero
		local up = if l.parent then world[l.parent] or CFrame.identity else CFrame.new(bob)
		if l.name == "RThigh" or l.name == "LThigh" then
			up = CFrame.new(bob) -- o quadril não gira com o golpe: os pés ficam plantados
		end
		local rel = up * CFrame.new(l.joint) * CFrame.Angles(0, rad(a.Y), 0) * CFrame.Angles(rad(a.X), 0, 0) * CFrame.Angles(0, 0, rad(a.Z)) * CFrame.new(-l.joint)
		world[l.name] = rel
		local mid = rel * CFrame.new(l.center)
		l.part.CFrame = g.base * CFrame.new(mid.Position * size + V(0, gone * gone * 6, 0)) * mid.Rotation
		if not g.grown then
			l.part.Size = l.size * size
		end
		local shown = smooth((age - l.late) / 0.45) * (1 - smooth(gone))
		l.part.Transparency = 1 - (1 - (if l.name == "Glow" then 0 else CLEAR)) * shown
	end
	g.grown = age > GROW + 0.1
	local rim = g.model:FindFirstChildOfClass("Highlight")
	if rim then
		rim.FillTransparency = 1 - 0.22 * smooth(age / 0.8) * (1 - gone)
		rim.OutlineTransparency = 1 - 0.85 * smooth(age / 0.5) * (1 - gone)
	end
	g.host.CFrame = g.base
	g.core = g.base * ((world.Torso * CORE) * size)
end

-- a mesma peça serve para vários donos; sem ninguém invocado o laço não faz nada
RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	for key, g in pairs(giants) do
		update(key, g, math.min(dt, 0.1), now)
	end
end)

return Colosso
