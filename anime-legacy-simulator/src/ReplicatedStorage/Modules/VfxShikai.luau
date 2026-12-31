--!strict
-- VfxShikai (ModuleScript) — ReplicatedStorage > Modules > VfxShikai
-- ICHIGO SEM A BANKAI (Umbral, golpes normais): Getsuga azul, combo giratório da Zangetsu, passo relâmpago, guarda da lâmina larga e o Getsuga gigante.
-- A lua do Getsuga é escultura própria (tools/fauna/rastro.py); os cortes, faíscas e estilhaços por cima são do pacote do dono do jogo, pintados de azul (VfxGolpes).
-- O corpo do combo é a animação "skill1" do arquivo do dono (ZangetsuPack > ZangetsuGiro). O grito e o Cero são só da Bankai (VfxIchigo). Só desenho e pose, no CLIENTE.

local Audio = require(script.Parent:WaitForChild("Audio"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local Movimento = require(script.Parent:WaitForChild("VfxMovimento"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local VfxDesenho = require(script.Parent:WaitForChild("VfxDesenho"))
local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))
local VfxRastro = require(script.Parent:WaitForChild("VfxRastro"))
local kit, Formas, V, CF, ANG, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.TAU
local sin, cos, rad = math.sin, math.cos, math.rad
local rgb, WHITE = Color3.fromRGB, Color3.new(1, 1, 1)
local MOON = { c = rgb(30, 118, 255), hot = rgb(206, 242, 255), deep = rgb(10, 34, 150), pack = rgb(48, 140, 255) }
local parts = VfxRastro.Pecas

local VfxShikai = {}
VfxShikai.Ink = MOON
local Draw: { [string]: K.Draw } = {}
VfxShikai.Draw = Draw

local function hear(s: K.Scene): Vector3?
	return if s.mine then nil else s.pos
end
local function pass(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

-- o corte: folha escura larga, corpo azul e só um fio claro na beirada
local function cut(cf: CFrame, radius: number, time: number)
	kit.slash(cf * CF(0, -0.15, 0) * ANG(0, -0.2, 0), MOON.deep, radius * 1.12, radius * 0.26, time * 1.3)
	VfxDesenho.slash(cf, MOON.c, radius, radius * 0.19, time, MOON.pack)
	VfxDesenho.slash(cf * CF(0, 0.15, 0) * ANG(0, 0.14, 0), MOON.c, radius * 1.1, radius * 0.06, time * 0.8, MOON.hot)
end

-- A LUA: a beirada clara na frente, o corpo azul com as línguas para trás e a sombra escura; por trás dela o fogo solto. `at` = o meio dela, olhando para onde vai
local function moon(tall: number, time: number, at: (t: number) -> CFrame, tilt: number?)
	local lean = ANG(0, 0, tilt or 0)
	local half = tall * 0.5
	for layer, look in ipairs({ { "Getsuga", MOON.deep, 1.08, 0.3, 0.05 }, { "Getsuga", MOON.c, 1, 0.12, 0 }, { "GetsugaLuz", MOON.hot, 1, 0, -0.045 } } :: { { any } }) do
		K.swarm({ n = 1, mesh = look[1], life = time, size = 1, color = look[2], alpha = look[4], at = function() return at(0) end, frame = function(_i, t)
			local grow = K.rise(math.min(1, 0.3 + t * 7)) * look[3]
			local thin = 1 - 0.9 * pass(t, 0.8, 1) -- some afinando, não encolhendo inteira
			local lick = 1 + 0.14 * sin(t * time * 46 + layer * 2) -- as línguas esticam e encolhem
			return at(t) * lean * CF(0, 0, tall * look[5]), V(half * thin, half * grow, half * grow * (if layer == 3 then 1 else lick))
		end })
	end
	local n = K.many(7)
	VfxRastro.flames(MOON, { n = n, size = tall * 0.17, tall = 1.9, life = time, at = function(i, t)
		local a = -1.05 + (i - 1) / math.max(1, n - 1) * 2.1
		return at(t) * lean * CF(0, sin(a) * half, half * (0.75 - 0.72 * cos(a) + 0.12 * sin(t * 30 + i * 2))) * ANG(rad(90) - a * 0.35, 0, 0)
	end, scale = function(t, i) return (0.7 + 0.3 * sin(t * 40 + i * 2.4)) * math.min(1, t * 6) * (1 - pass(t, 0.8, 1)) end })
end

-- a energia na lâmina: fogo azul do cabo à ponta, soprado para trás, e gotas de luz que entram nela
local function gather(s: K.Scene, time: number, size: number)
	local hand, from, to = Espada.blade(s.model)
	local function along(q: number): CFrame
		return if hand and hand.Parent then K.limb(hand) * from:Lerp(to, q) else CF(s.pos + V(0, 1 + q * 4, 0))
	end
	local n = K.many(7)
	VfxRastro.flames(MOON, { n = n, size = size, tall = 1.5, life = time, at = function(i, t)
		return CF(along((i - 0.5) / n).Position) * ANG(sin(i * 2.1 + t * 9) * 0.3, i * 2 + t * 5, cos(i * 1.7 + t * 8) * 0.3) * CF(0, -size * 0.35, 0)
	end, scale = function(t, i) return t ^ 0.6 * (0.75 + 0.25 * i / n) end })
	K.swarm({ n = K.many(12), mesh = "Gota", life = time, size = 0.55, color = MOON.hot, trail = 0.2, glow = MOON.c, at = function(i, t)
		local q = (t * time * 2 + i * 0.137) % 1
		local spot = along((i % 5) / 5).Position
		local p = spot + K.polar(i * 2.399 + q * 4, size * 3 * (1 - q), (i % 5 - 2) * size * 0.8 * (1 - q))
		return K.aim(p, spot - p + V(0, 0.01, 0))
	end, scale = function(t, i) return sin(((t * time * 2 + i * 0.137) % 1) * math.pi) end })
end

--------------------------------------------------------------------------------
-- Z: GETSUGA TENSHO azul. A lâmina acende, o corte desce e a lua corre rente ao chão, abrindo um sulco
--------------------------------------------------------------------------------
local function furrow(floor: Vector3, dir: Vector3, k: number, wide: number)
	local right = K.side(dir)
	kit.debris(floor, wide * 0.3, 2, 18, 0.7)
	VfxRastro.flames(MOON, { n = 2, size = wide * 0.3, tall = 1.3, life = 0.42, at = function(i, t) -- o fogo que fica dos dois lados do sulco
		local j = if i == 1 then -1 else 1
		return CFrame.lookAt(floor + right * j * wide * (0.22 + 0.3 * t), floor + right * j * wide * 4 - dir * wide) * ANG(rad(-40), i + k * 3, 0)
	end })
end
Draw.UmbralBaseZ = K.lane({
	clean = true,
	cast = function(s, floor, _width, time)
		Audio.play("IchigoGetsuga", 1, 1, hear(s))
		gather(s, time, 1.5)
		kit.ring(CF(floor + V(0, 0.4, 0)), MOON.hot, 6, 0.6, time * 0.9, 0.5)
		task.delay(time - 0.12, function()
			if s.model then
				Espada.swing(s.model, 0.35)
			end
			cut(K.aim(s.pos + V(0, 1.4, 0) + s.dir * 1.5, s.dir) * ANG(0, 0, rad(82)), 6.4, 0.3)
		end)
	end,
	launch = function(s, along, width, time)
		local tall = width * 2.1
		moon(tall, time + 0.16, function(t) return along(math.min(1, t * 1.1)) * CF(0, tall * 0.5 - 3.4, 0) end)
		VfxGolpes.ride("Corte", function(t) return along(t) * CF(0, tall * 0.4 - 2, -1) end, width * 1.5, time, MOON.pack)
		parts.ground(K.floor(s.pos + s.dir * 4), 5, MOON, 0.8, 1.6)
	end,
	step = function(s, floor, k, width)
		furrow(floor, s.dir, k, width)
	end,
	finish = function(s, goal, floor, width)
		Audio.play("Blast", 0.7, 1.25, floor)
		VfxGolpes.hit("Azul", CF(goal), width * 2, MOON.pack)
		parts.ground(floor, width, MOON, 1, 2.2)
		parts.sprays(floor + V(0, 1, 0), s.dir, MOON, 10, width * 1.6, 0.55)
	end,
})

--------------------------------------------------------------------------------
-- X: DANÇA DA ZANGETSU. Dois giros com a lâmina larga, o salto e a pancada de cima (os tempos são os da animação do arquivo)
--------------------------------------------------------------------------------
Draw.UmbralBaseX = K.burst({
	clean = true,
	power = 0.6,
	cast = function(s, floor, radius, time)
		Audio.play("Lamina", 0.8, 0.75, hear(s))
		kit.ring(CF(floor + V(0, 0.4, 0)), MOON.c, radius * 0.5, radius, time, 0.7)
		if s.model then
			Espada.swing(s.model, 1.7)
		end
	end,
	hit = function(s, floor, radius, i)
		local body = s.pos
		if s.model and s.model.PrimaryPart then
			body = s.model.PrimaryPart.Position
		end
		if i <= 4 then
			local face = K.aim(body + V(0, 0.3 + (i % 2) * 0.7, 0), s.dir) * ANG(0, i * 2.1, rad(if i % 2 == 0 then 14 else -16))
			cut(face, radius * (0.66 + i * 0.07), 0.3)
			VfxGolpes.hit("Riscos", face, radius * 0.7, MOON.pack)
			kit.dust(floor, radius * 0.4, kit.soil(floor).color)
			Audio.play("Lamina", 0.8, 0.9 + i * 0.05, body)
		elseif i == 5 then -- no alto, a lâmina acende para a pancada
			gather(s, 0.22, 1.7)
		else
			local front = K.floor(body + s.dir * 4)
			Audio.play("Slam", 1, 0.85, front)
			cut(K.aim(body + V(0, 2, 0) + s.dir * 2, s.dir) * ANG(0, 0, rad(88)), radius * 0.75, 0.32)
			parts.ground(front, radius * 0.75, MOON, 1.5, 3)
			parts.bloom(front, radius * 0.75, MOON, 9, 0.6)
			VfxGolpes.hit("Estilhaco", CF(front + V(0, 2, 0)), radius * 1.2, MOON.pack)
			moon(radius * 0.9, 0.34, function(t) return K.aim(front + V(0, radius * 0.36, 0) + s.dir * radius * 0.9 * K.out(t), s.dir) end)
			kit.cracks(front, radius * 1.1, MOON.c, 9, 2.6)
			K.hit(s, 1.6, front, true)
		end
	end,
})

--------------------------------------------------------------------------------
-- C: PASSO RELÂMPAGO. Ele some, o caminho inteiro fica riscado no ar e os cortes só abrem depois que ele já passou
--------------------------------------------------------------------------------
Draw.UmbralBaseC = K.blink({
	leave = function(s, floor)
		Audio.play("Dash", 1, 1.35, hear(s))
		kit.groundRing(floor + V(0, 0.25, 0), WHITE, 7, 0.3, 0.8)
		kit.dust(floor, 5, kit.soil(floor).color)
		VfxGolpes.hit("Choque", K.aim(s.pos, s.dir), 6, MOON.pack)
	end,
	between = function(s, from, goal)
		local gap = goal - from
		local right = K.side(s.dir)
		for i = -1, 1 do -- três riscos: o escuro no meio e dois azuis finos
			Formas.thrust(from + right * i * 1.1 + V(0, i * 0.6, 0), s.dir, gap.Magnitude, if i == 0 then 0.8 else 0.3, if i == 0 then MOON.deep else MOON.c, 0.24)
		end
		if s.model then
			Movimento.afterimage(s.model, MOON.c, 0.45)
		end
		local cuts = 5
		task.delay(0.16, function()
			for i = 1, cuts do
				local p = from:Lerp(goal, (i - 0.4) / cuts)
				local turn = K.aim(p, s.dir) * ANG(0, 0, rad(-60 + i * 47)) * ANG(0, rad(i * 31), 0)
				cut(turn, s.ability.Size * 0.55, 0.22)
				if i % 2 == 1 then
					VfxGolpes.hit("Riscos", turn, s.ability.Size * 0.6, MOON.pack)
				end
				Audio.play("Lamina", 0.5, 1.1 + i * 0.06, p)
				task.wait(0.035)
			end
		end)
	end,
	arrive = function(s, goal, floor)
		if s.model then
			Espada.swing(s.model, 0.4)
		end
		cut(K.aim(goal + V(0, 0.6, 0), s.dir) * ANG(0, 0, rad(-12)), 7, 0.28)
		kit.groundRing(floor + V(0, 0.25, 0), MOON.hot, 6, 0.3, 0.7)
		kit.dust(floor, 4, kit.soil(floor).color)
	end,
})

--------------------------------------------------------------------------------
-- F: GUARDA DA LÂMINA LARGA. A espada fica na frente do corpo; quem bater nela leva a lua de volta, em volta inteira
--------------------------------------------------------------------------------
local guards: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any -- as guardas acesas agora
Draw.UmbralBaseF = function(s, _el)
	local floor = K.floor(s.pos)
	if s.more == "quebra" then
		guards[s.model or s] = nil
		local radius = if type(s.time) == "number" then s.time else s.ability.Size
		Audio.play("Lamina", 1, 0.8, hear(s))
		Audio.play("Blast", 0.8, 1.1, s.pos)
		if s.model then
			Espada.swing(s.model, 0.5)
		end
		for i = 0, 3 do -- quatro luas saem de volta, uma para cada lado
			local way = K.polar(i * TAU / 4 + 0.4, 1)
			moon(radius * 0.48, 0.42, function(t) return K.aim(s.pos + V(0, 0.4, 0) + way * radius * (0.2 + 0.75 * K.out(t)), way) end, rad(90))
		end
		cut(CF(s.pos + V(0, 0.6, 0)), radius * 0.6, 0.36)
		VfxGolpes.hit("Corte", K.aim(s.pos, s.dir), radius * 1.2, MOON.pack)
		parts.ground(floor, radius * 0.6, MOON, 1, 2)
		K.hit(s, 1.2, s.pos, true)
		return
	end
	if type(s.more) == "string" then
		return
	end
	local time = if type(s.more) == "number" then s.more else s.ability.Duration
	Audio.play("Energia", 0.6, 1.3, hear(s))
	kit.groundRing(floor + V(0, 0.25, 0), MOON.hot, 7, 0.35, 0.8)
	local root = s.model and s.model.PrimaryPart
	local key = s.model or s
	local mark = {}
	guards[key] = mark
	task.delay(time + 0.1, function()
		if guards[key] == mark then
			guards[key] = nil
		end
	end)
	local function on(): number -- apaga na hora em que a guarda devolve o golpe
		return if guards[key] == mark then 1 else 0
	end
	K.swarm({ n = 1, mesh = "Getsuga", life = time, size = 1, color = MOON.c, alpha = 0.4, at = function() return CF(s.pos) end, frame = function(_i, t) -- a pressão acesa na frente da lâmina
		local here = if root and root.Parent then root.Position else s.pos
		return K.aim(here + s.dir * 2.4 + V(0, 0.3, 0), s.dir) * ANG(0, 0, rad(16) + sin(t * 20) * 0.05), V(1.6, 3.1, 1.5 + 0.25 * sin(t * time * 30)) * on() * math.min(1, t * 9) + V(0.01, 0.01, 0.01)
	end })
	gather(s, time, 1)
	K.swarm({ n = K.many(8), mesh = "Gota", life = time, size = 0.5, color = MOON.hot, trail = 0.2, glow = MOON.c, at = function(i, t)
		local here = if root and root.Parent then root.Position else s.pos
		local q = (t * time * 1.4 + i * 0.13) % 1
		return CF(here + K.polar(i * 2.399, 2.6, -2.6 + 6 * q)) * ANG(rad(90), 0, 0)
	end, scale = function(t, i) return sin(((t * time * 1.4 + i * 0.13) % 1) * math.pi) * on() end })
end

--------------------------------------------------------------------------------
-- V: GETSUGA GIGANTE. A energia dele sobe em coluna, as pedras saem do chão e uma lua do tamanho de uma casa corta tudo em linha reta
--------------------------------------------------------------------------------
Draw.UmbralBaseV = K.lane({
	clean = true,
	cast = function(s, floor, _width, time)
		Audio.play("Energia", 1, 0.7, hear(s))
		task.delay(math.max(0, time - 0.98), function()
			Audio.play("IchigoGetsuga", 1, 0.86, hear(s))
		end)
		parts.ground(floor, 9, MOON, 1.1, time + 1)
		gather(s, time, 2)
		local n = K.many(12)
		local m = K.many(16)
		VfxRastro.flames(MOON, { n = m, size = function(i) return 3.4 + i % 4 * 0.8 end, tall = 2.6, life = time, at = function(i, t) -- a coluna de energia: chamas compridas que sobem girando em volta dele
			local q = (t * time * 1.15 + i / m) % 1
			local a = i * 2.399 + q * 3.4
			return CF(floor + K.polar(a, 4.6 - 2.6 * q, 22 * q ^ 1.2)) * ANG(0, -a, rad(8))
		end, scale = function(t, i)
			local q = (t * time * 1.15 + i / m) % 1
			return math.min(1, t * 5) * sin(math.min(1, q * 1.15) * math.pi) ^ 0.7
		end })
		VfxRastro.flames(MOON, { n = n, size = function(i) return 3 + i % 3 * 1.1 end, tall = 1.6, life = time, at = function(i, t) -- a roda de fogo azul em volta dos pés
			local a = i / n * TAU + t * 4
			return CF(floor + K.polar(a, 5.4 - 1.4 * t)) * ANG(0, -a, 0) * ANG(rad(-14), 0, rad(-14))
		end })
		K.swarm({ n = K.many(12), mesh = "Esfera", life = time, size = function(i) return V(0.7, 0.55, 0.8) * (0.7 + i % 4 * 0.3) end, color = kit.soil(floor).color, matte = true, at = function(i, t) -- as pedras que a pressão levanta
			return CF(floor + K.polar(i * 2.399, 4 + i % 5 * 1.7, 0.2 + (2 + i % 4 * 1.6) * t)) * ANG(t * 3 + i, i, t * 2)
		end })
		for i = 0, 2 do
			task.delay(time * i * 0.28, kit.groundRing, floor + V(0, 0.25, 0), MOON.hot, 12 + i * 3, 0.45, 1)
		end
		if s.mine then
			s.mine.shake(0.5, time)
			s.mine.punch(-10, time)
		end
		task.delay(time - 0.14, function()
			if s.model then
				Espada.swing(s.model, 0.5)
			end
			cut(K.aim(s.pos + V(0, 3, 0) + s.dir * 2, s.dir) * ANG(0, 0, rad(86)), 11, 0.4)
		end)
	end,
	launch = function(s, along, width, time)
		local tall = width * 1.7
		Audio.play("Blast", 1, 0.7, s.pos)
		moon(tall, time + 0.2, function(t) return along(math.min(1, t * 1.12)) * CF(0, tall * 0.5 - 5, 0) end)
		VfxGolpes.ride("Azul", function(t) return along(t) * CF(0, 1, 2) end, width, time, MOON.pack)
		if s.mine then
			s.mine.punch(20, 0.9)
			s.mine.shake(1.6, time)
			s.mine.flash(MOON.hot, 0.2)
		end
	end,
	step = function(s, floor, k, width)
		furrow(floor, s.dir, k, width)
		kit.cracks(floor, width * 0.5, MOON.c, 4, 2.4)
		kit.dust(floor, width * 0.35, kit.soil(floor).color)
	end,
	finish = function(s, goal, floor, width)
		Audio.play("Blast", 1, 0.6, floor)
		parts.ground(floor, width, MOON, 1.8, 5)
		parts.bloom(floor, width * 1.1, MOON, 12, 0.7)
		VfxGolpes.hit("Estilhaco", CF(goal), width * 1.8, MOON.pack)
		VfxRastro.flames(MOON, { n = K.many(14), size = function(i) return width * (0.55 + i % 3 * 0.2) end, tall = 2, life = 0.75, at = function(i, t) -- a energia que sobra sobe em leque
			local a = i * 2.399
			return CF(floor + K.polar(a, width * (0.15 + 0.75 * K.out(t)) * (0.4 + i % 4 * 0.2), 0)) * ANG(0, -a, 0) * ANG(0, 0, rad(-24))
		end })
		kit.debris(floor, width * 0.6, 14, 54, 1.4)
		K.hit(s, 1.8, floor, true)
	end,
})

--------------------------------------------------------------------------------
-- POSES. A espada está na mão direita; nos golpes pesados a esquerda segura junto
--------------------------------------------------------------------------------
local P = PosePoderes.P
local RAISE = P(26, 16, V(16, 26, 0), V(-6, -20, 0), V(176, 0, -16), 46, V(170, 0, 18), 60)
local CHOP = P(44, 30, V(-34, -14, 0), V(24, 10, 0), V(44, 0, -14), 6, V(56, 0, 24), 22)
local AFTER = P(30, 22, V(-18, -10, 0), V(12, 8, 0), V(30, 0, -6), 12, V(20, 0, -16), 20)
local STANCE = P(34, 20, V(-8, 34, 0), V(4, -30, 0), V(62, 0, -20), 70, V(66, 0, 26), 74)
local GUARD = P(32, 22, V(-10, 18, 0), V(6, -16, 0), V(84, 0, -38), 60, V(84, 0, 30), 72)
local LOW = P(48, 24, V(-32, 40, 0), V(20, -34, 0), V(-10, 0, 30), 30, V(30, 0, -20), 40)
local PASS = P(36, 30, V(-20, -46, 0), V(10, 36, 0), V(74, 0, 60), 4, V(-30, 0, -30), 20)
VfxShikai.Poses = {
	UmbralBaseZ = { Shake = 0.4, Legs = true, Back = 0.3, Keys = { { 0.4, STANCE }, { 0.82, RAISE }, { 1, CHOP, true }, { 1.25, CHOP }, { 1.6, AFTER } } },
	UmbralBaseV = { Shake = 1, Legs = true, Back = 0.4, Keys = { { 0.2, STANCE }, { 0.62, STANCE }, { 0.86, RAISE }, { 1, CHOP, true }, { 1.4, CHOP }, { 1.7, AFTER } } },
	UmbralBaseC = { Legs = true, Back = 0.25, Keys = { { 0.4, LOW }, { 1, PASS, true }, { 2.6, PASS }, { 3.6, AFTER } } },
	UmbralBaseF = { Shake = 0.3, Legs = true, Back = 0.2, Keys = { { 1, GUARD }, { 7.5, GUARD } } },
} :: { [string]: any }

return VfxShikai
