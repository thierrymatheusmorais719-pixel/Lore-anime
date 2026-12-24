--!strict
-- VfxArtes (ModuleScript) — ReplicatedStorage > Modules > VfxArtes
-- Efeitos das artes da Guerra Índigo e do arsenal do Colosso. Só desenha (roda no cliente); os tempos vêm do GameConfig.
-- Desenho original: fogo índigo com miolo dourado, olho de eclipse, sombras com lança e meteoros esculpidos (SeaMeshes.Meteoro).

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rand = Vector3.new, Formas.rand
local TAU = math.pi * 2

local VfxArtes = {}
local INDIGO, VIOLET, SKY, ICE = Color3.fromRGB(70, 88, 246), Color3.fromRGB(124, 70, 236), Color3.fromRGB(120, 190, 255), Color3.fromRGB(214, 240, 255)
local GOLD, AMBER, LAVA = Color3.fromRGB(255, 212, 120), Color3.fromRGB(255, 164, 60), Color3.fromRGB(255, 96, 24)
local SOOT, SMOKE, DUST = Color3.fromRGB(26, 22, 30), Color3.fromRGB(84, 78, 90), Color3.fromRGB(180, 172, 164)

local function flatOf(dir: Vector3): Vector3
	local f = V(dir.X, 0, dir.Z)
	return if f.Magnitude > 0.05 then f.Unit else V(0, 0, -1)
end
local function smoke(pos: Vector3, spread: number, size: number, count: number, life: number, color: Color3)
	kit.smoke(kit.at(kit.anchor(CFrame.new(pos), life + 0.6)), spread, size, count, life, color)
end
-- distorção do ar: uma esfera de vidro quase invisível, que entorta o que está atrás dela, abre e some
local function warp(pos: Vector3, radius: number, time: number)
	local lens = kit.solid(Enum.PartType.Ball, Enum.Material.Glass, Color3.new(1, 1, 1), Vector3.one * radius * 0.5, CFrame.new(pos), time + 0.05)
	lens.Transparency = 0.93
	kit.tween(lens, time, { Size = Vector3.one * radius * 2, Transparency = 1 }, Enum.EasingStyle.Quart)
end
VfxArtes.warp = warp

-- FOGO VOLUMÉTRICO: três camadas no mesmo emissor de base larga (miolo dourado, corpo índigo, fuligem). `rate` por segundo
type Flame = { host: BasePart, list: { ParticleEmitter }, sheets: { { b: Beam, tip: Attachment, home: Vector3, seed: number, w: number } } }
local function flame(cf: CFrame, width: number, height: number, rate: number, life: number): Flame
	local host = kit.anchor(cf, life + 2.4, V(width, 0.6, 3))
	local up = { EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(12, 12) }
	local function layer(texture: string, props: { [string]: any }): ParticleEmitter
		for k, v in pairs(up) do
			props[k] = v
		end
		return kit.emitter(host, texture, INDIGO, props)
	end
	-- corpo do fogo: línguas largas de luz, do ouro na base ao índigo na ponta, que dançam (ver lick)
	local sheets = {}
	for i = 1, 4 do
		local x = (i - 2.5) / 4 * width + rand(-0.6, 0.6)
		local tall = height * rand(0.95, 1.55)
		local root, tip = kit.at(host, V(x, -0.4, rand(-1, 1))), kit.at(host, V(x, tall, rand(0, 3)))
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, 0, math.rad(90))
		tip.CFrame = CFrame.new(tip.Position) * CFrame.Angles(0, 0, math.rad(90))
		local w = width / 4 * rand(1.7, 2.5)
		local b = kit.beam(host, root, tip, ColorSequence.new({ ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.28, AMBER:Lerp(VIOLET, 0.5)), ColorSequenceKeypoint.new(0.6, INDIGO), ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 30, 150)) }), w, w * 0.12, kit.seq(0, 0.12, 0.5, 0.3, 1, 1), TEX.glow)
		b.CurveSize0, b.CurveSize1, b.Segments, b.LightEmission, b.Brightness = tall * 0.4, tall * 0.3, 8, 0.6, 2
		table.insert(sheets, { b = b, tip = tip, home = tip.Position, seed = rand(0, 9), w = w })
	end
	return { host = host, sheets = sheets, list = {
		layer(TEX.fireball, { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.22, VIOLET), ColorSequenceKeypoint.new(1, INDIGO) }), Rate = rate * 1.5, Lifetime = NumberRange.new(0.35, 0.75), Speed = NumberRange.new(height * 0.7, height * 1.7), RotSpeed = NumberRange.new(-90, 90),
			Size = kit.seq(0, height * 0.45, 0.3, height * 0.85, 1, height * 0.2), Transparency = kit.seq(0, 0.1, 0.5, 0.35, 1, 1), LightEmission = 0.85, Brightness = 3 }),
		layer(TEX.energy, { Color = ColorSequence.new(VIOLET:Lerp(GOLD, 0.35), INDIGO), Rate = rate * 1.1, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(height * 0.9, height * 2), RotSpeed = NumberRange.new(-50, 50),
			Size = kit.seq(0, height * 0.5, 0.3, height, 1, height * 0.15), Transparency = kit.seq(0, 0, 0.5, 0.2, 1, 1), Brightness = 5, ZOffset = 0.5 }),
		layer(TEX.smoke, { Color = ColorSequence.new(SOOT, SMOKE), Rate = rate * 0.22, Lifetime = NumberRange.new(0.9, 1.7), Speed = NumberRange.new(height * 0.8, height * 1.3),
			Size = kit.seq(0, height * 0.4, 1, height * 1.4), Transparency = kit.seq(0, 1, 0.25, 0.6, 1, 1), LightEmission = 0, LightInfluence = 1, ZOffset = -1 }),
	} }
end
-- balança as línguas; chamar a cada quadro
local function lick(f: Flame)
	local now = os.clock()
	for _, s in ipairs(f.sheets) do
		local k = 0.82 + 0.18 * math.sin(now * 13 + s.seed) + 0.1 * math.sin(now * 23 + s.seed * 2)
		s.tip.Position = V(s.home.X + math.sin(now * 7 + s.seed) * s.w * 0.4, s.home.Y * k, s.home.Z)
		s.b.Width0 = s.w * (0.9 + 0.15 * math.sin(now * 17 + s.seed))
	end
end
local function quench(f: Flame)
	for _, s in ipairs(f.sheets) do
		kit.tween(s.b, 0.35, { Width0 = 0, Width1 = 0 })
	end
	for _, e in ipairs(f.list) do
		e.Enabled = false
	end
end

