--!strict
-- VfxFera (ModuleScript) — ReplicatedStorage > Modules > VfxFera
-- A FERA DA TEMPESTADE: a cena do golpe supremo do Sasuke no Despertar. Nuvens de trovoada fecham o céu, os raios caem e, no fim, um qilin feito
-- de raio (bicho da mitologia: meio cervo, meio dragão) sai das nuvens, dá uma volta e mergulha no centro.
-- Modelo original deste jogo (tools/fauna/fera.py). Só desenho: dano, tempo e alcance são do servidor (Elementos). Roda só no CLIENTE.

local Lighting = game:GetService("Lighting")
local K = require(script.Parent:WaitForChild("LutaKit"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local rad, sin, cos = math.rad, math.sin, math.cos
local rgb = Color3.fromRGB

local VfxFera = {}
VfxFera.Sky = 64 -- altura das nuvens
local WHITE, SKY, BLUE, DEEP = Color3.new(1, 1, 1), rgb(206, 240, 255), rgb(72, 160, 255), rgb(30, 74, 190)
local GLOOM = { rgb(40, 42, 58), rgb(58, 62, 84), rgb(28, 30, 44) }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

--------------------------------------------------------------------------------
-- CÉU
--------------------------------------------------------------------------------
-- escurece só a tela de quem está perto; uma camada própria, que nunca mexe na luz do mapa
local shade: ColorCorrectionEffect?
local shades = 0
local function dusk(center: Vector3, time: number)
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - center).Magnitude > 170 then
		return
	end
	shades += 1
	local mine = shades
	local g = shade
	if not g or not g.Parent then
		g = Instance.new("ColorCorrectionEffect")
		g.Name = "TempestadeLuz"
		g.Parent = Lighting
		shade = g
	end
	kit.tween(g :: Instance, 0.7, { TintColor = rgb(176, 192, 236), Brightness = -0.1, Contrast = 0.16 })
	task.delay(time, function()
		if mine == shades and shade then
			kit.tween(shade, 0.9, { TintColor = WHITE, Brightness = 0, Contrast = 0 })
			task.wait(1)
			if mine == shades and shade then
				shade:Destroy()
				shade = nil
			end
		end
	end)
end
-- clarão rápido dentro das nuvens
local function sheet(top: Vector3, radius: number)
	local at = top + K.polar(rand(0, TAU), rand(0, radius * 0.8), rand(-3, 3))
	kit.flash(at, SKY, rand(5, 9))
	kit.bolt(at, top + K.polar(rand(0, TAU), rand(radius * 0.3, radius), rand(-4, 2)), if rand(0, 1) < 0.5 then SKY else BLUE, rand(0.5, 1), 0.22, 2)
end

-- NUVENS: um teto de trovoada que gira devagar em volta do olho por onde a fera sai
function VfxFera.storm(ground: Vector3, radius: number, time: number)
	local top = ground + V(0, VfxFera.Sky, 0)
	dusk(ground, time)
	if VfxMalha.has("Nuvem1") then
		local n = K.many(17)
		local spot = {}
		for i = 1, n do
			local inner = i <= n * 0.4
			spot[i] = { a = i * 2.4, r = if inner then radius * rand(0.4, 0.62) else radius * rand(0.85, 1.35), y = rand(-3, 4) + (if inner then 3 else 0), s = radius * (if inner then rand(0.3, 0.38) else rand(0.4, 0.56)), turn = rand(0, TAU) }
		end
		K.swarm({ n = n, mesh = function(i) return "Nuvem" .. i % 3 + 1 end, size = function(i)
			local s = spot[i].s
			return V(s, s * 0.52, s)
		end, life = time + 1.1, color = function(i) return GLOOM[i % 3 + 1] end, matte = true, fade = 1 - 1 / (time + 1.1), scale = function(t)
			return smooth(t * (time + 1.1) / 0.8)
		end, at = function(i, t)
			local q = spot[i]
			local a = q.a + t * time * 0.34
			return CF(top + V(cos(a) * q.r, q.y, sin(a) * q.r)) * ANG(0, q.turn - a, 0)
		end })
	end
	local fog = kit.anchor(CF(top), time + 2.6, V(radius * 1.9, 4, radius * 1.9))
	local smoke = kit.emitter(fog, kit.TEX.smoke, GLOOM[1], { Rate = 20, Lifetime = NumberRange.new(1.6, 2.4), Speed = NumberRange.new(0, 2), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, radius * 0.3, 1, radius * 0.55),
		Transparency = kit.seq(0, 1, 0.3, 0.45, 0.7, 0.5, 1, 1), RotSpeed = NumberRange.new(-14, 14), LightEmission = 0, LightInfluence = 1 })
	task.delay(time, function()
		smoke.Enabled = false
	end)
	task.spawn(function() -- relâmpagos lá em cima, cada vez mais seguidos
		local t0 = os.clock()
		while os.clock() - t0 < time do
			sheet(top, radius)
			if rand(0, 1) < 0.4 then
				Audio.play("Raio", 0.28, rand(0.55, 0.75), top)
			end
			task.wait(0.34 - 0.2 * (os.clock() - t0) / time)
		end
	end)
