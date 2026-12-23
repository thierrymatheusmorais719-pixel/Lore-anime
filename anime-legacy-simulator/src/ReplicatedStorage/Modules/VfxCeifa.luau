--!strict
-- VfxCeifa (ModuleScript) — ReplicatedStorage > Modules > VfxCeifa
-- Efeitos do poder Ceifa Lunar (roda só no cliente):
--   skill   Meia-Lua Tripla: três luas crescentes giram em volta de você e abrem o chão
--   repel   Lanterna Cadente: uma lanterna de papel acesa sobe em arco, cai e solta uma florada de fogo
--   merge   Eclipse Crescente: uma lua cheia vira crescente gigante e atravessa tudo
--   domain  Domínio: Campo da Colheita: juncos vermelhos, névoa, brasas e uma lua de sangue enorme que ceifa em ondas

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxInfinito = require(script.Parent:WaitForChild("VfxInfinito"))
local kit = Vfx.kit
local TEX = kit.TEX

local VfxCeifa = {}

local WHITE = Color3.new(1, 1, 1)
local CRIMSON, ROSE = Color3.fromRGB(205, 8, 24), Color3.fromRGB(255, 70, 50)
local PALE = Color3.fromRGB(255, 205, 185)
local SOOT, SMOKE = Color3.fromRGB(14, 8, 10), Color3.fromRGB(70, 56, 56)
local AMBER, HONEY = Color3.fromRGB(255, 88, 18), Color3.fromRGB(255, 190, 85)
local NIGHT = Color3.fromRGB(20, 3, 7)
local WOOD = Color3.fromRGB(62, 40, 34)
local DUST = Color3.fromRGB(190, 180, 170)

--------------------------------------------------------------------------------
-- MATÉRIA: o que dá peso ao golpe (fumaça, destroços, faíscas e marcas no chão)
--------------------------------------------------------------------------------
-- fumaça escura que recebe a luz do cenário, sobe devagar e se desfaz
local function smoke(pos: Vector3, spread: number, size: number, count: number, life: number, color: Color3)
	local a = kit.at(kit.anchor(CFrame.new(pos), life + 0.6))
	kit.emitter(a, TEX.smoke, color, { Lifetime = NumberRange.new(life * 0.6, life), Speed = NumberRange.new(spread * 0.4, spread * 2), Drag = 3.2, SpreadAngle = Vector2.new(80, 180),
		EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, 4, 0), Size = kit.seq(0, size * 0.35, 0.3, size, 1, size * 1.7), RotSpeed = NumberRange.new(-35, 35),
		Transparency = kit.seq(0, 0.12, 0.35, 0.3, 1, 1), LightEmission = 0, LightInfluence = 1 }):Emit(count)
end

-- faíscas finas que voam rápido e caem com o peso delas
local function sparks(pos: Vector3, color: Color3, count: number, speed: number)
	local a = kit.at(kit.anchor(CFrame.new(pos), 1.5))
	kit.emitter(a, TEX.glow, color:Lerp(WHITE, 0.35), { Lifetime = NumberRange.new(0.35, 1), Speed = NumberRange.new(speed * 0.3, speed), Drag = 1.5, Acceleration = Vector3.new(0, -75, 0),
		Size = kit.seq(0, 0.42, 1, 0), Squash = kit.seq(0, 3, 1, 3), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Transparency = kit.seq(0, 0, 0.8, 0.1, 1, 1), Brightness = 4 }):Emit(count)
end

-- pedaços do chão arremessados: sobem, giram e caem
local function debris(ground: Vector3, radius: number, count: number, force: number)
	local chunks: { any } = {}
	for i = 1, count do
		local a = (i + math.random()) / count * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local size = 0.35 + math.random() ^ 2 * 1.7
		local from = ground + out * radius * math.random() * 0.6
		local part = kit.solid(Enum.PartType.Block, Enum.Material.Slate, Color3.fromRGB(74, 64, 60):Lerp(SOOT, math.random() * 0.5), Vector3.new(size, size * 0.7, size * 1.2), CFrame.new(from), 1.5)
		table.insert(chunks, { part, from, out * force * (0.3 + math.random() * 0.7) + Vector3.new(0, force * (0.7 + math.random() * 0.8), 0), math.random() * 12 - 6 })
	end
	task.spawn(function()
		VfxInfinito.animate(1.35, function(t)
			local time = t * 1.35
			for _, c in ipairs(chunks) do
				local p = c[2] + c[3] * time + Vector3.new(0, -38 * time * time, 0)
				if p.Y > ground.Y - 2 then
					c[1].CFrame = CFrame.new(p) * CFrame.Angles(c[4] * time, c[4] * time * 0.7, 0)
				end
			end
		end)
	end)
