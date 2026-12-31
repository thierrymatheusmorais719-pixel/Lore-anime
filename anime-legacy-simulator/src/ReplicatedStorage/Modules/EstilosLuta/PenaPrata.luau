--!strict
-- PenaPrata (ModuleScript) — ReplicatedStorage > Modules > EstilosLuta
-- Jeito de lutar no clique: a guarda, a sequência de cortes e o que se vê em cada um. Quem usa está em PowerConfig.Expansao (Base).

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P = Poses.P
local rad, sin, cos = math.rad, math.sin, math.cos
local SILVER, LILAC, SNOW = Color3.fromRGB(206, 212, 236), Color3.fromRGB(176, 170, 255), Color3.fromRGB(250, 250, 255)
local function tone(i: number): Color3
	return if i % 3 == 0 then LILAC elseif i % 3 == 1 then SNOW else SILVER
end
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
local function quill(along: (t: number) -> CFrame, size: Vector3, time: number, roll: number, color: Color3)
	K.swarm({ n = 1, mesh = "Pena", size = size, color = color, life = time, trail = size.X * 0.6, glow = LILAC, at = function(_, t) return along(t) * ANG(0, 0, roll) end, scale = function(t) return math.min(1, 0.4 + t * 6) end })
end
local GUARD = P(26, 30, V(-4, -46, 0), V(2, 40, 0), V(64, 14, 4), 36, V(-46, 0, -16), 60, { rw = V(-20, 0, 0) })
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
				kit.slash(at * ANG(0, rad(90), 0) * ANG(rad(({ 14, -13, 4, 0, 20 })[step] or 0), 0, 0), SNOW, if step >= 3 then 5.4 else 4.6, 0.42, 0.28)
				kit.slash(at * ANG(0, rad(90), 0) * ANG(rad(({ 14, -7, -2, 0, 26 })[step] or 0), 0, 0), color, if step >= 3 then 4.8 else 4, 0.22, 0.34)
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

return { Luta = Luta }
