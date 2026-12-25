--!strict
-- FioCobre (ModuleScript) — ReplicatedStorage > Modules > LutadoresArte
-- Desenho do Fio de Cobre: bobinas, hastes e raios de cantos retos (nunca o raio tremido comum); luta rápida de cotovelos e estocadas. Só no CLIENTE.

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P, D = Poses.P, Poses.D
local rad, sin = math.rad, math.sin
local COPPER, ORANGE, PINK, WHITE = Color3.fromRGB(196, 104, 56), Color3.fromRGB(255, 138, 66), Color3.fromRGB(255, 120, 220), Color3.fromRGB(255, 236, 214)
local function hue(i: number): Color3
	return if i % 3 == 0 then PINK elseif i % 3 == 1 then ORANGE else WHITE
end

-- raio reto: três fios quase juntos, um deles rosa
local function spark(from: Vector3, to: Vector3, width: number, life: number, turns: number?)
	local dist = (to - from).Magnitude
	local n = turns or math.clamp(math.ceil(dist / 5), 1, 6)
	K.wire(K.steps(from, to, n, math.min(2.6, dist * 0.12)), WHITE, width, life, 0.05)
	K.wire(K.steps(from, to, n, math.min(3.4, dist * 0.18)), if math.random() < 0.5 then PINK else ORANGE, width * 0.55, life * 1.2, 0.07)
end
local function spray(p: Vector3, size: number, n: number) -- estalo: fios retos para todo lado
	for i = 1, K.many(n) do
		local dir = K.polar(i / n * TAU + rand(-0.3, 0.3), 1, rand(-0.5, 0.8))
		K.wire(K.steps(p, p + dir * size * rand(0.6, 1), 2, size * 0.16), hue(i), 0.16, rand(0.16, 0.3), 0.04)
	end
end
-- bobina deitada (ou inclinada) que gira e se abre
local function coil(cf: CFrame, r0: number, r1: number, life: number, spin: number, color: Color3?)
	if r1 > 7 then -- aberta demais, a malha ficaria grossa: vira um anel de luz
		kit.ring(cf, color or ORANGE, r0, r1, life, 1.4)
		return
	end
	K.swarm({ n = 1, mesh = "Bobina", size = 1, color = color or COPPER, life = life, matte = true, at = function(_, t) return cf * ANG(0, t * spin, 0) end, scale = function(t)
		return (r0 + (r1 - r0) * K.out(t)) * (if t > 0.85 then 1 - (t - 0.85) / 0.15 else 1)
	end })
end
local function grid(ground: Vector3, radius: number, life: number, step: number, grow: number) -- malha quadrada dentro de um círculo
	for i = -math.floor(radius / step), math.floor(radius / step) do
		local x = i * step
		local h = math.sqrt(math.max(0, radius * radius - x * x))
		if h > 1 then
			local up = V(0, 0.35, 0)
			K.wire({ ground + up + V(x, 0, -h), ground + up + V(x, 0, -h / 3), ground + up + V(x, 0, h / 3), ground + up + V(x, 0, h) }, if i % 2 == 0 then ORANGE else PINK, 0.2, life, grow)
			K.wire({ ground + up + V(h, 0, x), ground + up + V(h / 3, 0, x), ground + up + V(-h / 3, 0, x), ground + up + V(-h, 0, x) }, if i % 2 == 0 then PINK else ORANGE, 0.2, life, grow)
		end
	end
end
local function rod(ground: Vector3, tall: number, life: number, lean: CFrame) -- haste de cobre cravada, com três voltas de fio
	local body = kit.solid(Enum.PartType.Cylinder, Enum.Material.Metal, COPPER, V(tall, 0.5, 0.5), CF(ground), life)
	local home = CF(ground) * lean
	for i = 1, 3 do
		coil(home * CF(0, tall * (0.4 + i * 0.14), 0), 0.7, 0.8, life, 3)
	end
	task.spawn(function()
		Formas.animate(life, function(t)
			local drop = math.max(0, 1 - t * life / 0.12) * 34
			local sink = math.max(0, t - 0.88) / 0.12 * tall
			body.CFrame = home * CF(0, tall * 0.42 + drop - sink, 0) * ANG(0, 0, rad(90))
		end)
	end)
