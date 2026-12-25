--!strict
-- LanternaFesta (ModuleScript) — ReplicatedStorage > Modules > LutadoresArte
-- Desenho do Mestre das Lanternas: lanternas de papel, pavios e flores de fogos de artifício (nada de bola de fogo comum). Só no CLIENTE.

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P, D = Poses.P, Poses.D
local rad, sin, cos = math.rad, math.sin, math.cos
local RED, GOLD, CREAM, TEAL = Color3.fromRGB(255, 84, 58), Color3.fromRGB(255, 206, 92), Color3.fromRGB(255, 244, 210), Color3.fromRGB(84, 226, 208)
local FESTA = { RED, GOLD, TEAL, Color3.fromRGB(255, 130, 190) }
local function paper(i: number): Color3
	return if i % 3 == 0 then GOLD else RED
end

-- flor de fogos: riscos de luz que abrem em esfera, param e caem piscando
local function flower(p: Vector3, size: number, color: Color3, n: number, life: number?)
	local count = K.many(n)
	local dirs = table.create(count)
	for i = 1, count do
		local y = 1 - 2 * (i - 0.5) / count
		local r = math.sqrt(1 - y * y)
		dirs[i] = V(cos(i * 2.4) * r, y, sin(i * 2.4) * r)
	end
	K.swarm({ n = count, mesh = "Gota", size = function(_) return V(0.6, 0.6, 2.2) * size * 0.1 end, color = function(i) return if i % 4 == 0 then CREAM else color end, life = life or 0.75, trail = size * 0.05, glow = color, scale = function(t) return if t < 0.6 then 1 else 1 - (t - 0.6) / 0.4 end, at = function(i, t)
		local fall = V(0, -size * 0.45 * t * t, 0)
		return K.aim(p + dirs[i] * size * K.out(t) + fall, dirs[i] * (1 - t) + V(0, -t * 0.9, 0.001))
	end })
	kit.flash(p, color, size * 0.22)
	kit.sparks(p, GOLD, 8, size * 4)
end
local function lantern(at: (t: number) -> CFrame, size: number, life: number, color: Color3)
	K.swarm({ n = 1, mesh = "Lanterna", size = size, color = color, life = life, at = function(_, t) return at(t) end, scale = function(t) return math.min(1, 0.3 + t * 5) end })
end