--------------------------------------------------------------------------------
-- METEOROS
--------------------------------------------------------------------------------
-- cacos do chão atirados em arco, que batem, rolam e somem
local function chunks(ground: Vector3, radius: number, count: number, force: number, size: number)
	local soil = kit.soil(ground)
	local list = {}
	for i = 1, count do
		local a = (i + rand(0, 0.8)) / count * TAU
		local s = size * rand(0.5, 1.6)
		local p = kit.solid(Enum.PartType.Block, soil.material, soil.color:Lerp(SOOT, rand(0.05, 0.45)), V(s, s * rand(0.6, 1), s * rand(0.7, 1.3)), CFrame.new(ground), 3.4)
		table.insert(list, { p = p, at = ground + V(math.cos(a), 0, math.sin(a)) * radius * rand(0.2, 0.7), v = V(math.cos(a), 0, math.sin(a)) * force * rand(0.35, 1) + V(0, force * rand(0.6, 1.3), 0), spin = V(rand(-7, 7), rand(-7, 7), rand(-7, 7)), turn = CFrame.identity, low = ground.Y + s * 0.3 })
	end
	task.spawn(function()
		Formas.animate(3, function(t, dt)
			for _, c in ipairs(list) do
				c.v += V(0, -95 * dt, 0)
				c.at += c.v * dt
				c.turn *= CFrame.Angles(c.spin.X * dt, c.spin.Y * dt, c.spin.Z * dt)
				if c.at.Y < c.low and c.v.Y < 0 then
					c.at = V(c.at.X, c.low, c.at.Z)
					c.v = V(c.v.X * 0.45, if c.v.Y < -14 then -c.v.Y * 0.3 else 0, c.v.Z * 0.45)
					c.spin *= 0.4
				end
				c.p.CFrame = CFrame.new(c.at - V(0, math.max(0, t - 0.85) * 12, 0)) * c.turn
			end
		end)
	end)
end

-- a rocha cai de `from` até `ground` em `time` segundos, com cauda de fogo e fumaça
local function rock(from: Vector3, ground: Vector3, size: number, time: number)
	local cf = CFrame.lookAt(from, ground)
	local host = kit.anchor(cf, time + 2.6)
	local parts: { { part: BasePart, off: CFrame } } = {}
	local pieces = SeaMesh.pieces("Meteoro")
	local parent = host.Parent :: Instance
	for name, piece in pairs(pieces) do
		local p, off = SeaMesh.clone(piece, size / 10, parent)
		p.Name = "Meteoro" .. name
		p.CFrame = cf
		game:GetService("Debris"):AddItem(p, time + 0.04)
		table.insert(parts, { part = p, off = off })
	end
	local a = kit.at(host)
	local tails = {
		kit.emitter(a, TEX.fireball, LAVA, { Color = kit.cooling(GOLD, LAVA), Rate = 85, Lifetime = NumberRange.new(0.35, 0.9), Speed = NumberRange.new(4, 18), Size = kit.seq(0, size * 2, 0.4, size * 1.5, 1, size * 0.3), RotSpeed = NumberRange.new(-120, 120),
			Transparency = kit.seq(0, 0.25, 0.6, 0.5, 1, 1), Brightness = 3.5, ZOffset = -size }),
		kit.emitter(a, TEX.smoke, SMOKE, { Rate = 50, Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(2, 10), Size = kit.seq(0, size * 1.4, 1, size * 3.6), RotSpeed = NumberRange.new(-30, 30), Transparency = kit.seq(0, 1, 0.12, 0.45, 1, 1),
			LightEmission = 0, LightInfluence = 1, ZOffset = -size * 1.5 }),
		kit.emitter(a, TEX.glow, GOLD, { Rate = 70, Lifetime = NumberRange.new(0.5, 1.4), Speed = NumberRange.new(10, 46), Size = kit.seq(0, 1.6, 1, 0), Transparency = kit.seq(0, 0, 1, 1), LightEmission = 1, Brightness = 4 }),
	}
	kit.light(host, LAVA, 60, time, true)
	local back = (from - ground).Unit
	for i = 1, 10 do -- cauda: fitas de luz apontando para trás
		local turn = i / 10 * TAU
		local side = (cf.RightVector * math.cos(turn) + cf.UpVector * math.sin(turn)) * size * (if i % 3 == 0 then 0.25 else 0.85)
		local b = kit.beam(host, kit.at(host, side), kit.at(host, side * 0.3 + back * size * rand(4, 8)), ColorSequence.new(if i % 3 == 0 then GOLD else LAVA, Color3.fromRGB(150, 26, 12)), size * rand(0.8, 1.3), 0.2, NumberSequence.new(0.15, 1))
		b.LightEmission, b.Segments, b.ZOffset = 0.35, 4, -size
	end
	task.spawn(function()
		local spin = CFrame.Angles(rand(0, 6), rand(0, 6), 0)
		Formas.animate(time, function(t)
			local at = from:Lerp(ground + V(0, size * 0.35, 0), t ^ 1.7)
			host.CFrame = CFrame.new(at)
			local turn = CFrame.new(at) * spin * CFrame.Angles(t * 2.2, t * 1.1, 0)
			for _, p in ipairs(parts) do
				p.part.CFrame = turn * p.off
			end
		end)
		for _, e in ipairs(tails) do
			e.Enabled = false
		end
		for _, b in ipairs(host:GetChildren()) do
			if b:IsA("Beam") then
				kit.tween(b, 0.2, { Width0 = 0 })
			end
		end
	end)
end

-- o impacto: clarão, onda de choque, distorção, cratera, cacos e a coluna de fumaça. `power` 1 = Meteoro, 1.4 = segundo dos gêmeos
local function crash(ground: Vector3, radius: number, power: number)
	local center = ground + V(0, 4, 0)
	kit.dome(center, LAVA, radius * power, 0.9)
	kit.puffs(center, radius * 0.9, radius * 0.55 * power, GOLD, LAVA, 16, 1.1)
	Formas.starburst(center, radius * 0.4 * power, GOLD, 0.22)
	warp(center, radius * 1.6 * power, 0.7)
	Formas.crater(ground, radius * 0.7, LAVA, 6)
	Formas.windDome(center, radius * 1.25 * power, 10, 1.8, GOLD, 0.7)
	for i = 0, 2 do
		task.delay(i * 0.12, function()
			kit.groundRing(ground, if i == 1 then GOLD else LAVA, radius * (1.5 + i * 0.5) * power, 0.7, 1.8 - i * 0.4)
		end)
	end
	chunks(ground, radius, math.floor(22 * power), 62, 3)
	kit.debris(ground, radius * 0.7, 36, 66, 1.8)
	kit.sparks(center, GOLD, 120, radius * 5)
	kit.embers(center, AMBER, 110, 66, 12)
	kit.dust(ground, radius * 1.7 * power, DUST)
	kit.scorch(ground, radius * 1.2, 6)
	task.delay(0.22, function()
		smoke(center + V(0, 6, 0), radius * 0.8, 17, 18, 3.4, SOOT)
		smoke(center + V(0, 24, 0), radius * 0.55, 21, 12, 4, SMOKE)
	end)
end

-- monta a malha do meteoro antes do primeiro uso
function VfxArtes.preload()
	SeaMesh.pieces("Meteoro")
end

local function openSky(at: Vector3, face: CFrame, size: number)
	kit.flash(at, GOLD, size * 0.7)
	kit.ring(face * CFrame.Angles(math.rad(90), 0, 0), AMBER, size * 0.4, size * 3, 0.9, 1.6)
	smoke(at, size * 1.6, size * 1.1, 10, 1.8, SMOKE)