end

local Element: K.Element = {
	trail = function(host, size, c, hot)
		return { kit.emitter(kit.at(host), kit.TEX.spark, hot, { Rate = 60, Lifetime = NumberRange.new(0.12, 0.26), Speed = NumberRange.new(4, 12), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.35, 1, 0), Color = ColorSequence.new(hot, c), LightEmission = 1 }) }
	end,
	charge = function(p, size, time, _c, _hot)
		coil(CF(p) * ANG(rad(20), 0, rad(14)), size * 0.5, size * 0.16, time, 16)
		for i = 1, 4 do
			task.delay(time * i / 5, function() spark(p + K.polar(i * 2.1, size, rand(-1, 2)), p, 0.13, 0.12, 2) end)
		end
	end,
	impact = function(p, ground, size, c, hot)
		spray(p, size, 9)
		kit.flash(p, hot, 1.2)
		coil(CF(p) * ANG(rad(80), rand(0, TAU), 0), size * 0.15, size * 0.55, 0.3, 8, ORANGE)
		kit.sparks(p, c, 12, size * 5)
		if p.Y - ground.Y < size then
			kit.scorch(ground, size * 0.5, 2)
		end
	end,
	path = function(ground, dir, size, _k, _c, _hot)
		local right = K.side(dir)
		spark(ground + V(0, 0.3, 0) + right * size * 0.4, ground + V(0, 0.3, 0) - right * size * 0.4, 0.16, 0.35, 2)
	end,
}

