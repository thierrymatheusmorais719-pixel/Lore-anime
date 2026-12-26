--!strict
-- VfxFormas (ModuleScript) — ReplicatedStorage > Modules > VfxFormas
-- Peças de efeito reutilizáveis, feitas de Beams finos, para qualquer golpe: aros, arcos de vento, estrelas de impacto, pontas,
-- raios em zigue-zague, meteoros e cratera. Roda só no CLIENTE. As peças simples (clarão, poeira, destroços) vêm do módulo Vfx.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local kit = Vfx.kit
local TEX = kit.TEX

local VfxFormas = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local TAU = math.pi * 2
local V = Vector3.new

local function rand(a: number, b: number): number
	return a + (b - a) * math.random()
end
VfxFormas.rand = rand

-- chama fn(0..1, dt) a cada quadro durante `time` segundos; quem chama fica esperando
function VfxFormas.animate(time: number, fn: (t: number, dt: number) -> ())
	local t0 = os.clock()
	local dt = 0
	while true do
		local t = math.clamp((os.clock() - t0) / time, 0, 1)
		fn(t, dt)
		if t >= 1 then
			return
		end
		dt = task.wait()
	end
end

-- ponto do chão embaixo de `pos` (ou a altura de reserva, se não houver chão por perto)
local function scenery(): RaycastParams -- só o cenário: sem efeitos, inimigos nem jogadores
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	for _, name in ipairs({ "LocalFx", "Enemies", "SceneryLife", "BossFx" }) do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	return params
end
function VfxFormas.floor(pos: Vector3, fallback: number): Vector3
	local hit = workspace:Raycast(V(pos.X, fallback + 7, pos.Z), V(0, -26, 0), scenery())
	return V(pos.X, if hit then hit.Position.Y else fallback, pos.Z)
end
-- o mesmo, para corpos gigantes: procura o chão até `reach` studs acima e abaixo de `pos`
function VfxFormas.land(pos: Vector3, reach: number): Vector3
	local hit = workspace:Raycast(pos + V(0, reach, 0), V(0, -2 * reach, 0), scenery())
	return if hit then V(pos.X, hit.Position.Y, pos.Z) else pos
end

--------------------------------------------------------------------------------
-- ARO: círculo de Beams preso em `host`, com raio que pode mudar a cada quadro
--------------------------------------------------------------------------------
export type Hoop = { size: (k: number) -> (), fade: (k: number) -> () }
-- `alpha` = transparência da luz em volta; o miolo do traço é sempre claro
function VfxFormas.hoop(host: BasePart, tilt: CFrame, radius: number, width: number, color: Color3, alpha: number, z: number?): Hoop
	local atts, beams = {}, {}
	for i = 0, 3 do
		local t = i * math.pi / 2
		local a = kit.at(host)
		local base = tilt * CFrame.Angles(0, -t - math.pi / 2, 0)
		local dir = tilt * V(math.cos(t), 0, math.sin(t))
		a.CFrame = base + dir * radius
		table.insert(atts, { a = a, base = base, dir = dir })
	end
	for i = 1, 4 do
		for order, layer in ipairs({ { 3.6, color, math.min(1, alpha + 0.35) }, { 1, kit.core(color), alpha } }) do
			local w = width * (layer[1] :: number)
			local b = kit.beam(host, atts[i].a, atts[i % 4 + 1].a, ColorSequence.new(layer[2] :: Color3), w, w, NumberSequence.new(layer[3] :: number), if order == 1 then TEX.glow else nil)
			b.CurveSize0, b.CurveSize1, b.Segments = radius * kit.ARC, radius * kit.ARC, 10
			b.ZOffset = (z or 0) + order * 0.05
			b.LightEmission = 0.85
			table.insert(beams, { b = b, w = w })
		end
	end
	return {
		size = function(k: number)
			for _, p in ipairs(atts) do
				p.a.CFrame = p.base + p.dir * radius * k
			end
			for _, s in ipairs(beams) do
				s.b.CurveSize0, s.b.CurveSize1 = radius * kit.ARC * k, radius * kit.ARC * k
			end
		end,
		fade = function(k: number)
			for _, s in ipairs(beams) do
				s.b.Width0, s.b.Width1 = s.w * k, s.w * k
			end
		end,
	}
end

