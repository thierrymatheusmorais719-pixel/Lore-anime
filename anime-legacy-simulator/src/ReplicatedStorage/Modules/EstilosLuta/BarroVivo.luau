--!strict
-- BarroVivo (ModuleScript) — ReplicatedStorage > Modules > EstilosLuta
-- Jeito de lutar no clique: a guarda, a sequência de cortes e o que se vê em cada um. Quem usa está em PowerConfig.Expansao (Base).

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, rand = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand
local P, D = Poses.P, Poses.D
local rad, sin = math.rad, math.sin
local CLAY, DARK, CREAM = Color3.fromRGB(214, 116, 74), Color3.fromRGB(146, 70, 48), Color3.fromRGB(255, 214, 160)
local function earth(i: number): Color3
	return if i % 3 == 0 then CREAM elseif i % 3 == 1 then CLAY else DARK
end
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
local function smack(p: Vector3, ground: Vector3, size: number, c: Color3)
	Formas.starburst(p, size * 0.34, CREAM, 0.16)
	kit.ring(CF(p) * ANG(rad(90), 0, 0), c, size * 0.2, size * 0.8, 0.25, size * 0.12)
	chunks(p, size * 0.8, 6, 3)
	if p.Y - ground.Y < size then
		kit.dust(ground, size * 0.6, kit.soil(ground).color)
		kit.cracks(ground, size * 0.5, c, 5, 1.2)
	end
end
local GUARD = P(40, 24, V(-14, -16, 0), V(8, 12, 0), V(60, 0, 26), 90, V(68, 0, -26), 96)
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

return { Luta = Luta }
