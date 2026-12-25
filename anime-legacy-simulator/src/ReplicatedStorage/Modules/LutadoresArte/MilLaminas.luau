--!strict
-- MilLaminas (ModuleScript) — ReplicatedStorage > Modules > LutadoresArte
-- Desenho da Dança das Mil Lâminas: espadas que flutuam e obedecem às mãos (o lutador nunca as segura). Só no CLIENTE.

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P, D = Poses.P, Poses.D
local rad, sin, cos = math.rad, math.sin, math.cos
local STEEL, AMBER, PALE = Color3.fromRGB(214, 220, 232), Color3.fromRGB(255, 178, 64), Color3.fromRGB(255, 240, 200)
local function metal(i: number): Color3
	return if i % 4 == 0 then AMBER elseif i % 2 == 0 then PALE else STEEL
end
local DOWN, UP = ANG(rad(-90), 0, 0), ANG(rad(90), 0, 0) -- ponta para baixo e para cima

local function scatter(p: Vector3, size: number, n: number) -- lascas de luz e espadas pequenas saltando
	K.swarm({ n = K.many(n), mesh = "Lamina", size = function(i) return size * (if i % 2 == 0 then 0.24 else 0.18) end, color = metal, life = 0.4, matte = true, trail = 0.25, glow = AMBER, fade = 0.7, at = function(i, t)
		local dir = K.polar(i / n * TAU + 0.3, 1, sin(i * 2.6) * 0.8)
		return K.aim(p + dir * size * (0.15 + 0.85 * K.out(t)), dir) * ANG(0, 0, t * 14)
	end })
end
-- espada que cai de ponta, fica cravada e se desfaz
local function planted(ground: Vector3, tall: number, life: number, lean: CFrame, color: Color3, drop: number)
	K.swarm({ n = 1, mesh = "Lamina", size = V(1.2, 1.2, 1) * tall, color = color, life = life, matte = true, trail = tall * 0.2, glow = AMBER, fade = 0.85, scale = function() return 1 end, at = function(_, t)
		return CF(ground) * lean * CF(0, tall * 0.72 + math.max(0, 1 - t * life / 0.13) * drop, 0) * DOWN
	end })
end

local Element: K.Element = {
	trail = function(host, size, c, hot)
		return { kit.emitter(kit.at(host), kit.TEX.spark, hot, { Rate = 40, Lifetime = NumberRange.new(0.15, 0.35), Speed = NumberRange.new(2, 8), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.22, 1, 0), Color = ColorSequence.new(hot, c), LightEmission = 1 }) }
	end,
	charge = function(p, size, time, _c, _hot)
		K.swarm({ n = K.many(8), mesh = "Lamina", size = size * 0.26, color = metal, life = time + 0.05, matte = true, at = function(i, t)
			local q = i / 8 * TAU + t * 3
			return CF(p + K.polar(q, size * (0.9 - 0.3 * t), size * 0.3)) * ANG(0, -q, 0) * UP
		end, scale = function(t) return K.show(t, 0.3, 0.92) end })
	end,
	impact = function(p, ground, size, c, hot)
		Formas.starburst(p, size * 0.3, c, 0.14)
		kit.slash(CF(p) * ANG(0, rand(0, TAU), rand(-1.2, 1.2)), c, size * 0.6, size * 0.05, 0.26)
		scatter(p, size, 5)
		kit.sparks(p, hot, 14, size * 5)
		if p.Y - ground.Y < size then
			planted(ground + K.polar(rand(0, TAU), size * 0.25), rand(1.2, 1.8), 1.3, ANG(rand(-0.5, 0.5), rand(0, TAU), rand(-0.5, 0.5)), STEEL, 6)
			kit.dust(ground, size * 0.4, kit.soil(ground).color)
		end
	end,
	path = function(ground, dir, size, _k, c, _hot)
		kit.cutLine(ground + V(0, 0.15, 0), dir, size * 0.9, 0.24, c, 0.6)
		kit.sparks(ground, PALE, 5, 18)
	end,
}