local Vfx: { [string]: K.Draw } = {
	AgulhasCobre = K.bolts({ mesh = "Lamina", size = V(0.7, 0.9, 1.9), color = hue, curve = function(i) return V(({ -2.4, 2.4, -1, 1 })[(i - 1) % 4 + 1], ({ 1, 1, 2.6, 2.6 })[(i - 1) % 4 + 1], 0) end,
		leave = function(from, _) coil(CF(from) * ANG(rad(90), 0, 0), 0.4, 1.6, 0.24, 10) end,
		hit = function(goal, _, i)
			spray(goal, 4.5, 6)
			if i == 4 then
				coil(CF(goal) * ANG(rad(90), 0, 0), 0.6, 3.4, 0.35, 12, ORANGE)
				kit.flash(goal, PINK, 1.4)
			end
		end }),
	CurtoCircuito = K.blink({
		leave = function(s, ground)
			for i = 0, 2 do coil(CF(ground + V(0, 0.8 + i * 1.8, 0)), 3, 0.6, 0.34 + i * 0.06, 14) end
			spray(s.pos, 5, 7)
		end,
		between = function(s, from, goal)
			for i = 1, 3 do K.wire(K.steps(from, goal, 6, 3.4), hue(i), 0.42 - i * 0.08, 0.34, 0.08) end
			local ground = K.floor(from:Lerp(goal, 0.5))
			kit.cutLine(ground + V(0, 0.2, 0), s.dir, (goal - from).Magnitude, 0.5, ORANGE, 0.5)
		end,
		arrive = function(s, goal, ground)
			for i = 0, 2 do coil(CF(ground + V(0, 0.8 + i * 1.8, 0)), 0.6, 3.6, 0.36 + i * 0.06, -14) end
			spray(goal, 6, 9)
			kit.flash(goal, s.hot, 1.6)
			kit.groundRing(ground, s.c, 6, 0.3, 0.5)
		end,
	}),
	MalhaViva = K.burst({
		cast = function(s, ground, radius, time)
			grid(ground, radius, time + 0.3, 5, time * 0.7)
			for i = 1, 4 do rod(ground + K.polar(i / 4 * TAU + 0.78, radius * 0.92), 4.6, time + 1.5, ANG(0, -i / 4 * TAU, rad(8))) end
			Element.charge(s.pos + V(0, 1, 0), 4, time, s.c, s.hot)
		end,
		hit = function(s, ground, radius, i)
			grid(ground, radius, 0.24, 4 + i % 2 * 2, 0.02)
			local a = i * 1.3
			for k = 0, 2 do
				local p, q = ground + K.polar(a + k * 2.1, radius * 0.9, 4.4), ground + K.polar(a + k * 2.1 + 2.5, radius * rand(0.2, 0.9), 0.4)
				spark(p, q, 0.24, 0.22)
			end
			kit.sparks(ground + K.polar(a, radius * 0.5, 1), s.hot, 14, 34)
		end,
		finish = function(s, ground, radius)
			kit.groundRing(ground, s.hot, radius * 1.1, 0.35, 0.8)
			spray(ground + V(0, 2, 0), radius * 0.8, 12)
		end,
	}),
	BobinaFinal = K.burst({
		cast = function(s, ground, radius, time)
			for i = 0, 6 do -- a torre sobe anel por anel
				task.delay(time * 0.8 * i / 7, function()
					coil(CF(ground + V(0, 1 + i * 2.5, 0)), 7.5 - i * 0.8, 6.4 - i * 0.75, time * (1 - 0.8 * i / 7) + 0.7, if i % 2 == 0 then 9 else -9, if i % 3 == 2 then ORANGE else COPPER)
					spark(ground + K.polar(i * 2.4, radius * 0.9, 0.4), ground + V(0, 1 + i * 2.5, 0), 0.24, 0.24)
				end)
			end
			grid(ground, radius, time, 7, time * 0.8)
			K.wire({ ground, ground + V(0, 9, 0), ground + V(0, 19, 0) }, WHITE, 0.5, time + 0.3, time)
			kit.light(kit.anchor(CF(ground + V(0, 10, 0)), time), s.c, 46, time, true)
		end,
		hit = function(s, ground, radius)
			local top = ground + V(0, 19, 0)
			kit.flash(top, WHITE, 5)
			kit.pillar(ground, s.c, s.hot, 3.4, 60)
			for i = 1, 12 do -- descarga do alto para toda a borda
				task.delay((i % 4) * 0.05, function()
					local q = ground + K.polar(i / 12 * TAU + rand(-0.15, 0.15), radius * rand(0.7, 1.05), 0.3)
					spark(top, q, 0.42, 0.34, 5)
					spray(q, 4, 4)
					kit.scorch(q, 2, 2.6)
				end)
			end
			coil(CF(ground + V(0, 1.4, 0)), 5, radius * 0.95, 0.6, 9, ORANGE)
			coil(CF(ground + V(0, 5, 0)), 4, radius * 0.6, 0.5, -9, PINK)
			kit.groundRing(ground, s.hot, radius * 1.2, 0.5, 1.4)
			kit.cracks(ground, radius * 0.85, s.c, 11, 2)
			kit.debris(ground, radius * 0.5, 14, 46, 1.1)
			kit.dust(ground, radius * 0.8, kit.soil(ground).color)
		end,
	}),
	ParaRaio = K.guard({
		ring = {
			{ mesh = "Bobina", n = 3, size = 3.1, matte = true, color = function(i) return if i == 2 then ORANGE else COPPER end, at = function(i, _, _, clock) return CF(0, (i - 2) * 2.1 + sin(clock * 5 + i) * 0.25, 0) * ANG(sin(clock * 3 + i) * 0.18, clock * (if i == 2 then -9 else 7), 0) end },
			{ mesh = "Lamina", n = 4, size = V(0.8, 1, 1.5), color = function(_) return WHITE end, at = function(i, n, _, clock) local q = i / n * TAU + clock * 4; return CF(K.polar(q, 3.6, 0)) * ANG(rad(90), 0, 0) end },
		},
		start = function(s, ground) kit.groundRing(ground, s.c, 7, 0.35, 0.5); spray(s.pos, 4, 5) end,
		broken = function(s, ground, radius)
			spark(ground + V(0, 34, 0), ground, 0.7, 0.35, 6)
			for i = 1, 8 do spark(s.pos + V(0, 3, 0), ground + K.polar(i / 8 * TAU, radius * 0.95, 0.4), 0.3, 0.3, 3) end
			coil(CF(ground + V(0, 1, 0)), 3, radius * 0.85, 0.45, 12, ORANGE)
			kit.groundRing(ground, s.hot, radius, 0.4, 0.9)
			kit.flash(s.pos, WHITE, 2.4)
		end,
	}),
	TrilhaCondutora = K.chain({ link = function(s, from, to, i)
		for k = 1, 3 do K.wire(K.steps(from, to, 3, 2.4), hue(k + i), 0.36 - k * 0.07, 0.42, 0.05) end
		coil(CF(to) * ANG(rad(90), i, 0), 0.5, 3, 0.34, 12, if i % 2 == 0 then ORANGE else COPPER)
		spray(to, 4.4, 7)
		kit.flash(to, s.hot, 1.2)
	end }),
	LinhaViva = K.dash({
		ghosts = PINK,
		leave = function(s, ground) coil(K.aim(s.pos, s.dir) * ANG(rad(90), 0, 0), 1, 4.4, 0.36, 12); kit.groundRing(ground, s.c, 7, 0.3, 0.6) end,
		ride = function(s, along, time)
			for i = 1, 3 do K.wire(K.steps(s.pos, along(1).Position, 8, 1.8), hue(i), 0.4 - i * 0.08, time + 0.35, time) end
			K.swarm({ n = 3, mesh = "Bobina", size = function(i) return 2.6 - i * 0.5 end, color = COPPER, life = time, matte = true, at = function(i, t) return along(t) * CF(0, 0, i * 2.2 - 3) * ANG(rad(90), 0, 0) * ANG(0, t * 30, 0) end })
		end,
		step = function(s, ground, i)
			Element.path(ground, s.dir, 9, 1, s.c, s.hot)
			if i % 3 == 0 then rod(ground + K.side(s.dir) * (if i % 2 == 0 then 5 else -5), 3.6, 1, ANG(rand(-0.2, 0.2), 0, rand(-0.2, 0.2))) end
		end,
		arrive = function(s, goal, ground)
			spray(goal, 9, 12)
			for i = 1, 3 do coil(K.aim(goal, s.dir) * CF(0, 0, 2 - i * 2) * ANG(rad(90), 0, 0), 1, 5.4 - i, 0.4, 12, hue(i)) end
			kit.flash(goal, WHITE, 2.4)
			kit.groundRing(ground, s.hot, 11, 0.35, 0.8)
		end,
	}),
	GaiolaCobre = K.strikes({
		cast = function(s, ground, radius, total)
			local n = 8
			for i = 1, n do rod(ground + K.polar(i / n * TAU, radius), 9, total + 0.6, ANG(0, -i / n * TAU, rad(6))) end
			for ring = 1, 3 do
				task.delay(0.2 + ring * 0.08, function()
					local points = {}
					for i = 0, n do points[i + 1] = ground + K.polar(i / n * TAU, radius * (1 - ring * 0.04), ring * 2.6) end
					K.wire(points, hue(ring), 0.26, total, 0.25)
				end)
			end
			kit.light(kit.anchor(CF(ground + V(0, 12, 0)), total), s.c, 40, total, true)
		end,
		fall = function(s, ground)
			spark(ground + V(rand(-5, 5), 26, rand(-5, 5)), ground, 0.44, 0.3, 5)
			rod(ground, 5, 1.2, ANG(rand(-0.25, 0.25), 0, rand(-0.25, 0.25)))
			task.wait(0.1)
			spray(ground + V(0, 1, 0), 6, 7)
			kit.scorch(ground, 3, 2)
			kit.sparks(ground, s.hot, 10, 30)
		end,
	}),
	Sobrecarga = K.orb({
		hold = function(s, spot, time)
			local home = spot * CF(0, 7, -2)
			for i = 1, 4 do -- quatro bobinas cruzadas crescendo, como um átomo
				K.swarm({ n = 1, mesh = "Bobina", size = 1, color = if i % 2 == 0 then ORANGE else COPPER, life = time + 0.08, matte = i % 2 == 1, at = function(_, t) return home * ANG(rad(i * 45), t * (6 + i * 2), rad(i * 30)) * ANG(0, t * 20, 0) end, scale = function(t) return 0.6 + (2 + i * 0.7) * K.out(t) end })
			end
			for i = 1, math.floor(time * 9) do
				task.delay(time * i / (time * 9), function()
					spark(K.floor(s.pos) + K.polar(rand(0, TAU), rand(6, 14), 0.3), home.Position, 0.18, 0.18, 3)
				end)
			end
			kit.light(kit.anchor(home, time), s.c, 40, time, true)
			grid(K.floor(s.pos), 14, time, 5, time * 0.6)
		end,
		fly = function(_, along, time)
			for i = 1, 4 do
				K.swarm({ n = 1, mesh = "Bobina", size = 3.6 - i * 0.2, color = if i % 2 == 0 then ORANGE else COPPER, life = time, matte = i % 2 == 1, scale = function() return 1 end, at = function(_, t) return along(t) * ANG(rad(i * 45), t * 9, rad(i * 30)) * ANG(0, t * 24, 0) end })
			end
			for i = 1, math.ceil(time * 16) do
				task.delay(i / 16, function()
					if i / 16 < time then
						local p = along(i / 16 / time).Position
						spark(p, K.floor(p) + K.polar(rand(0, TAU), 7, 0.3), 0.26, 0.24, 3)
					end
				end)
			end
		end,
		boom = function(s, goal, ground, radius)
			kit.flash(goal, WHITE, 5)
			for i = 1, 4 do coil(CF(goal) * ANG(rad(i * 45), 0, rad(i * 30)), 3, radius * (0.55 + i * 0.1), 0.65, 9, hue(i)) end
			for i = 1, 14 do spark(goal, ground + K.polar(i / 14 * TAU, radius * rand(0.7, 1), 0.3), 0.4, rand(0.3, 0.55), 5) end
			grid(ground, radius * 0.9, 0.9, 7, 0.15)
			kit.groundRing(ground, s.hot, radius * 1.15, 0.5, 1.5)
			kit.cracks(ground, radius * 0.8, s.c, 12, 2)
			kit.debris(ground, radius * 0.5, 16, 50, 1.2)
			kit.scorch(ground, radius * 0.6, 3)
		end,
	}),
}

