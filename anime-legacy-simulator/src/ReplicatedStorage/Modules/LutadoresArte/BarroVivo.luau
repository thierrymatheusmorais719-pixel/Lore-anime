--!strict
-- BarroVivo (ModuleScript) — ReplicatedStorage > Modules > LutadoresArte
-- Desenho do Barro Vivo: braços que esticam de verdade (do ombro ao punho), punhos gigantes e placas que racham. Só no CLIENTE.

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P, D = Poses.P, Poses.D
local rad, sin, cos = math.rad, math.sin, math.cos
local CLAY, DARK, CREAM = Color3.fromRGB(214, 116, 74), Color3.fromRGB(146, 70, 48), Color3.fromRGB(255, 214, 160)
local function earth(i: number): Color3
	return if i % 3 == 0 then CREAM elseif i % 3 == 1 then CLAY else DARK
end

-- braço que estica: gomos do ombro (`from`) até o punho; `reach` dá a distância em cada momento (t de 0 a 1)
local function stretch(from: (t: number) -> CFrame, life: number, width: number, reach: (t: number) -> number, wave: number?)
	local n = 7
	local list: { K.Piece } = {}
	for i = 1, n do
		list[i] = K.piece("Braco", from(0), V(0.05, 0.05, 0.05), if i % 2 == 0 then DARK else CLAY, life + 0.2, true)
	end
	local fist = K.piece("Punho", from(0), V(0.05, 0.05, 0.05), CLAY, life + 0.2, true)
	task.spawn(function()
		Formas.animate(life, function(t)
			local base, d = from(t), math.max(0.3, reach(t))
			local thick = math.min(1, t * 8) * (if t > 0.88 then math.max(0.02, 1 - (t - 0.88) / 0.12) else 1)
			for i, seg in ipairs(list) do
				local u = (i - 0.5) / n
				local bow = sin(u * 9 + t * 20) * (wave or 0.25) * width * (1 - t)
				seg.move(base * CF(bow, bow * 0.6, -d * u), V(width * (0.62 + 0.3 * u) * thick, width * (0.62 + 0.3 * u) * thick, d / n * 1.12))
			end
			fist.move(base * CF(0, 0, -d - width * 0.5), V(1, 1, 1) * width * 0.95 * thick)
		end)
		for _, seg in ipairs(list) do seg.part:Destroy() end
		fist.part:Destroy()
	end)
end
local function punchOut(peak: number, dist: number): (t: number) -> number -- vai até `peak` da vida e volta como elástico
	return function(t)
		return if t < peak then dist * K.out(t / peak) else dist * (1 - ((t - peak) / (1 - peak)) ^ 2)
	end
end
local function chunks(p: Vector3, size: number, n: number, up: number)
	K.loose(p, { mesh = "Punho", n = n, size = size * 0.11, spread = size, up = up, life = 1.1, color = earth, drop = up * 2 + 4 })
	kit.debris(K.floor(p), size * 0.3, math.ceil(n * 0.7), up * 6, 0.7)
end
-- impacto: estrela de choque, anel e lascas
local function smack(p: Vector3, ground: Vector3, size: number, c: Color3)
	Formas.starburst(p, size * 0.34, CREAM, 0.16)
	kit.ring(CF(p) * ANG(rad(90), 0, 0), c, size * 0.2, size * 0.8, 0.25, size * 0.12)
	chunks(p, size * 0.8, 6, 3)
	if p.Y - ground.Y < size then
		kit.dust(ground, size * 0.6, kit.soil(ground).color)
		kit.cracks(ground, size * 0.5, c, 5, 1.2)
	end
end

local Element: K.Element = {
	trail = function(host, size, c, hot)
		return { kit.emitter(kit.at(host), kit.TEX.glow, hot, { Rate = 26, Lifetime = NumberRange.new(0.2, 0.4), Speed = NumberRange.new(1, 5), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.3, 1, 0), Color = ColorSequence.new(hot, c), Acceleration = V(0, -14, 0) }) }
	end,
	charge = function(p, size, time, _c, _hot)
		K.swarm({ n = K.many(10), mesh = "Punho", size = size * 0.09, color = earth, life = time + 0.04, matte = true, at = function(i, t)
			local q = i * 2.4 + t * 6
			return CF(p + K.polar(q, size * (1.1 - t), (t - 0.6) * size * 0.5 + sin(i) * 0.6)) * ANG(q, i, t * 4)
		end, scale = function(t) return K.show(t, 0.3, 0.92) end })
	end,
	impact = function(p, ground, size, c, _hot) smack(p, ground, size, c) end,
	path = function(ground, _dir, size, _k, c, _hot)
		kit.cracks(ground, size * 0.45, c, 4, 1)
		kit.rocks(ground, size * 0.3, 4, 0.7)
	end,
}

