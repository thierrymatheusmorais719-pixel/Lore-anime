--!strict
-- VfxGuerra (ModuleScript) — ReplicatedStorage > Modules > VfxGuerra
-- Efeitos do poder Guerra Índigo (roda só no cliente):
--   skill   Mar de Chamas: três ondas de fogo correm pelo chão e deixam tudo em brasa
--   repel   Estrela Cadente: um meteoro enorme rasga o céu e abre uma cratera
--   merge   Corte do Horizonte: o colosso desce as duas espadas e uma lâmina de energia parte o chão até longe
--   titan / slash / endTitan   o Colosso Índigo: chegada, golpes e fim (o corpo é o módulo Colosso)

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local Colosso = require(script.Parent:WaitForChild("Colosso"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rand = Vector3.new, Formas.rand

local VfxGuerra = {}

local INDIGO, SKY, ICE = Color3.fromRGB(62, 104, 246), Color3.fromRGB(120, 190, 255), Color3.fromRGB(214, 240, 255)
local FIRE, GOLD, EMBER = Color3.fromRGB(255, 92, 20), Color3.fromRGB(255, 196, 90), Color3.fromRGB(190, 34, 8)
local SOOT, SMOKE = Color3.fromRGB(26, 22, 24), Color3.fromRGB(84, 76, 78)
local DUST = Color3.fromRGB(180, 172, 164)

local function smoke(pos: Vector3, spread: number, size: number, count: number, life: number, color: Color3)
	kit.smoke(kit.at(kit.anchor(CFrame.new(pos), life + 0.6)), spread, size, count, life, color)
end

-- parede de fogo de verdade: núcleo claro, corpo laranja e borda que esfria em fumaça
local function blaze(ground: Vector3, width: number, height: number, life: number, count: number)
	local host = kit.anchor(CFrame.new(ground + V(0, height * 0.12, 0)), life + 1.4, V(width, 0.4, width))
	kit.emitter(host, TEX.fireball, FIRE, { Color = kit.cooling(GOLD, FIRE), Lifetime = NumberRange.new(life * 0.5, life), Speed = NumberRange.new(height * 0.5, height * 1.5), SpreadAngle = Vector2.new(16, 16), EmissionDirection = Enum.NormalId.Top, Drag = 0.8,
		Size = kit.seq(0, height * 0.25, 0.3, height * 0.6, 1, height * 0.18), RotSpeed = NumberRange.new(-80, 80), Transparency = kit.seq(0, 0.15, 0.5, 0.35, 1, 1), LightEmission = 0.9, Brightness = 3 }):Emit(count)
	kit.emitter(host, TEX.energy, FIRE, { Color = ColorSequence.new(GOLD, EMBER), Lifetime = NumberRange.new(life * 0.5, life * 1.1), Speed = NumberRange.new(height * 0.7, height * 1.9), SpreadAngle = Vector2.new(12, 12), EmissionDirection = Enum.NormalId.Top,
		Size = kit.seq(0, height * 0.35, 0.3, height * 0.7, 1, height * 0.1), RotSpeed = NumberRange.new(-50, 50), Transparency = kit.seq(0, 0, 0.5, 0.2, 1, 1), Brightness = 5, ZOffset = 0.5 }):Emit(count)
end

--------------------------------------------------------------------------------
-- MAR DE CHAMAS (E)
--------------------------------------------------------------------------------
function VfxGuerra.skill(pos: Vector3, radius: number)
	if not kit.visible(pos) then
		return
	end
	local ground = pos + kit.GROUND
	kit.flash(pos, FIRE, 6)
	kit.light(kit.anchor(CFrame.new(pos + V(0, 5, 0)), 1.9), FIRE, radius * 2, 1.8)
	for wave = 1, 3 do
		task.delay((wave - 1) * 0.13, function()
			local r = radius * (0.2 + wave * 0.25)
			local count = 4 + wave * 3
			for i = 1, count do
				local a = (i + wave * 0.5) / count * math.pi * 2
				local spot = ground + V(math.cos(a), 0, math.sin(a)) * r
				blaze(spot, radius * 0.24, 7 + wave * 3 + rand(0, 3), 0.75 + wave * 0.12, 3)
				if i % 2 == 0 then
					local out = V(math.cos(a), 0, math.sin(a))
					local h = 8 + wave * 3 + rand(0, 4)
					kit.tongue(spot, h, out * h * 0.4, FIRE, GOLD, h * 0.34, 0.7 + rand(0, 0.4))
				end
			end
			kit.groundRing(ground, FIRE, r + radius * 0.25, 0.4, 0.7)
		end)
	end
	kit.scorch(ground, radius * 0.95, 3)
	kit.cracks(ground, radius * 0.9, FIRE, 9, 2)
	kit.embers(pos, GOLD, 110, radius * 2.6, 12)
	kit.sparks(pos, GOLD, 60, radius * 3)
	kit.dust(ground, radius * 0.9, DUST)
	task.delay(0.5, function()
		smoke(ground + V(0, 6, 0), radius, 11, 18, 2.6, SOOT)
	end)
end

--------------------------------------------------------------------------------
-- ESTRELA CADENTE (X). `path` = direção x distância até o ponto da queda
--------------------------------------------------------------------------------
function VfxGuerra.repel(origin: Vector3, path: Vector3, radius: number, charge: number, speed: number)
	local hit = origin + path
	if not kit.visible(hit) or path.Magnitude < 0.1 then
		return
	end
	local ground = Formas.floor(hit, hit.Y + kit.GROUND.Y)
	local fall = charge + path.Magnitude / speed
	local size = radius * 0.62
	local from = ground - path.Unit * 70 + V(0, 150, 0)
	local cf = CFrame.lookAt(from, ground)
	-- aviso no chão e o céu se abrindo
	kit.sigil(ground, FIRE, GOLD, radius, fall)
	kit.flash(from, GOLD, 10)
	kit.ring(cf * CFrame.Angles(math.rad(90), 0, 0), FIRE, 4, 34, 0.7, 1.2)
	-- rocha feita de blocos irregulares, com lava nas frestas
	local rocks: { any } = {}
	table.insert(rocks, { kit.solid(Enum.PartType.Ball, Enum.Material.Neon, Color3.fromRGB(255, 74, 12), Vector3.one * size * 0.96, cf, fall + 0.05), CFrame.new() })
	for i = 1, 26 do
		local y = 1 - (i - 0.5) / 26 * 2
		local a, flat = i * 2.39996, math.sqrt(1 - y * y)
		local dir = V(math.cos(a) * flat, y, math.sin(a) * flat)
		local s = size * rand(0.24, 0.44)
		table.insert(rocks, { kit.solid(Enum.PartType.Block, Enum.Material.Slate, Color3.fromRGB(58, 44, 42):Lerp(SOOT, rand(0, 0.6)), V(s, s * rand(0.7, 1), s * 0.5), cf, fall + 0.05),
			CFrame.lookAt(dir * size * rand(0.3, 0.44), dir * size) * CFrame.Angles(0, 0, rand(0, 3)) })
	end
	local host = kit.anchor(cf, fall + 2.4)
	local a = kit.at(host)
	local tails = {
		kit.emitter(a, TEX.fireball, FIRE, { Color = kit.cooling(GOLD, FIRE), Rate = 80, Lifetime = NumberRange.new(0.3, 0.75), Speed = NumberRange.new(4, 16), Size = kit.seq(0, size * 1.1, 0.4, size * 0.9, 1, size * 0.2), RotSpeed = NumberRange.new(-120, 120),
			Transparency = kit.seq(0, 0.1, 0.6, 0.4, 1, 1), Brightness = 4 }),
		kit.emitter(a, TEX.smoke, SMOKE, { Rate = 45, Lifetime = NumberRange.new(0.9, 1.9), Speed = NumberRange.new(2, 9), Size = kit.seq(0, size * 0.7, 1, size * 2), RotSpeed = NumberRange.new(-30, 30), Transparency = kit.seq(0, 1, 0.12, 0.5, 1, 1),
			LightEmission = 0, LightInfluence = 1, ZOffset = -2 }),
		kit.emitter(a, TEX.glow, GOLD, { Rate = 30, Lifetime = NumberRange.new(0.12), Speed = NumberRange.new(0), Size = kit.seq(0, size * 2.6, 1, size * 2), Transparency = kit.seq(0, 0.45, 1, 1), LightEmission = 1, Brightness = 3, ZOffset = -1 }),
	}
	kit.light(host, FIRE, 60, fall, true)
	-- cauda comprida de fogo, feita de fitas de luz que apontam para cima
	local back = (from - ground).Unit
	for i = 1, 9 do
		local turn = i / 9 * math.pi * 2
		local side = (cf.RightVector * math.cos(turn) + cf.UpVector * math.sin(turn)) * size * (if i % 3 == 0 then 0.12 else 0.42)
		local root, tip = kit.at(host, side), kit.at(host, side * 0.35 + back * size * rand(2.6, 5.4))
		local b = kit.beam(host, root, tip, ColorSequence.new(if i % 3 == 0 then GOLD else FIRE, EMBER), size * rand(0.4, 0.7), 0.2, NumberSequence.new(0.05, 1))
		b.LightEmission, b.Segments, b.ZOffset = 0.35, 4, -1
		task.delay(fall, function()
			kit.tween(b, 0.25, { Width0 = 0 })
		end)
	end
	task.spawn(function()
		Formas.animate(fall, function(t)
			local at = from:Lerp(ground + V(0, size * 0.2, 0), t ^ 1.7)
			host.CFrame = CFrame.new(at)
			local spin = cf.Rotation * CFrame.Angles(t * 3, t * 1.4, 0)
			for _, r in ipairs(rocks) do
				r[1].CFrame = CFrame.new(at) * spin * r[2]
			end
		end)
		for _, e in ipairs(tails) do
			e.Enabled = false
		end
		local center = ground + V(0, 3, 0)
		kit.dome(center, FIRE, radius * 1.1, 0.8)
		kit.puffs(center, radius * 0.9, radius * 0.6, GOLD, FIRE, 14, 1)
		Formas.starburst(center, radius * 0.4, GOLD, 0.22)
		Formas.crater(ground, radius * 0.72, FIRE, 4.2)
		Formas.meteors(center, FIRE, 11, radius * 3.4, 0.9, ground.Y)
		Formas.windDome(center, radius * 1.2, 9, 1.6, GOLD, 0.6)
		kit.groundRing(ground, FIRE, radius * 1.7, 0.6, 1.6)
		kit.debris(ground, radius * 0.7, 46, 62, 2)
		kit.sparks(center, GOLD, 120, radius * 6)
		kit.embers(center, GOLD, 100, 60, 10)
		kit.dust(ground, radius * 1.5, DUST)
		kit.scorch(ground, radius * 1.2, 4)
		task.wait(0.3)
		smoke(center + V(0, 5, 0), radius * 0.8, 15, 18, 3, SOOT)
		smoke(center + V(0, 18, 0), radius * 0.5, 18, 10, 3.4, SMOKE)
	end)
end

--------------------------------------------------------------------------------
-- LÂMINA DE ENERGIA que corre pelo chão e abre uma fenda. `tall` = altura do corte
--------------------------------------------------------------------------------
local function rift(ground: Vector3, dir: Vector3, length: number, speed: number, tall: number, width: number)
	local side = V(-dir.Z, 0, dir.X)
	local travel = length / speed
	kit.blade(ground + V(0, tall * 0.42, 0), dir, length, tall * 0.62, width, INDIGO, travel, 0)
	kit.blade(ground + V(0, tall * 0.42, 0) - dir * 3, dir, length, tall * 0.5, width * 0.5, ICE, travel, 0)
	local front = kit.anchor(CFrame.new(ground + V(0, 5, 0)), travel + 1.4)
	kit.tween(front, travel, { CFrame = CFrame.new(ground + V(0, 5, 0) + dir * length) }, Enum.EasingStyle.Linear)
	kit.light(front, INDIGO, 58, travel, true)
	local trail = kit.emitter(kit.at(front), TEX.energy, INDIGO, { Color = ColorSequence.new(ICE, INDIGO), Rate = 90, Lifetime = NumberRange.new(0.35, 0.8), Speed = NumberRange.new(6, 26), Size = kit.seq(0, tall * 0.2, 0.4, tall * 0.28, 1, 0.5),
		RotSpeed = NumberRange.new(-120, 120), Transparency = kit.seq(0, 0.1, 0.5, 0.35, 1, 1), Brightness = 4 })
	task.spawn(function()
		local STEP = 9
		local nextStep = 4
		Formas.animate(travel, function(t)
			while length * t >= nextStep do
				local spot = ground + dir * nextStep
				local cf = CFrame.lookAt(spot, spot + dir) * CFrame.Angles(0, rand(-0.1, 0.1), 0)
				kit.solid(Enum.PartType.Block, Enum.Material.Slate, SOOT, V(width * 2.6, 0.14, STEP * 1.15), cf + V(0, 0.08, 0), 3.4)
				local heat = kit.solid(Enum.PartType.Block, Enum.Material.Neon, SKY, V(width, 0.2, STEP * 1.1), cf + V(0, 0.12, 0), 3.4)
				kit.tween(heat, 3.1, { Color = Color3.fromRGB(16, 22, 80), Size = V(width * 0.2, 0.2, STEP * 1.1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				for s = -1, 1, 2 do -- lajes do chão levantam dos dois lados
					local h = rand(2.4, 5.5)
					local soil = kit.soil(spot)
					local lean = CFrame.lookAt(spot + side * s * width * 1.7, spot + side * s * width * 1.7 + dir) * CFrame.Angles(rand(-0.2, 0.2), 0, -s * rand(0.35, 0.75))
					local slab = kit.solid(Enum.PartType.Block, soil.material, soil.color:Lerp(SOOT, rand(0.1, 0.4)), V(h * 0.45, h, STEP * 0.8), lean - V(0, h, 0), 3.2)
					kit.tween(slab, 0.16, { CFrame = lean }, Enum.EasingStyle.Quart)
					task.delay(2.3, function()
						kit.tween(slab, 0.8, { CFrame = lean - V(0, h * 1.6, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					end)
				end
				kit.debris(spot, 4, 6, 44, 1.6)
				kit.sparks(spot + V(0, 2, 0), SKY, 16, 70)
				smoke(spot, 7, 9, 4, 2.2, SMOKE)
				nextStep += STEP
			end
		end)
		trail.Enabled = false
	end)
end

--------------------------------------------------------------------------------
-- CORTE DO HORIZONTE (R). Sem o colosso em campo, ele aparece só para este golpe
--------------------------------------------------------------------------------
function VfxGuerra.merge(origin: Vector3, dir: Vector3, length: number, width: number, charge: number, speed: number, who: any)
	if not kit.visible(origin) then
		return
	end
	local ground = origin + kit.GROUND
	kit.sigil(ground, INDIGO, ICE, width * 1.1, charge + 0.5)
	kit.streaks(origin, SKY, 50, 60, 1)
	task.spawn(function()
		if not Colosso.active(who) then
			local face = CFrame.lookAt(origin, origin + dir)
			Colosso.summon(who, function()
				return face
			end, charge + 1)
		end
		Colosso.strike(who, 1, dir, charge)
	end)
	task.delay(charge * 0.45, function() -- a energia corre pelas espadas erguidas
		local tip = Colosso.core(who)
		if tip then
			kit.flash(tip + V(0, 34, 0), SKY, 9)
			kit.ring(CFrame.new(tip + V(0, 30, 0)), ICE, 26, 3, charge * 0.5, 0.8)
		end
	end)
	task.delay(charge, function()
		local start = ground + dir * 10
		kit.flash(start + V(0, 8, 0), SKY, width * 0.9)
		kit.dome(start + V(0, 4, 0), INDIGO, width * 1.3, 0.6)
		kit.groundRing(ground, SKY, width * 2.6, 0.6, 1.4)
		kit.dust(start, width * 1.8, DUST)
		kit.debris(start, width * 0.7, 30, 60, 2)
		rift(start, dir, length, speed, 46, 2.6)
		task.wait(length / speed)
		local last = start + dir * length
		kit.dome(last + V(0, 6, 0), SKY, width * 1.6, 0.8)
		Formas.starburst(last + V(0, 6, 0), width * 0.4, SKY, 0.2)
		Formas.crater(last, width, INDIGO, 3.4)
		kit.puffs(last + V(0, 3, 0), width, width * 0.5, ICE, INDIGO, 12, 0.9)
		kit.debris(last, width, 34, 60, 2)
		kit.embers(last + V(0, 6, 0), SKY, 80, 60, 8)
		kit.dust(last, width * 1.8, DUST)
	end)
end

--------------------------------------------------------------------------------
-- COLOSSO ÍNDIGO (G)
--------------------------------------------------------------------------------
-- chegada: coluna de fogo azul, chão rachado e o guerreiro crescendo dela
function VfxGuerra.titan(who: any, where: () -> CFrame?, pos: Vector3, time: number)
	local ground = pos + kit.GROUND
	if kit.visible(pos) then
		kit.flash(pos, SKY, 14)
		kit.dome(pos, INDIGO, 26, 0.9)
		kit.groundRing(ground, SKY, 46, 0.8, 2)
		kit.cracks(ground, 30, SKY, 13, 3)
		kit.dust(ground, 34, DUST)
		kit.debris(ground, 16, 40, 58, 1.8)
		Formas.swirl(CFrame.new(pos + V(0, 16, 0)), 20, 10, 1.4, ICE, 1.1)
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			local out = V(math.cos(a), 0, math.sin(a))
			local h = rand(24, 40)
			kit.tongue(ground + out * 11, h, out * -h * 0.12, INDIGO, ICE, h * 0.2, rand(0.8, 1.3))
		end
		kit.embers(pos, SKY, 120, 70, 24)
	end
	Colosso.summon(who, where, time)
end

-- corte do colosso: arco enorme de luz e a marca no chão, `delay` segundos depois de começar
function VfxGuerra.slash(who: any, pos: Vector3, dir: Vector3, step: number, reach: number, delay: number)
	Colosso.strike(who, step, dir)
	if not kit.visible(pos) then
		return
	end
	task.delay(delay - 0.05, function()
		local ground = pos + kit.GROUND
		local face = CFrame.lookAt(pos, pos + dir)
		local kind = (step - 1) % 3
		local roll = if kind == 0 then -0.85 elseif kind == 1 then 0.85 else 0.05
		-- a meia-lua fica virada para a frente, na altura do corte
		local arc = face * CFrame.new(0, 14, -6) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(roll, 0, 0)
		kit.slash(arc, INDIGO, reach * 0.62, 6, 0.4)
		kit.slash(arc, ICE, reach * 0.58, 2, 0.32)
		kit.blade(pos + V(0, 5, 0) + dir * 8, dir, reach * 0.6, 17, 4, INDIGO, 0.34, if kind == 2 then math.rad(90) else roll * 0.7)
		local hit = ground + dir * reach * 0.5
		kit.flash(hit + V(0, 5, 0), SKY, 7)
		kit.groundRing(hit, SKY, 26, 0.45, 1)
		kit.dust(hit, 22, DUST)
		kit.debris(hit, 12, 20, 46, 1.7)
		kit.sparks(hit + V(0, 3, 0), SKY, 60, 110)
		kit.embers(hit + V(0, 4, 0), SKY, 30, 40, 6)
		local across = V(-dir.Z, 0, dir.X)
		local cut = (dir * (if kind == 2 then 0.15 else 1) + across * (if kind == 0 then 0.8 elseif kind == 1 then -0.8 else 1)).Unit
		local mark = CFrame.lookAt(hit + V(0, 0.1, 0), hit + V(0, 0.1, 0) + cut)
		kit.solid(Enum.PartType.Block, Enum.Material.Slate, SOOT, V(3, 0.14, 40), mark, 2.2)
		local heat = kit.solid(Enum.PartType.Block, Enum.Material.Neon, SKY, V(1.1, 0.2, 40), mark, 2.2)
		kit.tween(heat, 2, { Color = Color3.fromRGB(16, 22, 80), Size = V(0.1, 0.2, 40) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end)
end

function VfxGuerra.endTitan(who: any)
	Colosso.finish(who)
end
-- nome comum aos módulos de poderes especiais
VfxGuerra.endDomain = VfxGuerra.endTitan

return VfxGuerra
