--!strict
-- TintaViva (ModuleScript) — ReplicatedStorage > Modules > LutadoresArte
-- Desenho do Pincel Vivo: tinta escura que respinga e escorre, carpas vermelhas e brancas, um pincel nas costas da mão. Só no CLIENTE.

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, V, CF, ANG, rand, TAU = K.kit, K.V, K.CF, K.ANG, K.rand, K.TAU
local P, D = Poses.P, Poses.D
local rad, sin, cos = math.rad, math.sin, math.cos
local INK, WASH, RED, PAPER = Color3.fromRGB(24, 26, 48), Color3.fromRGB(72, 88, 168), Color3.fromRGB(255, 92, 104), Color3.fromRGB(246, 240, 226)
local function wet(i: number): Color3
	return if i % 4 == 0 then WASH else INK
end
local function koi(i: number): Color3
	return if i % 3 == 0 then PAPER elseif i % 3 == 1 then RED else INK
end

local function splat(ground: Vector3, size: number, life: number, color: Color3) -- mancha no chão que se espalha e seca
	K.swarm({ n = 1, mesh = if math.random() < 0.5 then "Respingo1" else "Respingo2", size = V(size, 0.5, size), color = color, life = life, matte = true, fade = 0.6, at = (function()
		local home = CF(ground + V(0, 0.14 + rand(0, 0.08), 0)) * ANG(0, rand(0, TAU), 0)
		return function(_: number, _: number): CFrame return home end
	end)(), scale = function(t) return 0.3 + 0.7 * K.out(math.min(1, t * life / 0.25)) end })
end
local function drops(p: Vector3, size: number, n: number) -- gotas voando em arco
	local floor = K.floor(p).Y
	K.swarm({ n = K.many(n), mesh = "Gota", size = function(i) return size * (if i % 3 == 0 then 0.16 else 0.09) end, color = wet, life = 0.6, matte = true, at = function(i, t)
		local dir = K.polar(i * 2.4, 0.5 + (i % 5) * 0.12, 0.5 + (i % 3) * 0.25)
		local q = p + dir * size * t * 1.3 - V(0, size * 1.5 * t * t, 0)
		return K.aim(V(q.X, math.max(floor + 0.2, q.Y), q.Z), dir - V(0, 2.3 * t, 0))
	end })
end
local function splash(p: Vector3, ground: Vector3, size: number)
	drops(p, size, 12)
	if p.Y - ground.Y < size then splat(ground, size * 0.55, 2.2, INK) end
	kit.slash(CF(p) * ANG(rand(-0.3, 0.3), rand(0, TAU), rand(-1.2, 1.2)), RED, size * 0.6, size * 0.07, 0.24)
end
-- traço de pincel: gotas grossas encostadas, largas no meio e finas nas pontas, desenhado aos poucos
local function stroke(at: (u: number) -> CFrame, width: number, life: number, draw: number, color: Color3)
	local n = 12
	K.swarm({ n = n, mesh = "Gota", size = function(i)
		local u = i / n
		return V(1, 0.5, 1.5) * width * (0.35 + 0.65 * sin(u * math.pi) ^ 0.7)
	end, color = function(i) return if i % 5 == 0 then WASH else color end, life = life, matte = true, fade = 0.7, at = function(i, _) return at(i / n) end, scale = function(t, i)
		return math.clamp((t * life - draw * i / n) / 0.05, 0.01, 1)
	end })
end
local function leap(ground: Vector3, dir: Vector3, size: number, tall: number, far: number, life: number, color: Color3) -- carpa que salta da tinta e mergulha
	K.swarm({ n = 1, mesh = "Carpa", size = size, color = color, life = life, matte = true, scale = function() return 1 end, at = function(_, t)
		local p = ground + dir * far * (t - 0.5) + V(0, 4 * tall * t * (1 - t) - size, 0)
		return K.aim(p, dir * far + V(0, 4 * tall * (1 - 2 * t), 0)) * ANG(0, sin(t * 18) * 0.22, 0)
	end })
	splat(ground - dir * far * 0.5, size * 1.1, 1.8, INK)
	drops(ground - dir * far * 0.5 + V(0, 1, 0), size * 1.8, 8)
	task.delay(life * 0.94, function() drops(ground + dir * far * 0.5 + V(0, 0.6, 0), size * 2, 8); splat(ground + dir * far * 0.5, size * 1.2, 1.6, INK) end)
