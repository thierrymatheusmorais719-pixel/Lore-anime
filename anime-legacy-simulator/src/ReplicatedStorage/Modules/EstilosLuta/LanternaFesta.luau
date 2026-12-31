--!strict
-- LanternaFesta (ModuleScript) — ReplicatedStorage > Modules > EstilosLuta
-- Jeito de lutar no clique: a guarda, a sequência de cortes e o que se vê em cada um. Quem usa está em PowerConfig.Expansao (Base).

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, V, CF, ANG, rand = K.kit, K.V, K.CF, K.ANG, K.rand
local P, D = Poses.P, Poses.D
local rad, sin, cos = math.rad, math.sin, math.cos
local RED, GOLD, CREAM, TEAL = Color3.fromRGB(255, 84, 58), Color3.fromRGB(255, 206, 92), Color3.fromRGB(255, 244, 210), Color3.fromRGB(84, 226, 208)
local FESTA = { RED, GOLD, TEAL, Color3.fromRGB(255, 130, 190) }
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
local GUARD = P(22, 18, V(2, 26, 0), V(-2, -22, 0), V(40, 0, 40), 60, V(76, 10, -14), 50)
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

return { Luta = Luta }
