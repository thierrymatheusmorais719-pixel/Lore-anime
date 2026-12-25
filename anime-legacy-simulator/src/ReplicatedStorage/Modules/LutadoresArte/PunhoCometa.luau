--!strict
-- PunhoCometa (ModuleScript) — ReplicatedStorage > Modules > LutadoresArte
-- Desenho do Punho Cometa: estrelas de cinco pontas, caudas de cometa e órbitas; boxe de verdade (guarda alta, jab, direto, gancho). Só no CLIENTE.

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P = Poses.P
local rad, sin, cos = math.rad, math.sin, math.cos
local BLUE, SUN, WHITE = Color3.fromRGB(92, 152, 255), Color3.fromRGB(255, 226, 96), Color3.fromRGB(244, 248, 255)
local function star(i: number): Color3
	return if i % 3 == 0 then WHITE elseif i % 3 == 1 then SUN else BLUE
end

local function scatter(p: Vector3, size: number, n: number) -- estrelas que saltam girando
	K.swarm({ n = K.many(n), mesh = "Estrela", size = function(i) return size * (if i % 2 == 0 then 0.14 else 0.09) end, color = star, life = 0.5, trail = 0.3, glow = SUN, at = function(i, t)
		local dir = K.polar(i / n * TAU, 1, sin(i * 2.6) * 0.8)
		return CF(p + dir * size * (0.1 + 0.9 * K.out(t))) * ANG(t * 5 + i, i, t * 8)
	end })
end
local function pop(cf: CFrame, size: number, color: Color3, life: number) -- estrela do impacto: aparece, gira e some
	K.swarm({ n = 1, mesh = "Estrela", size = size, color = color, life = life, at = function(_, t) return cf * ANG(0, 0, t * 1.6) end, scale = function(t) return K.rise(math.min(1, t * 4)) * (if t > 0.5 then 1 - (t - 0.5) * 2 else 1) end })
end
-- cometa: estrela na ponta e cauda de gotas azuis
local function comet(along: (t: number) -> CFrame, size: number, time: number)
	K.swarm({ n = 1, mesh = "Estrela", size = size, color = SUN, life = time, trail = size * 0.8, glow = WHITE, at = function(_, t) return along(t) * ANG(0, 0, t * time * 16) end, scale = function(t) return math.min(1, 0.4 + t * 6) end })
	K.swarm({ n = 7, mesh = "Gota", size = function(i) return V(1, 1, 2.2) * size * (0.85 - i * 0.07) end, color = function(i) return if i == 1 then WHITE elseif i % 2 == 0 then BLUE else SUN end, alpha = 0.15, life = time, at = function(i, t)
		local q = i * 2.4 + t * time * 12
		local r = if i == 1 then 0 else size * 0.34
		return along(t) * CF(cos(q) * r, sin(q) * r, size * (0.5 + i * 0.3))
	end, scale = function(t) return math.min(1, 0.3 + t * 5) end })
end
local function smack(p: Vector3, ground: Vector3, size: number, dir: Vector3?)
	pop(K.aim(p, dir or V(0, 0, 1)), size * 0.34, SUN, 0.32)
	kit.ring(K.aim(p, dir or V(0, 0, 1)) * ANG(rad(90), 0, 0), WHITE, size * 0.15, size * 0.75, 0.24, size * 0.09)
	scatter(p, size, 8)
	kit.streaks(p, BLUE, 8, size * 5, size * 0.12)
	if p.Y - ground.Y < size then kit.dust(ground, size * 0.4, kit.soil(ground).color) end
end

