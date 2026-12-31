--!strict
-- TintaViva (ModuleScript) — ReplicatedStorage > Modules > EstilosLuta
-- Jeito de lutar no clique: a guarda, a sequência de cortes e o que se vê em cada um. Quem usa está em PowerConfig.Expansao (Base).

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, V, CF, ANG, rand, TAU = K.kit, K.V, K.CF, K.ANG, K.rand, K.TAU
local P = Poses.P
local rad, sin = math.rad, math.sin
local INK, WASH, RED = Color3.fromRGB(24, 26, 48), Color3.fromRGB(72, 88, 168), Color3.fromRGB(255, 92, 104)
local function wet(i: number): Color3
	return if i % 4 == 0 then WASH else INK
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
local GUARD = P(18, 18, V(2, -36, 0), V(-4, 30, 0), V(70, 0, 20), 60, V(-20, 0, -14), 60, { rw = V(30, 0, 0) })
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
		blow = function(here, dir, step, _color) brush(here, dir, ({ 14, -13, 4, 0, 20 })[step] or 0, if step == 2 then -1 else 1, if step >= 3 then 4.8 else 4) end,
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

return { Luta = Luta }
