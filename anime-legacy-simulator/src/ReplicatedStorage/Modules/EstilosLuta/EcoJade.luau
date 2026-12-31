--!strict
-- EcoJade (ModuleScript) — ReplicatedStorage > Modules > EstilosLuta
-- Jeito de lutar no clique: a guarda, a sequência de cortes e o que se vê em cada um. Quem usa está em PowerConfig.Expansao (Base).

local K = require(script.Parent.Parent:WaitForChild("LutaKit"))
local Poses = require(script.Parent.Parent:WaitForChild("PosePoderes"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P = Poses.P
local rad, sin = math.rad, math.sin
local DEEP, LEAF, PALE = Color3.fromRGB(24, 142, 104), Color3.fromRGB(74, 226, 150), Color3.fromRGB(222, 255, 190)
local function green(i: number): Color3
	return if i % 4 == 0 then PALE elseif i % 2 == 0 then DEEP else LEAF
end
local UPRIGHT = ANG(rad(90), 0, 0) -- a folha deitada fica em pé, com a ponta para cima
local function scatter(p: Vector3, size: number, n: number) -- folhas-lâmina abrindo em estrela
	K.swarm({ n = K.many(n), mesh = "Folha", size = function(i) return size * (if i % 2 == 0 then 0.3 else 0.22) end, color = green, life = 0.42, matte = true, trail = 0.5, glow = PALE, fade = 0.7, at = function(i, t)
		local dir = K.polar(i / n * TAU, 1, sin(i * 2.6) * 0.7)
		return K.aim(p + dir * size * (0.15 + 0.85 * K.out(t)), dir) * ANG(0, 0, i + t * 9)
	end })
end
local GUARD = P(24, 20, V(-6, -22, 0), V(2, 18, 0), V(52, 24, 10), 72, V(74, 10, -8), 44, { rw = V(50, 0, 0), lw = V(60, 0, 0) })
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

return { Luta = Luta }