local Element: K.Element = {
	trail = function(host, size, c, hot)
		return { kit.emitter(kit.at(host), kit.TEX.spark, hot, { Rate = 40, Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(1, 5), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.3, 1, 0), Color = ColorSequence.new(hot, c), LightEmission = 1 }) }
	end,
	charge = function(p, size, time, _c, _hot)
		K.swarm({ n = K.many(8), mesh = "Estrela", size = size * 0.12, color = star, life = time + 0.05, at = function(i, t)
			local q = i * 2.4 + t * 8
			return CF(p + K.polar(q, size * (1.15 - t), sin(i * 2 + t * 5) * size * 0.4 * (1 - t))) * ANG(0, q, t * 9)
		end, scale = function(t) return K.show(t, 0.3, 0.92) end })
	end,
	impact = function(p, ground, size, _c, _hot) smack(p, ground, size) end,
	path = function(ground, dir, size, _k, c, _hot)
		kit.cutLine(ground + V(0, 0.15, 0), dir, size * 0.9, 0.4, c, 0.5)
		pop(CF(ground + V(0, 0.8, 0)) * ANG(0, rand(0, TAU), 0), 0.8, SUN, 0.6)
	end,
}

local function step(size: number, extra: number): K.Draw
	return K.dash({
		ghosts = BLUE,
		leave = function(s, ground) kit.groundRing(ground, s.c, 7, 0.3, 0.6); scatter(s.pos, 5, 7) end,
		ride = function(_, along, time)
			comet(function(t) return along(math.min(1, t * 1.06)) * CF(0.8, 0.8, -2.4) end, size, time + 0.1)
			K.swarm({ n = extra, mesh = "Estrela", size = 1, color = star, life = time + 0.5, at = function(i, t) -- ficam no caminho e apagam
				return along(i / extra) * CF(sin(i * 2.4) * 2.4, cos(i * 1.7) * 1.8, 0) * ANG(0, t * 3, t * 6 + i)
			end, scale = function(t) return K.show(t, 0.3, 0.5) end })
		end,
		arrive = function(s, goal, ground)
			smack(goal, ground, 10, s.dir)
			kit.flash(goal, SUN, 1.8)
			kit.groundRing(ground, s.hot, 9, 0.35, 0.7)
		end,
	})
end

