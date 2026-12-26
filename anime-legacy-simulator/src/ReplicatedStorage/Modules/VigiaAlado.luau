--!strict
-- VigiaAlado (ModuleScript) — ReplicatedStorage > Modules > VigiaAlado
-- Vigia da Tempestade: o guardião do Sasuke de corpo inteiro: quimono, quatro braços, duas asas de demônio e duas espadas (malhas de
-- tools/fauna/vigia.py). Sobe do chão atrás do dono, abre as asas, corta com uma lâmina, crava as duas e se desfaz em estilhaços.
-- Sem as malhas, ou nos gráficos baixos, quem aparece é o guardião de ossos (GuardiaoOsso). Só desenho, só no CLIENTE.

local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local HeroPose = require(script.Parent:WaitForChild("HeroPose"))
local kit = Vfx.kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin = math.rad, math.sin

local VigiaAlado = {}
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
local ENTER = 0.14 -- o jogador faz o gesto do golpe antes de subir
local CLEAR = 0 -- corpo sólido, como na folha: meio transparente, o peito e a saia sumiam contra o céu

type Pose = { [string]: Vector3 }
type Key = { at: number, pose: Pose, cut: boolean? }
type Limb = { part: BasePart, name: string, parent: string?, joint: Vector3, center: Vector3, size: Vector3 }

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
VigiaAlado.Poses = { BORN = BORN, WIND = WIND, SLASH = SLASH, RAISE = RAISE, SLAM = SLAM, STAND = STAND }
-- a ponta chega depois do corpo: as asas e as lâminas seguem com atraso
local LATE: { [string]: number } = { Cabeca = 0.02, BracoB = 0.03, Mao = 0.02, MaoB = 0.05, Raio = 0.035, AsaAlta = 0.09 }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function sample(keys: { Key }, name: string, now: number): Vector3
	local late = LATE[name] or LATE[string.sub(name, 2)] or 0
	local t = now - late
	local from = keys[1]
	for i = 2, #keys do
		local to = keys[i]
		if t < to.at then
			local u = math.clamp((t - from.at) / math.max(0.01, to.at - from.at), 0, 1)
			local k = if to.cut then u * u * u elseif from.cut then 1 - (1 - u) ^ 3 else smooth(u)
			return (from.pose[name] or Vector3.zero):Lerp(to.pose[name] or Vector3.zero, k)
		end
		from = to
	end
	return from.pose[name] or Vector3.zero
end

local ready = false
function VigiaAlado.preload()
	local pieces = SeaMesh.pieces("Vigia")
	local trunk = pieces.Tronco
	ready = trunk ~= nil and trunk.part:IsA("MeshPart")
end
function VigiaAlado.ready(): boolean
	return ready and Graphics.Current.Effects >= 0.6
end

-- quem usou o golpe flutua diante do peito do gigante, com o próprio avatar. Só o DESENHO sobe (HeroMoves, igual ao Colosso): para o servidor o
-- corpo continua no chão, então distância, colisão e dano não mudam. Desce sozinho quando o gigante se desfaz.
local function board(rider: Model, model: Model, life: number, core: () -> Vector3)
	local root = rider:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local span = life - ENTER
	HeroMoves.play(rider, function(t)
		local down = smooth((t - (span - 0.5)) / 0.42)
		local up = root.CFrame:PointToObjectSpace(core()) / (root.Size.Y / 2)
		local pose = HeroPose.hover(t * 1.6, up * (1 - down))
		if model.Parent == nil then
			pose.Move = Vector3.zero
		end
		for side, s in pairs({ Right = 1, Left = -1 }) do -- braços soltos junto do corpo
			pose[side .. "Shoulder"] = V(-10, 0, s * 9)
		end
		return pose
	end, span, true, "Vigia")
end

