--!strict
-- VfxNika (ModuleScript) — ReplicatedStorage > Modules > VfxNika
-- TODOS OS GOLPES DO GEAR 5 (Luffy no Despertar): corpo de borracha, nuvem branca e raio de desenho animado. Desenhos e coreografia próprios deste jogo.
--   Z Catavento          o braço gira como um cata-vento, incha e solta um soco reto; depois um pé gigante cai de dentro de uma nuvem
--   X Tempestade         uma nuvem abre na frente e dela saem punhos sem parar; o último é o golpe com as duas mãos
--   C Estilingue         as mãos agarram lá na frente, o corpo é atirado girando dentro de uma nuvem e bate de barriga
--   V Trovão Gigante     salta, pisa numa nuvem, enfia o braço no céu, agarra um raio e o crava no chão com o punho gigante (a batida é em CastTime)
--   F Corpo de Nuvem     nuvens giram em volta; na quebra os braços giram e varrem tudo
--   Clique               socos e chutes que esticam com estouro de nuvem; o último é um pé gigante
-- Só desenho e câmera: dano, tempo e alcance são do servidor (PowerConfig e Elementos). Roda só no CLIENTE.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local K = require(script.Parent:WaitForChild("LutaKit"))
local Borracha = require(script.Parent:WaitForChild("Borracha"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local rad, sin, cos = math.rad, math.sin, math.cos
local rgb = Color3.fromRGB

local VfxNika = {}
VfxNika.Jump = 22 -- altura do salto do golpe final, a mesma da pose
local WHITE, PEARL, SHADE, GOLD, HOT, VIOLET = Color3.new(1, 1, 1), rgb(238, 242, 252), rgb(220, 226, 242), rgb(255, 202, 52), rgb(255, 246, 190), rgb(150, 128, 236)

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
-- caminho por pontos: { segundo, lugar, jeito de chegar } — "in" acelera até bater, "out" sai num estalo, nada = suave. Serve para lugar ou número
type Key = { any }
local function track(keys: { Key }, now: number): any
	local a = keys[1]
	for i = 2, #keys do
		local b = keys[i]
		if now < b[1] then
			local k = math.clamp((now - a[1]) / math.max(0.01, b[1] - a[1]), 0, 1)
			k = if b[3] == "in" then k ^ 3 elseif b[3] == "out" then 1 - (1 - k) ^ 3 else smooth(k)
			return a[2] + (b[2] - a[2]) * k
		end
		a = b
	end
	return a[2]
end
local function alive(model: Model): () -> boolean
	local hum = model:FindFirstChildOfClass("Humanoid")
	return function()
		return model.Parent ~= nil and (hum == nil or hum.Health > 0)
	end
end

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
-- estouro de nuvem: gomos que rolam para fora, estufam e somem encolhendo (nunca viram fumaça transparente na frente da luta)
local function puff(p: Vector3, reach: number, size: number, n: number, life: number, flat: boolean?)
	local count = K.many(n)
	K.swarm({ n = count, mesh = function(i) return "Gomo" .. i % 3 + 1 end, matte = true, life = life, color = function(i) return if i % 3 == 0 then SHADE elseif i % 3 == 1 then PEARL else WHITE end,
		size = function(i) return size * (0.7 + (i * 7 % 5) * 0.12) end,
		scale = function(t, i) return K.rise(math.min(1, t * 4)) * (1 - smooth((t - 0.35 - i % 3 * 0.08) / 0.5)) end,
		at = function(i, t)
			local a = i / count * TAU + i * 0.7
			local lift = if flat then 0.25 else sin(i * 2.4)
			local way = V(cos(a), lift, sin(a))
			return CF(p + way * reach * K.out(math.min(1, t * 1.15)) * (0.6 + i % 3 * 0.2)) * ANG(a + t * 3, a, i + t * 2)
		end })
end
VfxNika.puff = puff
-- anel de nuvem em pé, atravessado por um soco ou pelo corpo
local function hoop(at: CFrame, radius: number, size: number, life: number)
	local n = K.many(10)
	K.swarm({ n = n, mesh = function(i) return "Gomo" .. i % 3 + 1 end, matte = true, life = life, color = function(i) return if i % 2 == 0 then WHITE else PEARL end, size = V(size, size, size * 0.9),
		scale = function(t) return K.rise(math.min(1, t * 4)) * (1 - smooth((t - 0.4) / 0.55)) end,
		at = function(i, t)
			local a = i / n * TAU
			local r = radius * (0.45 + 0.55 * K.out(t))
			return at * CF(cos(a) * r, sin(a) * r, 0) * ANG(0, 0, a) * ANG(rad(90), 0, 0)
		end })
end
-- raio de desenho animado: amarelo com o miolo claro. `at` devolve o quadro (a ponta no LookVector) e `long` o comprimento
local function toy(life: number, at: (now: number) -> CFrame, long: (now: number) -> number)
	local host = kit.anchor(at(0), life + 0.2)
	kit.light(host, GOLD, 26, life, true)
	for i, name in ipairs({ "Raio", "RaioLuz" }) do
		K.swarm({ n = 1, mesh = name, matte = false, life = life, color = if i == 1 then GOLD else HOT, size = 1, at = at, frame = function(_, t)
			local now = t * life
			local l = long(now) / 2
			local cf = at(now)
			if i == 1 then
				host.CFrame = cf
			end
			return cf * ANG(0, 0, sin(now * 34) * 0.12), V(l * 0.8, l * (if i == 1 then 0.8 else 0.84), l)
		end })
	end
end
local function zaps(p: () -> Vector3, reach: number, time: number, gap: number, living: () -> boolean) -- raios soltos em volta
	local t0 = os.clock()
	while os.clock() - t0 < time and living() do
		local c = p()
		for i = 1, K.many(2) do
			kit.bolt(c + kit.randomDir() * reach * 0.35, c + kit.randomDir() * reach * rand(0.8, 1.3), if i == 1 then GOLD else VIOLET, reach * 0.04, 0.13, 1)
		end
		task.wait(gap)
	end
end
local function streaks(p: CFrame, long: number, n: number, wide: number) -- riscos de ar rentes ao golpe
	for i = 1, K.many(n) do
		local a = i * 2.4
		Formas.thrust((p * CF(cos(a) * wide, sin(a) * wide * 0.8, -rand(2, long * 0.4))).Position, p.LookVector, long * rand(0.35, 0.6), 0.8, if i % 3 == 0 then PEARL else WHITE, rand(0.2, 0.34))
	end
end

--------------------------------------------------------------------------------
-- Z: CATAVENTO
--------------------------------------------------------------------------------
local function catavento(s: K.Scene)
	local a: any = s.ability
	local model = s.model
	if not model then
		return
	end
	local living = alive(model)
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local big = if type(s.more) == "number" then s.more / a.Size else 1
	local fly = a.Range / a.Speed
	local stomp = cast + a.Queda.Wait
	local face = K.aim(s.pos, s.dir)
	local ground = K.floor(s.pos + s.dir * a.Queda.Range)
	local size = 4.4 * math.clamp(big, 1, 1.7)
	local where = if s.mine then nil else s.pos
	local function at(x: number, y: number, z: number): Vector3
		return face:PointToWorldSpace(V(x, y, z))
	end
	-- o braço: três voltas cada vez mais largas ao lado do corpo e o soco sai do embalo
	local turns = 3
	task.spawn(Borracha.arm, model, { limb = "Right Arm", life = cast + fly + 0.62, alive = living, lag = 24, slim = 0.58,
		at = function(now, from)
			if now < cast then
				local k = now / cast
				local q = -k * k * turns * TAU - rad(40)
				local r = 2 + 5.5 * k
				return at(1.7 + k, 1 + sin(q) * r, cos(q) * r)
			end
			return track({ { cast, at(2.7, 1 - sin(rad(40)) * 7.5, cos(rad(40)) * 7.5) }, { cast + fly, at(0.4, 0.8, -a.Range), "out" }, { cast + fly + 0.26, at(0.4, 0.9, -a.Range - 1) }, { cast + fly + 0.6, from, "in" } }, now)
		end,
		size = function(now)
			return track({ { 0, 1 }, { cast, size * 0.72 }, { cast + fly, size, "out" }, { cast + fly + 0.26, size }, { cast + fly + 0.6, 1 } }, now)
		end })
	Audio.play("Borracha", 0.7, 0.9, where)
	task.spawn(function() -- o vento do giro: meias-luas de ar do lado do corpo
		for i = 1, 4 do
			task.wait(cast / 5)
			if living() then
				kit.slash(face * CF(2.4, 1, 0) * ANG(rad(-i * 100), 0, 0) * ANG(0, 0, rad(90)), WHITE, 3 + i * 1.3, 0.7, 0.22)
			end
		end
	end)
	task.delay(cast, function()
		if not living() then
			return
		end
		Audio.play("Impact", 0.7, 0.8, where)
		kit.dust(K.floor(s.pos), 4, kit.soil(s.pos).color)
		puff(at(1.4, 0.8, -1), 3.4, 1.1, 7, 0.4)
		streaks(face * CF(0.4, 0.8, 0), a.Range, 7, 2.6)
		for i = 1, 3 do -- o punho atravessa três anéis de nuvem
			task.delay(fly * i / 4, hoop, face * CF(0.4, 0.8, -a.Range * i / 4), 3.4 + i * 0.7, 1.05, 0.45)
		end
		task.wait(fly)
		local tip = at(0.4, 0.9, -a.Range - size * 0.7)
		VfxMalha.burst("Coroa", CFrame.lookAt(tip, tip + s.dir) * ANG(rad(-90), 0, 0), { Color = WHITE, Life = 0.36, From = V(1, 1, 1), To = V(8, 6, 8), Turn = 0.5 })
		puff(tip, 7, 1.7, 10, 0.55)
		K.hit(s, 0.8, tip)
	end)
	-- o pé: a nuvem se junta no alto, a perna sobe para dentro dela e desce gigante
	local r = a.Queda.Size * big
	local sky = ground + V(0, 34, 0)
	local lift = stomp - 0.62
	task.delay(lift - 0.1, function()
		if not living() then
			return
		end
		Audio.play("Borracha", 0.7, 0.7, where)
		K.swarm({ n = 1, mesh = "Nuvem", matte = true, life = 1.25, color = WHITE, size = V(13, 11, 11), at = function(_, t) return CF(sky - V(0, 3 + t * 2, 0)) * ANG(0, math.atan2(-s.dir.X, -s.dir.Z), 0) end,
			scale = function(t) return K.rise(math.min(1, t * 4)) * (1 - smooth((t - 0.7) / 0.3)) end })
		Borracha.arm(model, { limb = "Right Leg", life = stomp + 0.56 - lift, alive = living, lag = 14, slim = 0.5, sole = V(0, -1, 0) + s.dir * 0.2,
			at = function(now, from)
				return track({ { 0, from }, { 0.3, sky, "out" }, { 0.5, sky + V(0, 1, 0) }, { 0.62, ground + V(0, 0.9, 0), "in" }, { 0.92, ground + V(0, 0.9, 0) }, { 1.16, from, "in" } }, now)
			end,
			size = function(now)
				return track({ { 0, 1 }, { 0.3, 3 }, { 0.5, size * 1.7 }, { 0.62, size * 1.9 }, { 0.92, size * 1.8 }, { 1.16, 1 } }, now)
			end })
	end)
	task.delay(stomp, function()
		if not living() then
			return
		end
		Audio.play("Slam", 0.95, 0.8, if s.mine then nil else ground)
		ImpactoSolo.play({ Position = ground, Radius = r * 0.66, Intensity = 1.6, Duration = 2.6 })
		kit.scorch(ground, r * 0.7, 3.4)
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, r, 0.5, 1.2)
		kit.rocks(ground, r * 0.5, 8, 2)
		puff(ground + V(0, 1, 0), r * 1.1, 2.4, 15, 0.8, true)
		VfxMalha.burst("Onda", CF(ground + V(0, 1, 0)), { Color = PEARL, Life = 0.5, From = V(2, 1, 2), To = V(r, r * 0.3, r), Turn = 1.2 })
		K.hit(s, 1.6, ground)
	end)
end

--------------------------------------------------------------------------------
-- X: TEMPESTADE DE PUNHOS
--------------------------------------------------------------------------------
local function tempestade(s: K.Scene)
	local a: any = s.ability
	local model = s.model
	if type(s.more) == "string" or not model then
		return
	end
	local living = alive(model)
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local face = K.aim(s.pos, s.dir) -- s.pos já é o meio da área
	local span = (a.Hits - 1) * a.Interval
	local r = a.Size
	local where = if s.mine then nil else s.pos
	local body = s.pos - s.dir * a.Range
	local home = K.aim(body, s.dir)
	local wall = home * CF(0, 1.4, -4.2)
	-- a nuvem redonda de onde os punhos saem, girando
	local n = K.many(13)
	local life = cast + span + 0.35
	K.swarm({ n = n, mesh = function(i) return "Gomo" .. i % 3 + 1 end, matte = true, life = life, color = function(i) return if i % 3 == 0 then SHADE else WHITE end, size = V(1.7, 1.7, 1.5),
		scale = function(t) return K.rise(math.min(1, t * life / cast)) * (1 - smooth((t - 0.86) / 0.14)) end,
		at = function(i, t)
			local q = i / n * TAU + t * life * 3.4
			local w = 4.6 + 0.4 * sin(t * 40 + i)
			return wall * CF(cos(q) * w, sin(q) * w * 0.86, 0.6) * ANG(0, 0, q) * ANG(rad(90), 0, 0)
		end })
	Audio.play("Borracha", 0.7, 1, where)
	task.delay(cast, function()
		for i = 1, a.Hits do
			if not living() then
				return
			end
			local last = i == a.Hits
			Audio.play(if last then "Slam" else "Mola", if last then 0.9 else 0.5, 0.9 + i * 0.05, where)
			-- os braços dele: um de cada vez; no fim, os dois juntos
			for _, x in ipairs(if last then { -1, 1 } elseif i % 2 == 0 then { -1 } else { 1 }) do
				local goal = (home * CF(if last then x * 1.6 else x * rand(0.2, 3), if last then 1 else rand(-0.6, 3.4), -(a.Range + r + 1))).Position
				task.spawn(Borracha.stretch, model, { limb = if x > 0 then "Right Arm" else "Left Arm", goal = function() return goal end, out = 0.06, hold = if last then 0.22 else 0.03, back = if last then 0.2 else 0.07, size = if last then 3.2 else 1.9, bend = if last then 0.6 else rand(0.6, 2.2) })
			end
			-- e os punhos que a nuvem solta, brancos, de tamanhos diferentes
			local spread = K.many(if last then 9 else 5)
			local lanes = {}
			for k = 1, spread do
				local q = rand(0, TAU)
				lanes[k] = { x = cos(q) * rand(1, 4.4), y = sin(q) * rand(0.6, 3.2), far = rand(0.75, 1.1) * (a.Range + r), big = rand(0.8, 1.5) }
			end
			K.swarm({ n = spread, mesh = "Punho", matte = true, life = 0.2, trail = 0.8, glow = WHITE, color = function(k) return if k % 2 == 0 then WHITE else PEARL end, size = function(k) return lanes[k].big end,
				scale = function(t) return math.min(1, t * 6) * (1 - smooth((t - 0.75) / 0.25)) end,
				at = function(k, t)
					local l = lanes[k]
					return wall * CF(l.x * (1 + t * 0.4), l.y * (1 + t * 0.3), -l.far * K.out(t))
				end })
			local p = face * CF(rand(-0.4, 0.4) * r, rand(0, 3), rand(-0.3, 0.3) * r)
			if last then
				kit.flash(p.Position, WHITE, 1.4)
			end
			if last then
				local tip = (home * CF(0, 1, -(a.Range + r))).Position
				hoop(K.aim(tip, s.dir), r * 0.75, 1.9, 0.6)
				puff(tip, r * 0.8, 1.9, 12, 0.6)
				streaks(home * CF(0, 1, -3), r * 2.4, 9, 3.4)
				kit.groundRing(K.floor(s.pos) + V(0, 0.2, 0), WHITE, r, 0.45, 1)
				K.hit(s, 1.2, tip)
			else
				hoop(p, 2.4, 0.7, 0.26)
				if s.mine then
					s.mine.shake(0.3, 0.1)
				end
			end
			task.wait(a.Interval)
		end
	end)
end

--------------------------------------------------------------------------------
-- C: ESTILINGUE
--------------------------------------------------------------------------------
local estilingue: K.Draw = K.dash({
	leave = function(s, ground)
		local a = s.ability
		local time = if type(s.time) == "number" then s.time else a.Range / a.Speed
		for _, x in ipairs({ -1, 1 }) do -- as mãos já estão agarradas lá na frente enquanto o corpo voa
			local goal = s.pos + s.dir * (a.Range + 5) + K.side(s.dir) * x * 2.2 + V(0, 0.4, 0)
			task.spawn(Borracha.stretch, s.model, { limb = if x > 0 then "Right Arm" else "Left Arm", goal = function() return goal end, out = 0.05, hold = math.max(0.05, time - 0.05), back = 0.16, size = 2.4, bend = 0.5 })
			kit.dust(K.floor(goal), 2, kit.soil(goal).color)
		end
		Audio.play("Borracha", 0.8, 1.2, if s.mine then nil else s.pos)
		puff(s.pos, 5, 1.5, 9, 0.45)
		streaks(K.aim(s.pos, s.dir), a.Range, 7, 2.4)
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, 7, 0.35, 0.7)
	end,
	ride = function(_, along, time) -- a nuvem enrola em volta do corpo e fica para trás em gomos
		local n = K.many(9)
		K.swarm({ n = n, mesh = function(i) return "Gomo" .. i % 3 + 1 end, matte = true, life = time + 0.12, color = function(i) return if i % 3 == 0 then SHADE else WHITE end, size = 1.25,
			scale = function(t) return math.min(1, t * 8) * (1 - smooth((t - 0.86) / 0.14)) end,
			at = function(i, t)
				local q = i / n * TAU * 2 + t * 16
				local back = (i / n) * 5
				return along(math.min(1, t)) * CF(cos(q) * (1.9 + back * 0.2), sin(q) * (1.9 + back * 0.2), back - 1) * ANG(0, 0, q)
			end })
	end,
	step = function(s, ground, i)
		if i % 2 == 0 then
			hoop(K.aim(ground + V(0, 2.8, 0), s.dir), 3, 0.85, 0.4)
		else
			kit.dust(ground, 1.6, kit.soil(ground).color)
		end
	end,
	arrive = function(s, goal, ground)
		local r = s.ability.Size
		Audio.play("Slam", 0.8, 1.1, if s.mine then nil else goal)
		hoop(K.aim(goal + s.dir * 2, s.dir), r * 0.7, 1.7, 0.55)
		puff(goal + s.dir * 2, r * 0.9, 1.7, 11, 0.55)
		streaks(K.aim(goal, s.dir), r * 1.6, 7, 3)
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, r, 0.4, 0.9)
		K.loose(goal, { mesh = "Estrela", n = 8, size = 0.55, spread = 8, up = 6, life = 0.9, color = function(i) return if i % 2 == 0 then GOLD else WHITE end, drop = 9, matte = false })
	end,
	ghosts = WHITE,
})

