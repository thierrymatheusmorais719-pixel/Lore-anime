--!strict
-- PenaPrata (ModuleScript) — ReplicatedStorage > Modules > LutadoresArte
-- Desenho da Pena de Prata: penas, asas e cortes finos de prata; esgrima com uma mão atrás das costas. Só no CLIENTE.

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P = Poses.P
local rad, sin, cos = math.rad, math.sin, math.cos
local SILVER, LILAC, SNOW = Color3.fromRGB(206, 212, 236), Color3.fromRGB(176, 170, 255), Color3.fromRGB(250, 250, 255)
local function tone(i: number): Color3
	return if i % 3 == 0 then LILAC elseif i % 3 == 1 then SNOW else SILVER
end

-- uma asa de penas: `root` = ombro (X para fora), `open` de 0 a 1, `beat` = inclinação
local function wing(count: number, size: number, life: number, root: (t: number) -> CFrame, way: number, open: (t: number) -> number, fade: number?)
	for row = 1, 2 do
		local n = if row == 1 then count else math.ceil(count * 0.7)
		K.swarm({ n = n, mesh = "Pena", size = function(i) return size * (if row == 1 then 0.5 else 0.3) * (1 - 0.45 * math.abs(i / n - 0.62)) end, color = if row == 1 then tone else function(_) return SNOW end, life = life, matte = row == 1, fade = fade or 0.8, trail = if row == 1 then size * 0.05 else nil, glow = LILAC, at = function(i, t)
			local u = (i - 1) / math.max(1, n - 1)
			local k = open(t)
			local q = rad(70) - (rad(20) + rad(105) * u) * k -- da pena mais alta à mais baixa
			local reach = size * (0.18 + 0.5 * (1 - u)) * (0.4 + 0.6 * k)
			local base = root(t) * CF(way * reach * cos(rad(34) * k), reach * sin(rad(34) * k), row * 0.1)
			return base * ANG(0, 0, way * q) * CF(way * size * (if row == 1 then 0.4 else 0.24), 0, 0) * ANG(0, -way * rad(90), 0)
		end })
	end
end
local function scatter(p: Vector3, size: number, n: number)
	K.swarm({ n = K.many(n), mesh = "Pena", size = function(i) return size * (if i % 2 == 0 then 0.28 else 0.2) end, color = tone, life = 0.45, matte = true, trail = 0.3, glow = LILAC, fade = 0.65, at = function(i, t)
		local dir = K.polar(i / n * TAU, 1, sin(i * 2.6) * 0.8)
		return K.aim(p + dir * size * (0.15 + 0.85 * K.out(t)), dir) * ANG(0, 0, i + t * 5)
	end })
end
local function molt(p: Vector3, spread: number, n: number, up: number, life: number) -- penas soltas que descem devagar
	K.loose(p, { mesh = "Pena", n = n, size = 0.9, spread = spread, up = up, life = life, color = tone, drop = up + 3, float = true })
end
-- pena de luz que corre no chão ou no ar
local function quill(along: (t: number) -> CFrame, size: Vector3, time: number, roll: number, color: Color3)
	K.swarm({ n = 1, mesh = "Pena", size = size, color = color, life = time, trail = size.X * 0.6, glow = LILAC, at = function(_, t) return along(t) * ANG(0, 0, roll) end, scale = function(t) return math.min(1, 0.4 + t * 6) end })
end

local Element: K.Element = {
	trail = function(host, size, c, hot)
		return { kit.emitter(kit.at(host), kit.TEX.glow, hot, { Rate = 45, Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.22, 1, 0), Color = ColorSequence.new(hot, c), LightEmission = 0.9 }) }
	end,
	charge = function(p, size, time, _c, _hot)
		K.swarm({ n = K.many(10), mesh = "Pena", size = size * 0.17, color = tone, life = time + 0.05, matte = true, at = function(i, t)
			local q = i * 2.4 + t * 5
			return K.aim(p + K.polar(q, size * (1.2 - t), size * 0.5 * (1 - t) * sin(i * 2)), V(-sin(q), 0.6, cos(q)))
		end, scale = function(t) return K.show(t, 0.3, 0.9) end })
	end,
	impact = function(p, ground, size, c, hot)
		kit.slash(CF(p) * ANG(rand(-0.3, 0.3), rand(0, TAU), rand(-1.4, 1.4)), hot, size * 0.85, size * 0.07, 0.28)
		kit.slash(CF(p) * ANG(rand(-0.3, 0.3), rand(0, TAU), rand(-1.4, 1.4)), c, size * 0.6, size * 0.05, 0.34)
		scatter(p, size, 7)
		kit.sparks(p, hot, 8, size * 4)
		if p.Y - ground.Y < size then molt(p, size * 0.7, 4, 2, 1.8) end
	end,
	path = function(ground, dir, size, _k, c, _hot)
		kit.cutLine(ground + V(0, 0.15, 0), dir, size * 0.9, 0.16, c, 0.6)
		kit.dust(ground, 2.4, kit.soil(ground).color)
	end,
}

