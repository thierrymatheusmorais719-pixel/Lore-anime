--!strict
-- VfxCeifa (ModuleScript) — ReplicatedStorage > Modules > VfxCeifa
-- Efeitos do poder Rei das Maldições (Id CeifaLunar) (roda só no cliente):
--   skill   Desmantelar: três cortes em arco giram em volta de você e abrem o chão
--   repel   Fuga: flecha de fogo que é puxada, voa reta e explode
--   merge   Corte: uma lua cheia vira crescente gigante e atravessa tudo
--   domain  Expansão de Domínio: Santuário Malevolente: o templo das quatro bocas, modelo do dono do jogo (malha "Templo", tools/fauna/templo_dono.py), sob uma lua de sangue, com
--           juncos vermelhos, sobre água escura que reflete tudo (VfxAgua), e os cortes do arquivo do dono (VfxSukuna) o tempo todo. A casca preta (VfxCupula) fica inteira e só quebra no fim, toda de uma vez

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxInfinito = require(script.Parent:WaitForChild("VfxInfinito"))
local VfxExplosao = require(script.Parent:WaitForChild("VfxExplosao"))
local VfxCupula = require(script.Parent:WaitForChild("VfxCupula"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local VfxResto = require(script.Parent:WaitForChild("VfxResto"))
local VfxAgua = require(script.Parent:WaitForChild("VfxAgua"))
local VfxSukuna = require(script.Parent:WaitForChild("VfxSukuna"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Ajustes = require(script.Parent:WaitForChild("Ajustes"))
local kit = Vfx.kit
local TEX = kit.TEX

local VfxCeifa = {}

local WHITE = Color3.new(1, 1, 1)
local CRIMSON, ROSE = Color3.fromRGB(205, 8, 24), Color3.fromRGB(255, 70, 50)
local PALE = Color3.fromRGB(255, 205, 185)
local SOOT, SMOKE = Color3.fromRGB(14, 8, 10), Color3.fromRGB(70, 56, 56)
local AMBER, HONEY = Color3.fromRGB(255, 88, 18), Color3.fromRGB(255, 190, 85)
local NIGHT = Color3.fromRGB(20, 3, 7)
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

-- pedaços do chão arremessados: voam, quicam e param (Vfx.debris)
local function debris(ground: Vector3, radius: number, count: number, force: number)
	kit.debris(ground, radius, count, force, 1.3)
end

-- corte aberto no chão: terra queimada nas bordas e brasa no fundo, que esfria aos poucos
local function gash(center: Vector3, dir: Vector3, length: number, width: number, life: number)
	if kit.gash(center - dir * length / 2 + Vector3.new(0, 0.08, 0), dir, length, width * 3, SOOT, ROSE, Color3.fromRGB(70, 4, 6), life) then
		return
	end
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
	local body = VfxMalha.new("Crescente", cf, Vector3.one * radius, { Color = color, Life = life })
	local edge = VfxMalha.new("Fio", cf, Vector3.one * radius, { Color = PALE, Life = life })
	if body and edge then -- lua esculpida: duas peças só
		return { parts = { body.part, edge.part }, move = function(to: CFrame, scale: number)
			local s = Vector3.one * radius * math.max(0.02, scale)
			body.move(to, s)
			edge.move(to, s)
		end }
	end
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
-- FUGA (X)
--------------------------------------------------------------------------------
-- `path` = direção x distância até onde a flecha chega
function VfxCeifa.repel(origin: Vector3, path: Vector3, radius: number, charge: number, speed: number)
	if not kit.visible(origin) or path.Magnitude < 0.1 then
		return
	end
	local start = origin + path.Unit * 2 + Vector3.new(0, 2, 0)
	local hit = origin + path
	local ground = hit + kit.GROUND
	local travel = path.Magnitude / speed
	local life = charge + travel + 0.05
	local rise = 1 + path.Magnitude * 0.03
	-- a flecha: haste em brasa, ponta em quatro lâminas e penas de fogo atrás (a frente dela é -Z)
	local pieces: { any } = {
		{ kit.solid(Enum.PartType.Block, Enum.Material.Neon, HONEY, Vector3.new(0.34, 0.34, 9), CFrame.new(start), life), CFrame.new() },
		{ kit.solid(Enum.PartType.Block, Enum.Material.Neon, AMBER, Vector3.new(0.62, 0.62, 6.4), CFrame.new(start), life), CFrame.new(0, 0, 0.6) * CFrame.Angles(0, 0, math.rad(45)) },
	}
	for i = 0, 3 do
		local spin = CFrame.Angles(0, 0, i * math.pi / 2)
		table.insert(pieces, { kit.solid(Enum.PartType.Block, Enum.Material.Neon, HONEY, Vector3.new(0.22, 0.5, 2.6), CFrame.new(start), life), spin * CFrame.new(0, 0.42, -4.5) * CFrame.Angles(math.rad(-20), 0, 0) })
		table.insert(pieces, { kit.solid(Enum.PartType.Block, Enum.Material.Neon, CRIMSON, Vector3.new(0.14, 1, 2), CFrame.new(start), life), spin * CFrame.new(0, 0.6, 3.9) * CFrame.Angles(math.rad(24), 0, 0) })
	end
	local host = kit.anchor(CFrame.new(start), life + 0.8)
	local a = kit.at(host)
	kit.light(host, AMBER, 30, life)
	local trail = kit.emitter(a, TEX.energy, AMBER, { Rate = 90, Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(1, 5), Size = kit.seq(0, 3.4, 1, 0.4),
		Transparency = kit.seq(0, 0, 1, 1), Brightness = 4 })
	local flames = kit.emitter(a, TEX.fireball, WHITE, { Rate = 46, Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(0, 3), Size = kit.seq(0, 4.4, 1, 1), RotSpeed = NumberRange.new(-90, 90),
		Transparency = kit.seq(0, 0.15, 0.6, 0.4, 1, 1), Brightness = 2 })
	kit.ring(CFrame.new(ground + Vector3.new(0, 0.4, 0)), AMBER, radius, 2, charge + travel, 0.35) -- mostra onde vai cair
	task.spawn(function()
		local function place(cf: CFrame)
			host.CFrame = cf
			for _, piece in ipairs(pieces) do
				piece[1].CFrame = cf * piece[2]
			end
		end
		VfxInfinito.animate(charge, function(t)
			-- puxada para trás como num arco, já apontando para o alvo
			place(CFrame.lookAt(start, hit) * CFrame.new(0, 0, 3.4 * t * (2 - t)) * CFrame.Angles(0, 0, t * 3))
		end)
		kit.ring(CFrame.lookAt(start, hit) * CFrame.Angles(math.rad(90), 0, 0), HONEY, 1, 7, 0.25, 0.5)
		local from = start
		VfxInfinito.animate(travel, function(t)
			local function spot(k: number): Vector3
				return from:Lerp(hit, k) + Vector3.new(0, 4 * k * (1 - k) * rise, 0)
			end
			place(CFrame.lookAt(spot(t), spot(t + 0.02)) * CFrame.Angles(0, 0, t * 14))
		end)
		trail.Enabled = false
		flames.Enabled = false
		VfxExplosao.play(ground, radius, 0.85)
		kit.pack("Explosao", hit, { Scale = radius / 11, Color = AMBER, Hot = HONEY })
		kit.pack("Rachadura", ground + Vector3.new(0, 0.3, 0), { Scale = radius / 9, Color = AMBER, Hot = HONEY })
		-- florada: pétalas de fogo que abrem em três voltas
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
		debris(ground, radius * 0.5, 26, 34)
		sparks(hit, HONEY, 90, radius * 6)
		kit.energy(hit, AMBER, 26, radius * 4, 6, 6)
		kit.streaks(hit, HONEY, 60, radius * 9, 1)
		kit.embers(hit, HONEY, 70, 45, 9) -- brasas sobem como vaga-lumes
		kit.groundRing(ground, AMBER, radius * 1.4, 0.6, 1)
		kit.scorch(ground, radius * 0.9, 2.2)
		kit.dust(ground, radius, DUST)
		VfxResto.play({ Position = hit, Ground = ground, Radius = radius * 0.95, Color = AMBER, Hot = HONEY, Time = 11, Form = "Fogo" })
	end)
end

--------------------------------------------------------------------------------
-- CORTE (R)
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

-- quanto um junco se deita `t` segundos depois de a onda passar por ele (0 = em pé)
local function gust(t: number): number
	return if t <= 0 then 0 elseif t < 0.2 then t / 0.2 elseif t < 0.45 then 1 else math.max(0, 1 - (t - 0.45) / 0.6)
end

-- céu de painéis, para quando a malha não chegou
local function bands(ground: Vector3, radius: number, life: number, keep: (p: BasePart) -> ())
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
end

function VfxCeifa.domain(key: any, center: Vector3, facing: Vector3, radius: number, duration: number)
	VfxCeifa.endDomain(key)
	if not kit.visible(center) then
		return
	end
	local life = duration + 2
	local ground = center + kit.GROUND
	local ended = false
	local sky: { BasePart } = {} -- some junto com a casca
	local pieces: { BasePart } = {} -- afunda no chão quando a casca quebra
	local effects: { Instance } = {}
	local restore: () -> () = function() end
	local water: VfxAgua.Water? = nil
	local shell = VfxCupula.new(ground, radius, { Color = NIGHT, Glow = ROSE, Open = OPEN, Life = life })
	kit.flash(center, CRIMSON, 9)
	kit.groundRing(ground, ROSE, radius, OPEN, 1.4)

	task.delay(OPEN, function()
		if ended then
			return
		end
		restore = VfxInfinito.hideScenery(center, radius)
		kit.flash(center, WHITE, 10)
		local heaven = VfxMalha.new("Ceu", CFrame.new(ground), Vector3.one * radius, { Color = WHITE, Life = life })
		if heaven then
			table.insert(sky, heaven.part)
		else
			bands(ground, radius, life, function(p)
				table.insert(sky, p)
			end)
		end
		local flat = Vector3.new(facing.X, 0, facing.Z)
		local ahead = flat.Magnitude > 0.05 and flat.Unit or Vector3.new(0, 0, -1)

		-- o Santuário Malevolente (modelo do dono do jogo) sobe do chão, na frente de quem abriu o domínio, com a fachada virada para ele
		local foot = ground + ahead * radius * 0.53
		local home = CFrame.lookAt(foot, ground)
		local size = radius * 0.051 -- o templo tem 11,5 medidas de altura
		local temple: { VfxMalha.Shape } = {}
		for i = 1, VfxMalha.temple() do
			local shape = VfxMalha.new("Templo" .. i, home, Vector3.one * size, { Color = WHITE, Life = life, Matte = true })
			if shape then
				table.insert(temple, shape)
				table.insert(pieces, shape.part)
			end
		end
		if #temple > 0 then
			-- luz vermelha no fundo das bocas e luz quente na fachada, para o templo aparecer no escuro do domínio
			for _, l in ipairs({ { Vector3.new(0, 3.4, -1.6), CRIMSON, 9, 0.7 }, { Vector3.new(-5.5, 6.5, -11), AMBER, 14, 0.3 }, { Vector3.new(5.5, 7.5, -11), WHITE, 15, 0.26 } }) do
				local lamp = kit.anchor(home * CFrame.new(l[1] :: Vector3 * size), life)
				table.insert(effects, lamp)
				local light = kit.light(lamp, l[2] :: Color3, math.min(60, (l[3] :: number) * size), life, true)
				light.Brightness *= l[4] :: number
			end
			-- bafo que sai da boca da frente
			local breath = kit.emitter(kit.at(kit.anchor(home * CFrame.new(0, 2.6 * size, -2.6 * size), life)), TEX.smoke, Color3.fromRGB(150, 30, 34), { Rate = 7, Lifetime = NumberRange.new(1.4, 2.4),
				Speed = NumberRange.new(1.2 * size, 2.2 * size), SpreadAngle = Vector2.new(16, 16), EmissionDirection = Enum.NormalId.Front, Size = kit.seq(0, 0.7 * size, 1, 2.6 * size),
				RotSpeed = NumberRange.new(-30, 30), Transparency = kit.seq(0, 1, 0.2, 0.75, 1, 1), LightEmission = 0.2 })
			table.insert(effects, breath)
			kit.dust(foot, radius * 0.4, Color3.fromRGB(80, 40, 40))
			task.spawn(function()
				local t0 = os.clock()
				local rise = 0
				while rise < 1 and not ended do
					rise = math.min(1, (os.clock() - t0) / 0.7)
					local cf = home * CFrame.new(0, -11.6 * size * (1 - rise) ^ 3, 0)
					for _, shape in ipairs(temple) do
						shape.move(cf, Vector3.one * size)
					end
					task.wait()
				end
			end)
		end

		-- lua crescente enorme por trás do altar
		local spot = ground + ahead * radius * 0.7 + Vector3.new(0, radius * 0.6, 0)
		local moonFace = CFrame.lookAt(spot, center) * CFrame.Angles(0, 0, 0.5)
		local moon = crescent(moonFace, radius * 0.27, Color3.fromRGB(176, 8, 16), life)
		for _, p in ipairs(moon.parts) do
			table.insert(sky, p)
		end
		-- o piso de água, com o templo e a lua refletidos
		local pool = VfxAgua.new(ground, radius, { Life = life, Temple = home, Scale = size, Front = 2.2, Moon = { At = spot, Radius = radius * 0.27, Color = Color3.fromRGB(176, 8, 16) } })
		water = pool
		for _, p in ipairs(pool.parts) do
			table.insert(sky, p)
		end
		local glow = kit.emitter(kit.at(kit.anchor(moonFace * CFrame.new(radius * 0.1, 0, -1), life)), TEX.glow, CRIMSON, { Rate = 0.5, Lifetime = NumberRange.new(6), Speed = NumberRange.new(0),
			Size = kit.seq(0, radius * 0.8, 1, radius * 0.9), Transparency = kit.seq(0, 1, 0.3, 0.92, 0.7, 0.92, 1, 1) })
		glow:Emit(1)
		table.insert(effects, glow)

		-- touceiras de junco escuro com espiga vermelha, mais altas perto da borda
		local reeds: { { stem: VfxMalha.Shape, ear: VfxMalha.Shape, base: CFrame, size: Vector3, r: number, seed: number } } = {}
		for i = 1, 62 do
			local a, r = i * 2.39996, radius * (0.6 + 0.35 * math.sqrt(i / 62)) -- só na beira: o meio é água limpa
			local at = ground + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			if (at - foot).Magnitude > 6.6 * size then
				local h = 2.6 + r / radius * 4.6 + math.random() * 1.6
				local base = CFrame.new(at) * CFrame.Angles(0, math.random() * 6, 0)
				local s = Vector3.new(h * 1.5, h, h * 1.5)
				local stem = VfxMalha.new("Tufo", base, s, { Color = Color3.fromRGB(96, 34, 34), Life = life, Matte = true })
				local ear = VfxMalha.new("Espiga", base, s, { Color = if i % 4 == 0 then ROSE else Color3.fromRGB(170, 12, 20), Life = life })
				if stem and ear then
					table.insert(pieces, stem.part)
					table.insert(pieces, ear.part)
					table.insert(reeds, { stem = stem, ear = ear, base = base, size = s, r = r, seed = math.random() * 6 })
				end
			end
		end
		-- brasas no ar
		local flies = kit.emitter(kit.at(kit.anchor(CFrame.new(ground + Vector3.new(0, 5, 0)), life)), TEX.star, HONEY, { Rate = 26, Lifetime = NumberRange.new(2, 3.5),
			Speed = NumberRange.new(4, 13), Size = kit.seq(0, 0, 0.2, 0.7, 0.8, 0.6, 1, 0), Brightness = 3 })
		table.insert(effects, flies)
		-- névoa rala junto da borda: a água do meio fica limpa para se ver o reflexo
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			local mist = kit.emitter(kit.at(kit.anchor(CFrame.new(ground + Vector3.new(math.cos(a), 0.05, math.sin(a)) * radius * 0.86), life)), TEX.smoke, Color3.fromRGB(105, 26, 26), { Rate = 3,
				Lifetime = NumberRange.new(2.5, 4), Speed = NumberRange.new(0.8, 2.4), SpreadAngle = Vector2.new(0, 180), EmissionDirection = Enum.NormalId.Front, Size = kit.seq(0, 6, 1, 11),
				RotSpeed = NumberRange.new(-12, 12), Transparency = kit.seq(0, 1, 0.25, 0.72, 0.7, 0.78, 1, 1), LightEmission = 0.1 })
			table.insert(effects, mist)
		end

		-- a cada onda os juncos se deitam do centro para fora
		local waveAt = os.clock()
		task.spawn(function() -- um relógio só mexe todas as touceiras
			while not ended and #reeds > 0 and reeds[1].stem.part.Parent do
				local now = os.clock()
				for _, reed in ipairs(reeds) do
					local lean = 0.6 * gust(now - waveAt - reed.r / radius * 0.45) + 0.05 * math.sin(now * 1.6 + reed.seed)
					local cf = CFrame.lookAt(reed.base.Position, reed.base.Position + (reed.base.Position - ground)) * CFrame.Angles(-lean, 0, 0) * reed.base.Rotation
					reed.stem.move(cf, reed.size)
					reed.ear.move(cf, reed.size)
				end
				task.wait()
			end
		end)
		-- OS CORTES: os mesmos do Dismantle e do Cleave (arquivo do dono), sem parar, cada hora num lugar da cúpula; de tempos em tempos o estouro inteiro atravessa o domínio
		task.spawn(function()
			local t0, n = os.clock(), 0
			while not ended and os.clock() - t0 < duration - 1.4 do
				n += 1
				if n % 5 == 1 then
					waveAt = os.clock()
				end
				local a = n * 2.39996 + math.random() * 0.6
				local r = radius * (0.12 + 0.62 * math.sqrt(math.random()))
				local p = center + Vector3.new(math.cos(a) * r, 1 + math.random() * 7, math.sin(a) * r)
				local turn = math.random() * math.pi * 2
				local dir = Vector3.new(math.cos(turn), 0, math.sin(turn))
				if n % 9 == 5 then
					local from = center + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 0.6
					VfxSukuna.release(from, (center - from).Unit, 1, true)
					Audio.play("SusanooCorte", 0.35, 1.05, from)
				else
					VfxSukuna.slash(p, dir, 0.7 + math.random() * 0.3)
					if n % 2 == 0 then
						Audio.play("Lamina", 0.3, 0.9 + math.random() * 0.3, p)
					end
				end
				task.wait(if Ajustes.calm() or Ajustes.flash() < 1 then 0.7 else 0.24) -- quem pediu menos clarões vê menos cortes
			end
		end)
	end)

	local function stop()
		if ended then
			return
		end
		ended = true
		restore()
		if water then
			water.stop()
		end
		shell.shatter() -- a casca inteira, no mesmo instante
		for _, p in ipairs(sky) do
			p:Destroy()
		end
		for _, e in ipairs(effects) do -- a peça invisível que segura o efeito vai junto
			local host = if e:IsA("BasePart") then e else e:FindFirstAncestorWhichIsA("BasePart")
			local whole = host or e
			whole:Destroy()
		end
		for _, p in ipairs(pieces) do -- o templo e os juncos afundam na terra, inteiros
			if p.Parent then
				local deep = if string.sub(p.Name, 1, 6) == "Templo" then radius * 0.6 else p.Size.Y + 2
				kit.tween(p, 0.7, { CFrame = p.CFrame - Vector3.new(0, deep, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				kit.expire(p, 0.72)
			end
		end
		kit.embers(center, ROSE, 70, 60, 10)
	end
	local record = { stop = stop }
	domains[key] = record
	task.delay(duration - VfxCupula.Crack, function()
		if domains[key] == record then
			shell.crack()
		end
	end)
	task.delay(duration, function()
		if domains[key] == record then
			VfxCeifa.endDomain(key)
		end
	end)
end

return VfxCeifa