end

local Element: K.Element = {
	trail = function(host, size, _c, hot)
		return { kit.emitter(kit.at(host), kit.TEX.glow, INK, { Rate = 40, Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.34, 1, 0), Acceleration = V(0, -18, 0), LightEmission = 0 }),
			kit.emitter(kit.at(host), kit.TEX.spark, hot, { Rate = 12, Lifetime = NumberRange.new(0.2, 0.4), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.2, 1, 0) }) }
	end,
	charge = function(p, size, time, _c, _hot)
		K.swarm({ n = K.many(12), mesh = "Gota", size = size * 0.11, color = wet, life = time + 0.05, matte = true, at = function(i, t)
			local q = i * 2.4 + t * 7
			return K.aim(p + K.polar(q, size * (1.15 - t), (t - 0.7) * size * 0.6 + sin(i) * 0.5), V(-sin(q), 0.3, cos(q)))
		end, scale = function(t) return K.show(t, 0.3, 0.92) end })
	end,
	impact = function(p, ground, size, _c, _hot) splash(p, ground, size) end,
	path = function(ground, _dir, size, _k, _c, _hot) splat(ground, size * 0.24, 1.8, INK) end,
}

local function strokes(list: { { number } }): K.Draw
	return K.lane({
		cast = function(s, _, width, time)
			local at = K.aim(s.pos + s.dir * 3 + V(0, 0.8, 0), s.dir)
			stroke(function(u) return at * ANG(0, 0, rad(-30)) * ANG(0, (u - 0.5) * 2.6, 0) * CF(0, 0, -width * 0.3) * ANG(0, rad(90), 0) end, 1.3, time + 0.2, time, INK)
		end,
		launch = function(s, along, width, time)
			for i, o in ipairs(list) do
				local tilt = ANG(0, 0, rad(o[2]))
				K.swarm({ n = 13, mesh = "Gota", size = function(k) return V(1.1, 0.6, 1.7) * width * 0.15 * (0.4 + 0.6 * sin(k / 13 * math.pi)) end, color = function(k) return if k == 7 then RED else wet(k) end, life = time, matte = true, trail = 0.8, glow = if i == 1 then RED else WASH, at = function(k, t)
					local q = (k / 13 - 0.54) * 2.3 -- arco de tinta de pé, com a barriga para a frente
					return along(t) * CF(o[1], 0.8, 0) * tilt * CF(sin(q) * width * 0.5, 0, (1 - cos(q)) * width * 0.45) * ANG(0, -q * 0.6, 0)
				end })
			end
			kit.slash(K.aim(s.pos + s.dir * 4, s.dir) * ANG(0, rad(90), 0), RED, width * 0.5, 0.4, 0.26)
		end,
		step = function(_, ground, _, width) splat(ground, width * 0.2, 1.6, INK) end,
		finish = function(_, goal, ground, width) splash(goal, ground, width) end,
	})
end

