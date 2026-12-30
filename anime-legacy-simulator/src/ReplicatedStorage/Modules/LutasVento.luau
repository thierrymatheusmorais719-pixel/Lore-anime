--!strict
-- LutasVento (ModuleScript) — ReplicatedStorage > Modules > LutasVento
-- O desenho dos golpes do Vendaval (Naruto): a esfera de vento na mão, o disco cortante, os clones e a multidão deles, e os dois golpes a mais
-- do Modo Rikudou. Desenho próprio do jogo: esfera azul com fitas douradas, disco de três foices, fumaça clara e esferas negras com anel.
-- Só no CLIENTE: dano, alcance e tempos ficam na ficha (PowerConfig) e no servidor (Combat.Elementos).

local K = require(script.Parent:WaitForChild("LutaKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Clones = require(script.Parent:WaitForChild("Clones"))
local VfxBijudama = require(script.Parent:WaitForChild("VfxBijudama"))
local OrbeRachada = require(script.Parent:WaitForChild("OrbeRachada"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local rad, sin, cos = math.rad, math.sin, math.cos
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local BLUE, ICE, GOLD, INK, VIOLET = rgb(28, 128, 255), rgb(206, 244, 255), rgb(255, 196, 64), rgb(8, 6, 12), rgb(150, 70, 255)
type Look = { c: Color3, hot: Color3, line: Color3 }
local AIR: Look = { c = BLUE, hot = ICE, line = GOLD }

local LutasVento = {}

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
-- ESFERA DE VENTO: miolo claro, casca azul e fitas que correm em volta. Devolve a função que a move a cada quadro
local function sphere(life: number, look: Look, bands: number): (at: Vector3, size: number) -> ()
	local folder = kit.folder()
	local heart = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, look.hot, V(0.1, 0.1, 0.1), CF(0, -500, 0), life)
	local skin = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, look.c, V(0.1, 0.1, 0.1), CF(0, -500, 0), life)
	skin.Transparency = 0.45
	heart.Parent, skin.Parent = folder, folder
	if bands > 6 then -- as pequenas, nas mãos dos clones, não acendem o chão
		kit.light(heart, look.c, 14, life, true)
	end
	local list = {}
	for i = 1, K.many(bands) do
		list[i] = K.piece("Folha", CF(0, -500, 0), V(0.05, 0.05, 0.05), if i % 3 == 0 then look.line else look.hot, life, false)
	end
	return function(at, size)
		local now = os.clock()
		heart.Size, heart.CFrame = Vector3.one * size * (0.66 + 0.04 * sin(now * 30)), CF(at)
		skin.Size, skin.CFrame = Vector3.one * size, CF(at)
		for i, p in ipairs(list) do -- cada fita corre numa volta diferente, rente à casca
			p.move(CF(at) * ANG(i * 1.1, i * 2.4, 0) * ANG(0, now * (13 + i % 3 * 3), 0) * CF(0, 0, -size * 0.52) * ANG(0, rad(90), 0), V(size * 0.16, size * 0.5, size * 0.34))
		end
	end
end
-- DISCO: a esfera no meio e três foices curvas girando deitadas, finas na ponta; a faixa de luz da ponta fecha o círculo
local STEPS = 5 -- gomos de cada foice
local function disc(life: number, look: Look, dark: boolean?): (cf: CFrame, size: number) -> ()
	local core = if dark then nil else sphere(life, look, 8)
	local blades: { { p: K.Piece, arm: number, j: number } } = {}
	local tips: { Attachment } = {}
	for arm = 1, 3 do
		for j = 1, STEPS do
			local p = K.piece("Lamina", CF(0, -500, 0), V(0.05, 0.05, 0.05), if j <= 2 then look.c else look.hot, life, false)
			table.insert(blades, { p = p, arm = arm, j = j })
			if j == STEPS then
				local a, b = kit.at(p.part, V(0, 0, 0)), kit.at(p.part, V(0, 0, 1))
				local line = Instance.new("Trail")
				line.Attachment0, line.Attachment1, line.Lifetime = a, b, 0.09
				line.Color, line.LightEmission, line.LightInfluence, line.MinLength = ColorSequence.new(look.c), 0.8, 0, 0.1
				line.Transparency, line.WidthScale = NumberSequence.new(0.35, 1), NumberSequence.new(1, 0.3)
				line.Parent = p.part
				tips[arm] = b
			end
		end
	end
	local function bend(k: number): Vector3 -- a curva da foice, do centro (0) à ponta (1), num disco de tamanho 1
		local a, r = k * 1.35, 0.1 + 0.4 * k
		return V(sin(a) * r, 0, -cos(a) * r)
	end
	return function(cf, size)
		local now = os.clock()
		if core then
			core(cf.Position, size * 0.3)
		end
		for _, one in ipairs(blades) do
			local from, to = bend((one.j - 1) / STEPS) * size, bend(one.j / STEPS) * size
			local turn = cf * ANG(0, now * 22 + one.arm * TAU / 3, 0)
			local thick = size * (0.2 - 0.165 * ((one.j - 0.5) / STEPS)) / 0.3
			one.p.move(turn * CFrame.lookAt((from + to) / 2, to), V(thick, size * 0.16, (to - from).Magnitude * 0.72))
		end
		for _, tip in ipairs(tips) do
			tip.Position = V(0, 0, size * 0.1)
		end
	end
end
-- segue `at` durante `life`
local function ride(life: number, fn: (t: number) -> ())
	task.spawn(Formas.animate, life, fn)
end
-- a palma de quem usa, com a pose do golpe
local function palm(s: K.Scene, name: string): () -> Vector3
	local arm = s.model and s.model:FindFirstChild(name)
	local x = if name == "Right Arm" then 1.2 else -1.2
	return function()
		if arm and arm:IsA("BasePart") and arm.Parent then
			return (K.limb(arm) * CF(0, -1.3, 0)).Position
		end
		return s.pos + s.dir * 2 + K.side(s.dir) * x
	end
end
-- ESTOURO DE VENTO: a esfera incha, vira espiral e varre o chão
local function gust(at: Vector3, ground: Vector3, dir: Vector3, r: number, look: Look, big: boolean)
	local ball = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, look.hot, Vector3.one * r * 0.4, CF(at), 0.4)
	ball.Transparency = 0.3
	kit.tween(ball, 0.3, { Size = Vector3.one * r * 1.25, Transparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	Formas.starburst(at, math.clamp(r * 0.15, 1, 3), look.c, 0.24)
	Formas.windDome(at, r, if big then 14 else 8, math.clamp(r * 0.09, 0.4, 2), look.hot, 0.5)
	for i = 1, if big then 4 else 2 do
		Formas.swirl(K.aim(at + dir * (i - 1) * r * 0.25, dir) * ANG(rad(-90), 0, 0), r * (0.5 + i * 0.16), 5, r * 0.05, if i % 2 == 0 then look.line else look.c, 0.36 + i * 0.05)
	end
	kit.groundRing(ground + V(0, 0.3, 0), look.hot, r * 1.5, 0.45, if big then 2 else 1)
	kit.cracks(ground, r * 0.8, look.c, if big then 11 else 6, 1.6)
	kit.debris(ground, r * 0.35, if big then 12 else 5, 40, 1.1)
	kit.dust(ground, r, kit.soil(ground).color)
end
local function stand(p: Vector3): Vector3 -- a raiz de um corpo em pé neste ponto do chão
	return K.floor(p) + V(0, 3, 0)
end
local function face(from: Vector3, to: Vector3, back: Vector3): CFrame
	local d = (to - from) * K.FLAT
	return CFrame.lookAt(from, from + (if d.Magnitude > 0.1 then d.Unit else back))
end
local function ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- UM CLONE QUE ATACA: aparece em `from`, corre até perto de `goal`, bate em `at` segundos (soco, chute ou esfera) e some
local function striker(s: K.Scene, from: Vector3, goal: Vector3, at: number, kind: string, look: Look, i: number)
	local start, center = stand(from), stand(goal)
	local away = (start - center) * K.FLAT
	local stop = center + (if away.Magnitude > 0.1 then away.Unit else -s.dir) * 2.6
	local life = at + 0.34
	local air = kind == "chute" or kind == "mergulho"
	local ball = if kind == "esfera" or kind == "mergulho" then sphere(life, look, 5) else nil
	Clones.act(s.model, {
		life = life, quiet = i % 2 == 0,
		path = function(t)
			local now = t * life
			local k = math.clamp((now - 0.1) / math.max(0.05, at - 0.1), 0, 1)
			local p = start:Lerp(stop, k * k)
			local jump = if kind == "mergulho" then (1 - k) * 0 + sin(k * math.pi) * 9 elseif air then sin(k * math.pi) * 5 else math.abs(sin(now * 20)) * 0.25
			local body = face(p + V(0, jump, 0), center + V(0, 0, 0), s.dir)
			return body * ANG(rad(if k < 0.8 and not air then -26 else -10), 0, 0)
		end,
		pose = function(t)
			local now = t * life
			local k = ease((now - at + 0.12) / 0.12)
			if kind == "mergulho" then
				return Clones.Dive
			elseif now < at - 0.13 then
				return if ball then Clones.palm(0.5) else Clones.run(now * 20 + i)
			end
			return if ball then Clones.palm(1) elseif kind == "chute" then Clones.kick(k) else Clones.punch(k, i % 2 == 0)
		end,
		hand = ball and function(_t, right)
			ball(right.Position, 2.2)
		end or nil,
	})
end
local function tap(s: K.Scene, p: Vector3, r: number, i: number) -- o estalo de cada pancada
	Formas.starburst(p, r * 0.45, if i % 2 == 0 then s.c else GOLD, 0.16)
	Audio.play("Hit", 0.45, 0.95 + i % 4 * 0.08, if s.mine then nil else p)
end

--------------------------------------------------------------------------------
-- FORMA NORMAL
--------------------------------------------------------------------------------
local Draw: { [string]: K.Draw } = {}
LutasVento.Draw = Draw

-- RASENGAN: a esfera nasce na palma, entra no alvo e abre em espiral
Draw.VendavalBaseZ = K.burst({
	cast = function(s, _ground, _radius, time)
		local at, move = palm(s, "Right Arm"), sphere(time + 0.12, AIR, 9)
		Audio.play("Vento", 0.5, 1.3, if s.mine then nil else s.pos)
		ride(time + 0.1, function(t)
			move(at() + s.dir * 0.4, 0.5 + 2.5 * math.min(1, t * 1.6))
		end)
	end,
	hit = function(s, ground, radius)
		local spot = s.pos + s.dir * 1.5
		local move = sphere(0.3, AIR, 9)
		ride(0.28, function(t)
			move(spot + s.dir * 3 * t, 3 + radius * 0.5 * t)
		end)
		gust(spot, ground, s.dir, radius, AIR, false)
	end,
})

-- JUTSU CLONES DAS SOMBRAS: um clone por golpe, cada um vindo de um lado; o último chega pelo alto
Draw.VendavalBaseX = K.burst({
	cast = function(s, ground, radius, time)
		local a = s.ability
		Audio.play("Dash", 0.6, 0.9, if s.mine then nil else s.pos)
		for i = 1, Clones.room(a.Hits) do
			local last = i == a.Hits
			local turn = (i - (a.Hits + 1) / 2) * 1.15
			local out = K.aim(Vector3.zero, -s.dir) * ANG(0, turn, 0)
			striker(s, ground + out.LookVector * radius * 0.95, ground, time + (i - 1) * a.Interval, if last then "chute" elseif i % 2 == 0 then "chute" else "soco", AIR, i)
		end
	end,
	hit = function(s, ground, _radius, i)
		tap(s, ground + V(rand(-1, 1), 2.4 + i * 0.3, rand(-1, 1)), 1.6, i)
	end,
	finish = function(s, ground, radius)
		kit.groundRing(ground + V(0, 0.3, 0), s.hot, radius, 0.4, 1)
		kit.cracks(ground, radius * 0.6, s.c, 6, 1.4)
		kit.dust(ground, radius * 0.7, kit.soil(ground).color)
	end,
})

-- o disco: cresce acima da mão erguida, voa deitado e abre uma cúpula de cortes que dura todos os cortes do servidor
local function shuriken(look: Look, scale: number, dark: boolean): K.Draw
	local function shell(life: number): (at: Vector3, size: number) -> ()
		if not dark then
			return function() end
		end
		local orb: OrbeRachada.Orbe?, over = nil, false
		task.delay(life, function()
			over = true
			if orb then
				orb.destroy()
				orb = nil
			end
		end)
		task.spawn(function() -- na primeira vez a malha pode demorar: o golpe não espera por ela
			local made = OrbeRachada.new(kit.folder())
			if over then
				made.destroy()
			else
				orb = made
			end
		end)
		return function(at, size)
			if orb then
				orb.set(at, size, Vector3.zero)
			end
		end
	end
	return K.orb({
		hold = function(s, _spot, time)
			local hand = palm(s, "Right Arm")
			local move, core = disc(time + 0.1, look, dark), shell(time + 0.1)
			Audio.play("Vento", 0.7, if dark then 0.7 else 1.1, if s.mine then nil else s.pos)
			ride(time + 0.08, function(t)
				local size = scale * (0.12 + 0.88 * ease(t * 1.25))
				local at = hand():Lerp(s.pos + V(0, 3.4 + size * 0.16, 0), ease(t * 2))
				move(CF(at) * ANG(rad(6) * sin(t * 9), 0, rad(6) * cos(t * 9)), size)
				core(at, size * 0.36)
			end)
			local ground = K.floor(s.pos)
			for i = 1, 3 do
				task.delay(time * i / 4, kit.groundRing, ground + V(0, 0.3, 0), if i % 2 == 0 then look.hot else look.c, scale * (0.5 + i * 0.2), 0.35, 1)
			end
			kit.dust(ground, scale * 0.6, kit.soil(ground).color)
		end,
		fly = function(s, along, time)
			local move, core = disc(time + 0.05, look, dark), shell(time + 0.05)
			Audio.play("Vento", 0.8, 1.4, s.pos)
			local n = 0
			ride(time, function(t)
				local here = along(t)
				move(here * ANG(rad(9), 0, rad(8)), scale)
				core(here.Position, scale * 0.36)
				if t * 6 > n then -- o vento risca o chão por onde ele passa
					n += 1
					kit.dust(K.floor(here.Position), scale * 0.4, kit.soil(here.Position).color)
				end
			end)
		end,
		boom = function(s, goal, ground, radius)
			local a: any = s.ability
			local total = 0.15 + (a.Cortes or 0) * a.Interval
			local mid = ground + UP * radius * 0.35
			Audio.play("Blast", 0.9, if dark then 0.7 else 1.1, goal)
			gust(mid, ground, s.dir, radius, look, true)
			local ball = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, look.c, Vector3.one * radius * 0.6, CF(mid), total + 0.5) -- a cúpula onde o vento corta
			ball.Transparency = if dark then 0.8 else 0.72
			kit.tween(ball, 0.25, { Size = Vector3.one * radius * 1.9 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
			task.delay(total, kit.tween, ball, 0.4, { Size = Vector3.one * radius * 2.3, Transparency = 1 })
			local move, core = disc(total + 0.2, look, dark), shell(total + 0.2)
			ride(total + 0.18, function(t)
				move(CF(mid) * ANG(t * 2, 0, rad(12)), radius * (if dark then 1.25 else 1.5) * math.min(1, 0.4 + t * 4) * (if t > 0.8 then (1 - t) / 0.2 + 0.01 else 1))
				core(mid, radius * 0.5 * math.max(0.02, 1 - t * t))
			end)
			for i = 1, a.Cortes or 0 do
				task.delay(i * a.Interval, function()
					local cut = CF(mid) * ANG(rand(-0.9, 0.9), rand(0, TAU), rand(-0.9, 0.9))
					kit.slash(cut, if i % 2 == 0 then look.hot else look.line, radius * 0.95, radius * 0.12, 0.22)
					Formas.swirl(CF(ground + V(0, 1.5 + i * radius * 0.1, 0)), radius * 0.9, 5, radius * 0.05, look.hot, 0.3)
				end)
			end
			task.wait(total)
			if dark then
				VfxBijudama.glare(ground, radius, 0.45)
				Formas.thrust(ground, UP, radius * 3, radius * 0.4, look.c, 0.7)
			end
			kit.groundRing(ground + V(0, 0.4, 0), look.hot, radius * 1.8, 0.6, 2.4)
			Formas.crater(ground, radius * 0.4, look.c, 6)
			kit.debris(ground, radius * 0.5, 14, 60, 1.6)
			kit.dust(ground, radius * 1.3, kit.soil(ground).color)
		end,
	})
end
Draw.VendavalBaseC = shuriken(AIR, 9, false)

-- JUTSU MULTICLONES DAS SOMBRAS: a roda se enche de clones, todos em guarda, e eles atacam em ondas até a última, que cai do alto
Draw.VendavalBaseV = K.burst({
	power = 1.4,
	cast = function(s, ground, radius, time)
		local a = s.ability
		Audio.play("Dash", 0.8, 0.7, if s.mine then nil else s.pos)
		local n = Clones.room(16)
		for i = 1, n do
			local wait = i / n * time * 0.6
			task.delay(wait, function()
				local ang = i * 2.399
				local from = ground + K.polar(ang, radius * (0.62 + 0.36 * (i % 3) / 2))
				local beat = 1 + (i * 7) % a.Hits -- em qual golpe ele bate
				local spread = K.polar(ang + 2, radius * 0.16 * (i % 3))
				striker(s, from, ground + spread, time - wait + (beat - 1) * a.Interval, if beat >= a.Hits - 1 then "mergulho" elseif i % 3 == 0 then "chute" else "soco", AIR, i)
			end)
		end
	end,
	hit = function(s, ground, radius, i)
		tap(s, ground + K.polar(i * 2.4, radius * 0.2, 2.6), 2.2, i)
		if i % 3 == 0 then
			kit.groundRing(ground + V(0, 0.3, 0), s.hot, radius * 0.7, 0.3, 1)
			kit.debris(ground, radius * 0.2, 4, 30, 0.8)
		end
	end,
	finish = function(s, ground, radius)
		gust(ground + V(0, 3, 0), ground, s.dir, radius * 0.8, AIR, true)
		Clones.puff(ground + V(0, 3, 0), radius * 0.4)
	end,
})

-- JUTSU DE SUBSTITUIÇÃO: quem leva o golpe é um tronco com a cor da roupa; o de verdade volta batendo
local function log(at: CFrame, look: Color3)
	local cf = at * CF(0, -0.4, 0)
	local wood = kit.solid(Enum.PartType.Cylinder, Enum.Material.Wood, rgb(132, 88, 52), V(4.4, 1.9, 1.9), cf * ANG(0, 0, rad(90)), 1.3)
	local band = kit.solid(Enum.PartType.Cylinder, Enum.Material.Fabric, look, V(0.6, 2.05, 2.05), cf, 1.3)
	ride(1.25, function(t)
		local fall = cf * CF(0, 1.6 * sin(math.min(1, t * 2) * math.pi) - 1.7 * math.min(1, t * 2), 0) * ANG(rad(86) * math.min(1, t * 2), 0, 0)
		wood.CFrame, band.CFrame = fall * ANG(0, 0, rad(90)), fall * ANG(0, 0, rad(90)) * CF(1, 0, 0)
	end)
end
local LEAFY = { mesh = "Folha", n = 7, size = 0.7, color = function(i: number): Color3 return if i % 3 == 0 then GOLD else ICE end, at = function(i: number, n: number, _t: number, clock: number)
	return ANG(0, clock * 3.4 + i / n * TAU, 0) * CF(3.2, sin(clock * 3 + i) * 1.2, 0) * ANG(rad(24), clock, 0)
end }
Draw.VendavalBaseF = K.guard({
	ring = { LEAFY },
	broken = function(s, ground, radius)
		Clones.puff(s.pos, 5)
		log(CFrame.lookAt(s.pos, s.pos + s.dir), GOLD)
		Audio.play("Dash", 0.7, 1.2, if s.mine then nil else s.pos)
		gust(s.pos, ground, s.dir, radius * 0.7, AIR, false)
		K.loose(s.pos, { mesh = "Folha", n = 9, size = 0.6, spread = radius * 0.5, up = 6, life = 1.2, color = rgb(120, 190, 96), float = true, drop = 5 })
	end,
})

--------------------------------------------------------------------------------
-- CHAKRA DESPERTO: as mesmas ideias, maiores e douradas
--------------------------------------------------------------------------------
local SUN: Look = { c = rgb(255, 140, 28), hot = rgb(255, 240, 180), line = BLUE }

-- RASENGAN GIGANTE: a esfera cresce acima da cabeça com um clone de cada lado sustentando
Draw.VendavalAltaZ = K.orb({
	hold = function(s, _spot, time)
		local move = sphere(time + 0.08, SUN, 14)
		ride(time + 0.06, function(t)
			local size = 1 + 7 * ease(t * 1.2)
			move(s.pos + V(0, 3.4 + size * 0.5, 0), size)
		end)
	end,
	fly = function(_s, along, time)
		local move = sphere(time + 0.03, SUN, 14)
		ride(time, function(t)
			move(along(t).Position + V(0, 1.4, 0), 8)
		end)
	end,
	boom = function(s, _goal, ground, radius)
		gust(ground + UP * radius * 0.3, ground, s.dir, radius, SUN, true)
		Formas.crater(ground, radius * 0.35, SUN.c, 5)
	end,
})

-- BARRAGEM DE CLONES: chutam de baixo para cima, um por golpe, e o último desce
Draw.VendavalAltaX = K.burst({
	cast = function(s, ground, radius, time)
		local a = s.ability
		for i = 1, Clones.room(a.Hits + 2) do
			local beat = math.min(i, a.Hits)
			striker(s, ground + K.polar(i * 2.399, radius * 0.95), ground, time + (beat - 1) * a.Interval, if i >= a.Hits then "mergulho" else "chute", SUN, i)
		end
	end,
	hit = function(s, ground, radius, i)
		tap(s, ground + V(0, 2 + i * 0.9, 0), 2, i)
		Formas.thrust(ground + V(0, 1, 0), UP, radius * 0.9, 1, SUN.c, 0.2)
	end,
	finish = function(s, ground, radius)
		gust(ground + V(0, 2, 0), ground, s.dir, radius * 0.9, SUN, false)
	end,
})

-- RASENGAN DUPLO: avança com uma esfera em cada mão e um clone correndo de cada lado
Draw.VendavalAltaC = K.dash({
	ghosts = SUN.c,
	ride = function(s, along, time)
		for _, name in ipairs({ "Right Arm", "Left Arm" }) do
			local x = if name == "Right Arm" then 1.5 else -1.5
			local move = sphere(time + 0.05, SUN, 7)
			ride(time, function(t)
				move((along(t) * CF(x, 0.4, -2.4)).Position, 2.8)
			end)
		end
		for i = 1, Clones.room(2) do
			local x = if i == 1 then 4.5 else -4.5
			local ball = sphere(time + 0.12, AIR, 4)
			Clones.act(s.model, { life = time + 0.1, path = function(t)
				return along(t) * CF(x * (1 - 0.4 * t), 0, 1.5) * ANG(rad(-24), 0, 0)
			end, pose = function()
				return Clones.palm(1)
			end, hand = function(_t, right)
				ball(right.Position, 2)
			end })
		end
	end,
	arrive = function(s, goal, ground)
		gust(goal, ground, s.dir, s.ability.Size * 1.1, SUN, true)
	end,
})

-- CHUVA DE RASENGANS: os clones pulam da roda para o céu e caem, cada um com uma esfera, um estouro por golpe
Draw.VendavalAltaV = K.burst({
	cast = function(s, ground, radius, time)
		local a = s.ability
		Audio.play("Dash", 0.8, 0.7, if s.mine then nil else s.pos)
		for i = 1, Clones.room(a.Hits + 4) do
			local beat = (i - 1) % a.Hits
			local at = time + beat * a.Interval
			local goal = stand(ground + K.polar(beat * 2.399, radius * 0.6 * math.sqrt((beat + 0.5) / a.Hits)) + K.polar(i, if i > a.Hits then 4 else 0))
			local from = stand(ground + K.polar(i * 2.399, radius * 0.5))
			local high = from:Lerp(goal, 0.5) + V(0, 17 + i % 3 * 4, 0)
			local ball = sphere(at + 0.05, if i % 2 == 0 then AIR else SUN, 6)
			Clones.act(s.model, { life = at, quiet = true, path = function(t)
				local up = 0.55 -- sobe devagar, para no alto e despenca
				local p = if t < up then from:Lerp(high, ease(t / up)) else high:Lerp(goal, ((t - up) / (1 - up)) ^ 2.4)
				return face(p, goal, s.dir) * ANG(rad(if t < up then 0 else -62), 0, 0)
			end, pose = function(t)
				return if t < 0.4 then Clones.Seal else Clones.Dive
			end, hand = function(t, right)
				ball(right.Position, 0.5 + 4.5 * ease((t - 0.3) * 2.4))
			end })
		end
	end,
	hit = function(s, ground, radius, i)
		local spot = K.floor(ground + K.polar((i - 1) * 2.399, radius * 0.6 * math.sqrt((i - 0.5) / s.ability.Hits)) + V(0, 3, 0))
		gust(spot + V(0, 2, 0), spot, UP, radius * 0.36, if i % 2 == 0 then AIR else SUN, false)
		Audio.play("Blast", 0.55, 1.2, spot)
	end,
	finish = function(s, ground, radius)
		gust(ground + V(0, 4, 0), ground, UP, radius * 0.9, SUN, true)
		Formas.crater(ground, radius * 0.4, SUN.c, 6)
	end,
})

-- REVIDE DOS CLONES: o golpe defendido estoura em clones que saem socando para todos os lados
Draw.VendavalAltaF = K.guard({
	ring = { LEAFY },
	broken = function(s, ground, radius)
		Clones.puff(s.pos, 5)
		for i = 1, Clones.room(6) do
			local out = K.polar(i / 6 * TAU, 1)
			local from = stand(ground)
			Clones.act(s.model, { life = 0.5, path = function(t)
				return CFrame.lookAt(from + out * (2 + radius * 0.6 * K.out(t)), from + out * 90) * ANG(rad(-16), 0, 0)
			end, pose = function(t)
				return Clones.punch(ease(t * 3), i % 2 == 0)
			end })
		end
		gust(s.pos, ground, UP, radius * 0.6, SUN, false)
	end,
})

--------------------------------------------------------------------------------
-- MODO RIKUDOU
--------------------------------------------------------------------------------
-- RASEN SHURIKEN BIJUDAMA: a esfera negra rachada no meio do disco, com foices de luz roxa e dourada
Draw.VendavalRikudouV = shuriken({ c = VIOLET, hot = rgb(255, 214, 110), line = rgb(255, 60, 90) }, 16, true)

-- MURALHA DAS ORBES: nove esferas negras de anel dourado correm em volta do corpo; ao quebrar, saem todas para fora
local function orbs(size: number): { K.Ring }
	local function place(i: number, n: number, _t: number, clock: number): CFrame
		return ANG(0, clock * 2.6 + i / n * TAU, 0) * CF(5.4, sin(clock * 2.2 + i * TAU / 3) * 2.2, 0)
	end
	return {
		{ mesh = "Esfera", n = 9, size = size, matte = true, color = function(): Color3 return INK end, at = place },
		{ mesh = "Anel", n = 9, size = V(0.09, size * 1.6, size * 1.6), color = function(): Color3 return GOLD end, at = function(i: number, n: number, t: number, clock: number)
			return place(i, n, t, clock) * ANG(sin(clock * 1.7 + i) * 0.5, 0, rad(66))
		end },
	}
end
Draw.VendavalRikudouF = K.guard({
	ring = orbs(1.5),
	start = function(s, ground)
		kit.groundRing(ground + V(0, 0.3, 0), GOLD, 9, 0.45, 1.4)
		Audio.play("Awaken", 0.5, 1.2, if s.mine then nil else s.pos)
	end,
	broken = function(s, ground, radius)
		K.swarm({ n = 9, mesh = "Esfera", size = 1.7, matte = true, color = INK, life = 0.42, trail = 1.2, glow = GOLD, scale = function(t) return 1 - 0.7 * t * t end, at = function(i, t)
			return CF(s.pos + K.polar(i / 9 * TAU, 4 + radius * 0.8 * K.out(t)))
		end })
		kit.groundRing(ground + V(0, 0.3, 0), GOLD, radius * 1.2, 0.5, 2)
		kit.cracks(ground, radius, GOLD, 9, 1.8)
		kit.debris(ground, radius * 0.4, 9, 44, 1.2)
		kit.dust(ground, radius, kit.soil(ground).color)
		Audio.play("Blast", 0.8, 0.9, s.pos)
	end,
})

return LutasVento