end

--------------------------------------------------------------------------------
-- A FERA
--------------------------------------------------------------------------------
local BODY = 15 -- gomos do corpo
local GAP = 0.034 -- distância entre eles no caminho (1 = o caminho todo)

-- o caminho dela: sai do olho da tempestade, abre uma volta em caracol e mergulha reto no centro
local function route(ground: Vector3, radius: number, dir: Vector3): (u: number) -> (Vector3, Vector3)
	local top = VfxFera.Sky
	local base = math.atan2(-dir.Z, -dir.X) -- termina a volta do lado de quem usou, de frente para o alvo
	local wide = math.min(radius * 0.85, 34)
	return function(u: number): (Vector3, Vector3)
		local round = math.min(u / 0.66, 1)
		local dive = math.clamp((u - 0.58) / 0.42, 0, 1.6)
		local a = base + (round - 1) * rad(330)
		local r = wide * sin(math.clamp(round, 0, 1) * math.pi * 0.62) * (1 - smooth(dive * 1.05))
		local y = top + 8 - 30 * smooth(round) + 9 * sin(round * math.pi) - (top - 22) * math.max(0, dive) ^ 1.7
		local out = V(cos(a), 0, sin(a))
		return ground + out * r + V(0, y, 0), out
	end
end

type Part = { shape: K.Piece, back: number, size: number, turn: CFrame, side: number }

