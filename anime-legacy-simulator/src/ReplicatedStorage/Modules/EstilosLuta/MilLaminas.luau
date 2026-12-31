--!strict
-- MilLaminas (ModuleScript) — ReplicatedStorage > Modules > EstilosLuta
-- Jeito de lutar no clique: a guarda, a sequência de cortes e o que se vê em cada um. Quem usa está em PowerConfig.Expansao (Base).

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.TAU
local P, D = Poses.P, Poses.D
local rad, sin, cos = math.rad, math.sin, math.cos
local STEEL, AMBER, PALE = Color3.fromRGB(214, 220, 232), Color3.fromRGB(255, 178, 64), Color3.fromRGB(255, 240, 200)
local function metal(i: number): Color3
	return if i % 4 == 0 then AMBER elseif i % 2 == 0 then PALE else STEEL
end
local DOWN = ANG(rad(-90), 0, 0)
local function planted(ground: Vector3, tall: number, life: number, lean: CFrame, color: Color3, drop: number)
	K.swarm({ n = 1, mesh = "Lamina", size = V(1.2, 1.2, 1) * tall, color = color, life = life, matte = true, trail = tall * 0.2, glow = AMBER, fade = 0.85, scale = function() return 1 end, at = function(_, t)
		return CF(ground) * lean * CF(0, tall * 0.72 + math.max(0, 1 - t * life / 0.13) * drop, 0) * DOWN
	end })
end
local GUARD = P(14, 12, V(4, -14, 0), V(-2, 12, 0), V(56, 0, 24), 70, V(30, 0, -20), 60, { rw = V(-40, 0, 0), lw = V(-30, 0, 0) })
local function sword(at: CFrame, size: number, time: number, path: (t: number) -> CFrame, color: Color3)
	K.swarm({ n = 1, mesh = "Lamina", size = size, color = color, life = time, matte = true, trail = 0.6, glow = AMBER, scale = function(t) return K.show(t, 0.08, 0.7) end, at = function(_, t) return at * path(t) end })