local function cutWave(offsets: { { number } }): K.Draw
	return K.lane({
		cast = function(s, _, _, time)
			kit.slash(K.aim(s.pos + s.dir * 2, s.dir) * ANG(0, rad(90), 0) * ANG(rad(60), 0, 0), SNOW, 4.6, 0.6, time + 0.14)
		end,
		launch = function(s, along, width, time)
			for i, o in ipairs(offsets) do
				local move = function(t: number): CFrame return along(t) * CF(o[1], o[2], i * 0.6) end
				quill(move, V(1.3, 1, 0.9) * width * 0.42, time, o[3], if i == 1 then SNOW else LILAC)
				Formas.arc(kit.anchor(K.aim(s.pos + s.dir * 4, s.dir) * ANG(0, 0, o[3]), 0.4), CFrame.identity, width * 0.55, rad(200), 2.4, 0.5, LILAC, 0.1, 0.3)
			end
		end,
		step = function(s, ground, _, width) Element.path(ground, s.dir, width, 1, s.c, s.hot) end,
		finish = function(s, goal, ground, width) Element.impact(goal, ground, width, s.c, s.hot) end,
	})
end
local function swoop(count: number, size: number): K.Draw
	return K.dash({
		ghosts = LILAC,
		leave = function(s, ground)
			kit.groundRing(ground, s.c, 7, 0.35, 0.5)
			molt(s.pos, 4, 8, 3, 1.6)
		end,
		ride = function(_, along, time)
			for _, way in ipairs({ -1, 1 }) do
				wing(count, size, time + 0.2, function(t) return along(math.min(1, t * 1.08)) * CF(way * 0.5, 0.8, 0.6) * ANG(rad(28), way * rad(22), 0) end, way, function(t) return 0.55 + 0.45 * sin(t * 9) end, 0.85)
			end
		end,
		step = function(s, ground, i) if i % 2 == 0 then Element.path(ground, s.dir, 7, 1, s.c, s.hot) end end,
		arrive = function(s, goal, ground)
			for i = -1, 1, 2 do kit.slash(K.aim(goal, s.dir) * ANG(0, rad(90), 0) * ANG(rad(i * 42), 0, 0), if i < 0 then SNOW else LILAC, 7, 0.7, 0.34) end
			scatter(goal, 8, 12)
			kit.groundRing(ground, s.hot, 9, 0.35, 0.6)
			molt(goal, 5, 8, 4, 1.8)
		end,
	})
end

