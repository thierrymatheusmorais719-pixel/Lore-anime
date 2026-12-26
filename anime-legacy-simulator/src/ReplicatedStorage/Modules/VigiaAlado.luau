--!strict
-- VigiaAlado (ModuleScript) — ReplicatedStorage > Modules > VigiaAlado
-- Vigia da Tempestade: o guardião do Sasuke de armadura completa, com quatro asas, duas espadas e escudo (malhas de
-- tools/fauna/vigia.py). Sobe do chão atrás do dono, abre as asas, corta com uma lâmina, crava as duas e se desfaz em penas.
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
VigiaAlado.Lilac, VigiaAlado.Pale, VigiaAlado.Deep = Color3.fromRGB(176, 142, 255), Color3.fromRGB(236, 224, 255), Color3.fromRGB(104, 72, 206)
local GRIP = V(2.52, 4.24, -0.18) -- mão direita (a esquerda é o espelho)
local ANKLE = 0.62
local CORE = V(0, 6.82, -0.62) -- meio do vão do peito: ali fica o corpo de quem usou
local ENTER = 0.14 -- o jogador faz o gesto do golpe antes de subir
local CLEAR = 0.06 -- transparência do corpo de energia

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
local BORN = both({ Tronco = V(-34, 0, 0), Cabeca = V(-24, 0, 0), DBraco = V(34, 24, 6), DMao = V(66, 0, 0), DRaio = V(-70, 0, 0), DCoxa = V(62, 0, 8), DCanela = V(-88, 0, 0), DAsaAlta = V(0, -72, -34), DAsaBaixa = V(0, -66, -10) })
local WIND = { Tronco = V(10, -36, 0), Cabeca = V(-4, 28, 0), DBraco = V(138, 0, 34), DMao = V(46, 0, 0), DRaio = V(-8, 0, 0), EBraco = V(18, 0, -26), EMao = V(40, 0, 0), ERaio = V(-70, 0, 0), DCoxa = V(-8, 0, 6), DCanela = V(-16, 0, 0), ECoxa = V(24, 0, -6), ECanela = V(-26, 0, 0),
	DAsaAlta = V(0, 10, 8), EAsaAlta = V(0, -10, -8), DAsaBaixa = V(0, 8, 0), EAsaBaixa = V(0, -8, 0) } :: Pose
local SLASH = { Tronco = V(-20, 38, 0), Cabeca = V(10, -26, 0), DBraco = V(58, 34, 8), DMao = V(12, 0, 0), DRaio = V(-70, 26, 0), EBraco = V(-16, 0, -30), EMao = V(34, 0, 0), ERaio = V(-58, 0, 0), DCoxa = V(34, 0, 6), DCanela = V(-40, 0, 0), ECoxa = V(-20, 0, -6), ECanela = V(-14, 0, 0),
	DAsaAlta = V(0, -34, -6), EAsaAlta = V(0, 18, 0), DAsaBaixa = V(0, -24, 0), EAsaBaixa = V(0, 14, 0) } :: Pose
local RAISE = both({ Tronco = V(15, 0, 0), Cabeca = V(-6, 0, 0), DBraco = V(158, 0, 16), DMao = V(34, 0, 0), DRaio = V(-14, 0, 0), DCoxa = V(-6, 0, 7), DCanela = V(-14, 0, 0), DAsaAlta = V(0, 16, 12), DAsaBaixa = V(0, 12, 6) })
local SLAM = both({ Tronco = V(-34, 0, 0), Cabeca = V(22, 0, 0), DBraco = V(66, 14, 4), DMao = V(10, 0, 0), DRaio = V(-72, 6, 0), DCoxa = V(40, 0, 10), DCanela = V(-58, 0, 0), ECoxa = V(-14, 0, -10), ECanela = V(-34, 0, 0), DAsaAlta = V(0, -46, -10), DAsaBaixa = V(0, -34, -6) })
local STAND = both({ Tronco = V(2, 0, 0), Cabeca = V(-6, 0, 0), DBraco = V(12, 0, 26), DMao = V(30, 0, 0), DRaio = V(-92, -14, 0), DCoxa = V(8, 0, 6), DCanela = V(-10, 0, 0), ECoxa = V(-8, 0, -6), ECanela = V(-6, 0, 0), DAsaAlta = V(0, 6, 4), DAsaBaixa = V(0, 4, 0) })
VigiaAlado.Poses = { BORN = BORN, WIND = WIND, SLASH = SLASH, RAISE = RAISE, SLAM = SLAM, STAND = STAND }
-- a ponta chega depois do corpo: as asas e as lâminas seguem com atraso
local LATE: { [string]: number } = { Cabeca = 0.02, Mao = 0.02, Raio = 0.035, AsaAlta = 0.09, AsaBaixa = 0.12 }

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

-- quem usou o golpe flutua no peito do gigante, com o próprio avatar. Só o DESENHO sobe (HeroMoves, igual ao Colosso): para o servidor o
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
		for side, s in pairs({ Right = 1, Left = -1 }) do -- braços junto do corpo para caber no vão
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
		part.Name, part.CastShadow, part.Transparency = name, false, 1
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
	for i, mark in ipairs({ "D", "E" }) do
		local s = 3 - 2 * i
		local grip = GRIP * V(s, 1, 1)
		local blade = pieces.Raio
		add(blade, mark .. "Raio", mark .. "Mao", grip, grip + blade.center)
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
	local lamp = kit.light(host, VigiaAlado.Lilac, 14 * scale, life, true)
	lamp.Brightness = 1.5
	local mist = kit.emitter(host, kit.TEX.energy, VigiaAlado.Lilac, { Rate = 16, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(3, 9), Acceleration = V(0, 10, 0), SpreadAngle = Vector2.new(180, 180),
		Size = kit.seq(0, scale * 0.6, 0.4, scale * 1.5, 1, 0), Transparency = kit.seq(0, 1, 0.25, 0.7, 1, 1) })

	local first, last = hits[1], hits[#hits]
	local keys: { Key } = { { at = 0, pose = BORN }, { at = first * 0.7, pose = WIND }, { at = first, pose = SLASH, cut = true } }
	if #hits > 1 then
		table.insert(keys, { at = first + (last - first) * 0.68, pose = RAISE })
		table.insert(keys, { at = last, pose = SLAM, cut = true })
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
			for _, m in ipairs({ "D", "E" }) do -- a sola fica reta no chão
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