--------------------------------------------------------------------------------
-- ARCO: pedaço de círculo que nasce e morre em ponta, como um risco de vento
--------------------------------------------------------------------------------
function VfxFormas.arc(host: BasePart, tilt: CFrame, radius: number, from: number, sweep: number, width: number, color: Color3, alpha: number, life: number)
	local half = sweep / 2
	local function point(t: number): Attachment
		local a = kit.at(host)
		a.CFrame = tilt * (CFrame.Angles(0, -t - math.pi / 2, 0) + V(math.cos(t), 0, math.sin(t)) * radius)
		return a
	end
	local a, m, b = point(from), point(from + half), point(from + sweep)
	local curve = radius * 4 / 3 * math.tan(half / 4)
	for i, s in ipairs({ kit.beam(host, a, m, ColorSequence.new(color), 0, width, NumberSequence.new(1, alpha)), kit.beam(host, m, b, ColorSequence.new(color), width, 0, NumberSequence.new(alpha, 1)) }) do
		s.CurveSize0, s.CurveSize1, s.Segments, s.LightEmission = curve, curve, 10, 0.7
		kit.tween(s, life, if i == 1 then { Width1 = 0 } else { Width0 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
end

-- REDEMOINHO: riscos finos de vento girando em volta de `cf` (o eixo Y de `cf` é o eixo do giro)
function VfxFormas.swirl(cf: CFrame, radius: number, count: number, width: number, color: Color3, life: number)
	local host = kit.anchor(cf, life + 0.1)
	for i = 1, count do
		VfxFormas.arc(host, CFrame.new(0, rand(-0.25, 0.25) * radius, 0) * CFrame.Angles(rand(-0.35, 0.35), 0, rand(-0.35, 0.35)), radius * rand(0.65, 1.1), i / count * TAU + rand(0, 0.8), rand(0.9, 2), width * rand(0.5, 1.2),
			color, 0.1, life * rand(0.7, 1))
	end
	kit.tween(host, life, { CFrame = cf * CFrame.Angles(0, -rand(2.4, 3.6), 0) }, Enum.EasingStyle.Quad)
end

-- CÚPULA DE VENTO: fitas largas curvas que abrem em volta de um impacto e se desfazem
function VfxFormas.windDome(center: Vector3, radius: number, count: number, width: number, color: Color3, life: number)
	for i = 1, count do
		local host = kit.anchor(CFrame.new(center), life + 0.1)
		local a = i / count * TAU + rand(0, 0.5)
		-- cada fita fica em pé (ou quase), virada para um lado
		local tilt = CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(90) + rand(-0.5, 0.5), 0, 0)
		VfxFormas.arc(host, tilt, radius * rand(0.55, 1.05), rand(-0.3, 0.9) + math.pi, rand(1.2, 2.3), width * rand(0.35, 1.25), color, 0.15, life * rand(0.65, 1))
		host.CFrame = CFrame.new(center) * CFrame.Angles(0, -0.5, 0)
		kit.tween(host, life, { CFrame = CFrame.new(center) * CFrame.Angles(rand(-0.3, 0.3), rand(0.5, 1.5), 0) }, Enum.EasingStyle.Quart)
	end
end

--------------------------------------------------------------------------------
-- PONTAS E ESTRELAS
--------------------------------------------------------------------------------
-- pontas retas saindo do centro para todos os lados; dark = traço preto por cima (recorte de quadrinho)
function VfxFormas.spikes(pos: Vector3, color: Color3, count: number, from: number, to: number, width: number, life: number)
	local host = kit.anchor(CFrame.new(pos), life + 0.1)
	local dark = color.R + color.G + color.B < 0.2
	for i = 1, count do
		local a, y = i / count * TAU + rand(0, 0.6), rand(-0.75, 0.9)
		local flat = math.sqrt(1 - y * y)
		local dir = V(math.cos(a) * flat, y, math.sin(a) * flat)
		local len = to * rand(0.45, 1)
		local root, tip = kit.at(host, dir * from), kit.at(host, dir * (from + (len - from) * 0.35))
		kit.tween(tip, life * 0.4, { Position = dir * len }, Enum.EasingStyle.Quart)
		kit.tween(root, life, { Position = dir * (from + (len - from) * 0.7) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local b = kit.beam(host, root, tip, ColorSequence.new(color), width * rand(0.4, 1.2), 0, NumberSequence.new(0, if dark then 0.2 else 0.5))
		b.Segments, b.LightEmission, b.ZOffset = 1, if dark then 0 else 0.9, if dark then 0.6 else 0.3
		kit.tween(b, life, { Width0 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
end

-- ESTRELA DE IMPACTO: clarão branco com pontas grossas e irregulares, que dura só um instante
function VfxFormas.starburst(pos: Vector3, size: number, color: Color3, life: number)
	kit.pop(pos, color, math.min(size * 4, 42), math.max(0.22, life * 1.4))
	local host = kit.anchor(CFrame.new(pos), life + 0.35)
	local a = kit.at(host)
	kit.emitter(a, TEX.glow, WHITE, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0), Size = kit.seq(0, size * 1.5, 0.3, size * 2.1, 1, size * 0.6), Transparency = kit.seq(0, 0, 0.5, 0.05, 1, 1), Brightness = 4,
		LightEmission = 0.8, ZOffset = 1 }):Emit(3)
	kit.emitter(a, TEX.star, WHITE, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0), Size = kit.seq(0, size * 2, 0.35, size * 4.2, 1, size), Transparency = kit.seq(0, 0, 0.6, 0.1, 1, 1), Brightness = 3, ZOffset = 1.5 }):Emit(2)
	kit.emitter(a, TEX.glow, color, { Lifetime = NumberRange.new(life * 1.5), Speed = NumberRange.new(0), Size = kit.seq(0, size * 2, 1, size * 3.6), Transparency = kit.seq(0, 0.45, 1, 1), ZOffset = -0.5 }):Emit(1)
	VfxFormas.spikes(pos, WHITE, 13, size * 0.1, size * 2.4, size * 0.62, life)
	VfxFormas.spikes(pos, color, 7, size * 0.2, size * 3.1, size * 0.22, life * 1.3)
	kit.sparks(pos, color, math.ceil(size * 5), size * 22)
	kit.light(host, color, size * 9, life * 1.4)
end

-- ESTOCADA: lança de luz que sai do punho para a frente
function VfxFormas.thrust(from: Vector3, dir: Vector3, length: number, width: number, color: Color3, life: number)
	local host = kit.anchor(CFrame.new(from), life + 0.1)
	local back, mid, tip = kit.at(host, dir * -length * 0.18), kit.at(host, dir * length * 0.12), kit.at(host, dir * length * 0.3)
	kit.tween(mid, life * 0.4, { Position = dir * length * 0.4 }, Enum.EasingStyle.Quart)
	kit.tween(tip, life * 0.35, { Position = dir * length }, Enum.EasingStyle.Quart)
	for order, layer in ipairs({ { 2.6, color, 0.7 }, { 1, WHITE, 0 } }) do
		local w = width * (layer[1] :: number)
		for i, b in ipairs({ kit.beam(host, back, mid, ColorSequence.new(layer[2] :: Color3), 0, w, NumberSequence.new(1, layer[3] :: number)), kit.beam(host, mid, tip, ColorSequence.new(layer[2] :: Color3), w, 0, NumberSequence.new(layer[3] :: number)) }) do
			b.Segments, b.LightEmission, b.ZOffset = 1, 0.9, order * 0.2
			kit.tween(b, life, if i == 1 then { Width1 = 0 } else { Width0 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end
end

--------------------------------------------------------------------------------
-- METEOROS: cacos de luz atirados para longe, com cauda comprida, que caem em arco
--------------------------------------------------------------------------------
function VfxFormas.meteors(pos: Vector3, color: Color3, count: number, speed: number, size: number, floor: number)
	type Shot = { p: Vector3, v: Vector3, head: Attachment, tail: Attachment, beams: { Beam }, life: number }
	local host = kit.anchor(CFrame.new(pos), 3.4)
	local shots: { Shot } = {}
	for i = 1, count do
		local a = i / count * TAU + rand(0, 0.5)
		local out, up = V(math.cos(a), 0, math.sin(a)), rand(0.55, 1.5)
		local s = size * rand(0.4, 1.2)
		local head, tail = kit.at(host), kit.at(host)
		local beams = {}
		for order, layer in ipairs({ { 2.6, color, 0.72 }, { 1, WHITE, 0.05 } }) do
			local b = kit.beam(host, head, tail, ColorSequence.new(layer[2] :: Color3), s * (layer[1] :: number), 0, NumberSequence.new(layer[3] :: number, 1))
			b.Segments, b.LightEmission, b.ZOffset = 1, 0.95, order * 0.1
			table.insert(beams, b)
		end
		table.insert(shots, { p = V(0, 0, 0), v = (out + V(0, up, 0)).Unit * speed * rand(0.55, 1.15), head = head, tail = tail, beams = beams, life = rand(1.5, 2.6) })
	end
	task.spawn(function()
		local t0 = os.clock()
		while #shots > 0 and host.Parent do
			local dt = math.min(task.wait(), 0.05)
			local age = os.clock() - t0
			for i = #shots, 1, -1 do
				local s = shots[i]
				s.v += V(0, -38 * dt, 0)
				s.p += s.v * dt
				s.head.Position = s.p
				s.tail.Position = s.p - s.v * math.min(0.17, age)
				if pos.Y + s.p.Y < floor or age > s.life then
					if age <= s.life then
						kit.sparks(pos + s.p, color, 5, 14)
					end
					for _, b in ipairs(s.beams) do
						kit.tween(b, 0.15, { Width0 = 0 })
					end
					table.remove(shots, i)
				end
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- CRATERA: buraco escuro com energia rodando dentro, borda de pedras erguidas e rachaduras retas brilhando
--------------------------------------------------------------------------------
-- `open` = o buraco é de verdade: ficam só as lajes e as rachaduras em volta dele
function VfxFormas.crater(ground: Vector3, radius: number, color: Color3, life: number, open: boolean?)
	local soil = kit.soil(ground)
	local up = ground + V(0, 0.1, 0)
	local flat = CFrame.Angles(0, 0, math.rad(90)) -- cilindro deitado
	local pit = (if kit.stony() then kit.pit(up, radius * 1.02, color:Lerp(BLACK, 0.86), life + 1) else nil) or kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, color:Lerp(BLACK, 0.9), V(0.16, radius * 0.4, radius * 0.4), CFrame.new(up) * flat, life + 1)
	local carved = pit.Name == "RochasCova"
	if not carved then
		kit.tween(pit, 0.25, { Size = V(0.16, radius * 1.7, radius * 1.7) }, Enum.EasingStyle.Quart)
	end
	local host = kit.anchor(CFrame.new(up + V(0, 0.14, 0)), life + 1)
	local a = kit.at(host)
	local whirl = kit.emitter(a, TEX.vortex, color, { Rate = 7, Lifetime = NumberRange.new(1.2), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Size = kit.seq(0, radius * 1.7, 1, radius * 0.3), RotSpeed = NumberRange.new(160, 220), Transparency = kit.seq(0, 1, 0.3, 0.45, 1, 1), LightEmission = 0.9, Brightness = 2 })
	if open then
		pit.Transparency, whirl.Enabled = 1, false
	else
		whirl:Emit(3)
	end
	local edge = VfxFormas.hoop(host, CFrame.new(0, 0.1, 0), radius * 0.86, 0.22, color, if open or carved then 1 else 0.1)
	-- pedras: duas fileiras de lajes tombadas para fora
	local slabs = {}
	for row = 0, 1 do
		local n = if row == 0 then 15 else 11
		for i = 1, n do
			local t = (i + rand(0, 0.7)) / n * TAU
			local s = radius * rand(0.13, 0.26) * (if row == 0 then 1 else 0.7)
			local spot = ground + V(math.cos(t), 0, math.sin(t)) * radius * (if row == 0 then rand(0.86, 1.04) else rand(1.1, 1.38))
			local lean = CFrame.new(spot) * CFrame.Angles(0, -t, 0) * CFrame.Angles(0, 0, -rand(0.35, 1)) * CFrame.Angles(rand(-0.3, 0.3), rand(-0.6, 0.6), 0)
			local slab = kit.solid(Enum.PartType.Block, soil.material, soil.color:Lerp(BLACK, rand(0.1, 0.4)):Lerp(color, 0.12), V(s * 1.7, s * 0.6, s * rand(1, 1.7)), lean - V(0, s * 2, 0), life + 1)
			kit.tween(slab, rand(0.12, 0.26), { CFrame = lean }, Enum.EasingStyle.Quart)
			table.insert(slabs, { p = slab, cf = lean, s = s })
		end
	end
	-- rachaduras compridas e quase retas, com a luz no fundo
	local cracks = {}
	if kit.stony() then
		kit.cracks(ground, radius * 1.95, color, 13, life * 0.9, true)
	end
	for i = 1, if kit.stony() then 0 else 13 do
		local t = (i + rand(0, 0.7)) / 13 * TAU
		local from, reach = radius * 0.8, radius * rand(0.7, 1.5)
		for step = 1, 2 do
			local dir = V(math.cos(t), 0, math.sin(t))
			local p, len = up + dir * from, reach / 2
			local cf = CFrame.lookAt(p + dir * len / 2, p + dir * len)
			local w = if step == 1 then 0.34 else 0.18
			kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, soil.color:Lerp(BLACK, 0.8), V(w * 2.6, 0.06, len * 1.05), cf, life + 0.8)
			table.insert(cracks, kit.solid(Enum.PartType.Block, Enum.Material.Neon, color, V(w, 0.12, len * 1.02), cf, life + 0.8))
			from += len
			t += rand(-0.09, 0.09)
		end
	end
	task.delay(life * 0.55, function()
		whirl.Enabled = false
		for _, c in ipairs(cracks) do
			kit.tween(c, life * 0.4, { Color = color:Lerp(BLACK, 0.8), Size = V(0.03, 0.1, c.Size.Z) })
		end
	end)
	task.delay(life - 0.3, function()
		edge.fade(0)
		kit.tween(pit, 0.9, { Transparency = 1 })
		for _, s in ipairs(slabs) do
			kit.tween(s.p, rand(0.6, 1), { CFrame = s.cf - V(0, s.s * 2.4, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end)
end

return VfxFormas