end

-- corte aberto no chão: terra queimada nas bordas e brasa no fundo, que esfria aos poucos
local function gash(center: Vector3, dir: Vector3, length: number, width: number, life: number)
	local PARTS = 5
	local step = length / PARTS
	for i = 1, PARTS do
		local t = (i - 0.5) / PARTS * 2 - 1
		local w = width * (1 - t * t * 0.8)
		local spot = CFrame.lookAt(center, center + dir) * CFrame.new(0, 0.12, t * length / 2) * CFrame.Angles(0, (math.random() - 0.5) * 0.12, 0)
		local edge = kit.solid(Enum.PartType.Block, Enum.Material.Slate, SOOT, Vector3.new(w * 2.6, 0.12, step * 1.1), spot, life)
		local heat = kit.solid(Enum.PartType.Block, Enum.Material.Neon, ROSE, Vector3.new(w, 0.16, step * 1.06), spot, life)
		kit.tween(heat, life * 0.8, { Color = Color3.fromRGB(70, 4, 6), Size = Vector3.new(w * 0.35, 0.16, step * 1.06) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(life * 0.65, function()
			kit.tween(edge, life * 0.33, { Transparency = 1 })
		end)
	end
end

-- Lua crescente feita de blocos de luz, em pé e virada para -Z de `cf`. Devolve as peças e a posição de cada uma.
type Moon = { move: (cf: CFrame, scale: number) -> (), parts: { BasePart } }
local function crescent(cf: CFrame, radius: number, color: Color3, life: number): Moon
	local parts: { BasePart } = {}
	local spots: { CFrame } = {}
	local sizes: { Vector3 } = {}
	local COUNT, HALF = 61, math.rad(118)
	for i = 1, COUNT do
		local t = (i - 0.5) / COUNT * 2 - 1 -- de -1 (uma ponta) a 1 (outra ponta)
		local a = t * HALF
		local thick = radius * 0.46 * (1 - t * t) + radius * 0.02
		local mid = radius - thick / 2 -- borda de fora redonda, miolo recortado
		table.insert(spots, CFrame.new(math.cos(a) * mid, math.sin(a) * mid, 0) * CFrame.Angles(0, 0, a))
		table.insert(sizes, Vector3.new(thick, radius * HALF * 2 / COUNT * 1.12, radius * 0.1))
		-- fio de luz na borda de fora
		table.insert(spots, CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0) * CFrame.Angles(0, 0, a))
		table.insert(sizes, Vector3.new(radius * 0.035, radius * HALF * 2 / COUNT * 1.12, radius * 0.13))
		table.insert(parts, kit.solid(Enum.PartType.Block, Enum.Material.Neon, color:Lerp(SOOT, 0.45 * math.abs(t)), sizes[#sizes - 1], cf * spots[#spots - 1], life))
		table.insert(parts, kit.solid(Enum.PartType.Block, Enum.Material.Neon, PALE, sizes[#sizes], cf * spots[#spots], life))
	end
	local function move(to: CFrame, scale: number)
		local s = math.max(0.02, scale)
		for i, p in ipairs(parts) do
			p.CFrame = to * CFrame.new(spots[i].Position * s) * spots[i].Rotation
			p.Size = sizes[i] * s
		end
	end
	return { move = move :: any, parts = parts }
end

--------------------------------------------------------------------------------
-- MEIA-LUA TRIPLA (E)
--------------------------------------------------------------------------------
function VfxCeifa.skill(pos: Vector3, radius: number)
	if not kit.visible(pos) then
		return
	end
	local ground = pos + kit.GROUND
	kit.groundRing(ground, CRIMSON, radius, 0.5, 0.6)
	kit.dust(ground, radius * 0.8, DUST)
	for i = 0, 2 do
		task.delay(i * 0.13, function()
			local turn = i * math.pi * 2 / 3
			local tilt = CFrame.new(pos + Vector3.new(0, 1 + i * 1.6, 0)) * CFrame.Angles(0, turn, 0) * CFrame.Angles(0, 0, (i - 1) * 0.35)
			kit.slash(tilt, i == 1 and ROSE or CRIMSON, radius * (0.6 + i * 0.16), 2.1, 0.5)
			kit.slash(tilt * CFrame.Angles(0, math.pi, 0), ROSE, radius * (0.5 + i * 0.16), 1.1, 0.45)
			sparks(pos + Vector3.new(0, 1, 0), ROSE, 45, radius * 4)
			-- riscos finos no ar, por onde a lua passou
			for _ = 1, 5 do
				local d = kit.randomDir()
				kit.cutLine(kit.around(pos, radius * 0.7) + Vector3.new(0, 1 + math.random() * 7, 0), (d * Vector3.new(1, 0.45, 1)).Unit, radius * (0.5 + math.random() * 0.6), 0.16, PALE, 0.22 + math.random() * 0.15)
			end
			-- o corte continua para fora em três lâminas
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			kit.blade(pos + out * 3, out, radius * 0.75, 5, 1.6, CRIMSON, 0.4, 0)
			gash(ground + out * radius * 0.5, Vector3.new(-out.Z, 0, out.X), radius * 0.95, 0.55, 2.4)
			smoke(ground + out * radius * 0.5, radius * 0.5, 7, 7, 1.6, SMOKE)
			debris(ground + out * radius * 0.5, radius * 0.4, 9, 26)
		end)
	end
	task.delay(0.4, function()
		kit.flash(pos, CRIMSON, 4)
		kit.cracks(ground, radius * 0.8, CRIMSON, 9, 1.4)
		smoke(ground, radius, 9, 14, 2, SMOKE)
		kit.rocks(ground, radius * 0.6, 10, 1.6)
		kit.embers(pos, ROSE, 40, 30, 5)
	end)
end

--------------------------------------------------------------------------------
-- LANTERNA CADENTE (X)
--------------------------------------------------------------------------------
-- `path` = direção x distância até onde a lanterna cai
function VfxCeifa.repel(origin: Vector3, path: Vector3, radius: number, charge: number, speed: number)
	if not kit.visible(origin) or path.Magnitude < 0.1 then
		return
	end
	local start = origin + path.Unit * 2 + Vector3.new(0, 2, 0)
	local hit = origin + path
	local ground = hit + kit.GROUND
	local travel = path.Magnitude / speed
	local life = charge + travel + 0.05
	local rise = 7 + path.Magnitude * 0.16
	-- lanterna: papel aceso, duas tampas de madeira, aros e um pingente
	local pieces: { any } = {
		{ kit.solid(Enum.PartType.Ball, Enum.Material.Neon, AMBER, Vector3.one * 3.4, CFrame.new(start), life), CFrame.new() },
		{ kit.solid(Enum.PartType.Cylinder, Enum.Material.Wood, WOOD, Vector3.new(0.5, 2, 2), CFrame.new(start), life), CFrame.new(0, 1.65, 0) * CFrame.Angles(0, 0, math.rad(90)) },
		{ kit.solid(Enum.PartType.Cylinder, Enum.Material.Wood, WOOD, Vector3.new(0.5, 2, 2), CFrame.new(start), life), CFrame.new(0, -1.65, 0) * CFrame.Angles(0, 0, math.rad(90)) },
		{ kit.solid(Enum.PartType.Block, Enum.Material.Neon, CRIMSON, Vector3.new(0.25, 1.8, 0.25), CFrame.new(start), life), CFrame.new(0, -2.8, 0) },
	}
	for i = -1, 1 do
		table.insert(pieces, { kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, HONEY, Vector3.new(0.16, 3.5 - math.abs(i) * 0.4, 3.5 - math.abs(i) * 0.4), CFrame.new(start), life),
			CFrame.new(0, i * 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	end
	local host = kit.anchor(CFrame.new(start), life + 0.8)
	local a = kit.at(host)
	kit.light(host, AMBER, 30, life)
	local trail = kit.emitter(a, TEX.energy, AMBER, { Rate = 90, Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(1, 5), Size = kit.seq(0, 3.4, 1, 0.4),
		Transparency = kit.seq(0, 0, 1, 1), Brightness = 4 })
	kit.ring(CFrame.new(ground + Vector3.new(0, 0.4, 0)), AMBER, radius, 2, charge + travel, 0.35) -- mostra onde vai cair
	task.spawn(function()
		local function place(cf: CFrame)
			host.CFrame = cf
			for _, piece in ipairs(pieces) do
				piece[1].CFrame = cf * piece[2]
			end
		end
		VfxInfinito.animate(charge, function(t)
			place(CFrame.new(start + Vector3.new(0, t * 2, 0)) * CFrame.Angles(0, t * 4, 0))
		end)
		local from = start + Vector3.new(0, 2, 0)
		VfxInfinito.animate(travel, function(t)
			place(CFrame.new(from:Lerp(hit, t) + Vector3.new(0, 4 * t * (1 - t) * rise, 0)) * CFrame.Angles(t * 2, 4 + t * 9, 0))
		end)
		trail.Enabled = false
		-- florada: pétalas de fogo que abrem em três voltas
		kit.flash(hit, AMBER, 8)
		kit.dome(hit, HONEY, radius * 1.1, 0.5)
		for ringIndex = 1, 3 do
			task.delay((ringIndex - 1) * 0.1, function()
				local count = 5 + ringIndex * 3
				for i = 1, count do
					local angle = (i + ringIndex * 0.5) / count * math.pi * 2
					local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
					local h = 14 - ringIndex * 2.8
					h *= 0.65 + math.random() * 0.6
					kit.tongue(kit.around(ground + out * radius * 0.2 * ringIndex, 1.5), h, out * h * (0.25 + math.random() * 0.4), AMBER, HONEY, h * 0.4, 0.8 + math.random() * 0.5)
				end
			end)
		end
		local ball = kit.at(kit.anchor(CFrame.new(hit), 2))
		kit.emitter(ball, TEX.fireball, WHITE, { Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(12, 48), Drag = 4, Acceleration = Vector3.new(0, 14, 0),
			Size = kit.seq(0, radius * 0.25, 0.35, radius * 0.6, 1, radius * 0.8), RotSpeed = NumberRange.new(-70, 70), Transparency = kit.seq(0, 0, 0.5, 0.25, 1, 1), Brightness = 2 }):Emit(20)
		debris(ground, radius * 0.5, 26, 34)
		sparks(hit, HONEY, 90, radius * 6)
		task.delay(0.25, function() -- a coluna de fumaça vem depois do fogo
			smoke(ground + Vector3.new(0, 4, 0), radius * 0.9, 12, 16, 2.4, SOOT)
			smoke(ground + Vector3.new(0, 9, 0), radius * 0.5, 14, 9, 2.8, SMOKE)
		end)
		kit.energy(hit, AMBER, 26, radius * 4, 6, 6)
		kit.streaks(hit, HONEY, 60, radius * 9, 1)
		kit.embers(hit, HONEY, 70, 45, 9) -- brasas sobem como vaga-lumes
		kit.groundRing(ground, AMBER, radius * 1.4, 0.6, 1)
		kit.scorch(ground, radius * 0.9, 2.2)
		kit.dust(ground, radius, DUST)
	end)
end

--------------------------------------------------------------------------------
-- ECLIPSE CRESCENTE (R)
--------------------------------------------------------------------------------
function VfxCeifa.merge(origin: Vector3, dir: Vector3, length: number, width: number, charge: number, speed: number)
	if not kit.visible(origin) then
		return
	end
	local ground = origin + kit.GROUND
	local start = origin + dir * 4 + Vector3.new(0, 11, 0)
	local travel = length / speed
	local radius = width * 1.35
	-- a barriga da lua aponta para a frente
	local face = CFrame.lookAt(start, start + dir) * CFrame.Angles(0, math.rad(90), 0)
	local disc = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, PALE, Vector3.one * 0.1, face, charge + 0.05)
	kit.sigil(ground, CRIMSON, PALE, width * 1.3, charge + 0.6)
	kit.groundRing(ground, ROSE, width * 1.6, charge, 0.5)
	for i = 0, 2 do
		task.delay(i * charge * 0.28, function()
			kit.ring(face * CFrame.Angles(math.rad(90), 0, 0), i == 1 and PALE or CRIMSON, radius * 1.6, radius * 0.5, charge * 0.5, 0.35)
		end)
	end
	task.spawn(function()
		VfxInfinito.animate(charge, function(t)
			disc.Size = Vector3.one * math.max(0.1, radius * 1.3 * math.min(1, t * 1.6))
		end)
		local moon = crescent(face, radius, Color3.fromRGB(160, 4, 14), travel + 0.55)
		kit.flash(start, ROSE, width * 0.8)
		kit.streaks(start, ROSE, 50, 90, 1)
		local aura = kit.at(kit.anchor(face, travel + 1.2), Vector3.new(radius * 0.8, 0, 0))
		local trail = kit.emitter(aura, TEX.energy, CRIMSON, { Rate = 110, Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(3, 14), Size = kit.seq(0, radius * 0.7, 1, radius * 0.2),
			RotSpeed = NumberRange.new(-120, 120), Transparency = kit.seq(0, 0.1, 1, 1), Brightness = 4 })
		smoke(ground, width * 1.4, 10, 14, 1.8, SMOKE)
		debris(ground, width * 0.6, 16, 30)
		local nextStep = 8
		VfxInfinito.animate(travel, function(t)
			(aura.Parent :: BasePart).CFrame = face + dir * length * t
			moon.move(face + dir * length * t, 0.7 + 0.3 * math.min(1, t * 4))
			while length * t >= nextStep do
				local spot = ground + dir * (nextStep + 4)
				local side = Vector3.new(-dir.Z, 0, dir.X)
				-- fenda em brasa no chão, com fumaça, destroços e labaredas dos lados
				gash(spot, dir, 8.6, 1.1, 2.8)
				smoke(spot, 5, 8, 5, 2, SMOKE)
				debris(spot, 3, 7, 30)
				sparks(spot + Vector3.new(0, 1, 0), ROSE, 18, 60)
				for s = -1, 1, 2 do
					kit.tongue(spot + side * s * 1.5, 7 + math.random() * 5, side * s * 5 - dir * 3, CRIMSON, ROSE, 2, 0.6)
					kit.rocks(spot + side * s * width * 0.45, 1.5, 2, 1.8)
				end
				kit.slash(CFrame.new(spot + Vector3.new(0, 4, 0)) * CFrame.Angles(0, math.random() * 6, 0.4), PALE, width * 0.7, 0.5, 0.3)
				nextStep += 8
			end
		end)
		trail.Enabled = false
		local tip = start + dir * length
		local last = ground + dir * (length + 4)
		smoke(last, width * 2, 15, 20, 2.6, SMOKE)
		debris(last, width, 30, 42)
		sparks(tip, ROSE, 110, 130)
		for i = 0, 3 do
			local a = i * math.pi / 4 + 0.3
			gash(last, Vector3.new(math.cos(a), 0, math.sin(a)), width * 2.6, 0.7, 2.8)
		end
		kit.flash(tip, CRIMSON, width)
		kit.burst(tip, CRIMSON, 20, width * 2.4, 2.8, 0.8, -0.3)
		kit.burst(tip, PALE, 12, width * 1.7, 1.6, 0.6, -0.3)
		kit.dome(tip, ROSE, width * 2, 0.7)
		kit.groundRing(ground + dir * (length + 4), CRIMSON, width * 2.4, 0.7, 1.1)
		kit.embers(tip, ROSE, 60, 60, 4)
		kit.streaks(tip, ROSE, 70, 180, 1.2)
		VfxInfinito.animate(0.45, function(t) -- a lua cresce, gira e se apaga
			moon.move((face + dir * length) * CFrame.Angles(0, 0, t * 2.5), (1 + t * 0.7) * (t < 0.5 and 1 or (1 - t) * 2))
		end)
	end)
end

--------------------------------------------------------------------------------
-- DOMÍNIO: CAMPO DA COLHEITA (G)
--------------------------------------------------------------------------------
type Domain = { stop: () -> () }
local domains: { [any]: Domain } = {}
local OPEN = 0.55

function VfxCeifa.endDomain(key: any)
	local d = domains[key]
	if d then
		domains[key] = nil
		d.stop()
	end
end

function VfxCeifa.domain(key: any, center: Vector3, facing: Vector3, radius: number, duration: number)
	VfxCeifa.endDomain(key)
	if not kit.visible(center) then
		return
	end
	local life = duration + 2
	local ground = center + kit.GROUND
	local ended = false
	local pieces: { BasePart } = {}
	local effects: { ParticleEmitter } = {}
	local restore: () -> () = function() end
	local outer = kit.solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, NIGHT, Vector3.one, CFrame.new(ground), life)
	kit.tween(outer, OPEN, { Size = Vector3.one * (radius * 2 + 3) }, Enum.EasingStyle.Quart)
	kit.flash(center, CRIMSON, 9)
	kit.groundRing(ground, ROSE, radius, OPEN, 1.4)

	task.delay(OPEN, function()
		if ended then
			return
		end
		restore = VfxInfinito.hideScenery(center, radius)
		kit.flash(center, WHITE, 10)
		local function keep(p: Part): Part
			table.insert(pieces, p)
			return p
		end
		keep(kit.solid(Enum.PartType.Cylinder, Enum.Material.Ground, Color3.fromRGB(52, 16, 16), Vector3.new(0.3, radius * 2, radius * 2),
			CFrame.new(ground + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)), life))
		-- céu: do vermelho no horizonte até o preto
		local SIDES, BANDS = 24, 12
		local step = math.rad(98) / BANDS
		for band = 0, BANDS - 1 do
			local e = math.rad(-6) + (band + 0.5) * step
			local w = 2 * radius * math.cos(math.max(0, e - step / 2)) * math.tan(math.pi / SIDES) * 1.08
			local h = 2 * radius * math.tan(step / 2) * 1.08
			local tint = Color3.fromRGB(120, 18, 16):Lerp(Color3.fromRGB(10, 2, 6), math.min(1, band / (BANDS - 3)))
			for i = 1, SIDES do
				local a = i / SIDES * math.pi * 2
				local p = ground + Vector3.new(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * radius
				keep(kit.solid(Enum.PartType.Block, Enum.Material.Neon, tint, Vector3.new(w, h, 0.4), CFrame.lookAt(p, ground), life))
			end
		end
		-- lua crescente enorme na frente de quem abriu o domínio
		local flat = Vector3.new(facing.X, 0, facing.Z)
		local ahead = flat.Magnitude > 0.05 and flat.Unit or Vector3.new(0, 0, -1)
		local spot = ground + ahead * radius * 0.78 + Vector3.new(0, radius * 0.42, 0)
		local moonFace = CFrame.lookAt(spot, center) * CFrame.Angles(0, 0, 0.5)
		local moon = crescent(moonFace, radius * 0.3, Color3.fromRGB(150, 4, 12), life)
		for _, p in ipairs(moon.parts) do
			table.insert(pieces, p)
		end
		local glow = kit.emitter(kit.at(kit.anchor(moonFace * CFrame.new(radius * 0.2, 0, -2), life)), TEX.glow, CRIMSON, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0),
			Size = kit.seq(0, radius * 0.8, 1, radius * 0.9), Transparency = kit.seq(0, 0.78, 0.9, 0.78, 1, 1) })
		glow:Emit(1)
		table.insert(effects, glow)
		-- juncos escuros com espiga vermelha, mais altos perto da borda
		local reeds: { any } = {}
		for i = 1, 240 do
			local a, r = i * 2.39996, radius * (0.24 + 0.72 * math.sqrt(i / 240))
			local h = 2 + r / radius * 5 + math.random() * 1.8
			local base = CFrame.new(ground + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)) * CFrame.Angles((math.random() - 0.5) * 0.3, math.random() * 6, (math.random() - 0.5) * 0.3)
			local stem = keep(kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, Color3.fromRGB(58, 22, 22), Vector3.new(0.24, h, 0.08), base * CFrame.new(0, h / 2, 0), life))
			local ear = keep(kit.solid(Enum.PartType.Block, Enum.Material.Neon, i % 5 == 0 and ROSE or Color3.fromRGB(150, 10, 18), Vector3.new(0.2, 1 + math.random() * 0.8, 0.2), base * CFrame.new(0, h, 0), life))
			table.insert(reeds, { stem, ear, base, h, r })
		end
		-- brasas no ar
		local flies = kit.emitter(kit.at(kit.anchor(CFrame.new(ground + Vector3.new(0, 5, 0)), life)), TEX.star, HONEY, { Rate = 26, Lifetime = NumberRange.new(2, 3.5),
			Speed = NumberRange.new(4, 13), Size = kit.seq(0, 0, 0.2, 0.7, 0.8, 0.6, 1, 0), Brightness = 3 })
		table.insert(effects, flies)
		-- névoa baixa que cobre o chão
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			local mist = kit.emitter(kit.at(kit.anchor(CFrame.new(ground + Vector3.new(math.cos(a), 0.05, math.sin(a)) * radius * 0.55), life)), TEX.smoke, Color3.fromRGB(105, 26, 26), { Rate = 5,
				Lifetime = NumberRange.new(2.5, 4), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(0, 180), EmissionDirection = Enum.NormalId.Front, Size = kit.seq(0, 7, 1, 16),
				RotSpeed = NumberRange.new(-12, 12), Transparency = kit.seq(0, 1, 0.25, 0.72, 0.7, 0.78, 1, 1), LightEmission = 0.1 })
			table.insert(effects, mist)
		end
		-- colheita: a cada onda os juncos se deitam do centro para fora e luas passam cortando
		task.spawn(function()
			local t0 = os.clock()
			local wave = 0
			while not ended and os.clock() - t0 < duration - 1 do
				wave += 1
				kit.groundRing(ground, wave % 2 == 0 and PALE or CRIMSON, radius * 0.92, 0.9, 0.5)
				for _, reed in ipairs(reeds) do
					task.delay(reed[5] / radius * 0.45, function()
						if ended then
							return
						end
						local bent = reed[3] * CFrame.Angles(0.55, 0, 0)
						kit.tween(reed[1], 0.2, { CFrame = bent * CFrame.new(0, reed[4] / 2, 0) })
						kit.tween(reed[2], 0.2, { CFrame = bent * CFrame.new(0, reed[4], 0) })
						task.delay(0.25, function()
							if not ended then
								kit.tween(reed[1], 0.6, { CFrame = reed[3] * CFrame.new(0, reed[4] / 2, 0) })
								kit.tween(reed[2], 0.6, { CFrame = reed[3] * CFrame.new(0, reed[4], 0) })
							end
						end)
					end)
				end
				for i = 1, 3 do
					local a = wave * 0.9 + i * math.pi * 2 / 3
					local out = Vector3.new(math.cos(a), 0, math.sin(a))
					local across = Vector3.new(-out.Z, 0, out.X)
					kit.blade(center + out * radius * 0.45 - across * radius * 0.4 + Vector3.new(0, 2, 0), across, radius * 0.8, 7, 1.3, i == 1 and PALE or CRIMSON, 0.55, math.rad(90))
					gash(ground + out * radius * 0.45, across, radius * 0.7, 0.45, 1.8)
					sparks(center + out * radius * 0.45, ROSE, 20, 50)
				end
				task.wait(1)
			end
		end)
	end)

	local function stop()
		if ended then
			return
		end
		ended = true
		restore()
		outer:Destroy()
		for _, e in ipairs(effects) do
			e:Destroy()
		end
		-- o campo se desfaz: tudo encolhe e sobe como sementes ao vento
		for _, p in ipairs(pieces) do
			if p.Parent then
				kit.tween(p, 0.5 + math.random() * 0.4, { CFrame = p.CFrame + Vector3.new(math.random() * 6 - 3, 5 + math.random() * 9, math.random() * 6 - 3), Size = p.Size * 0.02, Transparency = 0.6 })
				task.delay(0.95, function()
					p:Destroy()
				end)
			end
		end
		kit.flash(center, ROSE, 10)
		kit.groundRing(ground, CRIMSON, radius, 0.7, 1.2)
		kit.embers(center, ROSE, 70, 60, 10)
	end
	local record = { stop = stop }
	domains[key] = record
	task.delay(duration, function()
		if domains[key] == record then
			VfxCeifa.endDomain(key)
		end
	end)
end

return VfxCeifa
