--!strict
-- FioCobre (ModuleScript) — ReplicatedStorage > Modules > EstilosLuta
-- Jeito de lutar no clique: a guarda, a sequência de cortes e o que se vê em cada um. Quem usa está em PowerConfig.Expansao (Base).

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, V, CF, ANG, rand, TAU = K.kit, K.V, K.CF, K.ANG, K.rand, K.TAU
local P, D = Poses.P, Poses.D
local rad = math.rad
local COPPER, ORANGE, PINK, WHITE = Color3.fromRGB(196, 104, 56), Color3.fromRGB(255, 138, 66), Color3.fromRGB(255, 120, 220), Color3.fromRGB(255, 236, 214)
local function hue(i: number): Color3
	return if i % 3 == 0 then PINK elseif i % 3 == 1 then ORANGE else WHITE
end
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
local GUARD = P(28, 24, V(-10, -30, 0), V(4, 24, 0), V(66, 18, 6), 94, V(78, 12, -6), 70)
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

return { Luta = Luta }