end
local Luta: any = {
	Guard = GUARD, Sound = "Lamina", Limbs = {},
	Cuts = {
		{ { 0.16, P(16, 14, V(4, 36, 0), V(-2, -30, 0), V(80, 70, 0), 90, V(20, 0, -20), 60) }, { 0.4, P(22, 24, V(-8, -40, 0), V(4, 34, 0), V(90, -40, 50), 6, V(-20, 0, -30), 40, { rw = V(-30, 0, 0), ahead = 0.2 }), true }, { 1, P(18, 18, V(-2, -30, 0), V(0, 26, 0), V(76, -30, 50), 24, V(0, 0, -26), 50, { ahead = 0.1 }) } },
		{ { 0.16, P(16, 14, V(4, -36, 0), V(-2, 30, 0), V(30, 0, 30), 60, V(80, -70, 0), 90) }, { 0.4, P(22, -24, V(-8, 40, 0), V(4, -34, 0), V(-20, 0, 30), 40, V(90, 40, -50), 6, { lw = V(-30, 0, 0), ahead = 0.2 }), true }, { 1, P(18, -18, V(-2, 30, 0), V(0, -26, 0), V(0, 0, 26), 50, V(76, 30, -50), 24, { ahead = 0.1 }) } },
		{ { 0.18, D(18, 12, V(12, 0, 0), V(-10, 0, 0), V(70, 50, 0), 110, 0) }, { 0.42, D(28, 26, V(-18, 0, 0), V(8, 0, 0), V(94, 0, 8), 2, 60, { ahead = 0.4 }), true }, { 1, D(24, 22, V(-12, 0, 0), V(4, 0, 0), V(86, 0, 12), 14, 60, { ahead = 0.3 }) } },
		{ { 0.2, P(38, 18, V(-26, -20, 0), V(18, 16, 0), V(20, 0, 20), 30, V(-20, 0, -20), 30) }, { 0.44, P(8, 20, V(18, 10, 0), V(-20, -8, 0), V(182, 0, 6), 6, V(-20, 0, -50), 10, { up = 0.4 }), true }, { 1, P(14, 18, V(12, 8, 0), V(-14, -6, 0), V(168, 0, 12), 20, V(-14, 0, -40), 20, { up = 0.15 }) } },
	},
	Flurry = { P(20, 22, V(-8, -24, 0), V(4, 20, 0), V(92, -20, 20), 10, V(40, 0, -30), 80, { rw = V(40, 0, 0), ahead = 0.2 }), P(20, -22, V(-8, 24, 0), V(4, -20, 0), V(40, 0, 30), 80, V(92, 20, -20), 10, { lw = V(40, 0, 0), ahead = 0.2 }), P(20, 22, V(-4, -30, 0), V(2, 24, 0), V(130, -10, 20), 16, V(30, 0, -30), 70, { ahead = 0.2 }), P(20, -22, V(-4, 30, 0), V(2, -24, 0), V(30, 0, 30), 70, V(130, 10, -20), 16, { ahead = 0.2 }) },
	Final = {
		{ 0.3, D(44, 12, V(-32, 0, 0), V(20, 0, 0), V(40, 30, 0), 80, 0) }, { 0.72, D(14, 0, V(18, 0, 0), V(-16, 0, 0), V(176, 0, 20), 8, -30, { up = 3.6, rh = V(30, 0, 4), rk = 70, lh = V(0, 0, -4), lk = 40 }) },
		{ 1, D(46, 24, V(-44, 0, 0), V(28, 0, 0), V(50, 0, 10), 2, 50, { ahead = 0.4 }), true }, { 1.55, D(40, 22, V(-34, 0, 0), V(20, 0, 0), V(46, 0, 14), 12, 50, { ahead = 0.3 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, color)
			local at = K.aim(here + dir * 1.2 + V(0, 0.8, 0), dir)
			if step == 3 then -- duas estocadas juntas
				for i = -1, 1, 2 do sword(at, 1.9, 0.36, function(t) return CF(i * (1.8 - t), 0.4, 1 - 7 * K.out(t)) end, if i < 0 then PALE else STEEL) end
				Formas.thrust(here + dir * 2 + V(0, 0.8, 0), dir, 8, 0.5, color, 0.2)
				return
			end
			local tilt = ({ 0, 0, 0, 0, 20 })[step] or 0
			local way = if step == 2 then -1 else 1
			sword(at, 2.3, 0.36, function(t) return ANG(0, 0, rad(tilt + (if step == 1 then 14 elseif step == 2 then -14 else 0))) * ANG(0, way * (1.5 - 3 * K.out(math.min(1, t * 1.5))), 0) * CF(0, 0, -3.6) end, if step == 5 then AMBER else STEEL)
			kit.slash(K.aim(here + dir * 2.6 + V(0, 0.8, 0), dir) * ANG(0, rad(90), 0) * ANG(rad(tilt), 0, 0), color, if step == 5 then 5 else 4.2, 0.45, 0.28)
		end,
		flurry = function(here, dir, n, color)
			local off = CF(cos(n * 2.4) * 1.7, 0.8 + sin(n * 2.4) * 1.3, 0)
			sword(K.aim(here, dir), 1.8, 0.26, function(t) return off * CF(0, 0, 1 - 9 * K.out(t)) end, metal(n))
			Formas.thrust((K.aim(here, dir) * off).Position + dir * 2, dir, 7, 0.32, color, 0.15)
		end,
		final = function(center, ground, _dir, radius, color)
			for i = 0, 6 do planted(ground + (if i == 0 then Vector3.zero else K.polar(i / 6 * TAU, radius * 0.5)), if i == 0 then 5 else 2.8, 1.4, if i == 0 then ANG(0, 0.5, 0) else ANG(0, -i / 6 * TAU, 0) * ANG(rad(16), 0, 0), if i == 0 then PALE else metal(i), 14) end
			Formas.starburst(center, radius * 0.36, PALE, 0.18)
			kit.cracks(ground, radius * 0.7, color, 7, 1.6)
			kit.sparks(center, PALE, 18, 46)
		end,
	}),
}

return { Luta = Luta }