local function reachOut(arms: { number }, width: number): K.Draw
	return K.lane({
		cast = function(s, _, _, time) Element.charge(s.pos + V(0, 0.6, 0), 3.4, time, s.c, s.hot) end,
		launch = function(s, _, _, time)
			local dist = s.ability.Range
			local home = K.aim(s.pos + V(0, 0.7, 0), s.dir)
			for i, x in ipairs(arms) do
				local life = time + 0.42
				stretch(function() return home * CF(x, 0, -0.8) * ANG(0, 0, i * 2) end, life, width, punchOut(time / life, dist))
			end
			kit.ring(home * CF(0, 0, -2), CREAM, 1, 4, 0.26, 0.5)
		end,
		step = function(_, ground, _, w) kit.dust(ground, w * 0.35, kit.soil(ground).color) end,
		finish = function(s, goal, ground, w) smack(goal, ground, w * 1.1, s.c); kit.groundRing(ground, s.hot, w, 0.35, 0.8) end,
	})
end

local Vfx: { [string]: K.Draw } = {
	SocoEsticado = reachOut({ 0.9 }, 2.6),
	SocoDuplo = reachOut({ -1.7, 1.7 }, 3.4),
	Estilingue = K.dash({
		ghosts = CLAY,
		leave = function(s, ground) kit.groundRing(ground, s.c, 7, 0.35, 0.7); kit.rocks(ground, 3, 6, 0.8); kit.dust(ground, 5, kit.soil(ground).color) end,
		ride = function(s, along, time)
			for _, x in ipairs({ -1.2, 1.2 }) do -- as mãos chegam antes e puxam o corpo
				local goal = along(1).Position
				stretch(function(t) return along(math.min(1, t * 1.1)) * CF(x, 0.6, -0.6) end, time + 0.16, 1.7, function(t) return math.max(1, (goal - along(math.min(1, t * 1.1)).Position).Magnitude + 2) end, 0.1)
			end
		end,
		step = function(s, ground, i) if i % 2 == 0 then Element.path(ground, s.dir, 6, 1, s.c, s.hot) end end,
		arrive = function(s, goal, ground) smack(goal, ground, 11, s.c); kit.groundRing(ground, s.hot, 10, 0.35, 0.9) end,
	}),
	BolaBarro = K.dash({
		ghosts = DARK,
		leave = function(s, ground) kit.groundRing(ground, s.c, 8, 0.35, 0.8); chunks(s.pos, 5, 8, 4) end,
		ride = function(s, along, time)
			local far = s.ability.Range
			K.swarm({ n = 9, mesh = "Punho", size = 2.5, color = earth, life = time + 0.1, matte = true, at = function(i, t) -- punhos enrolados formam a bola que rola
				local q = i * 2.4
				local y = 1 - 2 * (i - 0.5) / 9
				local r = math.sqrt(1 - y * y)
				return along(math.min(1, t * 1.05)) * CF(0, -0.4, 0) * ANG(-t * far / 3, 0, 0) * K.aim(V(cos(q) * r, y, sin(q) * r) * 1.7, V(cos(q) * r, y, sin(q) * r))
			end })
		end,
		step = function(_, ground, _) kit.cracks(ground, 4, CLAY, 4, 1.4); kit.rocks(ground, 2.6, 4, 0.9); kit.dust(ground, 4, kit.soil(ground).color) end,
		arrive = function(s, goal, ground) smack(goal, ground, 14, s.c); chunks(goal, 9, 14, 6); kit.groundRing(ground, s.hot, 12, 0.4, 1.1) end,
	}),
	ChuvaPunhos = K.strikes({
		cast = function(s, ground, radius, total)
			for _, x in ipairs({ -1.2, 1.2 }) do -- os dois braços sobem e somem no alto
				stretch(function() return K.aim(s.pos + K.side(s.dir) * x + V(0, 1, 0), V(0, 1, 0.01)) end, total, 1.7, function(t) return 28 * math.min(1, t * 5) end, 0.5)
			end
			kit.cracks(ground, radius * 0.6, s.c, 8, total)
		end,
		fall = function(s, ground)
			local lean = K.aim(ground + V(rand(-6, 6), 26, rand(-6, 6)), V(0, -1, 0))
			local home = K.aim(lean.Position, ground - lean.Position)
			stretch(function() return home end, 0.5, 3.6, punchOut(0.24, 24.5), 0.1)
			task.wait(0.12)
			smack(ground + V(0, 1, 0), ground, 7, s.c)
			kit.groundRing(ground, s.hot, 6, 0.28, 0.7)
		end,
	}),
	MaoMontanha = K.burst({
		cast = function(s, ground, radius, time)
			local behind = K.floor(s.pos - s.dir * 9)
			local up = K.aim(behind, V(0, 1, 0.001)) * ANG(0, 0, math.atan2(-s.dir.X, -s.dir.Z))
			stretch(function() return up end, time + 0.1, 8, function(t) return 25 * K.rise(math.min(1, t * 1.6)) end, 0.06) -- o braço nasce da terra
			kit.cracks(behind, 9, s.c, 10, time + 1)
			for i = 1, 5 do task.delay(time * i / 7, function() kit.rocks(behind, 7, 7, 1.3); kit.dust(behind, 7, kit.soil(behind).color) end) end
			kit.cracks(ground, radius * 0.6, s.c, 7, time)
		end,
		hit = function(s, ground, radius)
			local top = K.floor(s.pos - s.dir * 9) + V(0, 25, 0)
			local home = K.aim(top, ground + V(0, 3, 0) - top)
			local far = (ground - top).Magnitude
			stretch(function() return home end, 1.1, 9.5, function(t) return (far - 6) * (0.72 + 0.28 * math.min(1, t * 9)) end, 0.02)
			smack(ground + V(0, 3, 0), ground, radius * 1.1, s.c)
			kit.flash(ground + V(0, 3, 0), CREAM, 4)
			kit.groundRing(ground, s.hot, radius * 1.2, 0.5, 1.8)
			kit.cracks(ground, radius * 0.95, s.c, 13, 2.6)
			kit.debris(ground, radius * 0.6, 20, 56, 1.5)
			kit.rocks(ground, radius * 0.55, 16, 2.2)
			chunks(ground + V(0, 2, 0), radius * 0.9, 16, 9)
			kit.dust(ground, radius, kit.soil(ground).color)
		end,
	}),
	CascaDura = K.guard({
		faces = true,
		ring = {
			{ mesh = "Punho", n = 8, size = V(1.6, 2, 0.7), matte = true, color = earth, at = function(i, n, _, clock) local q = i / n * TAU + clock * 0.35; return CF(K.polar(q, 3, -0.4 + (i % 2) * 0.8)) * ANG(0, -q + math.pi / 2, 0) end },
			{ mesh = "Punho", n = 5, size = V(1.4, 1.5, 0.6), matte = true, color = function(i) return earth(i + 1) end, at = function(i, n, _, clock) local q = i / n * TAU - clock * 0.35; return CF(K.polar(q, 2.2, 2.6)) * ANG(0, -q + math.pi / 2, 0) * ANG(rad(-40), 0, 0) end },
		},
		start = function(s, ground) kit.groundRing(ground, s.c, 7, 0.4, 0.8); kit.rocks(ground, 4, 8, 0.9); kit.dust(ground, 5, kit.soil(ground).color) end,
		broken = function(s, ground, radius)
			smack(s.pos, ground, radius, s.c)
			chunks(s.pos, radius * 0.9, 18, 8)
			kit.groundRing(ground, s.hot, radius, 0.4, 1.2)
		end,
	}),
	RajadaSemFim = K.cone({
		cast = function(s, time)
			for i = -2, 2 do stretch(function() return K.aim(s.pos + V(0, 0.8, 0), s.dir) * ANG(0, rad(180 + i * 24), 0) * CF(0, 0, -1) end, time + 0.05, 1.5, function(t) return 5 * K.out(t) end, 0.3) end
		end,
		blow = function(s, mouth, open)
			local far = s.ability.Range
			for i = 1, K.many(18) do
				task.delay((i - 1) * 0.022, function()
					local a, b = rand(-open, open) * 0.85, rand(-0.1, 0.2)
					local home = K.aim(mouth, s.dir) * ANG(0, a, 0) * ANG(b, 0, 0)
					stretch(function() return home end, 0.34, rand(1.8, 2.8), punchOut(0.4, far * rand(0.65, 0.95)), 0.1)
					task.wait(0.13)
					local p = (home * CF(0, 0, -far * 0.85)).Position
					if i % 3 == 0 then smack(p, K.floor(p), 6, s.c) else Formas.starburst(p, 3, CREAM, 0.16) end
				end)
			end
			local ground = K.floor(mouth + s.dir * far * 0.5)
			kit.dust(ground, far * 0.4, kit.soil(ground).color)
			kit.cracks(K.floor(s.pos), 7, s.c, 8, 1.6)
		end,
	}),
	Colosso = K.lane({
		cast = function(s, ground, width, time)
			local home = K.aim(s.pos + V(0, 5, 0) + s.dir * -2, s.dir)
			stretch(function(t) return home * CF(0, 0, 4 * t) end, time + 0.05, width * 0.5, function(t) return 2 + 3 * K.rise(t) end, 0.02) -- o punho incha
			kit.cracks(ground, 11, s.c, 11, time + 1)
			for i = 1, 4 do task.delay(time * i / 5, function() kit.rocks(ground, 8, 7, 1.2); chunks(s.pos + V(0, 5, 0), 7, 5, 3) end) end
		end,
		launch = function(s, _, width, time)
			local home = K.aim(s.pos + V(0, 5, 0), s.dir)
			local life = time + 0.7
			stretch(function() return home end, life, width * 0.68, punchOut(time / life, s.ability.Range), 0.02)
			for i = 0, 2 do kit.ring(home * CF(0, 0, -4 - i * 5), CREAM, 4, 12 + i * 3, 0.4 + i * 0.08, 1.2) end
		end,
		step = function(s, ground, _, width)
			kit.cracks(ground, width * 0.55, s.c, 6, 2)
			kit.debris(ground, width * 0.5, 5, 38, 1.2)
			kit.dust(ground, width * 0.6, kit.soil(ground).color)
		end,
		finish = function(s, goal, ground, width)
			smack(goal + V(0, 3, 0), ground, width * 1.5, s.c)
			chunks(goal + V(0, 4, 0), width * 1.2, 18, 10)
			kit.groundRing(ground, s.hot, width * 1.8, 0.5, 1.8)
			kit.rocks(ground, width * 0.8, 14, 2.2)
		end,
	}),
}