local Vfx: { [string]: K.Draw } = {
	CortePluma = cutWave({ { 0, 0.4, rad(24) } }),
	PlumaTripla = cutWave({ { 0, 0.6, 0 }, { -4.4, 0.4, rad(38) }, { 4.4, 0.4, rad(-38) } }),
	VooRasante = swoop(8, 7),
	MergulhoPrata = swoop(11, 10),
	AsasDuplas = K.burst({
		cast = function(s, _, radius, time)
			local at = K.aim(s.pos - s.dir * 1.5, s.dir)
			for _, way in ipairs({ -1, 1 }) do
				wing(11, radius * 0.72, time + 0.1, function() return at * CF(way * 0.6, 1, 0.6) end, way, function(t) return K.rise(math.min(1, t * 1.6)) end, 0.95)
			end
		end,
		hit = function(s, ground, radius, i)
			local way = if i == 1 then -1 else 1
			local at = K.aim(s.pos, s.dir)
			wing(11, radius, 0.5, function(t) -- a asa varre de um lado ao outro
				return at * CF(0, 1.5, 0) * ANG(0, way * (rad(-110) + rad(200) * K.out(math.min(1, t * 1.7))), 0) * CF(way * 0.5, 0, 0)
			end, way, function() return 1 end, 0.7)
			Formas.arc(kit.anchor(at, 0.5), ANG(rad(6) * way, 0, 0), radius * 0.95, if way < 0 then 0.4 else 3.5, 3, 1.6, SNOW, 0.05, 0.4)
			kit.dust(ground + K.side(s.dir) * way * -radius * 0.5, radius * 0.4, kit.soil(ground).color)
			molt(s.pos, radius * 0.8, 9, 5, 2)
		end,
		finish = function(s, ground, radius) kit.groundRing(ground, s.hot, radius * 1.05, 0.4, 0.7) end,
	}),
	UltimaRevoada = K.lane({
		cast = function(s, ground, _, time)
			local at = K.aim(s.pos, s.dir)
			for _, way in ipairs({ -1, 1 }) do
				wing(12, 13, time + 0.15, function() return at * CF(way * 0.6, 1.2, 1) end, way, function(t) return K.out(t) end, 0.92)
			end
			Element.charge(s.pos + V(0, 4, 0), 10, time, s.c, s.hot)
			kit.cracks(ground, 8, s.c, 8, time + 0.6)
			quill(function(t) return at * CF(0, 8 + 3 * t, 0) * ANG(rad(70), 0, 0) end, V(1.6, 1.6, 1) * 6, time, 0, SNOW) -- a pena gigante acima da espada
		end,
		launch = function(s, along, width, time)
			quill(function(t) return along(t) * CF(0, 4.6, 0) end, V(1.5, 1.4, 1.3) * width * 0.62, time, rad(90), SNOW)
			quill(function(t) return along(math.max(0, t - 0.04)) * CF(0, 4.6, 5) end, V(1.9, 1.4, 1.1) * width * 0.6, time, rad(90), LILAC)
			K.swarm({ n = 12, mesh = "Pena", size = 2, color = tone, life = time, matte = true, trail = 0.6, glow = LILAC, at = function(i, t)
				local q = i / 12 * TAU + t * 12
				return along(math.max(0, t - i * 0.01)) * CF(cos(q) * width * 0.5, 4.6 + sin(q) * width * 0.4, i * 0.5)
			end })
			kit.slash(K.aim(s.pos + s.dir * 4 + V(0, 3, 0), s.dir) * ANG(0, rad(90), 0) * ANG(rad(88), 0, 0), SNOW, 12, 2, 0.45)
		end,
		step = function(s, ground, _, width)
			kit.cutLine(ground + V(0, 0.2, 0), s.dir, 8, 0.7, SNOW, 1.1)
			local right = K.side(s.dir)
			kit.debris(ground, 2.5, 4, 30, 0.8)
			for i = -1, 1, 2 do kit.dust(ground + right * i * width * 0.3, width * 0.35, kit.soil(ground).color) end
		end,
		finish = function(s, goal, ground, width)
			scatter(goal + V(0, 3, 0), width * 1.5, 18)
			kit.pillar(ground, s.c, s.hot, 2.4, 44)
			kit.groundRing(ground, s.hot, width * 1.7, 0.5, 1.2)
			molt(goal + V(0, 8, 0), width, 22, 10, 3)
		end,
	}),
	Penugem = K.guard({
		faces = true,
		ring = {
			{ mesh = "Pena", n = 12, size = V(2.2, 1, 1.5), matte = true, color = tone, at = function(i, n, _, clock) local q = i / n * TAU + clock * 0.7; return CF(K.polar(q, 3.5, sin(clock * 2 + i * 1.4) * 0.5)) * ANG(0, -q - math.pi / 2, 0) * ANG(rad(100), 0, 0) end },
			{ mesh = "Pena", n = 8, size = 0.8, color = function(_) return SNOW end, at = function(i, n, _, clock) local q = i / n * TAU - clock * 2.4; return CF(K.polar(q, 4.5, cos(q * 2) * 1.5)) * ANG(0.2, -q, 0) end },
		},
		start = function(s, ground) kit.groundRing(ground, s.c, 8, 0.4, 0.5); molt(s.pos, 4, 6, 3, 1.6) end,
		broken = function(s, ground, radius)
			scatter(s.pos, radius, 20)
			kit.groundRing(ground, s.hot, radius, 0.4, 0.8)
			molt(s.pos, radius * 0.7, 14, 7, 2.4)
		end,
	}),
	ChuvaPenas = K.strikes({
		cast = function(s, ground, radius, total)
			for _, way in ipairs({ -1, 1 }) do -- as asas se abrem no céu
				wing(12, radius * 0.7, total, function(t) return K.aim(ground + V(0, 30 + sin(t * 9) * 1.4, 0), s.dir) * ANG(rad(-60), 0, 0) * CF(way, 0, 0) end, way, function(t) return 0.7 + 0.3 * sin(t * total * 5) end, 0.88)
			end
			kit.light(kit.anchor(CF(ground + V(0, 22, 0)), total), s.c, 44, total, true)
		end,
		fall = function(s, ground)
			local lean = ANG(rand(-0.35, 0.35), 0, rand(-0.35, 0.35)) * ANG(0, rand(0, TAU), 0)
			local tall = rand(2.6, 3.8)
			K.swarm({ n = 1, mesh = "Pena", size = V(1.2, 1.4, 1) * tall, color = tone(math.random(3)), life = 1.7, matte = true, trail = 1.2, glow = LILAC, fade = 0.8, scale = function() return 1 end, at = function(_, t)
				return CF(ground) * lean * CF(0, tall * 0.7 + math.max(0, 1 - t / 0.07) * 30, 0) * ANG(rad(-90), 0, 0)
			end })
			task.wait(0.12)
			kit.slash(CF(ground + V(0, 1, 0)) * ANG(0, rand(0, TAU), 0), s.hot, 4, 0.4, 0.26)
			kit.cracks(ground, 4, s.c, 4, 1.3)
			kit.dust(ground, 4, kit.soil(ground).color)
		end,
	}),
	GarcaLuz = K.lane({
		cast = function(s, ground, _, time)
			local at = K.aim(s.pos + V(0, 7, 0) - s.dir * 3, s.dir)
			for _, way in ipairs({ -1, 1 }) do
				wing(14, 15, time + 0.05, function(t) return at * CF(way, 3 * K.out(t), 0) end, way, function(t) return K.out(t) end, 0.97)
			end
			Element.charge(s.pos + V(0, 6, 0), 12, time, s.c, s.hot)
			kit.sigil(ground, s.c, s.hot, 9, time + 0.4)
		end,
		launch = function(_, along, width, time)
			local function body(t: number): CFrame return along(t) * CF(0, 6 + sin(t * 10) * 0.8, 0) end
			for _, way in ipairs({ -1, 1 }) do -- asas batendo; pescoço, bico e cauda também de penas
				wing(14, width * 0.95, time, function(t) return body(t) * ANG(0, 0, way * rad(14) * sin(t * time * 16)) * CF(way * 1.2, 0, 0) * ANG(rad(-62), 0, 0) end, way, function(t) return 0.82 + 0.18 * sin(t * time * 16) end, 0.9)
			end
			quill(function(t) return body(t) * CF(0, 0.4, -1) end, V(2.4, 5, 1) * 3.4, time, 0, SNOW)
			quill(function(t) return body(t) * CF(0, 2.6, -7) * ANG(rad(26), 0, 0) end, V(1.1, 3, 1) * 2.8, time, 0, SNOW)
			quill(function(t) return body(t) * CF(0, 3.6, -11) * ANG(rad(-14), 0, 0) end, V(0.6, 2, 1) * 1.8, time, 0, LILAC)
			K.swarm({ n = 5, mesh = "Pena", size = 3, color = tone, life = time, matte = true, trail = 0.8, glow = LILAC, at = function(i, t) return body(t) * CF((i - 3) * 0.7, 0, 7) * ANG(0, rad(180 - (i - 3) * 13), 0) end })
		end,
		step = function(s, ground, _, width)
			kit.dust(ground, width * 0.6, kit.soil(ground).color)
			kit.cutLine(ground + V(0, 0.2, 0), s.dir, 8, 0.5, LILAC, 1)
			molt(ground + V(0, 8, 0), width * 0.5, 4, 2, 2.4)
		end,
		finish = function(s, goal, ground, width)
			for _, way in ipairs({ -1, 1 }) do wing(14, width * 1.3, 0.9, function() return K.aim(goal, s.dir) * CF(way, 0, 0) end, way, function(t) return K.rise(math.min(1, t * 4)) end, 0.5) end
			kit.pillar(ground, s.c, s.hot, 3.2, 60)
			kit.flash(goal, SNOW, 4)
			kit.groundRing(ground, s.hot, width * 1.6, 0.5, 1.4)
			kit.debris(ground, width * 0.5, 14, 44, 1)
			molt(goal + V(0, 8, 0), width * 1.1, 26, 12, 3)
		end,
	}),
}

