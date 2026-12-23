--!strict
-- Vfx (ModuleScript) — ReplicatedStorage > Modules > Vfx
-- Todos os efeitos visuais do combate. Roda só no cliente (quem chama é o ClientController).
-- Usa apenas texturas que já vêm instaladas com o Roblox (rbxasset://textures/particles), sem upload.
-- Cada poder tem uma forma: ondas de ki, chamas, lança de raio, lâminas, chão explodindo e buraco negro.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

local Vfx = {}

local MAX_DISTANCE = 350 -- efeitos mais longe que isso da câmera não são criados
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local TEX = {
	glow = "rbxasset://textures/particles/explosion01_implosion_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	fireball = "rbxasset://textures/particles/explosion01_core_main.dds",
	energy = "rbxasset://textures/particles/fire_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	star = "rbxasset://textures/particles/sparkles_main.dds",
	vortex = "rbxasset://textures/particles/forcefield_vortex_main.dds",
}

local folder: Folder

--------------------------------------------------------------------------------
-- PEÇAS BÁSICAS
--------------------------------------------------------------------------------
local function tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal):Play()
end

local function seq(...: number): NumberSequence
	local v = { ... } -- pares tempo, valor
	local keys = {}
	for i = 1, #v, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(v[i], v[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function visible(pos: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam == nil or (cam.CFrame.Position - pos).Magnitude < MAX_DISTANCE
end

local function solid(shape: Enum.PartType, material: Enum.Material, color: Color3, size: Vector3, cf: CFrame, life: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = shape
	p.Material = material
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Parent = folder
	Debris:AddItem(p, life)
	return p
end

local function anchor(cf: CFrame, life: number, size: Vector3?): Part
	local p = solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, WHITE, size or Vector3.new(0.2, 0.2, 0.2), cf, life)
	p.Transparency = 1
	return p
end

-- LightEmission 1 soma com o fundo (some no céu claro); perto de 0 a cor fica cheia. Cor = cheia, branco = luz.
local function glowOf(color: Color3): number
	if math.max(color.R, color.G, color.B) < 0.05 then
		return 0 -- preto precisa cobrir o fundo
	end
	return if math.min(color.R, color.G, color.B) > 0.85 then 0.9 else 0.25
end

-- cor mais viva e um pouco mais escura, para aparecer também de dia
local function vivid(color: Color3): Color3
	local h, sat, v = color:ToHSV()
	if sat < 0.05 then
		return color
	end
	return Color3.fromHSV(h, math.clamp(sat * 1.5, 0.42, 1), math.min(1, v))
end

-- contorno escuro da mesma cor (traço de anime): faz o efeito aparecer contra o céu e a grama claros
local function ink(color: Color3): Color3
	local h, sat, v = color:ToHSV()
	return Color3.fromHSV(h, math.min(1, sat * 1.3 + 0.1), v * 0.42)
end

-- miolo quente: quase branco, mas ainda com a cor do poder
local function core(color: Color3): Color3
	return color:Lerp(WHITE, 0.8)
end