local GUARD = P(28, 24, V(-10, -30, 0), V(4, 24, 0), V(66, 18, 6), 94, V(78, 12, -6), 70)
local Moves: { [string]: any } = {
	ParaRaio = { Keys = { { 0.45, P(22, 14, V(-10, 18, 0), V(-6, -12, 0), V(120, 0, 10), 60, V(20, 0, -30), 40) }, { 1, P(18, 18, V(4, -10, 6), V(16, 8, 0), V(174, 0, 6), 4, V(-24, 0, -30), 6), true }, { 1.6, P(18, 18, V(4, -10, 6), V(16, 8, 0), V(174, 0, 6), 4, V(-24, 0, -30), 6) } } }, -- um braço para o céu e o outro para o chão: o raio passa por ele
	AgulhasCobre = { Keys = { { 0.6, P(26, 22, V(-4, -40, 0), V(0, 32, 0), V(100, 50, 0), 120, V(84, 0, -6), 6) }, { 1, P(28, 34, V(-14, 40, 0), V(4, -34, 0), V(94, 0, 0), 0, V(-30, 0, -20), 70, { ahead = 0.4 }), true }, { 1.3, P(28, 32, V(-12, 34, 0), V(4, -28, 0), V(90, 0, 0), 8, V(-30, 0, -20), 76, { ahead = 0.3 }) }, { 1.6, GUARD } } },
	CurtoCircuito = { Legs = true, Keys = { { 0.6, P(46, 20, V(-36, 20, 0), V(26, -14, 0), V(60, 40, 0), 110, V(-40, 0, -14), 20) }, { 1, P(38, 30, V(-30, -40, 0), V(18, 34, 0), V(92, 0, 0), 2, V(-50, 0, -20), 10, { ahead = 0.4 }), true }, { 1.4, GUARD } } },
	MalhaViva = { Legs = true, Shake = 1, Keys = { { 0.6, D(16, 14, V(10, 0, 0), V(-12, 0, 0), V(140, 30, 10), 70, 40) }, { 1, D(52, 26, V(-50, 0, 0), V(34, 0, 0), V(70, 0, 16), 4, 70, { ahead = 0.3 }), true }, { 1.8, D(50, 26, V(-46, 0, 0), V(32, 0, 0), V(66, 0, 18), 8, 70, { ahead = 0.3 }) } } },
	BobinaFinal = { Legs = true, Shake = 1.8, Keys = { { 0.3, D(30, 20, V(-20, 0, 0), V(12, 0, 0), V(60, 60, 0), 110, 30) }, { 0.9, D(10, 16, V(16, 0, 0), V(-22, 0, 0), V(160, 0, 40), 16, 60, { up = 0.2 }) }, { 1, D(36, 28, V(-24, 0, 0), V(10, 0, 0), V(20, 0, 80), 4, -20), true }, { 1.9, D(32, 26, V(-18, 0, 0), V(6, 0, 0), V(16, 0, 76), 10, -20) } } },
	LinhaViva = { Legs = true, Keys = { { 0.2, P(54, 30, V(-52, 0, 0), V(44, 0, 0), V(-60, 0, 10), 6, V(-60, 0, -10), 6) }, { 0.9, P(52, -30, V(-54, 10, 0), V(44, -8, 0), V(-64, 0, 8), 4, V(-64, 0, -8), 4) }, { 1, P(36, 34, V(-26, -44, 0), V(14, 36, 0), V(50, 0, 10), 100, V(94, 0, 0), 0, { ahead = 0.5 }), true }, { 1.5, GUARD } } },
}
Moves.TrilhaCondutora, Moves.GaiolaCobre = Moves.AgulhasCobre, Moves.MalhaViva
Moves.Sobrecarga = { Legs = true, Shake = 1.6, Keys = { { 0.2, D(22, 18, V(6, 0, 0), V(-10, 0, 0), V(150, 0, 20), 40, 60) }, { 0.94, D(14, 20, V(14, 0, 0), V(-22, 0, 0), V(172, 0, 14), 14, 70) }, { 1, D(40, 36, V(-40, 0, 0), V(28, 0, 0), V(96, 0, 6), 2, 60, { ahead = 0.4 }), true }, { 1.7, D(36, 32, V(-32, 0, 0), V(22, 0, 0), V(88, 0, 8), 10, 60, { ahead = 0.3 }) } } }