local Vfx: { [string]: K.Draw } = {
	TracoRapido = strokes({ { 0, 24 } }),
	TresTracos = strokes({ { 0, 4 }, { -3, 58 }, { 3, -58 } }),
	PocoTinta = K.blink({
		leave = function(s, ground) splat(ground, 5, 2.4, INK); drops(s.pos, 5, 12); kit.groundRing(ground, s.c, 5, 0.3, 0.4) end,
		between = function(s, from, goal)
			local a, b = K.floor(from), K.floor(goal)
			K.swarm({ n = 3, mesh = "Carpa", size = 1.2, color = koi, life = 0.36, matte = true, at = function(i, t) return K.aim(a:Lerp(b, t) + K.side(s.dir) * (i - 2) * 1.8 + V(0, 0.5 + sin(t * 9 + i) * 0.4, 0), s.dir) * ANG(0, sin(t * 16 + i) * 0.3, 0) end })
			for i = 1, 5 do splat(a:Lerp(b, i / 6), 1.8, 1.5, if i % 2 == 0 then WASH else INK) end
		end,
		arrive = function(s, goal, ground)
			splat(ground, 6, 2.4, INK)
			K.swarm({ n = 10, mesh = "Gota", size = 1.1, color = wet, life = 0.5, matte = true, at = function(i, t) -- coroa de tinta subindo
				local dir = K.polar(i / 10 * TAU, 0.5, 1)
				return K.aim(ground + K.polar(i / 10 * TAU, 2.4 + t * 2) + V(0, 9 * t - 11 * t * t, 0), dir - V(0, 2 * t, 0))
			end })
			drops(goal, 7, 14)
			kit.slash(CF(goal) * ANG(0, 0, 0.3), s.hot, 5, 0.4, 0.28)
		end,
	}),
	LagoCarpas = K.strikes({
		cast = function(s, ground, radius, total)
			splat(ground, radius * 0.95, total + 1, INK)
			splat(ground + V(0, 0.1, 0), radius * 0.6, total + 0.8, WASH)
			K.swarm({ n = 6, mesh = "Carpa", size = 1.9, color = koi, life = total + 0.4, matte = true, at = function(i, t) -- cardume dando a volta no lago
				local q = i / 6 * TAU + t * total * 1.8
				return CF(ground + K.polar(q, radius * 0.72, 0.5)) * ANG(0, -q + math.pi, 0) * ANG(0, sin(t * 26 + i) * 0.2, 0)
			end, scale = function(t) return K.show(t, 0.15, 0.88) end })
		end,
		fall = function(_, ground)
			leap(ground, K.polar(rand(0, TAU), 1), rand(2.4, 3.4), rand(9, 13), 8, 0.62, koi(math.random(3)))
			kit.groundRing(ground, WASH, 5, 0.3, 0.4)
		end,
	}),
	GrandeCarpa = K.lane({
		cast = function(s, ground, width, time) -- o pincel desenha a carpa no ar antes de ela sair nadando
			local at = K.aim(s.pos + s.dir * 4 + V(0, 5, 0), s.dir)
			for _, way in ipairs({ -1, 1 }) do
				stroke(function(u) return at * CF(way * sin(u * math.pi) * width * 0.3, sin(u * 5) * 0.6, (u - 0.5) * width * 1.1) * ANG(0, way * cos(u * math.pi) * 0.7, 0) end, 2.6, time + 0.1, time * 0.7, INK)
			end
			splat(ground, 10, time + 1.4, INK)
			Element.charge(s.pos, 9, time, s.c, s.hot)
		end,
		launch = function(_, along, width, time)
			K.swarm({ n = 1, mesh = "Carpa", size = V(1, 1.05, 1) * width * 0.62, color = RED, life = time + 0.05, matte = true, scale = function(t) return math.min(1, 0.6 + t * 4) end, at = function(_, t) return along(t) * CF(sin(t * time * 9) * 1.6, 5 + sin(t * time * 7) * 1.4, 0) * ANG(cos(t * time * 7) * 0.16, cos(t * time * 9) * 0.2, sin(t * time * 9) * 0.12) end })
			K.swarm({ n = 8, mesh = "Carpa", size = function(i) return 1.8 + (i % 3) * 0.5 end, color = koi, life = time, matte = true, at = function(i, t) -- cardume
				local q = i * 2.4
				return along(math.max(0, t - (i % 4) * 0.02)) * CF(cos(q) * width * 0.52, 4 + sin(q) * 3, (i % 4) * 3) * ANG(0, sin(t * 26 + i) * 0.24, 0)
			end })
			K.swarm({ n = 14, mesh = "Gota", size = function(i) return 1.4 + (i % 4) * 0.4 end, color = wet, life = time, matte = true, trail = 1.2, glow = WASH, at = function(i, t) -- onda de tinta por baixo
				local x = (i / 14 - 0.5) * width * 1.3
				return along(t) * CF(x, -1 + math.abs(sin(i * 1.7 + t * 20)) * 2, -4 + math.abs(x) * 0.5)
			end })
		end,
		step = function(s, ground, _, width)
			splat(ground, width * 0.42, 2.4, INK)
			drops(ground + V(0, 1, 0) + K.side(s.dir) * rand(-0.4, 0.4) * width, width * 0.5, 7)
		end,
		finish = function(s, goal, ground, width)
			splash(goal + V(0, 2, 0), ground, width * 1.5)
			drops(goal + V(0, 4, 0), width * 1.6, 30)
			splat(ground, width * 1.3, 3, INK)
			for i = 1, 5 do leap(ground + K.polar(i / 5 * TAU, width * 0.5), K.polar(i / 5 * TAU, 1), 3, 12, 9, 0.8, koi(i)) end
			kit.groundRing(ground, s.hot, width * 1.6, 0.5, 1.2)
		end,
	}),
	BiomboTinta = K.guard({
		faces = true,
		ring = {
			{ mesh = "Gota", n = 16, size = V(2, 1.1, 1.7), matte = true, color = wet, at = function(i, n, _, clock) local q = i / n * TAU + clock * 0.9; return CF(K.polar(q, 3.6, sin(q * 3 + clock * 2) * 0.9)) * ANG(0, -q, 0) end },
			{ mesh = "Carpa", n = 2, size = 1.3, matte = true, color = function(i) return if i == 1 then RED else PAPER end, at = function(i, n, _, clock) local q = -i / n * TAU - clock * 1.8; return CF(K.polar(q, 4.6, sin(clock * 2 + i) * 1.2)) * ANG(0, -q, 0) * ANG(0, sin(clock * 9 + i) * 0.2, 0) end },
		},
		start = function(s, ground) splat(ground, 5, 2, INK); drops(s.pos, 5, 8) end,
		broken = function(s, ground, radius)
			drops(s.pos, radius, 26)
			for i = 1, 6 do splat(ground + K.polar(i, radius * 0.65), radius * 0.3, 2.4, wet(i)) end
			kit.groundRing(ground, s.hot, radius, 0.4, 0.8)
		end,
	}),
	NadoCarpa = K.dash({
		ghosts = INK,
		leave = function(s, ground) splat(ground, 5, 2, INK); drops(s.pos, 6, 12) end,
		ride = function(_, along, time)
			K.swarm({ n = 7, mesh = "Carpa", size = function(i) return if i == 1 then 3.4 else 1.7 end, color = function(i) return if i == 1 then RED else koi(i) end, life = time + 0.12, matte = true, trail = 0.7, glow = WASH, at = function(i, t)
				local q = i * 1.05 + t * time * 10
				local r = if i == 1 then 0 else 2.8
				return along(math.min(1, t * 1.06)) * CF(cos(q) * r, sin(q) * r * 0.7 - (if i == 1 then 1.6 else 0), if i == 1 then 0 else 1) * ANG(0, sin(t * 26 + i) * 0.22, 0)
			end })
		end,
		arrive = function(s, goal, ground) splash(goal, ground, 11); drops(goal, 10, 16); kit.groundRing(ground, s.hot, 9, 0.35, 0.6) end,
	}),
	BorraoVivo = K.burst({
		cast = function(s, ground, radius, time) for i = 1, 4 do task.delay(time * (i - 1) / 5, function() splat(ground, radius * 0.24 * i, time + 1.4, if i % 2 == 0 then WASH else INK) end) end; Element.charge(s.pos, 5, time, s.c, s.hot) end,
		hit = function(s, ground, radius, i)
			splat(ground + K.polar(i * 2.4, radius * 0.3), radius * 0.6, 1.6, if i % 2 == 0 then INK else WASH)
			K.swarm({ n = 9, mesh = "Gota", size = V(1.4, 1.4, 2.2) * radius * 0.13, color = wet, life = 0.5, matte = true, at = function(k, t) -- espinhos de tinta saindo da mancha
				local q = k / 9 * TAU + i * 0.5
				local dir = K.polar(q, 0.6, 1)
				return K.aim(ground + K.polar(q, radius * (0.25 + 0.12 * i)) + dir * radius * 0.5 * (sin(math.min(1, t * 1.2) * math.pi) - 0.35), dir)
			end, scale = function() return 1 end })
			kit.groundRing(ground, if i % 2 == 0 then s.hot else s.c, radius * (0.5 + i * 0.1), 0.35, 0.6)
			drops(ground + V(0, 2, 0), radius * 0.6, 8)
		end,
		finish = function(_, ground, radius) drops(ground + V(0, 3, 0), radius, 22) end,
	}),
	QuadroFinal = K.burst({
		cast = function(s, ground, radius, time)
			for turn = 0, 2 do -- o círculo de uma pincelada só, em três voltas
				task.delay(time * turn * 0.24, function()
					stroke(function(u) local q = u * TAU * 0.96 + turn * 2.1; return CF(ground + K.polar(q, radius * (0.95 - turn * 0.06), 0.6 + turn * 0.3)) * ANG(0, -q, 0) end, 5.4 - turn, time * (1 - turn * 0.24) + 0.6, time * 0.4, if turn == 1 then WASH else INK)
				end)
			end
			K.swarm({ n = 1, mesh = "Carpa", size = V(0.7, 0.7, 1) * radius * 0.3, color = RED, life = time + 0.03, matte = true, at = function(_, t) -- a carpa vermelha é o carimbo: sobe e desaba
				local q = t * 7
				return K.aim(ground + K.polar(q, radius * 0.5 * (1 - t), if t < 0.88 then 6 + 34 * K.out(t) else 38 * (1 - (t - 0.88) / 0.12)), if t < 0.86 then V(-sin(q), 0.8, cos(q)) else V(0, -1, 0.001))
			end })
			kit.light(kit.anchor(CF(ground + V(0, 14, 0)), time), s.hot, 40, time, true)
		end,
		hit = function(s, ground, radius)
			splat(ground, radius * 1.05, 3.2, INK)
			splat(ground + V(0, 0.12, 0), radius * 0.5, 3, RED) -- o selo vermelho
			drops(ground + V(0, 4, 0), radius * 1.3, 40)
			K.swarm({ n = 16, mesh = "Gota", size = V(1.6, 1.6, 2.6) * radius * 0.13, color = wet, life = 1, matte = true, at = function(i, t) -- a parede de tinta sobe em coroa
				local q = i / 16 * TAU
				return K.aim(ground + K.polar(q, radius * (0.6 + 0.4 * t)) + V(0, radius * (1.7 * t - 2 * t * t), 0), K.polar(q, 0.4, 1) - V(0, 2.4 * t, 0))
			end, scale = function() return 1 end })
			for i = 1, 6 do leap(ground + K.polar(i / 6 * TAU, radius * 0.6), K.polar(i / 6 * TAU, 1), 3.4, 16, 12, 0.9, koi(i)) end
			kit.flash(ground + V(0, 4, 0), PAPER, 4)
			kit.groundRing(ground, s.hot, radius * 1.2, 0.5, 1.6)
			kit.cracks(ground, radius * 0.8, s.hot, 11, 2.4)
			kit.debris(ground, radius * 0.5, 14, 46, 1.1)
		end,
	}),
}

