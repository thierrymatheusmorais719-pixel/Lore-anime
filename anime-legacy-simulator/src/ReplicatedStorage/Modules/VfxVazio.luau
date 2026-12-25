--!strict
-- VfxVazio (ModuleScript) — ReplicatedStorage > Modules > VfxVazio
-- VAZIO ROXO: o Golpe Final (tecla R) do poder Infinito Celeste. É aqui que fica todo o visual da habilidade.
-- 1 preparação  o ar escurece e a esfera vermelha nasce na mão direita
-- 2 carga       a azul nasce na esquerda; as duas se aproximam trocando raios até virar uma só, roxa
-- 3 lançamento  a esfera cresce e avança, abrindo um sulco brilhante no chão
-- 4 impacto     quadros de impacto, clarão, ondas de choque, meteoros e coluna de fumaça
-- 5 fim         a cratera e o sulco brilham mais alguns segundos e somem
-- Dano, recarga e alcance são do servidor (CombatAndTrainServer); aqui é só o desenho.

local Lighting = game:GetService("Lighting")
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local VfxOrbe = require(script.Parent:WaitForChild("VfxOrbe"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local ImpactFrames = require(script.Parent:WaitForChild("ImpactFrames"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local VfxResto = require(script.Parent:WaitForChild("VfxResto"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rand, animate = Vector3.new, Formas.rand, Formas.animate

local VfxVazio = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local BLUE, ICE = Color3.fromRGB(28, 90, 255), Color3.fromRGB(130, 215, 255)
local RED, ROSE = Color3.fromRGB(255, 20, 40), Color3.fromRGB(255, 130, 140)
local PURPLE, PINK = Color3.fromRGB(150, 40, 255), Color3.fromRGB(240, 150, 255)
local MAGENTA = Color3.fromRGB(225, 40, 230)

VfxVazio.Residue = 13 -- segundos que a cratera e o sulco ficam no chão

-- o que só quem usou o golpe sente: som e quadros de tela
export type Stage = { sound: (name: string, volume: number, pitch: number) -> (), flash: (color: Color3, strength: number) -> () }

--------------------------------------------------------------------------------
-- LUZ DO AMBIENTE (uma camada de cor própria; nunca mexe na iluminação do mapa)
--------------------------------------------------------------------------------
local grade: ColorCorrectionEffect?
local gradeSerial = 0
local function mood(tint: Color3, brightness: number, contrast: number, time: number)
	local g = grade
	if not g or not g.Parent then
		g = Instance.new("ColorCorrectionEffect")
		g.Name = "VazioRoxoLuz"
		g.Parent = Lighting
		grade = g
	end
	kit.tween(g :: Instance, time, { TintColor = tint, Brightness = brightness, Contrast = contrast })
end
local function clearMood(time: number)
	gradeSerial += 1
	local mine = gradeSerial
	mood(WHITE, 0, 0, time)
	task.delay(time + 0.1, function()
		if grade and mine == gradeSerial then
			grade:Destroy()
			grade = nil
		end
	end)
end

--------------------------------------------------------------------------------
-- PEDAÇOS DA CENA
--------------------------------------------------------------------------------
-- pedras escuras e pontos de luz que se soltam do chão e sobem girando em volta do personagem
local function levitate(center: Vector3, ground: number, time: number)
	local list = {}
	for i = 1, 20 do
		local dark = i % 3 ~= 0
		local s = if dark then rand(0.18, 0.75) else rand(0.1, 0.22)
		local part = kit.solid(if dark then Enum.PartType.Block else Enum.PartType.Ball, if dark then Enum.Material.Slate else Enum.Material.Neon, if dark then Color3.fromRGB(20, 12, 28) else PINK, V(s, s * rand(0.7, 1.1), s), CFrame.new(center.X, ground - 1, center.Z), time + 0.7)
		table.insert(list, { p = part, a = rand(0, 6.28), r = rand(3.5, 9), rise = rand(1.5, 7.5), wait = rand(0, 0.45), spin = rand(-4, 4) })
	end
	task.spawn(function()
		animate(time, function(t)
			for _, q in ipairs(list) do
				local k = math.clamp((t - q.wait) / (1 - q.wait), 0, 1)
				local a = q.a + k * 1.6
				local pull = if t > 0.8 then 1 - (t - 0.8) * 2.2 else 1 -- no fim a esfera começa a puxar tudo
				q.p.CFrame = CFrame.new(center.X + math.cos(a) * q.r * pull, ground - 0.6 + q.rise * k * (2 - k), center.Z + math.sin(a) * q.r * pull) * CFrame.Angles(k * q.spin, k * 3, k * q.spin)
			end
		end)
		for _, q in ipairs(list) do -- o disparo joga tudo para fora
			local out = (q.p.Position - V(center.X, ground, center.Z)) * V(1, 0.4, 1)
			kit.tween(q.p, 0.6, { CFrame = q.p.CFrame + (if out.Magnitude > 0.1 then out.Unit else V(1, 0, 0)) * rand(10, 22), Size = V(0.03, 0.03, 0.03) }, Enum.EasingStyle.Quart)
		end
	end)
end

-- fios de energia correndo do chão para as mãos
local function gather(point: () -> Vector3, ground: number, color: Color3, time: number)
	task.spawn(function()
		local finish = os.clock() + time
		while os.clock() < finish do
			local to = point()
			local a = rand(0, 6.28)
			local from = V(to.X + math.cos(a) * rand(4, 9), ground + rand(0.2, 6), to.Z + math.sin(a) * rand(4, 9))
			local host = kit.anchor(CFrame.new(from), 0.5)
			local tail, head = kit.at(host), kit.at(host)
			local b = kit.beam(host, tail, head, ColorSequence.new(color), 0, 0.2, NumberSequence.new(1, 0))
			b.Segments, b.LightEmission = 6, 0.95
			b.CurveSize0, b.CurveSize1 = rand(-2, 2), rand(-2, 2)
			kit.tween(head, 0.24, { Position = to - from }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(0.12, function()
				kit.tween(tail, 0.26, { Position = to - from }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end)
			task.wait(0.045)
		end
	end)
end

-- sulco: fenda escura com uma faixa de luz no fundo e pedras viradas dos dois lados
local function groove(ground: Vector3, dir: Vector3, long: number, wide: number, life: number)
	local cf = CFrame.lookAt(ground, ground + dir)
	local tearBed, tearGlow = kit.tear(cf + V(0, 0.03, 0), wide * 0.42, long * 1.25, Color3.fromRGB(20, 8, 30), PINK, life + 1)
	local bed = tearBed or kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, Color3.fromRGB(16, 6, 26), V(wide * 0.3, 0.12, long), cf + V(0, 0.08, 0), life + 1)
	local glow = tearGlow or kit.solid(Enum.PartType.Block, Enum.Material.Neon, PINK, V(wide * 0.13, 0.16, long), cf + V(0, 0.12, 0), life + 1)
	kit.tween(glow, 0.7, { Color = PURPLE })
	local soil = kit.soil(ground)
	for side = -1, 1, 2 do
		for _ = 1, 2 do
			local s = rand(0.6, 1.7)
			local at = cf * CFrame.new(side * wide * rand(0.17, 0.27), s * 0.15, rand(-0.45, 0.45) * long) * CFrame.Angles(rand(-0.4, 0.4), rand(0, 3), side * -rand(0.3, 0.9))
			local rock = kit.solid(Enum.PartType.Block, soil.material, soil.color:Lerp(BLACK, rand(0.1, 0.4)):Lerp(PURPLE, 0.1), V(s * 1.4, s * 0.7, s), at - V(0, s * 1.5, 0), life + 1)
			kit.tween(rock, 0.12, { CFrame = at }, Enum.EasingStyle.Quart)
			task.delay(life, function()
				kit.tween(rock, 0.8, { CFrame = at - V(0, s * 1.6, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end)
		end
	end
	task.delay(life * 0.5, function()
		kit.tween(glow, life * 0.5, { Color = Color3.fromRGB(40, 10, 80), Size = V(glow.Size.X * 0.15, 0.08, glow.Size.Z) })
		task.wait(life * 0.5)
		kit.tween(bed, 0.8, { Transparency = 1 })
	end)
end

-- explosão em camadas
local function blast(tip: Vector3, ground: Vector3, width: number)
	local R = width * 1.5
	-- massa de energia roxa fervendo: fumaça escura por trás e plasma por cima, sem casca nenhuma
	local cloud = kit.at(kit.anchor(CFrame.new(tip), 2.2))
	kit.emitter(cloud, TEX.smoke, PURPLE, { Color = ColorSequence.new(Color3.fromRGB(58, 10, 96), Color3.fromRGB(24, 6, 44)), Lifetime = NumberRange.new(0.6, 1.3), Speed = NumberRange.new(R * 0.6, R * 2.4), Drag = 4, Size = kit.seq(0, R * 0.5, 0.3, R * 1.1, 1, R * 1.5),
		RotSpeed = NumberRange.new(-60, 60), Transparency = kit.seq(0, 0.1, 0.5, 0.4, 1, 1), LightEmission = 0.1, LightInfluence = 0, ZOffset = -R * 0.5 }):Emit(18)
	kit.emitter(cloud, TEX.energy, MAGENTA, { Color = ColorSequence.new(Color3.fromRGB(255, 214, 255), PURPLE), Lifetime = NumberRange.new(0.35, 0.95), Speed = NumberRange.new(R * 0.6, R * 3), Drag = 4, Size = kit.seq(0, R * 0.4, 0.3, R * 0.95, 1, R * 1.2),
		RotSpeed = NumberRange.new(-190, 190), Transparency = kit.seq(0, 0, 0.45, 0.25, 1, 1), Brightness = 5, ZOffset = R * 0.4 }):Emit(26)
	local front = kit.anchor(CFrame.lookAt(tip, if workspace.CurrentCamera then workspace.CurrentCamera.CFrame.Position else tip + V(0, 0, 1)), 1.6)
	for i, tone in ipairs({ ICE, PINK, MAGENTA }) do -- ondas de choque de pé, viradas para a câmera
		local hoop = Formas.hoop(front, CFrame.Angles(math.rad(90), 0, 0), 1, 0.9 - i * 0.18, tone, 0.1, 0.4)
		task.spawn(function()
			task.wait(i * 0.07)
			animate(0.9, function(t)
				hoop.size(R * (0.4 + 1.5 * (1 - (1 - t) ^ 3)) * (0.75 + i * 0.16))
				hoop.fade(1 - t)
			end)
		end)
	end
	if VfxMalha.ready() then -- a massa roxa incha e se rasga em pontas; aros partidos correm no ar e no chão
		VfxMalha.burst("Nucleo", CFrame.new(tip), { Color = PURPLE, Life = 0.7, From = V(1, 1, 1) * R * 0.2, To = V(1, 1, 1) * R * 0.95, Turn = 1.2, Hold = 0.3 })
		VfxMalha.burst("Rede", CFrame.new(tip), { Color = PINK, Life = 0.95, From = V(1, 1, 1) * R * 0.3, To = V(1, 1, 1) * R * 1.35, Turn = 2, Shade = true })
		VfxMalha.burst("Coroa", CFrame.new(tip), { Color = MAGENTA, Life = 1, From = V(1, 1, 1) * R * 0.3, To = V(1, 1, 1) * R * 2.1, Turn = 0.4, Shade = true })
		VfxMalha.burst("Onda", CFrame.new(ground + V(0, 1.5, 0)), { Color = PINK, Life = 1.1, From = V(1, 1, 1) * R * 0.3, To = V(2.2, 1.6, 2.2) * R, Turn = 1.3, Shade = true })
		VfxMalha.burst("Onda", CFrame.new(tip) * CFrame.Angles(1.2, 0.3, 0.4), { Color = ICE, Life = 0.8, From = V(1, 1, 1) * R * 0.3, To = V(1.7, 1.2, 1.7) * R, Turn = -1.6 })
		task.delay(0.35, VfxMalha.burst, "Vortice", CFrame.new(ground + V(0, 0.6, 0)), { Color = PURPLE, Life = 1.7, From = V(1, 0.6, 1) * R * 1.8, To = V(1, 1.4, 1) * R * 0.5, Turn = 6, Hold = 0.5 }) -- o vazio que sobrou ainda puxa
	end
	-- miolo: três clarões, um dentro do outro, e pontas brancas e magentas
	local a = kit.at(kit.anchor(CFrame.new(tip), 1.8))
	for order, layer in ipairs({ { MAGENTA, 3.6, 0.95, 0.3 }, { PINK, 2.1, 0.7, 0.1 }, { WHITE, 1.15, 0.5, 0 } }) do
		kit.emitter(a, TEX.glow, layer[1] :: Color3, { Lifetime = NumberRange.new(layer[3] :: number), Speed = NumberRange.new(0), Size = kit.seq(0, R * 0.3, 0.18, R * (layer[2] :: number) * 0.8, 1, R * (layer[2] :: number)),
			Transparency = kit.seq(0, layer[4] :: number, 0.55, (layer[4] :: number) + 0.15, 1, 1), Brightness = 4, LightEmission = 1, ZOffset = R * 1.05 + order }):Emit(1)
	end
	kit.emitter(a, TEX.star, WHITE, { Lifetime = NumberRange.new(0.5), Speed = NumberRange.new(0), Size = kit.seq(0, R, 0.25, R * 2.4, 1, 0), Transparency = kit.seq(0, 0, 1, 0.4), Brightness = 3, ZOffset = R * 1.2 }):Emit(1)
	Formas.spikes(tip, WHITE, 24, R * 0.2, R * 1.4, R * 0.1, 0.5)
	Formas.spikes(tip, MAGENTA, 22, R * 0.3, R * 2.2, R * 0.13, 0.75)
	Formas.spikes(tip, BLACK, 16, R * 0.5, R * 1.9, R * 0.09, 0.5)
	kit.light(kit.anchor(CFrame.new(tip), 1.6), PINK, 60, 1.4)
	-- fogo roxo, cacos e faíscas
	kit.emitter(a, TEX.fireball, PINK, { Color = kit.cooling(PINK, PURPLE), Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(R * 0.8, R * 3), Drag = 4, Size = kit.seq(0, R * 0.3, 0.35, R * 0.85, 1, R * 1.1), RotSpeed = NumberRange.new(-70, 70),
		Transparency = kit.seq(0, 0.05, 0.5, 0.35, 1, 1), Brightness = 2, LightEmission = 0.7 }):Emit(12)
	Formas.meteors(tip, PINK, 28, R * 4.4, 1.5, ground.Y)
	kit.streaks(tip, PINK, 60, R * 8, 1.1)
	kit.debris(ground, R * 0.7, 40, 62, 2.2)
	kit.embers(tip, PINK, 70, R * 4, -6)
	-- chão
	kit.groundRing(ground, WHITE, R * 2.6, 0.5, 0.5)
	kit.groundRing(ground, PURPLE, R * 2.1, 0.8, 1.3)
	kit.dust(ground, R * 1.15, Color3.fromRGB(120, 90, 140))
	Formas.crater(ground, R * 0.85, PURPLE, VfxVazio.Residue)
	-- coluna de fumaça roxa que sobe e se desfaz devagar
	local base = kit.at(kit.anchor(CFrame.new(ground + V(0, 1, 0)), 6.2))
	local column = kit.emitter(base, TEX.smoke, PURPLE, { Color = ColorSequence.new(Color3.fromRGB(176, 70, 235), Color3.fromRGB(70, 52, 92)), Rate = 30, Lifetime = NumberRange.new(1.7, 3), Speed = NumberRange.new(16, 34), SpreadAngle = Vector2.new(9, 9),
		EmissionDirection = Enum.NormalId.Top, Drag = 0.5, Size = kit.seq(0, R * 0.55, 0.4, R * 0.95, 1, R * 1.4), RotSpeed = NumberRange.new(-38, 38), Transparency = kit.seq(0, 0.7, 0.15, 0.45, 0.6, 0.68, 1, 1), LightEmission = 0.15, LightInfluence = 0.6, WindAffectsDrag = true })
	column:Emit(24)
	local motes = kit.emitter(base, TEX.glow, PINK, { Rate = 20, Lifetime = NumberRange.new(1, 2.4), Speed = NumberRange.new(4, 18), SpreadAngle = Vector2.new(50, 50), EmissionDirection = Enum.NormalId.Top, Drag = 1, Size = kit.seq(0, 0.35, 0.5, 0.5, 1, 0),
		LightEmission = 1, Brightness = 4, Transparency = kit.seq(0, 0, 0.7, 0.2, 1, 1) })
	task.delay(2.6, function()
		column.Enabled = false
		task.wait(1.6)
		motes.Enabled = false
	end)
	VfxResto.play({ Position = tip, Ground = ground, Radius = R * 1.15, Color = PURPLE, Hot = PINK, Time = 15, Form = "Coroa" }) -- a explosão fica no ar e evapora
end

--------------------------------------------------------------------------------
-- CÂMERA
--------------------------------------------------------------------------------
local function film(origin: Vector3, dir: Vector3, length: number, charge: number, travel: number)
	local face = CFrame.lookAt(origin, origin + dir)
	local function p(x: number, y: number, z: number): Vector3
		return face:PointToWorldSpace(V(x, y, z))
	end
	local tip = charge + travel
	CameraCine.play({
		{ At = 0, Eye = p(-3.6, 3.4, 8.4), Look = p(1.6, 1, -3), Fov = 58 }, -- por cima do ombro: a vermelha nasce
		{ At = charge * 0.27, Eye = p(-1.8, 2.8, 7), Look = p(2.4, 1.1, -3), Fov = 50, Roll = 3 },
		{ At = charge * 0.5, Eye = p(2.4, 2.9, 7.6), Look = p(-1.6, 1.1, -3), Fov = 54, Roll = -4 }, -- desliza para a azul
		{ At = charge * 0.56, Eye = p(8, 0, -11.5), Look = p(0, 1.2, -1.6), Fov = 54, Roll = 6, Cut = true }, -- de frente: as duas se encontram
		{ At = charge * 0.84, Eye = p(4.6, 0.8, -13), Look = p(0, 1.2, -2.4), Fov = 50, Roll = 2 },
		{ At = charge * 0.97, Eye = p(3, 1, -13.5), Look = p(0, 1.3, -3), Fov = 41, Roll = 0 }, -- zoom na esfera pronta
		{ At = charge + 0.02, Eye = p(5.2, 3, 12), Look = p(0, 4, -14), Fov = 72, Cut = true }, -- atrás: ela dispara
		{ At = charge + travel * 0.6, Eye = p(12, 7, -length * 0.12), Look = p(0, 4, -length * 0.72), Fov = 80, Roll = -2 },
		{ At = tip, Eye = p(17, 9, -length + 54), Look = p(0, 7, -length), Fov = 68 },
		{ At = tip + 1.5, Eye = p(24, 20, -length + 44), Look = p(0, 4, -length), Fov = 60 }, -- chega perto da cratera
	}, tip + 2)
end

--------------------------------------------------------------------------------
-- A HABILIDADE
--------------------------------------------------------------------------------
-- origin = quem usou; length/width/charge/speed vêm do GameConfig; stage só existe para quem usou
function VfxVazio.play(origin: Vector3, dir: Vector3, length: number, width: number, charge: number, speed: number, stage: Stage?)
	if not kit.visible(origin) then
		return
	end
	local ground = origin.Y + kit.GROUND.Y
	local face = CFrame.lookAt(origin, origin + dir)
	local travel = length / speed
	if stage then
		film(origin, dir, length, charge, travel)
		stage.sound("Awaken", 0.55, 0.7)
	end

	gradeSerial += 1
	mood(Color3.fromRGB(186, 174, 236), -0.06, 0.24, charge * 0.4)

	-- 1 e 2: as duas esferas
	local redAt, blueAt = face * CFrame.new(2.9, 1, -2.6), face * CFrame.new(-2.9, 1, -2.6)
	local born, meet = 0.24, 0.8 -- frações da carga: quando a azul nasce e quando as duas se juntam
	levitate(origin, ground, charge)
	kit.groundRing(V(origin.X, ground, origin.Z), RED, 11, 0.7, 0.4)
	local red = VfxOrbe.new(redAt, { Color = RED, Hot = ROSE, Size = 2.5, Life = charge * meet + 0.12, Orbits = 2, Splinters = 7 })
	gather(function()
		return redAt.Position
	end, ground, ROSE, charge * 0.4)
	task.spawn(function()
		local blue: VfxOrbe.Orb?
		local nextArc = 0.5
		animate(charge * meet, function(raw)
			local t = raw * meet
			local join = math.clamp((t - 0.52) / (meet - 0.52), 0, 1) -- 0 = nas mãos, 1 = juntas
			join = join * join
			local spin, r = join * math.pi * 2.6, 2.9 * (1 - join)
			local off = V(math.cos(spin) * r, math.sin(spin) * r * 0.75, math.sin(spin) * r * 0.4)
			local middle = face * CFrame.new(0, 1.1, -2.6 - join * 0.8)
			local wobble = V(0, math.sin(t * 40) * 0.06, 0)
			local grow = math.clamp(t / 0.16, 0, 1)
			red.move(middle * CFrame.new(off + wobble), (1 - (1 - grow) ^ 3) * (1 + 0.15 * join))
			if t >= born then
				if not blue then
					blue = VfxOrbe.new(blueAt, { Color = BLUE, Hot = ICE, Size = 2.5, Life = charge * (meet - born) + 0.12, Orbits = 2, Splinters = 7 })
					gather(function()
						return blueAt.Position
					end, ground, ICE, charge * 0.34)
					kit.groundRing(V(origin.X, ground, origin.Z), BLUE, 11, 0.7, 0.4)
					if stage then
						stage.sound("Skill", 0.5, 0.75)
					end
				end
				local up = math.clamp((t - born) / 0.16, 0, 1);
				(blue :: VfxOrbe.Orb).move(middle * CFrame.new(-off - wobble), (1 - (1 - up) ^ 3) * (1 + 0.15 * join))
			end
			if t >= nextArc then -- raios de uma para a outra, cada vez mais seguidos
				nextArc += 0.035 - 0.017 * join
				kit.bolt((middle * CFrame.new(off * 0.75)).Position, (middle * CFrame.new(-off * 0.75)).Position, if math.random() < 0.5 then WHITE else PINK, 0.17, 0.13, 1)
				if stage and join > 0.2 then
					CameraCine.shake(0.15 + join * 0.5, 0.2)
				end
			end
		end)

		-- a fusão
		local seed = face * CFrame.new(0, 1.2, -3.4)
		VfxMalha.burst("Coroa", seed, { Color = PINK, Life = 0.45, From = V(1, 1, 1) * 0.6, To = V(1, 1, 1) * 7, Shade = true })
		VfxMalha.burst("Vortice", seed * CFrame.Angles(math.rad(90), 0, 0), { Color = ICE, Life = 0.7, From = V(1, 1, 1) * 7, To = V(1, 1, 1) * 1.5, Turn = 5, Hold = 0.6 }) -- azul para dentro
		VfxMalha.burst("Onda", seed * CFrame.Angles(math.rad(90), 0, 0), { Color = ROSE, Life = 0.6, From = V(1, 1, 1), To = V(1, 1, 1) * 8, Turn = -1.5 }) -- vermelho para fora
		mood(Color3.fromRGB(176, 154, 236), -0.09, 0.36, 0.1)
		kit.flash(seed.Position, PINK, 4.5)
		Formas.spikes(seed.Position, WHITE, 16, 0.6, 8, 0.7, 0.3)
		Formas.spikes(seed.Position, BLACK, 10, 1.2, 7, 0.35, 0.4)
		if not VfxMalha.ready() then
			kit.ring(seed * CFrame.Angles(math.rad(90), 0, 0), ICE, 0.6, 9, 0.45, 0.22)
			kit.ring(seed * CFrame.Angles(math.rad(70), 0.4, 0), ROSE, 0.6, 7, 0.5, 0.18)
		end
		if stage then
			stage.sound("Crit", 0.7, 0.6)
			stage.flash(PINK, 0.35)
			CameraCine.shake(0.7, 0.35)
		end
		local small = VfxOrbe.new(seed, { Color = PURPLE, Hot = PINK, Second = ICE, Size = 3.4, Life = charge * (1 - meet) + 0.06, Dark = true, Orbits = 3, Zigzags = 5, Splinters = 10 })
		local rest = charge * (1 - meet)
		animate(rest, function(t)
			-- incha, treme e se aperta antes de sair
			small.move(seed, if t < 0.65 then 0.5 + 0.75 * math.sin(t / 0.65 * math.pi / 2) else 1.25 - 0.6 * ((t - 0.65) / 0.35) ^ 2)
		end)

		-- 3: lançamento
		local size = width * 1.15
		local start = V(origin.X, math.max(origin.Y + 1.2, ground + size * 0.46), origin.Z) + dir * 5
		local path = CFrame.lookAt(start, start + dir)
		if stage then
			stage.sound("Ultimate", 1, 0.85)
			stage.flash(PINK, 0.4)
			CameraCine.shake(1.6, 0.7)
			task.spawn(ImpactFrames.play, seed.Position, ImpactFrames.Light)
		end
		mood(Color3.fromRGB(190, 170, 242), -0.05, 0.28, 0.2)
		Formas.starburst(seed.Position, 4, PINK, 0.22)
		if not VfxMalha.burst("Onda", path * CFrame.Angles(math.rad(90), 0, 0), { Color = PINK, Life = 0.6, From = V(1, 1, 1) * 2, To = V(1, 2.4, 1) * width * 1.3, Turn = 1.4, Shade = true }) then
			kit.ring(path * CFrame.Angles(math.rad(90), 0, 0), PINK, 2, width * 2, 0.5, 0.8)
		end
		kit.dust(V(origin.X, ground, origin.Z), width * 0.8, Color3.fromRGB(150, 120, 170))
		kit.rocks(V(origin.X, ground, origin.Z), 5, 9, 1.8)
		local violet = VfxOrbe.new(path, { Color = PURPLE, Hot = PINK, Second = ICE, Size = size, Life = travel + 0.3, Dark = true, Orbits = 3, Zigzags = 6, Splinters = 12 })
		-- rastro: três fitas de energia presas na esfera, mais riscos azuis e vermelhos que se soltam dela
		local tail = kit.anchor(path, travel + 0.9)
		local tailAtt, headAtt = kit.at(tail), kit.at(violet.host)
		for order, layer in ipairs({ { 1.15, MAGENTA, 0.72 }, { 0.7, PURPLE, 0.4 }, { 0.2, WHITE, 0.05 } }) do
			local b = kit.beam(tail, tailAtt, headAtt, ColorSequence.new(layer[2] :: Color3), 0, (layer[1] :: number) * size, NumberSequence.new(1, layer[3] :: number), TEX.glow)
			b.ZOffset, b.LightEmission = order * 0.1 - size, 0.9
			task.delay(travel, function()
				kit.tween(b, 0.5, { Width0 = 0, Width1 = 0 })
			end)
		end
		for _, tone in ipairs({ RED, BLUE, PINK }) do
			kit.emitter(violet.host, TEX.glow, tone, { Rate = 26, Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(size * 0.8, size * 3), Drag = 1.5, Size = kit.seq(0, size * 0.09, 1, 0), Squash = kit.seq(0, 3, 1, 3), Rotation = NumberRange.new(0),
				Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 0.7, Brightness = 3, Transparency = kit.seq(0, 0, 0.7, 0.2, 1, 1) })
		end
		local shell = VfxMalha.new("Cauda", path, V(1, 1, 1), { Color = PINK, Life = travel + 0.05 })
		local shadow = VfxMalha.new("Cauda", path, V(1, 1, 1), { Color = Color3.fromRGB(26, 4, 48), Life = travel + 0.05, Matte = true, Alpha = 0.15 })
		local done, nextRing = 0, 12
		animate(travel, function(t)
			local along = length * t
			local grow = 0.3 + 0.7 * math.min(1, t * 5) ^ 0.6
			violet.move(path * CFrame.new(0, 0, -along) * CFrame.Angles(0, 0, t * 9), grow)
			local nose, wide = path * CFrame.new(0, 0, -along), size * 0.62 * grow
			if shell and shadow then -- o ar se abre em volta dela em fitas
				shell.move(nose * CFrame.Angles(0, 0, t * 11), V(wide, wide, wide * (1 + t)))
				shadow.move(nose * CFrame.Angles(0, 0, -t * 8), V(wide, wide, wide * (1.3 + t)) * 1.08)
			end
			tailAtt.Position = V(0, 0, -math.max(0, along - 46)) -- o rastro acompanha: não vira uma fita sem fim
			while along >= done do
				local mid = origin + dir * (done + 7)
				groove(Formas.floor(mid, ground), dir, 6.4, width, VfxVazio.Residue + (charge - done / speed) * 0.1)
				if done % 12 == 0 then
					kit.bolt(start + dir * done + V(0, size * 0.45, 0), V(mid.X, ground, mid.Z) + V(-dir.Z, 0, dir.X) * width * rand(-1.3, 1.3), PINK, 0.24, 0.25, 1)
				end
				done += 6
			end
			if along >= nextRing then -- o ar se abre em anéis por onde ela passa
				nextRing += 17
				local gate = path * CFrame.new(0, 0, -along) * CFrame.Angles(math.rad(90), 0, 0)
				if not VfxMalha.burst("Onda", gate, { Color = if nextRing % 2 == 0 then ICE else PINK, Life = 0.55, From = V(1, 1, 1) * size * 0.5, To = V(1, 1, 1) * size * 1.3, Turn = 1.2 }) then
					kit.ring(gate, if nextRing % 2 == 0 then ICE else PINK, size * 0.55, size * 1.25, 0.5, 0.3)
				end
			end
		end)

		-- 4: impacto
		local tip = start + dir * length
		local land = Formas.floor(tip, ground)
		if stage then
			CameraCine.shake(2.6, 1.1)
			stage.sound("Ultimate", 1, 0.6)
			stage.sound("Rebirth", 0.7, 0.5)
			task.spawn(function()
				ImpactFrames.play(tip, ImpactFrames.Strong)
				stage.flash(PINK, 0.55)
			end)
		end
		mood(Color3.fromRGB(214, 190, 252), 0, 0.26, 0.08)
		violet.move(path * CFrame.new(0, 0, -length), 0.02)
		blast(tip, land, width)

		-- 5: finalização
		task.wait(0.5)
		mood(Color3.fromRGB(216, 204, 255), -0.08, 0.12, 0.6)
		task.wait(1.6)
		clearMood(1.6)
	end)
end

return VfxVazio