-- esgrima: braço esquerdo atrás das costas; a espada fica na mão direita
local GUARD = P(26, 30, V(-4, -46, 0), V(2, 40, 0), V(64, 14, 4), 36, V(-46, 0, -16), 60, { rw = V(-20, 0, 0) })
local Moves: { [string]: any } = {
	Penugem = { Keys = { { 0.45, P(10, 14, V(-2, 40, 0), V(0, -34, 0), V(70, 30, 0), 96, V(-20, 0, -14), 60) }, { 1, P(12, 18, V(2, 30, 0), V(-4, -26, 0), V(96, 34, 0), 74, V(-34, 0, -20), 70), true }, { 1.6, P(12, 18, V(2, 30, 0), V(-4, -26, 0), V(96, 34, 0), 74, V(-34, 0, -20), 70) } } }, -- espada na frente do rosto e a mão livre nas costas
	CortePluma = { Keys = { { 0.7, P(28, 20, V(-4, 54, 0), V(2, -44, 0), V(80, 80, 0), 70, V(-40, 0, -20), 50) }, { 1, P(32, -34, V(-20, -56, 0), V(12, 46, 0), V(86, -40, 50), 2, V(-50, 0, -30), 30, { ahead = 0.4 }), true }, { 1.35, P(30, -30, V(-16, -46, 0), V(10, 38, 0), V(76, -44, 54), 10, V(-46, 0, -26), 40, { ahead = 0.3 }) }, { 1.7, GUARD } } },
	VooRasante = { Legs = true, Keys = { { 0.2, P(54, 30, V(-50, 30, 0), V(44, -20, 0), V(70, 70, 0), 40, V(-60, 0, -40), 6) }, { 0.9, P(50, -30, V(-56, 20, 0), V(48, -14, 0), V(74, 66, 0), 30, V(-60, 0, -60), 4) }, { 1, P(34, 38, V(-20, -60, 0), V(12, 50, 0), V(80, -40, 70), 2, V(-50, 0, -60), 10, { ahead = 0.6 }), true }, { 1.5, GUARD } } },
	AsasDuplas = { Legs = true, Shake = 1, Keys = { { 0.8, P(34, 12, V(-14, 60, 0), V(10, -48, 0), V(70, 90, 0), 50, V(-40, 0, -50), 20) }, { 1, P(30, 24, V(-12, -60, 0), V(8, 50, 0), V(84, -50, 70), 2, V(-30, 0, -70), 8, { ahead = 0.3 }), true }, { 1.26, P(30, 24, V(-8, -64, 0), V(6, 52, 0), V(90, -56, 76), 2, V(-30, 0, -70), 8, { ahead = 0.3 }) }, { 1.34, P(30, -28, V(-14, 56, 0), V(8, -46, 0), V(84, 70, 0), 6, V(-30, 0, -80), 6, { ahead = 0.4 }), true }, { 1.9, GUARD } } },
	UltimaRevoada = { Legs = true, Shake = 1.8, Keys = { { 0.4, P(20, 22, V(8, -20, 0), V(-10, 16, 0), V(150, 0, 10), 30, V(-40, 0, -30), 20) }, { 0.92, P(12, 24, V(20, -14, 0), V(-22, 10, 0), V(186, 0, 6), 10, V(-30, 0, -60), 8, { up = 0.3 }) }, { 1, P(50, 40, V(-50, 14, 0), V(36, -10, 0), V(56, 0, 4), 0, V(-60, 0, -50), 6, { ahead = 0.7 }), true }, { 1.9, P(46, 38, V(-42, 12, 0), V(30, -8, 0), V(50, 0, 6), 6, V(-54, 0, -44), 10, { ahead = 0.6 }) } } },
}
Moves.PlumaTripla, Moves.MergulhoPrata, Moves.ChuvaPenas, Moves.GarcaLuz = Moves.CortePluma, Moves.VooRasante, Moves.UltimaRevoada, Moves.UltimaRevoada