-- LUTA: jab, cotovelo, direto cruzado, dez socos em linha, gancho e a palmada no chão que descarrega
local Luta: any = {
	Guard = GUARD, Sound = "Raio", Limbs = { { "LeftHand" }, { "RightHand" }, { "RightHand" }, nil, { "LeftHand" }, { "RightHand", "LeftHand" } },
	Cuts = {
		{ { 0.14, P(28, 20, V(-6, 20, 0), V(2, -16, 0), V(70, 20, 6), 100, V(40, 20, -6), 130) }, { 0.36, P(30, 34, V(-18, -30, 0), V(8, 26, 0), V(70, 20, 6), 110, V(94, 0, 0), 0, { ahead = 0.4 }), true }, { 1, GUARD } },
		{ { 0.16, P(28, 24, V(-8, -44, 0), V(4, 36, 0), V(60, -20, 40), 130, V(80, 10, -6), 80) }, { 0.4, P(30, -30, V(-18, 46, 0), V(8, -38, 0), V(92, 70, 0), 140, V(-20, 0, -20), 90, { ahead = 0.5 }), true }, { 1, P(28, -26, V(-14, 38, 0), V(6, -30, 0), V(86, 66, 0), 136, V(-10, 0, -20), 94, { ahead = 0.4 }) } },
		{ { 0.18, P(32, 28, V(-10, -50, 0), V(6, 42, 0), V(20, 0, 40), 120, V(90, 10, 0), 40) }, { 0.42, P(30, 38, V(-22, 48, 0), V(12, -42, 0), V(94, 6, 0), 0, V(-40, 0, -20), 80, { ahead = 0.6 }), true }, { 1, P(28, 34, V(-16, 40, 0), V(8, -34, 0), V(86, 6, 0), 12, V(-30, 0, -20), 86, { ahead = 0.5 }) } },
		{ { 0.2, P(48, 22, V(-34, 36, 0), V(22, -30, 0), V(70, 20, 0), 100, V(-40, 0, -10), 70) }, { 0.44, P(10, 26, V(20, -34, 0), V(-16, 28, 0), V(50, 20, 0), 110, V(160, 0, -4), 40, { up = 0.5, ahead = 0.4 }), true }, { 1, P(16, 24, V(12, -28, 0), V(-10, 22, 0), V(50, 20, 0), 100, V(150, 0, -8), 50, { up = 0.2, ahead = 0.4 }) } },
	},
	Flurry = { P(32, 36, V(-22, -30, 0), V(12, 26, 0), V(40, 20, 0), 130, V(94, 0, 0), 0, { ahead = 0.4 }), P(32, 36, V(-22, 30, 0), V(12, -26, 0), V(94, 0, 0), 0, V(40, -20, 0), 130, { ahead = 0.4 }), P(32, 36, V(-24, -26, 0), V(14, 22, 0), V(50, 20, 0), 130, V(84, 14, 0), 0, { ahead = 0.4 }), P(32, 36, V(-24, 26, 0), V(14, -22, 0), V(84, -14, 0), 0, V(50, -20, 0), 130, { ahead = 0.4 }) },
	Final = {
		{ 0.3, D(50, 16, V(-40, 0, 0), V(24, 0, 0), V(-40, 0, 20), 40, 10) }, { 0.72, D(20, 0, V(16, 0, 0), V(-6, 0, 0), V(168, 0, 10), 30, 30, { up = 3.6, rh = V(40, 0, 4), rk = 90, lh = V(20, 0, -4), lk = 100 }) },
		{ 1, D(56, 24, V(-60, 0, 0), V(40, 0, 0), V(60, 0, 10), 4, 70, { ahead = 0.6 }), true }, { 1.55, D(50, 26, V(-46, 0, 0), V(30, 0, 0), V(56, 0, 14), 14, 60, { ahead = 0.5 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, _color)
			local hand = here + dir * 1.6 + V(0, if step == 5 then 1.8 else 0.7, 0)
			local goal = hand + dir * 5 + V(0, if step == 5 then 4 else 0, 0)
			spark(hand, goal, 0.24, 0.2, 2)
			coil(K.aim(hand + dir * 1.2, goal - hand) * ANG(rad(90), 0, 0), 0.5, if step >= 3 then 2.4 else 1.7, 0.24, 12, if step % 2 == 0 then ORANGE else COPPER)
			spray(goal, 2.6, 5)
		end,
		flurry = function(here, dir, n, _color)
			local from = here + dir * 1.4 + K.side(dir) * (if n % 2 == 0 then 0.8 else -0.8) + V(0, rand(0, 1), 0)
			spark(from, from + dir * 6, 0.18, 0.14, 1)
			spray(from + dir * 6, 2, 3)
		end,
		final = function(center, ground, _dir, radius, color)
			grid(ground, radius * 0.9, 0.55, 3.5, 0.08)
			for i = 1, 6 do spark(center + V(0, 3, 0), ground + K.polar(i, radius * 0.9, 0.3), 0.3, 0.3, 3) end
			coil(CF(ground + V(0, 1, 0)), 2, radius * 0.7, 0.45, 12, ORANGE)
			kit.cracks(ground, radius * 0.7, color, 8, 1.6)
			kit.scorch(ground, radius * 0.4, 2)
		end,
	}),
}

-- ROUPA: colete de couro, óculos na testa, bobinas nos braços e duas hastes nas costas ligadas por um fio aceso
local LEATHER, DARK = Color3.fromRGB(96, 62, 44), Color3.fromRGB(44, 38, 48)
local function Traje(add: any)
	add("Torso", "Block", V(2.12, 1.5, 1.12), CF(0, 0.22, 0), LEATHER, Enum.Material.Fabric)
	add("Torso", "Block", V(0.5, 1.52, 1.16), CF(0, 0.22, 0), DARK, Enum.Material.Fabric)
	add("Torso", "Block", V(2.16, 0.26, 1.16), CF(0, -0.7, 0), DARK, Enum.Material.Fabric)
	add("Torso", "Cylinder", V(0.2, 0.62, 0.62), CF(0, -0.7, -0.6) * ANG(0, rad(90), 0), COPPER, Enum.Material.Metal)
	for _, x in ipairs({ -1, 1 }) do
		add("Torso", "Cylinder", V(2.4, 0.26, 0.26), CF(x * 0.62, 0.9, 0.72) * ANG(rad(-14), 0, 0) * ANG(0, 0, rad(90 - x * 14)), COPPER, Enum.Material.Metal)
		add("Torso", "Ball", V(0.44, 0.44, 0.44), CF(x * 0.92, 2.05, 1.02), PINK, Enum.Material.Neon)
		add("Torso", "Bobina", V(0.42, 0.6, 0.42), CF(x * 0.7, 1.2, 0.8) * ANG(rad(-14), 0, rad(-x * 14)), ORANGE, Enum.Material.Metal)
		add("Head", "Cylinder", V(0.18, 0.46, 0.46), CF(x * 0.28, 0.3, -0.6) * ANG(0, rad(90), 0), COPPER, Enum.Material.Metal)
		add("Head", "Cylinder", V(0.2, 0.32, 0.32), CF(x * 0.28, 0.3, -0.62) * ANG(0, rad(90), 0), PINK, Enum.Material.Neon)
	end
	add("Head", "Cylinder", V(0.2, 1.3, 1.3), CF(0, 0.3, 0) * ANG(0, 0, rad(90)), DARK, Enum.Material.Fabric)
	for i = -2, 2 do -- cabelo espetado para trás
		add("Head", "Lamina", V(2.2, 3, 0.34), CF(i * 0.2, 0.56 - math.abs(i) * 0.05, 0.22) * ANG(rad(52 - math.abs(i) * 6), 0, 0) * ANG(0, rad(180 + i * 16), 0), if i % 2 == 0 then DARK else COPPER)
	end
	for _, arm in ipairs({ "LeftArm", "RightArm" }) do
		add(arm, "Block", V(1.08, 0.5, 1.08), CF(0, -0.66, 0), DARK, Enum.Material.Fabric)
		for i = 0, 1 do
			add(arm, "Bobina", V(0.74, 0.9, 0.74), CF(0, -0.1 - i * 0.36, 0), if i == 0 then COPPER else ORANGE, Enum.Material.Metal, function(clock) return ANG(0, clock * 1.5, 0) end)
		end
	end
end

return { Element = Element, Vfx = Vfx, Poses = Moves, Luta = Luta, Traje = Traje }
