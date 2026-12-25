--!strict
-- VfxRegente (ModuleScript) — ReplicatedStorage > Modules > VfxRegente
-- Efeitos do poder Regente do Crepúsculo: portais em forma de mostrador, sombra densa com brilho roxo, o domínio com pilares e eclipse,
-- o traje da transformação e o impacto de cada golpe dos guerreiros. Roda só no CLIENTE; tudo o que nasce aqui tem hora para sumir.
-- A cor do poder é roxo vivo sobre preto; o brilho fica nas bordas para nunca esconder os personagens.

local RunService = game:GetService("RunService")
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local LegiaoConfig = require(script.Parent:WaitForChild("LegiaoConfig"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rad, sin, cos, rand = Vector3.new, math.rad, math.sin, math.cos, Formas.rand
local function animate(time: number, fn: (t: number, dt: number) -> ()) -- corre ao lado: quem chama não espera
	task.spawn(Formas.animate, time, fn)
end
local TAU = math.pi * 2
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local VIOLET, ROYAL, DUSK = Color3.fromRGB(162, 78, 255), Color3.fromRGB(96, 34, 214), Color3.fromRGB(18, 12, 28)
local PALE = Color3.fromRGB(226, 196, 255)

local VfxRegente = { Violet = VIOLET, Royal = ROYAL, Dusk = DUSK, Pale = PALE }

local function polar(a: number, r: number): Vector3
	return V(cos(a) * r, 0, sin(a) * r)
end
local function floorOf(p: Vector3): Vector3
	return Formas.floor(p, p.Y + kit.GROUND.Y)
end
function VfxRegente.preload()
	SeaMesh.pieces("Regente")
end

-- peça esculpida do conjunto "Regente", já com material certo
local function piece(name: string, scale: number, parent: Instance): (BasePart?, CFrame)
	local source = SeaMesh.pieces("Regente")[name]
	if not source then
		return nil, CFrame.identity
	end
	local part, offset = SeaMesh.clone(source, scale, parent)
	if string.find(name, "Glow") then
		part.Material = Enum.Material.Neon
	end
	part.Name = "Regente" .. name
	part.CastShadow = false
	return part, offset
end

--------------------------------------------------------------------------------
-- BLOCOS PRÓPRIOS
--------------------------------------------------------------------------------
-- forma de energia solta (VfxMalha) presa ao traje; devolve a peça e a distância do centro dela até a base
local function piece2(name: string, parent: Instance, color: Color3, dark: boolean): (BasePart?, Vector3)
	local shape = VfxMalha.new(name, CFrame.new(), Vector3.one, { Color = color, Life = 600, Matte = dark, Alpha = 1 })
	if not shape then
		return nil, Vector3.zero
	end
	shape.part.Parent = parent
	return shape.part, shape.part.Position
end
-- sombra que sobe do chão: escura de verdade, com faíscas roxas dentro
local function shade(ground: Vector3, radius: number, count: number, life: number)
	local a = kit.at(kit.anchor(CFrame.new(ground + V(0, 0.4, 0)), life + 0.3))
	kit.emitter(a, TEX.smoke, DUSK, { Color = ColorSequence.new(BLACK, DUSK), Lifetime = NumberRange.new(life * 0.5, life), Speed = NumberRange.new(radius * 0.6, radius * 1.9), Drag = 2.6, SpreadAngle = Vector2.new(70, 180), EmissionDirection = Enum.NormalId.Top,
		Acceleration = V(0, 5, 0), Size = kit.seq(0, radius * 0.3, 0.3, radius * 0.75, 1, radius * 1.2), RotSpeed = NumberRange.new(-50, 50), Transparency = kit.seq(0, 0.2, 0.35, 0.45, 1, 1), LightEmission = 0, LightInfluence = 0.4 }):Emit(math.ceil(count * Graphics.Current.Effects))
end

-- fogo de sombra esculpido: línguas pretas com um segundo fogo roxo por dentro, que sobem do chão, afinam e somem
local function flare(ground: Vector3, radius: number, height: number, life: number)
	if VfxMalha.burst("Labareda", CFrame.new(ground), { Color = Color3.fromRGB(9, 5, 18), Life = life, From = V(radius * 0.6, height * 0.15, radius * 0.6), To = V(radius, height, radius), Turn = 0.5, Hold = 0.3, Matte = true }) then
		VfxMalha.burst("Labareda", CFrame.new(ground), { Color = VIOLET, Life = life * 0.85, From = V(radius * 0.4, height * 0.1, radius * 0.4), To = V(radius * 0.82, height * 0.86, radius * 0.82), Turn = -0.6, Hold = 0.25 })
	end
end

-- raio escuro: um rasgo preto e torto com a borda roxa. Corre de `from` até `to`
local function rift(from: Vector3, to: Vector3, width: number, life: number)
	local camera = workspace.CurrentCamera
	if camera and math.min((from - camera.CFrame.Position).Magnitude, (to - camera.CFrame.Position).Magnitude) < 5 then
		return -- colado na câmera taparia a cena
	end
	local host = kit.anchor(CFrame.new(from), life + 0.1)
	local span = to - from
	local count = math.clamp(math.floor(span.Magnitude / 1.8), 4, 11)
	local last = kit.at(host)
	for i = 1, count do
		local k = i / count
		local jitter = if i == count then Vector3.zero else V(rand(-1, 1), rand(-1, 1), rand(-1, 1)) * span.Magnitude * 0.07
		local point = kit.at(host, span * k + jitter)
		local w0, w1 = width * (1 - (i - 1) / count * 0.7), width * (1 - k * 0.7)
		local rim = kit.beam(host, last, point, ColorSequence.new(ROYAL, VIOLET), w0 * 2.6, w1 * 2.6, NumberSequence.new(0.35))
		local heart = kit.beam(host, last, point, ColorSequence.new(BLACK), w0, w1, NumberSequence.new(0))
		rim.Segments, heart.Segments, heart.ZOffset = 1, 1, 0.3
		for _, b in ipairs({ rim, heart }) do
			task.delay(life * 0.35, kit.tween, b, life * 0.6, { Width0 = 0, Width1 = 0 })
		end
		last = point
	end
end
VfxRegente.rift = rift

-- estocada: luz macia que afina até a ponta, com o miolo escuro da sombra
local function lunge(from: Vector3, dir: Vector3, length: number, width: number, color: Color3, life: number)
	local host = kit.anchor(CFrame.new(from), life + 0.05)
	local tail, tip = kit.at(host), kit.at(host, dir * length)
	for order, layer in ipairs({ { width * 3.2, color, 0.1 }, { width * 1.5, PALE, 0.1 }, { width * 0.7, BLACK, 0 } }) do
		local b = kit.beam(host, tail, tip, ColorSequence.new(layer[2] :: Color3), layer[1] :: number, 0, kit.seq(0, 1, 0.3, layer[3] :: number, 1, layer[3] :: number), TEX.glow)
		b.ZOffset = order * 0.15
		task.delay(life * 0.3, kit.tween, b, life * 0.65, { Width0 = 0 })
	end
	kit.sparks(from + dir * length * 0.8, color, 10, 24)
end

-- marcas de um mostrador deitado: doze traços e o aro, em peças finas de luz. Devolve as peças para quem quiser girar ou apagar
local function marks(ground: Vector3, radius: number, life: number, thick: number, rim: number): { BasePart }
	local list = {}
	for i = 1, 12 do
		local a = i / 12 * TAU
		local long = radius * (if i % 3 == 0 then 0.24 else 0.12)
		local mark = kit.solid(Enum.PartType.Block, Enum.Material.Neon, if i % 3 == 0 then PALE else VIOLET, V(thick * (if i % 3 == 0 then 2.4 else 1.3), 0.06, long), CFrame.lookAt(ground + polar(a, radius * 0.9 - long / 2), ground), life)
		table.insert(list, mark)
	end
	for i = 1, rim do
		local a = (i + 0.5) / rim * TAU
		table.insert(list, kit.solid(Enum.PartType.Block, Enum.Material.Neon, VIOLET, V(TAU * radius / rim * 1.02, 0.06, thick), CFrame.lookAt(ground + polar(a, radius), ground), life))
	end
	return list
end

-- PORTAL: poço de sombra com o mostrador em volta. Abre, fica `hold` segundos e se fecha
function VfxRegente.gate(pos: Vector3, radius: number, hold: number, rich: boolean?)
	if not kit.visible(pos) then
		return
	end
	local ground = pos + V(0, 0.1, 0)
	local life = hold + 0.75
	local pit = kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, Color3.fromRGB(6, 4, 12), V(0.1, 0.2, 0.2), CFrame.new(ground) * CFrame.Angles(0, 0, rad(90)), life)
	kit.tween(pit, 0.28, { Size = V(0.1, radius * 2, radius * 2) }, Enum.EasingStyle.Back)
	local list = marks(ground + V(0, 0.08, 0), radius, life, radius * 0.045, 24)
	local at = {}
	for i, p in ipairs(list) do
		at[i] = CFrame.new(ground):ToObjectSpace(p.CFrame)
	end
	animate(life, function(k) -- o mostrador gira ao abrir e recolhe ao fechar
		local t = k * life
		local open = math.min(t / 0.28, 1) * (1 - math.clamp((t - hold - 0.3) / 0.45, 0, 1) ^ 2)
		local turn = CFrame.new(ground) * CFrame.Angles(0, (1 - (1 - math.min(t / 0.8, 1)) ^ 3) * 1.6, 0)
		local moved = table.create(#list)
		for i, rel in ipairs(at) do
			moved[i] = turn * CFrame.new(rel.Position * V(math.max(open, 0.02), 1, math.max(open, 0.02))) * rel.Rotation
		end
		workspace:BulkMoveTo(list, moved, Enum.BulkMoveMode.FireCFrameChanged)
	end)
	task.delay(hold + 0.3, function()
		kit.tween(pit, 0.42, { Size = V(0.1, 0.1, 0.1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, p in ipairs(list) do
			kit.tween(p, 0.4, { Transparency = 1 })
		end
	end)
	shade(ground, radius * 0.7, 9, 1.1)
	flare(ground, radius, radius * (if rich then 2 else 1.3), 0.95)
	kit.embers(ground + V(0, 0.4, 0), VIOLET, 12, radius * 1.6, 9)
	if rich then
		kit.light(kit.anchor(CFrame.new(ground + V(0, 2, 0)), life), VIOLET, radius * 3, life)
		for i = 1, 3 do
			local a = rand(0, TAU)
			task.delay(i * 0.07, rift, ground, ground + polar(a, radius * 0.8) + V(0, radius * rand(0.7, 1.3), 0), 0.2, 0.32)
		end
	end
end

-- guerreiro se desfazendo: faíscas e fumaça na altura do corpo
function VfxRegente.dissolve(pos: Vector3, height: number)
	if kit.visible(pos) then
		shade(pos, height * 0.4, 8, 1.3)
		flare(pos, height * 0.45, height * 1.1, 0.9)
		kit.embers(pos + V(0, height * 0.5, 0), VIOLET, 22, height * 1.2, 8)
		kit.embers(pos + V(0, height * 0.3, 0), ROYAL, 10, height * 0.8, 6)
	end
end

--------------------------------------------------------------------------------
-- GOLPES DOS GUERREIROS: um por golpe de LegiaoConfig
--------------------------------------------------------------------------------
local function cut(cf: CFrame, radius: number, width: number, time: number) -- corte escuro com fio roxo
	kit.slash(cf, VIOLET, radius, width * 0.62, time)
	kit.slash(cf * CFrame.new(0, -0.12, 0.25), ROYAL, radius * 0.94, width * 0.5, time * 1.25)
end
local function slam(ground: Vector3, radius: number, big: boolean)
	kit.groundRing(ground, VIOLET, radius, 0.45, if big then 1.1 else 0.6)
	kit.cracks(ground, radius * 0.75, VIOLET, if big then 9 else 6, 1.6)
	kit.sparks(ground + V(0, 1, 0), VIOLET, if big then 26 else 16, radius * 3)
	shade(ground, radius * 0.45, if big then 12 else 7, 1.2)
	if big then
		kit.rocks(ground, radius * 0.6, 7, 1.3)
	end
end
type Strike = (cf: CFrame, aim: Vector3, hit: number, s: number) -> () -- cf = pés do guerreiro, olhando para o alvo
local STRIKE: { [string]: { Strike } } = {
	Sentinela = {
		function(cf, _aim, _hit, s)
			cut(cf * CFrame.new(0, 3.6 * s, -1.2) * CFrame.Angles(0, rad(90), rad(-14)), 5 * s, 0.9, 0.24)
		end,
		function(cf, _aim, hit, s)
			cut(cf * CFrame.new(0, (3 + hit * 0.7) * s, 0) * CFrame.Angles(0, if hit == 1 then 0 else math.pi, rad(8)), 5.6 * s, 0.8, 0.26)
		end,
		function(cf, _aim, _hit, s)
			local from = (cf * CFrame.new(0, 3.6 * s, 6)).Position
			lunge(from, cf.LookVector, 15, 0.8, VIOLET, 0.3)
			rift(from, from + cf.LookVector * 17, 0.24, 0.35)
		end,
	},
	Punho = {
		function(cf, _aim, _hit, s)
			local p = (cf * CFrame.new(-0.6, 3.8 * s, -4.2 * s)).Position
			kit.burst(p, VIOLET, 8, 3.4, 0.4, 0.2, 0)
			kit.sparks(p, VIOLET, 14, 26)
		end,
		function(cf, _aim, _hit, s)
			local p = (cf * CFrame.new(-0.4, 4.6 * s, -3.6 * s)).Position
			lunge(p - V(0, 3, 0), V(0, 1, 0), 8, 1.1, VIOLET, 0.28)
			kit.sparks(p, ROYAL, 16, 30)
		end,
		function(cf, _aim, _hit, _s)
			slam(floorOf((cf * CFrame.new(0, 1, -3)).Position), 11, true)
		end,
	},
	Baluarte = {
		function(cf, _aim, _hit, s)
			lunge((cf * CFrame.new(0.6, 3.7 * s, -1)).Position, cf.LookVector, 11, 0.9, VIOLET, 0.26)
		end,
		function(cf, _aim, _hit, s)
			local p = (cf * CFrame.new(0, 3.4 * s, -3.6 * s)).Position
			kit.burst(p, VIOLET, 12, 4.4, 0.45, 0.22, 0)
			kit.dust(floorOf(p), 3, kit.soil(floorOf(p)).color)
			kit.sparks(p, PALE, 18, 32)
		end,
		function(cf, _aim, _hit, s)
			local p = (cf * CFrame.new(0, 3.4 * s, -4)).Position
			lunge(p - cf.LookVector * 12, cf.LookVector, 20, 1.6, ROYAL, 0.34)
			slam(floorOf((cf * CFrame.new(0, 1, -4)).Position), 8, true)
		end,
	},
	Augure = {
		function(cf, aim, _hit, s)
			rift((cf * CFrame.new(1, 5 * s, -3)).Position, aim, 0.26, 0.42)
			kit.burst(aim, VIOLET, 9, 4, 0.4, 0.24, 0)
			shade(aim - V(0, 1, 0), 2, 6, 0.8)
		end,
		function(cf, _aim, hit, s)
			cut(cf * CFrame.new(0, 3.8 * s, 0) * CFrame.Angles(0, hit * math.pi, rad(-6)), 5 * s, 0.7, 0.26)
		end,
		function(_cf, aim, _hit, _s)
			VfxRegente.column(aim, 5.5, 46)
		end,
	},
	Vesper = {
		function(cf, _aim, _hit, s)
			cut(cf * CFrame.new(0, 3.6 * s, -1.6) * CFrame.Angles(0, rad(90), rad(-26)), 7.4 * s, 1.5, 0.28)
		end,
		function(cf, _aim, _hit, s)
			cut(cf * CFrame.new(0, 3.4 * s, -1.6) * CFrame.Angles(0, rad(90), rad(20)), 7.6 * s, 1.5, 0.28)
		end,
		function(cf, _aim, _hit, s)
			local ground = floorOf((cf * CFrame.new(0, 1, -6)).Position)
			cut(cf * CFrame.new(0, 3.8 * s, -1) * CFrame.Angles(0, rad(90), rad(90)), 7.4 * s, 1.6, 0.26)
			slam(ground, 9, true)
			rift(ground + V(0, 0.4, 0), ground + V(0, 0.4, 0) + cf.LookVector * 12, 0.5, 0.6)
		end,
		function(cf, _aim, _hit, s)
			local ground = floorOf((cf * CFrame.new(0, 1, -4)).Position)
			cut(cf * CFrame.new(0, 5 * s, -1) * CFrame.Angles(0, rad(90), rad(90)), 10 * s, 2.1, 0.32)
			slam(ground, 15, true)
			VfxRegente.dial(ground, 13, 0.9)
			for i = 1, 6 do
				local out = polar(i / 6 * TAU, 11)
				task.delay(0.05 + i * 0.015, rift, ground + V(0, 0.5, 0), ground + out + V(0, rand(3, 8), 0), 0.36, 0.42)
			end
		end,
		function(cf, _aim, hit, s)
			if hit < 3 then
				cut(cf * CFrame.new(0, (3.2 + hit * 0.5) * s, 0) * CFrame.Angles(0, hit * math.pi, rad(if hit == 1 then 10 else -10)), 8.4 * s, 1.4, 0.3)
				return
			end
			local ground = floorOf((cf * CFrame.new(0, 1, -5)).Position)
			cut(cf * CFrame.new(0, 5.4 * s, -1) * CFrame.Angles(0, rad(90), rad(90)), 11 * s, 2.4, 0.36)
			slam(ground, 16, true)
			VfxRegente.dial(ground, 15, 1.3)
			VfxRegente.column(ground, 4.5, 60)
		end,
	},
}
function VfxRegente.strike(kind: string, move: number, hit: number, cf: CFrame, aim: Vector3, scale: number)
	local list = STRIKE[kind]
	if list and list[move] and kit.visible(cf.Position) then
		list[move](cf, aim, hit, scale)
	end
end
VfxRegente.Strikes = STRIKE

-- um mostrador que pisca no chão no lugar do impacto
function VfxRegente.dial(ground: Vector3, radius: number, life: number)
	local list = marks(ground + V(0, 0.16, 0), radius, life + 0.3, radius * 0.03, 32)
	task.delay(life * 0.35, function()
		for _, p in ipairs(list) do
			kit.tween(p, life * 0.6, { Transparency = 1 })
		end
	end)
end

-- coluna: um ponteiro gigante cai do céu e finca, com a luz do poente em volta e o miolo escuro
function VfxRegente.column(pos: Vector3, radius: number, height: number)
	if not kit.visible(pos) then
		return
	end
	local ground = floorOf(pos)
	local host = kit.anchor(CFrame.new(ground), 1.1)
	local a, b = kit.at(host), kit.at(host, V(0, height, 0))
	for order, layer in ipairs({ { radius * 3, ROYAL, 0 }, { radius * 1.7, VIOLET, 0 }, { radius * 0.5, BLACK, 0 } }) do
		local s = kit.beam(host, a, b, ColorSequence.new(layer[2] :: Color3), 0, 0, kit.seq(0, layer[3] :: number, 0.5, layer[3] :: number, 1, 1), TEX.glow)
		s.ZOffset = order * 0.2
		kit.tween(s, 0.07, { Width0 = layer[1], Width1 = layer[1] })
		task.delay(0.2, kit.tween, s, 0.45, { Width0 = 0, Width1 = 0 })
	end
	kit.groundRing(ground, VIOLET, radius * 1.7, 0.4, 0.5)
	kit.cracks(ground, radius * 1.1, VIOLET, 5, 1.3)
	kit.sparks(ground + V(0, 1, 0), VIOLET, 14, radius * 5)
	shade(ground, radius * 0.6, 6, 1)
	kit.light(host, VIOLET, radius * 4, 0.5)
end

-- ponteiro gigante descendo de `from` até fincar em `ground` no fim de `time`; depois racha e some
local function spear(ground: Vector3, from: Vector3, scale: number, time: number, hold: number)
	local part, offset = piece("Hand", scale, workspace)
	if not part then
		return
	end
	part.Parent = kit.anchor(CFrame.new(ground), time + hold + 1.2)
	local dir = (ground - from).Unit
	local tail = kit.emitter(part, TEX.energy, VIOLET, { Color = ColorSequence.new(PALE, ROYAL), Rate = 60, Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(1, 6), Size = kit.seq(0, scale * 0.5, 1, scale * 0.2), Transparency = kit.seq(0, 0.2, 1, 1), Brightness = 3 })
	animate(time, function(k)
		local at = from:Lerp(ground - dir * scale * 0.9, k * k * k)
		part.CFrame = CFrame.lookAt(at, at + dir, Vector3.xAxis) * CFrame.Angles(0, 0, k * 5) * offset
	end)
	task.delay(time, function()
		tail.Enabled = false
	end)
	task.delay(time + hold, kit.tween, part, 0.6, { Transparency = 1 })
end

--------------------------------------------------------------------------------
-- GOLPES DAS TECLAS Z E V
--------------------------------------------------------------------------------
-- Corte do Poente: uma lua de sombra com fio roxo que corre rente ao chão, abrindo uma fenda
function VfxRegente.sunset(pos: Vector3, dir: Vector3, range: number, size: number, speed: number, cast: number)
	task.delay(cast, function()
		local time = range / speed
		local face = CFrame.lookAt(pos, pos + dir)
		cut(face * CFrame.new(0, 0.5, -2) * CFrame.Angles(0, rad(90), rad(-18)), 7, 1.8, 0.3)
		local host = kit.anchor(face, time + 0.7)
		local function edge(back: number, r: number, width: number, color: Color3, alpha: number, z: number)
			local HALF = rad(74)
			local function point(angle: number): Attachment -- em cima do arco, com o eixo X na tangente
				local at = kit.at(host)
				at.CFrame = CFrame.new(sin(angle) * r, -sin(angle) * 0.6, back + r - cos(angle) * r) * CFrame.Angles(0, -angle, 0)
				return at
			end
			local left, mid, right = point(-HALF), point(0), point(HALF)
			local curve = r * 4 / 3 * math.tan(HALF / 4)
			for i, pair in ipairs({ { left, mid }, { mid, right } }) do
				local b = kit.beam(host, pair[1], pair[2], ColorSequence.new(color), if i == 1 then 0 else width, if i == 1 then width else 0, NumberSequence.new(alpha), if z == 0 then TEX.glow else nil)
				b.CurveSize0, b.CurveSize1, b.ZOffset = curve, curve, z
			end
		end
		edge(0.5, size, 7, ROYAL, 0, 0)
		edge(0.2, size, 2.4, BLACK, 0.05, 0.2)
		edge(-0.5, size, 0.7, PALE, 0, 0.4)
		local trail = kit.emitter(kit.at(host, V(0, -1, 1)), TEX.smoke, DUSK, { Rate = 70, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(2, 8), Size = kit.seq(0, 2.4, 1, 5), Transparency = kit.seq(0, 0.35, 1, 1), LightEmission = 0, LightInfluence = 0.4 })
		kit.light(host, VIOLET, 22, time, true)
		local marked = 0
		animate(time, function(k)
			host.CFrame = face + dir * range * k
			if k * range > marked + 9 then
				marked += 9
				local ground = floorOf(pos + dir * marked)
				kit.cracks(ground, 3.4, VIOLET, 2, 1.1)
				kit.sparks(ground + V(0, 0.6, 0), VIOLET, 8, 22)
			end
		end)
		task.delay(time, function()
			trail.Enabled = false
			for _, b in ipairs(host:GetChildren()) do
				if b:IsA("Beam") then
					kit.tween(b, 0.3, { Width0 = 0, Width1 = 0 })
				end
			end
		end)
	end)
end

-- Queda do Meio-Dia: o mostrador aparece, a sombra encolhe até o meio e o ponteiro do sol cai em cima dela
function VfxRegente.noon(center: Vector3, radius: number, cast: number)
	local ground = floorOf(center)
	local list = marks(ground + V(0, 0.16, 0), radius * 0.92, cast + 1.4, 0.55, 40)
	local spot = kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, BLACK, V(0.08, radius * 1.8, radius * 1.8), CFrame.new(ground + V(0, 0.08, 0)) * CFrame.Angles(0, 0, rad(90)), cast + 0.5)
	spot.Transparency = 0.45
	kit.tween(spot, cast, { Size = V(0.08, 5, 5), Transparency = 0.05 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	spear(ground, ground + V(12, 96, 6), 9, cast, 0.6)
	task.delay(cast, function()
		VfxRegente.column(ground, 11, 90)
		slam(ground, radius, true)
		kit.debris(ground, radius * 0.5, 14, 46, 2)
		kit.scorch(ground, radius * 0.5, 3)
		for i = 1, 8 do
			rift(ground + V(0, 0.6, 0), ground + polar(i / 8 * TAU, radius * 0.85) + V(0, rand(1, 9), 0), 0.6, 0.5)
		end
		for _, p in ipairs(list) do
			kit.tween(p, 1.1, { Transparency = 1 })
		end
	end)
end

-- alvo do Cerco: quatro ponteiros fecham em cima dele
function VfxRegente.mark(pos: Vector3)
	if not kit.visible(pos) then
		return
	end
	local ground = floorOf(pos)
	VfxRegente.dial(ground, 9, 0.9)
	for i = 1, 4 do
		local a = i / 4 * TAU + 0.4
		spear(ground + polar(a, 3), ground + polar(a, 20) + V(0, 14, 0), 1.7, 0.34, 0.5)
	end
end

--------------------------------------------------------------------------------
-- ATIVAÇÃO
--------------------------------------------------------------------------------
-- a luz em volta é puxada para o corpo, o chão racha em três pulsos e pedras sobem
function VfxRegente.awaken(where: () -> Vector3?, pos: Vector3, charge: number)
	if not kit.visible(pos) then
		return
	end
	local ground = floorOf(pos)
	local host = kit.anchor(CFrame.new(pos), charge + 0.4)
	local a = kit.at(host)
	kit.emitter(a, TEX.glow, VIOLET, { Color = kit.cooling(PALE, ROYAL), Rate = 60, Lifetime = NumberRange.new(0.5, 0.75), Speed = NumberRange.new(-17, -11), Shape = Enum.ParticleEmitterShape.Sphere, SpreadAngle = Vector2.new(180, 180),
		Size = kit.seq(0, 0, 0.5, 0.42, 1, 0.08), Squash = kit.seq(0, 2.4, 1, 3), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 1, Brightness = 3 })
	kit.emitter(kit.anchor(CFrame.new(ground), charge + 0.4, V(15, 0.2, 15)), TEX.smoke, DUSK, { Rate = 26, Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(3, 9), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(10, 10),
		Size = kit.seq(0, 0.6, 1, 2.8), Transparency = kit.seq(0, 1, 0.2, 0.4, 1, 1), LightEmission = 0, LightInfluence = 0.4 })
	local lamp = kit.light(host, VIOLET, 18, charge, true)
	lamp.Brightness = 0
	kit.tween(lamp, charge, { Brightness = 2.6, Range = 34 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for i, at in ipairs({ 0.25, 0.95, 1.65 }) do
		task.delay(at / 2.3 * charge, function()
			local size = 4 + i * 3.4
			kit.cracks(ground, size, VIOLET, 4 + i * 2, charge - at + 1)
			kit.groundRing(ground, VIOLET, size * 1.2, 0.4, 0.4)
			kit.rocks(ground, size * 0.8, 3 + i * 2, 0.5 + i * 0.2)
			for _ = 1, i + 1 do
				local p = where() or pos
				local side = polar(rand(0, TAU), rand(3, 4 + i * 2))
				rift(p + side + V(0, -2.6, 0), p + side * 0.25 + V(0, rand(0, 3), 0), 0.22, 0.32)
			end
		end)
	end
	-- pedaços do chão que flutuam até a hora da onda
	for i = 1, math.ceil(12 * Graphics.Current.Effects) do
		local soil = kit.soil(ground)
		local from = ground + polar(rand(0, TAU), rand(4, 11))
		local size = rand(0.25, 0.8)
		local stone = kit.solid(Enum.PartType.Wedge, soil.material, soil.color, V(size, size * 0.8, size * 1.2), CFrame.new(from) * CFrame.Angles(rand(0, 6), rand(0, 6), 0), charge + 0.7)
		local high, spin = rand(1.5, 6), CFrame.Angles(rand(-2, 2), rand(-2, 2), rand(-2, 2))
		task.delay(i * 0.05, kit.tween, stone, charge - i * 0.05, { CFrame = CFrame.new(from + V(0, high, 0)) * spin }, Enum.EasingStyle.Sine)
		task.delay(charge, kit.tween, stone, 0.5, { CFrame = CFrame.new(from + (from - ground) * 2.4 + V(0, high + 3, 0)) * spin * spin, Transparency = 1 }, Enum.EasingStyle.Quart)
	end
end

-- a onda: esfera de vidro que entorta a imagem por meio segundo, parede de poeira e o clarão
function VfxRegente.wave(center: Vector3, radius: number)
	if not kit.visible(center) then
		return
	end
	local ground = floorOf(center)
	if Graphics.Current.Depth then -- só na qualidade alta: vidro grande pesa em aparelho fraco
		local lens = kit.solid(Enum.PartType.Ball, Enum.Material.Glass, WHITE, V(4, 4, 4), CFrame.new(center), 0.6)
		lens.Transparency = 0.93
		kit.tween(lens, 0.5, { Size = Vector3.one * radius * 1.7, Transparency = 0.99 }, Enum.EasingStyle.Quart)
	end
	kit.flash(center, VIOLET, 5)
	kit.groundRing(ground, VIOLET, radius, 0.7, 1.4)
	kit.groundRing(ground, ROYAL, radius * 0.55, 0.5, 0.6)
	kit.debris(ground, 9, 14, 42, 1.4)
	kit.embers(center, VIOLET, 40, 34, 12)
	for i = 1, 10 do
		rift(center, ground + polar(i / 10 * TAU + rand(-0.2, 0.2), radius * rand(0.4, 0.75)) + V(0, rand(0, 9), 0), 0.5, 0.45)
	end
end

--------------------------------------------------------------------------------
-- DOMÍNIO: o grande mostrador
--------------------------------------------------------------------------------
type Arena = { stop: () -> (), hour: (spots: { Vector3 }) -> () }
local arenas: { [any]: Arena } = {}

function VfxRegente.arena(key: any, center: Vector3, dir: Vector3, radius: number, time: number)
	VfxRegente.endArena(key)
	if not kit.visible(center) then
		return
	end
	local ground = floorOf(center) + V(0, 0.14, 0)
	local life = time + 3
	local host = kit.anchor(CFrame.new(ground), life)
	host.Name = "ArenaRegente"
	local alive, hour = true, 0
	local floor = kit.solid(Enum.PartType.Cylinder, Enum.Material.Slate, Color3.fromRGB(24, 19, 34), V(0.12, 4, 4), CFrame.new(ground) * CFrame.Angles(0, 0, rad(90)), life)
	floor.Transparency = 0.12
	kit.tween(floor, 0.75, { Size = V(0.12, radius * 2, radius * 2) }, Enum.EasingStyle.Quart)
	local lines = marks(ground + V(0, 0.1, 0), radius * 0.97, life, 0.5, 56)
	for _, p in ipairs(marks(ground + V(0, 0.1, 0), radius * 0.5, life, 0.28, 36)) do
		table.insert(lines, p)
	end
	for _, p in ipairs(lines) do
		p.Transparency = 1
		task.delay(0.15 + ((p.Position - ground) * V(1, 0, 1)).Magnitude / radius * 0.45, kit.tween, p, 0.3, { Transparency = 0.1 })
	end
	-- a sombra do ponteiro, que anda uma casa a cada hora
	local long = radius * 0.86
	local shadow = kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, BLACK, V(1.5, 0.06, 0.1), CFrame.new(ground + V(0, 0.2, 0)), life)
	kit.tween(shadow, 0.8, { Size = V(1.5, 0.06, long) }, Enum.EasingStyle.Quart)
	-- pilares: nascem um depois do outro, dando a volta
	local pillars: { { part: BasePart, down: CFrame } } = {}
	local count = LegiaoConfig.Arena.Pillars
	for i = 1, count do
		local at = floorOf(center + polar(i / count * TAU, radius * 1.02))
		local face = CFrame.lookAt(at, V(center.X, at.Y, center.Z))
		local size = if i % 3 == 0 then 1.9 else 1.45
		for _, name in ipairs({ "Pillar", "PillarGlow" }) do
			local part, offset = piece(name, size, host)
			if part then
				local up = face * offset
				local down = up - V(0, 11 * size, 0)
				part.CFrame = down
				task.delay(0.2 + i * 0.05, kit.tween, part, 0.5, { CFrame = up }, Enum.EasingStyle.Back)
				table.insert(pillars, { part = part, down = down })
			end
		end
		task.delay(0.2 + i * 0.05, function()
			if alive then
				kit.dust(at, 3, kit.soil(at).color)
			end
		end)
	end
	-- eclipse no alto: disco preto, coroa roxa e raios
	local sky = center - dir * radius * 2.1 + V(0, 52, 0) -- atrás de quem usou: aparece por cima dos ombros na cena
	local moon = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, BLACK, Vector3.one * 2, CFrame.new(sky), life)
	kit.tween(moon, 0.9, { Size = Vector3.one * 34 }, Enum.EasingStyle.Back)
	local heart = kit.at(moon)
	local corona = {
		kit.emitter(heart, TEX.glow, VIOLET, { Rate = 6, LockedToPart = true, Lifetime = NumberRange.new(1.4), Speed = NumberRange.new(0), Size = kit.seq(0, 56, 0.5, 74, 1, 56), Transparency = kit.seq(0, 1, 0.3, 0.3, 0.7, 0.3, 1, 1), LightEmission = 1, ZOffset = -14 }),
		kit.emitter(heart, TEX.energy, ROYAL, { Color = ColorSequence.new(PALE, ROYAL), Rate = 16, LockedToPart = true, Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(8, 14), Size = kit.seq(0, 14, 0.4, 28, 1, 14), RotSpeed = NumberRange.new(-20, 20),
			Transparency = kit.seq(0, 1, 0.25, 0.3, 1, 1), ZOffset = -13 }),
	}
	local rays = kit.anchor(CFrame.lookAt(sky, sky + dir), life) -- aro fino e raios em volta do disco, virados para a arena
	kit.halo(rays, CFrame.Angles(rad(90), 0, 0), PALE, 17.8, 2.2)
	for i = 1, 24 do
		local a = i / 24 * TAU
		local out = V(cos(a), sin(a), 0)
		local ray = kit.beam(rays, kit.at(rays, out * 17.4), kit.at(rays, out * (if i % 6 == 0 then 46 elseif i % 2 == 0 then 31 else 25)), ColorSequence.new(PALE, VIOLET), 4.4, 0, kit.seq(0, 0, 1, 0.5))
		ray.Segments = 1
	end
	-- ar do domínio: poeira roxa subindo devagar e sombra rente ao chão
	local field = kit.anchor(CFrame.new(ground + V(0, 1, 0)), life, V(radius * 1.7, 1, radius * 1.7))
	local air = {
		kit.emitter(field, TEX.glow, VIOLET, { Rate = 26, Lifetime = NumberRange.new(2, 4), Speed = NumberRange.new(2, 6), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(20, 20), Size = kit.seq(0, 0, 0.2, 0.34, 1, 0), LightEmission = 1, Brightness = 2 }),
		kit.emitter(field, TEX.smoke, DUSK, { Rate = 12, Lifetime = NumberRange.new(2, 3.4), Speed = NumberRange.new(0.6, 2), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(60, 60), Size = kit.seq(0, 4, 1, 11), Transparency = kit.seq(0, 1, 0.3, 0.7, 1, 1), LightEmission = 0, LightInfluence = 0.5 }),
	}
	local post = kit.anchor(CFrame.new(center + V(0, 30, 0)), life)
	local lamp = kit.light(post, VIOLET, 60, life, true)
	lamp.Brightness = 1
	local angle, shown = 0, 0
	animate(life, function(_, dt)
		if not alive then
			return
		end
		angle = hour / 12 * TAU
		shown += (angle - shown) * (1 - math.exp(-dt * 14)) -- a sombra salta para a próxima hora e assenta
		shadow.CFrame = CFrame.new(ground + V(0, 0.2, 0)) * CFrame.Angles(0, -shown, 0) * CFrame.new(0, 0, -shadow.Size.Z / 2)
	end)
	local arena: Arena
	arena = {
		hour = function(spots)
			hour += 1
			local tip = ground + (CFrame.Angles(0, -hour / 12 * TAU, 0) * V(0, 0.4, -long))
			kit.sparks(tip, PALE, 12, 24)
			for _, p in ipairs(spots) do
				VfxRegente.column(p, 3.4, 40)
			end
		end,
		stop = function()
			if not alive then
				return
			end
			alive = false
			for _, e in ipairs(corona) do
				e.Enabled = false
			end
			for _, e in ipairs(air) do
				e.Enabled = false
			end
			for _, p in ipairs(lines) do
				kit.tween(p, 0.5, { Transparency = 1 })
			end
			kit.tween(shadow, 0.4, { Transparency = 1 })
			kit.tween(floor, 0.9, { Size = V(0.12, 1, 1), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			kit.tween(moon, 0.8, { Size = Vector3.one * 0.5, Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			kit.tween(lamp, 0.7, { Brightness = 0 })
			for _, x in ipairs(rays:GetDescendants()) do
				if x:IsA("Beam") then
					kit.tween(x, 0.6, { Width0 = 0, Width1 = 0 })
				end
			end
			for i, p in ipairs(pillars) do
				task.delay(i * 0.02, kit.tween, p.part, 0.8, { CFrame = p.down }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
			task.delay(1.6, function()
				for _, p in ipairs(table.move(lines, 1, #lines, 8, { host, floor, shadow, moon, field, rays, post } :: { BasePart })) do
					p:Destroy()
				end
			end)
		end,
	}
	arenas[key] = arena
	task.delay(time, function()
		if arenas[key] == arena then
			VfxRegente.endArena(key)
		end
	end)
end
function VfxRegente.hour(key: any, spots: { Vector3 })
	local arena = arenas[key]
	if arena then
		arena.hour(spots)
	end
end
function VfxRegente.endArena(key: any)
	local arena = arenas[key]
	if arena then
		arenas[key] = nil
		arena.stop()
	end
end

-- luz do mundo enquanto o domínio está aberto (só na tela de quem está dentro ou perto)
local tone: ColorCorrectionEffect? = nil
local toneSerial = 0
function VfxRegente.dusk(on: boolean, time: number)
	toneSerial += 1
	local mine = toneSerial
	local camera = workspace.CurrentCamera
	if on and camera then
		local g = tone
		if not g or not g.Parent then
			g = Instance.new("ColorCorrectionEffect")
			;(g :: any).Name = "RegenteTons"
			;(g :: any).Parent = camera
			tone = g
		end
		kit.tween(g :: any, time, { Brightness = -0.1, Contrast = 0.2, Saturation = -0.08, TintColor = Color3.fromRGB(164, 146, 204) })
	elseif tone then
		local g = tone :: ColorCorrectionEffect
		kit.tween(g, time, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = WHITE })
		task.delay(time + 0.05, function()
			if mine == toneSerial then
				g:Destroy()
				tone = nil
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- TRANSFORMAÇÃO: o traje da Soberania, preso no avatar
--------------------------------------------------------------------------------
type Dress = { model: Model, host: Model, born: number, finish: number, welds: { { weld: Weld, base: CFrame, kind: string, k: number } }, parts: { BasePart }, emitters: { ParticleEmitter }, extras: { Instance }, orbit: { BasePart }, flames: { any }, root: BasePart, lamp: PointLight, leaving: number? }
local dresses: { [Model]: Dress } = {}

local function limb(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

function VfxRegente.dressed(model: Model?): boolean
	return model ~= nil and dresses[model] ~= nil
end

-- olhos: dois pontos de luz com um fio que fica para trás quando a cabeça vira. Acendem no meio da ativação
local lit: { [Model]: { Instance } } = {}
local function douse(model: Model)
	for _, x in ipairs(lit[model] or {}) do
		x:Destroy()
	end
	lit[model] = nil
end
local function undress(d: Dress)
	dresses[d.model] = nil
	douse(d.model)
	d.host:Destroy()
	for _, e in ipairs(d.extras) do
		e:Destroy()
	end
end

function VfxRegente.kindle(model: Model?)
	local head = model and limb(model, "Head")
	if not model or not head or lit[model] then
		return
	end
	local scale = head.Size.Y / 1.2
	local list: { Instance } = {}
	for _, s in ipairs({ -1, 1 }) do
		local eye = kit.at(head, V(s * 0.19, 0.12, -0.56) * V(head.Size.X / 1.2, head.Size.Y / 1.2, head.Size.Z / 1.2))
		local low = kit.at(head, eye.Position - V(0, 0.07, 0))
		local e = kit.emitter(eye, TEX.glow, PALE, { Rate = 22, LockedToPart = true, Lifetime = NumberRange.new(0.16), Speed = NumberRange.new(0), Size = NumberSequence.new(0.34 * scale), Transparency = NumberSequence.new(0.15), LightEmission = 1, Brightness = 3, ZOffset = 0.1 })
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = eye, low
		trail.Color, trail.Transparency = ColorSequence.new(PALE, ROYAL), kit.seq(0, 0.2, 1, 1)
		trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.MinLength = 0.3, 1, 0, 0.1
		trail.Parent = head
		table.insert(list, e)
		for _, x in ipairs({ eye, low, trail } :: { Instance }) do
			table.insert(list, x)
		end
	end
	lit[model] = list
end

function VfxRegente.dress(model: Model?, time: number)
	local root, torso, head = model and limb(model, "HumanoidRootPart"), model and (limb(model, "UpperTorso") or limb(model, "Torso")), model and limb(model, "Head")
	if not model or not root or not torso or not head then
		return
	end
	local old = dresses[model]
	if old then
		undress(old)
	end
	local scale = root.Size.Y / 2
	local host = Instance.new("Model")
	host.Name = "TrajeRegente"
	local d: Dress = { model = model, host = host, born = os.clock(), finish = os.clock() + time, welds = {}, parts = {}, emitters = {}, extras = {}, orbit = {}, flames = {}, root = root, lamp = nil :: any, leaving = nil }
	local function wear(name: string, on: BasePart, base: CFrame, size: number, kind: string, k: number)
		local part, offset = piece(name, size * scale, host)
		if not part then
			return
		end
		part.Anchored, part.Massless = false, true
		part.CFrame = on.CFrame * base * offset
		part.Transparency = 1
		local w = Instance.new("Weld")
		w.Part0, w.Part1 = on, part
		w.C0, w.C1 = base, offset:Inverse()
		w.Parent = part
		table.insert(d.welds, { weld = w, base = base, kind = kind, k = k })
		table.insert(d.parts, part)
	end
	local top = torso.Size.Y / 2
	wear("Crown", head, CFrame.new(0, head.Size.Y * 0.5 - 0.1 * scale, 0), 0.78, "Crown", 0)
	wear("Dial", torso, CFrame.new(0, top * 0.55, 0.1 * scale), 0.8, "Dial", 0)
	wear("GemGlow", torso, CFrame.new(0, -0.02, 0.06 * scale), 0.9, "Still", 0)
	for _, s in ipairs({ { "LPad", "LeftUpperArm" }, { "RPad", "RightUpperArm" } }) do
		local arm = limb(model, s[2]) or limb(model, if s[1] == "LPad" then "Left Arm" else "Right Arm")
		if arm then
			wear(s[1], arm, CFrame.new(0, arm.Size.Y * (if arm.Name == s[2] then 0.28 else 0.36), 0), 0.72, "Still", 0)
		end
	end
	for i = 1, 5 do -- manto em cinco tiras, cada uma balança no seu tempo
		local k = i - 3
		wear("Strip", torso, CFrame.new(k * 0.4 * scale, top * 0.82, (0.62 - math.abs(k) * 0.05) * scale) * CFrame.Angles(0, rad(-k * 9), 0), 0.82, "Strip", k)
	end
	-- energia nos braços, nas mãos e nos ombros
	for _, name in ipairs({ "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand" }) do
		local p = limb(model, name) or (if name == "LeftLowerArm" then limb(model, "Left Arm") elseif name == "RightLowerArm" then limb(model, "Right Arm") else nil)
		if p then
			local hand = string.find(name, "Hand") ~= nil
			local e = kit.emitter(p, if hand then TEX.energy else TEX.smoke, if hand then VIOLET else DUSK, { Color = if hand then ColorSequence.new(PALE, ROYAL) else ColorSequence.new(BLACK, DUSK), Rate = if hand then 16 else 12, Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(0.5, 2.5),
				Acceleration = V(0, 5, 0), Size = kit.seq(0, 0.5 * scale, 0.4, (if hand then 0.7 else 0.9) * scale, 1, 0.1), Transparency = kit.seq(0, 0.45, 0.5, 0.65, 1, 1), LightEmission = if hand then 1 else 0 })
			table.insert(d.emitters, e)
			table.insert(d.extras, e)
			if hand then
				local a, b = kit.at(p, V(0, 0.25, 0) * scale), kit.at(p, V(0, -0.35, 0) * scale)
				local trail = Instance.new("Trail")
				trail.Attachment0, trail.Attachment1 = a, b
				trail.Color, trail.Transparency = ColorSequence.new(VIOLET, ROYAL), kit.seq(0, 0.35, 1, 1)
				trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.MinLength = 0.28, 0.8, 0, 0.12
				trail.Parent = p
				for _, x in ipairs({ a, b, trail } :: { Instance }) do
					table.insert(d.extras, x)
				end
			end
		end
	end
	local aura = kit.emitter(torso, TEX.smoke, DUSK, { Color = ColorSequence.new(BLACK, DUSK), Rate = 16, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(1, 4), Acceleration = V(0, 7, 0), Size = kit.seq(0, 1.2 * scale, 1, 2.6 * scale), Transparency = kit.seq(0, 1, 0.25, 0.62, 1, 1),
		LightEmission = 0, LightInfluence = 0.4, ZOffset = -1 })
	local motes = kit.emitter(root, TEX.glow, VIOLET, { Color = kit.cooling(PALE, ROYAL), Rate = 16, Lifetime = NumberRange.new(0.6, 1.2), Speed = NumberRange.new(2, 5), Acceleration = V(0, 6, 0), Size = kit.seq(0, 0.24, 1, 0), LightEmission = 1, Brightness = 2.4 })
	for _, e in ipairs({ aura, motes }) do
		table.insert(d.emitters, e)
		table.insert(d.extras, e)
	end
	VfxRegente.kindle(model)
	-- fogo de sombra em volta do corpo: quatro labaredas que nascem no pé, sobem e recomeçam, cada uma na sua vez
	for i = 1, 4 do
		local lit = i % 2 == 0
		local part, offset = piece2("Labareda", host, if i == 2 then VIOLET elseif lit then ROYAL else Color3.fromRGB(10, 6, 20), not lit)
		if part then
			table.insert(d.flames, { part = part, offset = offset, size = part.Size, phase = i / 4, width = (if lit then 2.7 else 3.1) * scale, tall = (if lit then 6.2 else 7.2) * scale, low = root.Size.Y * 0.5 + 2 * scale })
		end
	end
	for _ = 1, 6 do -- ponteiros em órbita
		local part = piece("Hand", 0.52 * scale, host)
		if part then
			part.Transparency = 1
			table.insert(d.orbit, part)
		end
	end
	d.lamp = kit.light(root, VIOLET, 15, time, true)
	d.lamp.Brightness = 0.9
	table.insert(d.extras, d.lamp)
	local rim = Instance.new("Highlight")
	rim.FillColor, rim.FillTransparency, rim.OutlineColor, rim.OutlineTransparency = DUSK, 0.86, VIOLET, 0.35
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.Adornee = model
	rim.Parent = host
	host.Parent = workspace:FindFirstChild("LocalFx") or workspace
	dresses[model] = d
end

function VfxRegente.undress(model: Model?)
	local d = model and dresses[model]
	if model and not d then
		douse(model) -- interrompido antes de se transformar
	end
	if d and not d.leaving then
		d.leaving = os.clock()
		for _, e in ipairs(d.emitters) do
			e.Enabled = false
		end
		kit.embers(d.root.Position, VIOLET, 34, 14, 8)
		kit.groundRing(floorOf(d.root.Position), VIOLET, 9, 0.5, 0.4)
	end
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for model, d in pairs(dresses) do
		if not model.Parent or not d.root.Parent then
			undress(d)
			continue
		end
		if now > d.finish and not d.leaving then
			VfxRegente.undress(model)
		end
		local t = now - d.born
		local show = math.clamp(t / 0.45, 0, 1)
		if d.leaving then
			show = 1 - math.clamp((now - d.leaving) / 0.7, 0, 1)
			if show <= 0 then
				undress(d)
				continue
			end
		end
		if show < 1 or t < 0.6 then
			for _, p in ipairs(d.parts) do
				p.Transparency = 1 - show
			end
			for _, p in ipairs(d.orbit) do
				p.Transparency = 1 - show
			end
		end
		for i, f in ipairs(d.flames) do
			local k = (t * 0.8 + f.phase) % 1
			local s = V(f.width * (0.7 + 0.3 * k), f.tall * (0.25 + 0.75 * k), f.width * (0.7 + 0.3 * k))
			f.part.Size = f.size * s
			f.part.CFrame = CFrame.new(d.root.Position - V(0, f.low, 0)) * CFrame.Angles(0, t * (if i % 2 == 0 then -0.9 else 0.6) + i * 2, 0) * CFrame.new(f.offset * s)
			f.part.Transparency = 1 - show * math.sin(k * math.pi) ^ 0.5 * 0.85
		end
		local move = d.root.AssemblyLinearVelocity
		local back = d.root.CFrame:VectorToObjectSpace(move)
		local wind = math.clamp(-back.Z / 24, 0, 1.6)
		for _, w in ipairs(d.welds) do
			if w.kind == "Strip" then
				local lift = 8 + math.abs(w.k) * 2 + wind * 40 + math.clamp(-move.Y * 0.8, -6, 50) + sin(t * 2.3 + w.k * 0.9) * (3 + wind * 5)
				w.weld.C0 = w.base * CFrame.Angles(-rad(lift), 0, rad(w.k * (5 + wind * 3) + sin(t * 1.7 + w.k) * 2))
			elseif w.kind == "Crown" then -- a coroa flutua e gira devagar
				w.weld.C0 = w.base * CFrame.new(0, sin(t * 1.8) * 0.05 + (1 - show) * 1.6, 0) * CFrame.Angles(0, sin(t * 0.5) * 0.3, 0)
			elseif w.kind == "Dial" then -- o mostrador se abre atrás dos ombros
				w.weld.C0 = w.base * CFrame.new(0, 0, sin(t * 1.4) * 0.04) * CFrame.Angles(0, 0, (1 - show) * 2.4 + sin(t * 0.7) * 0.05)
			end
		end
		local center, count = d.root.Position, #d.orbit
		local cfs = table.create(count)
		for i = 1, count do
			local a = t * 1.5 + i / count * TAU
			local r = 3.6 + (1 - show) * 5
			local at = center + V(cos(a) * r, sin(a * 2 + i) * 0.7 + 0.3, sin(a) * r)
			cfs[i] = CFrame.lookAt(at, at + V(-sin(a), 0.25, cos(a)))
		end
		if count > 0 then
			workspace:BulkMoveTo(d.orbit, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		d.lamp.Brightness = (0.8 + sin(t * 3) * 0.2) * show
	end
end)

return VfxRegente