--------------------------------------------------------------------------------
-- V: TROVÃO GIGANTE
--------------------------------------------------------------------------------
local tint: ColorCorrectionEffect?
local tints = 0
local function storm(center: Vector3, time: number, living: () -> boolean) -- o céu escurece um pouco para o raio e as nuvens brancas aparecerem
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - center).Magnitude > 170 then
		return
	end
	tints += 1
	local mine = tints
	local g = tint
	if not g or not g.Parent then
		g = Instance.new("ColorCorrectionEffect")
		g.Name = "NikaLuz"
		g.Parent = Lighting
		tint = g
	end
	kit.tween(g :: Instance, 0.4, { TintColor = rgb(214, 214, 244), Contrast = 0.16, Saturation = 0.1, Brightness = -0.05 })
	local t0 = os.clock()
	while os.clock() - t0 < time and living() and mine == tints do
		task.wait(0.1)
	end
	if mine == tints and tint then
		kit.tween(tint, 0.6, { TintColor = WHITE, Contrast = 0, Saturation = 0, Brightness = 0 })
		task.wait(0.7)
		if mine == tints and tint then
			tint:Destroy()
			tint = nil
		end
	end
end

local function trovao(s: K.Scene)
	local a: any = s.ability
	local model = s.model
	if not model then
		return
	end
	local living = alive(model)
	local hit = if type(s.time) == "number" then s.time else a.CastTime -- o instante da batida
	local after = a.Cena.After
	local start = s.pos - s.dir * a.Range -- s.pos é o alvo no chão
	local face = K.aim(start, s.dir)
	local ground, feet = K.floor(s.pos), K.floor(start)
	local r = math.min(a.Size * (if type(s.more) == "number" then s.more / a.Size else 1), 46)
	local up = VfxNika.Jump
	local where = if s.mine then nil else s.pos
	local function at(x: number, y: number, z: number): Vector3
		return face:PointToWorldSpace(V(x, y, z))
	end
	local function on(time: number, fn: () -> ())
		task.delay(time, function()
			if living() then
				fn()
			end
		end)
	end
	-- momentos, em partes do tempo até a batida: salto, pisa na nuvem, braço no céu, agarra, puxa o raio, desce
	local leap, stand, reach, grab, wield, drop = 0.09 * hit, 0.21 * hit, 0.3 * hit, 0.47 * hit, 0.62 * hit, 0.87 * hit
	local ceil = up + 27
	if s.mine then
		CameraCine.play({
			{ At = 0, Eye = at(4.6, -1.8, -8), Look = at(0, -0.4, 0), Fov = 56, Roll = -6, Cut = true }, -- encolhe na nuvem rente ao chão
			{ At = leap, Eye = at(5.2, -1.9, -9), Look = at(0, 0.6, 0), Fov = 60, Roll = -4 },
			{ At = stand - 0.1, Eye = at(7, 3, -15), Look = at(0, up - 3, 0), Fov = 74, Roll = 4 },
			{ At = stand - 0.08, Eye = at(-6.6, up + 1, -9.4), Look = at(0, up + 0.4, 0), Fov = 54, Roll = -4, Cut = true }, -- em pé na nuvem, rindo
			{ At = reach + 0.12, Eye = at(-4.2, up + 0.6, -7.6), Look = at(0, up + 0.9, 0), Fov = 48, Roll = -1 },
			{ At = reach + 0.14, Eye = at(-13, up - 7, -21), Look = at(1, up + 13, 0), Fov = 72, Roll = 5, Cut = true }, -- de baixo: o braço entra no céu
			{ At = grab, Eye = at(-11, up - 5, -18), Look = at(1, up + 17, 0), Fov = 66, Roll = 2 },
			{ At = grab + 0.02, Eye = at(-5, ceil - 4, -17), Look = at(4, ceil - 6, 2), Fov = 60, Roll = -7, Cut = true }, -- o punho sai da nuvem com o raio
			{ At = wield, Eye = at(-8, ceil - 9, -24), Look = at(6, ceil - 5, 3), Fov = 66, Roll = -3 },
			{ At = wield + 0.02, Eye = at(3.6, up - 0.6, -8.4), Look = at(0, up + 1.2, 0), Fov = 50, Roll = 6, Cut = true }, -- a risada
			{ At = drop - 0.2, Eye = at(2.4, up - 0.2, -7), Look = at(0.4, up + 1.6, 0), Fov = 44, Roll = 3 },
			{ At = drop - 0.18, Eye = at(-9, 0, -a.Range - 24), Look = at(5, up + 10, 0), Fov = 76, Roll = -6, Cut = true }, -- do chão: ele desce
			{ At = hit - 0.02, Eye = at(-11, 0, -a.Range - 28), Look = ground + V(0, 9, 0), Fov = 84, Roll = -2 },
			{ At = hit, Eye = at(-42, 10, -6), Look = at(0, 10, -17), Fov = 66, Roll = -5, Cut = true }, -- de lado: o braço inteiro e a onda de nuvem
			{ At = hit + after - 0.35, Eye = at(-47, 13, -2), Look = at(0, 10, -15), Fov = 68, Roll = -2 },
			{ At = hit + after, Eye = at(-30, 9, 14), Look = at(0, 4, -8), Fov = 70 },
		}, hit + after)
	end
	local size = 12.5
	local low = ground + V(0, size * 0.55, 0)
	local fist = at(1, ceil, 0)
	-- o braço
	on(reach, function()
		Audio.play("Borracha", 0.9, 0.8, where)
		local d = reach
		Borracha.arm(model, { limb = "Right Arm", life = hit + after * 0.74 - d, alive = living, lag = 9, slim = 0.5,
			at = function(now, from)
				fist = track({ { 0, from }, { (grab - d) * 0.6, at(1, ceil, 0), "out" }, { grab - d - 0.05, at(1, ceil + 1, 0) }, { grab - d + 0.28, at(4, ceil - 7, 3), "out" }, { wield - d, at(11, ceil - 4, 9) }, { drop - d - 0.1, at(15, ceil + 4, 9) },
					{ drop - d, at(13, ceil + 5, 5) }, { hit - d, low, "in" }, { hit + after * 0.5 - d, low }, { hit + after * 0.74 - d, from, "in" } }, now)
				return fist
			end,
			size = function(now)
				return track({ { 0, 1 }, { grab - d - 0.05, 3 }, { grab - d + 0.28, 6 }, { drop - d - 0.1, size }, { hit + after * 0.5 - d, size }, { hit + after * 0.74 - d, 1 } }, now)
			end })
	end)
	-- começo: nuvem no chão e o salto
	puff(feet + V(0, 0.6, 0), 5, 1.4, 9, 0.5, true)
	task.spawn(storm, start, hit + after - 0.4, living)
	on(leap, function()
		Audio.play("Mola", 0.9, 0.8, where)
		kit.dust(feet, 6, kit.soil(feet).color)
		kit.groundRing(feet + V(0, 0.2, 0), WHITE, 9, 0.4, 0.8)
		Formas.thrust(feet, V(0, 1, 0), up, 2.4, WHITE, 0.4)
		if s.mine then
			s.mine.shake(0.9, 0.3)
		end
	end)
	-- a nuvem em que ele pisa: aparece com um tranco, cede e volta com o peso dele; some no fim da batida
	on(stand - 0.12, function()
		Audio.play("Borracha", 0.6, 1.3, where)
		local time = hit - stand + 0.4
		K.swarm({ n = 1, mesh = "Nuvem", matte = true, life = time, color = WHITE, size = 1, at = function() return CF(at(0, up - 4.6, 0)) end, frame = function(_, t)
			local now = t * time
			local dip = math.exp(-now * 3) * sin(now * 16) * 0.9
			local k = K.rise(math.min(1, now * 6)) * (1 - smooth((t - 0.9) / 0.1))
			return face * CF(0, up - 4.7 - dip, 0), V(6.4 * (1 + dip * 0.15), 5 * (1 - dip * 0.2), 6) * math.max(0.02, k)
		end })
		puff(at(0, up - 3, 0), 7, 1.1, 8, 0.6, true)
	end)
	-- o teto de nuvens, que pisca por dentro
	on(stand, function()
		local time = hit + after * 0.55 - stand
		local n = K.many(13)
		K.swarm({ n = n, mesh = "Nuvem", matte = true, life = time, fade = 1 - 0.4 / time, color = function(i) return ({ WHITE, PEARL, SHADE })[i % 3 + 1] end,
			size = function(i) return V(1, 0.75, 1) * (if i == 1 then 17 else 11 + i * 5 % 7) end, scale = function(t) return smooth(t * time / 0.4) end,
			at = function(i, t)
				if i == 1 then
					return face * CF(1, ceil - 1, 0)
				end
				local q = i / (n - 1) * TAU + t * 0.5
				local far = 17 + (i * 5 % 4) * 7
				return face * CF(1 + cos(q) * far, ceil + (i * 7 % 5) * 2, sin(q) * far) * ANG(0, i * 0.35 - 0.8, 0)
			end })
		zaps(function() return at(rand(-16, 18), ceil - 1, rand(-14, 14)) end, 7, grab - stand, 0.16, living)
	end)
	-- agarra: clarão, e o raio sai na mão
	on(grab, function()
		Audio.play("Raio", 0.9, 0.9, where)
		kit.flash(fist, HOT, 9)
		puff(at(1, ceil - 2, 0), 13, 2.6, 12, 0.7)
		if s.mine then
			s.mine.flash(HOT, 0.12)
			s.mine.shake(0.9, 0.35)
		end
		local d = grab
		toy(hit + 0.16 - d, function(now)
			local dir = track({ { 0, V(0.2, -1, -0.1) }, { wield - d, (s.dir * 0.4 + V(0, -1, 0)) }, { drop - d, (s.dir * 0.7 + V(0, -0.8, 0)) }, { hit - d, V(0, -1, 0) + s.dir * 0.15 } }, now)
			return K.aim(fist + dir.Unit * size * 0.4, dir)
		end, function(now)
			return track({ { 0, 5 }, { 0.25, 26, "out" }, { drop - d, 32 }, { hit - d, 34 }, { hit - d + 0.16, 4 } }, now)
		end)
		zaps(function() return fist end, 11, drop - grab, 0.08, living)
	end)
	on(wield + 0.05, function()
		Audio.play("Roar", 0.35, 1.5, where)
	end)
	on(drop, function()
		Audio.play("Dash", 0.9, 0.45, where)
		if s.mine then
			s.mine.impact(1, fist, HOT)
		end
		for i = 1, 4 do -- o ar abre em anéis de nuvem por onde o punho desce
			task.delay(i * (hit - drop) / 5, function()
				if living() then
					hoop(K.aim(fist, low - fist), 11, 2.8, 0.5)
				end
			end)
		end
	end)
	on(hit, function() -- a batida
		Audio.play("Blast", 1, 0.8, where)
		Audio.play("Raio", 1, 0.7, where)
		Audio.play("Slam", 0.9, 0.7, where)
		ImpactoSolo.play({ Position = ground, Radius = r * 0.62, Intensity = 2, Duration = 3.4, Glow = GOLD })
		kit.scorch(ground, r * 0.75, 6)
		kit.cracks(ground, r * 0.9, GOLD, 12, 3)
		VfxMalha.burst("Coroa", CF(ground), { Color = WHITE, Life = 0.75, From = V(4, 2, 4), To = V(r * 0.72, r * 0.62, r * 0.72), Turn = 0.4, Shade = true })
		VfxMalha.burst("Onda", CF(ground + V(0, 1.2, 0)), { Color = GOLD, Life = 0.8, From = V(3, 2, 3), To = V(r * 1.1, r * 0.4, r * 1.1), Turn = -1.3 })
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, r, 0.6, 1.6)
		kit.rocks(ground, r * 0.5, 10, 2.4)
		puff(ground + V(0, 2, 0), r * 1.1, 4.2, 20, 1.3, true) -- a onda de nuvem rola para fora
		puff(ground + V(0, 6, 0), r * 0.6, 3.2, 10, 0.9)
		K.hit(s, 2, ground)
		for i = 1, K.many(9) do -- raios saltam do chão em volta
			task.delay(i * 0.05, function()
				if living() then
					local q = ground + K.polar(i * 2.4, r * rand(0.4, 0.95), 0)
					kit.bolt(q + V(rand(-5, 5), rand(16, 30), rand(-5, 5)), q, if i % 3 == 0 then VIOLET else GOLD, 1.1, 0.2, 2)
				end
			end)
		end
		for k = 1, 3 do
			task.delay(k * 0.18, function()
				if living() then
					kit.groundRing(ground + V(0, 0.2, 0), if k % 2 == 0 then GOLD else WHITE, r * (0.45 + k * 0.17), 0.4, 0.9)
					if s.mine then
						s.mine.shake(1 - k * 0.2, 0.2)
					end
				end
			end)
		end
	end)
	on(hit + after, function() -- cai de pé
		Audio.play("Borracha", 0.6, 1.1, where)
		puff(feet + V(0, 0.6, 0), 4, 1, 7, 0.45, true)
	end)