local Vfx: { [string]: K.Draw } = {
	JabEstelar = K.bolts({ mesh = "Estrela", size = 1.7, color = star, curve = function(i) return V(if i == 3 then 0 elseif i == 2 then 1.6 else -1.6, 0.6, 0) end, path = function(_, _, t) return ANG(0, 0, t * 24) end,
		leave = function(from, i) kit.ring(CF(from) * ANG(rad(90), 0, 0), if i == 3 then SUN else BLUE, 0.6, 3, 0.2, 0.4) end,
		hit = function(goal, ground, i) smack(goal, ground, if i == 3 then 8 else 5) end }),
	PassoCometa = step(1.9, 6),
	PassoGaleria = step(2.8, 18),
	SequenciaOrbita = K.burst({
		cast = function(s, _, radius, time) Element.charge(s.pos, radius * 0.5, time, s.c, s.hot) end,
		hit = function(s, ground, radius, i)
			local time = s.ability.Hits * s.ability.Interval + 0.3
			if i == 1 then -- órbitas inclinadas em volta do alvo
				for ring = 1, 3 do
					local tilt = CF(s.pos) * ANG(rad(ring * 50 - 100), ring, rad(ring * 24))
					K.swarm({ n = 2, mesh = "Estrela", size = 1.3, color = star, life = time, trail = 1, glow = if ring == 2 then SUN else BLUE, at = function(k, t)
						return tilt * CF(K.polar(k * math.pi + t * time * 12, radius * 0.75))
					end })
				end
			end
			local dir = K.polar(i * 2.4, 1, rand(-0.2, 0.5)).Unit
			Formas.thrust(s.pos + dir * radius * 0.9, -dir, radius * 0.8, 0.8, if i % 2 == 0 then BLUE else SUN, 0.18)
			smack(s.pos + dir * radius * 0.2, ground, 6, dir)
		end,
		finish = function(s, ground, radius)
			pop(K.aim(s.pos, s.dir), radius * 0.5, SUN, 0.45)
			scatter(s.pos, radius, 18)
			kit.groundRing(ground, s.hot, radius, 0.35, 0.8)
		end,
	}),
	NocauteMeteoro = K.lane({
		cast = function(s, ground, _, time)
			local hand = K.aim(s.pos + V(0, 0.8, 0), s.dir) * CF(1.4, 0, 1.4)
			Element.charge(hand.Position, 9, time, s.c, s.hot)
			K.swarm({ n = 1, mesh = "Estrela", size = 2.6, color = SUN, life = time, at = function(_, t) return hand * ANG(0, 0, t * t * 26) end, scale = function(t) return 0.1 + 0.9 * t end })
			for i = 1, 3 do task.delay(time * i / 4, function() kit.ring(hand * ANG(rad(90), 0, 0), if i == 2 then SUN else BLUE, 5, 0.5, 0.26, 0.5) end) end
			kit.cracks(ground, 8, s.c, 8, time + 0.6)
		end,
		launch = function(s, along, width, time)
			comet(function(t) return along(t) * CF(0, 1.4, 0) end, width * 0.42, time)
			for i = 0, 3 do kit.ring(K.aim(s.pos + s.dir * (4 + i * 5) + V(0, 1.4, 0), s.dir) * ANG(rad(90), 0, 0), if i % 2 == 0 then WHITE else BLUE, 2, 9 + i * 2, 0.34 + i * 0.06, 1) end
			kit.flash(s.pos + s.dir * 4, WHITE, 3.4)
		end,
		step = function(s, ground, k, width)
			kit.cutLine(ground + V(0, 0.2, 0), s.dir, 8, width * 0.16, s.hot, 0.8)
			scatter(ground + V(0, 2, 0), width * 0.5, 5)
			kit.debris(ground, width * 0.35, 4, 34, 0.9)
			kit.dust(ground, width * 0.4 * (0.6 + k * 0.4), kit.soil(ground).color)
		end,
		finish = function(s, goal, ground, width)
			smack(goal, ground, width * 1.4, s.dir)
			pop(K.aim(goal + V(0, 3, 0), s.dir), width * 0.75, SUN, 0.6)
			kit.pillar(ground, s.c, s.hot, 2.6, 46)
			kit.groundRing(ground, s.hot, width * 1.7, 0.5, 1.4)
			kit.cracks(ground, width, s.c, 11, 2)
		end,
	}),
	GuardaCometa = K.guard({
		faces = true,
		ring = {
			{ mesh = "Estrela", n = 5, size = 1.1, color = star, at = function(i, n, _, clock) local q = i / n * TAU + clock * 3; return CF(cos(q) * 2.6, 0.8 + sin(q) * 2.6, -2) * ANG(0, 0, q) end },
			{ mesh = "Estrela", n = 1, size = V(3, 3, 0.8), color = function(_) return BLUE end, at = function(_, _, _, clock) return CF(0, 0.8, -2.2) * ANG(0, 0, clock * 1.4) end },
		},
		start = function(s, ground) kit.groundRing(ground, s.c, 7, 0.35, 0.5) end,
		broken = function(s, ground, radius)
			comet(function(t) return CF(s.pos + V(0, t * 14, 0)) * ANG(rad(90), 0, 0) end, 3.4, 0.34) -- o gancho
			smack(s.pos + V(0, 2, 0), ground, radius, s.dir)
			kit.groundRing(ground, s.hot, radius, 0.4, 1)
			kit.cracks(ground, radius * 0.6, s.c, 8, 1.6)
		end,
	}),
	JabConstelacao = K.chain({ link = function(s, from, to, i)
		K.wire({ from, to }, if i % 2 == 0 then WHITE else BLUE, 0.2, 0.7, 0) -- a linha da constelação fica acesa
		comet(function(t) return K.aim(from:Lerp(to, t), to - from) end, 1.6, 0.1)
		pop(CF(to), 2.6, SUN, 0.8)
		smack(to, K.floor(to), 5, s.dir)
	end }),
	CemEstrelas = K.cone({ blow = function(s, mouth, open)
		local far = s.ability.Range
		for i = 1, K.many(26) do
			task.delay(i * 0.016, function()
				local at = K.aim(mouth, s.dir) * ANG(0, rand(-open, open) * 0.85, 0) * ANG(rand(-0.08, 0.2), 0, 0)
				comet(function(t) return at * CF(0, 0, -far * t) end, rand(0.9, 1.6), 0.2)
				if i % 3 == 0 then
					task.wait(0.17)
					local p = (at * CF(0, 0, -far * 0.9)).Position
					smack(p, K.floor(p), 6, s.dir)
				end
			end)
		end
		for i = 0, 2 do kit.ring(K.aim(mouth + s.dir * i * 3, s.dir) * ANG(rad(90), 0, 0), if i == 1 then SUN else WHITE, 1, 5 + i * 3, 0.3, 0.7) end
	end }),
	QuedaCometa = K.burst({
		cast = function(s, ground, radius, time)
			local from = ground + V(0, 90, 0) - s.dir * 60
			comet(function(t) return K.aim(from:Lerp(ground + V(0, 4, 0), t ^ 2.4), ground - from) end, radius * 0.42, time + 0.02)
			kit.sigil(ground, s.c, s.hot, radius * 0.8, time)
			K.swarm({ n = 5, mesh = "Estrela", size = 2.4, color = star, life = time, at = function(i, t) return CF(ground + K.polar(i / 5 * TAU + t * 3, radius * (1 - t * 0.7), 1)) * ANG(rad(90), 0, 0) end })
		end,
		hit = function(s, ground, radius)
			kit.flash(ground + V(0, 5, 0), WHITE, 6)
			smack(ground + V(0, 4, 0), ground, radius, V(0, 1, 0.001))
			K.swarm({ n = 1, mesh = "Estrela", size = V(1, 1, 0.3) * radius * 0.6, color = SUN, life = 1.1, at = function(_, t) return CF(ground + V(0, 0.5, 0)) * ANG(rad(90), 0, 0) * ANG(0, 0, t * 0.8) end, fade = 0.5 }) -- estrela marcada no chão
			scatter(ground + V(0, 3, 0), radius * 1.2, 26)
			kit.pillar(ground, s.c, s.hot, 4.4, 70)
			kit.groundRing(ground, s.hot, radius * 1.2, 0.55, 2)
			kit.groundRing(ground, s.c, radius * 0.8, 0.4, 1.4)
			kit.cracks(ground, radius * 0.9, s.c, 13, 2.6)
			kit.rocks(ground, radius * 0.6, 14, 2)
			kit.debris(ground, radius * 0.6, 22, 60, 1.3)
			kit.dust(ground, radius, kit.soil(ground).color)
		end,
	}),
}