local GUARD = P(18, 18, V(2, -36, 0), V(-4, 30, 0), V(70, 0, 20), 60, V(-20, 0, -14), 60, { rw = V(30, 0, 0) })
local Moves: { [string]: any } = {
	BiomboTinta = { Keys = { { 0.45, P(18, 12, V(-10, 54, 0), V(4, -40, 0), V(70, 50, 0), 40, V(20, 0, -30), 50) }, { 1, P(14, 16, V(4, -44, 0), V(-4, 34, 0), V(96, -20, 50), 6, V(10, 0, -44), 40), true }, { 1.6, P(14, 16, V(4, -44, 0), V(-4, 34, 0), V(96, -20, 50), 6, V(10, 0, -44), 40) } } }, -- uma pincelada larga de lado a lado
	TracoRapido = { Keys = { { 0.7, P(24, 16, V(0, -60, 0), V(0, 50, 0), V(30, -40, 70), 30, V(-20, 0, -20), 60) }, { 1, P(28, 30, V(-14, 56, 0), V(8, -46, 0), V(100, 60, 0), 4, V(-30, 0, -40), 30, { ahead = 0.4 }), true }, { 1.4, P(26, 28, V(-10, 48, 0), V(6, -40, 0), V(94, 56, 0), 12, V(-26, 0, -36), 36, { ahead = 0.3 }) }, { 1.8, GUARD } } },
	PocoTinta = { Legs = true, Keys = { { 0.6, D(70, 10, V(-30, 0, 0), V(24, 0, 0), V(30, 0, 30), 60, 0) }, { 1, P(34, 26, V(-10, 46, 0), V(6, -38, 0), V(110, 50, 0), 6, V(-20, 0, -60), 20, { up = 0.3 }), true }, { 1.4, GUARD } } },
	LagoCarpas = { Legs = true, Shake = 0.8, Keys = { { 0.7, P(20, 14, V(10, -10, 0), V(-14, 8, 0), V(170, 0, 10), 20, V(-20, 0, -30), 50) }, { 1, P(58, 24, V(-50, 20, 0), V(34, -16, 0), V(60, 0, 10), 4, V(-40, 0, -40), 30, { ahead = 0.4 }), true }, { 1.9, P(54, 24, V(-44, 16, 0), V(30, -12, 0), V(56, 0, 14), 10, V(-36, 0, -36), 36, { ahead = 0.3 }) } } },
	GrandeCarpa = { Legs = true, Shake = 1.4, Keys = { { 0.3, P(20, 16, V(6, -50, 0), V(-6, 42, 0), V(150, -30, 30), 20, V(-20, 0, -30), 50) }, { 0.6, P(24, 18, V(-10, 40, 0), V(4, -34, 0), V(70, 60, 0), 20, V(-20, 0, -40), 40) }, { 0.92, P(18, 18, V(12, -56, 0), V(-10, 46, 0), V(160, -40, 40), 14, V(-20, 0, -50), 30) }, { 1, P(38, 36, V(-30, 50, 0), V(18, -42, 0), V(96, 20, 0), 0, V(-40, 0, -50), 20, { ahead = 0.6 }), true }, { 2, P(34, 34, V(-24, 44, 0), V(14, -36, 0), V(92, 20, 0), 8, V(-34, 0, -46), 26, { ahead = 0.5 }) } } },
}
Moves.TresTracos, Moves.NadoCarpa, Moves.BorraoVivo, Moves.QuadroFinal = Moves.TracoRapido, { Legs = true, Keys = { { 0.2, D(40, 20, V(-60, 0, 0), V(50, 0, 0), V(160, 0, 8), 4, 0) }, { 0.9, D(30, 14, V(-70, 0, 0), V(60, 0, 0), V(170, 0, 6), 2, 0, { up = 0.3 }) }, { 1, P(34, 30, V(-14, 50, 0), V(8, -42, 0), V(100, 60, 0), 4, V(-30, 0, -40), 30, { ahead = 0.5 }), true }, { 1.5, GUARD } } }, Moves.LagoCarpas, Moves.GrandeCarpa