end

--------------------------------------------------------------------------------
-- F: CORPO DE NUVEM
--------------------------------------------------------------------------------
local corpo: K.Draw = K.guard({
	ring = {
		{ mesh = "Gomo1", n = 9, size = V(1.25, 1.25, 1.3), matte = true, color = function(i) return if i % 3 == 0 then SHADE else WHITE end, at = function(i, n, t, clock)
			local q = i / n * TAU + clock * 1.7
			return CF(cos(q) * 4.3, sin(clock * 2.4 + i * 1.4) * 0.9 - 0.6, sin(q) * 4.3) * ANG(0, -q, 0)
		end },
		{ mesh = "Gomo2", n = 6, size = V(0.95, 0.95, 1.05), matte = true, color = function(i) return if i % 2 == 0 then PEARL else WHITE end, at = function(i, n, t, clock)
			local q = i / n * TAU - clock * 2.3
			return CF(cos(q) * 3.3, 2 + sin(clock * 2 + i) * 0.6, sin(q) * 3.3) * ANG(0, -q, 0)
		end },
		{ mesh = "Raio", n = 3, size = V(0.75, 0.75, 1.1), color = function() return GOLD end, at = function(i, n, t, clock)
			local q = i / n * TAU + clock * 1.1
			return CF(cos(q) * 5, 1.6 + sin(clock * 3 + i * 2) * 0.5, sin(q) * 5) * ANG(0, -q, sin(clock * 9 + i) * 0.2) * ANG(rad(-90), 0, 0)
		end },
	},
	start = function(s, ground)
		Audio.play("Borracha", 0.7, 1.1, if s.mine then nil else s.pos)
		puff(s.pos, 5, 1.2, 9, 0.5)
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, 7, 0.4, 0.7)
	end,
	broken = function(s, ground, radius) -- os dois braços esticam e giram uma volta e meia, varrendo em volta
		Audio.play("Borracha", 0.9, 0.7, if s.mine then nil else s.pos)
		local model = s.model
		if model then
			local face = K.aim(s.pos, s.dir)
			for _, x in ipairs({ 0, 1 }) do
				task.spawn(Borracha.arm, model, { limb = if x == 1 then "Right Arm" else "Left Arm", life = 0.62, alive = alive(model), lag = 16, slim = 0.6,
					at = function(now, from)
						local k = math.clamp(now / 0.45, 0, 1)
						local q = k * TAU * 1.5 + x * math.pi
						local out = face * CF(cos(q) * radius * 0.8 * math.min(1, k * 4), 0.4, sin(q) * radius * 0.8 * math.min(1, k * 4))
						return out.Position:Lerp(from, smooth((now - 0.45) / 0.17))
					end, size = function(now) return track({ { 0, 1 }, { 0.12, 3 }, { 0.45, 3 }, { 0.62, 1 } }, now) end })
			end
		end
		puff(ground + V(0, 2, 0), radius, 2.2, 15, 0.7, true)
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, radius, 0.5, 1.2)
		kit.dust(ground, radius * 0.6, kit.soil(ground).color)
	end,
})

