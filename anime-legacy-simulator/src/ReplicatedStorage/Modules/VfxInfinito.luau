--!strict
-- VfxInfinito (ModuleScript) — ReplicatedStorage > Modules > VfxInfinito
-- Efeitos do poder Infinito Celeste (roda só no cliente):
--   barrier  Véu Infinito: ondas no ponto em que algo para antes de encostar em você
--   pull     Atração Azul: esfera azul que suga tudo e implode
--   repel    Repulsão Vermelha: esfera vermelha que voa e explode para fora
--   merge    Singularidade Violeta: a azul e a vermelha giram, se juntam e viram uma esfera roxa que apaga o caminho
--   domain   Domínio: Cosmos Sem Fim: cúpula de espaço com estrelas, nebulosas e um buraco negro

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local kit = Vfx.kit
local TEX = kit.TEX
local halo = kit.halo

local VfxInfinito = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local BLUE, ICE = Color3.fromRGB(20, 100, 255), Color3.fromRGB(120, 215, 255)
local RED, ORANGE = Color3.fromRGB(255, 30, 45), Color3.fromRGB(255, 130, 70)
local PURPLE, PINK = Color3.fromRGB(150, 40, 255), Color3.fromRGB(235, 120, 255)
local GOLD = Color3.fromRGB(255, 200, 120)
local DUST = Color3.fromRGB(190, 180, 170)

--------------------------------------------------------------------------------
-- MODELO DA ESFERA: núcleo de luz + casca de energia + dois anéis em órbita + brilho
--------------------------------------------------------------------------------
type Orb = { move: (cf: CFrame, scale: number) -> (), host: Part }

local function orb(color: Color3, second: Color3, size: number, cf: CFrame, life: number): Orb
	local host = kit.anchor(cf, life)
	local core = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, color:Lerp(WHITE, 0.8), Vector3.one * 0.1, cf, life)
	local body = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, color, Vector3.one * 0.1, cf, life)
	body.Transparency = 0.25
	local shell = kit.solid(Enum.PartType.Ball, Enum.Material.ForceField, color, Vector3.one * 0.1, cf, life)
	halo(host, CFrame.Angles(0.5, 0, 0.35), second, size * 0.85, size * 0.05)
	halo(host, CFrame.Angles(-0.7, 0, -0.6), color, size * 1.05, size * 0.04)
	local a = kit.at(host)
	kit.emitter(a, TEX.glow, color, { Rate = 24, Lifetime = NumberRange.new(0.25), Speed = NumberRange.new(0), Size = kit.seq(0, size * 2.2, 1, size * 2.8),
		Transparency = kit.seq(0, 0.65, 1, 1), ZOffset = -1 })
	kit.emitter(a, TEX.energy, second, { Rate = 30, Lifetime = NumberRange.new(0.25, 0.45), Speed = NumberRange.new(size * 0.5, size * 2), Size = kit.seq(0, size * 0.7, 1, size * 0.2),
		RotSpeed = NumberRange.new(-300, 300), Transparency = kit.seq(0, 0, 1, 1), Brightness = 5 })
	kit.light(host, color, size * 8, life)
	local function move(to: CFrame, scale: number)
		host.CFrame = to
		core.CFrame, body.CFrame, shell.CFrame = to, to, to
		local s = math.max(0.02, scale)
		core.Size, body.Size, shell.Size = Vector3.one * size * 0.42 * s, Vector3.one * size * 0.85 * s, Vector3.one * size * 1.15 * s
	end
	move(cf, 0.05)
	return { move = move, host = host }
end

-- chama fn(0..1) a cada quadro durante `time` segundos; quem chama fica esperando
local function animate(time: number, fn: (t: number) -> ())
	local t0 = os.clock()
	while true do
		local t = math.clamp((os.clock() - t0) / time, 0, 1)
		fn(t)
		if t >= 1 then
			return
		end
		task.wait()
	end
end