local Element: K.Element = {
	trail = function(host, size, c, hot)
		return { kit.emitter(kit.at(host), kit.TEX.spark, hot, { Rate = 60, Lifetime = NumberRange.new(0.25, 0.6), Speed = NumberRange.new(2, 7), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.26, 1, 0), Color = ColorSequence.new(hot, c), Acceleration = V(0, -16, 0), LightEmission = 1 }) }
	end,
	charge = function(p, size, time, _c, _hot)
		K.swarm({ n = 5, mesh = "Lanterna", size = size * 0.16, color = paper, life = time + 0.05, at = function(i, t)
			local q = i / 5 * TAU + t * 5
			return CF(p + K.polar(q, size * (1 - t * 0.5), sin(t * 6 + i) * 0.4)) * ANG(sin(q) * 0.2, q, 0)
		end, scale = function(t) return K.show(t, 0.3, 0.92) end })
	end,
	impact = function(p, ground, size, _c, _hot)
		flower(p, size * 0.8, FESTA[math.random(#FESTA)], 14, 0.55)
		if p.Y - ground.Y < size then kit.scorch(ground, size * 0.4, 2) end
	end,
	path = function(ground, _dir, size, _k, c, hot)
		kit.tongue(ground, rand(1.6, 2.8), V(rand(-0.4, 0.4), 0, rand(-0.4, 0.4)), c, hot, size * 0.12, 0.45)
		kit.sparks(ground, GOLD, 5, 16)
	end,
}

local function parade(per: number, size: number): K.Draw
	return K.bolts({ mesh = "Lanterna", size = size, per = per, color = paper, curve = function(i) return V(({ -7, 7, 0, -4, 4 })[(i - 1) % 5 + 1], ({ 3, 3, 6, 5, 5 })[(i - 1) % 5 + 1], 0) end,
		path = function(_, k, t) return CF(0, sin(t * 14 + k) * 0.5, (k - 1) * 2.4) * ANG(0, t * 5, sin(t * 10) * 0.16) end,
		hit = function(goal, ground, i)
			flower(goal, 7, FESTA[(i - 1) % 4 + 1], 20)
			kit.scorch(ground, 3, 2)
		end })
end
local function wheel(center: Vector3, radius: number, time: number, tilt: CFrame, arms: number, way: number) -- roda de fogos: braços que cospem faíscas
	K.swarm({ n = arms, mesh = "Lanterna", size = 1.25, color = paper, life = time, trail = 1.6, glow = GOLD, at = function(i, t)
		local q = i / arms * TAU + way * t * time * 9
		return CF(center) * tilt * CF(K.polar(q, radius * (0.3 + 0.7 * K.out(math.min(1, t * 4))))) * ANG(0, -q, 0)
	end })
	for i = 1, math.floor(time * 16) do
		task.delay(i / 16, function()
			local q = way * (i / 16) * 9 + (i % arms) / arms * TAU
			local p = (CF(center) * tilt * CF(K.polar(q, radius))).Position
			kit.sparks(p, FESTA[i % 4 + 1], 7, 22)
		end)
	end
end

local Vfx: { [string]: K.Draw } = {
	LanternasGuia = parade(1, 1.8),
	CortejoLuz = parade(2, 1.8),
	SaltoRojao = K.dash({
		ghosts = GOLD,
		leave = function(s, ground)
			flower(s.pos - V(0, 1.6, 0), 6, GOLD, 16, 0.5)
			kit.puffs(ground + V(0, 1, 0), 3, 2.6, CREAM, Color3.fromRGB(150, 140, 136), 6, 0.9)
			kit.scorch(ground, 4, 3)
		end,
		ride = function(_, along, time)
			for k = 1, 8 do task.delay(time * k / 9, function() kit.sparks(along(k / 9).Position - V(0, 1.4, 0), FESTA[k % 4 + 1], 9, 20) end) end
			lantern(function(t) return along(t) * CF(0, -1.8, 1.4) * ANG(rad(90), 0, 0) end, 1.6, time, RED)
		end,
		arrive = function(_, goal, ground) for i = 1, 3 do task.delay(i * 0.05, function() flower(goal + K.polar(i * 2.1, 2.6, i * 1.2), 7, FESTA[i], 18) end) end; kit.scorch(ground, 5, 3) end,
	}),
	RabiolaFogo = K.dash({
		ghosts = RED,
		leave = function(s, ground) flower(s.pos, 7, RED, 18, 0.5); kit.scorch(ground, 4, 3) end,
		ride = function(s, along, time) -- fita de lanternas presa ao corpo, ondulando
			K.swarm({ n = 12, mesh = "Lanterna", size = function(i) return 1.6 - i * 0.07 end, color = paper, life = time + 0.3, trail = 1.1, glow = GOLD, at = function(i, t)
				local u = math.clamp(t * 1.25 - i * 0.03, 0, 1)
				return along(u) * CF(sin(i * 0.9 + t * 16) * i * 0.22, 0.6 + cos(i * 0.7 + t * 12) * i * 0.16, i * 0.9)
			end })
			local a = s.ability
			for k = 1, 6 do task.delay(time + k * 0.05, function() flower(along(k / 6).Position + V(0, 2, 0), a.Size * 0.55, FESTA[k % 4 + 1], 12, 0.5) end) end -- o rastro estoura em sequência
		end,
		arrive = function(_, goal, _) flower(goal, 12, GOLD, 30) end,
	}),
	RodaFogo = K.burst({
		cast = function(s, _, radius, time) Element.charge(s.pos, radius * 0.4, time, s.c, s.hot) end,
		hit = function(s, ground, radius, i)
			if i == 1 then
				local time = s.ability.Hits * s.ability.Interval + 0.25
				wheel(s.pos, radius * 0.85, time, ANG(rad(6), 0, 0), 5, 1)
				wheel(s.pos + V(0, 1.4, 0), radius * 0.5, time, ANG(rad(-14), 0, rad(10)), 3, -1)
			end
			flower(s.pos + K.polar(i * 2.5, radius * 0.75, 1), 6, FESTA[i % 4 + 1], 14, 0.5)
			Formas.arc(kit.anchor(CF(s.pos), 0.4), ANG(rand(-0.1, 0.1), 0, 0), radius * 0.9, i * 2, 2.4, 1.6, if i % 2 == 0 then GOLD else RED, 0.1, 0.3)
			kit.fireRing(ground, radius * 0.9, 7, 2.6, s.c, s.hot, 0.5)
		end,
		finish = function(s, ground, radius) for i = 1, 6 do flower(ground + K.polar(i, radius * 0.9, 2), 7, FESTA[i % 4 + 1], 14) end; kit.groundRing(ground, s.hot, radius * 1.1, 0.35, 0.8) end,
	}),
	GrandeFinal = K.strikes({
		cast = function(s, ground, radius, total)
			K.swarm({ n = K.many(16), mesh = "Lanterna", size = 2.4, color = paper, life = total, at = function(i, t) -- o céu se enche de lanternas subindo
				return CF(ground + K.polar(i * 2.4 + t * 0.6, radius * math.sqrt(i / 16), 2 + (22 + (i % 4) * 2) * K.out(math.min(1, t * 2.4)))) * ANG(sin(t * 8 + i) * 0.12, i, 0)
			end, scale = function(t) return K.show(t, 0.1, 0.8) end })
			for i = 1, 5 do task.delay(total * i / 6, function() flower(ground + K.polar(i * 1.9, radius * 0.6, 26), 13, FESTA[i % 4 + 1], 26, 1) end) end
			kit.light(kit.anchor(CF(ground + V(0, 22, 0)), total), GOLD, 54, total, true)
		end,
		fall = function(s, ground)
			local color = FESTA[math.random(4)]
			local from = ground + V(rand(-7, 7), 26, rand(-7, 7))
			lantern(function(t) return CF(from:Lerp(ground + V(0, 2, 0), t * t)) * ANG(0, t * 7, 0) end, 1.7, 0.13, color)
			task.wait(0.12)
			flower(ground + V(0, 2.4, 0), 9, color, 24)
			kit.scorch(ground, 4, 3)
			kit.groundRing(ground, color, 7, 0.3, 0.6)
			kit.dust(ground, 4, kit.soil(ground).color)
		end,
	}),
	RodaLanternas = K.guard({
		ring = {
			{ mesh = "Lanterna", n = 7, size = 1.5, color = paper, at = function(i, n, _, clock) local q = i / n * TAU + clock * 1.3; return CF(K.polar(q, 3.7, sin(clock * 2.6 + i * 1.3) * 0.5)) * ANG(sin(clock * 3 + i) * 0.14, q, 0) end },
			{ mesh = "Lanterna", n = 4, size = 0.8, color = function(_) return TEAL end, at = function(i, n, _, clock) local q = i / n * TAU - clock * 2; return CF(K.polar(q, 2.6, 3)) end },
		},
		start = function(s, ground) kit.groundRing(ground, s.c, 8, 0.4, 0.6); flower(s.pos, 5, GOLD, 12, 0.45) end,
		broken = function(s, ground, radius)
			for i = 1, 8 do flower(s.pos + K.polar(i / 8 * TAU, radius * 0.6, 0.5), 7, FESTA[i % 4 + 1], 14) end
			kit.groundRing(ground, s.hot, radius, 0.4, 0.9)
			kit.scorch(ground, radius * 0.5, 3)
		end,
	}),
	SoproFesta = K.cone({ blow = function(s, mouth, open)
		local far = s.ability.Range
		for row = 1, 3 do
			for i = 1, 3 + row do
				task.delay(row * 0.07 + i * 0.012, function()
					local q = ((i - 0.5) / (3 + row) - 0.5) * 2 * open * 0.85
					local goal = (K.aim(mouth, s.dir) * ANG(0, q, 0) * CF(0, 0, -far * row / 3.2)).Position
					lantern(function(t) return CF(mouth:Lerp(goal, t)) * ANG(0, t * 6, 0) end, 1.1, 0.1, paper(i))
					task.wait(0.09)
					flower(goal, 5 + row * 1.6, FESTA[(row + i) % 4 + 1], 14, 0.6)
				end)
			end
		end
		kit.flash(mouth, s.hot, 2.4)
		kit.scorch(K.floor(mouth + s.dir * far * 0.5), far * 0.3, 2.5)
	end }),
	LanternaSol = K.orb({
		hold = function(s, spot, time)
			local home = spot * CF(0, 13, -2)
			lantern(function(t) return home * ANG(0, t * 3, 0) end, 0.1, time, RED)
			K.swarm({ n = 1, mesh = "Lanterna", size = 7.5, color = RED, life = time + 0.05, alpha = 0.12, at = function(_, t) return home * ANG(sin(t * 7) * 0.05, t * 2, 0) end, scale = function(t) return 0.15 + 0.85 * K.out(t) end })
			K.swarm({ n = K.many(14), mesh = "Lanterna", size = 1.2, color = paper, life = time, at = function(i, t)
				local q = i * 2.4 + t * 5
				return CF(home.Position + K.polar(q, 15 * (1 - t) + 3, -10 * (1 - t) + sin(i) * 2))
			end, scale = function(t) return K.show(t, 0.2, 0.85) end })
			kit.light(kit.anchor(home, time), GOLD, 56, time, true)
			kit.sigil(K.floor(s.pos), s.c, s.hot, 10, time + 0.2)
		end,
		fly = function(_, along, time)
			K.swarm({ n = 1, mesh = "Lanterna", size = 7.5, color = RED, life = time, alpha = 0.12, trail = 6, glow = GOLD, scale = function() return 1 end, at = function(_, t) return along(t) * CF(0, 9 - 5 * t, 0) * ANG(rad(-20), t * 5, 0) end })
			for i = 1, math.ceil(time * 12) do task.delay(i / 12, function() if i / 12 < time then flower((along(i / 12 / time) * CF(0, 6, 6)).Position, 5, FESTA[i % 4 + 1], 10, 0.5) end end) end
		end,
		boom = function(s, goal, ground, radius)
			kit.flash(goal, CREAM, 6)
			flower(goal + V(0, 4, 0), radius * 0.95, GOLD, 60, 1.2)
			flower(goal + V(0, 4, 0), radius * 0.6, RED, 40, 1)
			for i = 1, 10 do task.delay(0.12 + i * 0.05, function() flower(ground + K.polar(i * 2.4, radius * rand(0.5, 0.95), rand(3, 10)), 9, FESTA[i % 4 + 1], 16, 0.8) end) end
			kit.fireRing(ground, radius * 0.7, 16, 9, s.c, s.hot, 1)
			kit.groundRing(ground, s.hot, radius * 1.15, 0.5, 1.6)
			kit.scorch(ground, radius * 0.7, 4)
			kit.cracks(ground, radius * 0.7, s.c, 10, 2)
			kit.debris(ground, radius * 0.5, 14, 48, 1.1)
		end,
	}),
}

local GUARD = P(22, 18, V(2, 26, 0), V(-2, -22, 0), V(40, 0, 40), 60, V(76, 10, -14), 50)
local Moves: { [string]: any } = {
	RodaLanternas = { Keys = { { 0.45, P(14, 10, V(0, 50, 0), V(0, -36, 0), V(80, 30, 0), 70, V(40, 40, 0), 70) }, { 1, P(10, 14, V(2, -36, 6), V(-4, 28, 0), V(130, 0, 60), 16, V(50, 0, -70), 14), true }, { 1.6, P(10, 14, V(2, -36, 6), V(-4, 28, 0), V(130, 0, 60), 16, V(50, 0, -70), 14) } } }, -- gira de braços abertos, um alto e um baixo
	LanternasGuia = { Keys = { { 0.6, P(26, 16, V(0, -50, 0), V(0, 42, 0), V(20, 0, 60), 50, V(80, 0, -20), 50) }, { 1, P(26, 28, V(-14, 44, 0), V(8, -36, 0), V(100, 10, 10), 14, V(-10, 0, -50), 40, { rw = V(-40, 0, 0), ahead = 0.3 }), true }, { 1.4, P(24, 26, V(-10, 36, 0), V(6, -30, 0), V(94, 10, 14), 20, V(-4, 0, -46), 44, { ahead = 0.2 }) }, { 1.8, GUARD } } },
	SaltoRojao = { Legs = true, Keys = { { 0.2, D(60, 12, V(-40, 0, 0), V(28, 0, 0), V(-40, 0, 40), 20, 0) }, { 0.9, D(20, 20, V(-34, 0, 0), V(28, 0, 0), V(-50, 0, 60), 6, 0, { up = 0.7, rk = 70, lk = 90 }) }, { 1, P(20, 0, V(10, 20, 0), V(-4, -16, 0), V(-10, 0, 70), 20, V(40, 0, -70), 20, { rh = V(96, 0, 10), rk = 4, up = 0.4, ahead = 0.4 }), true }, { 1.5, GUARD } } },
	RodaFogo = { Legs = true, Shake = 1, Keys = { { 0.7, D(36, 6, V(-16, 0, 0), V(12, 0, 0), V(60, 60, 0), 100, 30) }, { 1, D(12, 0, V(8, 0, 0), V(-12, 0, 0), V(80, 0, 92), 6, -40, { up = 0.4 }), true }, { 1.8, D(14, 6, V(6, 0, 0), V(-10, 0, 0), V(86, 0, 86), 10, -40, { up = 0.2 }) } } },
	GrandeFinal = { Legs = true, Shake = 1.4, Keys = { { 0.4, D(40, 10, V(-22, 0, 0), V(16, 0, 0), V(30, 0, 30), 80, 40) }, { 0.95, D(14, 16, V(14, 0, 0), V(-24, 0, 0), V(150, 0, 40), 20, -40) }, { 1, P(14, 20, V(16, -20, 0), V(-28, 16, 0), V(178, 0, 14), 2, V(30, 0, -60), 50), true }, { 2.2, P(16, 20, V(12, -18, 0), V(-24, 14, 0), V(170, 0, 18), 10, V(30, 0, -56), 54) } } },
	SoproFesta = { Shake = 1, Keys = { { 0.75, P(26, 20, V(14, 0, 0), V(-20, 0, 0), V(70, 60, 0), 110, V(20, 0, -40), 50) }, { 1, P(34, 30, V(-24, 0, 0), V(8, 0, 0), V(98, 30, 0), 60, V(-20, 0, -50), 30, { rw = V(-50, 0, 0), ahead = 0.4 }), true }, { 1.6, P(32, 28, V(-20, 0, 0), V(6, 0, 0), V(94, 30, 0), 64, V(-14, 0, -46), 34, { ahead = 0.3 }) } } },
}
Moves.CortejoLuz, Moves.RabiolaFogo, Moves.LanternaSol = Moves.LanternasGuia, Moves.SaltoRojao, Moves.GrandeFinal

-- LUTA: leques de mão aberta e chutes, cada acerto solta uma faísca; termina com a lanterna estourando no chão
local Luta: any = {
	Guard = GUARD, Sound = "Chute", Limbs = { { "RightHand" }, { "LeftHand" }, { "RightFoot" }, nil, { "RightHand", "LeftHand" }, { "RightHand" } },
	Cuts = {
		{ { 0.16, P(24, 16, V(2, -48, 0), V(0, 40, 0), V(60, -20, 60), 60, V(70, 0, -20), 60) }, { 0.4, P(28, 28, V(-14, 44, 0), V(8, -36, 0), V(96, 30, 0), 8, V(-10, 0, -40), 50, { ahead = 0.4 }), true }, { 1, P(24, 22, V(-8, 34, 0), V(4, -28, 0), V(84, 30, 6), 22, V(0, 0, -36), 54, { ahead = 0.2 }) } },
		{ { 0.16, P(24, -16, V(2, 48, 0), V(0, -40, 0), V(70, 0, 20), 60, V(60, 20, -60), 60) }, { 0.4, P(28, -28, V(-14, -44, 0), V(8, 36, 0), V(-10, 0, 40), 50, V(96, -30, 0), 8, { ahead = 0.4 }), true }, { 1, P(24, -22, V(-8, -34, 0), V(4, 28, 0), V(0, 0, 36), 54, V(84, -30, -6), 22, { ahead = 0.2 }) } },
		{ { 0.18, P(26, 6, V(6, -30, 0), V(-4, 26, 0), V(50, 0, 40), 60, V(60, 0, -30), 60, { rh = V(60, 0, 6), rk = 110 }) }, { 0.42, P(14, 0, V(22, -20, 0), V(-14, 16, 0), V(-20, 0, 50), 30, V(50, 0, -50), 50, { rh = V(104, 0, 4), rk = 2, lk = 16, ahead = 0.5 }), true }, { 1, P(16, 0, V(16, -20, 0), V(-10, 16, 0), V(-10, 0, 46), 36, V(50, 0, -46), 54, { rh = V(80, 0, 6), rk = 40, lk = 18, ahead = 0.4 }) } },
		{ { 0.2, D(44, 12, V(-28, 0, 0), V(18, 0, 0), V(20, 0, 20), 80, 0) }, { 0.44, D(10, 20, V(16, 0, 0), V(-20, 0, 0), V(150, 0, 20), 6, -40, { up = 0.5, ahead = 0.3 }), true }, { 1, D(16, 18, V(10, 0, 0), V(-14, 0, 0), V(140, 0, 26), 20, -40, { up = 0.2, ahead = 0.3 }) } },
	},
	Flurry = { P(28, 28, V(-14, 40, 0), V(8, -32, 0), V(94, 30, 0), 6, V(0, 0, -40), 70, { ahead = 0.3 }), P(28, -28, V(-14, -40, 0), V(8, 32, 0), V(0, 0, 40), 70, V(94, -30, 0), 6, { ahead = 0.3 }), P(16, 0, V(14, 10, 0), V(-8, -8, 0), V(30, 0, 40), 50, V(30, 0, -40), 50, { rh = V(94, 0, 4), rk = 6, lk = 14, ahead = 0.4 }) },
	Final = {
		{ 0.3, P(50, 12, V(-32, 0, 0), V(22, 0, 0), V(-30, 0, 30), 30, V(-30, 0, -30), 30) }, { 0.72, P(14, 0, V(18, 0, 0), V(-14, 0, 0), V(180, 0, 10), 10, V(60, 0, -80), 6, { up = 3.8, rh = V(20, 0, 6), rk = 90, lh = V(50, 0, -6), lk = 60 }) },
		{ 1, P(56, 24, V(-50, 10, 0), V(34, -8, 0), V(60, 0, 4), 2, V(-40, 0, -50), 20, { ahead = 0.6 }), true }, { 1.55, P(48, 24, V(-38, 8, 0), V(26, -6, 0), V(56, 0, 8), 14, V(-30, 0, -46), 30, { ahead = 0.5 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, color)
			local goal = here + dir * 4.6 + V(0, if step == 5 then 4 else 0.8, 0)
			kit.slash(K.aim(here + dir * 2.4 + V(0, 0.7, 0), dir) * ANG(0, rad(90), 0) * ANG(rad(({ 8, -8, 60, 0, 84 })[step] or 0), 0, 0), if step % 2 == 0 then GOLD else color, 3.8, 0.6, 0.24)
			flower(goal, if step >= 3 then 4.6 else 3.2, FESTA[step % 4 + 1], 10, 0.42)
		end,
		flurry = function(here, dir, n, _color) flower(here + dir * 5 + K.side(dir) * rand(-1.4, 1.4) + V(0, rand(-0.6, 1.6), 0), 2.8, FESTA[n % 4 + 1], 8, 0.32) end,
		final = function(center, ground, _dir, radius, color)
			lantern(function(t) return CF(center + V(0, 5 - 5 * t, 0)) end, 2.6, 0.08, RED)
			flower(center + V(0, 1, 0), radius * 0.8, GOLD, 26, 0.8)
			for i = 1, 4 do flower(ground + K.polar(i * 1.6, radius * 0.7, 2), 5, FESTA[i], 10, 0.5) end
			kit.fireRing(ground, radius * 0.6, 8, 3.4, color, GOLD, 0.6)
			kit.scorch(ground, radius * 0.5, 2.5)
		end,
	}),
}

-- ROUPA: túnica de festa, chapéu de palha e lanternas penduradas nas costas
local ROBE, NAVY, STRAW = Color3.fromRGB(184, 42, 40), Color3.fromRGB(38, 40, 76), Color3.fromRGB(222, 184, 112)
local function Traje(add: any)
	add("Torso", "Block", V(2.12, 2.04, 1.12), CF(0, 0, 0), ROBE, Enum.Material.Fabric)
	for _, way in ipairs({ -1, 1 }) do
		add("Torso", "Block", V(0.24, 1.5, 1.16), CF(way * 0.28, 0.32, 0) * ANG(0, 0, rad(way * 16)), CREAM, Enum.Material.Fabric)
		local arm = if way < 0 then "LeftArm" else "RightArm"
		add(arm, "Block", V(1.1, 0.9, 1.1), CF(0, 0.56, 0), ROBE, Enum.Material.Fabric)
		add(arm, "Block", V(1.3, 0.7, 1.4), CF(0, -0.2, 0.1), ROBE, Enum.Material.Fabric)
		add(arm, "Block", V(1.32, 0.12, 1.42), CF(0, -0.54, 0.1), GOLD, Enum.Material.Fabric)
		add(if way < 0 then "LeftLeg" else "RightLeg", "Block", V(1.08, 1.4, 1.08), CF(0, 0.32, 0), NAVY, Enum.Material.Fabric)
	end
	add("Torso", "Block", V(2.16, 0.42, 1.18), CF(0, -0.62, 0), NAVY, Enum.Material.Fabric)
	add("Torso", "Block", V(0.7, 0.6, 0.3), CF(0, -0.56, 0.66), GOLD, Enum.Material.Fabric)
	add("Head", "Cylinder", V(0.12, 2.3, 2.3), CF(0, 0.5, 0) * ANG(0, 0, rad(90)), STRAW, Enum.Material.Fabric) -- chapéu
	add("Head", "Cylinder", V(0.3, 1.5, 1.5), CF(0, 0.66, 0) * ANG(0, 0, rad(90)), STRAW, Enum.Material.Fabric)
	add("Head", "Cylinder", V(0.26, 0.8, 0.8), CF(0, 0.9, 0) * ANG(0, 0, rad(90)), STRAW, Enum.Material.Fabric)
	add("Head", "Cylinder", V(0.1, 1.54, 1.54), CF(0, 0.6, 0) * ANG(0, 0, rad(90)), ROBE, Enum.Material.Fabric)
	add("Torso", "Cylinder", V(3.6, 0.16, 0.16), CF(0, 1.5, 0.8), Color3.fromRGB(88, 56, 40), Enum.Material.Wood) -- vara com três lanternas
	add("Torso", "Cylinder", V(1.6, 0.16, 0.16), CF(0, 0.8, 0.74) * ANG(0, 0, rad(90)), Color3.fromRGB(88, 56, 40), Enum.Material.Wood)
	for i = -1, 1 do
		add("Torso", "Lanterna", V(0.52, 0.56, 0.52), CF(i * 1.55, 0.86 - (if i == 0 then 0.3 else 0), 0.86 + (if i == 0 then 0.2 else 0)), if i == 0 then GOLD else RED, Enum.Material.Neon, function(clock) return ANG(sin(clock * 2 + i) * 0.14, 0, cos(clock * 1.7 + i) * 0.12) end)
	end
end

return { Element = Element, Vfx = Vfx, Poses = Moves, Luta = Luta, Traje = Traje }