local function emitter(host: Instance, texture: string, color: Color3, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(color)
	e.LightEmission = if texture == TEX.energy then 1 else glowOf(color) -- a textura de fogo é escura: soma luz
	e.LightInfluence = 0
	e.Rate = 0
	e.Rotation = NumberRange.new(0, 360)
	e.SpreadAngle = Vector2.new(180, 180)
	for k, v in pairs(props) do
		(e :: any)[k] = v
	end
	e.Parent = host
	return e
end

local function at(host: BasePart, offset: Vector3?): Attachment
	local a = Instance.new("Attachment")
	a.Position = offset or Vector3.zero
	a.Parent = host
	return a
end

local function light(host: BasePart, color: Color3, range: number, time: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = math.min(range, 60)
	l.Brightness = 6
	l.Parent = host
	tween(l, time, { Brightness = 0 })
end

local function beam(host: Instance, a: Attachment, b: Attachment, color: ColorSequence, w0: number, w1: number, alpha: NumberSequence, texture: string?): Beam
	local e = Instance.new("Beam")
	e.Attachment0 = a
	e.Attachment1 = b
	e.Color = color
	e.Width0 = w0
	e.Width1 = w1
	e.Transparency = alpha
	e.FaceCamera = true
	e.LightEmission = if texture == TEX.energy then 1 else glowOf(color.Keypoints[1].Value)
	e.LightInfluence = 0
	e.Segments = 16
	if texture then
		e.Texture = texture
		e.TextureMode = Enum.TextureMode.Stretch
	end
	e.Parent = host
	return e
end

--------------------------------------------------------------------------------
-- BLOCOS DE EFEITO
--------------------------------------------------------------------------------
-- Clarão: núcleo branco, halo colorido e estrela de brilho
local function flash(pos: Vector3, color: Color3, size: number)
	local host = anchor(CFrame.new(pos), 0.8)
	local a = at(host)
	emitter(a, TEX.glow, color, { Lifetime = NumberRange.new(0.3), Speed = NumberRange.new(0), Size = seq(0, size * 1.2, 0.3, size * 2.4, 1, size * 2.8),
		Transparency = seq(0, 0.1, 0.4, 0.4, 1, 1), Brightness = 2 }):Emit(2)
	emitter(a, TEX.glow, WHITE, { Lifetime = NumberRange.new(0.16), Speed = NumberRange.new(0), Size = seq(0, size * 1.1, 1, 0), Transparency = seq(0, 0, 1, 0.4),
		Brightness = 3, ZOffset = 1 }):Emit(1)
	emitter(a, TEX.star, color:Lerp(WHITE, 0.6), { Lifetime = NumberRange.new(0.2), Speed = NumberRange.new(0), Size = seq(0, size * 0.8, 0.4, size * 3, 1, 0),
		Transparency = seq(0, 0, 1, 0.6), Brightness = 2, ZOffset = 1.5 }):Emit(1)
	light(host, color, size * 6, 0.4)
end

-- Riscos de luz voando para fora, esticados na direção do movimento
local function streaks(pos: Vector3, color: Color3, count: number, speed: number, size: number)
	local a = at(anchor(CFrame.new(pos), 1))
	emitter(a, TEX.glow, color:Lerp(WHITE, 0.2), { Lifetime = NumberRange.new(0.2, 0.5), Speed = NumberRange.new(speed * 0.4, speed), Drag = 4,
		Size = seq(0, size, 1, 0), Squash = seq(0, 2.5, 1, 2.5), Transparency = seq(0, 0, 0.7, 0.2, 1, 1), Rotation = NumberRange.new(0),
		Orientation = Enum.ParticleOrientation.VelocityParallel, Brightness = 3 }):Emit(count)
end

-- Brasas: pontinhos que caem e apagam
local function embers(pos: Vector3, color: Color3, count: number, speed: number, up: number)
	local a = at(anchor(CFrame.new(pos), 2.2))
	emitter(a, TEX.star, color, { Lifetime = NumberRange.new(0.7, 1.6), Speed = NumberRange.new(speed * 0.3, speed), Drag = 2.5, Acceleration = Vector3.new(0, up, 0),
		Size = seq(0, 0.7, 0.6, 0.45, 1, 0), RotSpeed = NumberRange.new(-180, 180), Transparency = seq(0, 0, 1, 0.4), Brightness = 3 }):Emit(count)
end

-- Labaredas/energia rodopiando
local function energy(pos: Vector3, color: Color3, count: number, speed: number, size: number, up: number)
	local a = at(anchor(CFrame.new(pos), 2))
	emitter(a, TEX.glow, color, { Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(speed * 0.3, speed * 0.9), Drag = 3, Acceleration = Vector3.new(0, up, 0),
		Size = seq(0, size * 0.5, 0.3, size * 0.9, 1, 0), Transparency = seq(0, 0.15, 0.6, 0.4, 1, 1) }):Emit(count)
	emitter(a, TEX.energy, color, { Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(speed * 0.4, speed), Drag = 3, Acceleration = Vector3.new(0, up, 0),
		Size = seq(0, size * 0.5, 0.35, size, 1, size * 1.3), RotSpeed = NumberRange.new(-160, 160), Transparency = seq(0, 0, 0.5, 0.15, 1, 1), Brightness = 5, ZOffset = 0.5 }):Emit(count)
end

-- Poeira que se espalha rente ao chão
local function dust(ground: Vector3, radius: number, color: Color3)
	local a = at(anchor(CFrame.new(ground + Vector3.new(0, 1, 0)), 2.6))
	emitter(a, TEX.smoke, color, { Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(radius * 0.8, radius * 2.2), Drag = 3.5, SpreadAngle = Vector2.new(0, 180),
		EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, 3, 0), Size = seq(0, radius * 0.15, 1, radius * 0.55),
		RotSpeed = NumberRange.new(-40, 40), Transparency = seq(0, 0.2, 0.4, 0.5, 1, 1), LightEmission = 0.1, LightInfluence = 0.6 }):Emit(math.floor(12 + radius))
end

-- Anel fino de energia: 4 arcos de Beam que crescem juntos. `plane` define a inclinação (padrão: deitado no chão)
local ARC = 0.5523 -- distância dos pontos de controle que faz 4 curvas virarem um círculo
local function ring(center: CFrame, color: Color3, from: number, to: number, time: number, width: number)
	local host = anchor(center, time + 0.1)
	local atts = {}
	for i = 0, 3 do
		local t = i * math.pi / 2
		local a = at(host)
		-- o eixo X do attachment aponta na tangente do círculo
		a.CFrame = CFrame.Angles(0, -t - math.pi / 2, 0) + Vector3.new(math.cos(t), 0, math.sin(t)) * from
		tween(a, time, { Position = Vector3.new(math.cos(t), 0, math.sin(t)) * to }, Enum.EasingStyle.Quart)
		table.insert(atts, a)
	end
	for i = 1, 4 do
		for order, layer in ipairs({ { width * 3.4, color, 0.72 }, { width * 1.9, ink(color), 0.2 }, { width * 1.3, color, 0 }, { width * 0.4, core(color), 0 } }) do
			local w = layer[1] :: number
			local b = beam(host, atts[i], atts[i % 4 + 1], ColorSequence.new(layer[2] :: Color3), w, w, NumberSequence.new(layer[3] :: number))
			b.ZOffset = order * 0.15
			b.CurveSize0 = from * ARC
			b.CurveSize1 = from * ARC
			tween(b, time, { CurveSize0 = to * ARC, CurveSize1 = to * ARC }, Enum.EasingStyle.Quart)
			tween(b, time, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end
end

local function groundRing(ground: Vector3, color: Color3, radius: number, time: number, width: number)
	ring(CFrame.new(ground + Vector3.new(0, 0.4, 0)), color, radius * 0.15, radius, time, width)
end

-- Corte: lua crescente que nasce fina, abre e some
local function slash(cf: CFrame, color: Color3, radius: number, width: number, time: number)
	local host = anchor(cf, time + 0.1)
	local HALF = math.rad(72)
	local function point(angle: number): Attachment
		local a = at(host)
		a.CFrame = CFrame.Angles(0, -angle - math.pi / 2, 0) + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		return a
	end
	local a, m, b = point(-HALF), point(0), point(HALF)
	local curve = radius * 4 / 3 * math.tan(HALF / 4)
	for order, layer in ipairs({ { width * 2.6, color, 0.72 }, { width * 1.75, ink(color), 0.15 }, { width * 1.25, color, 0 }, { width * 0.5, core(color), 0 } }) do
		local w, alpha = layer[1] :: number, NumberSequence.new(layer[3] :: number)
		local c = ColorSequence.new(layer[2] :: Color3)
		for i, s in ipairs({ beam(host, a, m, c, 0, 0, alpha), beam(host, m, b, c, 0, 0, alpha) }) do
			s.CurveSize0, s.CurveSize1, s.ZOffset = curve, curve, order * 0.1
			tween(s, time * 0.3, i == 1 and { Width1 = w } or { Width0 = w }) -- grosso no meio, fino nas pontas
			task.delay(time * 0.4, function()
				tween(s, time * 0.6, { Width0 = 0, Width1 = 0 })
			end)
		end
	end
	host.CFrame = cf * CFrame.Angles(0, 0.7, 0)
	tween(host, time, { CFrame = cf * CFrame.Angles(0, -0.5, 0) }, Enum.EasingStyle.Quart)
end

-- Raio elétrico: linha quebrada de Beams com halo e ramificações
local function bolt(from: Vector3, to: Vector3, color: Color3, width: number, life: number, branches: number)
	local host = anchor(CFrame.new(from), life + 0.1)
	local dist = (to - from).Magnitude
	local n = math.clamp(math.floor(dist / 4), 3, 9)
	local jitter = dist / n * 0.45
	local last = at(host)
	for i = 1, n do
		local p = from:Lerp(to, i / n)
		if i < n then
			p += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * jitter
			if branches > 0 and math.random() < 0.45 then
				branches -= 1
				bolt(p, p + (to - from).Unit * dist * 0.25 + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * dist * 0.5, color, width * 0.5, life * 0.8, 0)
			end
		end
		local nextAtt = at(host, p - from)
		for order, layer in ipairs({ { width * 5.5, color, 0.75 }, { width * 2.9, ink(color), 0.2 }, { width * 2, color, 0 }, { width * 0.75, core(color), 0 } }) do
			local w = layer[1] :: number
			local b = beam(host, last, nextAtt, ColorSequence.new(layer[2] :: Color3), w, w, NumberSequence.new(layer[3] :: number))
			b.Segments = 1
			b.ZOffset = order * 0.1
			tween(b, life, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		last = nextAtt
	end
end

-- Pedras arrancadas do chão, em círculo
local function rocks(ground: Vector3, radius: number, count: number, size: number)
	for i = 1, count do
		local a = (i + math.random() * 0.6) / count * math.pi * 2
		local s = size * (0.6 + math.random() * 0.9)
		local spot = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * (0.85 + math.random() * 0.3)
		local lean = CFrame.new(spot) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -0.5 - math.random() * 0.5) * CFrame.Angles(math.random(), math.random() * 3, 0)
		local rock = solid(Enum.PartType.Block, Enum.Material.Slate, Color3.fromRGB(95, 85, 80), Vector3.new(s, s * 1.5, s * 0.9), lean - Vector3.new(0, s * 1.5, 0), 1.9)
		tween(rock, 0.18, { CFrame = lean }, Enum.EasingStyle.Back)
		task.delay(1.2, function()
			tween(rock, 0.5, { CFrame = lean - Vector3.new(0, s * 2, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end

-- Rachaduras brilhantes no chão
local function cracks(ground: Vector3, radius: number, color: Color3, count: number, life: number)
	for i = 1, count do
		local a = (i + math.random() * 0.5) / count * math.pi * 2
		local p = ground + Vector3.new(0, 0.25, 0)
		for step = 1, 3 do
			a += (math.random() - 0.5) * 0.9
			local len = radius / 3 * (0.8 + math.random() * 0.4)
			local q = p + Vector3.new(math.cos(a), 0, math.sin(a)) * len
			local w = 0.7 - step * 0.17
			local c = solid(Enum.PartType.Block, Enum.Material.Neon, color, Vector3.new(w, 0.12, len), CFrame.lookAt((p + q) / 2, q), life + 0.1)
			tween(c, life, { Size = Vector3.new(0, 0.12, len) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			p = q
		end
	end
end

-- Coluna de energia subindo do chão
local function pillar(ground: Vector3, color: Color3, second: Color3, width: number, height: number)
	local host = anchor(CFrame.new(ground), 1.6)
	local a, b = at(host), at(host, Vector3.new(0, height, 0))
	for order, layer in ipairs({ { width * 3, color, 0 }, { width * 1.6, second, 0 }, { width * 0.6, WHITE, 0 } }) do
		local w = layer[1] :: number
		local s = beam(host, a, b, ColorSequence.new(layer[2] :: Color3), 0, 0, seq(0, layer[3] :: number, 0.6, layer[3] :: number, 1, 1), TEX.glow)
		s.ZOffset = order * 0.2
		tween(s, 0.2, { Width0 = w, Width1 = w }, Enum.EasingStyle.Back)
		task.delay(0.7, function()
			tween(s, 0.6, { Width0 = 0, Width1 = 0 })
		end)
	end
	emitter(a, TEX.energy, color, { Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(height * 0.5, height), SpreadAngle = Vector2.new(8, 8), EmissionDirection = Enum.NormalId.Top,
		Size = seq(0, width * 0.8, 1, width * 1.6), RotSpeed = NumberRange.new(-120, 120), Transparency = seq(0, 0.1, 0.5, 0.4, 1, 1), Brightness = 5 }):Emit(26)
	light(host, color, 50, 1.3)
end

--------------------------------------------------------------------------------
-- FORMAS DE ANIME (feitas de Beams que afinam: pontas, chamas, cortes e lâminas)
--------------------------------------------------------------------------------
-- CFrame em `p` com o eixo X apontando para `v` (é por ele que o Beam faz a curva)
local function xAlong(p: Vector3, v: Vector3): CFrame
	local up = math.abs(v.Unit.Y) > 0.95 and Vector3.zAxis or Vector3.yAxis
	return CFrame.lookAt(p, p + v, up) * CFrame.Angles(0, math.rad(90), 0)
end

-- Explosão de pontas: triângulos de luz que saltam do centro. `low` = altura mínima da direção (-1 = todos os lados)
local function burst(pos: Vector3, color: Color3, count: number, length: number, width: number, time: number, low: number)
	local host = anchor(CFrame.new(pos), time + 0.1)
	local center = at(host)
	for i = 1, count do
		local a = (i + math.random() * 0.8) / count * math.pi * 2
		local y = low + (1 - low) * math.random()
		local flat = math.sqrt(math.max(0, 1 - y * y))
		local dir = Vector3.new(math.cos(a) * flat, y, math.sin(a) * flat)
		local len = length * (0.55 + math.random() * 0.65)
		local tip = at(host, dir * len * 0.1)
		tween(tip, time * 0.35, { Position = dir * len }, Enum.EasingStyle.Quart)
		for order, layer in ipairs({ { 1.45, ink(color), 0.2 }, { 1, color, 0 }, { 0.42, core(color), 0 } }) do
			local w = width * (layer[1] :: number)
			local b = beam(host, center, tip, ColorSequence.new(layer[2] :: Color3), w, 0, NumberSequence.new(layer[3] :: number))
			b.Segments = 1
			b.ZOffset = order * 0.1
			task.delay(time * 0.25, function()
				tween(b, time * 0.7, { Width0 = 0 })
			end)
		end
	end
end

-- Língua de fogo: nasce no chão, sobe curvada, balança e se solta. `lean` = para onde a ponta tomba
local function tongue(base: Vector3, height: number, lean: Vector3, color: Color3, hot: Color3, width: number, life: number)
	local host = anchor(CFrame.new(base - Vector3.new(0, 0.9, 0)), life + 0.1) -- a base fica enterrada, para não aparecer reta
	local root = at(host)
	root.CFrame = xAlong(Vector3.zero, Vector3.yAxis)
	for order, layer in ipairs({ { 1.15, ink(color), 0.15, 1.08 }, { 0.92, color, 0, 0.98 }, { 0.5, color:Lerp(hot, 0.65), 0, 0.68 }, { 0.22, core(hot), 0, 0.4 } }) do
		local h = height * (layer[4] :: number)
		local w = width * (layer[1] :: number)
		local tip = at(host)
		local peak = Vector3.new(0, h, 0) + lean * (layer[4] :: number)
		tip.CFrame = xAlong(Vector3.new(0, h * 0.1, 0), lean + Vector3.new(0, height * 0.15, 0))
		local b = beam(host, root, tip, ColorSequence.new(layer[2] :: Color3), w, 0, NumberSequence.new(layer[3] :: number))
		b.ZOffset = order * 0.1
		b.CurveSize0, b.CurveSize1, b.Segments = h * 0.1, lean.Magnitude * 0.2, 10
		tween(tip, life * 0.35, { Position = peak }, Enum.EasingStyle.Quart)
		tween(b, life * 0.35, { CurveSize0 = h * 0.55, CurveSize1 = lean.Magnitude * 0.5 }, Enum.EasingStyle.Quart)
		task.delay(life * 0.45, function()
			tween(tip, life * 0.55, { Position = peak * 1.25 - lean * 0.5 })
			tween(b, life * 0.55, { Width0 = 0, CurveSize1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end

-- Roda de chamas inclinadas, como um redemoinho
local function fireRing(ground: Vector3, radius: number, count: number, height: number, color: Color3, hot: Color3, life: number)
	for i = 1, count do
		local a = (i + math.random() * 0.5) / count * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local swirl = Vector3.new(-out.Z, 0, out.X)
		local h = height * (0.65 + math.random() * 0.6)
		tongue(ground + out * radius, h, (swirl * 0.55 + out * 0.15) * h, color, hot, h * 0.36, life * (0.8 + math.random() * 0.4))
	end
end

-- Risco de corte: uma linha reta que abre no meio e fecha
local function cutLine(center: Vector3, dir: Vector3, length: number, width: number, color: Color3, time: number)
	local host = anchor(CFrame.new(center), time + 0.1)
	local mid = at(host)
	for side = -1, 1, 2 do
		local tip = at(host, dir * side * length * 0.1)
		tween(tip, time * 0.25, { Position = dir * side * length / 2 }, Enum.EasingStyle.Quart)
		for order, layer in ipairs({ { 2.6, ink(color), 0.2 }, { 1.7, color, 0 }, { 0.65, core(color), 0 } }) do
			local b = beam(host, mid, tip, ColorSequence.new(layer[2] :: Color3), width * (layer[1] :: number), 0, NumberSequence.new(layer[3] :: number))
			b.Segments = 1
			b.ZOffset = order * 0.1
			tween(b, time, { Width0 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end
end

-- Lâmina de energia que voa: lua crescente em pé, de frente para `dir`
local function blade(from: Vector3, dir: Vector3, distance: number, radius: number, width: number, color: Color3, time: number, roll: number)
	local cf = xAlong(from, dir) * CFrame.Angles(math.rad(90) + roll, 0, 0) * CFrame.new(-radius * 0.6, 0, 0)
	local host = anchor(cf, time + 0.35)
	local HALF = math.rad(78)
	local function point(angle: number): Attachment
		local a = at(host)
		a.CFrame = CFrame.Angles(0, -angle - math.pi / 2, 0) + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		return a
	end
	local a, m, b = point(-HALF), point(0), point(HALF)
	local curve = radius * 4 / 3 * math.tan(HALF / 4)
	for order, layer in ipairs({ { 2.6, color, 0.72 }, { 1.55, ink(color), 0.15 }, { 1.1, color, 0 }, { 0.42, core(color), 0 } }) do
		local w = width * (layer[1] :: number)
		local alpha, c = NumberSequence.new(layer[3] :: number), ColorSequence.new(layer[2] :: Color3)
		for i, s in ipairs({ beam(host, a, m, c, 0, 0, alpha), beam(host, m, b, c, 0, 0, alpha) }) do
			s.CurveSize0, s.CurveSize1, s.ZOffset = curve, curve, order * 0.1
			tween(s, 0.12, i == 1 and { Width1 = w } or { Width0 = w })
			task.delay(time, function()
				tween(s, 0.3, { Width0 = 0, Width1 = 0 })
			end)
		end
	end
	tween(host, time, { CFrame = cf + dir * distance }, Enum.EasingStyle.Linear)
end

-- Bolha de choque
local function dome(pos: Vector3, color: Color3, radius: number, time: number)
	local p = solid(Enum.PartType.Ball, Enum.Material.ForceField, color, Vector3.one * radius * 0.3, CFrame.new(pos), time + 0.1)
	tween(p, time, { Size = Vector3.one * radius * 2, Transparency = 1 }, Enum.EasingStyle.Quart)
end

-- Marca queimada que fica no chão um instante depois do golpe
local function scorch(ground: Vector3, radius: number, life: number)
	local p = solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, Color3.fromRGB(24, 18, 26), Vector3.new(0.12, radius, radius),
		CFrame.new(ground + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)), life)
	p.Transparency = 0.35
	tween(p, 0.2, { Size = Vector3.new(0.12, radius * 2, radius * 2) }, Enum.EasingStyle.Quart)
	task.delay(life * 0.5, function()
		tween(p, life * 0.5, { Transparency = 1 })
	end)
end

-- Anel parado, preso em `host` (gira e anda junto com ele)
local function halo(host: BasePart, tilt: CFrame, color: Color3, radius: number, width: number)
	local atts = {}
	for i = 0, 3 do
		local t = i * math.pi / 2
		local a = at(host)
		a.CFrame = tilt * (CFrame.Angles(0, -t - math.pi / 2, 0) + Vector3.new(math.cos(t), 0, math.sin(t)) * radius)
		table.insert(atts, a)
	end
	for i = 1, 4 do
		for order, layer in ipairs({ { width * 2.4, ink(color), 0.25 }, { width * 1.5, color, 0 }, { width * 0.5, core(color), 0 } }) do
			local w = layer[1] :: number
			local b = beam(host, atts[i], atts[i % 4 + 1], ColorSequence.new(layer[2] :: Color3), w, w, NumberSequence.new(layer[3] :: number))
			b.CurveSize0, b.CurveSize1, b.ZOffset = radius * ARC, radius * ARC, order * 0.1
		end
	end
end

-- Nuvens de explosão: fumaça colorida em três camadas (contorno escuro, cor do poder e miolo quente)
local function puffs(center: Vector3, spread: number, size: number, hot: Color3, color: Color3, count: number, life: number)
	local a = at(anchor(CFrame.new(center + Vector3.new(0, size * 0.35, 0)), life + 0.5))
	for order, layer in ipairs({ { 1.25, ink(color), 0.15, 1.15 }, { 1, color, 0, 1 }, { 0.55, hot, 0, 0.75 } }) do
		local s, reach = size * 1.7 * (layer[1] :: number), spread * (layer[4] :: number)
		emitter(a, TEX.smoke, layer[2] :: Color3, { Lifetime = NumberRange.new(life * 0.7, life * 1.1), Speed = NumberRange.new(reach * 1.5, reach * 5), Drag = 5, SpreadAngle = Vector2.new(75, 180),
			EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, size * 1.4, 0), Size = seq(0, s * 0.35, 0.25, s, 1, s * 0.25), RotSpeed = NumberRange.new(-70, 70),
			Transparency = seq(0, layer[3] :: number, 0.55, (layer[3] :: number) + 0.05, 1, 1), Brightness = if order == 1 then 1 else 1.8, LightEmission = if order == 1 then 0 else 0.3,
			ZOffset = order * 0.4 }):Emit(count)
	end
end

-- Círculo mágico no chão: dois aros e uma estrela de seis pontas girando
local function sigil(ground: Vector3, color: Color3, second: Color3, radius: number, life: number)
	local base = CFrame.new(ground + Vector3.new(0, 0.35, 0))
	local host = anchor(base, life + 0.1)
	halo(host, CFrame.new(), color, radius, 0.3)
	halo(host, CFrame.new(), second, radius * 0.78, 0.18)
	for k = 0, 1 do
		local points = {}
		for i = 0, 2 do
			local a = i / 3 * math.pi * 2 + k * math.pi / 3
			points[i + 1] = at(host, Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 0.96)
		end
		for i = 1, 3 do
			local b = beam(host, points[i], points[i % 3 + 1], ColorSequence.new(if k == 0 then color else second), 0.42, 0.42, NumberSequence.new(0))
			b.Segments = 1
		end
	end
	tween(host, life, { CFrame = base * CFrame.Angles(0, 1.8, 0) }, Enum.EasingStyle.Quad)
	task.delay(life * 0.65, function()
		for _, b in ipairs(host:GetChildren()) do
			if b:IsA("Beam") then
				tween(b, life * 0.33, { Width0 = 0, Width1 = 0 })
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- SKILLS (E)
--------------------------------------------------------------------------------
type Power = GameConfig.Power
local GROUND = Vector3.new(0, -2.9, 0) -- do centro do personagem até os pés
local DUST = Color3.fromRGB(190, 180, 170)

local function around(center: Vector3, radius: number): Vector3
	local a, r = math.random() * math.pi * 2, radius * math.sqrt(math.random())
	return center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local function randomDir(): Vector3
	local a, y = math.random() * math.pi * 2, math.random() * 2 - 1
	local f = math.sqrt(1 - y * y)
	return Vector3.new(math.cos(a) * f, y, math.sin(a) * f)
end

local SKILL: { [string]: (Vector3, Vector3, Power) -> () } = {}

-- Explosão de Ki: coroa de pontas, bolha de choque e colunas de energia em volta
SKILL.AuraIniciante = function(pos, ground, power)
	local R, c = power.SkillRadius, power.SecondaryColor
	flash(pos, c, 3)
	puffs(ground, R * 0.75, R * 0.3, core(c), c, 9, 0.6)
	dome(pos, c, R, 0.55)
	burst(ground + Vector3.new(0, 1, 0), c, 16, R * 1.15, 1.8, 0.6, 0.05)
	streaks(pos, c, 40, R * 7, 0.8)
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		task.delay(0.06 + i * 0.012, function()
			tongue(ground + out * R * 0.72, 7, out * 2, c, c:Lerp(WHITE, 0.5), 1.8, 0.65)
		end)
	end
	rocks(ground, R * 0.5, 8, 1.1)
end

-- Labareda Azul: duas rodas de chamas que se abrem e uma fogueira no meio
SKILL.ChamaAzul = function(pos, ground, power)
	local R, c, hot = power.SkillRadius, power.AuraColor, power.SecondaryColor
	flash(pos, c, 5)
	fireRing(ground, R * 0.3, 7, 13, c, hot, 0.95)
	task.delay(0.08, function()
		fireRing(ground, R * 0.62, 11, 9.5, c, hot, 0.85)
	end)
	task.delay(0.16, function()
		fireRing(ground, R * 0.95, 15, 6.5, c, hot, 0.75)
	end)
	energy(pos, c, 18, R * 2, 5, 18)
	embers(pos, hot, 60, 45, 12)
	puffs(ground, R * 0.8, R * 0.26, hot, c, 10, 0.7)
	scorch(ground, R * 0.9, 2.2)
end

-- Trovão Violeta: um raio enorme no centro, outros em volta e eletricidade correndo pelo chão
SKILL.RelampagoRoxo = function(pos, ground, power)
	local R, c, gold = power.SkillRadius, power.AuraColor, power.SecondaryColor
	bolt(ground + Vector3.new(4, 46, 3), ground, c, 1.3, 0.5, 4)
	flash(ground + Vector3.new(0, 1.5, 0), c, 7)
	burst(ground + Vector3.new(0, 0.6, 0), gold, 12, R * 0.8, 1.2, 0.45, 0.02)
	for i = 1, 7 do
		task.delay(0.05 + i * 0.045, function()
			local a = i / 7 * math.pi * 2
			local hit = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * R * (0.6 + math.random() * 0.35)
			bolt(hit + Vector3.new(math.random(-8, 8), 34, math.random(-8, 8)), hit, i % 3 == 0 and gold or c, 0.5, 0.4, 1)
			burst(hit, c, 6, 5, 0.6, 0.35, 0.1)
			bolt(ground + Vector3.new(0, 0.7, 0), hit + Vector3.new(0, 0.7, 0), gold, 0.18, 0.35, 1)
		end)
	end
	cracks(ground, R * 0.8, c, 8, 1)
	puffs(ground, R * 0.45, R * 0.24, core(c), c, 8, 0.6)
	scorch(ground, R * 0.55, 2)
end

-- Golpe Instintivo: chuva de cortes retos e, no fim, uma lâmina completa em volta
SKILL.InstintoSuperior = function(pos, ground, power)
	local R, c, second = power.SkillRadius, power.AuraColor, power.SecondaryColor
	for i = 1, 16 do
		task.delay((i - 1) * 0.022, function()
			local center = pos + randomDir() * R * 0.35
			cutLine(Vector3.new(center.X, math.max(center.Y, ground.Y + 1), center.Z), (randomDir() * Vector3.new(1, 0.55, 1)).Unit, R * (1 + math.random() * 0.8), 0.5, i % 3 == 0 and second or c, 0.4)
		end)
	end
	task.delay(0.36, function()
		for i = 0, 2 do
			slash(CFrame.new(pos) * CFrame.Angles(0.12, i * math.pi * 2 / 3, 0.1), i == 1 and second or c, R * 0.85, 2.2, 0.5)
		end
		dome(pos, second, R, 0.45)
		flash(pos, second, 4)
		streaks(pos, c, 45, R * 7, 0.7)
	end)
end

-- Aniquilação: o chão se quebra, sobem chamas e a explosão abre em pontas vermelhas
SKILL.EnergiaDestruidora = function(pos, ground, power)
	local R, c, hot = power.SkillRadius, power.AuraColor, power.SecondaryColor
	flash(pos, c, 8)
	dome(pos, c, R * 1.05, 0.6)
	burst(ground + Vector3.new(0, 1, 0), c, 20, R * 1.2, 3, 0.75, 0.05)
	burst(ground + Vector3.new(0, 1, 0), hot, 10, R * 0.75, 1.8, 0.6, 0.3)
	fireRing(ground, R * 0.4, 9, 13, c, hot, 0.9)
	cracks(ground, R, hot, 10, 1.4)
	rocks(ground, R * 0.5, 10, 1.8)
	rocks(ground, R * 0.88, 16, 2.4)
	embers(pos, hot, 60, 60, 6)
	puffs(ground, R * 0.8, R * 0.36, hot, c, 14, 0.85)
	scorch(ground, R, 2.4)
end

-- buraco negro com disco de luz: suga tudo para o centro e some
local function collapse(pos: Vector3, power: Power, size: number, hold: number)
	local core = solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, BLACK, Vector3.one * 0.5, CFrame.new(pos), hold + 0.35)
	tween(core, hold * 0.6, { Size = Vector3.one * size }, Enum.EasingStyle.Back)
	local back = at(core)
	emitter(back, TEX.glow, power.AuraColor, { Lifetime = NumberRange.new(hold + 0.1), Speed = NumberRange.new(0), Size = seq(0, size, 1, size * 3), Transparency = seq(0, 0.3, 0.9, 0.2, 1, 1),
		Brightness = 2, ZOffset = -size }):Emit(2)
	local disk = anchor(CFrame.new(pos) * CFrame.Angles(0.3, 0, 0.2), hold + 0.15)
	halo(disk, CFrame.new(), power.AuraColor, size * 0.85, size * 0.07)
	halo(disk, CFrame.new(), power.SecondaryColor, size * 1.15, size * 0.06)
	halo(disk, CFrame.Angles(math.rad(80), 0, 0.3), WHITE, size * 0.56, size * 0.03)
	for i = 1, 3 do
		ring(CFrame.new(pos) * CFrame.Angles(0.3 * i, i * 1.1, 0.2), i % 2 == 0 and power.SecondaryColor or power.AuraColor, size * (2.2 + i * 0.5), size * 0.7, hold, 0.35)
	end
	for _ = 1, 18 do -- riscos sugados
		local from = pos + randomDir() * size * (2 + math.random() * 1.5)
		local mote = solid(Enum.PartType.Block, Enum.Material.Neon, math.random() < 0.5 and power.SecondaryColor or power.AuraColor, Vector3.new(0.25, 0.25, size * 0.35), CFrame.lookAt(from, pos), hold)
		tween(mote, hold * (0.6 + math.random() * 0.4), { CFrame = CFrame.lookAt(from:Lerp(pos, 0.95), pos), Size = Vector3.new(0.05, 0.05, size * 0.7) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.delay(hold, function()
		tween(core, 0.12, { Size = Vector3.one * 0.1 })
	end)
end

-- Colapso Estelar: buraco negro que vira supernova
SKILL.VazioCeleste = function(pos, ground, power)
	local R, c, second = power.SkillRadius, power.AuraColor, power.SecondaryColor
	local center = pos + Vector3.new(0, 7, 0)
	collapse(center, power, 7, 0.55)
	task.delay(0.57, function()
		flash(center, c, 9)
		dome(center, second, R, 0.7)
		burst(center, c, 18, R * 1.1, 2.4, 0.8, -0.9)
		burst(center, second, 14, R * 0.8, 1.6, 0.65, -0.9)
		energy(center, second, 22, R * 3, 7, 0)
		streaks(center, c, 60, R * 7, 1)
		embers(center, second, 60, 70, -4)
		ring(CFrame.new(center) * CFrame.Angles(0.25, 0, 0.15), c, 3, R * 1.05, 0.8, 0.8)
		ring(CFrame.new(center) * CFrame.Angles(-0.5, 0, 0.6), second, 3, R * 0.8, 0.7, 0.5)
		puffs(center - Vector3.new(0, 3, 0), R * 0.6, R * 0.26, c, second, 14, 0.8)
		scorch(ground, R * 0.6, 2)
	end)
end

--------------------------------------------------------------------------------
-- GOLPES FINAIS (R): cada poder tem uma forma
--------------------------------------------------------------------------------
type Shot = { start: Vector3, tip: Vector3, ground: Vector3, dir: Vector3, side: Vector3, face: CFrame, L: number, W: number, c: Color3, second: Color3, power: Power }
local ULTIMATE: { [string]: (Shot) -> () } = {}

-- Raio que dispara do ponto até a ponta em camadas { largura, cor, transparência, textura? }
local function ray(s: Shot, layers: { any }, hold: number)
	local host = anchor(s.face, hold + 0.6)
	local a, b = at(host), at(host, Vector3.new(0, 0, -2))
	tween(b, 0.12, { Position = Vector3.new(0, 0, -s.L) })
	for order, layer in ipairs(layers) do
		local w, alpha = layer[1] * s.W, layer[3]
		local e = beam(host, a, b, ColorSequence.new(layer[2]), 0, 0, seq(0, alpha, 0.9, alpha, 1, math.min(1, alpha + 0.5)), layer[4])
		e.ZOffset = order * 0.1
		if layer[4] then
			e.Brightness, e.TextureMode, e.TextureLength, e.TextureSpeed = 4, Enum.TextureMode.Wrap, s.W * 1.4, 6
		end
		tween(e, 0.12, { Width0 = w * 0.12, Width1 = w }, Enum.EasingStyle.Back) -- abre em cone
		task.delay(hold, function()
			tween(e, 0.35, { Width0 = 0, Width1 = 0 })
		end)
	end
end

-- fitas em espiral ao longo do caminho
local function helix(s: Shot, radius: number, width: number, time: number)
	local host = anchor(s.face, time + 0.1)
	local quarter = s.W * 0.9
	for h = 0, 1 do
		local last: Attachment? = nil
		for i = 0, math.floor(s.L / quarter) do
			local t = i * math.pi / 2 + h * math.pi
			local r = radius * math.min(1, 0.35 + i * 0.12)
			local tangent = Vector3.new(-math.sin(t) * r * math.pi / 2, math.cos(t) * r * math.pi / 2, -quarter)
			local att = at(host)
			att.CFrame = xAlong(Vector3.new(math.cos(t) * r, math.sin(t) * r, -i * quarter), tangent)
			if last then
				for order, layer in ipairs({ { 1.8, ink(h == 0 and s.second or s.c), 0.25 }, { 1.1, h == 0 and s.second or s.c, 0 } }) do
					local w = width * (layer[1] :: number)
					local e = beam(host, last, att, ColorSequence.new(layer[2] :: Color3), w, w, NumberSequence.new(layer[3] :: number))
					e.CurveSize0, e.CurveSize1, e.Segments, e.ZOffset = tangent.Magnitude / 3, tangent.Magnitude / 3, 8, order * 0.1
					tween(e, time, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
			end
			last = att
		end
	end
end

-- percorre o caminho: chama fn(distância, i) a cada `gap` studs, levando `time` segundos
local function along(s: Shot, gap: number, time: number, fn: (distance: number, index: number) -> ())
	local n = math.floor(s.L / gap)
	for i = 1, n do
		task.delay(time * i / n, function()
			fn(i * gap, i)
		end)
	end
end

local function crossRing(s: Shot, distance: number, color: Color3, from: number, to: number, time: number, width: number)
	ring(s.face * CFrame.new(0, 0, -distance) * CFrame.Angles(math.rad(90), 0, 0), color, from, to, time, width)
end

-- Onda Espiritual: raio de ki em cone, com fitas em espiral e explosão em pontas
ULTIMATE.AuraIniciante = function(s)
	ray(s, { { 2.1, s.second, 0.75 }, { 1.6, ink(s.second), 0.15 }, { 1.4, s.second, 0 }, { 0.95, s.second:Lerp(WHITE, 0.45), 0 }, { 0.5, core(s.second), 0 }, { 1.5, s.second, 0, TEX.energy } }, 0.5)
	helix(s, s.W * 0.95, 0.45, 0.7)
	burst(s.start, s.second, 10, s.W * 1.3, 1.1, 0.5, -0.9)
	along(s, 13, 0.14, function(d)
		crossRing(s, d, s.second, s.W * 0.4, s.W * 1.5, 0.45, 0.3)
		dust(s.ground + s.dir * d, s.W * 0.7, DUST)
	end)
	task.delay(0.12, function()
		flash(s.tip, s.second, s.W * 0.9)
		dome(s.tip, s.second, s.W * 2, 0.5)
		burst(s.tip, s.second, 18, s.W * 2.6, 1.8, 0.7, -0.4)
		streaks(s.tip, s.second, 50, s.W * 14, 1)
		puffs(s.tip, s.W * 1.4, s.W * 0.75, core(s.second), s.second, 12, 0.7)
	end)
end

-- Inferno Cerúleo: uma serpente de chamas corre pelo chão e termina num tornado de fogo
ULTIMATE.ChamaAzul = function(s)
	burst(s.start, s.c, 10, s.W * 1.2, 1.2, 0.45, -0.6)
	along(s, 2.6, 0.32, function(d, i)
		local wave = math.sin(d * 0.22)
		local spot = s.ground + s.dir * d + s.side * wave * s.W * 0.4
		local h = 9 + math.abs(math.cos(i * 1.7)) * 7
		tongue(spot, h, (s.dir * 0.5 + s.side * wave * 0.35) * h, s.c, s.second, h * 0.4, 0.8)
		if i % 4 == 0 then
			energy(spot + Vector3.new(0, 3, 0), s.c, 5, 14, 5, 14)
			scorch(spot, s.W * 0.55, 1.8)
		end
	end)
	task.delay(0.3, function()
		local base = s.ground + s.dir * s.L
		flash(s.tip, s.c, s.W)
		-- tornado: duas fitas de fogo que sobem abrindo, chamas altas no pé e anéis de vento
		local up = table.clone(s)
		up.face, up.L, up.W = xAlong(base, Vector3.yAxis) * CFrame.Angles(0, math.rad(-90), 0), 34, 4.5
		helix(up, s.W * 1.25, 2.6, 1.1)
		up.c, up.second = s.second, s.c
		up.face *= CFrame.Angles(0, 0, math.rad(90))
		helix(up, s.W * 0.8, 1.6, 0.95)
		fireRing(base, s.W * 0.45, 7, 24, s.c, s.second, 1.1)
		fireRing(base, s.W * 1.15, 10, 11, s.c, s.second, 0.95)
		for level = 1, 3 do
			task.delay(level * 0.08, function()
				ring(CFrame.new(base + Vector3.new(0, level * 8, 0)) * CFrame.Angles(0.15, 0, 0.1), s.second, 1, s.W * (0.9 + level * 0.35), 0.7, 0.3)
			end)
		end
		embers(s.tip, s.second, 70, 60, 16)
		groundRing(base, s.c, s.W * 2.2, 0.6, 0.8)
		puffs(base, s.W * 1.7, s.W * 0.6, s.second, s.c, 12, 0.8)
		scorch(base, s.W * 1.5, 2.2)
	end)
end

-- Lança do Trovão: uma lança de energia atravessa o caminho e chama um raio gigante do céu
ULTIMATE.RelampagoRoxo = function(s)
	local FLY = 0.3
	local host = anchor(s.face, FLY + 0.9)
	local point, guard, tail = at(host, Vector3.new(0, 0, -s.W * 2)), at(host), at(host, Vector3.new(0, 0, s.W * 4))
	for order, layer in ipairs({ { 0.92, ink(s.c), 0.15 }, { 0.66, s.c, 0 }, { 0.28, core(s.c), 0 } }) do
		local w = s.W * 1.25 * (layer[1] :: number)
		local color, alpha = ColorSequence.new(layer[2] :: Color3), NumberSequence.new(layer[3] :: number)
		for _, b in ipairs({ beam(host, guard, point, color, w, 0, alpha), beam(host, guard, tail, color, w * 0.55, 0, alpha) }) do -- ponta e cabo
			b.Segments, b.ZOffset = 1, order * 0.1
			task.delay(FLY + 0.2, function()
				tween(b, 0.35, { Width0 = 0 })
			end)
		end
	end
	halo(host, CFrame.Angles(math.rad(90), 0, 0), s.second, s.W * 0.9, 0.4)
	tween(host, FLY, { CFrame = s.face * CFrame.new(0, 0, -s.L) }, Enum.EasingStyle.Linear)
	along(s, 8, FLY, function(d, i)
		local spot = s.ground + s.dir * d
		crossRing(s, d, i % 2 == 0 and s.second or s.c, s.W * 0.3, s.W * 1.1, 0.4, 0.25)
		local foot = spot + s.side * (i % 2 == 0 and 1 or -1) * s.W * (0.6 + math.random() * 0.5)
		bolt(s.start + s.dir * d, foot, s.second, 0.25, 0.35, 1)
		burst(foot, s.c, 5, 4, 0.5, 0.35, 0.1)
	end)
	task.delay(FLY, function()
		local base = s.ground + s.dir * s.L
		bolt(base + Vector3.new(6, 60, 4), base, s.c, 2.2, 0.6, 5)
		for i = 1, 4 do
			task.delay(i * 0.05, function()
				local hit = around(base, s.W * 1.7)
				bolt(hit + Vector3.new(math.random(-9, 9), 44, math.random(-9, 9)), hit, s.second, 0.6, 0.4, 2)
			end)
		end
		flash(base + Vector3.new(0, 3, 0), s.c, s.W * 1.3)
		dome(base, s.c, s.W * 2.2, 0.5)
		burst(base + Vector3.new(0, 1, 0), s.second, 16, s.W * 2.4, 1.6, 0.6, 0.02)
		cracks(base, s.W * 1.9, s.c, 10, 1.4)
		groundRing(base, s.c, s.W * 2.6, 0.6, 0.9)
		puffs(base, s.W * 1.5, s.W * 0.7, core(s.c), s.c, 12, 0.75)
		scorch(base, s.W * 1.5, 2.2)
	end)
end

-- Corte Prateado: uma lâmina gigante cruza o mapa; um instante depois, o caminho inteiro se abre em cortes
ULTIMATE.InstintoSuperior = function(s)
	local FLY = 0.38
	local from = s.start + Vector3.new(0, 1.5, 0)
	blade(from, s.dir, s.L, s.W * 1.45, 4, s.second, FLY, 0)
	blade(from - s.dir * 3, s.dir, s.L, s.W * 1.1, 2, s.c, FLY, 0.5)
	blade(from - s.dir * 3, s.dir, s.L, s.W * 1.1, 2, s.c, FLY, -0.5)
	-- corte limpo no chão
	local line = solid(Enum.PartType.Block, Enum.Material.Neon, s.second, Vector3.new(0.9, 0.14, 1), CFrame.lookAt(s.ground, s.ground + s.dir) + Vector3.new(0, 0.2, 0), 1.7)
	tween(line, FLY, { Size = Vector3.new(0.9, 0.14, s.L), CFrame = line.CFrame + s.dir * s.L / 2 }, Enum.EasingStyle.Linear)
	task.delay(0.9, function()
		tween(line, 0.7, { Size = Vector3.new(0, 0.14, s.L) })
	end)
	along(s, 9, FLY, function(d)
		streaks(s.start + s.dir * d, s.c, 7, 45, 0.6)
		dust(s.ground + s.dir * d, s.W * 0.5, DUST)
	end)
	task.delay(FLY + 0.12, function()
		along(s, 4.5, 0.2, function(d, i)
			cutLine(s.start + s.dir * d + Vector3.new(0, math.random() * 4 - 1, 0), (s.side * (i % 2 == 0 and 1 or -1) + Vector3.new(0, 0.5 + math.random(), 0) + s.dir * (math.random() - 0.5)).Unit, s.W * 3, 0.9, i % 3 == 0 and s.second or s.c, 0.45)
		end)
		task.delay(0.2, function()
			flash(s.tip, s.second, s.W * 0.8)
			dome(s.tip, s.second, s.W * 1.8, 0.45)
			for i = 0, 2 do
				slash(CFrame.new(s.tip) * CFrame.Angles(i * 1.05, i * 2, 0.4), i == 1 and s.second or s.c, s.W * 1.5, 1.8, 0.5)
			end
		end)
	end)
end

-- Ruptura Carmesim: o chão explode em sequência até uma erupção no fim
ULTIMATE.EnergiaDestruidora = function(s)
	burst(s.start, s.c, 12, s.W * 1.1, 1.5, 0.5, -0.5)
	along(s, 9.5, 0.4, function(d, i)
		local spot = s.ground + s.dir * d
		local grow = 0.6 + 0.6 * d / s.L
		flash(spot + Vector3.new(0, 2, 0), s.c, 3.5 * grow)
		burst(spot + Vector3.new(0, 0.5, 0), i % 2 == 0 and s.second or s.c, 9, 16 * grow, 2.4 * grow, 0.6, 0.45)
		for side = -1, 1, 2 do
			local h = 11 * grow
			tongue(spot + s.side * side * s.W * 0.3, h, (s.side * side * 0.45 + s.dir * 0.25) * h, s.c, s.second, h * 0.38, 0.85)
		end
		rocks(spot, s.W * 0.5, 5, 1.8)
		cracks(spot, s.W * 0.7, s.second, 4, 1.3)
		scorch(spot, s.W * 0.6, 2.2)
	end)
	task.delay(0.42, function()
		local base = s.ground + s.dir * s.L
		flash(s.tip, s.c, s.W * 1.3)
		dome(base, s.c, s.W * 2.4, 0.65)
		pillar(base, s.c, s.second, s.W * 0.8, 55)
		burst(base + Vector3.new(0, 1, 0), s.c, 20, s.W * 2.8, 3.2, 0.85, 0.05)
		fireRing(base, s.W * 0.8, 10, 15, s.c, s.second, 1)
		embers(s.tip, s.second, 70, 75, 0)
		groundRing(base, s.second, s.W * 2.8, 0.7, 1.1)
		rocks(base, s.W * 1.5, 14, 2.6)
		cracks(base, s.W * 2, s.second, 10, 1.5)
		puffs(base, s.W * 2, s.W, s.second, s.c, 16, 0.95)
		scorch(base, s.W * 1.7, 2.4)
	end)
end

-- Horizonte de Eventos: raio de escuridão com borda de luz; na ponta, um buraco negro vira supernova
ULTIMATE.VazioCeleste = function(s)
	ray(s, { { 1.9, s.c, 0.75 }, { 1.45, ink(s.c), 0.15 }, { 1.28, s.c, 0 }, { 1.12, s.second, 0 }, { 0.98, BLACK, 0 }, { 0.6, s.second, 0.55, TEX.energy } }, 0.75)
	helix(s, s.W * 1.05, 0.4, 0.9)
	burst(s.start, s.second, 12, s.W * 1.1, 1.3, 0.5, -0.9)
	along(s, 13, 0.16, function(d, i)
		crossRing(s, d, i % 2 == 0 and s.second or s.c, s.W * 1.7, s.W * 0.7, 0.6, 0.35) -- os anéis fecham: tudo é sugado
		dust(s.ground + s.dir * d, s.W * 0.6, DUST)
	end)
	collapse(s.tip, s.power, s.W * 1.1, 0.75)
	task.delay(0.77, function()
		flash(s.tip, s.c, s.W * 1.1)
		dome(s.tip, s.second, s.W * 2.4, 0.7)
		burst(s.tip, s.c, 18, s.W * 2.6, 2.6, 0.8, -0.8)
		burst(s.tip, s.second, 14, s.W * 1.9, 1.8, 0.65, -0.8)
		ring(CFrame.new(s.tip) * CFrame.Angles(0.2, 0, 0.12), s.c, 2, s.W * 2.6, 0.8, 0.9)
		streaks(s.tip, s.second, 60, s.W * 14, 1.1)
		puffs(s.tip, s.W * 1.6, s.W * 0.8, s.c, s.second, 14, 0.85)
		scorch(s.ground + s.dir * s.L, s.W * 1.4, 2)
	end)
end

--------------------------------------------------------------------------------
-- API
--------------------------------------------------------------------------------
function Vfx.start(parent: Folder)
	folder = parent
end

-- cópia do poder com as cores realçadas
local function boosted(power: Power): Power
	local p = table.clone(power)
	p.AuraColor = vivid(power.AuraColor)
	p.SecondaryColor = vivid(power.SecondaryColor)
	local _, sat = power.AuraColor:ToHSV()
	if sat < 0.05 then -- poder branco: os efeitos usam a segunda cor, senão somem no céu claro
		p.AuraColor = p.SecondaryColor
	end
	return p
end

-- Golpe comum: corte + pontas + faíscas, na cor do poder
function Vfx.hit(pos: Vector3, color: Color3)
	if not visible(pos) then
		return
	end
	local cam = workspace.CurrentCamera
	local away = cam and (pos - cam.CFrame.Position) or Vector3.new(0, 0, -1)
	-- o corte fica de frente para a câmera, com um giro diferente a cada golpe
	local face = CFrame.lookAt(pos, pos + away) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, math.random() * 6.3, 0)
	slash(face * CFrame.new(-1.6, 0, 0), color, 3.4, 0.9, 0.3)
	burst(pos, color, 7, 3.6, 0.55, 0.28, -0.9)
	flash(pos, color, 1.3)
	streaks(pos, color, 14, 45, 0.45)
end

-- Acerto de Skill ou Golpe Final em cada inimigo
function Vfx.impact(pos: Vector3, color: Color3, big: boolean)
	if not visible(pos) then
		return
	end
	local k = big and 1.7 or 1
	burst(pos, color, 8, 5 * k, 0.8 * k, 0.35, -0.9)
	cutLine(pos, (randomDir() * Vector3.new(1, 0.6, 1)).Unit, 9 * k, 0.35 * k, color, 0.3)
	streaks(pos, color, 12, 50, 0.5)
end

function Vfx.skill(original: Power, pos: Vector3)
	if not visible(pos) then
		return
	end
	local power = boosted(original)
	local ground = pos + GROUND
	groundRing(ground, power.AuraColor, power.SkillRadius, 0.55, 0.7)
	dust(ground, power.SkillRadius, DUST)
	sigil(ground, power.AuraColor, power.SecondaryColor, power.SkillRadius * 0.72, 0.8)
	local style = SKILL[power.Id] or SKILL.AuraIniciante
	style(pos, ground, power)
end

-- Golpe Final: 0,25 s de carga (igual para todos) e depois a forma de cada poder
function Vfx.ultimate(original: Power, origin: Vector3, dir: Vector3)
	if not visible(origin) then
		return
	end
	local power = boosted(original)
	local L, W = power.UltimateLength, power.UltimateWidth
	local start = origin + dir * 3 + Vector3.new(0, 0.5, 0)
	local shot: Shot = {
		start = start, tip = start + dir * L, ground = origin + GROUND, dir = dir, side = Vector3.new(-dir.Z, 0, dir.X), face = CFrame.lookAt(start, start + dir),
		L = L, W = W, c = power.AuraColor, second = power.SecondaryColor, power = power,
	}
	local charge = at(anchor(CFrame.new(start), 0.6))
	emitter(charge, TEX.glow, power.AuraColor, { Lifetime = NumberRange.new(0.3), Speed = NumberRange.new(0), Size = seq(0, 0, 1, W * 1.2), Transparency = seq(0, 0.4, 1, 0), Brightness = 3 }):Emit(2)
	crossRing(shot, 0, power.SecondaryColor, W, 0.5, 0.28, 0.4)
	sigil(shot.ground, power.AuraColor, power.SecondaryColor, W * 1.25, 1.1)
	for _ = 1, 14 do -- energia sugada para as mãos
		local from = start + randomDir() * W * (0.8 + math.random() * 0.6)
		local mote = solid(Enum.PartType.Block, Enum.Material.Neon, power.SecondaryColor, Vector3.new(0.14, 0.14, 1), CFrame.lookAt(from, start), 0.27)
		tween(mote, 0.25, { CFrame = CFrame.lookAt(from:Lerp(start, 0.95), start), Size = Vector3.new(0.05, 0.05, 2.4) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.delay(0.25, function()
		flash(start, power.AuraColor, W * 0.5)
		local style = ULTIMATE[power.Id] or ULTIMATE.AuraIniciante
		style(shot)
	end)
end

function Vfx.awaken(original: Power, pos: Vector3)
	if not visible(pos) then
		return
	end
	local power = boosted(original)
	local ground = pos + GROUND
	pillar(ground, power.AuraColor, power.SecondaryColor, 9, 60)
	groundRing(ground, power.AuraColor, 30, 0.8, 1.2)
	groundRing(ground, power.SecondaryColor, 20, 0.6, 0.6)
	dust(ground, 20, Color3.fromRGB(190, 180, 170))
	rocks(ground, 7, 12, 1.8)
	cracks(ground, 13, power.AuraColor, 9, 1.4)
	streaks(pos, power.SecondaryColor, 50, 90, 0.9)
	dome(pos, power.AuraColor, 18, 0.7)
	sigil(ground, power.AuraColor, power.SecondaryColor, 15, 1.6)
	puffs(ground, 11, 4.5, power.SecondaryColor, power.AuraColor, 12, 0.9)
	burst(ground + Vector3.new(0, 1, 0), power.AuraColor, 16, 17, 1.8, 0.8, 0.05)
	fireRing(ground, 6, 9, 10, power.AuraColor, power.SecondaryColor, 1.1)
	for i = 1, 5 do
		task.delay(i * 0.08, function()
			bolt(pos + Vector3.new(0, 20, 0), around(ground, 12), power.SecondaryColor, 0.3, 0.35, 1)
		end)
	end
end

function Vfx.rebirth(pos: Vector3, color: Color3)
	if not visible(pos) then
		return
	end
	local ground = pos + GROUND
	pillar(ground, color, color:Lerp(WHITE, 0.4), 11, 80)
	for i = 0, 3 do
		task.delay(i * 0.14, function()
			ring(CFrame.new(ground + Vector3.new(0, 1 + i * 4, 0)), color, 2, 11 - i, 0.7, 0.6)
		end)
	end
	embers(pos, color:Lerp(WHITE, 0.4), 60, 40, 14)
end

function Vfx.enemyDown(pos: Vector3)
	if not visible(pos) then
		return
	end
	local gold = Color3.fromRGB(255, 205, 80)
	flash(pos, gold, 3)
	energy(pos, gold, 10, 14, 4, 14)
	embers(pos, gold, 28, 30, 8)
	ring(CFrame.new(pos), gold, 0.5, 6, 0.4, 0.35)
end

function Vfx.bossSlam(ground: Vector3, radius: number)
	if not visible(ground) then
		return
	end
	local red, orange = Color3.fromRGB(255, 60, 40), Color3.fromRGB(255, 160, 60)
	flash(ground + Vector3.new(0, 3, 0), red, 9)
	groundRing(ground, red, radius, 0.6, 1.4)
	groundRing(ground, orange, radius * 0.7, 0.5, 0.8)
	dust(ground, radius, Color3.fromRGB(150, 125, 115))
	cracks(ground, radius * 0.9, orange, 12, 1.5)
	burst(ground + Vector3.new(0, 1, 0), red, 18, radius * 0.8, 2.6, 0.7, 0.05)
	scorch(ground, radius * 0.7, 2.2)
	puffs(ground, radius * 0.75, radius * 0.26, orange, red, 14, 0.85)
	rocks(ground, radius * 0.4, 10, 2.5)
	rocks(ground, radius * 0.8, 18, 3.5)
	embers(ground + Vector3.new(0, 2, 0), orange, 60, 70, -10)
end

function Vfx.bossRage(pos: Vector3)
	if not visible(pos) then
		return
	end
	local red = Color3.fromRGB(255, 40, 30)
	pillar(pos, red, Color3.fromRGB(255, 140, 50), 16, 80)
	energy(pos, red, 36, 60, 10, 14)
	for i = 1, 3 do
		ring(CFrame.new(pos) * CFrame.Angles(0.3 * i, 0, 0.25 * i), red, 4, 30 + i * 5, 0.9, 1)
	end
end

-- peças usadas pelos módulos de poderes especiais (VfxInfinito)
Vfx.kit = {
	TEX = TEX, GROUND = GROUND, ARC = ARC, tween = tween, seq = seq, visible = visible, solid = solid, anchor = anchor, emitter = emitter, at = at, light = light,
	beam = beam, flash = flash, streaks = streaks, embers = embers, energy = energy, dust = dust, ring = ring, groundRing = groundRing, bolt = bolt, rocks = rocks,
	cracks = cracks, around = around, burst = burst, tongue = tongue, cutLine = cutLine, dome = dome, scorch = scorch, halo = halo, randomDir = randomDir, puffs = puffs, sigil = sigil, ink = ink, core = core,
}

return Vfx