local function ride(count: number): K.Draw -- avança sobre uma espada, com outras dos dois lados
	return K.dash({
		ghosts = AMBER,
		leave = function(s, ground) kit.groundRing(ground, s.c, 7, 0.35, 0.6); scatter(s.pos - V(0, 1, 0), 5, 6) end,
		ride = function(_, along, time)
			K.swarm({ n = 1, mesh = "Lamina", size = V(3.4, 3, 3), color = PALE, life = time + 0.12, matte = true, trail = 1.4, glow = AMBER, at = function(_, t) return along(math.min(1, t * 1.08)) * CF(0, -2.7, -0.6) end })
			K.swarm({ n = count, mesh = "Lamina", size = 1.9, color = metal, life = time + 0.2, matte = true, trail = 0.5, glow = AMBER, at = function(i, t)
				local way, row = if i % 2 == 0 then 1 else -1, math.ceil(i / 2)
				return along(math.min(1, t * 1.1)) * CF(way * (1.6 + row * 1.2), sin(t * 14 + i) * 0.4, row * 1.7 - 2)
			end })
		end,
		step = function(s, ground, _) Element.path(ground, s.dir, 6, 1, s.c, s.hot) end,
		arrive = function(s, goal, ground)
			for i = -1, 1, 2 do kit.slash(K.aim(goal, s.dir) * ANG(0, rad(90), 0) * ANG(rad(45 * i), 0, 0), if i < 0 then s.hot else s.c, 6, 0.8, 0.32) end
			scatter(goal, 9, 12)
			for i = 1, count // 2 do planted(ground + K.polar(i / (count // 2) * TAU, 5), 1.8, 1.4, ANG(rand(-0.4, 0.4), i, rand(-0.4, 0.4)), metal(i), 8) end
			kit.groundRing(ground, s.hot, 10, 0.35, 0.8)
		end,
	})
end