local GUARD = P(30, 22, V(-12, -28, 0), V(6, 22, 0), V(84, 26, 0), 128, V(92, 14, 0), 104)
local Moves: { [string]: any } = {
	GuardaCometa = { Keys = { { 0.45, P(16, 16, V(-8, 20, 0), V(6, -14, 0), V(60, 20, 0), 120, V(70, -10, 0), 118) }, { 1, P(26, 20, V(-20, -16, 0), V(16, 14, 0), V(80, 26, 0), 126, V(92, -20, 0), 120), true }, { 1.6, P(26, 20, V(-20, -16, 0), V(16, 14, 0), V(80, 26, 0), 126, V(92, -20, 0), 120) } } }, -- guarda alta de boxe: cotovelos fechados e queixo baixo
	JabEstelar = { Keys = { { 0.6, GUARD }, { 1, P(28, 32, V(-16, -34, 0), V(8, 28, 0), V(84, 26, 0), 130, V(95, 0, 0), 0, { ahead = 0.4 }), true }, { 1.1, GUARD }, { 1.13, P(28, 32, V(-16, -34, 0), V(8, 28, 0), V(84, 26, 0), 130, V(95, 0, 0), 0, { ahead = 0.4 }), true }, { 1.22, P(32, 26, V(-10, -44, 0), V(6, 36, 0), V(60, 20, 30), 130, V(90, 14, 0), 110) }, { 1.26, P(30, 38, V(-24, 48, 0), V(12, -40, 0), V(95, 0, 0), 0, V(80, -20, 0), 130, { ahead = 0.6 }), true }, { 1.7, GUARD } } },
	PassoCometa = { Legs = true, Keys = { { 0.3, P(48, 26, V(-36, -40, 0), V(26, 34, 0), V(30, 0, 40), 130, V(80, 0, -10), 110) }, { 0.9, P(46, 30, V(-40, -44, 0), V(30, 36, 0), V(10, 0, 40), 130, V(84, 0, -10), 110) }, { 1, P(34, 42, V(-30, 50, 0), V(18, -42, 0), V(95, 0, 0), 0, V(70, -20, 0), 130, { ahead = 0.8 }), true }, { 1.5, GUARD } } },
	SequenciaOrbita = { Legs = true, Shake = 1, Keys = { { 0.8, GUARD }, { 1, P(30, 32, V(-18, -34, 0), V(8, 28, 0), V(84, 26, 0), 130, V(95, 0, 0), 0, { ahead = 0.4 }), true }, { 1.1, P(32, 36, V(-24, 44, 0), V(12, -36, 0), V(95, 0, 0), 0, V(84, -26, 0), 130, { ahead = 0.5 }), true }, { 1.2, P(34, 30, V(-14, -50, 0), V(6, 42, 0), V(80, 20, 0), 130, V(88, 60, 0), 86, { ahead = 0.4 }), true }, { 1.3, P(34, 30, V(-14, 50, 0), V(6, -42, 0), V(88, -60, 0), 86, V(80, -20, 0), 130, { ahead = 0.4 }), true }, { 1.42, P(30, 32, V(-18, -34, 0), V(8, 28, 0), V(84, 26, 0), 130, V(95, 0, 0), 0, { ahead = 0.4 }), true }, { 1.56, P(20, 26, V(12, 34, 0), V(-14, -28, 0), V(140, 0, 0), 40, V(80, -20, 0), 130, { up = 0.4, ahead = 0.4 }), true }, { 2, GUARD } } },
	NocauteMeteoro = { Legs = true, Shake = 1.8, Keys = { { 0.4, P(40, 26, V(-14, -50, 0), V(6, 42, 0), V(30, 0, 40), 130, V(90, 0, 0), 90) }, { 0.92, P(48, 28, V(-14, -76, 0), V(6, 64, 0), V(-20, 0, 50), 120, V(96, 0, 0), 60) }, { 1, P(38, 48, V(-38, 58, 0), V(24, -50, 0), V(95, 0, 0), 0, V(40, -20, 0), 130, { ahead = 1 }), true }, { 1.9, P(36, 44, V(-32, 52, 0), V(20, -44, 0), V(92, 0, 0), 4, V(44, -20, 0), 130, { ahead = 0.8 }) } } },
	QuedaCometa = { Legs = true, Shake = 2, Keys = { { 0.4, P(36, 20, V(-16, -30, 0), V(8, 24, 0), V(40, 0, 30), 120, V(80, 0, -10), 110) }, { 0.94, P(14, 18, V(18, -16, 0), V(-28, 12, 0), V(182, 0, 6), 4, V(70, 0, -10), 120, { up = 0.2 }) }, { 1, P(56, 28, V(-54, 20, 0), V(36, -16, 0), V(56, 0, 4), 0, V(-30, 0, -40), 60, { ahead = 0.5 }), true }, { 2, P(50, 26, V(-44, 16, 0), V(28, -12, 0), V(52, 0, 8), 10, V(-24, 0, -36), 66, { ahead = 0.4 }) } } },
}
Moves.JabConstelacao, Moves.PassoGaleria, Moves.CemEstrelas = Moves.JabEstelar, Moves.PassoCometa, Moves.SequenciaOrbita

