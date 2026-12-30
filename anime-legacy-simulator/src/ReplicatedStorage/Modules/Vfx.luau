--!strict
-- Vfx (ModuleScript) — ReplicatedStorage > Modules > Vfx
-- Todos os efeitos visuais do combate. Roda só no cliente (quem chama é o ClientController).
-- Usa apenas texturas que já vêm instaladas com o Roblox (rbxasset://textures/particles), sem upload.
-- Cada poder tem uma forma e um espírito: falcão de ki, dragões de fogo, círculos no céu, katana gigante, meteoro com garras e galáxia.

-- O serviço Debris guarda no máximo 1.000 objetos e apaga os mais ANTIGOS quando passa disso: uma cúpula de domínio sumia pedaço por pedaço.
-- Aqui cada peça tem o seu próprio relógio, então dura exatamente o tempo pedido.
local function expire(thing: Instance, life: number)
	task.delay(life, thing.Destroy, thing)
end
local TweenService = game:GetService("TweenService")
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))

local Vfx = {}

local MAX_DISTANCE = 350 -- efeitos mais longe que isso da câmera não são criados
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local Fogo = require(script.Parent:WaitForChild("Fogo"))
local TEX = {
	glow = "rbxasset://textures/particles/explosion01_implosion_main.dds",
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	fireball = Fogo.Big[1], flame = Fogo.Lick, -- o fogo do jogo (ver Fogo)
	energy = "rbxasset://textures/particles/fire_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	star = "rbxasset://textures/particles/sparkles_main.dds",
	vortex = "rbxasset://textures/particles/forcefield_vortex_main.dds",
}

local folder: Folder
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local VfxFlip = require(script.Parent:WaitForChild("VfxFlip"))
local VfxPacote = require(script.Parent:WaitForChild("VfxPacote"))
local VfxCombate = require(script.Parent:WaitForChild("VfxCombate"))

type Soil = { color: Color3, material: Enum.Material }
local cooling: (hot: Color3, color: Color3) -> ColorSequence
local soil: (ground: Vector3) -> Soil
local smoke: (a: Attachment, spread: number, size: number, count: number, life: number, color: Color3) -> ()
local sparks: (pos: Vector3, color: Color3, count: number, speed: number) -> ()
local debris: (ground: Vector3, radius: number, count: number, force: number, size: number) -> ()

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
	local far = math.min(MAX_DISTANCE, Graphics.Current.Far)
	local cam = workspace.CurrentCamera
	return cam == nil or (cam.CFrame.Position - pos).Magnitude < far
end

-- PEDRAS E FENDAS ESCULPIDAS (malha "Rochas"). Todo bloco de chão pedido por um golpe vira uma pedra lascada, com o material e a cor do
-- lugar. Enquanto a malha não chega (ou se o Roblox não liberar), continua o bloco simples.
local stones: { SeaMesh.Piece } = {}
local clefts: { { dark: SeaMesh.Piece, hot: SeaMesh.Piece } } = {}
local tears: { { dark: SeaMesh.Piece, hot: SeaMesh.Piece } } = {}
local hollow: SeaMesh.Piece?
local EARTH: { [Enum.Material]: boolean } = {}
for _, m in ipairs({ "Slate", "Ground", "Rock", "Grass", "LeafyGrass", "Sand", "Sandstone", "Mud", "Cobblestone", "Pebble", "Limestone", "Basalt", "Granite", "Concrete", "Asphalt", "Pavement", "Snow", "Marble", "Salt", "CrackedLava" }) do
	EARTH[(Enum.Material :: any)[m]] = true
end
local function loadStones()
	local found = SeaMesh.pieces("Rochas")
	for i = 1, 6 do
		local piece = found["Pedra" .. i]
		if piece and piece.part:IsA("MeshPart") then
			table.insert(stones, piece)
		end
	end
	for i = 1, 2 do
		local dark, hot = found["Rasgo" .. i], found["Veio" .. i]
		if dark and hot and dark.part:IsA("MeshPart") and hot.part:IsA("MeshPart") then
			table.insert(tears, { dark = dark, hot = hot })
		end
	end
	hollow = if found.Cova and found.Cova.part:IsA("MeshPart") then found.Cova else nil
	for i = 1, 3 do
		local dark, hot = found["Fenda" .. i], found["Brasa" .. i]
		if dark and hot and dark.part:IsA("MeshPart") and hot.part:IsA("MeshPart") then
			table.insert(clefts, { dark = dark, hot = hot })
		end
	end
end
local function carved(piece: SeaMesh.Piece, material: Enum.Material, color: Color3, size: Vector3, cf: CFrame, life: number): BasePart
	local p = piece.part:Clone()
	p.Name = "Rochas" .. piece.part.Name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material, p.Color = material, color
	p.Size, p.CFrame = size, cf
	p.Parent = folder
	expire(p, life)
	return p
end

-- um pedaço de sulco torto, comprido em Z; devolve a parte escura e a luz do fundo (nil se a malha não chegou)
local function tear(cf: CFrame, wide: number, long: number, color: Color3, glow: Color3, life: number): (BasePart?, BasePart?)
	if #tears < 2 then
		return nil, nil
	end
	local pair = tears[math.random(2)]
	local flip = if math.random() < 0.5 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
	local out = {}
	for i, piece in ipairs({ pair.dark, pair.hot }) do
		local at = cf * flip * CFrame.new(piece.center.X * wide, i * 0.05, piece.center.Z * long)
		out[i] = carved(piece, if i == 1 then Enum.Material.Slate else Enum.Material.Neon, if i == 1 then color else glow, Vector3.new(piece.size.X * wide, 0.08, piece.size.Z * long), at, life)
	end
	return out[1], out[2]
