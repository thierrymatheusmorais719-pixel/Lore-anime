--!strict
-- Vfx (ModuleScript) — ReplicatedStorage > Modules > Vfx
-- Todos os efeitos visuais do combate. Roda só no cliente (quem chama é o ClientController).
-- Usa apenas texturas que já vêm instaladas com o Roblox (rbxasset://textures/particles), sem upload.
-- Cada poder tem um estilo: ki, fogo, raio, corte, destruição e vazio.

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
	return if math.min(color.R, color.G, color.B) > 0.85 then 0.9 else 0.25
end

-- cor mais viva e um pouco mais escura, para aparecer também de dia
local function vivid(color: Color3): Color3
	local h, sat, v = color:ToHSV()
	return Color3.fromHSV(h, math.min(1, sat * 1.25), math.min(1, v))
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
		for order, layer in ipairs({ { width * 3.6, color, 0.75 }, { width * 2.2, color, 0.5 }, { width * 1.2, color, 0 }, { width * 0.4, WHITE, 0.1 } }) do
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
	for order, layer in ipairs({ { width * 2.6, color, 0.75 }, { width * 1.9, color, 0.5 }, { width * 1.2, color, 0 }, { width * 0.45, WHITE, 0 } }) do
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
		for order, layer in ipairs({ { width * 5, color, 0.8 }, { width * 3.2, color, 0.55 }, { width * 1.8, color, 0 }, { width * 0.8, WHITE, 0 } }) do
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
-- ESTILOS POR PODER
--------------------------------------------------------------------------------
type Power = GameConfig.Power
local GROUND = Vector3.new(0, -2.9, 0) -- do centro do personagem até os pés

local function around(center: Vector3, radius: number): Vector3
	local a, r = math.random() * math.pi * 2, radius * math.sqrt(math.random())
	return center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local SKILL: { [string]: (Vector3, Vector3, Power) -> () } = {}

SKILL.AuraIniciante = function(pos, ground, power)
	flash(pos, power.SecondaryColor, 5)
	energy(pos, power.SecondaryColor, 26, power.SkillRadius * 3, 5, 10)
	streaks(pos, power.SecondaryColor, 40, power.SkillRadius * 7, 0.8)
	ring(CFrame.new(pos) * CFrame.Angles(0.5, 0, 0.3), power.SecondaryColor, 2, power.SkillRadius * 0.8, 0.5, 0.35)
end

SKILL.ChamaAzul = function(pos, ground, power)
	flash(pos, power.AuraColor, 6)
	energy(pos, power.AuraColor, 40, power.SkillRadius * 3, 7, 18)
	for i = 1, 10 do -- roda de chamas
		local a = i / 10 * math.pi * 2
		local spot = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * power.SkillRadius * 0.7
		task.delay(0.05 + i * 0.015, function()
			local host = at(anchor(CFrame.new(spot), 1.6))
			emitter(host, TEX.energy, power.AuraColor, { Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(10, 26), SpreadAngle = Vector2.new(12, 12), EmissionDirection = Enum.NormalId.Top,
				Size = seq(0, 3.5, 0.4, 5, 1, 1), RotSpeed = NumberRange.new(-120, 120), Transparency = seq(0, 0, 0.6, 0.3, 1, 1), Brightness = 5, ZOffset = 0.5 }):Emit(10)
			-- corpo da chama: gotas de luz que sobem afinando
			emitter(host, TEX.glow, power.AuraColor, { Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(8, 24), SpreadAngle = Vector2.new(9, 9), EmissionDirection = Enum.NormalId.Top,
				Size = seq(0, 4.5, 0.3, 4, 1, 0), Squash = seq(0, 0.5, 1, 1.5), Rotation = NumberRange.new(0), Transparency = seq(0, 0, 0.7, 0.1, 1, 0.6) }):Emit(16)
			emitter(host, TEX.glow, power.SecondaryColor:Lerp(WHITE, 0.4), { Lifetime = NumberRange.new(0.2, 0.4), Speed = NumberRange.new(4, 12), SpreadAngle = Vector2.new(6, 6), EmissionDirection = Enum.NormalId.Top,
				Size = seq(0, 2.6, 1, 0), Transparency = seq(0, 0, 1, 0.5), ZOffset = 0.3 }):Emit(6)
		end)
	end
	embers(pos, power.SecondaryColor, 50, 45, 10)
end

SKILL.RelampagoRoxo = function(pos, ground, power)
	flash(pos, power.AuraColor, 6)
	for i = 1, 9 do
		task.delay((i - 1) * 0.035, function()
			local hit = around(ground, power.SkillRadius * 0.95)
			bolt(hit + Vector3.new(math.random(-8, 8), 34, math.random(-8, 8)), hit, i % 3 == 0 and power.SecondaryColor or power.AuraColor, 0.45, 0.4, 2)
			flash(hit + Vector3.new(0, 0.6, 0), power.AuraColor, 2.4)
			streaks(hit, power.SecondaryColor, 8, 40, 0.5)
		end)
	end
	cracks(ground, power.SkillRadius * 0.8, power.AuraColor, 7, 0.9)
end

SKILL.InstintoSuperior = function(pos, ground, power)
	for i = 1, 12 do
		task.delay((i - 1) * 0.025, function()
			local cf = CFrame.new(around(pos, power.SkillRadius * 0.4)) * CFrame.Angles(math.random() * 6.3, math.random() * 6.3, math.random() * 6.3)
			slash(cf, i % 2 == 0 and power.SecondaryColor or power.AuraColor, power.SkillRadius * (0.45 + math.random() * 0.4), 1.5, 0.45)
		end)
	end
	flash(pos, power.SecondaryColor, 5)
	streaks(pos, power.AuraColor, 45, power.SkillRadius * 7, 0.7)
end

SKILL.EnergiaDestruidora = function(pos, ground, power)
	flash(pos, power.AuraColor, 9)
	local a = at(anchor(CFrame.new(pos), 1.6))
	emitter(a, TEX.fireball, WHITE, { Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(10, 45), Drag = 4, Size = seq(0, 5, 0.4, 11, 1, 14),
		RotSpeed = NumberRange.new(-60, 60), Transparency = seq(0, 0, 0.5, 0.3, 1, 1), Brightness = 2 }):Emit(18)
	energy(pos, power.AuraColor, 30, power.SkillRadius * 3, 8, 12)
	cracks(ground, power.SkillRadius, power.SecondaryColor, 10, 1.4)
	rocks(ground, power.SkillRadius * 0.45, 10, 2)
	rocks(ground, power.SkillRadius * 0.85, 16, 3)
	embers(pos, power.SecondaryColor, 60, 60, 6)
end

-- buraco negro: puxa tudo para o centro e depois explode
local function collapse(pos: Vector3, power: Power, size: number, hold: number)
	local core = solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, BLACK, Vector3.new(0.5, 0.5, 0.5), CFrame.new(pos), hold + 0.35)
	tween(core, hold * 0.7, { Size = Vector3.new(size, size, size) }, Enum.EasingStyle.Back)
	local a = at(core)
	emitter(a, TEX.glow, power.AuraColor, { Lifetime = NumberRange.new(hold + 0.1), Speed = NumberRange.new(0), Size = seq(0, size, 1, size * 3.2), Transparency = seq(0, 0.3, 0.9, 0.1, 1, 1),
		Brightness = 2, ZOffset = -size }):Emit(2)
	emitter(a, TEX.vortex, power.SecondaryColor, { Lifetime = NumberRange.new(hold), Speed = NumberRange.new(0), Size = seq(0, size * 4, 1, size * 1.2), RotSpeed = NumberRange.new(500, 700),
		Transparency = seq(0, 0.6, 1, 0), Brightness = 3 }):Emit(3)
	for i = 1, 3 do -- discos de luz girando em volta
		ring(CFrame.new(pos) * CFrame.Angles(0.35 * i, i * 1.1, 0.3), i % 2 == 0 and power.SecondaryColor or power.AuraColor, size * 2.6, size * (0.65 + i * 0.12), hold + 0.1, 0.5)
	end
	for _ = 1, 10 do
		local from = pos + (around(pos, size * 3) - pos) + Vector3.new(0, math.random(-5, 9), 0)
		local mote = solid(Enum.PartType.Ball, Enum.Material.Neon, power.SecondaryColor, Vector3.new(0.6, 0.6, 0.6), CFrame.new(from), hold)
		tween(mote, hold * (0.6 + math.random() * 0.4), { CFrame = CFrame.new(pos), Size = Vector3.new(0.1, 0.1, 0.1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.delay(hold, function()
		tween(core, 0.12, { Size = Vector3.new(0.1, 0.1, 0.1) })
	end)
end

SKILL.VazioCeleste = function(pos, ground, power)
	local center = pos + Vector3.new(0, 7, 0)
	collapse(center, power, 6, 0.4)
	task.delay(0.42, function()
		flash(center, power.AuraColor, 10)
		energy(center, power.SecondaryColor, 26, power.SkillRadius * 3, 8, 0)
		energy(center, power.AuraColor, 22, power.SkillRadius * 4, 7, 0)
		streaks(center, power.AuraColor, 60, power.SkillRadius * 7, 1)
		embers(center, power.SecondaryColor, 60, 70, -4)
		for i = 1, 3 do
			ring(CFrame.new(center) * CFrame.Angles(i, i * 2, 0.4), i == 2 and power.SecondaryColor or power.AuraColor, 3, power.SkillRadius * (0.6 + i * 0.15), 0.7, 0.6)
		end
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
	return p
end

-- Golpe comum: corte + faíscas + clarão, na cor do poder
function Vfx.hit(pos: Vector3, color: Color3)
	if not visible(pos) then
		return
	end
	local cam = workspace.CurrentCamera
	local away = cam and (pos - cam.CFrame.Position) or Vector3.new(0, 0, -1)
	-- o corte fica de frente para a câmera, com um giro diferente a cada golpe
	local face = CFrame.lookAt(pos, pos + away) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, math.random() * 6.3, 0)
	slash(face * CFrame.new(-1.6, 0, 0), color, 3.4, 0.9, 0.3)
	flash(pos, color, 1.5)
	streaks(pos, color, 14, 45, 0.45)
end

function Vfx.skill(original: Power, pos: Vector3)
	if not visible(pos) then
		return
	end
	local power = boosted(original)
	local ground = pos + GROUND
	groundRing(ground, power.AuraColor, power.SkillRadius, 0.55, 0.9)
	task.delay(0.08, function()
		groundRing(ground, power.SecondaryColor, power.SkillRadius * 0.8, 0.5, 0.45)
	end)
	dust(ground, power.SkillRadius, Color3.fromRGB(190, 180, 170))
	local style = SKILL[power.Id] or SKILL.AuraIniciante
	style(pos, ground, power)
end

-- Golpe Final: carrega energia, dispara o raio com espirais, rasga o chão e explode na ponta
function Vfx.ultimate(original: Power, origin: Vector3, dir: Vector3)
	if not visible(origin) then
		return
	end
	local power = boosted(original)
	local L, W = power.UltimateLength, power.UltimateWidth
	local start = origin + dir * 3 + Vector3.new(0, 0.5, 0)
	local ground = origin + GROUND
	local face = CFrame.lookAt(start, start + dir) -- o raio segue -Z deste CFrame
	-- carga
	local charge = at(anchor(CFrame.new(start), 0.6))
	emitter(charge, TEX.glow, power.AuraColor, { Lifetime = NumberRange.new(0.3), Speed = NumberRange.new(0), Size = seq(0, 0, 1, W * 1.2), Transparency = seq(0, 0.4, 1, 0), Brightness = 3 }):Emit(2)
	ring(face * CFrame.Angles(math.rad(90), 0, 0), power.SecondaryColor, W, 0.5, 0.28, 0.4)
	groundRing(ground, power.AuraColor, W * 1.4, 0.4, 0.5)
	task.delay(0.25, function()
		local host = anchor(face, 1.1)
		local a, b = at(host), at(host, Vector3.new(0, 0, -L))
		local tip = start + dir * L
		-- raio em camadas: halo, energia correndo, corpo colorido e núcleo branco
		local layers = {
			{ W * 1.9, power.AuraColor, 0.88, nil },
			{ W * 1.6, power.AuraColor, 0.75, nil },
			{ W * 1.35, power.AuraColor, 0.55, nil },
			{ W * 1.1, power.AuraColor, 0.2, nil },
			{ W * 0.85, power.AuraColor:Lerp(WHITE, 0.3), 0.2, nil },
			{ W * 0.65, power.AuraColor:Lerp(WHITE, 0.6), 0.1, nil },
			{ W * 0.45, WHITE, 0, nil },
			{ W * 1.5, power.SecondaryColor, 0, TEX.energy },
		} :: { any }
		for order, layer in ipairs(layers) do
			local s = beam(host, a, b, ColorSequence.new(layer[2]), 0, 0, seq(0, layer[3], 0.85, layer[3], 1, math.min(1, layer[3] + 0.4)), layer[4])
			s.ZOffset = order * 0.1
			if layer[4] == TEX.energy then
				s.Brightness = 4
				s.TextureMode = Enum.TextureMode.Wrap
				s.TextureLength = W * 1.4
				s.TextureSpeed = 6
			end
			tween(s, 0.1, { Width0 = layer[1] * 0.75, Width1 = layer[1] }, Enum.EasingStyle.Back)
			task.delay(0.5, function()
				tween(s, 0.35, { Width0 = 0, Width1 = 0 })
			end)
		end
		-- esferas de energia na boca e na ponta, para o raio não terminar reto
		for _, spot in ipairs({ start, tip }) do
			local big = spot == tip and 1.35 or 1.1
			local ball = solid(Enum.PartType.Ball, Enum.Material.Neon, power.AuraColor:Lerp(WHITE, 0.35), Vector3.one, CFrame.new(spot), 1)
			tween(ball, 0.12, { Size = Vector3.one * W * big }, Enum.EasingStyle.Back)
			task.delay(0.5, function()
				tween(ball, 0.35, { Size = Vector3.one * 0.1 })
			end)
		end
		-- duas espirais em volta do raio
		local quarter = W * 0.75
		local steps = math.floor(L / quarter)
		for h = 0, 1 do
			local last: Attachment? = nil
			for i = 0, steps do
				local t = i * math.pi / 2 + h * math.pi
				local r = W * 0.75
				local p = Vector3.new(math.cos(t) * r, math.sin(t) * r, -i * quarter)
				local tangent = Vector3.new(-math.sin(t) * r * math.pi / 2, math.cos(t) * r * math.pi / 2, -quarter)
				local att = at(host)
				att.CFrame = CFrame.lookAt(p, p + tangent) * CFrame.Angles(0, math.rad(90), 0) -- eixo X = tangente
				if last then
					local s = beam(host, last, att, ColorSequence.new(h == 0 and power.SecondaryColor or power.AuraColor), 0.8, 0.8, NumberSequence.new(0))
					s.CurveSize0, s.CurveSize1, s.Segments = tangent.Magnitude / 3, tangent.Magnitude / 3, 8
					tween(s, 0.75, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
				last = att
			end
		end
		flash(start, power.AuraColor, W * 0.7)
		streaks(start, power.SecondaryColor, 30, 70, 0.8)
		for i = 1, math.floor(L / 14) do -- ondas atravessadas pelo raio e chão rasgado
			local d = i * 14
			task.delay(i * 0.025, function()
				ring(face * CFrame.new(0, 0, -d) * CFrame.Angles(math.rad(90), 0, 0), power.AuraColor, W * 0.5, W * 1.5, 0.45, 0.35)
				local spot = ground + dir * d
				local side = Vector3.new(-dir.Z, 0, dir.X) * W * 0.55
				dust(spot, W * 0.7, Color3.fromRGB(190, 180, 170))
				rocks(spot + side, 1.6, 2, 1.8)
				rocks(spot - side, 1.6, 2, 1.8)
			end)
		end
		-- explosão na ponta
		flash(tip, power.AuraColor, W * 1.2)
		energy(tip, power.AuraColor, 34, W * 6, W * 1.1, 10)
		streaks(tip, power.SecondaryColor, 50, W * 14, 1.1)
		embers(tip, power.SecondaryColor, 40, W * 7, 2)
		ring(face * CFrame.new(0, 0, -L) * CFrame.Angles(math.rad(90), 0, 0), power.SecondaryColor, 1, W * 2.4, 0.6, 0.8)
		groundRing(ground + dir * L, power.AuraColor, W * 2.2, 0.6, 0.8)
		if power.Id == "RelampagoRoxo" then
			for i = 1, 6 do
				bolt(start + dir * (L * i / 7) + Vector3.new(0, 26, 0), ground + dir * (L * i / 7) + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6)), power.SecondaryColor, 0.4, 0.45, 2)
			end
		elseif power.Id == "InstintoSuperior" then
			for i = 1, 8 do
				slash(CFrame.new(start + dir * (L * i / 8)) * CFrame.Angles(math.random() * 6.3, math.random() * 6.3, 0), power.AuraColor, W * 1.2, 1.6, 0.5)
			end
		elseif power.Id == "VazioCeleste" then
			collapse(tip, power, W * 0.9, 0.35)
		elseif power.Id == "EnergiaDestruidora" then
			cracks(ground + dir * L, W * 2, power.SecondaryColor, 9, 1.4)
			rocks(ground + dir * L, W * 1.5, 14, 3)
		end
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
	cracks = cracks, around = around,
}

return Vfx