local Luta: any = {
	Guard = GUARD, Sound = "Chute", Limbs = { { "LeftHand" }, { "RightHand" }, { "LeftHand" }, nil, { "RightHand" }, { "RightHand" } },
	Cuts = {
		{ { 0.14, P(30, 22, V(-10, -20, 0), V(4, 16, 0), V(84, 26, 0), 130, V(80, 10, 0), 130) }, { 0.34, P(28, 32, V(-16, -36, 0), V(8, 30, 0), V(84, 26, 0), 130, V(95, 0, 0), 0, { ahead = 0.4 }), true }, { 1, GUARD } }, -- jab
		{ { 0.16, P(34, 26, V(-10, -46, 0), V(4, 38, 0), V(60, 20, 30), 132, V(90, 14, 0), 110) }, { 0.4, P(30, 38, V(-24, 48, 0), V(12, -40, 0), V(95, 0, 0), 0, V(80, -20, 0), 130, { ahead = 0.6 }), true }, { 1, P(30, 30, V(-14, 24, 0), V(6, -18, 0), V(86, 14, 0), 70, V(84, 0, 0), 124, { ahead = 0.3 }) } }, -- direto
		{ { 0.18, P(38, 22, V(-12, 40, 0), V(6, -32, 0), V(84, 20, 0), 130, V(60, 10, -50), 90) }, { 0.42, P(32, 26, V(-10, -52, 0), V(4, 44, 0), V(84, 26, 0), 130, V(92, 64, 0), 84, { ahead = 0.4 }), true }, { 1, P(30, 24, V(-10, -40, 0), V(4, 32, 0), V(84, 26, 0), 130, V(88, 50, 0), 94, { ahead = 0.2 }) } }, -- cruzado
		{ { 0.2, P(56, 20, V(-26, -30, 0), V(18, 24, 0), V(10, 0, 20), 90, V(88, 10, 0), 124) }, { 0.44, P(12, 24, V(18, 40, 0), V(-20, -34, 0), V(156, 0, 0), 46, V(80, -10, 0), 130, { up = 0.7, ahead = 0.3 }), true }, { 1, P(20, 24, V(8, 30, 0), V(-10, -24, 0), V(146, 0, 4), 60, V(80, -10, 0), 130, { up = 0.2, ahead = 0.3 }) } }, -- gancho
	},
	Flurry = { P(28, 34, V(-18, -36, 0), V(8, 30, 0), V(84, 26, 0), 130, V(95, 0, 0), 0, { ahead = 0.4 }), P(30, 36, V(-22, 42, 0), V(10, -34, 0), V(95, 0, 0), 0, V(84, -26, 0), 130, { ahead = 0.5 }), P(38, 30, V(-30, -30, 0), V(18, 24, 0), V(80, 26, 0), 130, V(76, 0, 0), 4, { ahead = 0.4 }), P(38, 30, V(-30, 34, 0), V(18, -28, 0), V(76, 0, 0), 4, V(80, -26, 0), 130, { ahead = 0.4 }) },
	Final = {
		{ 0.3, P(52, 22, V(-30, -40, 0), V(20, 34, 0), V(20, 0, 30), 120, V(84, 0, 0), 120) }, { 0.72, P(24, 10, V(4, -60, 0), V(4, 50, 0), V(120, 0, 40), 110, V(96, 0, 0), 60, { up = 3.2, rh = V(-20, 0, 4), rk = 80, lh = V(60, 0, -4), lk = 80 }) },
		{ 1, P(52, 40, V(-54, 44, 0), V(38, -36, 0), V(66, 0, 0), 0, V(60, -20, 0), 130, { ahead = 0.8 }), true }, { 1.55, P(46, 36, V(-40, 34, 0), V(28, -28, 0), V(62, 0, 4), 12, V(64, -16, 0), 130, { ahead = 0.6 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, _color)
			local up = if step == 5 then 3.6 else 0
			local goal = here + dir * 4.6 + V(0, 0.9 + up, 0)
			Formas.thrust(here + dir * 1.4 + V(0, if step == 5 then -1 else 0.9, 0), (goal - here).Unit, 6, 0.8, if step % 2 == 0 then SUN else BLUE, 0.18)
			smack(goal, K.floor(goal), if step >= 3 then 5 else 3.8, dir)
		end,
		flurry = function(here, dir, n, _color)
			local off = K.side(dir) * rand(-1, 1) + V(0, rand(0, 1.4), 0)
			Formas.thrust(here + dir * 1.4 + off, dir, rand(5, 7), 0.6, if n % 2 == 0 then SUN else BLUE, 0.14)
			pop(K.aim(here + dir * 5.4 + off, dir), 1, star(n), 0.24)
		end,
		final = function(center, ground, _dir, radius, color)
			comet(function(t) return CF(center + V(0, 9 - 8 * t, 0)) * ANG(rad(-90), 0, 0) end, 2.8, 0.1)
			smack(center, ground, radius * 0.9, V(0, 1, 0.001))
			K.swarm({ n = 1, mesh = "Estrela", size = V(1, 1, 0.3) * radius * 0.42, color = SUN, life = 0.9, fade = 0.5, at = function(_, t) return CF(ground + V(0, 0.4, 0)) * ANG(rad(90), 0, 0) * ANG(0, 0, t) end })
			kit.cracks(ground, radius * 0.7, color, 9, 1.8)
			kit.rocks(ground, radius * 0.4, 8, 1)
		end,
	}),
}

-- ROUPA: calção e faixa de lutador, luvas grandes, faixa na cabeça e meia capa com estrelas
local NAVY, IVORY = Color3.fromRGB(30, 44, 104), Color3.fromRGB(240, 240, 246)
local function Traje(add: any)
	add("Torso", "Block", V(2.1, 1.3, 1.1), CF(0, 0.36, 0), IVORY, Enum.Material.Fabric)
	add("Torso", "Block", V(2.14, 0.5, 1.14), CF(0, -0.62, 0), SUN, Enum.Material.Fabric)
	add("Torso", "Estrela", V(0.42, 0.42, 0.42), CF(0, -0.6, -0.62), NAVY, Enum.Material.Metal)
	add("Torso", "Estrela", V(0.5, 0.5, 0.3), CF(0, 0.42, -0.58), BLUE, Enum.Material.Neon)
	add("Torso", "Block", V(2.3, 0.24, 1.3), CF(0, 0.96, 0), NAVY, Enum.Material.Fabric)
	add("Torso", "Block", V(2.1, 2.2, 0.1), CF(0, -0.1, 0.74) * ANG(rad(-10), 0, 0), NAVY, Enum.Material.Fabric, function(clock) return ANG(sin(clock * 2.2) * 0.05, 0, 0) end)
	for i = 1, 4 do
		add("Torso", "Estrela", V(0.2, 0.2, 0.2), CF(({ -0.6, 0.5, -0.2, 0.7 })[i], ({ 0.4, 0.1, -0.5, -0.8 })[i], 0.8 - ({ 0.4, 0.1, -0.5, -0.8 })[i] * 0.18), SUN, Enum.Material.Neon)
	end
	for _, way in ipairs({ -1, 1 }) do
		local arm, leg = if way < 0 then "LeftArm" else "RightArm", if way < 0 then "LeftLeg" else "RightLeg"
		add(arm, "Punho", V(1.08, 1.08, 0.86), CF(0, -0.98, 0) * ANG(rad(-90), 0, 0), if way < 0 then BLUE else SUN)
		add(arm, "Block", V(1.1, 0.4, 1.1), CF(0, -0.36, 0), IVORY, Enum.Material.Fabric)
		add(leg, "Block", V(1.1, 1.1, 1.1), CF(0, 0.5, 0), NAVY, Enum.Material.Fabric)
		add(leg, "Block", V(0.1, 1.12, 0.4), CF(way * 0.53, 0.5, 0), SUN, Enum.Material.Fabric)
		add(leg, "Block", V(1.06, 0.7, 1.06), CF(0, -0.68, 0), IVORY, Enum.Material.Fabric)
	end
	add("Head", "Cylinder", V(0.24, 1.3, 1.3), CF(0, 0.26, 0) * ANG(0, 0, rad(90)), BLUE, Enum.Material.Fabric)
	add("Head", "Estrela", V(0.24, 0.24, 0.3), CF(0, 0.28, -0.66), SUN, Enum.Material.Neon)
	for i = -1, 1 do
		add("Head", "Gota", V(0.7, 0.6, 0.55), CF(i * 0.34, 0.62, 0.1) * ANG(rad(-30), rad(i * -30), 0), if i == 0 then IVORY else Color3.fromRGB(206, 216, 240))
	end
end

return { Element = Element, Vfx = Vfx, Poses = Moves, Luta = Luta, Traje = Traje }