-- `at` = lugar no chão, olhando para o inimigo. `hits` = segundos do corte e da pancada. `onHit(i, ponta da lâmina)` em cada um
function VigiaAlado.show(at: CFrame, scale: number, hits: { number }, life: number, onHit: ((number, Vector3) -> ())?, rider: Model?)
	local pieces = SeaMesh.pieces("Vigia")
	local model = Instance.new("Model")
	model.Name = "Vigia"
	local host = kit.anchor(at * CF(0, 6 * scale, 0), life + 1)
	local limbs: { Limb } = {}
	local function add(piece: SeaMesh.Piece, name: string, parent: string?, joint: Vector3, center: Vector3)
		local part = SeaMesh.clone(piece, scale, model)
		part.Name, part.CastShadow, part.Transparency = name, true, 1 -- a sombra no chão dá peso
		if string.sub(name, 1, 3) == "Luz" then
			part.Material = Enum.Material.Neon
		end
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
	for _, o in ipairs(order) do -- as pernas saem do quadril parado, não do tronco que se dobra
		add(o.piece, o.name, if string.sub(o.name, 2) == "Coxa" then nil else o.piece.parent, o.piece.joint, o.piece.center)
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
	local lamp = kit.light(host, VigiaAlado.Lilac, math.min(14 * scale, 60), life, true)
	lamp.Brightness = 1.5
	local mist = kit.emitter(host, kit.TEX.energy, VigiaAlado.Lilac, { Rate = 16, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(3, 9), Acceleration = V(0, 10, 0), SpreadAngle = Vector2.new(180, 180),
		Size = kit.seq(0, math.min(scale, 6) * 0.6, 0.4, math.min(scale, 6) * 1.5, 1, 0), Transparency = kit.seq(0, 1, 0.25, 0.7, 1, 1) })

	local first, last = hits[1], hits[#hits]
	local keys: { Key } = { { at = 0, pose = BORN }, { at = first * 0.7, pose = WIND }, { at = first - 0.05, pose = SLASH, cut = true } }
	if #hits > 1 then
		table.insert(keys, { at = first + (last - first) * 0.68, pose = RAISE })
		table.insert(keys, { at = last - 0.07, pose = SLAM, cut = true }) -- as lâminas seguem com atraso: saem antes para cravar na hora certa
	end
	table.insert(keys, { at = last + 0.4, pose = keys[#keys].pose }) -- segura a batida
	table.insert(keys, { at = last + 1, pose = STAND })
	local parts, frames = table.create(#limbs), table.create(#limbs, CFrame.identity)
	for i, l in ipairs(limbs) do
		parts[i] = l.part
	end
	local born, done = os.clock(), 0
	local core = (at * CF(CORE * scale)).Position
	if rider then
		task.delay(ENTER, function()
			if model.Parent and rider.Parent then
				board(rider, model, life, function()
					return core
				end)
			end
		end)
	end
	task.spawn(function()
		while model.Parent do
			local now = os.clock() - born
			if now >= life then
				break
			end
			local gone = smooth((now - (life - 0.55)) / 0.55)
			local breath = sin(now * 3)
			local pose: Pose = {}
			for _, l in ipairs(limbs) do
				pose[l.name] = sample(keys, l.name, now)
			end
			local flap = sin(now * 4.2) * 5
			pose.DAsaAlta += V(0, flap, flap * 0.5)
			pose.EAsaAlta -= V(0, flap, flap * 0.5)
			pose.Tronco += V(breath, 0, 0)
			for i, m in ipairs({ "D", "E" }) do -- a ombreira acompanha só uma parte do braço e a sola fica reta no chão
				local arm = pose[m .. "Braco"]
				pose[m .. "Ombro"] = V(arm.X * 0.12, 0, (arm.Z - (3 - 2 * i) * 60) * 0.35)
				pose[m .. "Garra"] = V(-pose[m .. "Coxa"].X - pose[m .. "Canela"].X, 0, 0)
			end
			local world: { [string]: CFrame } = {}
			local low = math.huge
			for _, l in ipairs(limbs) do
				local a = pose[l.name] or Vector3.zero
				local up = if l.parent then world[l.parent] or CFrame.identity else CFrame.identity
				local rel = up * CF(l.joint) * ANG(0, rad(a.Y), 0) * ANG(rad(a.X), 0, 0) * ANG(0, 0, rad(a.Z)) * CF(-l.joint)
				world[l.name] = rel
				if string.sub(l.name, 2) == "Garra" then
					low = math.min(low, (rel * l.joint).Y)
				end
			end
			local rise = 1 - (1 - math.clamp(now / (first * 0.62), 0, 1)) ^ 3
			local base = at * CF(0, ((ANKLE - low) - 7 * (1 - rise)) * scale, 0) -- o pé mais baixo pisa no chão
			for i, l in ipairs(limbs) do
				local mid = world[l.name] * CF(l.center)
				frames[i] = base * (CF(mid.Position * scale) * mid.Rotation)
			end
			local heart = world.Tronco * CORE
			core = (base * CF(heart * scale)).Position
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			local shown = smooth(now / (first * 0.4)) * (1 - gone)
			for _, l in ipairs(limbs) do
				l.part.Transparency = 1 - (1 - (if string.sub(l.name, 1, 3) == "Luz" then 0 else CLEAR)) * shown
			end
			rim.FillTransparency, rim.OutlineTransparency = 1 - 0.14 * shown, 1 - 0.7 * shown
			local cutting = false
			for i, hit in ipairs(hits) do
				cutting = cutting or (now > hit - 0.16 and now < hit + 0.1)
				if now >= hit and done < i then
					done = i
					if onHit then
						local blade = trails[1].Parent :: BasePart
						onHit(i, blade.CFrame * V(0, 0, -blade.Size.Z * 0.42))
					end
				end
			end
			for _, trail in ipairs(trails) do
				trail.Enabled = cutting
			end
			mist.Enabled = gone == 0
			task.wait()
		end
		mist.Enabled = false
		model:Destroy()
	end)
end

return VigiaAlado