local GUARD = P(40, 24, V(-14, -16, 0), V(8, 12, 0), V(60, 0, 26), 90, V(68, 0, -26), 96)
local Moves: { [string]: any } = {
	CascaDura = { Keys = { { 0.45, P(20, 0, V(-10, 0, 0), V(4, 0, 0), V(120, 0, 40), 40, V(120, 0, -40), 40) }, { 1, P(38, 0, V(-20, 0, 0), V(20, 0, 0), V(44, 0, 30), 30, V(44, 0, -30), 30), true }, { 1.6, P(38, 0, V(-20, 0, 0), V(20, 0, 0), V(44, 0, 30), 30, V(44, 0, -30), 30) } } }, -- base larga e baixa, com o peso todo nos pés
	SocoEsticado = { Keys = { { 0.75, P(42, 26, V(-6, -60, 0), V(2, 50, 0), V(-20, 0, 50), 100, V(80, 0, -10), 40) }, { 1, P(40, 38, V(-30, 50, 0), V(18, -42, 0), V(94, 0, 0), 0, V(-30, 0, -40), 70, { ahead = 0.6 }), true }, { 1.3, P(40, 36, V(-28, 46, 0), V(16, -38, 0), V(92, 0, 0), 0, V(-30, 0, -40), 74, { ahead = 0.6 }) }, { 1.7, GUARD } } },
	SocoDuplo = { Keys = { { 0.75, D(42, 22, V(4, 0, 0), V(-4, 0, 0), V(-20, 0, 60), 110, 40) }, { 1, D(42, 34, V(-34, 0, 0), V(24, 0, 0), V(94, 0, 4), 0, 60, { ahead = 0.6 }), true }, { 1.3, D(42, 32, V(-30, 0, 0), V(20, 0, 0), V(92, 0, 4), 0, 60, { ahead = 0.6 }) }, { 1.7, GUARD } } },
	Estilingue = { Legs = true, Keys = { { 0.2, D(56, 28, V(-30, 0, 0), V(30, 0, 0), V(120, 0, 10), 2, 0) }, { 0.9, D(36, 20, V(-60, 0, 0), V(54, 0, 0), V(150, 0, 8), 2, 0, { up = 0.4 }) }, { 1, P(40, 38, V(-34, 40, 0), V(24, -34, 0), V(94, 0, 0), 0, V(-30, 0, -40), 70, { ahead = 0.7 }), true }, { 1.5, GUARD } } },
	BolaBarro = { Legs = true, Keys = { { 0.2, D(80, 0, V(-60, 0, 0), V(-40, 0, 0), V(70, 40, 0), 120, 0) }, { 0.9, D(100, 0, V(-70, 0, 0), V(-40, 0, 0), V(80, 40, 0), 130, 0, { up = 0.3 }) }, { 1, D(30, 24, V(-10, 0, 0), V(4, 0, 0), V(40, 0, 70), 10, -30), true }, { 1.5, GUARD } } },
	ChuvaPunhos = { Legs = true, Shake = 1, Keys = { { 0.7, D(48, 12, V(-20, 0, 0), V(14, 0, 0), V(30, 0, 40), 80, 40) }, { 1, D(20, 16, V(14, 0, 0), V(-26, 0, 0), V(176, 0, 10), 2, 0, { up = 0.2 }), true }, { 2, D(20, 16, V(12, 0, 0), V(-24, 0, 0), V(172, 0, 12), 6, 0) } } },
	MaoMontanha = { Legs = true, Shake = 2, Keys = { { 0.4, P(50, 20, V(-30, 0, 0), V(20, 0, 0), V(20, 0, 30), 40, V(60, 0, -30), 90) }, { 0.92, P(22, 20, V(14, -20, 0), V(-22, 16, 0), V(180, 0, 10), 10, V(40, 0, -30), 60) }, { 1, P(58, 30, V(-54, 16, 0), V(34, -12, 0), V(56, 0, 6), 0, V(-30, 0, -50), 30, { ahead = 0.5 }), true }, { 2, P(54, 28, V(-48, 14, 0), V(30, -10, 0), V(52, 0, 10), 8, V(-24, 0, -46), 36, { ahead = 0.4 }) } } },
	RajadaSemFim = { Shake = 1.4, Keys = { { 0.75, D(42, 22, V(4, 0, 0), V(-4, 0, 0), V(-20, 0, 60), 110, 40) }, { 1, P(42, 36, V(-26, -36, 0), V(14, 30, 0), V(-10, 0, 40), 110, V(94, 0, 0), 0, { ahead = 0.4 }), true }, { 1.1, P(42, 36, V(-26, 36, 0), V(14, -30, 0), V(94, 0, 0), 0, V(-10, 0, -40), 110, { ahead = 0.4 }), true }, { 1.2, P(42, 36, V(-26, -36, 0), V(14, 30, 0), V(-10, 0, 40), 110, V(94, 0, 0), 0, { ahead = 0.4 }), true }, { 1.3, P(42, 36, V(-26, 36, 0), V(14, -30, 0), V(94, 0, 0), 0, V(-10, 0, -40), 110, { ahead = 0.4 }), true }, { 1.7, GUARD } } },
	Colosso = { Legs = true, Shake = 2, Keys = { { 0.5, P(50, 24, V(-14, -50, 0), V(6, 44, 0), V(-40, 0, 40), 60, V(80, 0, -10), 50) }, { 0.93, P(54, 26, V(-10, -70, 0), V(4, 58, 0), V(-56, 0, 50), 90, V(90, 0, -10), 30) }, { 1, P(48, 44, V(-40, 54, 0), V(26, -46, 0), V(94, 0, 0), 0, V(-40, 0, -40), 60, { ahead = 0.8 }), true }, { 2, P(46, 42, V(-36, 50, 0), V(22, -42, 0), V(92, 0, 0), 0, V(-36, 0, -40), 64, { ahead = 0.7 }) } } },
}