VfxNika.Draw = { MolaRubraAltaZ = catavento, MolaRubraAltaX = tempestade, MolaRubraAltaC = estilingue, MolaRubraAltaV = trovao, MolaRubraAltaF = corpo } :: { [string]: K.Draw }

--------------------------------------------------------------------------------
-- CLIQUE
--------------------------------------------------------------------------------
function VfxNika.awake(model: Model?): boolean
	local who = if model then Players:GetPlayerFromCharacter(model) else nil
	return who ~= nil and who:GetAttribute("Awakened") == true
end
-- 1 e 2: um braço de cada vez · 3: as duas mãos batem palma na cara do alvo · 4: chute que estica · 5: pé gigante de frente
function VfxNika.blow(model: Model, here: Vector3, dir: Vector3, step: number)
	local home = K.aim(here + V(0, 0.8, 0), dir)
	local far = home * CF(0, 0, -7.5)
	local function go(limb: string, goal: Vector3, size: number, bend: number)
		task.spawn(Borracha.stretch, model, { limb = limb, goal = function() return goal end, out = 0.08, hold = 0.08, back = 0.15, size = size, bend = bend })
	end
	if step == 3 then
		go("Right Arm", (far * CF(0.9, 0, 0)).Position, 2.1, 3.4)
		go("Left Arm", (far * CF(-0.9, 0, 0)).Position, 2.1, 3.4)
	elseif step == 5 then
		go("Right Leg", (far * CF(0, 0.6, 0)).Position, 3.4, 0.4)
	elseif step == 4 then
		go("Left Leg", (far * CF(0, 1, 0)).Position, 1.9, 2)
	else
		go(if step == 1 then "Right Arm" else "Left Arm", far.Position, 2, 1)
	end
	task.delay(0.08, function()
		hoop(far, if step >= 5 then 4.2 elseif step >= 3 then 2.8 else 2, if step >= 5 then 1.3 else 0.75, 0.34)
		puff(far.Position, if step >= 5 then 5 else 2.6, if step >= 5 then 1.3 else 0.8, if step >= 5 then 9 else 5, 0.38)
	end)