local function brush(here: Vector3, dir: Vector3, tilt: number, way: number, size: number)
	local at = K.aim(here + V(0, 0.8, 0), dir) * ANG(0, 0, rad(tilt))
	stroke(function(u) return at * ANG(0, way * (1.3 - 2.6 * u), 0) * CF(0, 0, -size) * ANG(0, rad(-90) * way, 0) end, 1.15, 0.42, 0.1, INK)
	kit.slash(K.aim(here + dir * size * 0.55 + V(0, 0.8, 0), dir) * ANG(0, rad(90), 0) * ANG(rad(tilt), 0, 0), RED, size * 0.95, 0.24, 0.26)
	drops(here + dir * size + V(0, 0.8, 0), 3, 5)
end
local Luta: any = {
	Guard = GUARD, Sound = "Vento", Limbs = { { "RightHand" }, { "RightHand" }, { "LeftFoot" }, nil, { "RightHand" }, { "RightHand" } },
	Cuts = {
		{ { 0.16, P(20, 16, V(2, -56, 0), V(0, 46, 0), V(60, -40, 60), 30, V(-20, 0, -20), 60) }, { 0.4, P(26, 26, V(-10, 48, 0), V(6, -40, 0), V(94, 60, 0), 4, V(-24, 0, -40), 40, { ahead = 0.4 }), true }, { 1, P(22, 24, V(-6, 44, 0), V(4, -36, 0), V(84, 60, 0), 20, V(-20, 0, -30), 50, { ahead = 0.2 }) } },
		{ { 0.14, P(22, 20, V(-6, 56, 0), V(4, -46, 0), V(94, 76, 0), 40, V(-20, 0, -30), 50) }, { 0.4, P(26, 28, V(-10, -46, 0), V(4, 38, 0), V(92, -40, 50), 4, V(-24, 0, -40), 40, { ahead = 0.4 }), true }, { 1, P(22, 24, V(-6, -44, 0), V(2, 36, 0), V(80, -40, 50), 20, V(-20, 0, -30), 50, { ahead = 0.2 }) } },
		{ { 0.18, P(30, 8, V(0, -40, 0), V(0, 34, 0), V(40, 0, 40), 60, V(40, 0, -40), 60, { lh = V(50, 0, -10), lk = 100 }) }, { 0.42, P(14, 0, V(16, 40, -20), V(-8, -34, 12), V(40, 0, 60), 40, V(-20, 0, -70), 20, { lh = V(96, 20, -30), lk = 4, rk = 16, ahead = 0.4, up = 0.1 }), true }, { 1, P(16, 0, V(12, 36, -14), V(-6, -30, 8), V(40, 0, 54), 46, V(-14, 0, -60), 26, { lh = V(76, 20, -26), lk = 40, rk = 18, ahead = 0.3 }) } },
		{ { 0.2, P(48, 20, V(-34, 30, 0), V(24, -24, 0), V(30, 30, 0), 30, V(-30, 0, -20), 40) }, { 0.44, P(10, 24, V(18, -34, 0), V(-18, 28, 0), V(170, -20, 20), 4, V(-20, 0, -50), 20, { up = 0.5, ahead = 0.3 }), true }, { 1, P(16, 22, V(12, -28, 0), V(-12, 22, 0), V(156, -20, 26), 18, V(-18, 0, -40), 30, { up = 0.15, ahead = 0.3 }) } },
	},
	Flurry = { P(24, 26, V(-10, 40, 0), V(6, -34, 0), V(92, 50, 0), 4, V(-24, 0, -40), 40, { ahead = 0.4 }), P(24, 26, V(-8, -40, 0), V(4, 34, 0), V(120, -30, 40), 4, V(-24, 0, -40), 40, { ahead = 0.4 }), P(26, 28, V(-16, 30, 0), V(8, -24, 0), V(70, 40, 0), 4, V(-24, 0, -40), 40, { ahead = 0.4 }), P(24, 26, V(-6, -36, 0), V(4, 30, 0), V(90, -40, 50), 4, V(-24, 0, -40), 40, { ahead = 0.4 }) },
	Final = {
		{ 0.3, P(50, 16, V(-30, -30, 0), V(20, 24, 0), V(-20, 0, 50), 20, V(-30, 0, -20), 40) }, { 0.72, P(16, 0, V(16, -20, 0), V(-12, 16, 0), V(180, -10, 14), 6, V(-20, 0, -80), 10, { up = 3.6, rh = V(-10, 0, 6), rk = 60, lh = V(50, 0, -6), lk = 90 }) },
		{ 1, P(58, 28, V(-54, 24, 0), V(38, -18, 0), V(58, 0, 6), 0, V(-50, 0, -40), 20, { ahead = 0.6 }), true }, { 1.55, P(48, 26, V(-38, 18, 0), V(26, -14, 0), V(54, 0, 10), 14, V(-40, 0, -36), 30, { ahead = 0.5 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, _color) brush(here, dir, ({ 12, -16, 40, 0, 86 })[step] or 0, if step == 2 then -1 else 1, if step >= 3 then 4.8 else 4) end,
		flurry = function(here, dir, n, _color) brush(here + V(0, rand(-0.4, 0.8), 0), dir, n * 70 % 180 - 90, if n % 2 == 0 then -1 else 1, 4) end,
		final = function(center, ground, dir, radius, _color)
			splash(center, ground, radius * 0.9)
			splat(ground, radius * 0.8, 2.2, INK)
			splat(ground + V(0, 0.12, 0), radius * 0.35, 2, RED)
			drops(center + V(0, 2, 0), radius, 20)
			leap(ground, dir, 2.6, 9, 9, 0.7, RED)
		end,
	}),
}

-- ROUPA: quimono claro manchado de tinta, coque com pincel e um pincel enorme na mão
local WOOD = Color3.fromRGB(120, 72, 46)
local function Traje(add: any)
	add("Torso", "Block", V(2.12, 2.04, 1.12), CF(0, 0, 0), PAPER, Enum.Material.Fabric)
	add("Torso", "Block", V(2.16, 0.4, 1.18), CF(0, -0.56, 0), INK, Enum.Material.Fabric)
	add("Torso", "Block", V(0.8, 0.8, 0.3), CF(0, -0.46, 0.68), RED, Enum.Material.Fabric)
	for _, way in ipairs({ -1, 1 }) do
		add("Torso", "Block", V(0.22, 1.5, 1.16), CF(way * 0.26, 0.34, 0) * ANG(0, 0, rad(way * 16)), INK, Enum.Material.Fabric)
		local arm, leg = if way < 0 then "LeftArm" else "RightArm", if way < 0 then "LeftLeg" else "RightLeg"
		add(arm, "Block", V(1.1, 0.9, 1.1), CF(0, 0.56, 0), PAPER, Enum.Material.Fabric)
		add(arm, "Block", V(1.3, 0.9, 1.5), CF(0, -0.26, 0.14), PAPER, Enum.Material.Fabric)
		add(arm, "Block", V(1.32, 0.24, 1.52), CF(0, -0.62, 0.14), INK, Enum.Material.Fabric)
		add(leg, "Block", V(1.08, 1.7, 1.08), CF(0, 0.18, 0), Color3.fromRGB(52, 56, 88), Enum.Material.Fabric)
		add("Head", "Gota", V(0.6, 1.1, 0.7), CF(way * 0.5, 0, 0.2) * ANG(rad(80), 0, 0), INK) -- mechas ao lado do rosto
	end
	for i, at in ipairs({ CF(0.55, 0.3, 0.57), CF(-0.5, -0.1, 0.57), CF(-0.7, 0.5, -0.57) }) do
		add("Torso", if i % 2 == 0 then "Respingo1" else "Respingo2", V(0.34, 0.2, 0.34), at * ANG(rad(90), i, 0), INK, Enum.Material.Fabric)
	end
	add("Head", "Ball", V(1.34, 1.1, 1.34), CF(0, 0.2, 0.1), INK)
	add("Head", "Ball", V(0.66, 0.66, 0.66), CF(0, 0.86, 0.3), INK)
	add("Head", "Cylinder", V(1.7, 0.1, 0.1), CF(0, 0.86, 0.3) * ANG(0, rad(20), rad(16)), RED, Enum.Material.Wood)
	add("RightHand", "Cylinder", V(3.6, 0.24, 0.24), CF(0, 0, -0.4) * ANG(0, rad(90), 0), WOOD, Enum.Material.Wood)
	add("RightHand", "Cylinder", V(0.3, 0.42, 0.42), CF(0, 0, -2.2) * ANG(0, rad(90), 0), RED, Enum.Material.Metal)
	add("RightHand", "Gota", V(0.7, 0.7, 0.62), CF(0, 0, -2.75), PAPER, Enum.Material.Fabric)
	add("RightHand", "Gota", V(0.5, 0.5, 0.42), CF(0, 0, -3.1), INK, Enum.Material.Fabric)
end

return { Element = Element, Vfx = Vfx, Poses = Moves, Luta = Luta, Traje = Traje }