-- riscos de luz que correm para dentro do ponto
local function inflow(center: Vector3, radius: number, count: number, time: number, color: Color3)
	for _ = 1, count do
		local a, e = math.random() * math.pi * 2, (math.random() - 0.25) * 1.6
		local from = center + Vector3.new(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * radius * (0.55 + math.random() * 0.45)
		task.delay(math.random() * time * 0.5, function()
			local p = kit.solid(Enum.PartType.Block, Enum.Material.Neon, color:Lerp(WHITE, math.random() * 0.5), Vector3.new(0.18, 0.18, 0.6), CFrame.lookAt(from, center), time * 0.6)
			kit.tween(p, time * 0.5, { CFrame = CFrame.lookAt(from:Lerp(center, 0.97), center), Size = Vector3.new(0.08, 0.08, radius * 0.22) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
	end
end

--------------------------------------------------------------------------------
-- VÉU INFINITO (passivo)
--------------------------------------------------------------------------------
-- `outward` aponta de você para o que foi parado; `strong` = segurou a pancada do boss
function VfxInfinito.barrier(center: Vector3, outward: Vector3, radius: number, strong: boolean)
	if not kit.visible(center) then
		return
	end
	local dir = outward.Magnitude > 0.05 and outward.Unit or Vector3.new(0, 0, -1)
	local spot = center + dir * radius
	local up = math.abs(dir.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis
	local face = CFrame.lookAt(spot, spot + dir, up) * CFrame.Angles(math.rad(90), 0, 0)
	for i = 0, strong and 4 or 2 do
		task.delay(i * 0.09, function()
			kit.ring(face, i % 2 == 0 and ICE or BLUE, 0.2, (strong and 5 or 2) + i * 1.1, 0.6, strong and 0.22 or 0.1)
		end)
	end
	if strong then
		local bubble = kit.solid(Enum.PartType.Ball, Enum.Material.ForceField, ICE, Vector3.one * radius * 1.9, CFrame.new(center), 0.9)
		kit.tween(bubble, 0.8, { Size = Vector3.one * radius * 2.15, Transparency = 1 })
		kit.flash(spot, ICE, 3)
		kit.ring(CFrame.new(center), ICE, radius * 0.6, radius * 1.2, 0.7, 0.3)
	end
end

--------------------------------------------------------------------------------
-- ATRAÇÃO AZUL
--------------------------------------------------------------------------------
function VfxInfinito.pull(center: Vector3, radius: number, time: number)
	if not kit.visible(center) then
		return
	end
	local ground = center + kit.GROUND
	local spot = center + Vector3.new(0, 3, 0)
	local blue = orb(BLUE, ICE, 7, CFrame.new(spot), time + 0.3)
	inflow(spot, radius, 60, time * 1.3, ICE)
	for i = 0, 3 do -- anéis que fecham no chão e no ar
		task.delay(i * time * 0.2, function()
			kit.ring(CFrame.new(ground + Vector3.new(0, 0.4, 0)), i % 2 == 0 and BLUE or ICE, radius, 2, time * 0.7, 0.5)
			kit.ring(CFrame.new(spot) * CFrame.Angles(0.5 * i, 0, 0.7), ICE, radius * 0.6, 2, time * 0.6, 0.25)
		end)
	end
	for i = 1, 14 do -- pedaços do chão são arrancados e sugados
		local a = i / 14 * math.pi * 2
		local from = ground + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * (0.35 + math.random() * 0.4)
		local s = 0.7 + math.random() * 1.1
		local chunk = kit.solid(Enum.PartType.Block, Enum.Material.Slate, Color3.fromRGB(95, 85, 80), Vector3.new(s, s * 0.8, s * 1.1), CFrame.new(from), time)
		kit.tween(chunk, time * (0.7 + math.random() * 0.3), { CFrame = CFrame.new(spot) * CFrame.Angles(i, i * 2, 0), Size = Vector3.one * 0.15 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.spawn(function()
		animate(time, function(t)
			blue.move(CFrame.new(spot) * CFrame.Angles(t * 5, t * 9, 0), t < 0.85 and math.min(1, t * 2.2) or (1 - t) / 0.15)
		end)
		kit.flash(spot, BLUE, 7)
		kit.dome(spot, BLUE, radius * 0.7, 0.55)
		kit.burst(spot, BLUE, 18, radius * 0.75, 2, 0.6, -0.5)
		kit.burst(spot, ICE, 10, radius * 0.5, 1.2, 0.5, -0.5)
		kit.streaks(spot, ICE, 50, radius * 5, 0.8)
		kit.energy(spot, BLUE, 22, radius * 2, 6, 0)
		kit.ring(CFrame.new(spot) * CFrame.Angles(0.3, 0, 0.2), ICE, 1, radius * 0.7, 0.5, 0.5)
		kit.cracks(ground, radius * 0.6, ICE, 8, 1.2)
		kit.scorch(ground, radius * 0.45, 2)
		kit.puffs(spot, radius * 0.4, radius * 0.18, ICE, BLUE, 10, 0.6)
		kit.dust(ground, radius * 0.6, DUST)
	end)
end

--------------------------------------------------------------------------------
-- REPULSÃO VERMELHA
--------------------------------------------------------------------------------
-- `path` = direção x distância até a explosão
function VfxInfinito.repel(origin: Vector3, path: Vector3, radius: number, charge: number, speed: number)
	if not kit.visible(origin) or path.Magnitude < 0.1 then
		return
	end
	local dir, dist = path.Unit, path.Magnitude
	local start = origin + dir * 3 + Vector3.new(0, 0.8, 0)
	local face = CFrame.lookAt(start, start + dir)
	local travel = dist / speed
	local red = orb(RED, ORANGE, 3.4, face, charge + travel + 0.1)
	inflow(start, 7, 16, charge * 1.4, ORANGE)
	kit.ring(face * CFrame.Angles(math.rad(90), 0, 0), RED, 5, 0.6, charge, 0.25)
	task.spawn(function()
		animate(charge, function(t)
			red.move(face * CFrame.Angles(0, 0, t * 8), t)
		end)
		kit.flash(start, RED, 3)
		-- rastro preso na esfera
		local tail = kit.anchor(face, travel + 0.6)
		local tailAtt, headAtt = kit.at(tail), kit.at(red.host)
		for order, layer in ipairs({ { 3.4, RED, 0.6 }, { 1.8, RED, 0.1 }, { 0.7, WHITE, 0 } }) do
			local b = kit.beam(tail, tailAtt, headAtt, ColorSequence.new(layer[2] :: Color3), 0, layer[1] :: number, kit.seq(0, 1, 1, layer[3] :: number))
			b.ZOffset = order * 0.1
		end
		local nextRing = 8
		animate(travel, function(t)
			red.move(face * CFrame.new(0, 0, -dist * t) * CFrame.Angles(0, 0, t * 20), 1)
			if dist * t >= nextRing then
				kit.ring(face * CFrame.new(0, 0, -nextRing) * CFrame.Angles(math.rad(90), 0, 0), RED, 0.8, 4, 0.35, 0.2)
				nextRing += 9
			end
		end)
		local hit = start + dir * dist
		local ground = origin + dir * dist + kit.GROUND
		kit.flash(hit, RED, 8)
		kit.dome(hit, RED, radius * 1.2, 0.6)
		kit.burst(hit, RED, 22, radius * 1.4, 2.8, 0.75, -0.35)
		kit.burst(hit, ORANGE, 12, radius * 0.9, 1.8, 0.6, -0.35)
		kit.scorch(ground, radius, 2.2)
		kit.puffs(hit, radius * 0.85, radius * 0.42, ORANGE, RED, 14, 0.8)
		local a = kit.at(kit.anchor(CFrame.new(hit), 1.6))
		kit.emitter(a, TEX.fireball, WHITE, { Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(15, 55), Drag = 4, Size = kit.seq(0, 4, 0.4, 9, 1, 12),
			RotSpeed = NumberRange.new(-60, 60), Transparency = kit.seq(0, 0, 0.5, 0.3, 1, 1), Brightness = 2 }):Emit(16)
		kit.energy(hit, RED, 34, radius * 5, 7, 4)
		kit.streaks(hit, ORANGE, 80, radius * 11, 1.1)
		kit.embers(hit, ORANGE, 50, 70, -8)
		for i = 0, 2 do
			kit.ring(CFrame.new(hit) * CFrame.Angles(i * 1.1, 0, i * 0.8), i == 1 and ORANGE or RED, 1.5, radius * (1 + i * 0.15), 0.55, 0.6)
		end
		kit.groundRing(ground, RED, radius * 1.5, 0.6, 1)
		kit.dust(ground, radius, DUST)
		kit.cracks(ground, radius, ORANGE, 10, 1.4)
		kit.rocks(ground, radius * 0.6, 12, 2.2)
	end)
end

--------------------------------------------------------------------------------
-- SINGULARIDADE VIOLETA (azul + vermelha)
--------------------------------------------------------------------------------
function VfxInfinito.merge(origin: Vector3, dir: Vector3, length: number, width: number, charge: number, speed: number)
	if not kit.visible(origin) then
		return
	end
	local start = origin + dir * 7 + Vector3.new(0, 2, 0)
	local ground = origin + kit.GROUND
	local face = CFrame.lookAt(start, start + dir)
	local travel = length / speed
	local blue = orb(BLUE, ICE, 4.5, face * CFrame.new(-8, 0, 0), charge + 0.1)
	local red = orb(RED, ORANGE, 4.5, face * CFrame.new(8, 0, 0), charge + 0.1)
	kit.groundRing(ground, BLUE, 12, charge * 0.8, 0.5)
	task.delay(charge * 0.3, function()
		kit.groundRing(ground, RED, 12, charge * 0.7, 0.5)
	end)
	task.spawn(function()
		local nextArc = 0.25
		animate(charge, function(t)
			-- aparecem dos lados e depois giram uma em volta da outra até se tocar
			local spin = math.max(0, t - 0.3) / 0.7
			local r = 8 * (1 - spin * spin)
			local angle = spin * spin * math.pi * 3
			local offset = Vector3.new(math.cos(angle) * r, math.sin(angle) * r * 0.3, math.sin(angle) * r * 0.5)
			local grow = math.min(1, t * 3.5)
			blue.move(face * CFrame.new(-offset) * CFrame.Angles(t * 6, t * 9, 0), grow)
			red.move(face * CFrame.new(offset) * CFrame.Angles(-t * 6, t * 9, 0), grow)
			if t >= nextArc and r > 1.5 then
				nextArc += 0.12
				kit.bolt((face * CFrame.new(-offset)).Position, (face * CFrame.new(offset)).Position, t > 0.6 and PINK or WHITE, 0.16, 0.16, 1)
			end
		end)
		-- fusão
		local size = width * 1.15
		local violet = orb(PURPLE, PINK, size, face, travel + 0.6)
		kit.flash(start, PURPLE, width * 0.9)
		kit.burst(start, PINK, 16, width * 1.6, 1.6, 0.5, -0.9)
		kit.streaks(start, PINK, 50, 90, 0.9)
		kit.ring(face * CFrame.Angles(math.rad(90), 0, 0), PINK, 1, width * 2, 0.5, 0.7)
		local tail = kit.anchor(face, travel + 1)
		local tailAtt, headAtt = kit.at(tail), kit.at(violet.host)
		for order, layer in ipairs({ { 1.25, PURPLE, 0.7, nil }, { 0.95, PURPLE, 0.35, nil }, { 0.6, PINK, 0.15, nil }, { 0.25, WHITE, 0, nil }, { 1, PINK, 0, TEX.energy } } :: { any }) do
			local b = kit.beam(tail, tailAtt, headAtt, ColorSequence.new(layer[2]), layer[1] * size * 0.25, layer[1] * size, kit.seq(0, 1, 0.5, layer[3], 1, layer[3]), layer[4])
			b.ZOffset = order * 0.1
			if layer[4] then
				b.Brightness, b.TextureMode, b.TextureLength, b.TextureSpeed = 4, Enum.TextureMode.Wrap, size, -3
			end
			task.delay(travel + 0.1, function()
				kit.tween(b, 0.5, { Width0 = 0, Width1 = 0 })
			end)
		end
		local nextStep = 9
		animate(travel, function(t)
			violet.move(face * CFrame.new(0, 0, -length * t) * CFrame.Angles(t * 9, 0, t * 14), 1)
			while length * t >= nextStep do
				local spot = ground + dir * (nextStep + 7)
				local at = start + dir * nextStep
				kit.ring(face * CFrame.new(0, 0, -nextStep) * CFrame.Angles(math.rad(90), 0, 0), PURPLE, width * 0.6, width * 1.5, 0.5, 0.35)
				-- sulco: o chão some por onde a esfera passa
				local groove = kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, Color3.fromRGB(22, 8, 34), Vector3.new(width * 0.8, 0.2, 9.4), CFrame.lookAt(spot, spot + dir) + Vector3.new(0, 0.12, 0), 2.6)
				task.delay(1.6, function()
					kit.tween(groove, 0.9, { Transparency = 1 })
				end)
				local side = Vector3.new(-dir.Z, 0, dir.X) * width * 0.55
				kit.rocks(spot + side, 1.6, 2, 2)
				kit.rocks(spot - side, 1.6, 2, 2)
				kit.bolt(at + Vector3.new(0, size * 0.5, 0), spot + side * (math.random() < 0.5 and 2 or -2), PINK, 0.22, 0.3, 1)
				nextStep += 9
			end
		end)
		-- fim: a esfera se fecha e apaga tudo em volta
		local tip = start + dir * length
		kit.flash(tip, PURPLE, width * 1.2)
		kit.dome(tip, PURPLE, width * 2.6, 0.8)
		kit.burst(tip, PURPLE, 24, width * 2.9, 3.4, 0.9, -0.5)
		kit.burst(tip, PINK, 14, width * 2, 2, 0.7, -0.5)
		kit.scorch(ground + dir * (length + 7), width * 1.8, 2.2)
		kit.puffs(tip, width * 1.7, width * 0.85, PINK, PURPLE, 16, 0.95)
		kit.energy(tip, PURPLE, 40, width * 7, width * 1.1, 4)
		kit.streaks(tip, PINK, 80, width * 16, 1.2)
		kit.embers(tip, PINK, 60, width * 7, 4)
		for i = 0, 3 do
			kit.ring(CFrame.new(tip) * CFrame.Angles(i * 0.9, 0, i * 0.7), i % 2 == 0 and PURPLE or PINK, 2, width * (2 + i * 0.3), 0.7, 0.7)
		end
		kit.groundRing(ground + dir * (length + 7), PURPLE, width * 3, 0.7, 1.1)
		animate(0.35, function(t)
			violet.move(CFrame.new(tip) * CFrame.Angles(t * 6, t * 9, 0), t < 0.4 and 1 + t or 1.4 * (1 - t) / 0.6)
		end)
	end)
end

--------------------------------------------------------------------------------
-- DOMÍNIO: COSMOS SEM FIM
--------------------------------------------------------------------------------
type Domain = { stop: () -> () }
local domains: { [any]: Domain } = {}

-- some (só na sua tela) com as árvores e casas dentro da cúpula; devolve a função que mostra tudo de novo
local function hideScenery(center: Vector3, radius: number): () -> ()
	local parts: { BasePart } = {}
	local others: { any } = {}
	local islands = workspace:FindFirstChild("Islands")
	for _, d in ipairs(islands and islands:GetDescendants() or {}) do
		if d:IsA("BasePart") then
			-- o chão da ilha é grande e fica: o piso do domínio cobre
			if math.max(d.Size.X, d.Size.Y, d.Size.Z) < 60 and (d.Position - center).Magnitude < radius + 6 and d.LocalTransparencyModifier < 1 then
				d.LocalTransparencyModifier = 1
				table.insert(parts, d)
			end
		elseif d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Fire") then
			local host = d:FindFirstAncestorWhichIsA("BasePart")
			local effect = d :: any
			-- placas aparecem através de paredes: some também com as que estão perto da cúpula
			if host and effect.Enabled and (host.Position - center).Magnitude < (d:IsA("BillboardGui") and radius * 4 or radius + 6) then
				effect.Enabled = false
				table.insert(others, effect)
			end
		end
	end
	return function()
		for _, p in ipairs(parts) do
			p.LocalTransparencyModifier = 0
		end
		for _, e in ipairs(others) do
			e.Enabled = true
		end
	end
end

local OPEN = 0.55 -- segundos até a cúpula fechar

function VfxInfinito.endDomain(key: any)
	local d = domains[key]
	if d then
		domains[key] = nil
		d.stop()
	end
end

function VfxInfinito.domain(key: any, center: Vector3, facing: Vector3, radius: number, duration: number)
	VfxInfinito.endDomain(key)
	if not kit.visible(center) then
		return
	end
	local life = duration + 2
	local ground = center + kit.GROUND
	local ended = false
	local pieces: { BasePart } = {}
	local effects: { any } = {}
	local restore: () -> () = function() end

	-- por fora: uma esfera preta que engole tudo (de dentro ela não aparece)
	local outer = kit.solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, Color3.fromRGB(6, 4, 16), Vector3.one, CFrame.new(ground), life)
	kit.tween(outer, OPEN, { Size = Vector3.one * (radius * 2 + 3) }, Enum.EasingStyle.Quart)
	kit.flash(center, PURPLE, 9)
	kit.groundRing(ground, ICE, radius, OPEN, 1.4)
	kit.streaks(center, ICE, 60, 120, 1)

	task.delay(OPEN, function()
		if ended then
			return
		end
		restore = hideScenery(center, radius)
		kit.flash(center, WHITE, 14)
		-- piso espelhado
		local floor = kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, Color3.fromRGB(12, 8, 30), Vector3.new(0.3, radius * 2, radius * 2),
			CFrame.new(ground + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)), life)
		floor.Reflectance = 0.25
		table.insert(pieces, floor)
		-- céu: painéis virados para dentro, do violeta no horizonte ao preto no alto
		local BANDS, SIDES = 7, 20
		local step = math.rad(98) / BANDS
		for band = 0, BANDS - 1 do
			local e = math.rad(-6) + (band + 0.5) * step
			local w = 2 * radius * math.cos(math.max(0, e - step / 2)) * math.tan(math.pi / SIDES) * 1.08
			local h = 2 * radius * math.tan(step / 2) * 1.08
			local tint = Color3.fromRGB(44, 18, 92):Lerp(Color3.fromRGB(5, 4, 16), math.min(1, band / (BANDS - 3)))
			for i = 1, SIDES do
				local a = i / SIDES * math.pi * 2
				local p = ground + Vector3.new(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * radius
				table.insert(pieces, kit.solid(Enum.PartType.Block, Enum.Material.Neon, tint, Vector3.new(w, h, 0.4), CFrame.lookAt(p, ground), life))
			end
		end
		-- estrelas
		for i = 1, 130 do
			local a, e = math.random() * math.pi * 2, math.asin(math.random())
			local p = ground + Vector3.new(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * (radius - 3)
			local s = 0.12 + math.random() ^ 3 * 0.5
			table.insert(pieces, kit.solid(Enum.PartType.Ball, Enum.Material.Neon, i % 5 == 0 and GOLD or i % 3 == 0 and ICE or WHITE, Vector3.one * s, CFrame.new(p), life))
		end
		-- nebulosas
		local flat = Vector3.new(facing.X, 0, facing.Z)
		local ahead = flat.Magnitude > 0.05 and flat.Unit or Vector3.new(0, 0, -1)
		local base = math.atan2(ahead.Z, ahead.X)
		for i = 1, 12 do
			local a, e = base + (i / 12) * math.pi * 2 + math.random() * 0.3, 0.2 + math.random() * 0.7
			local p = ground + Vector3.new(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)) * radius * 0.86
			local host = kit.at(kit.anchor(CFrame.new(p), life))
			local color = ({ PURPLE, BLUE, PINK })[i % 3 + 1]
			local cloud = kit.emitter(host, TEX.glow, color, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0, 0.3), Size = kit.seq(0, radius * 0.4, 1, radius * 0.6),
				Transparency = kit.seq(0, 1, 0.08, 0.72, 0.9, 0.75, 1, 1), RotSpeed = NumberRange.new(-6, 6), LightEmission = 1 })
			cloud:Emit(2)
			local wisps = kit.emitter(host, TEX.energy, color:Lerp(WHITE, 0.2), { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0, 0.4), Size = kit.seq(0, radius * 0.3, 1, radius * 0.55),
				Transparency = kit.seq(0, 1, 0.08, 0.35, 0.9, 0.4, 1, 1), RotSpeed = NumberRange.new(-10, 10), Brightness = 2 })
			wisps:Emit(2)
			table.insert(effects, cloud)
			table.insert(effects, wisps)
		end
		-- buraco negro na frente de quem abriu o domínio
		local hole = CFrame.lookAt(ground + ahead * radius * 0.68 + Vector3.new(0, radius * 0.42, 0), center)
		local size = radius * 0.3
		local back = kit.anchor(hole * CFrame.new(0, 0, size * 0.6), life)
		local glow = kit.emitter(kit.at(back), TEX.glow, GOLD, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0), Size = kit.seq(0, size * 3, 1, size * 3.4), Transparency = kit.seq(0, 0.3, 0.9, 0.3, 1, 1), LightEmission = 1 })
		glow:Emit(2)
		table.insert(effects, glow)
		table.insert(pieces, kit.solid(Enum.PartType.Ball, Enum.Material.Neon, BLACK, Vector3.one * size, hole, life))
		local disk = kit.anchor(hole, life)
		table.insert(pieces, disk)
		halo(disk, CFrame.Angles(math.rad(90), 0, 0), WHITE, size * 0.54, size * 0.035)
		for i = 0, 3 do -- disco de matéria inclinado
			halo(disk, CFrame.Angles(0.28, 0, 0.18), i < 2 and GOLD or PINK, size * (0.72 + i * 0.15), size * 0.05)
		end
		-- fios de luz que sobem do piso e ondas no chão, enquanto durar
		task.spawn(function()
			local t0 = os.clock()
			while not ended and os.clock() - t0 < duration - 0.8 do
				kit.ring(CFrame.new(ground + Vector3.new(0, 0.5, 0)), math.random() < 0.5 and PURPLE or ICE, 2, radius * 0.8, 1.6, 0.3)
				for _ = 1, 6 do
					local p = kit.around(ground, radius * 0.8)
					local thread = kit.solid(Enum.PartType.Block, Enum.Material.Neon, math.random() < 0.5 and ICE or PINK, Vector3.new(0.09, 3, 0.09), CFrame.new(p), 1.5)
					kit.tween(thread, 1.4, { CFrame = CFrame.new(p + Vector3.new(0, 26, 0)), Size = Vector3.new(0.03, 10, 0.03) })
				end
				task.wait(0.7)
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
		-- a cúpula estilhaça como vidro
		for _, p in ipairs(pieces) do
			if p.Parent then
				local away = p.Position - center
				local out = away.Magnitude > 0.1 and away.Unit or Vector3.yAxis
				kit.tween(p, 0.5 + math.random() * 0.4, { CFrame = (p.CFrame + out * (4 + math.random() * 10)) * CFrame.Angles(math.random() * 2, math.random() * 2, 0), Size = p.Size * 0.02, Transparency = 0.6 })
				task.delay(0.95, function()
					p:Destroy()
				end)
			end
		end
		kit.flash(center, WHITE, 12)
		kit.groundRing(ground, PURPLE, radius, 0.7, 1.2)
		kit.streaks(center, PINK, 70, 130, 1)
	end
	local record = { stop = stop }
	domains[key] = record
	task.delay(duration, function()
		if domains[key] == record then
			VfxInfinito.endDomain(key)
		end
	end)
end

-- também usados pelo VfxCeifa
VfxInfinito.animate = animate
VfxInfinito.hideScenery = hideScenery

return VfxInfinito