local Vfx: { [string]: K.Draw } = {
	ChuvaAco = K.bolts({ mesh = "Lamina", size = 2.3, matte = true, color = metal, curve = function(i) return V(({ -6, 6, -3.4, 3.4, -1, 1 })[(i - 1) % 6 + 1], ({ 2, 2, 4.4, 4.4, 6, 6 })[(i - 1) % 6 + 1], 0) end,
		leave = function(from, _) kit.sparks(from, PALE, 4, 16) end }),
	Salva = K.bolts({ mesh = "Lamina", size = 2, per = 3, matte = true, color = metal, curve = function(i) return V(sin(i * 2.4) * 8, 2.4 + cos(i * 2.4) * 3, 0) end,
		path = function(_, k, t) local q = k / 3 * TAU + t * 5; return CF(cos(q) * 1.5, sin(q) * 1.5, 0) end }),
	PonteAco = ride(4),
	CavalgadaAco = ride(10),
	RosaAco = K.burst({
		cast = function(s, _, radius, time) -- as espadas sobem do chão em botão
			K.swarm({ n = 12, mesh = "Lamina", size = 2.6, color = metal, life = time + 0.08, matte = true, at = function(i, t)
				local q = i / 12 * TAU
				return CF(s.pos + K.polar(q, radius * 0.2, -3 + 3 * K.out(t))) * ANG(0, -q - math.pi / 2, 0) * ANG(rad(-14), 0, 0) * UP
			end })
		end,
		hit = function(s, ground, radius, i)
			if i == 1 then
				local time = s.ability.Hits * s.ability.Interval + 0.3
				for ring = 1, 3 do -- três voltas de pétalas de aço girando em sentidos trocados
					local n, way = 6 + ring * 3, if ring == 2 then -1 else 1
					K.swarm({ n = n, mesh = "Lamina", size = 2 + ring * 0.35, color = metal, life = time, matte = true, trail = 0.5, glow = AMBER, at = function(k, t)
						local q = k / n * TAU + way * t * time * (7 - ring)
						local r = radius * (0.14 + ring * 0.2) * K.rise(math.min(1, t * 5)) * (1 + math.max(0, t - 0.85) * 4)
						return CF(s.pos + K.polar(q, r, 1.6 - ring * 0.8)) * ANG(0, -q - math.pi / 2, 0) * ANG(rad(56 - ring * 17), 0, 0)
					end })
				end
			end
			Formas.arc(kit.anchor(CF(s.pos), 0.4), ANG(rand(-0.1, 0.1), 0, rand(-0.1, 0.1)), radius * 0.92, i * 2.2, 2, 0.9, if i % 2 == 0 then s.hot else s.c, 0.1, 0.3)
			kit.sparks(s.pos + K.polar(i * 2.2, radius * 0.8), PALE, 8, 26)
			kit.dust(ground + K.polar(i * 2.2, radius * 0.7), 3.4, kit.soil(ground).color)
		end,
		finish = function(s, ground, radius)
			for i = 1, 10 do planted(ground + K.polar(i / 10 * TAU, radius * 0.9), 2.4, 1.4, ANG(0, -i / 10 * TAU, 0) * ANG(rad(24), 0, 0), metal(i), 5) end
			kit.groundRing(ground, s.hot, radius * 1.1, 0.35, 0.8)
		end,
	}),
	TronoLaminas = K.burst({
		cast = function(s, ground, radius, time)
			K.swarm({ n = 1, mesh = "Lamina", size = V(1.5, 1.6, 1) * radius * 0.62, color = PALE, life = time + 0.03, matte = true, scale = function(t) return math.min(1, t * 3) end, at = function(_, t) -- a gigante paira, treme e desce
				return CF(ground + V(0, 44 - math.max(0, t - 0.9) * 180, 0)) * ANG(0, (1 - K.out(t)) * 9, 0) * DOWN
			end })
			K.swarm({ n = K.many(20), mesh = "Lamina", size = 2.4, color = metal, life = time, matte = true, at = function(i, t)
				local q = i / 20 * TAU + t * 3
				return CF(ground + K.polar(q, radius * 0.9, 26 + (i % 3) * 3)) * ANG(0, -q, 0) * DOWN
			end, scale = function(t) return math.min(1, t / 0.3) end })
			kit.sigil(ground, s.c, s.hot, radius * 0.8, time + 0.3)
			kit.light(kit.anchor(CF(ground + V(0, 22, 0)), time), s.c, 50, time, true)
		end,
		hit = function(s, ground, radius)
			local tall = radius * 0.62
			K.swarm({ n = 1, mesh = "Lamina", size = V(1.5, 1.6, 1) * tall, color = PALE, life = 3, matte = true, fade = 0.86, scale = function() return 1 end, at = function(_, t) return CF(ground) * ANG(rad(5), 0.6, 0) * CF(0, tall * 0.62 - math.max(0, t - 0.88) * tall, 0) * DOWN end })
			kit.flash(ground + V(0, 4, 0), s.hot, 5)
			Formas.starburst(ground + V(0, 5, 0), radius * 0.42, PALE, 0.22)
			for i = 1, K.many(26) do -- campo de espadas, do centro para a borda
				local r = radius * math.sqrt(i / 26)
				task.delay(r / radius * 0.3, function()
					planted(ground + K.polar(i * 2.4, math.max(5, r)), rand(2.4, 4.2), 2.4, ANG(rand(-0.3, 0.3), rand(0, TAU), rand(-0.3, 0.3)), metal(i), 26)
				end)
			end
			kit.groundRing(ground, s.hot, radius * 1.2, 0.5, 1.6)
			kit.cracks(ground, radius * 0.9, s.c, 12, 2.4)
			kit.debris(ground, radius * 0.5, 16, 50, 1.2)
			kit.dust(ground, radius * 0.9, kit.soil(ground).color)
			kit.sparks(ground + V(0, 2, 0), PALE, 30, 70)
		end,
	}),
	MuralhaAco = K.guard({
		faces = true,
		ring = {
			{ mesh = "Lamina", n = 10, size = V(3, 2.4, 2.2), matte = true, color = metal, at = function(i, n, _, clock) local q = i / n * TAU + clock * 0.6; return CF(K.polar(q, 3.6, sin(clock * 2.4 + i) * 0.15)) * ANG(0, -q - math.pi / 2, 0) * DOWN end },
			{ mesh = "Lamina", n = 5, size = 1.4, matte = true, color = function(_) return AMBER end, at = function(i, n, _, clock) local q = i / n * TAU - clock * 1.6; return CF(K.polar(q, 2.4, 4.4)) * ANG(0, -q, 0) end },
		},
		start = function(s, ground) kit.groundRing(ground, s.c, 8, 0.4, 0.6); kit.sparks(s.pos, PALE, 12, 24) end,
		broken = function(s, ground, radius)
			K.swarm({ n = 14, mesh = "Lamina", size = 2.4, color = metal, life = 0.5, matte = true, trail = 0.6, glow = AMBER, at = function(i, t)
				local dir = K.polar(i / 14 * TAU, 1)
				return K.aim(s.pos + dir * (2 + (radius - 2) * K.out(t)), dir)
			end })
			for i = 1, 8 do task.delay(0.35, function() planted(ground + K.polar(i / 8 * TAU, radius * 0.95), 2, 1.3, ANG(0, -i / 8 * TAU, 0) * ANG(rad(20), 0, 0), metal(i), 4) end) end
			kit.groundRing(ground, s.hot, radius, 0.4, 0.9)
		end,
	}),
	JuizoAco = K.strikes({
		cast = function(s, ground, radius, total)
			K.swarm({ n = 9, mesh = "Lamina", size = 5, color = metal, life = total, matte = true, at = function(i, t)
				local q = i / 9 * TAU + t * total
				return CF(ground + K.polar(q, radius * 0.7, 32 + sin(t * 8 + i) * 0.8)) * ANG(0, -q, 0) * DOWN
			end, scale = function(t) return K.show(t, 0.15, 0.85) end })
			kit.sigil(ground, s.c, s.hot, radius * 0.7, total)
		end,
		fall = function(s, ground)
			planted(ground, rand(5.4, 6.8), 1.8, ANG(rand(-0.16, 0.16), rand(0, TAU), rand(-0.16, 0.16)), metal(math.random(4)), 34)
			task.wait(0.13)
			Formas.starburst(ground + V(0, 2, 0), 2.6, s.c, 0.14)
			kit.cracks(ground, 7, s.c, 6, 1.6)
			kit.rocks(ground, 3, 6, 0.8)
			kit.sparks(ground, PALE, 14, 40)
			kit.dust(ground, 5, kit.soil(ground).color)
		end,
	}),
	EspiralLaminas = K.lane({
		cast = function(s, ground, width, time)
			local at = K.aim(s.pos + s.dir * 3 + V(0, 2, 0), s.dir)
			for ring = 1, 2 do
				K.swarm({ n = 8 + ring * 4, mesh = "Lamina", size = 2.6, color = metal, life = time + 0.06, matte = true, at = function(i, t)
					local q = i / (8 + ring * 4) * TAU + (if ring == 1 then 1 else -1) * t * 7
					return at * CF(cos(q) * width * 0.3 * ring, sin(q) * width * 0.3 * ring, ring * 1.4) * ANG(0, 0, q)
				end, scale = function(t) return math.min(1, t / 0.3) end })
			end
			kit.cracks(ground, 9, s.c, 8, time + 0.6)
		end,
		launch = function(s, along, width, time)
			for ring = 1, 4 do -- túnel: quatro coroas de espadas em espiral
				local n, r = 6 + ring * 2, width * (0.1 + ring * 0.11)
				K.swarm({ n = n, mesh = "Lamina", size = 3.4 - ring * 0.2, color = metal, life = time, matte = true, trail = 0.9, glow = AMBER, at = function(i, t)
					local q = i / n * TAU + (if ring % 2 == 0 then 1 else -1) * t * time * 13
					return along(t) * CF(cos(q) * r, 3 + sin(q) * r, ring * 3.4) * ANG(0, 0, q)
				end })
			end
			K.swarm({ n = 1, mesh = "Lamina", size = V(2, 2, 1.4) * width * 0.46, color = PALE, life = time, matte = true, trail = 3, glow = AMBER, at = function(_, t) return along(t) * CF(0, 3, -3) * ANG(0, 0, t * 14) end })
			kit.flash(s.pos + s.dir * 4, s.hot, 3)
		end,
		step = function(s, ground, k, width)
			kit.cutLine(ground + V(0, 0.2, 0), s.dir, 8, 1.1, s.hot, 1)
			for i = -1, 1, 2 do
				local spot = ground + K.side(s.dir) * i * width * rand(0.3, 0.55)
				planted(spot, rand(1.8, 2.8), 1.7, ANG(rand(-0.5, 0.5), rand(0, TAU), rand(-0.5, 0.5)), metal(math.ceil(k * 20)), 9)
				kit.dust(spot, width * 0.25, kit.soil(ground).color)
			end
			kit.debris(ground, width * 0.3, 4, 32, 0.8)
		end,
		finish = function(s, goal, ground, width)
			Formas.starburst(goal + V(0, 3, 0), width * 0.5, PALE, 0.22)
			scatter(goal + V(0, 3, 0), width * 1.4, 18)
			for i = 1, 12 do planted(ground + K.polar(i / 12 * TAU, width * rand(0.5, 1.1)), rand(2.4, 4), 2.2, ANG(rand(-0.4, 0.4), i, rand(-0.4, 0.4)), metal(i), 18) end
			kit.groundRing(ground, s.hot, width * 1.7, 0.5, 1.4)
			kit.cracks(ground, width, s.c, 10, 2)
		end,
	}),
}