-- LUTA: socos largos que esticam, martelada, dez socos trocados, gancho e as duas mãos juntas no chão
local Luta: any = {
	Guard = GUARD, Sound = "Chute", Limbs = { { "RightHand" }, { "LeftHand" }, { "RightHand", "LeftHand" }, nil, { "RightHand" }, { "RightHand", "LeftHand" } },
	Cuts = {
		{ { 0.18, P(42, 22, V(-6, -50, 0), V(2, 42, 0), V(-10, 0, 60), 100, V(70, 0, -20), 90) }, { 0.4, P(40, 36, V(-26, 46, 0), V(14, -38, 0), V(94, 0, 0), 0, V(20, 0, -30), 110, { ahead = 0.5 }), true }, { 1, P(40, 30, V(-20, 34, 0), V(10, -28, 0), V(84, 0, 6), 16, V(30, 0, -30), 106, { ahead = 0.3 }) } },
		{ { 0.18, P(42, -22, V(-6, 50, 0), V(2, -42, 0), V(70, 0, 20), 90, V(-10, 0, -60), 100) }, { 0.4, P(40, -36, V(-26, -46, 0), V(14, 38, 0), V(20, 0, 30), 110, V(94, 0, 0), 0, { ahead = 0.5 }), true }, { 1, P(40, -30, V(-20, -34, 0), V(10, 28, 0), V(30, 0, 30), 106, V(84, 0, -6), 16, { ahead = 0.3 }) } },
		{ { 0.2, D(24, 16, V(14, 0, 0), V(-16, 0, 0), V(176, 0, 10), 40, 30) }, { 0.42, D(50, 26, V(-40, 0, 0), V(24, 0, 0), V(70, 0, 4), 4, 30, { ahead = 0.4 }), true }, { 1, D(46, 24, V(-32, 0, 0), V(18, 0, 0), V(64, 0, 8), 14, 30, { ahead = 0.3 }) } },
		{ { 0.22, P(58, 18, V(-36, -40, 0), V(24, 34, 0), V(-30, 0, 30), 30, V(60, 0, -20), 90) }, { 0.44, P(14, 24, V(18, 34, 0), V(-20, -28, 0), V(172, 0, 4), 10, V(10, 0, -40), 80, { up = 0.6, ahead = 0.3 }), true }, { 1, P(24, 22, V(10, 26, 0), V(-12, -22, 0), V(158, 0, 8), 26, V(16, 0, -38), 84, { up = 0.2, ahead = 0.3 }) } },
	},
	Flurry = { P(42, 36, V(-26, -36, 0), V(14, 30, 0), V(-10, 0, 40), 110, V(94, 0, 0), 0, { ahead = 0.4 }), P(42, 36, V(-26, 36, 0), V(14, -30, 0), V(94, 0, 0), 0, V(-10, 0, -40), 110, { ahead = 0.4 }) },
	Final = {
		{ 0.3, D(60, 14, V(-40, 0, 0), V(24, 0, 0), V(-30, 0, 30), 30, 0) }, { 0.72, D(30, 0, V(20, 0, 0), V(-16, 0, 0), V(180, 0, 6), 20, 0, { up = 3.4, rh = V(30, 0, 6), rk = 90, lh = V(30, 0, -6), lk = 90 }) },
		{ 1, D(64, 24, V(-62, 0, 0), V(40, 0, 0), V(62, 0, 6), 2, 40, { ahead = 0.6 }), true }, { 1.55, D(56, 24, V(-48, 0, 0), V(30, 0, 0), V(58, 0, 10), 14, 40, { ahead = 0.5 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, color)
			local arms = if step == 3 then { -0.9, 0.9 } elseif step == 2 then { -0.9 } else { 0.9 }
			local tilt = if step == 5 then 58 elseif step == 3 then -20 else 0
			for _, x in ipairs(arms) do
				local home = K.aim(here + V(0, 0.8, 0), dir) * CF(x, 0, -0.6) * ANG(rad(tilt), 0, 0)
				stretch(function() return home end, 0.3, if step >= 3 then 2 else 1.6, punchOut(0.3, if step >= 3 then 6 else 5), 0.1)
			end
			local goal = here + dir * 6 + V(0, if step == 5 then 6 elseif step == 3 then -1 else 0.8, 0)
			Formas.starburst(goal, if step >= 3 then 3 else 2.4, CREAM, 0.16)
			kit.ring(K.aim(goal, dir) * ANG(rad(90), 0, 0), color, 0.6, 2.8, 0.22, 0.4)
		end,
		flurry = function(here, dir, n, _color)
			local home = K.aim(here + V(0, rand(0.2, 1.4), 0), dir) * CF(if n % 2 == 0 then 0.9 else -0.9, 0, -0.4) * ANG(rand(-0.08, 0.08), rand(-0.1, 0.1), 0)
			stretch(function() return home end, 0.22, 1.5, punchOut(0.35, rand(5, 7)), 0.1)
			Formas.starburst((home * CF(0, 0, -7)).Position, 2.2, CREAM, 0.14)
		end,
		final = function(center, ground, dir, radius, color)
			for _, x in ipairs({ -1.6, 1.6 }) do
				local home = K.aim(center + K.side(dir) * x + V(0, 9, 0) - dir * 3, V(0, -1, 0) + dir * 0.3)
				stretch(function() return home end, 0.45, 3.4, punchOut(0.2, 8), 0.05)
			end
			smack(center, ground, radius * 0.8, color)
			kit.rocks(ground, radius * 0.5, 9, 1.2)
			chunks(center, radius * 0.7, 8, 5)
		end,
	}),
}

-- ROUPA: corpo de barro com placas rachadas, punhos grandes e um laço no pescoço
local TEAL, ROPE = Color3.fromRGB(44, 92, 96), Color3.fromRGB(226, 196, 140)
local function Traje(add: any)
	add("Torso", "Block", V(2.08, 0.9, 1.08), CF(0, -0.58, 0), TEAL, Enum.Material.Fabric)
	add("Torso", "Block", V(2.14, 0.24, 1.14), CF(0, -0.36, 0), ROPE, Enum.Material.Fabric)
	add("Torso", "Block", V(0.4, 1.1, 0.1), CF(0.5, -0.96, -0.6) * ANG(0, 0, rad(8)), ROPE, Enum.Material.Fabric)
	for i, at in ipairs({ CF(-0.5, 0.44, -0.44), CF(0.5, 0.44, -0.44) }) do -- peitoral de barro
		add("Torso", "Punho", V(1.1, 1, 0.36), at, if i == 1 then CLAY else DARK, Enum.Material.Slate)
	end
	add("Torso", "Punho", V(1.9, 1, 0.5), CF(0, 0.56, 0.5), CLAY, Enum.Material.Slate)
	for _, way in ipairs({ -1, 1 }) do
		local arm = if way < 0 then "LeftArm" else "RightArm"
		add(arm, "Punho", V(1, 0.7, 0.8), CF(way * 0.14, 0.92, 0) * ANG(rad(90), 0, 0), DARK, Enum.Material.Slate)
		add(arm, "Block", V(1.1, 0.2, 1.1), CF(0, 0.12, 0), ROPE, Enum.Material.Fabric)
		add(arm, "Punho", V(1.12, 1.12, 0.9), CF(0, -0.92, 0) * ANG(rad(-90), 0, 0), CLAY, Enum.Material.Slate)
		add(if way < 0 then "LeftLeg" else "RightLeg", "Block", V(1.08, 0.24, 1.08), CF(0, -0.2, 0), ROPE, Enum.Material.Fabric)
		add(if way < 0 then "LeftLeg" else "RightLeg", "Block", V(1.06, 1.1, 1.06), CF(0, 0.5, 0), TEAL, Enum.Material.Fabric)
		add("Head", "Punho", V(0.3, 0.3, 0.24), CF(way * 0.62, 0, 0.05), DARK, Enum.Material.Slate)
	end
	for i = -1, 1 do -- topete de barro
		add("Head", "Gota", V(0.6, 0.6, 0.5 - math.abs(i) * 0.12), CF(i * 0.3, 0.62, 0.1) * ANG(rad(-60), 0, rad(-i * 20)), if i == 0 then CREAM else CLAY, Enum.Material.Slate)
	end
end

return { Element = Element, Vfx = Vfx, Poses = Moves, Luta = Luta, Traje = Traje }