end
function VfxNika.flurry(model: Model, here: Vector3, dir: Vector3, n: number)
	local home = K.aim(here + V(0, rand(0.2, 1.6), 0), dir)
	local far = home * CF(rand(-1.8, 1.8), rand(-0.6, 1.6), -rand(6.5, 9))
	task.spawn(Borracha.stretch, model, { limb = if n % 2 == 0 then "Right Arm" else "Left Arm", goal = function() return far.Position end, out = 0.05, hold = 0.03, back = 0.09, size = 1.9, bend = rand(0.6, 2.4) })
	hoop(far, 1.6, 0.6, 0.24)
end
function VfxNika.final(center: Vector3, ground: Vector3, dir: Vector3, radius: number)
	puff(ground + V(0, 1.4, 0), radius, 1.8, 13, 0.65, true)
	hoop(K.aim(center, dir), radius * 0.6, 1.4, 0.45)
	kit.groundRing(ground + V(0, 0.2, 0), WHITE, radius, 0.45, 1)
	kit.dust(ground, radius * 0.6, kit.soil(ground).color)
end

--------------------------------------------------------------------------------
-- POSES (1 = o golpe sai; acima disso, segundos depois)
--------------------------------------------------------------------------------
local P, D = PosePoderes.P, PosePoderes.D
local function barrage(info: any): any -- um braço de cada vez e os dois no fim
	local hits, gap = info.Hits or 8, info.Interval or 0.1
	local keys: { any } = { { 0.55, P(24, 20, V(8, 40, 0), V(-4, -34, 0), V(-54, 0, 40), 96, V(70, 0, -10), 40) } }
	for i = 1, hits - 1 do
		local x = if i % 2 == 0 then -1 else 1
		table.insert(keys, { 1 + (i - 1) * gap, P(30, 24, V(-14, 34 * x, 0), V(6, -28 * x, 0), if x > 0 then V(92, 0, 0) else V(-30, 0, 44), if x > 0 then 0 else 104, if x > 0 then V(-30, 0, -44) else V(92, 0, 0), if x > 0 then 104 else 0), true })
	end
	local last = 1 + (hits - 1) * gap
	table.insert(keys, { last, D(40, 30, V(-26, 0, 0), V(14, 0, 0), V(94, 6, 4), 0, 0, { ahead = 0.8 }), true })
	table.insert(keys, { last + 0.24, D(38, 28, V(-22, 0, 0), V(12, 0, 0), V(92, 6, 6), 2, 0, { ahead = 0.8 }) })
	return { Keys = keys, Legs = true, Back = 0.26 }