end
-- corte comprido no chão, de `from` para `dir`: pedaços de fenda emendados que abrem um depois do outro, com o calor esfriando no fundo.
-- devolve false se a malha não chegou (quem chama desenha a versão simples)
local function gash(from: Vector3, dir: Vector3, length: number, width: number, burnt: Color3, hot: Color3, cold: Color3, life: number, travel: number?): boolean
	if #tears < 2 then
		return false
	end
	local n = math.clamp(math.ceil(length / math.max(5, width * 3)), 1, 12)
	local step = length / n
	local line = CFrame.lookAt(from, from + dir)
	for i = 1, n do
		task.delay((travel or 0.1) * (i - 1) / n, function()
			local t = if n == 1 then 0 else (i - 0.5) / n * 2 - 1
			local w = width * (1 - t * t * 0.55) * (0.85 + math.random() * 0.3)
			local cf = line * CFrame.new((math.random() - 0.5) * width * 0.25, 0.04, -(i - 0.5) * step) * CFrame.Angles(0, (math.random() - 0.5) * 0.16, 0)
			local bed, heat = tear(cf, w, step * 1.12, burnt, hot, life + 0.2)
			if bed and heat then
				local full = heat.Size
				heat.Size = full * Vector3.new(0.1, 1, 0.6)
				tween(heat, 0.12, { Size = full }, Enum.EasingStyle.Quart)
				task.delay(0.15, tween, heat, life * 0.8, { Color = cold, Size = full * Vector3.new(0.25, 1, 1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.delay(life * 0.72, tween, bed, life * 0.26, { Transparency = 1 })
				task.delay(life * 0.9, tween, heat, life * 0.1, { Transparency = 1 })
			end
		end)
	end
	return true
end
-- fundo quebrado de cratera, que abre até `radius`
local function pit(ground: Vector3, radius: number, color: Color3, life: number): BasePart?
	if not hollow then
		return nil
	end
	local full = Vector3.new(hollow.size.X * radius, 0.1, hollow.size.Z * radius)
	local p = carved(hollow, Enum.Material.Slate, color, full * 0.2, CFrame.new(ground) * CFrame.Angles(0, math.random() * 6.28, 0), life)
	tween(p, 0.25, { Size = full }, Enum.EasingStyle.Quart)
	return p
end

local function solid(shape: Enum.PartType, material: Enum.Material, color: Color3, size: Vector3, cf: CFrame, life: number): Part
	if shape == Enum.PartType.Block and EARTH[material] and #stones > 0 and math.min(size.X, size.Y, size.Z) > math.max(size.X, size.Y, size.Z) * 0.2 then
		return carved(stones[math.random(#stones)], material, color, size * 1.18, cf, life) :: any
	end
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
	expire(p, life)
	return p
end

local function anchor(cf: CFrame, life: number, size: Vector3?): Part
	local p = solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, WHITE, size or Vector3.new(0.2, 0.2, 0.2), cf, life)
	p.Transparency = 1
	return p
end

-- efeito do pacote (explosão, tornado, raio, chão rachado) solto num lugar; some sozinho
local function pack(name: string, pos: Vector3, o: VfxPacote.Options): boolean
	local host = anchor(CFrame.new(pos), 6)
	local time = VfxPacote.fill(host, name, o)
	if time <= 0 then
		host:Destroy()
		return false
	end
	task.delay(time + 0.2, host.Destroy, host)
	return true
end

-- efeito de combate do segundo pacote; `cf` diz o lugar e a inclinação. false = há efeitos demais na tela
local function combat(name: string, cf: CFrame, o: VfxCombate.Options): boolean
	local host = anchor(cf, 4)
	local time = VfxCombate.fill(host, name, o)
	if time <= 0 then
		host:Destroy()
		return false
	end
	task.delay(time + 0.1, host.Destroy, host)
	return true
end

-- LightEmission 1 soma com o fundo (some no céu claro); perto de 0 a cor fica cheia. Cor = cheia, branco = luz.
local function glowOf(color: Color3): number
	if math.max(color.R, color.G, color.B) < 0.05 then
		return 0 -- preto precisa cobrir o fundo
	end
	return if math.min(color.R, color.G, color.B) > 0.85 then 0.95 else 0.45
end

-- cor mais viva e um pouco mais escura, para aparecer também de dia
local function vivid(color: Color3): Color3
	local h, sat, v = color:ToHSV()
	if sat < 0.05 then
		return color
	end
	return Color3.fromHSV(h, math.clamp(sat * 1.5, 0.42, 1), math.min(1, v))
end

-- halo da mesma cor, um pouco mais fundo: a luz se desfaz para os lados, sem traço de desenho
local function ink(color: Color3): Color3
	local h, sat, v = color:ToHSV()
	return Color3.fromHSV(h, math.min(1, sat * 1.15), v * 0.86)
end

-- miolo quente: quase branco, mas ainda com a cor do poder
local function core(color: Color3): Color3
	return color:Lerp(WHITE, 0.8)
end

local function emitter(host: Instance, texture: string, color: Color3, props: { [string]: any }): ParticleEmitter
	if texture == TEX.energy and Fogo.warm(color) then
		texture = TEX.flame -- energia em cor de fogo é fogo
	elseif texture == TEX.fireball then
		texture = Fogo.Big[math.random(#Fogo.Big)]
	end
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
	-- brilho com teto, para a tela não estourar; no modo leve, menos partículas
	local me = game:GetService("Players").LocalPlayer
	local light = me ~= nil and me:GetAttribute("FxLow") == true
	if Fogo.is(texture) then
		Fogo.dress(e, light)
	else
		e.Brightness = math.min(e.Brightness or 1, if light then 1.2 else 3.2)
	end
	if light then
		e.Rate = (e.Rate or 0) * 0.4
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

-- Luz de verdade: pinta o chão, as paredes e as pessoas em volta. Estala forte e apaga como uma explosão.
-- Só os dois últimos clarões grandes fazem sombra, para não pesar.
local shadowed: { PointLight } = {}
local function light(host: BasePart, color: Color3, range: number, time: number, hold: boolean?): PointLight
	local l = Instance.new("PointLight")
	l.Color = color:Lerp(WHITE, 0.15)
	l.Range = math.clamp(range * 1.25, 8, 60)
	l.Brightness = if hold then 9 else 18
	l.Enabled = Graphics.Current.Lights
	l.Parent = host
	if range > 26 then
		l.Shadows = true
		table.insert(shadowed, l)
		if #shadowed > 2 then
			(table.remove(shadowed, 1) :: PointLight).Shadows = false
		end
	end
	if not hold then
		tween(l, math.max(time, 0.3) * 1.3, { Brightness = 0 }, Enum.EasingStyle.Cubic)
	end
	return l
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
-- Clarão: miolo branco que ofusca, luz da cor do poder que vaza em volta (soma com o fundo), estrela e raios finos
-- ESTOURO DESENHADO: a estrela de pontas do acerto. Dois pedidos quase no mesmo lugar e instante viram um só
local popAt, popWhen = Vector3.zero, -9
local function pop(pos: Vector3, color: Color3, size: number, life: number?): boolean
	if os.clock() - popWhen < 0.05 and (pos - popAt).Magnitude < 4 then
		return false
	end
	if not VfxFlip.play("Estouro", pos, { Size = size, Color = vivid(color), Hot = WHITE, Life = life or 0.3, From = 0.7, Front = math.min(3, size * 0.2) }) then
		return false
	end
	popAt, popWhen = pos, os.clock()
	return true
end

local function flash(pos: Vector3, color: Color3, size: number)
	if size >= 2 then
		pop(pos, color, math.min(size * 3.2, 42), 0.3)
	end
	local host = anchor(CFrame.new(pos), 0.9)
	local a = at(host)
	emitter(a, TEX.glow, vivid(color), { Lifetime = NumberRange.new(0.42), Speed = NumberRange.new(0), Size = seq(0, size * 3, 0.15, size * 5.4, 1, size * 6), Transparency = seq(0, 0.35, 0.2, 0.55, 1, 1),
		LightEmission = 1, Brightness = 3, ZOffset = 0.5 }):Emit(1)
	emitter(a, TEX.glow, color:Lerp(WHITE, 0.55), { Lifetime = NumberRange.new(0.12, 0.3), Speed = NumberRange.new(size * 0.6, size * 1.6), Size = seq(0, size * 0.5, 1, size * 0.2), Squash = seq(0, 7, 1, 9),
		Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, Transparency = seq(0, 0.1, 1, 1), LightEmission = 1, Brightness = 5, ZOffset = 0.8 }):Emit(12)
	emitter(a, TEX.glow, color, { Lifetime = NumberRange.new(0.3), Speed = NumberRange.new(0), Size = seq(0, size * 1.2, 0.3, size * 2.4, 1, size * 2.8),
		Transparency = seq(0, 0.1, 0.4, 0.4, 1, 1), Brightness = 2 }):Emit(2)
	emitter(a, TEX.glow, WHITE, { Lifetime = NumberRange.new(0.2), Speed = NumberRange.new(0), Size = seq(0, size * 1.6, 0.3, size * 1.3, 1, 0), Transparency = seq(0, 0, 1, 0.3),
		LightEmission = 1, Brightness = 6, ZOffset = 1 }):Emit(2)
	emitter(a, TEX.star, color:Lerp(WHITE, 0.6), { Lifetime = NumberRange.new(0.2), Speed = NumberRange.new(0), Size = seq(0, size * 0.8, 0.4, size * 3, 1, 0),
		Transparency = seq(0, 0, 1, 0.6), Brightness = 2, ZOffset = 1.5 }):Emit(1)
	light(host, color, size * 7, 0.45)
end

-- Riscos de luz voando para fora, esticados na direção do movimento
local function streaks(pos: Vector3, color: Color3, count: number, speed: number, size: number)
	local a = at(anchor(CFrame.new(pos), 1))
	emitter(a, TEX.glow, color:Lerp(WHITE, 0.2), { Lifetime = NumberRange.new(0.2, 0.5), Speed = NumberRange.new(speed * 0.4, speed), Drag = 4,
		Size = seq(0, size, 1, 0), Squash = seq(0, 2.5, 1, 2.5), Transparency = seq(0, 0, 0.7, 0.2, 1, 1), Rotation = NumberRange.new(0),
		Orientation = Enum.ParticleOrientation.VelocityParallel, Brightness = 3 }):Emit(count)
end

--------------------------------------------------------------------------------
-- MATÉRIA: o que dá peso ao golpe. O chão do lugar decide a cor da poeira e dos destroços.
--------------------------------------------------------------------------------
-- brilho que esfria: branco quente -> cor do poder -> quase apagado
function cooling(hot: Color3, color: Color3): ColorSequence
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, hot:Lerp(WHITE, 0.75)), ColorSequenceKeypoint.new(0.22, hot:Lerp(color, 0.35)), ColorSequenceKeypoint.new(0.6, color),
		ColorSequenceKeypoint.new(1, color:Lerp(BLACK, 0.72)) })
end

function soil(ground: Vector3): Soil
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Enemies") or folder }
	local hit = workspace:Raycast(ground + Vector3.new(0, 1.2, 0), Vector3.new(0, -8, 0), params)
	if hit and hit.Instance.Parent and hit.Instance.Parent:FindFirstChildOfClass("Humanoid") then
		hit = nil -- é o pé de um jogador
	end
	local color, material = Color3.fromRGB(112, 94, 78), Enum.Material.Slate
	if hit then
		if hit.Instance:IsA("Terrain") then
			local ok, found = pcall(function()
				return workspace.Terrain:GetMaterialColor(hit.Material)
			end)
			color = if ok then found else color
		elseif hit.Instance:IsA("BasePart") then
			color = hit.Instance.Color
		end
		material = if hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.Water then Enum.Material.Ground else hit.Material
		if hit.Material == Enum.Material.Grass then
			color = Color3.fromRGB(104, 78, 54):Lerp(color, 0.15) -- embaixo da grama é terra
		end
	end
	return { color = color, material = material }
end

function smoke(a: Attachment, spread: number, size: number, count: number, life: number, color: Color3)
	emitter(a, TEX.smoke, color, { Color = ColorSequence.new(color:Lerp(BLACK, 0.35), color:Lerp(WHITE, 0.25)), Lifetime = NumberRange.new(life * 0.55, life), Speed = NumberRange.new(spread * 0.5, spread * 2.6), Drag = 3.4,
		SpreadAngle = Vector2.new(82, 180), EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, 4.5, 0), Size = seq(0, size * 0.4, 0.25, size * 1.3, 1, size * 2.7), RotSpeed = NumberRange.new(-32, 32),
		Transparency = seq(0, 0.3, 0.2, 0.42, 0.6, 0.72, 1, 1), LightEmission = 0, LightInfluence = 1, WindAffectsDrag = true }):Emit(count)
end

-- faíscas: riscos finos que voam rápido, perdem força e caem
function sparks(pos: Vector3, color: Color3, count: number, speed: number)
	local a = at(anchor(CFrame.new(pos), 1.5))
	emitter(a, TEX.glow, color, { Color = cooling(color, color), Lifetime = NumberRange.new(0.25, 0.95), Speed = NumberRange.new(speed * 0.25, speed), Drag = 2, Acceleration = Vector3.new(0, -70, 0),
		Size = seq(0, 0.4, 1, 0), Squash = seq(0, 3, 1, 3), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 1,
		Transparency = seq(0, 0, 0.8, 0.1, 1, 1), Brightness = 5 }):Emit(count)
end

-- destroços: voam, giram, quicam no chão, param e somem. No máximo 90 ao mesmo tempo.
type Chunk = { part: BasePart, p: Vector3, v: Vector3, spin: Vector3, turn: CFrame, floor: number, born: number, half: number }
local chunks: { Chunk } = {}
local flying = false
local function fly()
	flying = true
	while #chunks > 0 do
		local dt = math.min(task.wait(), 0.05)
		local now = os.clock()
		for i = #chunks, 1, -1 do
			local c = chunks[i]
			local age = now - c.born
			if age > 2.6 or not c.part.Parent then
				c.part:Destroy()
				chunks[i] = chunks[#chunks]
				chunks[#chunks] = nil
				continue
			end
			if c.v.Magnitude > 0.4 then
				c.v += Vector3.new(0, -95 * dt, 0)
				c.p += c.v * dt
				c.turn *= CFrame.Angles(c.spin.X * dt, c.spin.Y * dt, c.spin.Z * dt)
				if c.p.Y < c.floor + c.half and c.v.Y < 0 then
					c.p = Vector3.new(c.p.X, c.floor + c.half, c.p.Z)
					c.v = if c.v.Y < -9 then c.v * Vector3.new(0.55, -0.32, 0.55) else Vector3.zero
					c.spin *= 0.5
				end
			end
			-- no fim afunda na terra
			c.part.CFrame = CFrame.new(c.p - Vector3.new(0, math.max(0, age - 2) * 2.6 * c.half, 0)) * c.turn
		end
	end
	flying = false
end
function debris(ground: Vector3, radius: number, count: number, force: number, size: number)
	local floor = soil(ground)
	count = math.ceil(count * Graphics.Current.Effects)
	for i = 1, math.min(count, 90 - #chunks) do
		local a = (i + math.random()) / count * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local s = math.clamp(size * (0.35 + math.random() ^ 2 * 1.2), 0.2, 2.4)
		local part = solid(Enum.PartType.Block, floor.material, floor.color:Lerp(BLACK, 0.1 + math.random() * 0.35), Vector3.new(s * 1.2, s * 0.8, s * (0.6 + math.random() * 0.6)), CFrame.new(ground), 3)
		table.insert(chunks, { part = part, p = ground + out * radius * math.random() * 0.7 + Vector3.new(0, 0.5, 0), v = out * force * (0.25 + math.random() * 0.8) + Vector3.new(0, force * (0.7 + math.random() * 1.1), 0),
			spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 26, turn = CFrame.Angles(math.random() * 6, math.random() * 6, 0), floor = ground.Y, born = os.clock(), half = s * 0.4 })
	end
	if not flying and #chunks > 0 then
		task.spawn(fly)
	end
end

-- Brasas: pontinhos que caem e apagam
local function embers(pos: Vector3, color: Color3, count: number, speed: number, up: number)
	local a = at(anchor(CFrame.new(pos), 2.6))
	emitter(a, TEX.glow, color, { Color = cooling(color, color), Lifetime = NumberRange.new(0.6, 2.1), Speed = NumberRange.new(speed * 0.2, speed), Drag = 2.2, Acceleration = Vector3.new(0, up, 0),
		Size = seq(0, 0.42, 0.5, 0.26, 1, 0), Transparency = seq(0, 0, 0.35, 0.1, 0.45, 0.6, 0.55, 0.1, 0.75, 0.55, 0.85, 0.2, 1, 1), LightEmission = 1, Brightness = 4,
		WindAffectsDrag = true }):Emit(count)
end

-- Labaredas/energia rodopiando
local function energy(pos: Vector3, color: Color3, count: number, speed: number, size: number, up: number)
	local a = at(anchor(CFrame.new(pos), 2))
	emitter(a, TEX.glow, color, { Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(speed * 0.3, speed * 0.9), Drag = 3, Acceleration = Vector3.new(0, up, 0),
		Size = seq(0, size * 0.5, 0.3, size * 0.9, 1, 0), Transparency = seq(0, 0.15, 0.6, 0.4, 1, 1) }):Emit(count)
	emitter(a, TEX.energy, color, { Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(speed * 0.4, speed), Drag = 3, Acceleration = Vector3.new(0, up, 0),
		Size = seq(0, size * 0.5, 0.35, size, 1, size * 1.3), RotSpeed = NumberRange.new(-160, 160), Transparency = seq(0, 0, 0.5, 0.15, 1, 1), Brightness = 5, ZOffset = 0.5 }):Emit(count)
end

-- formas esculpidas para o anel e para a explosão: quem preenche é o VfxMalha, quando a malha chega. Sem ela, valem as fitas e partículas
export type Sculpt = {
	ring: (center: CFrame, color: Color3, from: number, to: number, time: number, width: number) -> boolean,
	dome: (pos: Vector3, color: Color3, radius: number, time: number) -> (),
	boom: (pos: Vector3, color: Color3, radius: number, time: number, hot: Color3?) -> boolean, -- a fumaça da explosão em desenho 2D (VfxDesenho)
	dust: (ground: Vector3, radius: number, tint: Color3) -> boolean, -- e a poeira
	slash: (cf: CFrame, color: Color3, radius: number, width: number, time: number) -> boolean, -- o corte em meia-lua
}
local sculpt: Sculpt? = nil
function Vfx.setSculpt(shapes: Sculpt)
	sculpt = shapes
end

-- Poeira que se espalha rente ao chão
local function dust(ground: Vector3, radius: number, color: Color3)
	local a = at(anchor(CFrame.new(ground + Vector3.new(0, 0.8, 0)), 3.1))
	local tint = soil(ground).color:Lerp(color, 0.55)
	local drawn = sculpt ~= nil and radius >= 4 and sculpt.dust(ground, radius, tint)
	if radius >= 3 and not drawn then -- rolos de poeira desenhados, que correm para fora
		local count = math.ceil(math.clamp(3 + radius * 0.22, 4, 8) * Graphics.Current.Effects)
		local spin = math.random() * 6
		for i = 1, count do
			local angle = spin + i / count * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local size = math.clamp(radius * (0.42 + math.random() * 0.2), 2.4, 15)
			VfxFlip.play("Fumaca", ground + out * radius * 0.3 + Vector3.new(0, size * 0.3, 0), { Size = size, Color = tint:Lerp(WHITE, 0.12), Hot = tint:Lerp(WHITE, 0.5), Life = 0.75 + math.random() * 0.3,
				From = 0.45, Move = out * radius * 0.75 + Vector3.new(0, size * 0.22, 0), Turn = math.random(-14, 14), Lit = true, Delay = math.random() * 0.05 })
		end
	end
	-- duas camadas: a baixa corre rente ao chão, a alta fica flutuando e recebe a luz do cenário
	for order, layer in ipairs({ { 1.1, 2.4, 0.5, 1.3, 2 }, { 0.5, 1.2, 0.85, 3, 5 } }) do
		if drawn and order == 2 then
			break -- com os rolos desenhados, basta um véu baixo
		end
		emitter(a, TEX.smoke, tint:Lerp(WHITE, 0.08 * order), { Lifetime = NumberRange.new(layer[4] * 0.6, layer[4]), Speed = NumberRange.new(radius * layer[1], radius * layer[2]), Drag = 3.4, SpreadAngle = Vector2.new(6 * order, 180),
			EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, layer[5], 0), Size = seq(0, radius * 0.1, 0.3, radius * 0.5 * layer[3], 1, radius * layer[3]),
			RotSpeed = NumberRange.new(-28, 28), Transparency = seq(0, if drawn then 0.7 else 0.35, 0.3, if drawn then 0.8 else 0.6, 1, 1), LightEmission = 0, LightInfluence = 1, WindAffectsDrag = true }):Emit(math.floor((9 + radius * 0.8) * (if drawn then 0.5 else 1)))
	end
end

-- Anel fino de energia: 4 arcos de Beam que crescem juntos. `plane` define a inclinação (padrão: deitado no chão)
local ARC = 0.5523 -- distância dos pontos de controle que faz 4 curvas virarem um círculo
local function ring(center: CFrame, color: Color3, from: number, to: number, time: number, width: number)
	if sculpt and sculpt.ring(center, color, from, to, time, width) then
		return
	end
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
		for order, layer in ipairs({ { width * 5, color, 0.9 }, { width * 2.7, color, 0.76 }, { width * 1.1, vivid(color), 0.42 }, { width * 0.32, core(color), 0 } }) do -- da luz difusa ao fio quase branco
			local w = layer[1] :: number
			local b = beam(host, atts[i], atts[i % 4 + 1], ColorSequence.new(layer[2] :: Color3), w, w, NumberSequence.new(layer[3] :: number))
			b.ZOffset = order * 0.15
			b.LightEmission = 0.9
			b.CurveSize0 = from * ARC
			b.CurveSize1 = from * ARC
			tween(b, time, { CurveSize0 = to * ARC, CurveSize1 = to * ARC }, Enum.EasingStyle.Quart)
			tween(b, time, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end
end

-- Onda de choque: nada de anel transparente. A poeira do próprio chão corre para fora numa parede baixa e densa, riscos da cor
-- do poder vão rente ao solo e, nos golpes fortes (`width` a partir de 0,9), pedaços do chão pulam junto.
local function groundRing(ground: Vector3, color: Color3, radius: number, time: number, width: number)
	local floor = soil(ground)
	local life = math.clamp(time * 1.9, 0.7, 2.2)
	local host = anchor(CFrame.new(ground + Vector3.new(0, math.clamp(radius * 0.05, 0.4, 2.5), 0)), life + 0.1)
	local a = at(host)
	local pale = floor.color:Lerp(Color3.fromRGB(196, 176, 150), 0.45)
	-- com arrasto 3, quem sai a 3,2 raios por segundo para perto da borda: todas juntas formam a frente da onda
	emitter(a, TEX.smoke, pale, { Color = ColorSequence.new(pale:Lerp(BLACK, 0.22), pale:Lerp(WHITE, 0.22)), Lifetime = NumberRange.new(life * 0.6, life), Speed = NumberRange.new(radius * 2.3, radius * 3.2), Drag = 3,
		SpreadAngle = Vector2.new(5, 180), EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, 2.4, 0), Size = seq(0, radius * 0.12, 0.25, radius * 0.36, 1, radius * 0.62), RotSpeed = NumberRange.new(-40, 40),
		Transparency = seq(0, 0, 0.4, 0.12, 0.7, 0.5, 1, 1), LightEmission = 0, LightInfluence = 1, WindAffectsDrag = true }):Emit(math.clamp(math.floor(26 + radius * 0.9), 26, 64))
	emitter(a, TEX.glow, vivid(color), { Color = cooling(color, color), Lifetime = NumberRange.new(0.18, 0.42), Speed = NumberRange.new(radius * 2.4, radius * 5), Drag = 3.4, SpreadAngle = Vector2.new(4, 180), EmissionDirection = Enum.NormalId.Front,
		Size = seq(0, 0.5 + width * 0.7 + radius * 0.012, 1, 0.1), Squash = seq(0, 3, 1, 4), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, Transparency = seq(0, 0, 0.7, 0.1, 1, 1),
		LightEmission = 1, Brightness = 4 }):Emit(math.clamp(math.floor(14 + radius * 0.6), 14, 38))
	if width >= 0.9 then
		debris(ground, radius * 0.45, math.clamp(math.floor(radius * 0.45), 5, 16), math.clamp(radius * 1.3, 14, 44), math.clamp(radius * 0.05, 0.6, 1.7))
	end
end

-- Corte: lua crescente que nasce fina, abre e some
local function slash(cf: CFrame, color: Color3, radius: number, width: number, time: number)
	if sculpt and sculpt.slash(cf, color, radius, width, time) then
		return
	end
	local host = anchor(cf, time + 0.1)
	local HALF = math.rad(72)
	local function point(angle: number): Attachment
		local a = at(host)
		a.CFrame = CFrame.Angles(0, -angle - math.pi / 2, 0) + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		return a
	end
	local a, m, b = point(-HALF), point(0), point(HALF)
	local curve = radius * 4 / 3 * math.tan(HALF / 4)
	for order, layer in ipairs({ { width * 3.8, color, 0.9 }, { width * 2.2, color, 0.74 }, { width * 1.15, vivid(color), 0.3 }, { width * 0.45, core(color), 0 } }) do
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

-- Raio elétrico: canal fino e tortuoso que afina até a ponta, pisca duas vezes e se ramifica, com brilho difuso em volta
-- com a malha pronta, todo raio do jogo é o raio 3D do VfxFaisca (e custa muito menos peças); sem ela, o de feixes abaixo
local realBolt: ((from: Vector3, to: Vector3, color: Color3, width: number, life: number) -> boolean)? = nil
function Vfx.setBolt(fn: (from: Vector3, to: Vector3, color: Color3, width: number, life: number) -> boolean)
	realBolt = fn
end
local function bolt(from: Vector3, to: Vector3, color: Color3, width: number, life: number, branches: number)
	if realBolt and realBolt(from, to, color, width, life) then
		return
	end
	local host = anchor(CFrame.new(from), life + 0.1)
	local dist = (to - from).Magnitude
	local dir = if dist > 0.01 then (to - from) / dist else Vector3.yAxis
	-- caminho: divide ao meio várias vezes, com desvio cada vez menor, como um raio de verdade
	local path = { from, to }
	local sway = dist * 0.13
	for _ = 1, if dist > 26 then 4 elseif dist > 9 then 3 else 2 do
		local finer = { path[1] }
		for i = 2, #path do
			local push = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * sway
			table.insert(finer, (path[i - 1] + path[i]) / 2 + push - dir * push:Dot(dir) * 0.6)
			table.insert(finer, path[i])
		end
		path = finer
		sway *= 0.52
	end
	-- brilho difuso: um só feixe largo, com a textura que já some nas bordas
	local halo = beam(host, at(host), at(host, to - from), ColorSequence.new(color), width * 9, width * 9, NumberSequence.new(0.45), TEX.glow)
	halo.Segments = 1
	tween(halo, life, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

	local n = #path - 1
	local strands: { { b: Beam, w0: number, w1: number } } = {}
	local last = at(host)
	for i = 1, n do
		local p = path[i + 1]
		if i < n and branches > 0 and math.random() < 0.3 then
			branches -= 1
			local aside = Vector3.new(math.random() - 0.5, (math.random() - 0.5) * 0.5, math.random() - 0.5)
			bolt(p, p + (dir * 0.6 + aside * 1.3) * dist * (0.16 + math.random() * 0.16), color, width * 0.42, life * 0.7, 0)
		end
		local nextAtt = at(host, p - from)
		for order, layer in ipairs({ { 0.8, color }, { 0.34, core(color) } }) do
			local w = math.max(width * (layer[1] :: number), 0.05)
			local w0, w1 = w * (1 - 0.55 * (i - 1) / n), w * (1 - 0.55 * i / n)
			local b = beam(host, last, nextAtt, ColorSequence.new(layer[2] :: Color3), w0, w1, NumberSequence.new(if order == 1 then 0.25 else 0))
			b.Segments = 1
			b.ZOffset = order * 0.1
			table.insert(strands, { b = b, w0 = w0, w1 = w1 })
		end
		last = nextAtt
	end
	local function strength(k: number)
		for _, s in ipairs(strands) do
			s.b.Width0, s.b.Width1 = s.w0 * k, s.w1 * k
		end
	end
	task.delay(life * 0.22, strength, 0.25)
	task.delay(life * 0.34, function()
		strength(1)
		for _, s in ipairs(strands) do
			tween(s.b, life * 0.62, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end)
end

-- Pedras arrancadas do chão, em círculo
local function rocks(ground: Vector3, radius: number, count: number, size: number)
	local floor = soil(ground)
	for i = 1, math.ceil(count * 0.6) do
		local a = (i + math.random() * 0.8) / math.ceil(count * 0.6) * math.pi * 2
		local s = size * (0.45 + math.random() ^ 2 * 1.3)
		local spot = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * (0.8 + math.random() * 0.4)
		local lean = CFrame.new(spot) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -0.35 - math.random() * 0.6) * CFrame.Angles(math.random() * 0.6, math.random() * 3, 0)
		local rock = solid(Enum.PartType.Block, floor.material, floor.color:Lerp(BLACK, 0.15 + math.random() * 0.25), Vector3.new(s * 1.5, s * 1.1, s * (0.5 + math.random() * 0.5)), lean - Vector3.new(0, s * 1.5, 0), 3.1)
		tween(rock, 0.14 + math.random() * 0.1, { CFrame = lean }, Enum.EasingStyle.Quart)
		task.delay(2.1 + math.random() * 0.3, function()
			tween(rock, 0.6, { CFrame = lean - Vector3.new(0, s * 2, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
	debris(ground, radius, math.ceil(count * 0.7), 14 + size * 9, size * 0.42)
end

-- Rachaduras brilhantes no chão. `rim` = só em volta (o meio é um buraco)
local function cracks(ground: Vector3, radius: number, color: Color3, count: number, life: number, rim: boolean?)
	local burnt = soil(ground).color:Lerp(BLACK, 0.72)
	if #clefts == 3 then -- fenda esculpida: abre do centro para fora, com o calor no fundo que esfria e se apaga
		local pair = clefts[if rim then 3 else math.random(2)]
		local turn = CFrame.new(ground) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
		for order, piece in ipairs({ pair.dark, pair.hot }) do
			local lift = 0.08 + order * 0.05
			local flat = Vector3.new(piece.center.X, 0, piece.center.Z)
			local full = Vector3.new(piece.size.X * radius, 0.08, piece.size.Z * radius)
			local start = if rim then 0.75 else 0.08
			local p = carved(piece, if order == 1 then Enum.Material.Slate else Enum.Material.Neon, if order == 1 then burnt else core(color), Vector3.new(full.X * start, 0.08, full.Z * start), turn * CFrame.new(flat * radius * start + Vector3.new(0, lift, 0)), life + 1.4)
			tween(p, 0.16, { Size = full, CFrame = turn * CFrame.new(flat * radius + Vector3.new(0, lift, 0)) }, Enum.EasingStyle.Quart)
			if order == 1 then
				task.delay(life + 0.6, tween, p, 0.7, { Transparency = 1 })
			else
				tween(p, life * 0.35, { Color = color })
				task.delay(life * 0.35, tween, p, life * 0.65, { Color = burnt, Transparency = 0.6 })
				task.delay(life, tween, p, 0.2, { Transparency = 1 })
			end
		end
		return
	end
	for i = 1, count do
		local a = (i + math.random() * 0.7) / count * math.pi * 2
		local p = ground + Vector3.new(0, 0.12, 0)
		local reach = 0.6 + math.random() * 0.6
		for step = 1, 5 do
			a += (math.random() - 0.5) * 1.1
			local len = radius / 5 * reach * (0.7 + math.random() * 0.6)
			local q = p + Vector3.new(math.cos(a), 0, math.sin(a)) * len
			local w = 0.62 - step * 0.1
			local spot = CFrame.lookAt((p + q) / 2, q)
			-- fenda escura com o calor no fundo, que esfria aos poucos
			local gap = solid(Enum.PartType.Block, Enum.Material.Slate, burnt, Vector3.new(w * 2.1, 0.08, len * 1.08), spot, life + 1.3)
			local heat = solid(Enum.PartType.Block, Enum.Material.Neon, core(color), Vector3.new(w * 0.8, 0.14, len * 1.04), spot, life + 0.1)
			tween(heat, life * 0.35, { Color = color })
			task.delay(life * 0.35, function()
				tween(heat, life * 0.6, { Color = color:Lerp(BLACK, 0.75), Size = Vector3.new(0.02, 0.14, len) })
			end)
			task.delay(life + 0.6, function()
				tween(gap, 0.7, { Transparency = 1 })
			end)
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
	for i = 1, count do
		local a = (i + math.random() * 0.8) / count * math.pi * 2
		local y = low + (1 - low) * math.random()
		local flat = math.sqrt(math.max(0, 1 - y * y))
		local dir = Vector3.new(math.cos(a) * flat, y, math.sin(a) * flat)
		local len = length * (0.35 + math.random() ^ 2 * 0.9)
		local root, tip = at(host, dir * len * 0.04), at(host, dir * len * 0.1)
		tween(tip, time * 0.3, { Position = dir * len }, Enum.EasingStyle.Quart)
		tween(root, time, { Position = dir * len * 0.7 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In) -- a luz se solta do centro e apaga
		for order, layer in ipairs({ { 1.5, color, 0.8 }, { 0.62, color, 0.25 }, { 0.2, core(color), 0 } }) do
			local w = width * (layer[1] :: number)
			local b = beam(host, root, tip, ColorSequence.new(layer[2] :: Color3), w, 0, NumberSequence.new(layer[3] :: number, 1))
			b.Segments = 1
			b.ZOffset = order * 0.1
			b.LightEmission = 0.8
			tween(b, time * 0.9, { Width0 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end
	sparks(pos, color, math.ceil(count * 1.6), length * 5)
end

-- Língua de fogo: nasce no chão, sobe curvada, balança e se solta. `lean` = para onde a ponta tomba
local function tongue(base: Vector3, height: number, lean: Vector3, color: Color3, hot: Color3, width: number, life: number)
	local host = anchor(CFrame.new(base), life + 2, Vector3.new(width * 0.5, 0.2, width * 0.5))
	local rise = height * 2.1
	local shared = { SpreadAngle = Vector2.new(9, 9), EmissionDirection = Enum.NormalId.Top, Acceleration = lean * 3 + Vector3.new(0, height * 0.6, 0), Drag = 0.8 }
	local function flame(texture: string, props: { [string]: any }): ParticleEmitter
		for k, v in pairs(shared) do
			props[k] = props[k] or v
		end
		return emitter(host, texture, color, props)
	end
	-- corpo: rolos de fogo que nascem na cor quente e esfriam; em volta, labaredas pequenas que se soltam
	local heat = ColorSequence.new(hot:Lerp(color, 0.35), color)
	local body = flame(TEX.fireball, { Color = heat, Rate = 20, Lifetime = NumberRange.new(0.32, 0.55), Speed = NumberRange.new(rise * 0.45, rise * 0.9), RotSpeed = NumberRange.new(-60, 60),
		Size = seq(0, width * 0.8, 0.3, width * 1.7, 1, width * 0.8), Transparency = seq(0, 0.05, 0.6, 0.15, 1, 1) })
	local licks = flame(TEX.flame, { Color = heat, Rate = 24, Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(rise * 0.6, rise * 1.1), RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(-25, 25), Size = seq(0, width * 0.5, 0.3, width * 0.9, 1, 0), Transparency = seq(0, 0.05, 0.7, 0.15, 1, 1), ZOffset = 0.4 })
	local soot = flame(TEX.smoke, { Color = ColorSequence.new(Color3.fromRGB(58, 54, 56):Lerp(color, 0.1), Color3.fromRGB(120, 116, 118)), Rate = 5, Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(rise * 0.5, rise * 0.7),
		RotSpeed = NumberRange.new(-30, 30), Size = seq(0, width * 0.4, 0.3, width * 1.2, 1, width * 2.6), Transparency = seq(0, 1, 0.25, 0.72, 1, 1), LightEmission = 0, LightInfluence = 1, ZOffset = -1, WindAffectsDrag = true })
	body:Emit(3)
	licks:Emit(2)
	task.delay(life * 0.65, function()
		body.Enabled, licks.Enabled = false, false
		task.wait(life * 0.2)
		soot.Enabled = false
	end)
end

-- Fogaréu: chamas que sobem de uma área redonda por `life` segundos (o corpo dos golpes de fogo)
local function blaze(ground: Vector3, radius: number, height: number, color: Color3, hot: Color3, life: number)
	local host = anchor(CFrame.new(ground + Vector3.new(0, height * 0.08, 0)), life + 1.2, Vector3.new(radius * 1.3, 0.3, radius * 1.3))
	local heat = ColorSequence.new(hot:Lerp(color, 0.35), color)
	local wide = math.clamp(math.max(radius * 0.8, height * 0.35), 2, 26)
	local list = {
		emitter(host, TEX.fireball, color, { Color = heat, Rate = 26, Lifetime = NumberRange.new(0.4, 0.65), Speed = NumberRange.new(height * 0.7, height * 1.5), SpreadAngle = Vector2.new(9, 9), EmissionDirection = Enum.NormalId.Top, Drag = 0.6,
			Size = seq(0, wide * 0.6, 0.3, wide, 1, wide * 0.5), RotSpeed = NumberRange.new(-40, 40), Transparency = seq(0, 0.05, 0.65, 0.15, 1, 1) }),
		emitter(host, TEX.flame, color, { Color = heat, Rate = 40, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(height * 0.9, height * 1.8), SpreadAngle = Vector2.new(14, 14), EmissionDirection = Enum.NormalId.Top, Drag = 0.6,
			Size = seq(0, wide * 0.3, 0.3, wide * 0.42, 1, 0), RotSpeed = NumberRange.new(-90, 90), Transparency = seq(0, 0, 0.7, 0.1, 1, 1), ZOffset = 0.5 }),
	}
	list[1]:Emit(5)
	list[2]:Emit(8)
	task.delay(life, function()
		for _, e in ipairs(list) do
			e.Enabled = false
		end
	end)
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
		for order, layer in ipairs({ { 2.6, ink(color), 0.76 }, { 1.7, color, 0 }, { 0.65, core(color), 0 } }) do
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
	for order, layer in ipairs({ { 2.6, color, 0.88 }, { 1.55, ink(color), 0.76 }, { 1.1, color, 0 }, { 0.42, core(color), 0 } }) do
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

-- Onda de luz: massa de energia que estoura do miolo branco para fora e se rasga em chamas. Não existe bola nenhuma aqui:
-- são camadas de luz que somam com o fundo, mais uma luz real que varre o cenário.
local function dome(pos: Vector3, color: Color3, radius: number, time: number)
	local host = anchor(CFrame.new(pos), time * 2 + 0.6)
	local a = at(host)
	local strong = vivid(color)
	-- corpo da explosão: tufos em desenho 2D na cor do poder; sem a malha, fumaça cheia que escurece ao se abrir
	local drawn = sculpt ~= nil and sculpt.boom(pos, strong, radius, time)
	if not drawn then emitter(a, TEX.smoke, strong, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, color:Lerp(WHITE, 0.6)), ColorSequenceKeypoint.new(0.35, strong), ColorSequenceKeypoint.new(1, strong:Lerp(BLACK, 0.72)) }),
		Lifetime = NumberRange.new(time * 0.8, time * 1.7), Speed = NumberRange.new(radius * 0.8, radius * 3.2), Drag = 4.5, Size = seq(0, radius * 0.3, 0.3, radius * 0.75, 1, radius), RotSpeed = NumberRange.new(-60, 60),
		Transparency = seq(0, 0, 0.45, 0.12, 1, 1), LightEmission = 0.25, Brightness = 2 }):Emit(math.clamp(math.ceil(radius * 0.7), 8, 18)) end
	emitter(a, TEX.glow, WHITE, { Lifetime = NumberRange.new(time * 0.5), Speed = NumberRange.new(0), Size = seq(0, radius * 0.5, 0.15, radius * 1.25, 1, 0), Transparency = seq(0, 0, 0.5, 0.1, 1, 1),
		LightEmission = 1, Brightness = 6, ZOffset = 1 }):Emit(2)
	-- línguas de energia abrindo em todas as direções
	emitter(a, TEX.energy, color, { Color = ColorSequence.new(color:Lerp(WHITE, 0.75), strong), Lifetime = NumberRange.new(time * 0.45, time * 1.1), Speed = NumberRange.new(radius * 1.6, radius * 5.4), Drag = 5,
		Size = seq(0, radius * 0.25, 0.25, radius * 0.75, 1, radius * 0.95), RotSpeed = NumberRange.new(-160, 160), Transparency = seq(0, 0, 0.35, 0.3, 1, 1), Brightness = 5, ZOffset = 0.5 }):Emit(if drawn then 5 else math.clamp(math.ceil(radius * 0.9), 10, 26))
	-- frente da onda: riscos finos saindo juntos
	emitter(a, TEX.glow, color:Lerp(WHITE, 0.5), { Lifetime = NumberRange.new(time * 0.35, time * 0.7), Speed = NumberRange.new(radius * 4.6, radius * 6), Drag = 4, Size = seq(0, radius * 0.1, 1, 0), Squash = seq(0, 5, 1, 7),
		Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, Transparency = seq(0, 0, 0.7, 0.2, 1, 1), LightEmission = 1, Brightness = 5, ZOffset = 0.6 }):Emit(28)
	light(host, color, radius * 3.2, time)
	if sculpt then
		sculpt.dome(pos, color, radius, time)
	end
end

-- Marca queimada que fica no chão um instante depois do golpe
local function scorch(ground: Vector3, radius: number, life: number)
	local a = at(anchor(CFrame.new(ground + Vector3.new(0, 0.14, 0)), life + 0.4))
	-- manchas de fuligem deitadas no chão, umas sobre as outras: borda irregular, como terra queimada de verdade
	for order, layer in ipairs({ { 2.5, 0.35, 3 }, { 1.6, 0.25, 3 }, { 0.8, 0.15, 2 } }) do
		emitter(a, TEX.smoke, Color3.fromRGB(20, 16, 16), { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.new(0, 0), EmissionDirection = Enum.NormalId.Top,
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Size = seq(0, radius * layer[1] * 0.6, 0.06, radius * layer[1], 1, radius * layer[1]),
			Transparency = seq(0, 0.6, 0.06, layer[2], 0.6, layer[2] + 0.1, 1, 1), LightEmission = 0, LightInfluence = 1, ZOffset = order * 0.02 }):Emit(layer[3])
	end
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
		for order, layer in ipairs({ { width * 2.4, ink(color), 0.76 }, { width * 1.5, color, 0 }, { width * 0.5, core(color), 0 } }) do
			local w = layer[1] :: number
			local b = beam(host, atts[i], atts[i % 4 + 1], ColorSequence.new(layer[2] :: Color3), w, w, NumberSequence.new(layer[3] :: number))
			b.CurveSize0, b.CurveSize1, b.ZOffset = radius * ARC, radius * ARC, order * 0.1
		end
	end
end

-- Nuvens de explosão: fumaça colorida em três camadas (contorno escuro, cor do poder e miolo quente)
local function puffs(center: Vector3, spread: number, size: number, hot: Color3, color: Color3, count: number, life: number)
	-- a fumaça em desenho 2D fica por trás; as chamas do arquivo do dono vão por cima, em menor número
	local drawn = sculpt ~= nil and sculpt.boom(center + Vector3.new(0, size * 0.35, 0), color, math.clamp(spread * 0.7 + size * 0.7, 1.5, 34), life, hot)
	local a = at(anchor(CFrame.new(center + Vector3.new(0, size * 0.35, 0)), life * 2.6 + 0.5))
	-- fumaça: recebe a luz do cenário, sobe e se desfaz bem depois do clarão
	if not drawn then
		smoke(a, spread, size, math.ceil(count * 1.2), life * 2.4, Color3.fromRGB(74, 70, 72):Lerp(color, 0.12))
	end
	-- bola de fogo: rolos de chama, um grande no meio e os outros se abrindo em volta
	local heat = ColorSequence.new(hot:Lerp(color, 0.4), color)
	local function roll(many: number, wide: number, reach: number, front: number)
		emitter(a, TEX.fireball, color, { Color = heat, Lifetime = NumberRange.new(life * 0.7, life), Speed = NumberRange.new(reach, reach * 3.4), Drag = 5, SpreadAngle = Vector2.new(80, 180), EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.new(0, size * 2, 0), Size = seq(0, wide * 0.55, 0.25, wide, 1, wide * 1.15), RotSpeed = NumberRange.new(-30, 30), Transparency = seq(0, 0, 0.7, 0.05, 1, 1), ZOffset = front }):Emit(many)
	end
	local rich = Graphics.Current.Effects
	roll(if drawn then 1 else 2, math.min(size * (if drawn then 2.6 else 4.2), 46), spread * 0.1, 0.4)
	roll(math.ceil(math.clamp(count * 0.5, 4, 8) * rich * (if drawn then 0.5 else 1)), math.min(size * 2.6, 34), spread * 1.3, 0.6)
	emitter(a, TEX.flame, color, { Color = heat, Lifetime = NumberRange.new(life * 0.5, life * 1.1), Speed = NumberRange.new(spread * 1.6, spread * 5), Drag = 4, SpreadAngle = Vector2.new(80, 180), EmissionDirection = Enum.NormalId.Top,
		Size = seq(0, size * 0.3, 0.3, size * 0.55, 1, 0), RotSpeed = NumberRange.new(-90, 90), Transparency = seq(0, 0, 0.7, 0.1, 1, 1), ZOffset = 0.8 }):Emit(math.ceil(count * rich))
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
-- ESPÍRITOS: cada poder chama uma figura feita de luz (dragão, falcão, katana, garras, meteoro, galáxia)
--------------------------------------------------------------------------------
-- Ponta presa em `host` (anda e gira com ele): larga em `a`, fina em `b`, curvada por `bend`
local function spike(host: BasePart, a: Vector3, b: Vector3, width: number, color: Color3, bend: Vector3?, fadeAt: number?, z: number?): { Beam }
	local from, to = at(host), at(host)
	local dir = b - a
	local curve = bend or Vector3.zero
	from.CFrame = xAlong(a, dir + curve * 2)
	to.CFrame = xAlong(b, dir - curve * 2)
	local beams = {}
	for order, layer in ipairs({ { 1.5, ink(color), 0.76 }, { 1.05, color, 0 }, { 0.42, core(color), 0 } }) do
		local e = beam(host, from, to, ColorSequence.new(layer[2] :: Color3), width * (layer[1] :: number), 0, NumberSequence.new(layer[3] :: number))
		e.Segments = if bend then 8 else 1
		e.CurveSize0, e.CurveSize1 = dir.Magnitude / 3, dir.Magnitude / 3
		e.ZOffset = order * 0.1 + (z or 0)
		table.insert(beams, e)
		if fadeAt then
			task.delay(fadeAt, function()
				tween(e, 0.3, { Width0 = 0 })
			end)
		end
	end
	return beams
end

-- Cabeça de dragão de energia, olhando para -Z do `host`
local function dragonHead(host: BasePart, k: number, c: Color3, hot: Color3, fadeAt: number)
	local V = Vector3.new
	spike(host, V(0, 0.5, 1.2) * k, V(0, 0.5, -3.2) * k, 1.9 * k, c, V(0, 0.5, 0) * k, fadeAt, 1) -- focinho
	spike(host, V(0, -0.5, 1) * k, V(0, -1.5, -2.3) * k, 1 * k, c, V(0, -0.5, 0) * k, fadeAt, 0.8) -- queixo aberto
	for sx = -1, 1, 2 do
		spike(host, V(sx * 0.5, 1.1, 0.6) * k, V(sx * 1.7, 2.9, 4) * k, 0.6 * k, hot, V(0, 0.9, 0) * k, fadeAt, 1.2) -- chifre
		spike(host, V(sx * 0.4, 0.2, -2.4) * k, V(sx * 2.6, -0.6, 1.8) * k, 0.2 * k, hot, V(sx * 1.4, 0, 0) * k, fadeAt, 1.4) -- bigode
		spike(host, V(sx * 0.62, 1.05, 0.2) * k, V(sx * 0.42, 0.9, -1.1) * k, 0.42 * k, WHITE, nil, fadeAt, 2.4) -- olho
		for i = 0, 2 do -- juba
			spike(host, V(sx * 0.5, 0.6 - i * 0.6, 1) * k, V(sx * (1.5 + i * 0.3), 1.6 - i * 1.5, 4.4) * k, 0.95 * k, if i == 1 then hot else c, V(sx * 0.6, 0, 0) * k, fadeAt, 0.4)
		end
	end
end

-- Dragão-serpente que percorre `path` em `time` segundos: a cabeça vai na frente e o corpo se desenha atrás
local function serpent(path: { Vector3 }, time: number, width: number, headSize: number, c: Color3, hot: Color3, hold: number)
	local n = #path
	local stepTime = time / (n - 1)
	local head = anchor(CFrame.lookAt(path[1], path[2]), time + 0.6)
	dragonHead(head, headSize, c, hot, time + 0.15)
	light(head, c, 40, time + 0.5)
	local body = anchor(CFrame.new(path[1]), time + hold + 0.8)
	local function tangent(i: number): Vector3
		return (path[math.min(n, i + 1)] - path[math.max(1, i - 1)]) / 2
	end
	local last: Attachment? = nil
	for i, p in ipairs(path) do
		local a = at(body)
		a.CFrame = xAlong(p - path[1], tangent(i))
		local previous = last
		last = a
		if i > 1 and previous then
			task.delay((i - 2) * stepTime, function()
				tween(head, stepTime, { CFrame = CFrame.lookAt(p, p + tangent(i)) }, Enum.EasingStyle.Linear)
				local w0 = width * math.min(1, 0.35 + (i - 1) / n)
				local w1 = width * math.min(1, 0.35 + i / n)
				for order, layer in ipairs({ { 1.45, ink(c), 0.76 }, { 1.1, c, 0 }, { 0.6, hot, 0 }, { 0.22, core(hot), 0 } }) do
					local k = layer[1] :: number
					local e = beam(body, previous, a, ColorSequence.new(layer[2] :: Color3), 0, 0, NumberSequence.new(layer[3] :: number))
					e.CurveSize0, e.CurveSize1 = tangent(i - 1).Magnitude / 3, tangent(i).Magnitude / 3
					e.Segments, e.ZOffset = 6, order * 0.1
					tween(e, stepTime * 2, { Width0 = w0 * k, Width1 = w1 * k })
					task.delay(hold, function()
						tween(e, 0.35, { Width0 = 0, Width1 = 0 })
					end)
				end
				if i % 2 == 0 then -- barbatanas de fogo nas costas
					local back = -tangent(i).Unit
					tongue(p, width * 1.5, (back + Vector3.new(0, 0.3, 0)) * width * 1.3, c, hot, width * 0.7, 0.5)
				end
			end)
		end
	end
end

-- Falcão de ki: as asas se abrem enquanto voa
local function falcon(from: CFrame, distance: number, time: number, k: number, c: Color3, hold: number)
	local V = Vector3.new
	local host = anchor(from, time + hold + 0.4)
	local gone = time + hold
	spike(host, V(0, 0, 1.4) * k, V(0, 0, -3) * k, 1.6 * k, c, nil, gone, 1.2) -- cabeça e bico
	spike(host, V(0, 0, -0.6) * k, V(0, -0.2, 4.6) * k, 1.5 * k, c, nil, gone, 0.6) -- corpo
	for sx = -1, 1, 2 do
		spike(host, V(sx * 0.35, 0.35, -1) * k, V(sx * 0.2, 0.25, -1.9) * k, 0.3 * k, WHITE, nil, gone, 2.4) -- olho
		spike(host, V(0, 0, 3.4) * k, V(sx * 1.4, 0, 6.6) * k, 0.8 * k, c, nil, gone, 0.4) -- cauda
		for i = 0, 5 do -- penas
			local spread = i / 5
			local open = V(sx * (5.6 - spread * 3.2), 6.2 - spread * 5.4, 1.2 + spread * 4) * k
			for _, b in ipairs(spike(host, V(sx * (0.3 + spread * 1.3), 0.2 + spread * 0.7, -0.5) * k, open, (1 - spread * 0.25) * k, c, V(sx * 0.7, 0.2, -0.5) * k, gone, 0.8 - spread * 0.4)) do
				local tip = b.Attachment1 :: Attachment
				tip.Position = open * 0.65
				tween(tip, time * 0.7, { Position = open }, Enum.EasingStyle.Back)
			end
		end
	end
	tween(host, time, { CFrame = from * CFrame.new(0, 0, -distance) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end

-- Katana gigante que cai do céu e fica cravada no chão
local function katana(ground: Vector3, height: number, c: Color3, second: Color3, fall: number, hold: number, yaw: number)
	local V = Vector3.new
	local stuck = CFrame.new(ground) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, 0.12)
	local host = anchor(stuck + V(0, height * 1.6, 0), fall + hold + 0.5)
	local gone = fall + hold
	-- lâmina e cabo têm a mesma largura do começo ao fim; só a ponta afina
	for _, piece in ipairs({ { 0.72, 0.16, 0.05, second, 1 }, { 0.74, 0.98, 0.034, c, 0.8 } }) do
		for _, e in ipairs(spike(host, V(0, height * (piece[1] :: number), 0), V(0, height * (piece[2] :: number), 0), height * (piece[3] :: number), piece[4] :: Color3, nil, gone, piece[5] :: number)) do
			e.Width1 = e.Width0
			task.delay(gone, function()
				tween(e, 0.3, { Width1 = 0 })
			end)
		end
	end
	spike(host, V(0, height * 0.165, 0), V(height * 0.02, -height * 0.05, 0), height * 0.05, second, nil, gone, 1)
	for sx = -1, 1, 2 do -- guarda
		spike(host, V(0, height * 0.72, 0), V(sx * height * 0.1, height * 0.73, 0), height * 0.045, c, nil, gone, 1.6)
		spike(host, V(0, height * 0.72, 0), V(0, height * 0.73, sx * height * 0.1), height * 0.045, c, nil, gone, 1.6)
	end
	tween(host, fall, { CFrame = stuck }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end

-- Garras demoníacas: saem do chão em roda e fecham para dentro
local function claws(ground: Vector3, radius: number, height: number, count: number, c: Color3, hot: Color3, life: number)
	for i = 1, count do
		local a = i / count * math.pi * 2 + 0.3
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local host = anchor(CFrame.new(ground + out * radius - Vector3.new(0, height, 0)), life + 0.4)
		spike(host, Vector3.new(0, -1, 0), Vector3.new(0, height, 0) - out * radius * 0.62, height * 0.3, if i % 2 == 0 then hot else c, out * height * 0.32, life, 0.6)
		tween(host, 0.22, { CFrame = CFrame.new(ground + out * radius) }, Enum.EasingStyle.Back)
		task.delay(life * 0.55, function() -- fecham
			tween(host, 0.18, { CFrame = CFrame.new(ground + out * radius * 0.72) * CFrame.fromAxisAngle(Vector3.new(-out.Z, 0, out.X), 0.35) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end

-- Meteoro em chamas caindo de `from` até `to`
local function meteor(from: Vector3, to: Vector3, size: number, c: Color3, hot: Color3, time: number)
	local cf = CFrame.lookAt(from, to)
	local rock = solid(Enum.PartType.Ball, Enum.Material.Slate, Color3.fromRGB(58, 26, 30), Vector3.one * size, cf, time + 0.05)
	local host = anchor(cf, time + 0.35)
	for i = 0, 9 do -- cauda de fogo
		local a = i / 10 * math.pi * 2
		local side = Vector3.new(math.cos(a), math.sin(a), 0) * size
		spike(host, side * 0.3 + Vector3.new(0, 0, -size * 0.2), side * (0.5 + (i % 3) * 0.25) + Vector3.new(0, 0, size * (2.4 + (i % 4) * 0.7)), size * 0.75, if i % 3 == 0 then hot else c, side * 0.25, time, if i % 2 == 0 then -0.5 else 0.5)
	end
	spike(host, Vector3.new(0, 0, -size * 0.3), Vector3.new(0, 0, size * 5), size * 1.3, hot, nil, time, -0.8)
	halo(host, CFrame.new(0, 0, -size * 0.35) * CFrame.Angles(math.rad(90), 0, 0), hot, size * 0.75, size * 0.07)
	light(host, c, 60, time + 0.3)
	local fall = to - from
	tween(rock, time, { CFrame = cf * CFrame.Angles(2, 1, 0) + fall }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(host, time, { CFrame = cf + fall }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end

-- Galáxia: braços em espiral que giram em volta do centro
local function galaxy(center: Vector3, radius: number, c: Color3, second: Color3, life: number, tilt: CFrame)
	local base = CFrame.new(center) * tilt
	local host = anchor(base, life + 0.4)
	for arm = 0, 3 do
		local color = if arm % 2 == 0 then c else second
		local points = {}
		for i = 0, 4 do
			local t = i / 4
			local a = arm * math.pi / 2 + t * 2.7
			local p = Vector3.new(math.cos(a), 0, math.sin(a)) * radius * (0.14 + t * 0.86)
			local outward = Vector3.new(math.cos(a), 0, math.sin(a)) * 0.86 * radius + Vector3.new(-math.sin(a), 0, math.cos(a)) * 2.7 * radius * (0.14 + t * 0.86)
			local att = at(host)
			att.CFrame = xAlong(p, outward)
			points[i + 1] = { att, outward.Magnitude / 12 } :: any
		end
		for i = 1, 4 do
			local w0, w1 = radius * 0.2 * (1 - (i - 1) / 4), radius * 0.2 * (1 - i / 4)
			for order, layer in ipairs({ { 1.9, color, 0.6 }, { 1.2, ink(color), 0.76 }, { 0.85, color, 0 }, { 0.3, core(color), 0 } }) do
				local k = layer[1] :: number
				local e = beam(host, points[i][1], points[i + 1][1], ColorSequence.new(layer[2] :: Color3), 0, 0, NumberSequence.new(layer[3] :: number))
				e.CurveSize0, e.CurveSize1, e.Segments, e.ZOffset = points[i][2], points[i + 1][2], 8, order * 0.08 - 0.5
				tween(e, 0.25, { Width0 = w0 * k, Width1 = w1 * k })
				task.delay(life, function()
					tween(e, 0.3, { Width0 = 0, Width1 = 0 })
				end)
			end
		end
	end
	emitter(at(host), TEX.star, core(second), { Lifetime = NumberRange.new(life * 0.6, life), Speed = NumberRange.new(radius * 0.6, radius * 2), Drag = 3, SpreadAngle = Vector2.new(6, 180),
		EmissionDirection = Enum.NormalId.Front, Size = seq(0, 0, 0.2, radius * 0.07, 1, 0), RotSpeed = NumberRange.new(-120, 120), Transparency = seq(0, 0, 1, 0.3), Brightness = 3 }):Emit(40)
	tween(host, life + 0.3, { CFrame = base * CFrame.Angles(0, -3, 0) }, Enum.EasingStyle.Sine)
end

-- Círculos mágicos empilhados no céu, por onde o raio desce
local function skySigils(ground: Vector3, c: Color3, second: Color3, radius: number, life: number)
	for i = 0, 2 do
		task.delay(i * 0.06, function()
			sigil(ground + Vector3.new(0, 44 - i * 11, 0), if i == 1 then second else c, if i == 1 then c else second, radius * (1 - i * 0.24), life - i * 0.06)
		end)
	end
end

-- Resto de calor: brasas e fumaça fina que sobem do lugar do golpe
local function afterglow(ground: Vector3, radius: number, c: Color3, hot: Color3)
	local a = at(anchor(CFrame.new(ground + Vector3.new(0, 0.5, 0)), 3))
	local flat = { SpreadAngle = Vector2.new(0, 180), EmissionDirection = Enum.NormalId.Front, Drag = 2.5 }
	for order, spec in ipairs({ { TEX.star, hot, 26, 0.75, 9 }, { TEX.smoke, ink(c), 8, radius * 0.3, 4 } }) do
		local e = emitter(a, spec[1] :: string, spec[2] :: Color3, flat)
		local size = spec[4] :: number
		e.Lifetime, e.Speed = NumberRange.new(1.2, 2.3), NumberRange.new(radius * 0.4, radius * 2.4)
		e.Acceleration = Vector3.new(0, spec[5] :: number, 0)
		e.Size = if order == 1 then seq(0, size, 0.7, size * 0.7, 1, 0) else seq(0, size * 0.4, 1, size * 1.5)
		e.Transparency = if order == 1 then seq(0, 0, 1, 0.3) else seq(0, 1, 0.25, 0.6, 1, 1)
		e.Brightness = if order == 1 then 3 else 1
		e:Emit(spec[3] :: number)
	end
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
	falcon(CFrame.lookAt(pos, pos + Vector3.new(0, 1, 0.35)), 17, 0.5, 2, c, 0.1) -- o falcão sobe do centro
end

-- Labareda Azul: duas rodas de chamas que se abrem e uma fogueira no meio
SKILL.ChamaAzul = function(pos, ground, power)
	local R, c, hot = power.SkillRadius, power.AuraColor, power.SecondaryColor
	flash(pos, c, 5)
	for k = 0, 1 do -- dois dragões sobem em espiral
		local path = {}
		for i = 0, 11 do
			local a = k * math.pi + i * 0.62
			local r = R * (0.62 - i * 0.022)
			path[i + 1] = ground + Vector3.new(math.cos(a) * r, 1 + i * 1.9, math.sin(a) * r)
		end
		serpent(path, 0.5, 2.4, 1.25, if k == 0 then c else hot, if k == 0 then hot else core(hot), 0.4)
	end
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
	skySigils(ground, c, gold, R * 0.8, 0.8)
	bolt(ground + Vector3.new(4, 46, 3), ground, c, 1.3, 0.5, 4)
	flash(ground + Vector3.new(0, 1.5, 0), c, 7)
	pack("Raio", ground + Vector3.new(0, 0.3, 0), { Scale = R / 8.5, Color = c, Hot = gold })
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
	for i = 1, 6 do -- katanas caem em volta
		task.delay(0.1 + i * 0.035, function()
			local a = i / 6 * math.pi * 2
			local foot = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * R * 0.8
			katana(foot, 11, c, second, 0.14, 0.55, -a)
			task.delay(0.14, function()
				burst(foot, second, 5, 3.5, 0.45, 0.3, 0.05)
			end)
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
	claws(ground, R * 0.95, 17, 7, c, hot, 0.75)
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
	galaxy(center, R * 0.95, c, second, 0.75, CFrame.Angles(0.28, 0, 0.14))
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
				for order, layer in ipairs({ { 1.8, ink(h == 0 and s.second or s.c), 0.76 }, { 1.1, h == 0 and s.second or s.c, 0 } }) do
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
	ray(s, { { 2.1, s.second, 0.88 }, { 1.6, ink(s.second), 0.76 }, { 1.4, s.second, 0 }, { 0.95, s.second:Lerp(WHITE, 0.45), 0 }, { 0.5, core(s.second), 0 }, { 1.5, s.second, 0, TEX.energy } }, 0.5)
	helix(s, s.W * 0.95, 0.45, 0.7)
	falcon(s.face + Vector3.new(0, s.W * 0.75, 0), s.L, 0.34, s.W * 0.26, s.second, 0.3) -- falcão de ki abre caminho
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
	local path = {}
	for i = 0, 13 do -- corre ondulando pelo caminho
		local t = i / 13
		local wave = math.sin(t * 7)
		path[i + 1] = s.start + s.dir * s.L * t + s.side * wave * s.W * 0.55 + Vector3.new(0, 3 + math.cos(t * 9) * 2.5, 0)
	end
	for i = 1, 10 do -- e sobe enrolado no tornado
		local a = i * 0.75
		path[14 + i] = s.start + s.dir * s.L + (s.dir * math.cos(a) + s.side * math.sin(a)) * s.W * 0.85 + Vector3.new(0, 3 + i * 3.1, 0)
	end
	serpent(path, 0.62, s.W * 0.42, s.W * 0.24, s.c, s.second, 0.5)
	along(s, 4.2, 0.32, function(d, i)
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
		pack("Tornado", base, { Scale = s.W / 5, Color = s.c, Hot = s.second, Life = 1.2 })
		pack("Explosao", base + Vector3.new(0, s.W * 0.6, 0), { Scale = s.W / 8, Color = s.c, Hot = s.second })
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
	for order, layer in ipairs({ { 0.92, ink(s.c), 0.76 }, { 0.66, s.c, 0 }, { 0.28, core(s.c), 0 } }) do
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
	skySigils(s.ground + s.dir * s.L, s.c, s.second, s.W * 2.2, 1.15)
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
	local torn = gash(s.ground + Vector3.new(0, 0.1, 0), s.dir, s.L, 2.4, soil(s.ground).color:Lerp(BLACK, 0.75), core(s.second), s.second:Lerp(BLACK, 0.8), 1.9, FLY)
	local line = solid(Enum.PartType.Block, Enum.Material.Neon, s.second, Vector3.new(0.9, 0.14, 1), CFrame.lookAt(s.ground, s.ground + s.dir) + Vector3.new(0, 0.2, 0), 1.7)
	line.Transparency = if torn then 1 else 0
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
		local base = s.ground + s.dir * s.L
		katana(base, 46, s.c, s.second, 0.2, 0.75, math.atan2(-s.dir.Z, s.dir.X) + math.rad(90))
		task.delay(0.2, function()
			burst(base + Vector3.new(0, 0.6, 0), s.second, 16, s.W * 2.2, 1.5, 0.6, 0.03)
			groundRing(base, s.c, s.W * 2.4, 0.6, 0.8)
			cracks(base, s.W * 1.8, s.second, 9, 1.3)
			rocks(base, s.W * 0.7, 9, 1.7)
			puffs(base, s.W * 1.4, s.W * 0.5, core(s.second), s.second, 9, 0.7)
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
	meteor(s.ground + s.dir * (s.L - 34) + Vector3.new(0, 62, 0), s.ground + s.dir * s.L, s.W * 1.25, s.c, s.second, 0.42)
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
		claws(base, s.W * 1.9, 24, 8, s.c, s.second, 0.85)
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
	ray(s, { { 1.9, s.c, 0.88 }, { 1.45, ink(s.c), 0.76 }, { 1.28, s.c, 0 }, { 1.12, s.second, 0 }, { 0.98, BLACK, 0 }, { 0.6, s.second, 0.55, TEX.energy } }, 0.75)
	helix(s, s.W * 1.05, 0.4, 0.9)
	burst(s.start, s.second, 12, s.W * 1.1, 1.3, 0.5, -0.9)
	along(s, 13, 0.16, function(d, i)
		crossRing(s, d, i % 2 == 0 and s.second or s.c, s.W * 1.7, s.W * 0.7, 0.6, 0.35) -- os anéis fecham: tudo é sugado
		dust(s.ground + s.dir * d, s.W * 0.6, DUST)
	end)
	collapse(s.tip, s.power, s.W * 1.1, 0.75)
	galaxy(s.tip, s.W * 2.3, s.c, s.second, 0.95, CFrame.Angles(0.3, 0, 0.18))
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
	Graphics.watch(parent)
	VfxFlip.start(workspace)
	VfxPacote.preload()
	VfxCombate.preload()
	if #stones == 0 then
		task.spawn(loadStones)
	end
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
	sparks(pos, color, 16, 60)
end

-- Acerto de Skill ou Golpe Final em cada inimigo
function Vfx.impact(pos: Vector3, color: Color3, big: boolean)
	if not visible(pos) then
		return
	end
	local k = big and 1.7 or 1
	if not combat(if big then "Forte" else "Golpe", CFrame.new(pos), { Size = if big then 8 else 5.5, Color = color }) then
		burst(pos, color, 8, 5 * k, 0.8 * k, 0.35, -0.9)
	end
	cutLine(pos, (randomDir() * Vector3.new(1, 0.6, 1)).Unit, 9 * k, 0.35 * k, color, 0.3)
	sparks(pos, color, 18, 75)
	smoke(at(anchor(CFrame.new(pos), 1.8)), 3 * k, 1.5 * k, 4, 1.2, Color3.fromRGB(120, 114, 112))
	if big then
		debris(pos + GROUND, 3, 5, 30, 0.8)
	end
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
	scorch(ground, power.SkillRadius * 0.6, 3)
	debris(ground, power.SkillRadius * 0.5, 14, 34, 1)
	task.delay(0.35, afterglow, ground, power.SkillRadius * 0.8, power.AuraColor, power.SecondaryColor)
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
		if not combat("Clarao", shot.face, { Size = math.clamp(W * 2, 10, 26), Color = power.AuraColor, Hot = power.SecondaryColor }) then
			flash(start, power.AuraColor, W * 0.5)
		end
		local style = ULTIMATE[power.Id] or ULTIMATE.AuraIniciante
		style(shot)
		for i = 1, 4 do -- o raio varre o chão por onde passa
			task.delay(i * 0.07, function()
				local spot = shot.ground + dir * L * i / 4.5
				dust(spot, W * 0.7, DUST)
				debris(spot, W * 0.4, 6, 32, 1)
			end)
		end
		task.delay(0.6, afterglow, shot.ground + dir * L, W * 1.8, shot.c, shot.second)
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
	skySigils(ground, power.AuraColor, power.SecondaryColor, 15, 1.2)
	afterglow(ground, 14, power.AuraColor, power.SecondaryColor)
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
	if not combat("Cratera", CFrame.new(ground + Vector3.new(0, 0.4, 0)), { Size = math.min(radius * 2, 60), Color = orange, Hot = Color3.fromRGB(255, 226, 170) }) then
		flash(ground + Vector3.new(0, 3, 0), red, 9)
	end
	groundRing(ground, red, radius, 0.6, 1.4)
	groundRing(ground, orange, radius * 0.7, 0.5, 0.8)
	dust(ground, radius, Color3.fromRGB(150, 125, 115))
	cracks(ground, radius * 0.9, orange, 12, 1.5)
	burst(ground + Vector3.new(0, 1, 0), red, 18, radius * 0.8, 2.6, 0.7, 0.05)
	scorch(ground, radius * 0.7, 2.2)
	puffs(ground, radius * 0.75, radius * 0.26, orange, red, 14, 0.85)
	claws(ground, radius * 0.75, 20, 9, red, orange, 0.8)
	afterglow(ground, radius * 0.8, red, orange)
	rocks(ground, radius * 0.4, 10, 2.5)
	rocks(ground, radius * 0.8, 18, 3.5)
	debris(ground, radius * 0.6, 26, 48, 1.8)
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

-- peças usadas pelos módulos de poderes especiais (VfxInfinito e VfxCeifa)
Vfx.kit = {
	TEX = TEX, GROUND = GROUND, ARC = ARC, tween = tween, seq = seq, visible = visible, solid = solid, anchor = anchor, emitter = emitter, at = at, light = light,
	beam = beam, flash = flash, streaks = streaks, embers = embers, energy = energy, dust = dust, ring = ring, groundRing = groundRing, bolt = bolt, rocks = rocks,
	cracks = cracks, around = around, burst = burst, tongue = tongue, cutLine = cutLine, dome = dome, scorch = scorch, halo = halo, randomDir = randomDir, puffs = puffs, sigil = sigil, ink = ink, core = core,
	pack = pack, combat = combat, slash = slash, blade = blade, cooling = cooling, soil = soil, smoke = smoke, sparks = sparks, debris = debris,
	folder = function(): Instance
		return folder
	end,
	expire = expire, pop = pop, tear = tear, gash = gash, pit = pit,
	stony = function(): boolean
		return #stones > 0
	end,
	fireRing = fireRing, blaze = blaze, pillar = pillar, serpent = serpent, meteor = meteor, claws = claws,
}

return Vfx