local Luta: any = {
	Guard = GUARD, Sound = "Lamina", Limbs = {},
	Cuts = {
		{ { 0.14, P(26, 24, V(0, -56, 0), V(0, 48, 0), V(70, 30, 0), 110, V(-46, 0, -16), 60, { rw = V(-20, 0, 0) }) }, { 0.36, P(34, 44, V(-18, 44, 0), V(8, -36, 0), V(92, 0, 0), 0, V(-60, 0, -20), 20, { ahead = 0.7 }), true }, { 1, P(28, 34, V(-10, 20, 0), V(4, -14, 0), V(84, 0, 0), 14, V(-50, 0, -20), 40, { ahead = 0.4 }) } },
		{ { 0.16, P(26, 24, V(-6, 50, 0), V(2, -42, 0), V(92, 80, 0), 60, V(-46, 0, -20), 50) }, { 0.4, P(28, 34, V(-14, -50, 0), V(6, 42, 0), V(88, -50, 60), 2, V(-50, 0, -30), 30, { ahead = 0.4 }), true }, { 1, P(26, 30, V(-10, -56, 0), V(4, 46, 0), V(78, -54, 64), 12, V(-46, 0, -26), 40, { ahead = 0.3 }) } },
		{ { 0.18, P(30, 20, V(-10, -60, 0), V(6, 50, 0), V(60, -60, 60), 30, V(-40, 0, -20), 50) }, { 0.42, P(24, -30, V(-4, 60, 0), V(2, -50, 0), V(96, 74, 0), 2, V(-40, 0, -60), 10, { ahead = 0.4 }), true }, { 1, P(26, -26, V(-6, 54, 0), V(2, -46, 0), V(90, 70, 0), 16, V(-44, 0, -46), 24, { ahead = 0.3 }) } },
		{ { 0.2, P(46, 24, V(-34, -40, 0), V(22, 34, 0), V(20, -30, 30), 40, V(-50, 0, -20), 40) }, { 0.44, P(8, 28, V(20, 30, 0), V(-16, -24, 0), V(176, 0, 10), 4, V(-40, 0, -40), 16, { up = 0.6, ahead = 0.3 }), true }, { 1, P(16, 28, V(12, 22, 0), V(-10, -18, 0), V(162, 0, 14), 18, V(-44, 0, -34), 24, { up = 0.2, ahead = 0.3 }) } },
	},
	Flurry = { P(32, 40, V(-18, 40, 0), V(8, -34, 0), V(94, 0, 0), 0, V(-60, 0, -20), 20, { ahead = 0.6 }), P(30, 34, V(-10, -10, 0), V(6, 8, 0), V(80, 20, 0), 90, V(-54, 0, -20), 30, { ahead = 0.4 }), P(32, 40, V(-22, 44, 0), V(10, -36, 0), V(82, 8, 0), 0, V(-60, 0, -20), 20, { ahead = 0.6 }), P(30, 34, V(-8, -10, 0), V(4, 8, 0), V(104, 20, 0), 90, V(-54, 0, -20), 30, { ahead = 0.4 }) },
	Final = {
		{ 0.3, P(48, 20, V(-36, -30, 0), V(24, 24, 0), V(20, -20, 30), 40, V(-60, 0, -20), 20) }, { 0.72, P(14, 0, V(16, 0, 0), V(-4, 0, 0), V(180, 0, 6), 20, V(-30, 0, -80), 6, { up = 4.2, rh = V(-20, 0, 6), rk = 40, lh = V(50, 0, -6), lk = 90 }) },
		{ 1, P(54, 34, V(-52, 10, 0), V(38, -8, 0), V(54, 0, 4), 0, V(-64, 0, -40), 6, { ahead = 0.7 }), true }, { 1.55, P(46, 34, V(-36, 10, 0), V(26, -8, 0), V(50, 0, 8), 16, V(-54, 0, -34), 20, { ahead = 0.5 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, color)
			local at = K.aim(here + dir * 2.6 + V(0, 0.7, 0), dir)
			if step == 1 then -- estocada
				Formas.thrust(here + dir * 1.6 + V(0, 0.7, 0), dir, 9, 0.5, SNOW, 0.2)
				quill(function(t) return at * CF(0, 0, -2 - 4 * K.out(t)) end, V(1, 1, 1) * 1.3, 0.24, 0.6, LILAC)
			else
				kit.slash(at * ANG(0, rad(90), 0) * ANG(rad(({ 0, 10, -14, 0, 86 })[step] or 0), 0, 0), SNOW, if step >= 3 then 5.4 else 4.6, 0.42, 0.28)
				kit.slash(at * ANG(0, rad(90), 0) * ANG(rad(({ 0, 16, -20, 0, 80 })[step] or 0), 0, 0), color, if step >= 3 then 4.8 else 4, 0.22, 0.34)
			end
			molt(here + dir * 4, 2, 3, 2, 1.1)
		end,
		flurry = function(here, dir, n, color)
			Formas.thrust(here + dir * 1.6 + K.side(dir) * rand(-0.8, 0.8) + V(0, rand(-0.4, 1.4), 0), dir, rand(8, 11), 0.36, if n % 2 == 0 then color else SNOW, 0.15)
			scatter(here + dir * 7, 1.8, 2)
		end,
		final = function(center, ground, dir, radius, color)
			kit.slash(K.aim(center - dir * 2 + V(0, 2, 0), dir) * ANG(0, rad(90), 0) * ANG(rad(90), 0, 0), SNOW, 8, 1.2, 0.4)
			for _, way in ipairs({ -1, 1 }) do wing(9, radius * 0.75, 0.6, function() return K.aim(ground + V(0, 1, 0), dir) * CF(way * 0.6, 0, 0) end, way, function(t) return K.rise(math.min(1, t * 3)) end, 0.5) end
			kit.cutLine(ground + V(0, 0.2, 0), dir, radius * 1.4, 0.6, color, 1)
			molt(center, radius * 0.7, 8, 5, 1.8)
		end,
	}),
}

-- ROUPA: capa curta de penas, ombreiras, gola e um adorno de penas na cabeça
local NAVY = Color3.fromRGB(58, 62, 104)
local function Traje(add: any)
	add("Torso", "Block", V(2.1, 2.02, 1.1), CF(0, 0, 0), SILVER, Enum.Material.Fabric)
	add("Torso", "Block", V(0.7, 2.04, 1.14), CF(0, 0, 0), NAVY, Enum.Material.Fabric)
	add("Torso", "Block", V(2.16, 0.24, 1.18), CF(0, -0.62, 0), LILAC, Enum.Material.Fabric)
	for row = 0, 2 do -- capa em três fileiras de penas
		for i = -2, 2 do
			add("Torso", "Pena", V(1.5, 1, 0.72), CF(i * (0.4 + row * 0.05), 0.42 - row * 0.62, 0.62 + row * 0.12) * ANG(rad(-14), 0, 0) * ANG(0, 0, rad(i * 6)) * ANG(rad(-90), 0, 0), if row == 1 then LILAC else (if i % 2 == 0 then SNOW else SILVER), nil, function(clock) return ANG(sin(clock * 2 + i + row) * 0.04, 0, 0) end)
		end
	end
	for _, way in ipairs({ -1, 1 }) do
		for i = 0, 2 do
			add(if way < 0 then "LeftArm" else "RightArm", "Pena", V(1.5, 1, 0.55), CF(way * 0.2, 1.02 - i * 0.12, (i - 1) * 0.3) * ANG(0, way * rad(-90), 0) * ANG(rad(-24 - i * 6), 0, 0), if i == 1 then LILAC else SNOW)
		end
		for i = 1, 3 do
			add("Head", "Pena", V(1, 1, 0.34 + i * 0.06), CF(way * 0.6, 0.12 + i * 0.12, 0.3) * ANG(rad(20 + i * 14), way * rad(-160), 0), if i == 2 then LILAC else SNOW)
		end
		add(if way < 0 then "LeftArm" else "RightArm", "Block", V(1.08, 0.5, 1.08), CF(0, -0.56, 0), NAVY, Enum.Material.Fabric)
		add(if way < 0 then "LeftLeg" else "RightLeg", "Block", V(1.06, 0.3, 1.06), CF(0, 0.1, 0), SILVER, Enum.Material.Fabric)
	end
end

return { Element = Element, Vfx = Vfx, Poses = Moves, Luta = Luta, Traje = Traje }
