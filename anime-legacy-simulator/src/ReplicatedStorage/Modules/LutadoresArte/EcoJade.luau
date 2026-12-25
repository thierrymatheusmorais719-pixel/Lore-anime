--!strict
-- EcoJade (ModuleScript) — ReplicatedStorage > Modules > LutadoresArte
-- Desenho do Eco de Jade: folhas-lâmina, flor de lótus e ecos de luz; luta de chutes girados. Só no CLIENTE.

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local Movimento = require(script.Parent.Parent:WaitForChild("VfxMovimento"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P, D = Poses.P, Poses.D
local rad, sin, cos = math.rad, math.sin, math.cos
local DEEP, LEAF, PALE = Color3.fromRGB(24, 142, 104), Color3.fromRGB(74, 226, 150), Color3.fromRGB(222, 255, 190)
local function green(i: number): Color3
	return if i % 4 == 0 then PALE elseif i % 2 == 0 then DEEP else LEAF
end
local UPRIGHT = ANG(rad(90), 0, 0) -- a folha deitada fica em pé, com a ponta para cima

--------------------------------------------------------------------------------
-- MATERIAL: folha em vez de esfera
--------------------------------------------------------------------------------
local function scatter(p: Vector3, size: number, n: number) -- folhas-lâmina abrindo em estrela
	K.swarm({ n = K.many(n), mesh = "Folha", size = function(i) return size * (if i % 2 == 0 then 0.3 else 0.22) end, color = green, life = 0.42, matte = true, trail = 0.5, glow = PALE, fade = 0.7, at = function(i, t)
		local dir = K.polar(i / n * TAU, 1, sin(i * 2.6) * 0.7)
		return K.aim(p + dir * size * (0.15 + 0.85 * K.out(t)), dir) * ANG(0, 0, i + t * 9)
	end })
end
local Element: K.Element = {
	trail = function(host, size, c, hot)
		local a = kit.at(host)
		return { kit.emitter(a, kit.TEX.glow, hot, { Rate = 50, Lifetime = NumberRange.new(0.2, 0.4), Speed = NumberRange.new(2, 7), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.2, 1, 0), Squash = kit.seq(0, 3, 1, 3),
			Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, Color = ColorSequence.new(hot, c), Transparency = kit.seq(0, 0.1, 1, 1), LightEmission = 0.8 }) }
	end,
	charge = function(p, size, time, _c, _hot)
		K.swarm({ n = K.many(9), mesh = "Folha", size = size * 0.18, color = green, life = time + 0.05, matte = true, at = function(i, t)
			local q = i * 2.4 + t * 7
			return K.aim(p + K.polar(q, size * (1.2 - t), sin(i * 3) * size * 0.4 * (1 - t)), V(-sin(q), 0.2, cos(q)))
		end, scale = function(t) return K.show(t, 0.3, 0.92) end })
	end,
	impact = function(p, ground, size, c, hot)
		scatter(p, size, 9)
		for i = 1, 2 do
			kit.slash(CF(p) * ANG(rand(-0.4, 0.4), rand(0, TAU), rand(-1.2, 1.2)), if i == 1 then c else hot, size * 0.7, size * 0.1, 0.26)
		end
		kit.sparks(p, hot, 10, size * 4)
		if p.Y - ground.Y < size then
			K.loose(p, { mesh = "Folha", n = 6, size = 0.7, spread = size * 0.8, up = 3, life = 1.6, color = green, drop = p.Y - ground.Y + 2, float = true })
			kit.dust(ground, size * 0.5, kit.soil(ground).color)
		end
	end,
	path = function(ground, dir, size, _k, c, _hot)
		kit.cutLine(ground + V(0, 0.15, 0), dir, size * 0.8, 0.2, c, 0.5)
		local lean = ANG(0, rand(0, TAU), 0) * ANG(rand(-0.4, 0.4), 0, 0)
		K.swarm({ n = 1, mesh = "Folha", size = rand(0.9, 1.5), color = LEAF, life = 0.9, matte = true, at = function(_, _t) return CF(ground + V(0, 0.9, 0)) * lean * UPRIGHT end })
	end,
}

-- lótus: `open` = 0 fechada, 1 aberta; três voltas de pétalas
local function lotus(ground: Vector3, radius: number, life: number, open: (t: number) -> number)
	local COUNT, TALL, PINK = { 8, 8, 6 }, { 0.62, 0.8, 0.9 }, { DEEP, LEAF, PALE }
	for ring = 1, 3 do
		K.swarm({ n = COUNT[ring], mesh = "Petala", size = V(1.25, 1, 1) * radius * TALL[ring], color = PINK[ring], life = life, alpha = 0.04, fade = 0.82, at = function(i, t)
			local k = open(t)
			local q = i / COUNT[ring] * TAU + ring * 0.4 + t * 0.5
			return CF(ground + K.polar(q, radius * 0.16 * (4 - ring) * (0.5 + k * 0.7), 0.1)) * ANG(0, -q - math.pi / 2, 0) * ANG(rad(10 - k * (78 - ring * 16)), 0, 0)
		end, scale = function(t) return math.min(1, t / 0.14) * (if t > 0.85 then 1 - (t - 0.85) / 0.15 * 0.4 else 1) end })
	end
end

local Vfx: { [string]: K.Draw } = {
	FolhasGuia = K.bolts({ mesh = "Folha", size = 2.6, matte = true, color = green, curve = function(i) return V(({ -7, 7, -4, 4, 0 })[(i - 1) % 5 + 1], ({ 2, 2, 5, 5, 7 })[(i - 1) % 5 + 1], 0) end,
		path = function(_, _, t) return ANG(0, 0, t * 26) end }),
	EnxameJade = K.bolts({ mesh = "Folha", size = 2, per = 3, matte = true, color = green, curve = function(i) return V(sin(i * 2.3) * 9, 2 + cos(i * 1.7) * 4, 0) end,
		path = function(_, k, t) local q = k / 3 * TAU + t * 14; return CF(cos(q) * 1.3, sin(q) * 1.3, k * 0.6) * ANG(0, 0, q) end }),
	TrocaEco = K.blink({
		leave = function(s, ground)
			local p = s.pos
			kit.groundRing(ground, s.c, 5, 0.3, 0.4)
			task.delay(0.22, function() -- o eco que ficou estoura
				scatter(p, 6, 14)
				kit.slash(CF(p) * ANG(0, 0, 0.5), s.hot, 4.5, 0.7, 0.3)
				K.loose(p, { mesh = "Folha", n = 10, size = 0.8, spread = 6, up = 4, life = 1.8, color = green, drop = 6, float = true })
			end)
		end,
		between = function(s, from, goal)
			local right = K.side(s.dir)
			K.swarm({ n = K.many(16), mesh = "Folha", size = 0.8, color = green, life = 0.34, matte = true, trail = 0.6, glow = PALE, at = function(i, t)
				local u = math.clamp(t * 1.5 - i / 16 * 0.5, 0, 1)
				return K.aim(from:Lerp(goal, u) + right * sin(u * 9 + i) * 1.6 + V(0, cos(u * 7 + i * 2) * 1.4, 0), s.dir) * ANG(0, 0, u * 12 + i)
			end })
		end,
		arrive = function(s, goal, ground)
			K.swarm({ n = K.many(10), mesh = "Folha", size = 0.9, color = green, life = 0.4, matte = true, at = function(i, t)
				local q = i / 10 * TAU + t * 5
				return K.aim(goal + K.polar(q, 0.8 + 3.4 * K.out(t), (i % 3 - 1) * 1.2), V(-sin(q), 0, cos(q)))
			end })
			kit.dust(ground, 4, kit.soil(ground).color)
			kit.sparks(goal, s.hot, 10, 24)
		end,
	}),
	RodaFolhas = K.burst({
		cast = function(s, _ground, radius, time) Element.charge(s.pos, radius * 0.5, time, s.c, s.hot) end,
		hit = function(s, ground, radius, i)
			if i == 1 then
				local time = s.ability.Hits * s.ability.Interval + 0.25
				for ring = 1, 3 do -- três anéis de lâminas, um sobe enquanto o outro desce
					local n, way = 6 + ring * 3, if ring == 2 then -1 else 1
					K.swarm({ n = n, mesh = "Folha", size = 2.6 - ring * 0.3, color = green, life = time, matte = true, trail = 1, glow = if ring == 2 then PALE else LEAF, at = function(k, t)
						local q = k / n * TAU + way * t * time * (13 - ring)
						local r = radius * (0.32 + ring * 0.2) * (0.5 + 0.5 * math.min(1, t * 5) + 0.5 * math.max(0, t - 0.85) * 6)
						return CF(s.pos + K.polar(q, r, (ring - 2) * 1.6 + sin(q * 2) * 0.5)) * ANG(0, -q + (if way > 0 then math.pi else 0), 0) * ANG(0.15, 0, way * 0.6)
					end })
				end
				kit.cracks(ground, radius * 0.6, s.c, 5, time)
			end
			Formas.arc(kit.anchor(CF(s.pos), 0.4), ANG(rand(-0.15, 0.15), 0, rand(-0.15, 0.15)), radius * 0.85, i * 1.9, 2.2, 1.1, if i % 2 == 0 then s.hot else s.c, 0.1, 0.32)
			kit.dust(ground + K.polar(i * 1.9, radius * 0.7), 4, kit.soil(ground).color)
		end,
		finish = function(s, ground, radius)
			scatter(s.pos, radius, 16)
			kit.groundRing(ground, s.hot, radius * 1.1, 0.35, 0.7)
		end,
	}),
	LotusMil = K.burst({
		cast = function(s, ground, radius, time)
			lotus(ground, radius * 0.9, time + 0.12, function(t) return 0.35 - 0.35 * K.out(t) end) -- fecha em botão
			kit.cracks(ground, radius * 0.7, s.c, 9, time + 1.5)
			K.swarm({ n = K.many(18), mesh = "Folha", size = 1.2, color = green, life = time, matte = true, at = function(i, t)
				local q = i * 2.4 + t * 6
				return K.aim(ground + K.polar(q, radius * (1.1 - t * 0.9), 1 + (i % 5) * 2.6 * t), V(-sin(q), 0.4, cos(q)))
			end })
		end,
		hit = function(s, ground, radius, i)
			if i == 1 then
				lotus(ground, radius, 2.4, function(t) return K.rise(math.min(1, t * 4.5)) end)
				kit.flash(ground + V(0, 4, 0), s.hot, 3)
			end
			local n = 10
			K.swarm({ n = n, mesh = "Folha", size = 2.8, color = green, life = 0.5, matte = true, trail = 1.2, glow = PALE, at = function(k, t) -- cada volta solta lâminas para fora
				local q = k / n * TAU + i * 0.55
				local dir = V(cos(q), 0.12, sin(q))
				return K.aim(ground + V(0, 1.5 + i * 0.8, 0) + dir * radius * (0.1 + 1.05 * K.out(t)), dir) * ANG(0, 0, t * 12)
			end })
			kit.groundRing(ground, if i % 2 == 0 then s.hot else s.c, radius * (0.6 + i * 0.11), 0.4, 0.8)
		end,
		finish = function(s, ground, radius)
			K.loose(ground + V(0, 5, 0), { mesh = "Petala", n = 26, size = 2, spread = radius * 1.1, up = 12, life = 3, color = green, drop = 16, float = true })
			kit.pillar(ground, s.c, s.hot, 2.4, 34)
		end,
	}),
	CasuloJade = K.guard({
		ring = {
			{ mesh = "Folha", n = 9, size = V(2.6, 1.6, 2.5), matte = true, color = green, at = function(i, n, _t, clock) local q = i / n * TAU + clock * 0.9; return CF(K.polar(q, 3.4 + sin(clock * 3 + i) * 0.12, 0)) * ANG(0, -q - math.pi / 2, 0) * ANG(rad(8), 0, 0) * UPRIGHT * ANG(0, 0, 0) end },
			{ mesh = "Folha", n = 6, size = 1, matte = true, color = function(_) return PALE end, at = function(i, n, _t, clock) local q = -i / n * TAU - clock * 3; return CF(K.polar(q, 4.6, sin(q * 2 + clock) * 1.4)) * ANG(0, -q, 0.4) end },
		},
		start = function(s, ground) kit.groundRing(ground, s.c, 8, 0.4, 0.6) end,
		broken = function(s, ground, radius)
			scatter(s.pos, radius, 18)
			kit.groundRing(ground, s.hot, radius, 0.4, 0.9)
			K.loose(s.pos, { mesh = "Folha", n = 14, size = 1.2, spread = radius * 0.8, up = 7, life = 2, color = green, drop = 9, float = true })
		end,
	}),
	TresEcos = K.dash({
		ghosts = LEAF,
		ride = function(s, along, time)
			local right = K.side(s.dir)
			for _, w in ipairs({ -1, 1 }) do -- os dois ecos correm ao lado
				for k = 0, 3 do
					task.delay(time * k / 4, function()
						local model = s.model
						if not model then return end
						local folder = kit.folder()
						local before = #folder:GetChildren()
						Movimento.afterimage(model, if w < 0 then LEAF else PALE, 0.4)
						local ghost = folder:GetChildren()[before + 1]
						for _, part in ipairs(if ghost then ghost:GetChildren() else {}) do
							if part:IsA("BasePart") then
								part.CFrame += right * w * 4.5
							end
						end
					end)
				end
			end
			K.swarm({ n = 9, mesh = "Folha", size = 2, color = green, life = time + 0.1, matte = true, trail = 1.2, glow = PALE, at = function(i, t)
				local lane = (i - 1) % 3 - 1
				local q = i * 2.1 + t * time * 30
				return along(math.min(1, t * 1.05)) * CF(lane * 4.5 + cos(q) * 1.7, sin(q) * 1.7, 1) * ANG(0, 0, q)
			end })
		end,
		arrive = function(s, goal, ground)
			for i = -1, 1 do
				kit.slash(K.aim(goal + K.side(s.dir) * i * 4, s.dir) * ANG(0, rad(90), i * 0.5), if i == 0 then s.hot else s.c, 6, 1.2, 0.34)
			end
			scatter(goal, 10, 16)
			kit.groundRing(ground, s.c, 11, 0.35, 0.8)
		end,
	}),
	JardimAfiado = K.strikes({
		cast = function(s, ground, radius, total)
			K.swarm({ n = K.many(16), mesh = "Folha", size = 2.2, color = green, life = total, matte = true, at = function(i, t) -- copa de folhas girando no alto
				local q = i * 2.4 + t * total * 2
				return CF(ground + K.polar(q, radius * (0.3 + (i % 4) * 0.2), 30 + sin(i + t * 9) * 2)) * ANG(0, -q, 0.3)
			end, scale = function(t) return K.show(t, 0.15, 0.85) end })
			kit.light(kit.anchor(CF(ground + V(0, 24, 0)), total), s.c, 40, total, true)
		end,
		fall = function(s, ground)
			local lean = ANG(0, rand(0, TAU), 0) * ANG(rand(-0.3, 0.3), 0, 0)
			local tall = rand(4.2, 5.6)
			K.swarm({ n = 1, mesh = "Folha", size = tall, color = if math.random() < 0.3 then PALE else LEAF, life = 1.9, matte = true, trail = 2.4, glow = PALE, fade = 0.86, at = function(_, t)
				local drop = math.max(0, 1 - t / 0.07)
				return CF(ground) * lean * CF(0, tall * 0.62 + drop * 30, 0) * ANG(rad(-90), 0, 0)
			end, scale = function() return 1 end })
			task.wait(0.13)
			kit.cracks(ground, 6, s.c, 5, 1.5)
			kit.rocks(ground, 2.4, 5, 0.7)
			scatter(ground + V(0, 1.5, 0), 6, 7)
			kit.dust(ground, 5, kit.soil(ground).color)
		end,
	}),
	BosqueAncestral = K.lane({
		cast = function(s, ground, _width, time)
			K.swarm({ n = 7, mesh = "Folha", size = 3, color = green, life = time + 0.1, matte = true, at = function(i, t)
				local q = i / 7 * TAU
				return CF(ground + K.polar(q, 5.5, -3 + 4.4 * K.out(t))) * ANG(0, -q - math.pi / 2, 0) * ANG(rad(-22), 0, 0) * UPRIGHT
			end })
			kit.cracks(ground, 9, s.c, 9, time + 0.6)
			Element.charge(s.pos, 8, time, s.c, s.hot)
		end,
		step = function(s, ground, k, width)
			local right = K.side(s.dir)
			local lean, tall = table.create(6), table.create(6)
			for i = 1, 6 do
				lean[i] = ANG(0, rand(0, TAU), 0) * ANG(rand(-0.35, 0.35), 0, 0)
				tall[i] = (5 + 7 * k) * rand(0.75, 1.2) * (1 - math.abs(i - 3.5) * 0.12)
			end
			K.swarm({ n = 6, mesh = "Folha", size = function(i) return V(0.9, 1, 1) * tall[i] end, color = green, life = 2.2, matte = true, fade = 0.88, at = function(i, t)
				local up = K.rise(math.min(1, t * 8)) - math.max(0, t - 0.8) * 5
				return CF(ground + right * (i - 3.5) * width * 0.34 + V(0, tall[i] * (up - 0.25), 0)) * lean[i] * UPRIGHT
			end, scale = function() return 1 end })
			kit.debris(ground, width * 0.5, 4, 26, 0.9)
			kit.dust(ground, width * 0.6, kit.soil(ground).color)
		end,
		finish = function(s, goal, ground, width)
			lotus(ground, width * 1.3, 2, function(t) return K.rise(math.min(1, t * 5)) end)
			scatter(goal, width * 1.4, 18)
			kit.groundRing(ground, s.hot, width * 1.6, 0.5, 1.4)
			K.loose(goal + V(0, 4, 0), { mesh = "Petala", n = 18, size = 1.8, spread = width, up = 10, life = 2.6, color = green, drop = 14, float = true })
		end,
	}),
}

--------------------------------------------------------------------------------
-- POSES
--------------------------------------------------------------------------------
local GUARD = P(24, 20, V(-6, -22, 0), V(2, 18, 0), V(52, 24, 10), 72, V(74, 10, -8), 44, { rw = V(50, 0, 0), lw = V(60, 0, 0) })
local Moves: { [string]: any } = {
	CasuloJade = { Keys = { { 0.45, P(16, 10, V(-16, 24, 0), V(12, -18, 0), V(84, 50, 0), 96, V(84, -50, 0), 96) }, { 1, P(12, 12, V(6, -14, 0), V(-6, 10, 0), V(46, 0, 58), 34, V(110, 0, -30), 40), true }, { 1.6, P(12, 12, V(6, -14, 0), V(-6, 10, 0), V(46, 0, 58), 34, V(110, 0, -30), 40) } } }, -- encolhe e abre os braços como um botão de flor
	FolhasGuia = { Keys = { { 0.6, P(26, 14, V(4, -46, 0), V(0, 38, 0), V(60, 80, 0), 86, V(70, 60, 0), 60) }, { 1, P(24, 26, V(-14, 34, 0), V(6, -28, 0), V(92, -30, 40), 4, V(-10, 0, -40), 30, { rw = V(40, 0, 0), ahead = 0.3 }), true },
		{ 1.18, P(26, 24, V(-14, -30, 0), V(6, 24, 0), V(-10, 0, 40), 30, V(92, 30, -40), 4, { lw = V(40, 0, 0), ahead = 0.3 }), true }, { 1.36, P(24, 26, V(-14, 34, 0), V(6, -28, 0), V(92, -30, 40), 4, V(-10, 0, -40), 30, { rw = V(40, 0, 0), ahead = 0.3 }), true },
		{ 1.7, GUARD } } },
	TrocaEco = { Legs = true, Keys = { { 0.6, D(34, 10, V(-20, 0, 0), V(12, 0, 0), V(76, 40, 0), 90, 60) }, { 1, P(40, 30, V(-28, 30, 0), V(18, -26, 0), V(-40, 0, 30), 10, V(-40, 0, -30), 10, { ahead = 0.3 }), true }, { 1.4, GUARD } } },
	RodaFolhas = { Legs = true, Shake = 1, Keys = { { 0.7, D(40, 0, V(-24, 0, 0), V(16, 0, 0), V(50, 60, 0), 90, 40) }, { 1, P(14, 0, V(6, 0, 0), V(-6, 0, 0), V(88, 0, 88), 4, V(88, 0, -88), 4, { up = 0.5, rk = 90, rh = V(60, 0, 20) }), true },
		{ 1.8, P(16, 0, V(4, 10, 0), V(-6, 0, 0), V(84, 0, 92), 6, V(92, 0, -84), 6, { up = 0.7, rk = 100, rh = V(70, 0, 20) }) }, { 2, P(38, 26, V(-26, 20, 0), V(18, -14, 0), V(-30, 0, 60), 8, V(-30, 0, -60), 8), true } } },
	LotusMil = { Legs = true, Shake = 1.6, Keys = { { 0.4, D(20, 0, V(-10, 0, 0), V(10, 0, 0), V(70, 50, 0), 96, 70) }, { 0.9, D(8, 0, V(14, 0, 0), V(-20, 0, 0), V(150, 24, 20), 40, 40, { up = 0.3 }) }, { 1, D(38, 24, V(-34, 0, 0), V(26, 0, 0), V(70, 0, 40), 2, -50), true },
		{ 1.9, D(34, 20, V(-26, 0, 0), V(20, 0, 0), V(64, 0, 64), 8, -40) } } },
	TresEcos = { Legs = true, Keys = { { 0.3, P(44, 26, V(-36, 30, 0), V(28, -24, 0), V(-50, 0, 24), 6, V(-50, 0, -24), 6) }, { 0.9, P(44, -26, V(-38, -20, 0), V(30, 16, 0), V(-56, 0, 20), 6, V(-56, 0, -20), 6) },
		{ 1, P(18, 0, V(-20, 50, 0), V(14, -40, 0), V(-20, 0, 60), 10, V(60, 0, -60), 20, { rh = V(92, 0, 40), rk = 10, up = 0.4, ahead = 0.5 }), true }, { 1.5, GUARD } } },
	BosqueAncestral = { Legs = true, Shake = 2, Keys = { { 0.5, D(18, 12, V(10, 0, 0), V(-14, 0, 0), V(150, 0, 30), 30, 30) }, { 0.9, D(12, 14, V(20, 0, 0), V(-20, 0, 0), V(172, 0, 16), 20, 40, { up = 0.3 }) },
		{ 1, D(56, 30, V(-56, 0, 0), V(40, 0, 0), V(66, 0, 10), 4, 60, { ahead = 0.5 }), true }, { 1.9, D(52, 28, V(-50, 0, 0), V(36, 0, 0), V(60, 0, 14), 10, 60, { ahead = 0.4 }) } } },
}
Moves.EnxameJade, Moves.JardimAfiado = Moves.FolhasGuia, Moves.LotusMil

--------------------------------------------------------------------------------
-- LUTA: palma, costas da mão, chute giratório, rajada de palmas e joelhos, chute para o alto e o machado de calcanhar
--------------------------------------------------------------------------------
local Luta: any = {
	Guard = GUARD, Sound = "Chute", Limbs = { { "LeftHand" }, { "RightHand" }, { "RightFoot" }, nil, { "RightFoot" }, { "RightFoot" } },
	Cuts = {
		{ { 0.16, P(24, 16, V(2, 34, 0), V(0, -28, 0), V(50, 20, 10), 80, V(20, 30, -10), 96) }, { 0.4, P(28, 32, V(-20, -34, 0), V(12, 28, 0), V(40, 20, 14), 90, V(94, 0, 0), 2, { lw = V(70, 0, 0), ahead = 0.4 }), true }, { 1, P(26, 28, V(-16, -28, 0), V(10, 22, 0), V(40, 20, 14), 90, V(86, 0, -4), 12, { lw = V(60, 0, 0), ahead = 0.3 }) } },
		{ { 0.16, P(26, 18, V(-10, 56, 0), V(6, -46, 0), V(84, 84, 0), 90, V(60, 0, -10), 80) }, { 0.4, P(26, -24, V(-8, -40, 0), V(6, 34, 0), V(90, -50, 60), 4, V(-20, 0, -40), 40, { ahead = 0.4 }), true }, { 1, P(24, -20, V(-6, -46, 0), V(4, 38, 0), V(82, -54, 64), 14, V(-16, 0, -36), 44, { ahead = 0.3 }) } },
		{ { 0.18, P(26, 10, V(-4, 40, 0), V(2, -34, 0), V(40, 0, 40), 60, V(50, 0, -40), 60, { rh = V(40, 0, 20), rk = 100 }) }, { 0.42, P(12, 0, V(22, -40, 24), V(-10, 34, -14), V(-20, 0, 70), 20, V(50, 0, -60), 50, { rh = V(98, -30, 34), rk = 6, lh = V(4, 0, -6), lk = 14, up = 0.2, ahead = 0.4 }), true },
			{ 1, P(14, 0, V(18, -50, 20), V(-8, 40, -12), V(-20, 0, 60), 26, V(44, 0, -54), 56, { rh = V(84, -40, 30), rk = 34, lh = V(6, 0, -6), lk = 16, up = 0.15, ahead = 0.4 }) } },
		{ { 0.2, P(44, 10, V(-30, 20, 0), V(22, -16, 0), V(30, 0, 30), 60, V(30, 0, -30), 60) }, { 0.44, P(6, 0, V(30, 0, 0), V(-26, 0, 0), V(-30, 0, 60), 10, V(-30, 0, -60), 10, { rh = V(150, 0, 4), rk = 4, lh = V(-10, 0, -4), lk = 8, up = 0.8, ahead = 0.2 }), true },
			{ 1, P(10, 0, V(22, 0, 0), V(-18, 0, 0), V(-20, 0, 56), 16, V(-20, 0, -56), 16, { rh = V(110, 0, 6), rk = 40, lh = V(-6, 0, -4), lk = 14, up = 0.45 }) } },
	},
	Flurry = {
		P(28, 30, V(-18, -34, 0), V(10, 28, 0), V(40, 10, 10), 96, V(96, 0, 0), 2, { lw = V(70, 0, 0), ahead = 0.4 }),
		P(28, -28, V(-18, 34, 0), V(10, -28, 0), V(96, 0, 0), 2, V(40, -10, -10), 96, { rw = V(70, 0, 0), ahead = 0.4 }),
		P(16, 0, V(-20, -10, 0), V(12, 8, 0), V(60, 0, 20), 90, V(60, 0, -20), 90, { rh = V(100, 0, 6), rk = 110, lh = V(0, 0, -4), lk = 16, ahead = 0.4 }),
	},
	Final = {
		{ 0.3, P(48, 14, V(-40, -30, 0), V(22, 26, 0), V(-30, 0, 30), 30, V(-30, 0, -30), 30) },
		{ 0.72, P(16, 0, V(10, 0, 0), V(6, 0, 0), V(40, 0, 100), 10, V(40, 0, -100), 10, { up = 4.4, rh = V(166, 0, 4), rk = 4, lh = V(20, 0, -6), lk = 70 }) },
		{ 1, P(50, 0, V(-40, 0, 0), V(30, 0, 0), V(-20, 0, 70), 10, V(-20, 0, -70), 10, { rh = V(64, 0, 4), rk = 6, lh = V(40, 0, -8), lk = 100, ahead = 0.6 }), true },
		{ 1.55, P(46, 24, V(-32, 6, 0), V(24, 0, 0), V(20, 0, 40), 40, V(20, 0, -40), 40, { ahead = 0.4 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, color)
			local tilt = ({ 20, -24, 4, 0, 84 })[step] or 0
			kit.slash(K.aim(here + dir * 2.4 + V(0, 0.6, 0), dir) * ANG(0, rad(90), 0) * ANG(rad(tilt), 0, 0), color, if step >= 3 then 4.4 else 3, 0.6, 0.24)
			local n = if step >= 3 then 6 else 4
			K.swarm({ n = n, mesh = "Folha", size = 0.75, color = green, life = 0.34, matte = true, trail = 0.4, glow = PALE, at = function(i, t)
				local q = (i / n - 0.5) * 2 + (t - 0.5) * 2.4
				return K.aim(here + V(0, 0.6, 0), dir) * ANG(rad(-tilt) * 0, 0, rad(tilt)) * ANG(0, -q, 0) * CF(0, 0, -3.4 - t) * ANG(0, rad(90), t * 8)
			end })
		end,
		flurry = function(here, dir, n, color)
			Formas.thrust(here + dir * 1.6 + K.side(dir) * rand(-1, 1) + V(0, rand(-0.2, 1.2), 0), dir, rand(6, 9), 0.5, if n % 2 == 0 then color else PALE, 0.16)
			scatter(here + dir * 5 + V(0, rand(-0.6, 1.2), 0), 2.4, 4)
		end,
		final = function(center, ground, dir, radius, color)
			kit.slash(K.aim(center - dir * 2 + V(0, 2, 0), dir) * ANG(0, rad(90), 0) * ANG(rad(88), 0, 0), PALE, 6.5, 1.4, 0.36)
			K.swarm({ n = 9, mesh = "Folha", size = 3.2, color = green, life = 1.3, matte = true, fade = 0.85, at = function(i, t) -- folhas brotam em volta do calcanhar
				local q = i / 9 * TAU
				return CF(ground + K.polar(q, radius * 0.4, -2 + 3.6 * K.rise(math.min(1, t * 6)))) * ANG(0, -q - math.pi / 2, 0) * ANG(rad(-30), 0, 0) * UPRIGHT
			end, scale = function() return 1 end })
			scatter(center, radius * 0.9, 12)
			kit.cracks(ground, radius * 0.7, color, 7, 1.6)
		end,
	}),
}

-- ROUPA: cachecol comprido, coroa de folhas, ombreira e lâminas nos antebraços
local function Traje(add: any)
	add("Torso", "Block", V(2.12, 0.34, 1.14), CF(0, 0.84, 0), DEEP, Enum.Material.Fabric)
	for i, x in ipairs({ -0.36, 0.3 }) do
		add("Torso", "Block", V(0.44, 1.9 + i * 0.3, 0.08), CF(x, -0.1 - i * 0.12, 0.66) * ANG(rad(-10 - i * 5), 0, rad(if i == 1 then -8 else 7)), if i == 1 then DEEP else LEAF, Enum.Material.Fabric)
	end
	for i = -2, 2 do
		add("Head", "Folha", V(0.7, 0.7, 0.62 - math.abs(i) * 0.09), CF(i * 0.22, 0.62 - math.abs(i) * 0.08, 0.32) * ANG(0, 0, rad(-i * 24)) * ANG(rad(70), 0, 0), if i == 0 then PALE else LEAF)
	end
	for i = 0, 2 do
		add("LeftArm", "Folha", V(1.1, 1, 0.62), CF(-0.42 + i * 0.1, 0.86 - i * 0.24, 0) * ANG(0, 0, rad(60 + i * 12)) * ANG(0, rad(90), 0) * ANG(rad(-20), 0, 0), if i == 1 then PALE else LEAF)
	end
	add("Torso", "Block", V(2.08, 0.22, 1.1), CF(0, -0.86, 0), Color3.fromRGB(196, 160, 84), Enum.Material.Fabric)
	for _, arm in ipairs({ "LeftArm", "RightArm" }) do
		local s = if arm == "LeftArm" then -1 else 1
		add(arm, "Block", V(1.08, 0.7, 1.08), CF(0, -0.42, 0), DEEP, Enum.Material.Fabric)
		add(arm, "Folha", V(0.8, 0.9, 0.7), CF(s * 0.6, -0.3, 0) * ANG(rad(90), 0, 0) * ANG(0, 0, rad(90)), LEAF)
	end
end

return { Element = Element, Vfx = Vfx, Poses = Moves, Luta = Luta, Traje = Traje }