end

-- METEORO CELESTIAL (X): `fall` = segundos da invocação ao impacto
function VfxArtes.meteor(hit: Vector3, dir: Vector3, radius: number, charge: number, fall: number)
	if not kit.visible(hit) then
		return
	end
	local ground = Formas.floor(hit, hit.Y + kit.GROUND.Y)
	kit.sigil(ground, AMBER, GOLD, radius, fall)
	local from = ground - flatOf(dir) * 95 + V(0, 190, 0)
	task.delay(charge * 0.35, function()
		openSky(from, CFrame.lookAt(from, ground), 26)
		rock(from, ground, radius * 0.46, fall - charge * 0.35)
	end)
	task.delay(fall, function()
		crash(ground, radius, 1)
	end)
end

-- CÉUS GÊMEOS (3): o segundo é maior e cai em cima do primeiro
function VfxArtes.twins(hit: Vector3, dir: Vector3, radius: number, charge: number, fall: number, gap: number)
	if not kit.visible(hit) then
		return
	end
	local ground = Formas.floor(hit, hit.Y + kit.GROUND.Y)
	kit.sigil(ground, INDIGO, GOLD, radius * 1.2, charge + fall + gap)
	local side = V(-dir.Z, 0, dir.X)
	for n = 1, 2 do
		local from = ground - flatOf(dir) * 70 + side * (if n == 1 then -60 else 45) + V(0, 230 + n * 20, 0)
		task.delay(charge + (n - 1) * gap, function()
			openSky(from, CFrame.lookAt(from, ground), 26 + n * 8)
			rock(from, ground + V(0, (n - 1) * 4, 0), radius * (0.34 + n * 0.1), fall)
			task.wait(fall)
			crash(ground, radius * (if n == 1 then 0.8 else 1.1), if n == 1 then 0.9 else 1.35)
			if n == 2 then
				for i = 1, 8 do
					local a = i / 8 * TAU
					local h = rand(26, 44)
					kit.tongue(ground + V(math.cos(a), 0, math.sin(a)) * radius * 0.5, h, V(math.cos(a), 0, math.sin(a)) * h * 0.2, LAVA, GOLD, h * 0.28, 1.6)
				end
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- MURALHA DE CHAMAS (1): a parede nasce, avança `range` studs e desaba
--------------------------------------------------------------------------------
function VfxArtes.wall(origin: Vector3, dir: Vector3, half: number, range: number, speed: number, charge: number)
	if not kit.visible(origin) then
		return
	end
	local ground = origin + kit.GROUND
	local face = CFrame.lookAt(ground, ground + dir)
	-- preparação: as brasas correm para as mãos
	local focus = kit.anchor(CFrame.new(origin + dir * 2), charge + 0.4)
	kit.light(focus, INDIGO, 24, charge, true)
	Formas.swirl(face * CFrame.new(0, 3, -2) * CFrame.Angles(math.rad(90), 0, 0), 5, 6, 0.4, GOLD, charge)
	task.delay(charge, function()
		local travel = range / speed
		kit.flash(origin + dir * 4, GOLD, 9)
		kit.groundRing(ground, INDIGO, 16, 0.4, 1)
		warp(origin + dir * 6, 16, 0.4)
		local COLUMNS = 7
		local list = {}
		for i = 1, COLUMNS do
			local x = ((i - 0.5) / COLUMNS * 2 - 1) * half
			local tall = 23 + rand(-2, 5) - math.abs(x) / half * 4
			local f = flame(face * CFrame.new(x, 0.4, -4), half * 2 / COLUMNS * 1.25, tall, 26, travel + 0.5)
			table.insert(list, { f = f, x = x, tall = tall, seed = rand(0, 6) })
			if i % 3 == 2 then
				kit.light(f.host, if i == 5 then GOLD else INDIGO, 44, travel + 0.3, true)
			end
		end
		local crest = kit.anchor(face, travel + 1)
		kit.emitter(crest, TEX.glow, GOLD, { Rate = 60, Lifetime = NumberRange.new(0.6, 1.4), Speed = NumberRange.new(8, 30), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(40, 40), Acceleration = V(0, 10, 0), Size = kit.seq(0, 0.7, 1, 0),
			Transparency = kit.seq(0, 0, 1, 1), LightEmission = 1, Brightness = 4 })
		crest.Size = V(half * 2, 1, 2)
		local nextMark = 6
		Formas.animate(travel, function(t)
			local far = range * t
			for _, c in ipairs(list) do -- a frente ondula: cada labareda corre um pouco diferente
				local wave = math.sin(t * 9 + c.seed) * 1.6 - math.abs(c.x) * 0.12
				c.f.host.CFrame = face * CFrame.new(c.x, 0.4, -far - 3 - wave)
				lick(c.f)
			end
			crest.CFrame = face * CFrame.new(0, 12, -far - 3)
			while far >= nextMark do
				local spot = ground + dir * nextMark
				kit.scorch(spot, half * 0.8, 3)
				kit.dust(spot, half * 0.5, DUST)
				local cf = CFrame.lookAt(spot, spot + dir)
				for s = -1, 1 do
					local crack = kit.solid(Enum.PartType.Block, Enum.Material.Neon, AMBER, V(0.5, 0.14, 9), cf * CFrame.new(s * half * 0.6 + rand(-3, 3), 0.12, 0) * CFrame.Angles(0, rand(-0.5, 0.5), 0), 2.8)
					kit.tween(crack, 2.6, { Color = Color3.fromRGB(30, 20, 70), Size = V(0.05, 0.12, 9) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
				nextMark += 13
			end
		end)
		for i, c in ipairs(list) do -- desaba para a frente em labaredas
			quench(c.f)
			if i % 2 == 1 then
				local base = c.f.host.Position
				kit.tongue(base, c.tall * 1.3, dir * c.tall * 0.8, INDIGO, GOLD, 6, 0.8)
			end
		end
		crest:FindFirstChildOfClass("ParticleEmitter").Enabled = false
		kit.embers(ground + dir * range + V(0, 6, 0), GOLD, 80, 60, 10)
		smoke(ground + dir * range + V(0, 8, 0), half, 13, 12, 2.6, SOOT)
	end)
end

--------------------------------------------------------------------------------
-- MARÉ DE FOGO (2): anéis em leque que se espalham pelo chão; o chão continua queimando por `burn` segundos
--------------------------------------------------------------------------------
function VfxArtes.tide(origin: Vector3, dir: Vector3, reach: number, degrees: number, speed: number, charge: number, burn: number)
	if not kit.visible(origin) then
		return
	end
	local ground = origin + kit.GROUND
	local yaw = math.atan2(-dir.X, -dir.Z)
	local function ray(k: number): Vector3 -- k de -1 a 1 dentro do leque
		local a = yaw + math.rad(degrees / 2) * k
		return V(-math.sin(a), 0, -math.cos(a))
	end
	Formas.swirl(CFrame.new(origin), 7, 9, 0.6, VIOLET, charge)
	kit.sigil(ground, VIOLET, GOLD, 9, charge + 0.2)
	task.delay(charge, function()
		kit.flash(origin, GOLD, 12)
		kit.dome(origin, VIOLET, 14, 0.5)
		warp(origin, 26, 0.5)
		local travel = reach / speed
		local FRONT = 9
		local front = {}
		for i = 1, FRONT do
			local k = (i - 0.5) / FRONT * 2 - 1
			table.insert(front, { d = ray(k), f = flame(CFrame.new(ground), 13, 17, 20, travel + 0.2) })
		end
		kit.light(front[3].f.host, VIOLET, 50, travel + 0.3, true)
		kit.light(front[7].f.host, AMBER, 50, travel + 0.3, true)
		local row = 0
		Formas.animate(travel, function(t)
			local far = reach * t
			for _, c in ipairs(front) do
				c.f.host.CFrame = CFrame.lookAt(ground + c.d * far + V(0, 0.4, 0), ground + c.d * (far + 1) + V(0, 0.4, 0))
				c.f.host.Size = V(4 + far * 0.32, 0.6, 3)
				lick(c.f)
			end
			if far >= row * 16 + 8 then -- deixa fileiras de labaredas para trás
				row += 1
				local n = 2 + row
				for i = 1, n do
					local d = ray(((i - 0.5) / n * 2 - 1) * 0.92)
					local h = rand(7, 12)
					kit.tongue(ground + d * far, h, d * h * 0.3, if i % 2 == 0 then VIOLET else INDIGO, GOLD, h * 0.4, burn * rand(0.8, 1.05))
				end
				kit.scorch(ground + dir * far, 14 + far * 0.4, burn + 1)
			end
		end)
		for _, c in ipairs(front) do
			quench(c.f)
			kit.embers(c.f.host.Position + V(0, 4, 0), GOLD, 14, 40, 10)
		end
	end)
end

--------------------------------------------------------------------------------
-- ESPELHO DE GUERRA (4)
--------------------------------------------------------------------------------
-- placas de energia em leque girando em volta de quem guarda. `follow` devolve a posição da pessoa
function VfxArtes.mirror(follow: () -> Vector3?, time: number): () -> ()
	local at = follow()
	if not at or not kit.visible(at) then
		return function() end
	end
	local live = true
	local host = kit.anchor(CFrame.new(at), time + 0.6)
	kit.halo(host, CFrame.new(0, -1.6, 0), INDIGO, 5, 0.22)
	kit.halo(host, CFrame.new(0, 2.2, 0), GOLD, 4.4, 0.12)
	kit.light(host, SKY, 22, time, true)
	local plates = {}
	for i = 1, 8 do
		local p = kit.solid(Enum.PartType.Block, Enum.Material.ForceField, if i % 2 == 0 then SKY else INDIGO, V(2.6, 5.4, 0.16), CFrame.new(at), time + 0.4)
		p.Transparency = 0.1
		table.insert(plates, p)
	end
	task.spawn(function()
		Formas.animate(time, function(t)
			local here = follow()
			if not live or not here then
				return
			end
			host.CFrame = CFrame.new(here) * CFrame.Angles(0, t * 5, 0)
			local open = 1 - (1 - math.min(1, t * 8)) ^ 3
			for i, p in ipairs(plates) do
				local a = i / 8 * TAU + t * 4
				p.CFrame = CFrame.new(here) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.4, -4.6 * open) * CFrame.Angles(0, 0.35, 0)
			end
		end)
	end)
	return function()
		live = false
		host:Destroy()
		for _, p in ipairs(plates) do -- estilhaça para fora
			local out = p.CFrame
			kit.tween(p, 0.3, { CFrame = out * CFrame.new(0, rand(-1, 3), -14) * CFrame.Angles(rand(-2, 2), rand(-2, 2), 0), Transparency = 1 }, Enum.EasingStyle.Quart)
		end
	end
end

function VfxArtes.mirrorBurst(pos: Vector3, radius: number, strong: boolean)
	if not kit.visible(pos) then
		return
	end
	local ground = pos + kit.GROUND
	local color = if strong then GOLD else SKY
	kit.dome(pos, if strong then AMBER else INDIGO, radius * (if strong then 1 else 0.7), 0.55)
	Formas.starburst(pos, if strong then 9 else 5, color, 0.18)
	Formas.windDome(pos, radius, if strong then 12 else 7, 1.2, color, 0.55)
	Formas.spikes(pos, color, if strong then 20 else 12, 5, radius * 0.8, 0.8, 0.3)
	warp(pos, radius * 1.2, 0.5)
	kit.groundRing(ground, color, radius, 0.45, 1.4)
	kit.groundRing(ground, INDIGO, radius * 1.2, 0.65, 0.7)
	kit.cracks(ground, radius * 0.7, color, 10, 1.8)
	kit.dust(ground, radius * 0.9, DUST)
	kit.debris(ground, radius * 0.5, if strong then 28 else 14, 46, 1.2)
	kit.sparks(pos, color, 70, 100)
end

--------------------------------------------------------------------------------
-- SOMBRAS DO ALÉM (5): vultos feitos do próprio avatar, com uma lança de luz
--------------------------------------------------------------------------------
type Shade = { model: Model, parts: { { part: BasePart, off: CFrame } }, spear: BasePart, at: CFrame, busy: number }
type Band = { shades: { Shade }, live: boolean, follow: () -> CFrame? }
local bands: { [any]: Band } = {}
local LIMBS = { "Head", "UpperTorso", "LowerTorso", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }

local function shadeOf(body: Model, start: CFrame, life: number): Shade
	local model = Instance.new("Model")
	model.Name = "Sombra"
	local parts = {}
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart
	local host = kit.anchor(start, life)
	local copy: { BasePart } = {}
	for _, d in ipairs(body:GetDescendants()) do -- as peças de verdade do avatar (corpo e cabelo), viradas em sombra
		if d:IsA("BasePart") and (table.find(LIMBS, d.Name) or (d.Name == "Handle" and d.Parent and d.Parent:IsA("Accessory"))) then
			table.insert(copy, d)
		end
	end
	for _, limb in ipairs(copy) do
		local p = limb:Clone()
		for _, c in ipairs(p:GetChildren()) do
			if c:IsA("SpecialMesh") then
				c.TextureId = ""
			else
				c:Destroy()
			end
		end
		if p:IsA("MeshPart") then
			p.TextureID = ""
		end
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.Material, p.Color, p.Transparency = Enum.Material.Neon, Color3.fromRGB(22, 14, 64), 0.18
		p.Parent = model
		table.insert(parts, { part = p, off = root.CFrame:ToObjectSpace(limb.CFrame) })
	end
	local spear = kit.solid(Enum.PartType.Block, Enum.Material.Neon, GOLD, V(0.16, 0.16, 8), start, life)
	spear.Parent = model
	local tip = kit.solid(Enum.PartType.Block, Enum.Material.Neon, ICE, V(0.5, 0.12, 1.6), start, life)
	tip.Parent = model
	table.insert(parts, { part = spear, off = CFrame.new(1.3, 0.2, -2.6) })
	table.insert(parts, { part = tip, off = CFrame.new(1.3, 0.2, -7.2) })
	local rim = Instance.new("Highlight")
	rim.FillTransparency, rim.OutlineColor, rim.OutlineTransparency = 1, SKY, 0.1
	rim.DepthMode = Enum.HighlightDepthMode.Occluded
	rim.Adornee = model
	rim.Parent = model
	kit.emitter(parts[2].part, TEX.smoke, VIOLET, { Color = ColorSequence.new(VIOLET, SOOT), Rate = 12, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(1, 3), Acceleration = V(0, 4, 0), Size = kit.seq(0, 1.2, 1, 3), Transparency = kit.seq(0, 0.5, 1, 1), LightEmission = 0.2 })
	model.Parent = host.Parent
	game:GetService("Debris"):AddItem(model, life)
	return { model = model, parts = parts, spear = spear, at = start, busy = 0 }
end

function VfxArtes.endShades(who: any)
	local band = bands[who]
	if not band then
		return
	end
	bands[who] = nil
	band.live = false
	for _, s in ipairs(band.shades) do
		if s.parts[1] then
			kit.energy(s.at.Position, VIOLET, 10, 12, 2, 10)
			kit.embers(s.at.Position, SKY, 14, 14, 8)
		end
		s.model:Destroy()
	end
end

function VfxArtes.shades(who: any, body: Model?, follow: () -> CFrame?, count: number, charge: number, time: number)
	VfxArtes.endShades(who)
	local start = follow()
	local root = body and body:FindFirstChild("HumanoidRootPart")
	if not start or not body or not root or not kit.visible(start.Position) then
		return
	end
	local ground = start.Position + kit.GROUND
	kit.sigil(ground, VIOLET, SKY, 11, charge + 0.3)
	local band: Band = { shades = {}, live = true, follow = follow }
	bands[who] = band
	task.delay(charge, function()
		if not band.live then
			return
		end
		kit.flash(start.Position, VIOLET, 7)
		kit.groundRing(ground, VIOLET, 18, 0.5, 1)
		for i = 1, count do
			local at = start * CFrame.new(math.cos(i / count * TAU + 0.8) * 7, 0, math.sin(i / count * TAU + 0.8) * 7)
			Formas.swirl(CFrame.new(at.Position), 3, 5, 0.4, SKY, 0.6) -- abre uma fenda e sai de dentro
			kit.energy(at.Position, VIOLET, 12, 10, 2.4, 12)
			table.insert(band.shades, shadeOf(body, at, time + 1))
		end
		Formas.animate(time + 0.5, function(_, dt)
			local me = follow()
			if not band.live or not me then
				return
			end
			local now = os.clock()
			for i, s in ipairs(band.shades) do
				if now > s.busy then -- paradas, rondam quem as chamou
					local a = i / count * TAU + now * 0.5
					local rest = CFrame.new(me.Position + V(math.cos(a) * 7, 0.6 + math.sin(now * 2 + i) * 0.4, math.sin(a) * 7)) * me.Rotation
					s.at = s.at:Lerp(rest, 1 - math.exp(-dt * 6))
				end
				for _, p in ipairs(s.parts) do
					p.part.CFrame = s.at * p.off
				end
			end
		end)
		if bands[who] == band then
			VfxArtes.endShades(who)
		end
	end)
end

-- a sombra `n` salta em cima do alvo e o atravessa com a lança; bate em `delay` segundos
function VfxArtes.shadeStrike(who: any, target: Vector3, n: number, delay: number)
	local band = bands[who]
	local s = band and band.shades[n]
	if not s or not kit.visible(target) then
		return
	end
	local a = rand(0, TAU)
	local side = V(math.cos(a), 0, math.sin(a))
	local from = target + side * 13 + V(0, 5, 0)
	s.busy = os.clock() + delay + 0.45
	kit.streaks(s.at.Position, VIOLET, 8, 20, 0.5)
	s.at = CFrame.lookAt(from, target)
	task.spawn(function()
		Formas.animate(delay, function(t)
			s.at = CFrame.lookAt(from:Lerp(target + side * 5, t * t), target)
		end)
		kit.slash(CFrame.lookAt(target, target - side) * CFrame.Angles(0, math.rad(90), rand(-0.9, 0.9)), VIOLET, 6, 1, 0.22)
		kit.flash(target, SKY, 3)
		kit.sparks(target, GOLD, 16, 50)
		Formas.animate(0.2, function(t)
			s.at = CFrame.lookAt((target + side * 5):Lerp(target - side * 9 + V(0, 3, 0), t), target - side * 20)
		end)
	end)
end

--------------------------------------------------------------------------------
-- OLHAR DA ILUSÃO (6): um olho de eclipse se abre atrás do alvo, com relógio de luas girando em volta
--------------------------------------------------------------------------------
function VfxArtes.gaze(from: Vector3, target: () -> Vector3?, charge: number, time: number)
	local at = target()
	if not at or not kit.visible(at) then
		return
	end
	kit.flash(from + V(0, 1.6, 0), GOLD, 2)
	kit.streaks(from + V(0, 1.6, 0), VIOLET, 14, 16, 0.4)
	task.delay(charge, function()
		local spot = target()
		if not spot then
			return
		end
		local facing = CFrame.lookAt(spot + V(0, 7, 0), V(from.X, spot.Y + 7, from.Z))
		local host = kit.anchor(facing, time + 0.6)
		-- pálpebras: dois arcos que se abrem, íris em anéis e a pupila de eclipse
		local lids = {}
		for s = -1, 1, 2 do
			local a, b = kit.at(host), kit.at(host)
			a.CFrame, b.CFrame = CFrame.new(-9, 0, 0), CFrame.new(9, 0, 0)
			for order, layer in ipairs({ { 1.6, VIOLET, 0.55 }, { 0.6, GOLD, 0 } }) do
				local lid = kit.beam(host, a, b, ColorSequence.new(layer[2] :: Color3), layer[1] :: number, layer[1] :: number, NumberSequence.new(layer[3] :: number))
				a.CFrame, b.CFrame = CFrame.new(-9, 0, 0) * CFrame.Angles(0, 0, s * 0.9), CFrame.new(9, 0, 0) * CFrame.Angles(0, 0, -s * 0.9)
				lid.CurveSize0, lid.CurveSize1, lid.Segments, lid.ZOffset = 0, 0, 16, order * 0.1
				kit.tween(lid, 0.35, { CurveSize0 = 8, CurveSize1 = 8 }, Enum.EasingStyle.Back)
				table.insert(lids, lid)
			end
		end
		local up = CFrame.Angles(math.rad(90), 0, 0)
		local outer = Formas.hoop(host, up, 4.2, 0.3, VIOLET, 0.1)
		local inner = Formas.hoop(host, up, 2.7, 0.22, GOLD, 0)
		local pupil = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, Color3.fromRGB(12, 4, 22), V(0.2, 4.6, 4.6), facing * CFrame.Angles(0, math.rad(90), 0), time + 0.3)
		kit.light(host, VIOLET, 30, time, true)
		local moons = {}
		for i = 1, 6 do
			table.insert(moons, kit.solid(Enum.PartType.Ball, Enum.Material.Neon, if i % 2 == 0 then GOLD else VIOLET, Vector3.one * 0.9, facing, time + 0.2))
		end
		-- prisão: aros que descem e apertam em volta do alvo, com pétalas de luz
		local cage = kit.anchor(CFrame.new(spot), time + 0.4)
		local bars = {}
		for i = 1, 3 do
			bars[i] = Formas.hoop(cage, CFrame.new(0, (i - 2) * 2.2, 0) * CFrame.Angles(rand(-0.3, 0.3), 0, rand(-0.3, 0.3)), 5, 0.16, if i == 2 then GOLD else VIOLET, 0)
		end
		kit.emitter(kit.at(cage), TEX.glow, VIOLET, { Rate = 22, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(2, 7), Acceleration = V(0, 5, 0), Size = kit.seq(0, 0.8, 1, 0), Transparency = kit.seq(0, 0.1, 1, 1), LightEmission = 0.8 })
		Formas.animate(time, function(t)
			local here = target() or spot
			cage.CFrame = CFrame.new(here) * CFrame.Angles(0, t * 7, 0)
			local tight = 1 - 0.45 * math.min(1, t * 5) + math.sin(t * 40) * 0.02
			for _, b in ipairs(bars) do
				b.size(tight)
			end
			outer.size(1 + math.sin(t * 22) * 0.05)
			inner.size(0.85 + math.sin(t * 30) * 0.12)
			for i, m in ipairs(moons) do
				local a = i / 6 * TAU - t * 6
				m.CFrame = facing * CFrame.new(math.cos(a) * 6.4, math.sin(a) * 4.4, -0.4)
			end
		end)
		-- a ilusão se quebra
		outer.fade(0)
		inner.fade(0)
		for _, l in ipairs(lids) do
			kit.tween(l, 0.2, { CurveSize0 = 0, CurveSize1 = 0, Width0 = 0, Width1 = 0 })
		end
		pupil:Destroy()
		local last = target() or spot
		Formas.starburst(last, 6, VIOLET, 0.2)
		Formas.spikes(last, VIOLET, 16, 2, 13, 0.6, 0.35)
		kit.dome(last, VIOLET, 11, 0.5)
		kit.sparks(last, GOLD, 50, 70)
		for _ = 1, 14 do -- cacos de vidro
			local shard = kit.solid(Enum.PartType.Block, Enum.Material.Glass, SKY, V(rand(0.6, 1.8), rand(0.6, 2.2), 0.08), CFrame.new(last + kit.randomDir() * 2), 0.8)
			shard.Transparency = 0.3
			kit.tween(shard, 0.7, { CFrame = CFrame.new(last + kit.randomDir() * rand(8, 15)) * CFrame.Angles(rand(0, 6), rand(0, 6), rand(0, 6)), Transparency = 1 }, Enum.EasingStyle.Quart)
		end
	end)
end

--------------------------------------------------------------------------------
-- DRENO DE KI (7)
--------------------------------------------------------------------------------
type Well = { live: boolean, host: BasePart }
local wells: { [any]: Well } = {}
function VfxArtes.endDrain(who: any)
	local w = wells[who]
	if w then
		wells[who] = nil
		w.live = false
		for _, d in ipairs(w.host:GetDescendants()) do
			if d:IsA("ParticleEmitter") then
				d.Enabled = false
			end
		end
	end
end
-- `targets` devolve as posições sugadas neste instante
function VfxArtes.drain(who: any, follow: () -> Vector3?, targets: () -> { Vector3 }, radius: number, charge: number, time: number)
	VfxArtes.endDrain(who)
	local start = follow()
	if not start or not kit.visible(start) then
		return
	end
	local total = charge + time
	local ground = start + kit.GROUND
	local host = kit.anchor(CFrame.new(start), total + 1.6)
	local w: Well = { live = true, host = host }
	wells[who] = w
	kit.sigil(ground, INDIGO, GOLD, 8, total)
	kit.light(host, INDIGO, 30, total, true)
	kit.emitter(kit.at(host, V(0, -2.6, 0)), TEX.vortex, INDIGO, { Rate = 5, Lifetime = NumberRange.new(1), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Size = kit.seq(0, radius * 1.5, 1, 4), RotSpeed = NumberRange.new(200, 260), Transparency = kit.seq(0, 1, 0.4, 0.55, 1, 1), LightEmission = 0.8 })
	kit.emitter(kit.at(host), TEX.glow, GOLD, { Rate = 26, Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(-16, -10), Size = kit.seq(0, 0, 1, 0.9), Transparency = kit.seq(0, 1, 0.5, 0.2, 1, 0.4), LightEmission = 1, Brightness = 3 })
	task.spawn(function()
		task.wait(charge)
		local finish = os.clock() + time
		while w.live and os.clock() < finish do -- fios de energia: esferas que saem do inimigo em arco e entram na palma
			local here = follow()
			if here then
				for i, from in ipairs(targets()) do
					if i > 6 then
						break
					end
					local orb = kit.anchor(CFrame.new(from), 1.1)
					local tail = kit.emitter(kit.at(orb), TEX.glow, SKY, { Color = ColorSequence.new(GOLD, INDIGO), Rate = 60, Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new(0, 1), Size = kit.seq(0, 1.6, 1, 0), Transparency = kit.seq(0, 0.05, 1, 1), LightEmission = 0.9, Brightness = 3 })
					local bend = kit.randomDir() * 6 + V(0, 6, 0)
					task.spawn(function()
						Formas.animate(0.5, function(t)
							local to = follow() or here
							orb.CFrame = CFrame.new(from:Lerp(to, t * t) + bend * math.sin(t * math.pi))
						end)
						tail.Enabled = false
					end)
				end
				host.CFrame = CFrame.new(here)
			end
			task.wait(0.16)
		end
		if w.live then
			VfxArtes.endDrain(who)
			local here = follow()
			if here then
				kit.dome(here, INDIGO, 9, 0.5)
				kit.energy(here, GOLD, 16, 16, 2.4, 16)
			end
		end
	end)
end
function VfxArtes.absorb(pos: Vector3) -- um golpe virou energia
	if kit.visible(pos) then
		kit.ring(CFrame.new(pos), GOLD, 9, 1, 0.35, 0.5)
		kit.flash(pos, GOLD, 4)
	end
end

--------------------------------------------------------------------------------
-- COLOSSO
--------------------------------------------------------------------------------
-- pisada: tremor, poeira e pequenas rachaduras. power 0 a 1 (correndo é mais forte)
function VfxArtes.step(pos: Vector3, power: number)
	if not kit.visible(pos) then
		return
	end
	local ground = Formas.floor(pos, pos.Y)
	kit.dust(ground, 5 + power * 7, DUST)
	if power > 0.45 then
		kit.cracks(ground, 5 + power * 5, SKY, 5, 1.1)
		kit.debris(ground, 4, math.floor(4 + power * 9), 18 + power * 20, 0.8)
		kit.groundRing(ground, DUST, 9 + power * 8, 0.4, 0.5)
	end
end

local function gash(at: Vector3, dir: Vector3, length: number, width: number, life: number)
	local cf = CFrame.lookAt(at + V(0, 0.1, 0), at + V(0, 0.1, 0) + dir)
	kit.solid(Enum.PartType.Block, Enum.Material.Slate, SOOT, V(width * 2.4, 0.14, length), cf, life)
	local heat = kit.solid(Enum.PartType.Block, Enum.Material.Neon, GOLD, V(width, 0.2, length), cf, life)
	kit.tween(heat, life * 0.95, { Color = Color3.fromRGB(24, 22, 90), Size = V(0.1, 0.2, length) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end
-- lajes que se levantam dos dois lados de uma linha
local function slabs(at: Vector3, dir: Vector3, gap: number, size: number)
	local side = V(-dir.Z, 0, dir.X)
	local soil = kit.soil(at)
	for s = -1, 1, 2 do
		local h = size * rand(0.7, 1.4)
		local spot = at + side * s * gap
		local lean = CFrame.lookAt(spot, spot + dir) * CFrame.Angles(rand(-0.2, 0.2), 0, -s * rand(0.35, 0.8))
		local slab = kit.solid(Enum.PartType.Block, soil.material, soil.color:Lerp(SOOT, rand(0.1, 0.4)), V(h * 0.4, h, size * 1.6), lean - V(0, h, 0), 3.2)
		kit.tween(slab, 0.16, { CFrame = lean }, Enum.EasingStyle.Quart)
		task.delay(2.3, function()
			kit.tween(slab, 0.8, { CFrame = lean - V(0, h * 1.6, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end
local function arc(pos: Vector3, dir: Vector3, height: number, radius: number, width: number, roll: number, life: number)
	local cf = CFrame.lookAt(pos, pos + dir) * CFrame.new(0, height, -4) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(roll, 0, 0)
	kit.slash(cf, INDIGO, radius, width, life)
	kit.slash(cf, GOLD, radius * 0.95, width * 0.36, life * 0.8)
	kit.slash(cf, ICE, radius * 0.92, width * 0.14, life * 0.7)
end

local ARSENAL: { [string]: (pos: Vector3, dir: Vector3, art: any) -> () } = {}
function ARSENAL.CorteColossal(pos, dir, art)
	local ground = pos + kit.GROUND
	arc(pos, dir, 13, art.Range * 0.78, 9, 0.12, 0.5)
	kit.blade(pos + V(0, 6, 0) + dir * 12, dir, art.Range * 0.6, 24, 5, INDIGO, 0.4, math.rad(90))
	warp(pos + V(0, 10, 0) + dir * 22, 34, 0.5)
	kit.groundRing(ground, SKY, art.Range, 0.55, 2)
	local yaw = math.atan2(-dir.X, -dir.Z)
	for i = -4, 4 do -- a lâmina rasga o chão em leque
		local a = yaw + math.rad(art.Width / 2) * i / 4.5
		local d = V(-math.sin(a), 0, -math.cos(a))
		task.delay((4 - i) * 0.018, function() -- segue a espada, da direita para a esquerda
			local at = ground + d * art.Range * 0.62
			gash(at, V(-d.Z, 0, d.X), 20, 0.9, 2.6)
			kit.sparks(at + V(0, 2, 0), GOLD, 16, 90)
			kit.debris(at, 5, 6, 44, 1.5)
			if i % 2 == 0 then
				kit.dust(at, 15, DUST)
				slabs(at, V(-d.Z, 0, d.X), 3, 5)
			end
		end)
	end
	kit.embers(ground + dir * 30 + V(0, 6, 0), SKY, 60, 60, 8)
end
function ARSENAL.ImpactoTerrestre(pos, dir, art)
	local ground = pos + kit.GROUND + dir * art.Range
	kit.dome(ground + V(0, 3, 0), INDIGO, 30, 0.7)
	Formas.starburst(ground + V(0, 5, 0), 14, GOLD, 0.2)
	Formas.crater(ground, 21, SKY, 4.6)
	warp(ground + V(0, 4, 0), art.Width * 1.1, 0.7)
	chunks(ground, 20, 26, 64, 3.4)
	for wave = 0, 2 do -- o chão sobe em anéis que correm para fora
		task.delay(wave * 0.13, function()
			local r = art.Width * (0.45 + wave * 0.26)
			kit.groundRing(ground, if wave == 1 then GOLD else SKY, r * 1.15, 0.5, 1.8)
			local n = 9 + wave * 3
			for i = 1, n do
				local a = (i + wave * 0.5) / n * TAU
				local d = V(math.cos(a), 0, math.sin(a))
				slabs(ground + d * r, V(-d.Z, 0, d.X), 1.4, 4.5 - wave)
			end
			kit.dust(ground, r, DUST)
		end)
	end
	kit.cracks(ground, art.Width, GOLD, 16, 3.4)
	kit.embers(ground + V(0, 5, 0), GOLD, 100, 70, 12)
	task.delay(0.2, function()
		smoke(ground + V(0, 8, 0), 26, 15, 14, 2.6, SMOKE)
	end)
end
-- `tall` = altura do corte; roll 90 graus = deitado
local function runner(pos: Vector3, dir: Vector3, art: any, radius: number, width: number, height: number, roll: number, flatCut: boolean)
	local ground = pos + kit.GROUND
	local start = pos + V(0, height, 0) + dir * 8
	local travel = art.Range / art.Speed
	kit.blade(start, dir, art.Range, radius, width, INDIGO, travel, roll)
	kit.blade(start - dir * 2, dir, art.Range, radius * 0.9, width * 0.45, GOLD, travel, roll)
	local front = kit.anchor(CFrame.new(ground + V(0, 5, 0)), travel + 1.2, V(if flatCut then art.Width * 1.6 else 3, 2, 2))
	kit.light(front, SKY, 56, travel, true)
	local mist = kit.emitter(front, TEX.energy, INDIGO, { Color = ColorSequence.new(GOLD, INDIGO), Rate = 80, Lifetime = NumberRange.new(0.35, 0.8), Speed = NumberRange.new(5, 22), Size = kit.seq(0, 5, 0.4, 7, 1, 0.5), RotSpeed = NumberRange.new(-120, 120), Transparency = kit.seq(0, 0.1, 0.5, 0.4, 1, 1), Brightness = 4 })
	local mark = 8
	task.spawn(function()
		Formas.animate(travel, function(t)
			local far = art.Range * t
			front.CFrame = CFrame.lookAt(ground + dir * far + V(0, 5, 0), ground + dir * (far + 1) + V(0, 5, 0))
			while far >= mark do
				local spot = ground + dir * mark
				if flatCut then
					local side = V(-dir.Z, 0, dir.X)
					for s = -1, 1 do
						gash(spot + side * s * art.Width * 0.6 + dir * rand(-3, 3), dir, 13, 0.4, 2)
					end
					kit.dust(spot, art.Width * 0.8, DUST)
					kit.debris(spot, art.Width * 0.7, 8, 36, 1.2)
				else
					gash(spot, dir, 11, 2, 3.2)
					slabs(spot, dir, 5, 5)
					kit.debris(spot, 4, 8, 50, 1.7)
				end
				kit.sparks(spot + V(0, 2, 0), GOLD, 12, 70)
				mark += if flatCut then 14 else 10
			end
		end)
		mist.Enabled = false
		local last = ground + dir * art.Range
		kit.dome(last + V(0, 5, 0), SKY, art.Width * 0.9 + 6, 0.5)
		kit.embers(last + V(0, 5, 0), GOLD, 50, 50, 8)
	end)
end
function ARSENAL.CorteHorizontal(pos, dir, art)
	arc(pos, dir, 9, 40, 6, 0.02, 0.4)
	warp(pos + V(0, 8, 0) + dir * 16, 24, 0.4)
	kit.groundRing(pos + kit.GROUND, SKY, 34, 0.4, 1.2)
	runner(pos, dir, art, art.Width, 6, 5, math.rad(90), true)
end
function ARSENAL.CorteVertical(pos, dir, art)
	local hit = pos + kit.GROUND + dir * 26
	arc(pos, dir, 20, 38, 8, math.rad(88), 0.45)
	kit.dome(hit + V(0, 3, 0), INDIGO, 20, 0.6)
	Formas.starburst(hit + V(0, 4, 0), 12, GOLD, 0.18)
	kit.groundRing(hit, GOLD, 36, 0.5, 1.6)
	warp(hit + V(0, 6, 0), 30, 0.5)
	chunks(hit, 8, 16, 56, 2.6)
	kit.dust(hit, 26, DUST)
	runner(pos, dir, art, 27, 3.4, 18, 0, false)
end
function ARSENAL.GolpeSupremo(pos, dir, art)
	local ground = pos + kit.GROUND + dir * art.Range
	kit.dome(ground + V(0, 6, 0), GOLD, art.Width * 0.62, 1)
	kit.dome(ground + V(0, 6, 0), INDIGO, art.Width * 0.9, 1.2)
	Formas.starburst(ground + V(0, 10, 0), 26, GOLD, 0.26)
	Formas.crater(ground, 32, GOLD, 6.5)
	Formas.windDome(ground + V(0, 6, 0), art.Width, 14, 2.4, ICE, 0.9)
	warp(ground + V(0, 8, 0), art.Width * 1.3, 0.9)
	chunks(ground, 30, 36, 82, 4.4)
	kit.cracks(ground, art.Width, GOLD, 18, 5)
	for i = 0, 3 do
		task.delay(i * 0.13, function()
			kit.groundRing(ground, if i % 2 == 0 then GOLD else SKY, art.Width * (0.7 + i * 0.25), 0.7, 2.4)
		end)
	end
	for i = 1, 10 do -- colunas de fogo em volta do impacto
		local a = i / 10 * TAU
		local d = V(math.cos(a), 0, math.sin(a))
		task.delay(0.1 + i % 3 * 0.09, function()
			local h = rand(30, 52)
			kit.tongue(ground + d * art.Width * 0.5, h, d * h * 0.12, if i % 2 == 0 then INDIGO else VIOLET, GOLD, h * 0.24, 1.5)
			slabs(ground + d * art.Width * 0.62, V(-d.Z, 0, d.X), 2, 8)
		end)
	end
	kit.dust(ground, art.Width * 1.2, DUST)
	kit.sparks(ground + V(0, 6, 0), GOLD, 140, 260)
	kit.embers(ground + V(0, 8, 0), GOLD, 130, 90, 14)
	task.delay(0.3, function()
		smoke(ground + V(0, 12, 0), 40, 22, 16, 3.6, SMOKE)
	end)
end
function VfxArtes.arsenal(id: string, pos: Vector3, dir: Vector3, art: any)
	local draw = ARSENAL[id]
	if draw and kit.visible(pos) then
		draw(pos, dir, art)
	end
end
-- cortes menores: os dois primeiros do Golpe Supremo e o fim da Investida
function VfxArtes.cut(pos: Vector3, dir: Vector3, radius: number, roll: number)
	if not kit.visible(pos) then
		return
	end
	local ground = pos + kit.GROUND
	arc(pos, dir, 13, radius, 6, roll, 0.4)
	local hit = ground + dir * radius * 0.7
	kit.flash(hit + V(0, 5, 0), GOLD, 8)
	kit.groundRing(hit, SKY, radius * 0.7, 0.45, 1.2)
	gash(hit, (dir + V(-dir.Z, 0, dir.X) * (if roll > 0 then 1 else -1)).Unit, 44, 1.2, 2.4)
	kit.dust(hit, 24, DUST)
	kit.debris(hit, 12, 18, 48, 1.8)
	kit.sparks(hit + V(0, 3, 0), GOLD, 50, 110)
end
-- carga: energia correndo para as espadas. `tips` devolve as pontas
function VfxArtes.gather(center: Vector3, tips: () -> { Vector3 }, time: number, big: boolean)
	if not kit.visible(center) then
		return
	end
	local ground = center + kit.GROUND
	if big then
		kit.sigil(ground, INDIGO, GOLD, 40, time)
		Formas.swirl(CFrame.new(center + V(0, 20, 0)), 34, 12, 1.8, GOLD, time * 0.6)
	end
	kit.dust(ground, if big then 34 else 18, DUST)
	task.spawn(function()
		local finish = os.clock() + time * 0.9
		while os.clock() < finish do
			for _, tip in ipairs(tips()) do
				kit.ring(CFrame.lookAt(tip, tip + kit.randomDir()), GOLD, if big then 13 else 7, 1, 0.3, 0.4)
				kit.embers(tip, GOLD, if big then 10 else 5, 10, 4)
			end
			task.wait(if big then 0.24 else 0.3)
		end
	end)
end
-- rastro da investida: chamado a cada quadro pequeno do trajeto
function VfxArtes.dashTrail(pos: Vector3, dir: Vector3)
	if not kit.visible(pos) then
		return
	end
	local ground = pos + kit.GROUND
	kit.dust(ground, 14, DUST)
	gash(ground, dir, 12, 0.7, 2)
	kit.debris(ground, 8, 7, 34, 1.3)
	kit.ring(CFrame.lookAt(pos + V(0, 24, 0), pos + V(0, 24, 0) + dir) * CFrame.Angles(math.rad(90), 0, 0), SKY, 12, 28, 0.4, 0.8)
	kit.streaks(pos + V(0, 22, 0), ICE, 14, 40, 1)
end
function VfxArtes.dashStart(pos: Vector3)
	if kit.visible(pos) then
		local ground = pos + kit.GROUND
		kit.dome(pos + V(0, 3, 0), INDIGO, 18, 0.5)
		kit.cracks(ground, 22, GOLD, 10, 2.4)
		kit.groundRing(ground, GOLD, 34, 0.45, 1.6)
		warp(pos + V(0, 12, 0), 30, 0.45)
		chunks(ground, 9, 12, 46, 2.4)
	end
end

return VfxArtes