-- gestos de maestro: as mãos mandam, as espadas obedecem
local GUARD = P(14, 12, V(4, -14, 0), V(-2, 12, 0), V(56, 0, 24), 70, V(30, 0, -20), 60, { rw = V(-40, 0, 0), lw = V(-30, 0, 0) })
local Moves: { [string]: any } = {
	MuralhaAco = { Keys = { { 0.45, P(26, 8, V(-22, 0, 0), V(12, 0, 0), V(24, 0, 24), 20, V(24, 0, -24), 20) }, { 1, P(12, 10, V(6, 0, 0), V(-6, 0, 0), V(104, 0, 34), 86, V(104, 0, -34), 86), true }, { 1.6, P(12, 10, V(6, 0, 0), V(-6, 0, 0), V(104, 0, 34), 86, V(104, 0, -34), 86) } } }, -- sobe as duas mãos: as espadas nascem do chão em volta
	ChuvaAco = { Keys = { { 0.6, P(16, 12, V(8, 20, 0), V(-8, -16, 0), V(170, 0, 20), 20, V(20, 0, -30), 60) }, { 1, P(26, 28, V(-14, -20, 0), V(6, 18, 0), V(90, 0, 6), 0, V(-30, 0, -40), 30, { rw = V(50, 0, 0), ahead = 0.3 }), true }, { 1.5, P(24, 26, V(-10, -16, 0), V(4, 14, 0), V(84, 0, 8), 8, V(-20, 0, -36), 36, { ahead = 0.2 }) }, { 1.8, GUARD } } },
	PonteAco = { Legs = true, Keys = { { 0.2, P(34, 36, V(-6, 70, 0), V(2, -60, 0), V(80, 0, 80), 6, V(80, 0, -80), 6) }, { 0.9, P(40, 40, V(-12, 74, 0), V(6, -64, 0), V(90, 0, 86), 4, V(70, 0, -86), 4) }, { 1, P(30, 36, V(-20, -30, 0), V(12, 26, 0), V(100, 0, 0), 0, V(-30, 0, -70), 8, { ahead = 0.5 }), true }, { 1.5, GUARD } } },
	RosaAco = { Legs = true, Shake = 1, Keys = { { 0.7, D(24, 8, V(-14, 0, 0), V(16, 0, 0), V(50, 70, 0), 100, 30) }, { 1, D(10, 10, V(12, 0, 0), V(-14, 0, 0), V(80, 0, 90), 4, -40, { up = 0.2 }), true }, { 1.8, D(12, 10, V(8, 0, 0), V(-10, 0, 0), V(84, 0, 84), 10, -40, { up = 0.1 }) } } },
	TronoLaminas = { Legs = true, Shake = 1.8, Keys = { { 0.35, P(14, 12, V(8, 0, 0), V(-12, 0, 0), V(120, 0, 30), 50, V(20, 0, -20), 40) }, { 0.92, P(10, 12, V(18, 0, 0), V(-26, 0, 0), V(184, 0, 4), 4, V(20, 0, -34), 20, { up = 0.2, rw = V(-40, 0, 0) }) }, { 1, P(44, 28, V(-40, 0, 0), V(24, 0, 0), V(44, 0, 6), 0, V(-40, 0, -50), 10, { ahead = 0.4 }), true }, { 1.9, P(40, 26, V(-34, 0, 0), V(20, 0, 0), V(40, 0, 10), 8, V(-34, 0, -46), 16, { ahead = 0.3 }) } } },
}
Moves.Salva, Moves.CavalgadaAco, Moves.JuizoAco, Moves.EspiralLaminas = Moves.ChuvaAco, Moves.PonteAco, Moves.TronoLaminas, Moves.ChuvaAco

