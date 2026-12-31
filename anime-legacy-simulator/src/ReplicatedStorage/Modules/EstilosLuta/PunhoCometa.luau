--!strict
-- PunhoCometa (ModuleScript) — ReplicatedStorage > Modules > EstilosLuta
-- Jeito de lutar no clique: a guarda, a sequência de cortes e o que se vê em cada um. Quem usa está em PowerConfig.Expansao (Base).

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
local GUARD = P(30, 22, V(-12, -28, 0), V(6, 22, 0), V(84, 26, 0), 128, V(92, 14, 0), 104)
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

return { Luta = Luta }
