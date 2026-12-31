--!strict
-- VfxKirin (ModuleScript) — ReplicatedStorage > Modules > VfxKirin
-- O KIRIN: a cena do golpe supremo do Sasuke no Despertar. O céu do próprio jogo fecha (as nuvens de verdade do Roblox), os raios acendem lá em
-- cima, um buraco se abre entre as nuvens e por ele desce um qilin feito de raio (bicho da mitologia: meio cervo, meio dragão). Ele dá a volta no
-- céu, para sobre o alvo, mergulha e vira uma explosão de energia.
-- Modelo original deste jogo (tools/fauna/fera.py). Só desenho: dano, tempo e alcance são do servidor (Elementos). Roda só no CLIENTE.

local Lighting = game:GetService("Lighting")
local K = require(script.Parent:WaitForChild("LutaKit"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local VfxFaisca = require(script.Parent:WaitForChild("VfxFaisca"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local Scenery = require(script.Parent:WaitForChild("Scenery"))
local WeatherConfig = require(script.Parent:WaitForChild("WeatherConfig"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local rad, sin, cos = math.rad, math.sin, math.cos
local rgb = Color3.fromRGB

local VfxKirin = {}
VfxKirin.Sky = 230 -- altura do buraco nas nuvens
-- os momentos da cena, em segundos, para uma batida em 20 (outra duração estica tudo por igual)
VfxKirin.Marks = { Cloud = 2.6, Inside = 5.2, Open = 8.2, Emerge = 9, Follow = 12.4, Wide = 15.2, Stop = 17.2, Dive = 18.3, Hit = 20 }
local MARKS = VfxKirin.Marks
local WHITE, SKY, BLUE, DEEP = Color3.new(1, 1, 1), rgb(206, 240, 255), rgb(72, 160, 255), rgb(30, 74, 190)

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- um raio que anda pelo chão, do centro para fora: uma fita só, em zigue-zague, que acende pedaço por pedaço (leve: dezenas ao mesmo tempo)
function VfxKirin.creep(center: Vector3, a: number, reach: number, width: number, steps: number, wait: number)
	if VfxMalha.has("Estalo3") then -- raio 3D rastejando: dois trechos que seguem o chão, um continuando o outro
		local tints = { body = if math.floor(a * 7) % 3 == 0 then SKY else BLUE, core = VfxFaisca.Blue.core }
		local lead = K.floor(center) + V(0, 0.4, 0)
		for i = 1, 2 do
			local spot = K.floor(center + K.polar(a + rand(-0.22, 0.22), reach * i / 2 * rand(0.88, 1.04), 2)) + V(0, 0.4, 0)
			VfxFaisca.bolt(lead, spot, math.clamp(width * 0.8, 0.2, 0.8), 0.24 + 0.1 * i, tints)
			lead = spot
			task.wait(steps * wait * 0.5)
		end
		return
	end
	local n = steps * 2
	local life = n * wait * 0.5 + 0.26
	local first = K.floor(center) + V(0, 0.4, 0)
	local host = kit.anchor(CF(first), life + 0.1)
	local color = if math.floor(a * 7) % 3 == 0 then SKY else BLUE
	local last = kit.at(host)
	local strands: { Beam } = {}
	for i = 1, n do
		local spot = K.floor(center + K.polar(a + (if i % 2 == 0 then 1 else -1) * rand(0.06, 0.3), reach * i / n * rand(0.88, 1.04), 2)) + V(0, 0.35 + rand(0, 0.7), 0)
		local tip = kit.at(host, spot - first)
		local w = width * (1.1 - 0.7 * i / n)
		for order, l in ipairs({ { 3.4, color, 0.72 }, { 0.8, WHITE, 0 } }) do
			local b = kit.beam(host, last, tip, ColorSequence.new(l[2] :: Color3), w * (l[1] :: number), w * (l[1] :: number) * 0.8, NumberSequence.new(l[3] :: number))
			b.Segments, b.ZOffset, b.Enabled = 1, order * 0.1, false
			table.insert(strands, b)
		end
		last = tip
	end
	for i = 1, n do
		strands[i * 2 - 1].Enabled, strands[i * 2].Enabled = true, true
		task.wait(wait * 0.5)
	end
	for _, b in ipairs(strands) do
		kit.tween(b, 0.2, { Width0 = 0, Width1 = 0 })
	end
end

--------------------------------------------------------------------------------
-- CÉU
--------------------------------------------------------------------------------
-- fecha o céu do jogo só na tela de quem está perto; ao soltar, volta o tempo que estava fazendo
local dark = 0
local function dusk(): () -> ()
	if Scenery.held() then
		return function() end
	end
	dark += 1
	local mine = dark
	local look = Scenery.look(Scenery.current(), WeatherConfig.get("Tempestade"), Lighting.ClockTime)
	look.Atmosphere.Density, look.Atmosphere.Haze = 0.2, 0.8 -- sem neblina: o alto do céu precisa aparecer
	look.Lighting.Brightness, look.Lighting.ExposureCompensation = 0.9, -0.35
	look.Clouds.Color, look.Clouds.Cover, look.Clouds.Density = rgb(58, 64, 88), 0.94, 0.9
	Scenery.hold(look, 2.6)
	return function()
		if mine == dark and Scenery.held() then
			Scenery.hold(nil, 2.5)
		end
	end
end

local CLOUD = { rgb(44, 50, 74), rgb(60, 68, 98), rgb(32, 36, 56) }
type Puff = { host: BasePart, a: number, near: number, far: number, y: number, e: ParticleEmitter }
-- o teto de nuvens macias em volta do lugar por onde ele desce: começa fechado e se abre em roda
local function ceiling(top: Vector3, life: number): { Puff }
	local list: { Puff } = {}
	local n = K.many(38)
	for i = 1, n do
		local inner = i <= n * 0.55
		local a = i * 2.39996
		local far = if inner then rand(66, 84) else rand(104, 180)
		local host = kit.anchor(CF(top), life + 6, V(34, 8, 34))
		local size = if inner then rand(58, 74) else rand(92, 122)
		local e = kit.emitter(host, kit.TEX.smoke, CLOUD[i % 3 + 1], { Rate = 2.6, Lifetime = NumberRange.new(4, 5.5), Speed = NumberRange.new(0, 1.5), SpreadAngle = Vector2.new(180, 180), LockedToPart = true,
			Size = kit.seq(0, size * 0.8, 1, size * 1.15), Transparency = kit.seq(0, 1, 0.2, 0.12, 0.8, 0.18, 1, 1), Rotation = NumberRange.new(-180, 180), RotSpeed = NumberRange.new(-5, 5), LightEmission = 0.08, LightInfluence = 0.5 })
		table.insert(list, { host = host, a = a, near = if inner then 54 * math.sqrt(i / (n * 0.55)) else far * 0.72, far = far, y = rand(-7, 9), e = e })
	end
	return list
end
-- relâmpago dentro das nuvens
local function sheet(top: Vector3, reach: number, power: number)
	local at = top + K.polar(rand(0, TAU), reach * rand(0.3, 1), rand(-4, 8))
	kit.flash(at, SKY, rand(8, 13))
	kit.bolt(at, top + K.polar(rand(0, TAU), reach * rand(0.4, 1.1), rand(-6, 4)), if rand(0, 1) < 0.5 then SKY else BLUE, rand(1, 2) * power, 0.26, 2)
end

--------------------------------------------------------------------------------
-- O CAMINHO: sai de cima das nuvens, atravessa o buraco, dá a volta no céu descendo, para no alto e mergulha
--------------------------------------------------------------------------------
type Course = { at: (dist: number) -> Vector3, out: number, stop: number, hit: number }
local function course(ground: Vector3, dir: Vector3): Course
	local top = VfxKirin.Sky
	local base = math.atan2(-dir.Z, -dir.X) + rad(40)
	local keys = { V(0, top + 230, 0), V(0, top + 90, 0), V(0, top + 24, 0), K.polar(base, 16, top - 14) }
	local COUNT = 10
	for i = 1, COUNT do
		local u = i / COUNT
		table.insert(keys, K.polar(base + rad(56) * i, 34 + 56 * sin(math.pi * math.min(1, u * 1.05)) - 6 * u, top - 34 - 92 * smooth(u)))
	end
	table.insert(keys, K.polar(base + rad(56) * (COUNT + 1), 9, 118))
	local stopKey = #keys
	table.insert(keys, V(0, 96, 0))
	table.insert(keys, V(0, 46, 0))
	table.insert(keys, V(0, 0, 0))
	local hitKey = #keys
	table.insert(keys, V(0, -70, 0))
	table.insert(keys, V(0, -160, 0))
	-- curva suave por todos os pontos, medida em studs para o corpo não esticar nem encolher
	local points, length = { keys[1] }, { 0 }
	local mark: { [number]: number } = { [1] = 0 }
	for i = 1, #keys - 1 do
		local p0, p1, p2, p3 = keys[math.max(1, i - 1)], keys[i], keys[i + 1], keys[math.min(#keys, i + 2)]
		for k = 1, 16 do
			local t = k / 16
			local q = 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t)
			table.insert(length, length[#length] + (q - points[#points]).Magnitude)
			table.insert(points, q)
		end
		mark[i + 1] = length[#length]
	end
	return {
		at = function(dist: number): Vector3
			local low, high = 1, #points
			while high - low > 1 do
				local mid = (low + high) // 2
				if length[mid] <= dist then
					low = mid
				else
					high = mid
				end
			end
			local span = math.max(0.001, length[high] - length[low])
			return ground + points[low]:Lerp(points[high], (dist - length[low]) / span)
		end,
		out = mark[2], stop = mark[stopKey], hit = mark[hitKey],
	}
end
-- quantos studs a cabeça já andou no segundo t (contado na régua de 20 segundos)
local function travelled(c: Course, t: number): number
	local M = MARKS
	if t < M.Stop then
		local u = math.clamp((t - M.Emerge + 0.6) / (M.Stop - M.Emerge + 0.6), 0, 1)
		return c.out + (c.stop - c.out) * (u + 0.09 * sin(u * math.pi)) -- chega já perdendo velocidade
	end
	local rest = (c.hit - c.stop) * 0.1
	if t < M.Dive then
		return c.stop + rest * smooth((t - M.Stop) / (M.Dive - M.Stop))
	end
	local u = (t - M.Dive) / (M.Hit - M.Dive)
	return c.stop + rest + (c.hit - c.stop - rest) * u ^ 2.6
end

--------------------------------------------------------------------------------
-- O CORPO
--------------------------------------------------------------------------------
-- Fios de raio trançados em volta de um miolo escuro (a cor já vem pintada na malha). Várias vezes por segundo cada gomo troca de desenho girando
-- de 60 em 60 graus: a trança continua inteira e o corpo todo estala, como raio, em vez de parecer um boneco
local BODY = 22 -- gomos
local BIG = 13 -- tamanho da cabeça, em studs
type Part = { shape: K.Piece, back: number, size: number, turn: CFrame, side: number, jaw: boolean, braid: boolean, wild: number, roll: CFrame, swell: number }
local JAW = CF(0, -0.3, 0.1)

local function build(hidden: CFrame, life: number): { Part }
	local parts: { Part } = {}
	local function add(name: string, back: number, size: number, turn: CFrame?, side: number?, wild: number?)
		local braid = string.sub(name, 1, 4) == "Gomo"
		local one: Part = { shape = K.piece(name, hidden, V(0.05, 0.05, 0.05), WHITE, life), back = back, size = size, turn = turn or CFrame.identity, side = side or 0, jaw = name == "Mandibula",
			braid = braid, wild = wild or 0, roll = CFrame.identity, swell = 1 }
		table.insert(parts, one)
	end
	add("Cabeca", 0, BIG)
	add("Mandibula", 0, BIG, JAW)
	add("Galhada", 0, BIG * 1.05, nil, nil, 1.6)
	add("Crina", 0, BIG * 1.1, CF(0, 0, 0.4), nil, 5)
	for _, s in ipairs({ -1, 1 }) do
		local eye = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, WHITE, V(0.1, 0.1, 0.1), hidden, life)
		table.insert(parts, { shape = { part = eye, move = function(cf: CFrame, size: Vector3)
			eye.CFrame, eye.Size = cf, size * 0.13
		end }, back = 0, size = BIG, turn = CF(0.3 * s, 0.2, -0.36), side = 0, jaw = false, braid = false, wild = 0, roll = CFrame.identity, swell = 1 })
	end
	local back = BIG * 0.62
	local spine: { Attachment } = {}
	for i = 1, BODY do
		local k = i / BODY
		local thick = BIG * (1.06 - 0.72 * k ^ 1.4)
		add(if i % 2 == 0 then "Gomo" else "GomoB", back, thick)
		table.insert(spine, kit.at(parts[#parts].shape.part))
		if i == 3 or i == 11 then
			for _, s in ipairs({ -1, 1 }) do
				add("Pata", back, BIG * (if i == 3 then 1.25 else 1.05), CF(0.3 * s, -0.16, 0), s)
			end
		end
		back += thick * 0.4 + BIG * (1.06 - 0.72 * math.min(1, (i + 1) / BODY) ^ 1.4) * 0.4 -- um gomo encosta no outro: o fio continua
	end
	add("Rabo", back, BIG * 0.52, nil, nil, 6)
	if Graphics.Current.Effects >= 0.6 then -- a luz macia em volta do corpo
		for i = 1, BODY - 1 do
			local w = BIG * 1.9 * (1 - 0.6 * i / BODY)
			local b = kit.beam(parts[1].shape.part, spine[i], spine[i + 1], ColorSequence.new(BLUE), w, w, NumberSequence.new(0.93))
			b.Segments, b.ZOffset = 1, -2
		end
	end
	return parts
end
-- o estalo: cada peça sorteia outro jeito de estar
local function crackle(parts: { Part })
	for _, one in ipairs(parts) do
		if one.braid then
			one.roll, one.swell = ANG(0, 0, math.random(0, 5) * TAU / 6), rand(0.95, 1.07)
		elseif one.wild > 0 then
			one.roll, one.swell = ANG(rad(rand(-one.wild, one.wild)), rad(rand(-one.wild, one.wild)), rad(rand(-one.wild, one.wild))), rand(0.96, 1.05)
		end
	end
end

-- põe cada peça no lugar com a cabeça em `head` studs do caminho. Devolve os pontos do corpo que estão à vista
local function pose(parts: { Part }, c: Course, head: number, now: number, open: number, ceil: number, floorY: number, spots: { Vector3 })
	table.clear(spots)
	for _, one in ipairs(parts) do
		local d = head - one.back
		local p, q = c.at(d), c.at(d + 2.5)
		local way = q - p
		way = if way.Magnitude > 0.01 then way.Unit else V(0, -1, 0)
		local up = if math.abs(way.Y) > 0.93 then V(way.Z, 0, -way.X) + V(0.2, 0, 0.1) else Vector3.yAxis
		local side = way:Cross(up)
		side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
		p += side * sin(now * 5 - one.back * 0.055) * BIG * 0.24 * math.clamp(one.back / 30, 0, 1) -- o corpo ondula, a cabeça não
		local seen = smooth((ceil + 16 - p.Y) / 22) * (1 - smooth((floorY - p.Y) / 8)) -- dentro da nuvem, ou já dentro do chão, não aparece
		local size = one.size * math.max(0.002, seen)
		local turn = one.turn
		if one.jaw then
			turn = JAW * ANG(-open, 0, 0)
		elseif one.side ~= 0 then -- as pernas remam
			turn = one.turn * ANG(rad(22) * sin(now * 5 + one.side + one.back * 0.1), 0, 0)
		end
		local girth = size * one.swell
		one.shape.move(CFrame.lookAt(p, p + way, up) * CF(turn.Position * size) * turn.Rotation * one.roll, V(girth, girth, if one.braid then size else girth)) -- o comprimento do gomo não muda: a trança não abre
		if seen > 0.6 and one.back > 0 then
			table.insert(spots, p)
		end
	end
end

--------------------------------------------------------------------------------
-- A EXPLOSÃO DE ENERGIA
--------------------------------------------------------------------------------
function VfxKirin.land(ground: Vector3, radius: number, mine: boolean)
	local where = if mine then nil else ground
	local top = ground + V(0, VfxKirin.Sky, 0)
	kit.flash(ground + V(0, 6, 0), WHITE, 13)
	kit.pillar(ground, BLUE, SKY, radius * 0.62, VfxKirin.Sky)
	for i = 1, 3 do
		kit.bolt(top + K.polar(i * TAU / 3, 8), ground + K.polar(i * TAU / 3, 2), if i % 2 == 0 then SKY else BLUE, if i == 1 then 7 else 3.4, 0.5, if i == 1 then 2 else 0)
	end
	-- a esfera de energia: três peles que incham uma atrás da outra, seguram pulsando e então se desfazem, com raios correndo por cima
	local full = radius * 0.74 -- para antes de quem usou
	for i, l in ipairs({ { 1, DEEP, 0.86 }, { 0.9, BLUE, 0.78 }, { 0.5, SKY, 0.5 } }) do
		local reach = full * (l[1] :: number)
		local skin = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, l[2] :: Color3, V(6, 6, 6), CF(ground), 2.6)
		skin.Transparency = l[3] :: number
		kit.tween(skin, 0.4 + i * 0.05, { Size = V(1, 1, 1) * reach * 2 }, Enum.EasingStyle.Quint)
		task.delay(0.5, kit.tween, skin, 0.9, { Size = V(1, 1, 1) * reach * 2.14 }, Enum.EasingStyle.Sine)
		task.delay(1.2 - i * 0.2, kit.tween, skin, 0.9, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		if i == 2 then
			task.spawn(function()
				for step = 1, 14 do
					local r = full * math.min(1.04, 0.5 + step * 0.12)
					for _ = 1, 1 + step % 2 do
						local a, h = rand(0, TAU), rand(0.1, 1.2)
						local function on(x: number, y: number): Vector3
							return ground + V(cos(x) * cos(y), sin(y), sin(x) * cos(y)) * r
						end
						kit.bolt(on(a, h), on(a + rand(0.4, 0.9), math.clamp(h + rand(-0.4, 0.4), 0, 1.4)), if step % 2 == 0 then SKY else WHITE, 1, 0.16, 1)
					end
					task.wait(0.07)
				end
			end)
		end
	end
	-- o miolo: luz macia que enche a esfera, e as labaredas de energia que sobem em volta
	local core = kit.anchor(CF(ground + V(0, full * 0.3, 0)), 2.8)
	local soft = { Lifetime = NumberRange.new(1.5, 1.9), Speed = NumberRange.new(0, 2), SpreadAngle = Vector2.new(180, 180), LightEmission = 1, LightInfluence = 0, Brightness = 2.4 }
	for i, l in ipairs({ { BLUE, 3.4, 0.35 }, { SKY, 2, 0.1 }, { WHITE, 1.1, 0 } }) do
		local o = table.clone(soft) :: any
		local reach = full * (l[2] :: number)
		o.Size = kit.seq(0, reach * 0.3, 0.12, reach, 0.7, reach * 1.1, 1, reach * 0.6)
		o.Transparency = kit.seq(0, l[3] :: number, 0.6, (l[3] :: number) + 0.15, 1, 1)
		o.ZOffset = i
		kit.emitter(core, kit.TEX.glow, l[1] :: Color3, o):Emit(1)
	end
	kit.emitter(core, kit.TEX.energy, SKY, { Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(full * 0.8, full * 1.9), Drag = 2.4, SpreadAngle = Vector2.new(180, 180), Rotation = NumberRange.new(-180, 180), RotSpeed = NumberRange.new(-90, 90),
		Size = kit.seq(0, full * 0.35, 1, full * 0.8), Transparency = kit.seq(0, 0.1, 0.5, 0.4, 1, 1), Brightness = 4 }):Emit(K.many(26))
	kit.burst(ground + V(0, 2, 0), SKY, 16, full * 1.5, 3.4, 0.6, 0.05)
	for i, l in ipairs({ { SKY, 1.15, 1.25, 0 }, { BLUE, 1.5, 0.9, 0.22 } }) do
		task.delay(l[4] :: number, VfxMalha.burst, "Coroa", CF(ground), { Color = l[1] :: Color3, Life = 1.2, From = V(4, 4, 4), To = V(radius * (l[2] :: number), radius * (l[3] :: number), radius * (l[2] :: number)), Turn = if i == 1 then 0.5 else -0.4 })
	end
	VfxMalha.burst("Onda", CF(ground + V(0, 1.2, 0)), { Color = BLUE, Life = 1.2, From = V(3, 3, 3), To = V(radius * 1.7, radius * 0.7, radius * 1.7), Turn = -1.4 })
	for i = 1, 3 do -- ondas de choque, uma atrás da outra
		task.delay((i - 1) * 0.16, kit.groundRing, ground, if i == 2 then BLUE else SKY, radius * (0.9 + i * 0.3), 0.8, 2)
	end
	kit.cracks(ground, radius * 0.85, BLUE, 14, 5)
	kit.scorch(ground, radius * 0.7, 9)
	kit.rocks(ground, radius * 0.5, 9, 3)
	kit.debris(ground, radius * 0.5, 9, 52, 1.3)
	task.delay(0.9, kit.dust, ground, radius * 0.5, kit.soil(ground).color) -- a poeira só depois, para não tapar a energia
	Audio.play("Blast", 1, 0.7, where)
	Audio.play("KirinQueda", 1, 1, where)
	task.delay(0.2, Audio.play, "Slam", 1, 0.6, where)
	for i = 1, 8 do -- a descarga corre pelo chão em todas as direções
		task.spawn(VfxKirin.creep, ground, i / 8 * TAU, radius * 1.35, 2.2, 3, 0.08)
	end
	task.spawn(function() -- o chão continua estalando por um instante
		for i = 1, 26 do
			task.wait(0.12)
			local p = K.floor(ground + K.polar(rand(0, TAU), rand(1, radius * 0.8), 3))
			kit.bolt(p, p + K.polar(rand(0, TAU), rand(1, 5), rand(2, 8) * (1 - i / 30)), if i % 2 == 0 then SKY else DEEP, 0.4, 0.18, 1)
			if i % 5 == 1 then
				Audio.play("RaioPassaro", 0.3, 0.9, p)
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- CÂMERA DE QUEM USOU
--------------------------------------------------------------------------------
local function film(o: Scene, c: Course, slow: number)
	local M = MARKS
	local face = K.aim(o.hero, o.dir)
	local function at(x: number, y: number, z: number): Vector3
		return face:PointToWorldSpace(V(x, y, z))
	end
	local goal, top = o.ground, o.ground + V(0, VfxKirin.Sky, 0)
	local function headAt(t: number): Vector3
		return c.at(travelled(c, t))
	end
	local shots = {
		{ At = 0, Eye = at(2.6, -1.2, -6.4), Look = at(0, 2, 0), Fov = 50, Roll = 4, Cut = true }, -- de baixo: a mão sobe e o céu fecha atrás
		{ At = M.Cloud - 0.05, Eye = at(1.7, -1.7, -5.4), Look = at(0, 4.6, 0), Fov = 58, Roll = 1 },
		{ At = M.Cloud, Eye = at(5, 3, 15), Look = at(0, 30, -20), Fov = 70, Cut = true }, -- por trás: o olhar sobe até as nuvens
		{ At = M.Inside - 0.05, Eye = at(3, 1.4, 11), Look = goal + V(0, 170, 0), Fov = 76, Roll = -3 },
		{ At = M.Inside, Eye = top - V(0, 44, 0) + o.dir * -120, Look = top + V(0, 6, 0), Fov = 62, Cut = true }, -- lá em cima: as nuvens acendem por dentro
		{ At = M.Open + 0.4, Eye = top - V(0, 58, 0) + o.dir * -96, Look = top + V(0, 2, 0), Fov = 66 },
		{ At = M.Open + 0.45, Eye = goal + V(0, 66, 0) + o.dir * -34, Look = top, Fov = 58, Cut = true }, -- de baixo do buraco: ele se abre e a cabeça aparece
		{ At = M.Follow - 0.05, Eye = goal + V(0, 84, 0) + o.dir * -46, Look = top - V(0, 40, 0), Fov = 76, Roll = 5 },
		{ At = M.Follow, Eye = top, Look = top, Fov = 72, Cut = true, Move = function(u: number) -- voando ao lado dele
			local t = M.Follow + (M.Wide - M.Follow) * u
			local head = headAt(t)
			local out = (head - goal) * V(1, 0, 1)
			out = if out.Magnitude > 1 then out.Unit else o.dir
			local way = (headAt(t + 0.15) - head)
			way = if way.Magnitude > 0.01 then way.Unit else o.dir
			return head + out * (54 - 8 * u) + V(0, 6 - 10 * u, 0) + way * 30, head - way * 8
		end },
		{ At = M.Wide, Eye = at(13, 2, 24), Look = goal + V(0, 104, 0), Fov = 84, Cut = true }, -- a pessoa pequena, ele enorme no céu
		{ At = M.Stop + 0.2, Eye = at(9, 1, 20), Look = goal + V(0, 112, 0), Fov = 80 },
		{ At = M.Stop + 0.25, Eye = at(-3.4, 0.4, -7), Look = at(0, 1.8, 0), Fov = 44, Roll = -4, Cut = true }, -- o rosto e a mão, um instante antes
		{ At = M.Dive - 0.05, Eye = at(-2.8, 0.6, -5.8), Look = at(0, 2.2, 0), Fov = 40, Roll = -2 },
		{ At = M.Dive, Eye = at(7, 1, 17), Look = goal + V(0, 88, 0), Fov = 78, Cut = true }, -- o mergulho
		{ At = M.Hit - 0.12, Eye = at(8, 3, 20), Look = goal + V(0, 20, 0), Fov = 74, Roll = -3 },
		{ At = M.Hit + 0.5, Eye = at(9, 5, 26), Look = goal + V(0, 18, 0), Fov = 82 },
		{ At = M.Hit + 2.4, Eye = at(11, 8, 36), Look = goal + V(0, 15, 0), Fov = 76 },
	}
	for _, s in ipairs(shots) do
		s.At *= slow
	end
	CameraCine.play(shots :: any, (M.Hit + 2.4) * slow)
end

--------------------------------------------------------------------------------
-- A CENA
--------------------------------------------------------------------------------
-- hit = segundos até a batida, os mesmos do servidor; struck = chamada no instante da batida
export type Scene = { ground: Vector3, hero: Vector3, dir: Vector3, radius: number, hit: number, mine: boolean, model: Model?, struck: ((ground: Vector3) -> ())? }

function VfxKirin.scene(o: Scene)
	local slow = o.hit / MARKS.Hit
	local ground, top = o.ground, o.ground + V(0, VfxKirin.Sky, 0)
	local human = o.model and o.model:FindFirstChildOfClass("Humanoid")
	local function lives(): boolean -- quem morre ou sai no meio desfaz a cena
		return o.model == nil or (human ~= nil and human.Health > 0 and o.model.Parent ~= nil)
	end
	local path = course(ground, o.dir)
	local where = if o.mine then nil else ground
	local light = dusk()
	if o.mine then
		film(o, path, slow)
	end
	local puffs = ceiling(top, o.hit + 1)
	local parts: { Part }? = nil
	local glow = kit.anchor(CF(top), o.hit + 1)
	local lamp = kit.light(glow, BLUE, 60, o.hit + 1, true)
	lamp.Brightness = 0
	local spots: { Vector3 } = table.create(BODY)
	local flashAt, boltAt, growl, opened, whole, snapAt = 1.2, 0, 0, false, true, 0
	Audio.play("Raio", 0.5, 0.5, where)
	Formas.animate(o.hit, function(k: number)
		local real = k * o.hit
		local t = k * MARKS.Hit
		if not whole then
			return
		elseif not lives() then
			whole = false
			return
		end
		-- as nuvens: giram devagar e, na hora, correm para fora
		local wide = smooth((t - MARKS.Open) / 3.2)
		for _, p in ipairs(puffs) do
			local a = p.a + t * 0.05 + wide * 0.35
			p.host.CFrame = CF(top + V(cos(a), 0, sin(a)) * (p.near + (p.far - p.near) * wide) + V(0, p.y + 6 * wide, 0))
		end
		if t >= flashAt then -- relâmpagos cada vez mais seguidos até abrir; depois só na beira
			flashAt = t + (if t < MARKS.Open then math.max(0.16, 0.7 - 0.07 * t) else 0.3)
			sheet(top, if t < MARKS.Open then 62 else 104, if t < MARKS.Open then 1.4 else 1)
			if t > growl then
				growl = t + 1.1
				Audio.play("Raio", 0.4, rand(0.5, 0.7), where)
			end
		end
		if t >= MARKS.Open and not opened then
			opened = true
			kit.flash(top - V(0, 8, 0), WHITE, 13)
			kit.pillar(ground, DEEP, BLUE, 16, VfxKirin.Sky) -- a luz que desce pelo buraco
			Audio.play("KirinDesce", 1, 1, where)
			Audio.play("Blast", 0.5, 0.6, where)
			if o.mine then
				CameraCine.shake(0.6, 1.2)
			end
		end
		if t < MARKS.Emerge - 0.4 then
			return
		end
		local body = parts or build(CF(ground - V(0, 60, 0)), (MARKS.Hit - MARKS.Emerge + 1.6) * slow)
		parts = body
		if real >= snapAt then
			snapAt = real + 0.075
			crackle(body)
		end
		local head = travelled(path, t)
		local angry = math.max(smooth((t - MARKS.Stop) / 0.5), 1 - smooth((t - MARKS.Emerge - 1.6) / 0.8)) -- ruge ao aparecer e antes de descer
		pose(body, path, head, real, rad(8 + 30 * angry + 4 * sin(real * 26)), top.Y, ground.Y, spots)
		local nose = path.at(head)
		glow.CFrame = CF(nose)
		lamp.Brightness = 4 * smooth((t - MARKS.Emerge) / 1)
		if t >= boltAt then -- raios que correm pelo corpo e escapam
			boltAt = t + 0.07
			for _ = 1, if Graphics.Current.Effects >= 0.6 then 3 else 1 do
				local a = spots[math.random(1, math.max(1, #spots))]
				if a then
					kit.bolt(a, a + kit.randomDir() * BIG * rand(1.2, 2.4), if rand(0, 1) < 0.5 then SKY else BLUE, 0.8, 0.14, 0)
				end
			end
			if #spots > 6 then -- um fio de luz pela espinha
				local i = math.random(1, #spots - 5)
				kit.bolt(spots[i], spots[i + 5], WHITE, 0.9, 0.14, 0)
			end
			if t > MARKS.Dive then
				kit.bolt(nose, ground + K.polar(rand(0, TAU), rand(2, o.radius * 0.8)), BLUE, 0.9, 0.12, 1)
			end
		end
		if t > MARKS.Stop and growl < 90 then
			growl = 99
			Audio.play("Roar", 0.6, 0.62, where)
		end
	end)
	for _, one in ipairs(parts or {}) do
		one.shape.part:Destroy()
	end
	lamp.Brightness = 0
	if whole then
		VfxKirin.land(ground, o.radius, o.mine)
		if o.struck then
			o.struck(ground)
		end
		if o.mine then
			CameraCine.shake(1.6, 1.4)
		end
		task.wait(2.2 * slow)
	elseif o.mine then
		CameraCine.stop()
	end
	for _, p in ipairs(puffs) do
		p.e.Enabled = false
	end
	light()
end

return VfxKirin