local function sword(at: CFrame, size: number, time: number, path: (t: number) -> CFrame, color: Color3)
	K.swarm({ n = 1, mesh = "Lamina", size = size, color = color, life = time, matte = true, trail = 0.6, glow = AMBER, scale = function(t) return K.show(t, 0.08, 0.7) end, at = function(_, t) return at * path(t) end })
end
local Luta: any = {
	Guard = GUARD, Sound = "Lamina", Limbs = {},
	Cuts = {
		{ { 0.16, P(16, 14, V(4, 36, 0), V(-2, -30, 0), V(80, 70, 0), 90, V(20, 0, -20), 60) }, { 0.4, P(22, 24, V(-8, -40, 0), V(4, 34, 0), V(90, -40, 50), 6, V(-20, 0, -30), 40, { rw = V(-30, 0, 0), ahead = 0.2 }), true }, { 1, P(18, 18, V(-2, -30, 0), V(0, 26, 0), V(76, -30, 50), 24, V(0, 0, -26), 50, { ahead = 0.1 }) } },
		{ { 0.16, P(16, 14, V(4, -36, 0), V(-2, 30, 0), V(30, 0, 30), 60, V(80, -70, 0), 90) }, { 0.4, P(22, -24, V(-8, 40, 0), V(4, -34, 0), V(-20, 0, 30), 40, V(90, 40, -50), 6, { lw = V(-30, 0, 0), ahead = 0.2 }), true }, { 1, P(18, -18, V(-2, 30, 0), V(0, -26, 0), V(0, 0, 26), 50, V(76, 30, -50), 24, { ahead = 0.1 }) } },
		{ { 0.18, D(18, 12, V(12, 0, 0), V(-10, 0, 0), V(70, 50, 0), 110, 0) }, { 0.42, D(28, 26, V(-18, 0, 0), V(8, 0, 0), V(94, 0, 8), 2, 60, { ahead = 0.4 }), true }, { 1, D(24, 22, V(-12, 0, 0), V(4, 0, 0), V(86, 0, 12), 14, 60, { ahead = 0.3 }) } },
		{ { 0.2, P(38, 18, V(-26, -20, 0), V(18, 16, 0), V(20, 0, 20), 30, V(-20, 0, -20), 30) }, { 0.44, P(8, 20, V(18, 10, 0), V(-20, -8, 0), V(182, 0, 6), 6, V(-20, 0, -50), 10, { up = 0.4 }), true }, { 1, P(14, 18, V(12, 8, 0), V(-14, -6, 0), V(168, 0, 12), 20, V(-14, 0, -40), 20, { up = 0.15 }) } },
	},
	Flurry = { P(20, 22, V(-8, -24, 0), V(4, 20, 0), V(92, -20, 20), 10, V(40, 0, -30), 80, { rw = V(40, 0, 0), ahead = 0.2 }), P(20, -22, V(-8, 24, 0), V(4, -20, 0), V(40, 0, 30), 80, V(92, 20, -20), 10, { lw = V(40, 0, 0), ahead = 0.2 }), P(20, 22, V(-4, -30, 0), V(2, 24, 0), V(130, -10, 20), 16, V(30, 0, -30), 70, { ahead = 0.2 }), P(20, -22, V(-4, 30, 0), V(2, -24, 0), V(30, 0, 30), 70, V(130, 10, -20), 16, { ahead = 0.2 }) },
	Final = {
		{ 0.3, D(44, 12, V(-32, 0, 0), V(20, 0, 0), V(40, 30, 0), 80, 0) }, { 0.72, D(14, 0, V(18, 0, 0), V(-16, 0, 0), V(176, 0, 20), 8, -30, { up = 3.6, rh = V(30, 0, 4), rk = 70, lh = V(0, 0, -4), lk = 40 }) },
		{ 1, D(46, 24, V(-44, 0, 0), V(28, 0, 0), V(50, 0, 10), 2, 50, { ahead = 0.4 }), true }, { 1.55, D(40, 22, V(-34, 0, 0), V(20, 0, 0), V(46, 0, 14), 12, 50, { ahead = 0.3 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, color)
			local at = K.aim(here + dir * 1.2 + V(0, 0.8, 0), dir)
			if step == 3 then -- duas estocadas juntas
				for i = -1, 1, 2 do sword(at, 1.9, 0.36, function(t) return CF(i * (1.8 - t), 0.4, 1 - 7 * K.out(t)) end, if i < 0 then PALE else STEEL) end
				Formas.thrust(here + dir * 2 + V(0, 0.8, 0), dir, 8, 0.5, color, 0.2)
				return
			end
			local tilt = ({ 0, 0, 0, 0, 84 })[step] or 0
			local way = if step == 2 then -1 else 1
			sword(at, 2.3, 0.36, function(t) return ANG(0, 0, rad(tilt + (if step == 1 then 14 elseif step == 2 then -14 else 0))) * ANG(0, way * (1.5 - 3 * K.out(math.min(1, t * 1.5))), 0) * CF(0, 0, -3.6) end, if step == 5 then AMBER else STEEL)
			kit.slash(K.aim(here + dir * 2.6 + V(0, 0.8, 0), dir) * ANG(0, rad(90), 0) * ANG(rad(tilt), 0, 0), color, if step == 5 then 5 else 4.2, 0.45, 0.28)
		end,
		flurry = function(here, dir, n, color)
			local off = CF(cos(n * 2.4) * 1.7, 0.8 + sin(n * 2.4) * 1.3, 0)
			sword(K.aim(here, dir), 1.8, 0.26, function(t) return off * CF(0, 0, 1 - 9 * K.out(t)) end, metal(n))
			Formas.thrust((K.aim(here, dir) * off).Position + dir * 2, dir, 7, 0.32, color, 0.15)
		end,
		final = function(center, ground, _dir, radius, color)
			for i = 0, 6 do planted(ground + (if i == 0 then Vector3.zero else K.polar(i / 6 * TAU, radius * 0.5)), if i == 0 then 5 else 2.8, 1.4, if i == 0 then ANG(0, 0.5, 0) else ANG(0, -i / 6 * TAU, 0) * ANG(rad(16), 0, 0), if i == 0 then PALE else metal(i), 14) end
			Formas.starburst(center, radius * 0.36, PALE, 0.18)
			kit.cracks(ground, radius * 0.7, color, 7, 1.6)
			kit.sparks(center, PALE, 18, 46)
		end,
	}),
}

-- ROUPA: casaco de gola alta, coroa de lâminas e um leque de espadas flutuando atrás das costas
local WINE, GOLD, NIGHT = Color3.fromRGB(104, 34, 48), Color3.fromRGB(222, 168, 72), Color3.fromRGB(46, 36, 52)
local function Traje(add: any)
	add("Torso", "Block", V(2.12, 2.04, 1.12), CF(0, 0, 0), WINE, Enum.Material.Fabric)
	add("Torso", "Block", V(0.56, 2.06, 1.16), CF(0, 0, 0), NIGHT, Enum.Material.Fabric)
	for _, x in ipairs({ -0.34, 0.34 }) do
		add("Torso", "Block", V(0.1, 2.08, 1.18), CF(x, 0, 0), GOLD, Enum.Material.Metal)
	end
	add("Torso", "Block", V(2.16, 0.22, 1.2), CF(0, -0.66, 0), GOLD, Enum.Material.Metal)
	add("Torso", "Block", V(2, 1.5, 0.12), CF(0, -1.4, 0.6) * ANG(rad(-8), 0, 0), WINE, Enum.Material.Fabric)
	add("Torso", "Block", V(1.7, 0.7, 0.14), CF(0, 1.16, 0.56) * ANG(rad(-12), 0, 0), WINE, Enum.Material.Fabric)
	for i = -3, 3 do -- leque de espadas nas costas
		add("Torso", "Lamina", V(1.5, 1.3, 1.25), CF(0, 0.7, 1.15 + math.abs(i) * 0.03) * ANG(0, 0, rad(-i * 24)) * CF(0, 1.5, 0) * UP, if i == 0 then PALE elseif i % 2 == 0 then AMBER else STEEL, Enum.Material.Metal, function(clock)
			return CF(0, 0, -math.sin(clock * 1.8 + i) * 0.12)
		end)
	end
	for i = -2, 2 do
		add("Head", "Lamina", V(1.1, 1, 0.3 - math.abs(i) * 0.03), CF(i * 0.24, 0.66 - math.abs(i) * 0.05, -0.36 + math.abs(i) * 0.1) * ANG(0, 0, rad(-i * 14)) * UP, GOLD, Enum.Material.Metal)
	end
	add("Head", "Block", V(1.3, 0.16, 1.3), CF(0, 0.42, 0), GOLD, Enum.Material.Metal)
	for _, arm in ipairs({ "LeftArm", "RightArm" }) do
		add(arm, "Block", V(1.12, 0.44, 1.12), CF(0, 0.82, 0), GOLD, Enum.Material.Metal)
		add(arm, "Block", V(1.08, 1.1, 1.08), CF(0, 0.04, 0), WINE, Enum.Material.Fabric)
		add(arm, "Block", V(1.1, 0.16, 1.1), CF(0, -0.54, 0), GOLD, Enum.Material.Metal)
	end
end

return { Element = Element, Vfx = Vfx, Poses = Moves, Luta = Luta, Traje = Traje }