-- `fall` = segundos até bater no chão (o servidor dá o dano nesse instante)
function VfxFera.dive(ground: Vector3, radius: number, dir: Vector3, fall: number, mine: boolean)
	local at = route(ground, radius, dir)
	local big = math.clamp(radius * 0.17, 4.5, 8.5)
	local parts: { Part } = {}
	local life = fall + 0.6
	local function add(name: string, back: number, size: number, color: Color3, turn: CFrame?, side: number?, matte: boolean?)
		table.insert(parts, { shape = K.piece(name, CF(ground - V(0, 40, 0)), V(0.05, 0.05, 0.05), color, life, matte), back = back, size = size, turn = turn or CFrame.identity, side = side or 0 })
	end
	local jaw = CF(0, -0.3, 0.1)
	add("Cabeca", 0, big, SKY)
	add("Mandibula", 0, big, SKY, jaw)
	add("Galhada", 0, big * 1.05, WHITE)
	add("Crina", 0, big * 1.05, BLUE, CF(0, 0, 0.45))
	local eyes: { Part } = {}
	for _, s in ipairs({ -1, 1 }) do
		local eye = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, WHITE, V(0.1, 0.1, 0.1), CF(ground - V(0, 40, 0)), life)
		table.insert(eyes, { shape = { part = eye, move = function(cf: CFrame, size: Vector3)
			eye.CFrame, eye.Size = cf, size * 0.2
		end }, back = 0, size = big, turn = CF(0.33 * s, 0.13, -0.3), side = 0 })
	end
	for i = 1, BODY do
		local k = i / BODY
		local thick = big * (0.94 - 0.6 * k ^ 1.4)
		add("Gomo", 0.028 + i * GAP, thick, if i % 2 == 0 then BLUE else rgb(118, 196, 255))
		if i == 3 or i == 8 then
			for _, s in ipairs({ -1, 1 }) do
				add("Pata", 0.028 + i * GAP, big * (if i == 3 then 1.15 else 0.9), SKY, CF(0.34 * s, -0.2, 0), s)
			end
		end
	end
	add("Rabo", 0.028 + (BODY + 1.1) * GAP, big * 0.62, SKY)
	local glow = kit.anchor(CF(ground + V(0, VfxFera.Sky, 0)), life)
	kit.light(glow, BLUE, 60, life, true).Brightness = 3
	Audio.play("Roar", 0.9, 0.62, if mine then nil else ground)
	Audio.play("Raio", 0.9, 0.6, if mine then nil else ground)

	local due = 0
	local spots: { Vector3 } = table.create(BODY)
	Formas.animate(fall + 0.22, function(t: number)
		local now = t * (fall + 0.22)
		local head = (now / fall) ^ 1.25 -- acelera até bater
		local wave = now * 9
		local function place(u: number): CFrame
			local p, out = at(u)
			local q = at(u + 0.012)
			local way = q - p
			local sway = V(-out.Z, 0, out.X) * sin(wave - u * 34) * big * 0.2 * math.clamp((head - u) * 6, 0, 1) -- o corpo ondula, a cabeça não
			local up = if math.abs(way.Unit:Dot(out)) > 0.92 then Vector3.yAxis else out
			return CFrame.lookAt(p + sway, p + sway + way, up)
		end
		local open = rad(10 + 26 * smooth((now / fall - 0.45) / 0.3) + 4 * sin(now * 30))
		table.clear(spots)
		for list = 1, 2 do
			for i, one in ipairs(if list == 1 then parts else eyes) do
				local u = head - one.back
				local cf = place(u)
				-- ainda dentro da nuvem, ou já dentro do chão: não aparece
				local seen = smooth(u / 0.05) * (1 - smooth((ground.Y - cf.Position.Y) / 5))
				local size = one.size * math.max(0.002, seen)
				local pose = one.turn
				if i == 2 and list == 1 then
					pose = jaw * ANG(-open, 0, 0)
				elseif one.side ~= 0 then -- as pernas remam
					pose = one.turn * ANG(rad(20) * sin(wave * 1.2 + one.side + one.back * 20), 0, 0)
				end
				one.shape.move(cf * CF(pose.Position * size) * pose.Rotation, V(if one.side < 0 then size * 0.98 else size, size, size))
				if list == 1 and seen > 0.5 and i > 4 then
					table.insert(spots, cf.Position)
				end
			end
		end
		local nose = place(head).Position
		glow.CFrame = CF(nose)
		if now >= due then -- raios que correm pelo corpo e escapam para o chão
			due = now + 0.08
			for _ = 1, if Graphics.Current.Effects >= 0.6 then 2 else 1 do
				local a = spots[math.random(1, math.max(1, #spots))]
				if a then
					kit.bolt(a, a + kit.randomDir() * big * rand(1.6, 3.2), if rand(0, 1) < 0.5 then SKY else BLUE, 0.4, 0.12, 0)
				end
			end
			if #spots > 3 then
				kit.bolt(spots[1], spots[math.min(#spots, 5)], WHITE, 0.5, 0.12, 0)
			end
			if now < fall and head > 0.5 then
				kit.bolt(nose, ground + K.polar(rand(0, TAU), rand(2, radius * 0.7)), BLUE, 0.5, 0.12, 1)
			end
		end
	end)
	for _, one in ipairs(parts) do
		one.shape.part:Destroy()
	end
	for _, one in ipairs(eyes) do
		one.shape.part:Destroy()
	end
end

-- A BATIDA: a fera vira descarga e corre pelo chão
function VfxFera.land(ground: Vector3, radius: number, mine: boolean)
	local top = ground + V(0, VfxFera.Sky + 6, 0)
	kit.flash(ground + V(0, 4, 0), SKY, 13)
	for i = 1, 3 do
		kit.bolt(top + V(rand(-6, 6), 0, rand(-6, 6)), ground + K.polar(i * TAU / 3, 1.5), if i % 2 == 0 then SKY else BLUE, if i == 1 then 5 else 2.4, 0.4, if i == 1 then 4 else 1)
	end
	VfxMalha.burst("Coroa", CF(ground), { Color = SKY, Life = 0.7, From = V(3, 3, 3), To = V(radius * 0.8, radius * 0.9, radius * 0.8), Turn = 0.5, Shade = true })
	VfxMalha.burst("Onda", CF(ground + V(0, 1.2, 0)), { Color = BLUE, Life = 0.8, From = V(2, 2, 2), To = V(radius * 1.15, radius * 0.6, radius * 1.15), Turn = -1.4 })
	kit.groundRing(ground, SKY, radius, 0.6, 1.6)
	kit.cracks(ground, radius * 0.75, BLUE, 12, 3)
	kit.scorch(ground, radius * 0.6, 6)
	kit.rocks(ground, radius * 0.45, 9, 2.2)
	kit.debris(ground, radius * 0.5, 8, 34, 1)
	kit.dust(ground, radius, kit.soil(ground).color)
	Audio.play("Blast", 1, 0.85, if mine then nil else ground)
	Audio.play("Raio", 1, 0.8, if mine then nil else ground)
	for i = 1, 8 do -- a descarga corre pelo chão em todas as direções
		local a = i / 8 * TAU + rand(-0.15, 0.15)
		local from = ground + V(0, 0.6, 0)
		task.delay(i % 3 * 0.05, function()
			for step = 1, 3 do
				local to = K.floor(ground + K.polar(a + rand(-0.16, 0.16), radius * step / 3 * rand(0.85, 1), 3)) + V(0, 0.4, 0)
				kit.bolt(from, to, if (i + step) % 2 == 0 then SKY else BLUE, 1.2 - step * 0.22, 0.24, if step == 3 then 1 else 0)
				from = to
				task.wait(0.045)
			end
		end)
	end
	task.spawn(function() -- o chão continua estalando por um instante
		for i = 1, 16 do
			task.wait(0.11)
			local p = K.floor(ground + K.polar(rand(0, TAU), rand(1, radius * 0.7), 3))
			kit.bolt(p, p + K.polar(rand(0, TAU), rand(1, 4), rand(1.5, 5) * (1 - i / 20)), if i % 2 == 0 then SKY else DEEP, 0.3, 0.16, 1)
			if i % 4 == 1 then
				Audio.play("RaioPassaro", 0.3, 0.9, p)
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- CÂMERA DE QUEM USOU
--------------------------------------------------------------------------------
-- cast = nuvens fechando; rain = os raios; fall = a descida
function VfxFera.camera(pos: Vector3, dir: Vector3, range: number, cast: number, rain: number, fall: number)
	local face = K.aim(pos, dir)
	local function at(x: number, y: number, z: number): Vector3
		return face:PointToWorldSpace(V(x, y, z))
	end
	local goal, strike, hit = at(0, 0, -range), cast + rain, cast + rain + fall
	local sky = VfxFera.Sky
	CameraCine.play({
		{ At = 0, Eye = at(2.6, -1.2, -6.4), Look = at(0, 2.2, 0), Fov = 50, Roll = 4, Cut = true }, -- de baixo: a mão sobe e o céu fecha atrás
		{ At = cast * 0.55, Eye = at(1.7, -1.6, -5.6), Look = at(0, 4.4, 0), Fov = 56, Roll = 2 },
		{ At = cast * 0.56, Eye = at(9, 5, 26), Look = goal + V(0, 26, 0), Fov = 72, Cut = true }, -- por trás: a tempestade inteira
		{ At = strike, Eye = at(7, 6, 30), Look = goal + V(0, 24, 0), Fov = 74 },
		{ At = strike + fall * 0.5, Eye = at(16, 5, 34), Look = goal + V(0, sky * 0.62, 0), Fov = 80, Roll = -4 },
		{ At = hit - 0.05, Eye = at(15, 9, 36), Look = goal + V(0, 12, 0), Fov = 74, Roll = -2 },
		{ At = hit + 0.55, Eye = at(13, 12, 42), Look = goal + V(0, 7, 0), Fov = 78 },
	}, hit + 0.6)
end

return VfxFera