end
local BALL = D(124, 0, V(-66, 0, 0), V(-30, 0, 0), V(96, -20, 10), 104)
VfxNika.Poses = {
	MolaRubraAltaZ = { Shake = 0.5, Legs = true, Back = 0.3, Keys = {
		{ 0.3, P(24, 24, V(6, -30, 0), V(-2, 26, 0), V(-60, 0, 30), 4, V(60, 0, -14), 40) }, { 0.8, P(28, 30, V(10, -48, 0), V(-4, 42, 0), V(-130, 0, 34), 2, V(84, 0, -8), 20) },
		{ 1, P(32, 34, V(-22, 42, 0), V(8, -36, 0), V(94, 0, 0), 0, V(-58, 0, -26), 50), true }, { 1.3, P(30, 32, V(-18, 38, 0), V(6, -32, 0), V(92, 0, 0), 2, V(-52, 0, -24), 46) },
		{ 1.42, P(20, 0, V(20, 0, 0), V(-8, 0, 0), V(30, 0, 70), 14, V(30, 0, -70), 14, { rh = V(60, 0, 8), rk = 70 }) }, { 1.66, P(10, 0, V(34, 0, 0), V(-20, 0, 0), V(20, 0, 86), 8, V(20, 0, -86), 8, { rh = V(150, 0, 6), rk = 4 }), true },
		{ 1.9, P(14, 0, V(30, 0, 0), V(-14, 0, 0), V(30, 0, 92), 8, V(30, 0, -92), 8, { rh = V(152, 0, 6), rk = 2 }) }, { 2, P(34, 10, V(-30, 0, 0), V(16, 0, 0), V(-30, 0, 60), 14, V(-30, 0, -60), 14, { rh = V(74, 0, 4), rk = 0 }), true },
		{ 2.3, P(32, 10, V(-26, 0, 0), V(14, 0, 0), V(-26, 0, 56), 16, V(-26, 0, -56), 16, { rh = V(72, 0, 4), rk = 2 }) }, { 2.56, D(30, 14, V(-10, 0, 0), V(4, 0, 0), V(20, 0, 34), 26) },
	} },
	MolaRubraAltaX = barrage,
	MolaRubraAltaC = { Legs = true, Back = 0.3, Keys = {
		{ 0.6, D(40, 20, V(16, 0, 0), V(-6, 0, 0), V(-50, 0, 30), 60) }, { 1, D(20, 30, V(-40, 0, 0), V(30, 0, 0), V(150, 0, 14), 0, 0, { up = 0.6 }), true }, { 1.06, BALL }, { 1.2, BALL },
		{ 1.27, D(10, 40, V(30, 0, 0), V(-10, 0, 0), V(110, 0, 90), 4, 0, { up = 1.2, ahead = 0.8 }), true }, { 1.42, D(16, 34, V(24, 0, 0), V(-8, 0, 0), V(100, 0, 84), 8, 0, { up = 0.6, ahead = 0.6 }) }, { 1.62, D(44, 12, V(-14, 0, 0), V(6, 0, 0), V(24, 0, 44), 24) },
	} },
	MolaRubraAltaV = { Shake = 0.4, Legs = true, Back = 0.3, Keys = {
		{ 0.06, D(78, 14, V(-42, 0, 0), V(18, 0, 0), V(-56, 0, 28), 20, 0, { up = -0.5 }) }, { 0.09, D(2, 4, V(14, 0, 0), V(24, 0, 0), V(172, 0, 8), 4, 0, { up = 3 }), true },
		{ 0.17, D(100, 0, V(-50, 0, 0), V(-20, 0, 0), V(84, 0, 10), 90, 0, { up = 25 }) }, { 0.21, D(46, 16, V(-16, 0, 0), V(10, 0, 0), V(40, 0, 60), 20, 0, { up = 21.4 }), true },
		{ 0.25, P(12, 14, V(24, 0, 0), V(26, 0, 0), V(34, -40, 24), 118, V(34, 40, -24), 118, { up = 22.3 }) }, { 0.28, P(16, 14, V(14, 0, 0), V(16, 0, 0), V(34, -40, 24), 112, V(34, 40, -24), 112, { up = 22 }) }, -- ri segurando a barriga
		{ 0.34, P(8, 18, V(18, -10, 0), V(24, 8, 0), V(176, 0, 6), 0, V(-20, 0, -44), 30, { up = 22.2 }), true }, { 0.47, P(10, 18, V(20, -12, 0), V(26, 10, 0), V(178, 0, 6), 0, V(-24, 0, -50), 30, { up = 22.3 }) },
		{ 0.53, P(34, 30, V(-6, 30, 0), V(10, -20, 0), V(150, 0, 50), 6, V(60, 0, -50), 20, { up = 21.8 }), true }, { 0.62, P(26, 30, V(16, -40, 0), V(8, 34, 0), V(170, 0, 60), 2, V(80, 0, -30), 10, { up = 22 }) },
		{ 0.68, P(18, 28, V(28, -30, 0), V(20, 26, 0), V(172, 0, 58), 2, V(34, 40, -24), 116, { up = 22.3 }) }, { 0.74, P(22, 28, V(18, -30, 0), V(12, 26, 0), V(172, 0, 58), 2, V(34, 40, -24), 112, { up = 22 }) }, { 0.8, P(18, 28, V(28, -34, 0), V(20, 28, 0), V(174, 0, 56), 2, V(34, 40, -24), 116, { up = 22.3 }) },
		{ 0.87, P(44, 40, V(34, -54, 0), V(-4, 46, 0), V(-176, 0, 34), 2, V(104, 0, -10), 8, { up = 23.6 }) }, { 0.94, P(30, 34, V(-10, 6, 0), V(6, -4, 0), V(150, 0, 6), 2, V(10, 0, -40), 30, { up = 23 }) },
		{ 1, P(46, 26, V(-58, 34, 0), V(26, -20, 0), V(62, 0, 0), 0, V(-60, 0, -44), 26, { up = 21 }), true }, { 1.76, P(40, 24, V(-52, 30, 0), V(24, -18, 0), V(60, 0, 0), 0, V(-54, 0, -40), 28, { up = 20 }) },
		{ 2.1, D(110, 0, V(-56, 0, 0), V(-20, 0, 0), V(84, 0, 10), 90, 0, { up = 13 }) }, { 2.42, D(70, 16, V(-34, 0, 0), V(18, 0, 0), V(16, 0, 50), 22, 0, { up = -0.5 }) },
	} },
	MolaRubraAltaF = { Legs = true, Back = 0.3, Keys = {
		{ 0.5, D(60, 0, V(-40, 0, 0), V(-20, 0, 0), V(80, -30, 0), 110) }, { 1, D(14, 24, V(18, 0, 0), V(14, 0, 0), V(60, 0, 96), 6), true }, { 1.5, P(16, 18, V(14, 0, 0), V(16, 0, 0), V(34, -40, 24), 114, V(34, 40, -24), 114) },
	} },
} :: { [string]: any }

return VfxNika
