--!strict
-- LutasMarcas (ModuleScript) — ReplicatedStorage > Modules > LutasMarcas
-- O desenho próprio dos golpes de cada personagem novo (PowerConfig.Expansao). Cada um tem um TEMA com material, forma e movimento só dele:
--   1 cata-ventos e rajadas · 2 agulhas de tempestade e o guardião alado · 3 eclipse e penas · 4 leque de lâminas e chuva · 5 borracha: braços e pés que esticam
--   6 rastro de sol · 7 forja e metal quente · 8 constelação · 9 rio e carpas · 10 lentes e molduras · 11 ar rachado · 12 poça de sombra
-- Um tema diz como é a preparação (hold), a batida (burst), a onda (wave), a marca no chão (mark) e o que gira na defesa (ring).
-- Os TEMPOS continuam no LutaKit, iguais aos do servidor. Só desenho: dano, alcance e nomes ficam na ficha. Roda só no CLIENTE.

local K = require(script.Parent:WaitForChild("LutaKit"))
local Vigia = require(script.Parent:WaitForChild("VigiaAlado"))
local VigiaCliente = require(script.Parent:WaitForChild("VigiaCliente"))
local VigiaChegada = require(script.Parent:WaitForChild("VigiaChegada"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local Infinito = require(script.Parent:WaitForChild("VfxInfinito"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))
local VfxVaria = require(script.Parent:WaitForChild("VfxVaria"))
local VfxDesenho = require(script.Parent:WaitForChild("VfxDesenho"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Temas = require(script.Parent:WaitForChild("LutasTemas"))
local VfxVazio = require(script.Parent:WaitForChild("VfxVazio"))
local VfxShikai = require(script.Parent:WaitForChild("VfxShikai"))
local VfxRastro = require(script.Parent:WaitForChild("VfxRastro"))
local LutasVento = require(script.Parent:WaitForChild("LutasVento"))
local ArcoArtes = require(script.Parent:WaitForChild("ArcoArtes"))
local VfxArtes = require(script.Parent:WaitForChild("VfxArtes"))
local Borracha = require(script.Parent:WaitForChild("Borracha"))
local VfxNika = require(script.Parent:WaitForChild("VfxNika"))
local VfxKame = require(script.Parent:WaitForChild("VfxKame"))
local VfxSukuna = require(script.Parent:WaitForChild("VfxSukuna"))
local VfxAizen = require(script.Parent:WaitForChild("VfxAizen"))
local VfxGuts = require(script.Parent:WaitForChild("VfxGuts"))
local VfxSaber = require(script.Parent:WaitForChild("VfxSaber"))
local VfxIchigo = require(script.Parent:WaitForChild("VfxIchigo"))
local HandSign = require(script.Parent:WaitForChild("HandSign"))
local HeroPose = require(script.Parent:WaitForChild("HeroPose"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local rad, sin, cos = math.rad, math.sin, math.cos
local WHITE = Color3.new(1, 1, 1)
local rgb = Color3.fromRGB

type Along = (t: number) -> CFrame
type Theme = {
	hold: (p: Vector3, dir: Vector3, size: number, time: number, c: Color3, hot: Color3) -> (),
	burst: (p: Vector3, ground: Vector3, dir: Vector3, r: number, i: number, big: boolean, c: Color3, hot: Color3) -> (),
	wave: (along: Along, width: number, time: number, big: boolean, c: Color3, hot: Color3) -> (),
	mark: (ground: Vector3, dir: Vector3, size: number, k: number, c: Color3, hot: Color3) -> (),
	ring: K.Ring,
}

local function up(t: number): number -- nasce com um tranco e some no fim
	return math.min(1, t * 7) * (if t > 0.7 then math.max(0.02, 1 - (t - 0.7) / 0.3) else 1)
end
local function orbit(radius: number, height: number, speed: number, tilt: CFrame?): (number, number, number, number) -> CFrame
	return function(i, n, _t, clock)
		return ANG(0, clock * speed + i / n * TAU, 0) * CF(0, height, -radius) * (tilt or CFrame.identity)
	end
end

local THEMES: { Theme } = {}

-- 1. CATA-VENTOS: quatro folhas girando em volta de um eixo, e rajadas que abrem em espiral
local function pinwheel(at: Along, size: number, life: number, c: Color3, hot: Color3, spin: number)
	K.swarm({ n = 4, mesh = "Folha", size = V(size * 0.55, size * 0.4, size * 0.5), life = life, color = function(i) return if i % 2 == 0 then hot else c end, trail = 0.5, glow = hot, scale = up,
		at = function(i, t)
			return at(t) * ANG(0, 0, t * spin + i * TAU / 4) * CF(0, size * 0.5, 0) * ANG(rad(90), rad(28), 0)
		end })
end
THEMES[1] = {
	hold = function(p, dir, size, time, c, hot)
		local front = K.aim(p + dir * 2.4, dir)
		pinwheel(function() return front end, size * 0.8, time + 0.15, c, hot, 16)
	end,
	burst = function(p, ground, dir, r, i, big, c, hot)
		local a = i * 2.4
		local spot = K.aim(p + K.polar(a, if big then r * 0.35 else r * 0.2, 1), dir)
		pinwheel(function(t) return spot * CF(0, t * 2, 0) end, r * (if big then 0.75 else 0.5), 0.5, c, hot, 22)
		Formas.swirl(CF(ground + V(0, 1 + i % 3, 0)), r * 0.7, 4, 0.4, hot, 0.45)
		K.loose(p, { mesh = "Folha", n = 6, size = 0.7, spread = r, up = 5, life = 1, color = c, float = true, drop = 5 })
	end,
	wave = function(along, width, time, _big, c, hot)
		pinwheel(function(t) return along(t) end, width * 1.1, time, c, hot, 30)
		pinwheel(function(t) return along(math.max(0, t - 0.12)) end, width * 0.7, time, hot, c, -26)
	end,
	mark = function(ground, _dir, size, _k, _c, hot)
		Formas.swirl(CF(ground + V(0, 0.5, 0)), size * 0.35, 2, 0.24, hot, 0.4)
		kit.dust(ground, size * 0.3, kit.soil(ground).color)
	end,
	ring = { mesh = "Folha", n = 9, size = 1.1, at = orbit(4, 0.4, 4.5, ANG(0, rad(90), rad(24))) },
}

-- 2. AGULHAS DE TEMPESTADE: diapasões (duas hastes) que vibram, com o raio pulando entre as pontas
local function fork(cf: CFrame, size: number, life: number, c: Color3, hot: Color3)
	for _, s in ipairs({ -1, 1 }) do
		local p = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, c, V(size, size * 0.09, size * 0.09), cf * CF(s * size * 0.2, 0, -size * 0.5) * ANG(0, rad(90), 0), life)
		kit.tween(p, life, { Transparency = 1, Size = V(size * 1.2, 0.05, 0.05) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	for k = 1, 3 do
		local z = -size * (0.25 + k * 0.25)
		kit.bolt((cf * CF(-size * 0.2, 0, z)).Position, (cf * CF(size * 0.2, 0, z)).Position, hot, size * 0.04, life * 0.7, 1)
	end
end
THEMES[2] = {
	hold = function(p, dir, size, time, c, hot)
		fork(K.aim(p + dir * 1.6 + V(0, 0.4, 0), dir), size, time + 0.1, c, hot)
	end,
	burst = function(p, ground, _dir, r, i, big, c, hot)
		local n = if big then 7 else 3
		for k = 1, n do
			local out = K.polar(k / n * TAU + i * 0.7, 1)
			fork(K.aim(ground + out * r * 0.3 + V(0, 0.6, 0), (out + V(0, if big then 1.1 else 0.5, 0)).Unit), r * 0.62, 0.4, c, hot)
		end
		if big then
			kit.bolt(p + V(rand(-3, 3), 34, rand(-3, 3)), ground, hot, 0.9, 0.35, 3)
			kit.cracks(ground, r * 0.7, c, 7, 1.4)
		end
	end,
	wave = function(along, width, time, _big, c, hot)
		local last = along(0)
		task.spawn(function()
			local steps = 6
			for i = 1, steps do
				task.wait(time / steps)
				local now = along(i / steps)
				fork(now * CF(0, 0, width * 0.4), width * 1.3, 0.3, c, hot)
				kit.bolt(last.Position, now.Position, hot, 0.5, 0.28, 2)
				last = now
			end
		end)
	end,
	mark = function(ground, dir, size, _k, c, hot)
		local r = K.side(dir) * size * 0.35
		kit.bolt(ground - r + V(0, 0.4, 0), ground + r + V(0, 0.4, 0), hot, 0.16, 0.25, 1)
		kit.scorch(ground, size * 0.22, 0.8)
	end,
	ring = { mesh = "Bobina", n = 4, size = V(1.6, 1.2, 1.6), at = function(i, n, t, clock) return CF(0, -2 + 6 * ((clock * 0.6 + i / n) % 1), 0) * ANG(0, clock * 5, rad(6) * sin(t * 40)) end },
}

-- 3. ECLIPSE: disco preto com borda fina de luz; o corte é o próprio disco abrindo em lua, e caem penas escuras
local function eclipse(cf: CFrame, r: number, life: number, c: Color3, hot: Color3, open: number)
	local host = kit.anchor(cf, life + 0.1)
	Formas.arc(host, CFrame.identity, r * 0.86, -open / 2 - rad(90), open, r * 0.42, rgb(14, 8, 18), 0.04, life)
	Formas.arc(host, CFrame.identity, r * 1.08, -open / 2 - rad(90), open, r * 0.07, hot, 0, life)
	Formas.arc(host, CFrame.identity, r * 0.62, -open / 2 - rad(90), open, r * 0.04, c, 0.1, life)
	return host
end
THEMES[3] = {
	hold = function(p, dir, size, time, c, hot)
		eclipse(K.aim(p + dir * 2 + V(0, 0.6, 0), dir) * ANG(rad(90), 0, 0), size * 0.5, time + 0.1, c, hot, TAU)
	end,
	burst = function(p, ground, dir, r, i, big, c, hot)
		local night = c:Lerp(rgb(20, 8, 26), 0.72)
		local face = K.aim(p + V(0, 0.6, 0), dir) * ANG(0, rad(90), 0)
		for k = 0, if big then 2 else 1 do -- duas luas negras de fio aceso, cruzadas
			task.delay(k * 0.05, function()
				VfxDesenho.slash(face * ANG(rad(i * 74 + k * 82 - 30), 0, 0), if k == 1 then c else night, r * (0.85 - k * 0.1), r * 0.3, 0.42, if k == 1 then WHITE else hot)
			end)
		end
		if big then
			eclipse(CF(ground + V(0, 0.6, 0)), r * 0.8, 0.8, c, hot, TAU)
		end
		K.loose(p, { mesh = "Pena", n = if big then 12 else 4, size = 0.8, spread = r * 0.8, up = 6, life = 1.3, color = function(k) return if k % 3 == 0 then c else rgb(30, 22, 38) end, float = true, drop = 6 })
	end,
	wave = function(along, width, time, big, c, hot)
		local night = c:Lerp(rgb(20, 8, 26), 0.72)
		for k = 0, if big then 2 else 1 do
			task.delay(k * 0.06, function()
				VfxDesenho.fly(function(t) return along(t) * CF(0, 1, 0) end, width * (0.8 - k * 0.14), time, if k == 1 then c else night, hot, rad(-34 + k * 58), true)
			end)
		end
	end,
	mark = function(ground, dir, size, _k, _c, hot)
		kit.cutLine(ground + V(0, 0.2, 0), dir, 7, size * 0.03, hot, 0.7)
	end,
	ring = { mesh = "Pena", n = 12, size = 1.1, color = function(i) return if i % 3 == 0 then WHITE else rgb(34, 24, 44) end, matte = true, at = function(i, n, _t, clock)
		return ANG(0, i / n * TAU - clock * 2.4, 0) * CF(0, sin(i * 1.7 + clock * 2) * 2, -4) * ANG(rad(70), 0, 0)
	end },
}

-- 4. LEQUE DE LÂMINAS: três folhas de aço abrem como um leque e uma chuva fina corta na diagonal
local function fan(cf: CFrame, size: number, life: number, c: Color3, hot: Color3, open: number)
	K.swarm({ n = 3, mesh = "Lamina", size = V(size * 0.32, size * 0.3, size * 0.5), life = life, color = function(i) return if i == 2 then hot else c end, trail = size * 0.12, glow = hot, scale = up, at = function(i, t)
		return cf * ANG(0, (i - 2) * open * K.out(math.min(1, t * 2.4)), 0) * CF(0, 0, -size * 0.55)
	end })
end
local function rain(p: Vector3, r: number, n: number, c: Color3)
	for _ = 1, K.many(n) do
		local top = p + K.polar(rand(0, TAU), rand(0, r), rand(6, 13))
		local drop = kit.solid(Enum.PartType.Block, Enum.Material.Neon, c, V(0.05, 0.05, rand(2, 4)), K.aim(top, V(0.35, -1, 0)), 0.32)
		kit.tween(drop, 0.3, { CFrame = drop.CFrame * CF(0, 0, -11), Transparency = 0.7 }, Enum.EasingStyle.Linear)
	end
end
THEMES[4] = {
	hold = function(p, dir, size, time, c, hot)
		fan(K.aim(p + V(0, 1.2, 0), dir) * ANG(rad(35), 0, 0), size * 0.8, time + 0.15, c, hot, rad(38))
	end,
	burst = function(p, ground, dir, r, i, big, c, hot)
		local face = K.aim(p, dir) * ANG(0, rad(90), 0)
		for k = -1, 1 do -- as três lâminas do leque cortam uma depois da outra
			task.delay((k + 1) * 0.045, function()
				VfxDesenho.slash(face * ANG(rad(k * 38 + (if i % 2 == 0 then 24 else -24)), 0, 0), if k == 0 then c else c:Lerp(rgb(6, 40, 20), 0.35), r * (0.9 - math.abs(k) * 0.12), r * (if k == 0 then 0.3 else 0.1), 0.36, hot)
			end)
		end
		rain(p, r * 0.8, if big then 18 else 7, hot)
		if big then
			for k = -1, 1 do
				kit.gash(ground + V(0, 0.1, 0), K.aim(Vector3.zero, dir):VectorToWorldSpace(V(sin(k * 0.5), 0, -cos(k * 0.5))), r * 1.4, r * 0.08, c:Lerp(rgb(20, 20, 20), 0.7), hot, c, 1)
			end
		end
	end,
	wave = function(along, width, time, _big, c, hot)
		for k = -1, 1 do -- três meias-luas em leque, a do meio na frente
			VfxDesenho.fly(function(t) return along(t) * CF(k * width * 0.3, 1, math.abs(k) * 2.4) end, width * (0.62 - math.abs(k) * 0.14), time, if k == 0 then c else c:Lerp(rgb(6, 40, 20), 0.35), hot, rad(90 + k * 34), k == 0)
		end
		rain(along(0.5).Position, width, 12, hot)
	end,
	mark = function(ground, dir, size, _k, c, _hot)
		for k = -1, 1 do
			local at = ground + K.side(dir) * k * size * 0.3 + V(0, 0.15, 0)
			kit.cutLine(at, dir, 6, 0.14, c, 0.8)
		end
	end,
	ring = { mesh = "Lamina", n = 6, size = V(1.6, 1.4, 1.5), at = function(i, n, _t, clock) return ANG(0, i / n * TAU + clock * 1.6, 0) * CF(0, 0.4, -4) * ANG(rad(90), 0, 0) end },
}

-- 5. BORRACHA: o corpo que estica (Borracha) e o ar que ele empurra; o chão vira cama elástica (o afundamento é do AnimationSystem)
THEMES[5] = {
	-- o braço, a mão ou o pé esticando é o desenho principal (ver MolaRubra em EXTRA); aqui ficam só o ar e o chão
	hold = function(p, _dir, size, time, _c, hot)
		kit.groundRing(K.floor(p) + V(0, 0.15, 0), hot, math.min(size * 0.35, 6), time + 0.1, 0.4)
	end,
	burst = function(p, ground, dir, r, i, big, c, hot)
		local a = i * 2.2
		kit.flash(p + dir * r * 0.75 + K.polar(a, r * 0.18, 0.8), hot, math.min(r * 0.08, 1.2))
		for k = 1, if big then 3 else 1 do
			task.delay(k * 0.07, function()
				kit.groundRing(ground + V(0, 0.15, 0), if k % 2 == 0 then hot else c, r * (0.6 + k * 0.3), 0.5, r * 0.05)
			end)
		end
		if big then
			for k = 1, K.many(9) do -- o ar sai rente ao chão, em leque
				local way = K.polar(k / 9 * TAU, 1)
				Formas.thrust(ground + way * r * 0.3 + V(0, 0.8, 0), way, r * rand(0.5, 0.8), 0.8, if k % 2 == 0 then hot else WHITE, rand(0.2, 0.34))
			end
		end
	end,
	wave = function(along, width, time, big, c, hot)
		for k = 1, if big then 6 else 4 do -- riscos de ar que correm junto com o punho
			task.delay(time * k * 0.12, function()
				local cf = along(0.1 + k * 0.1)
				local far = (along(1).Position - cf.Position).Magnitude
				Formas.thrust((cf * CF(cos(k * 2.2) * width * 0.42, sin(k * 2.2) * width * 0.34, 0)).Position, cf.LookVector, math.max(4, far * 0.45), 0.5, if k % 2 == 0 then hot else c, 0.22)
			end)
		end
	end,
	mark = function(ground, _dir, size, _k, _c, hot)
		kit.groundRing(ground + V(0, 0.15, 0), hot, size * 0.4, 0.35, 0.3)
	end,
	ring = { mesh = "Lamina", n = 5, size = V(0.5, 0.4, 1.3), at = function(i, n, _t, clock) return ANG(0, i / n * TAU + clock * 3.4, 0) * CF(0, -1.6 + i * 0.7, -3) * ANG(0, rad(90), 0) end },
}

-- 6. RASTRO DE SOL: discos de brasa que rolam pelo chão como rodas, sempre em arco
local function wheel(at: Along, r: number, life: number, c: Color3, hot: Color3)
	-- três voltas de fogo esculpido, em pé: a de fora na cor, a do meio quente e o miolo escuro que dá o contorno
	for k, look in ipairs({ { "Vortice", c, 1.05 }, { "Onda", hot:Lerp(c, 0.35), 0.82 }, { "Vortice", c:Lerp(rgb(90, 10, 4), 0.6), 0.6 } } :: { { any } }) do
		K.swarm({ n = 1, mesh = look[1], size = V(1, 0.35, 1) * r * look[3], life = life, color = look[2], scale = up, at = function(_i, t)
			return at(t) * ANG(0, 0, rad(90)) * ANG(0, t * (16 - k * 3) + k, 0)
		end })
	end
	K.swarm({ n = 4, mesh = "Labareda", size = V(0.3, 0.55, 0.3) * r, life = life, color = function(k) return if k % 2 == 0 then hot else c end, scale = up, at = function(k, t)
		return at(t) * ANG(-t * 14 + k * TAU / 4, 0, 0) * CF(0, r * 0.75, 0) * ANG(rad(-50), 0, 0)
	end })
end
THEMES[6] = {
	hold = function(p, dir, size, time, c, hot)
		local at = K.aim(p - V(0, 1.6, 0) - dir, dir)
		wheel(function() return at end, size * 0.3, time + 0.1, c, hot)
	end,
	burst = function(p, ground, dir, r, i, big, c, hot)
		local n = if big then 5 else 1
		for k = 1, n do
			local a = i * 1.9 + k / n * TAU
			wheel(function(t)
				return K.aim(p + K.polar(a + t * 2.6, r * (0.25 + 0.6 * t), sin(t * math.pi) * r * 0.4), K.polar(a + t * 2.6 + rad(90), 1))
			end, r * 0.24, 0.5, c, hot)
		end
		-- o chute: a meia-lua de fogo que a perna desenha, e a chama que sobe onde ela bate
		local face = K.aim(p, dir) * ANG(0, rad(90), 0)
		VfxDesenho.slash(face * ANG(rad(if i % 2 == 0 then 58 else -22), 0, 0), c, r * 1.05, r * 0.3, 0.4, hot)
		task.delay(0.05, function()
			VfxDesenho.slash(face * ANG(rad(if i % 2 == 0 then 40 else -44), 0, 0), hot:Lerp(c, 0.45), r * 0.82, r * 0.1, 0.34, WHITE)
		end)
		kit.blaze(ground, r * 0.36, r * 0.5, c, hot, 0.5)
		if big then
			kit.blaze(ground, r * 0.7, r * 0.6, c, hot, 0.9)
		end
	end,
	wave = function(along, width, time, _big, c, hot)
		wheel(along, width * 0.7, time, c, hot)
		for _, side in ipairs({ -1, 1 }) do -- os dois jatos dos pés, em línguas compridas
			K.swarm({ n = 4, mesh = "Labareda", size = function(k) return V(0.32, 0.75 - k * 0.1, 0.32) * width end, life = time + 0.12, color = function(k) return if k % 2 == 0 then hot else c end, scale = up, at = function(k, t)
				return along(t) * CF(side * width * 0.16, -width * 0.12 + sin(t * 20 + k) * 0.2, k * width * 0.16) * ANG(rad(90), t * 14 + k, 0)
			end })
		end
	end,
	mark = function(ground, dir, size, _k, c, hot)
		kit.tongue(ground, size * 0.5, -dir * size * 0.3, c, hot, size * 0.16, 0.4)
	end,
	ring = { mesh = "Gota", n = 8, size = 0.8, at = orbit(3.6, -1.8, 7, ANG(0, rad(90), 0)) },
}

-- 7. FORJA: espigões de metal quente rasgam o chão com chuva de fagulhas; o metal esfria, escurece e afunda
local function ingot(at: CFrame, tall: number, life: number, hot: Color3)
	tall = math.min(tall, 6.5)
	local warm = hot:Lerp(rgb(255, 96, 24), 0.6)
	K.swarm({ n = 2, mesh = function(i) return "Cristal" .. i end, size = function(i) return V(0.7, if i == 1 then 1 else 0.7, 0.7) * tall end, life = life, fade = 1,
		color = function(i) return if i == 1 then warm else hot end, scale = function(t) return 1 - 0.35 * t end, at = function(i, t)
			local rise = K.out(math.min(1, t * 5)) - (if t > 0.6 then ((t - 0.6) / 0.4) ^ 2 else 0)
			return at * ANG(0, i * 2, rad(i * 14 - 20)) * CF(0, (rise - 1) * tall, 0)
		end })
	kit.sparks(at.Position + V(0, 1, 0), hot, 8, 26)
end
THEMES[7] = {
	hold = function(p, dir, size, time, c, hot)
		local bar = kit.solid(Enum.PartType.Block, Enum.Material.Neon, c, V(0.5, 0.5, size), K.aim(p + dir * 1.6 + V(0, 1, 0), dir), time + 0.1)
		kit.tween(bar, time, { Color = hot, Size = V(1, 1, size * 1.2) })
		kit.sparks(p + dir * 2, hot, 8, 14)
	end,
	burst = function(_p, ground, dir, r, i, big, c, hot)
		local n = if big then 8 else 2
		for k = 1, n do
			local a = i * 1.7 + k / n * TAU
			local out = K.polar(a, 1)
			ingot(K.aim(ground + out * r * (if big then 0.6 else 0.42), out) * ANG(rad(-22), 0, 0), r * (if big then 0.55 else 0.4), 0.8, hot)
		end
		kit.blaze(ground + dir * r * 0.1, r * 0.5, r * (if big then 0.8 else 0.4), c, hot, if big then 1 else 0.5)
		if big then
			kit.cracks(ground, r * 0.9, hot, 8, 1.8)
		end
	end,
	wave = function(along, width, time, _big, _c, hot)
		task.spawn(function()
			for i = 1, 6 do
				task.wait(time / 6)
				local at = along(i / 6)
				ingot(CF(K.floor(at.Position)) * at.Rotation * ANG(rad(-16), 0, 0), width * 0.6, 0.7, hot)
			end
		end)
	end,
	mark = function(ground, _dir, size, _k, c, hot)
		kit.scorch(ground, size * 0.35, 1.2)
		kit.sparks(ground + V(0, 0.5, 0), hot, 4, 12)
	end,
	ring = { mesh = "Placa", n = 6, size = V(1.6, 1.6, 1.6), at = orbit(4, 0, 1.4, ANG(rad(90), 0, 0)) },
}

-- 8. CONSTELAÇÃO: estrelas se ligam por linhas finas e a figura inteira dispara
local function figure(cf: CFrame, r: number, n: number, life: number, c: Color3, hot: Color3, seed: number)
	local points = {}
	for i = 1, n do
		local a = i * 2.4 + seed
		points[i] = (cf * CF(cos(a) * r * (0.45 + (i % 3) * 0.27), sin(a) * r * (0.45 + (i % 2) * 0.4), 0)).Position
	end
	K.wire(points, c, 0.12, life, life * 0.4)
	K.swarm({ n = n, mesh = "Estrela", size = r * 0.13, life = life, color = hot, scale = up, at = function(i, t) return CF(points[i]) * cf.Rotation * ANG(0, 0, t * 5) end })
	return points
end
THEMES[8] = {
	hold = function(p, dir, size, time, c, hot)
		figure(K.aim(p + dir * 2.6 + V(0, 0.6, 0), dir), size * 0.6, 5, time + 0.15, c, hot, 0)
	end,
	burst = function(p, ground, dir, r, i, big, c, hot)
		local points = figure(K.aim(p + dir * r * 0.4 + V(0, 1, 0), dir), r * (if big then 0.8 else 0.5), if big then 9 else 5, 0.45, c, hot, i * 1.7)
		for k, from in ipairs(points) do
			if big or k % 2 == 0 then
				local a = if big then from + V(0, 26, 0) else from
				local b = if big then ground + K.polar(k * 2.4, r * 0.6) else from + dir * r * 0.6
				Formas.thrust(a, (b - a).Unit, (b - a).Magnitude, r * 0.07, hot, 0.25)
			end
		end
		if big then
			kit.flash(p, c, 1.2)
		end
	end,
	wave = function(along, width, time, big, c, hot)
		local a, b = along(0).Position, along(1).Position
		-- o feixe sai da mão e só cresce para a frente: casca na cor, miolo branco e a bola fervendo na ponta
		local far, look = (b - a).Magnitude, along(0)
		local life, thick = time + 0.3, width * (if big then 0.42 else 0.26)
		for layer = 1, 2 do
			local beam = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, if layer == 1 then c else WHITE, V(0.1, 0.1, 0.1), look, life + 0.1)
			beam.Transparency = if layer == 1 then 0.45 else 0
			task.spawn(Formas.animate, life, function(t: number)
				local long = math.max(0.2, far * math.min(1, t * life / time))
				local fat = thick * (if layer == 1 then 1 else 0.58) * (1 + 0.1 * sin(t * 50)) * (1 - math.max(0, (t - 0.72) / 0.28)) + 0.02
				beam.Size = V(long, fat, fat)
				beam.CFrame = look * CF(0, 0, -long / 2) * ANG(0, rad(90), 0)
			end)
		end
		for k, mesh in ipairs({ "Nucleo", "Redemoinho" }) do
			K.swarm({ n = 1, mesh = mesh, size = thick * (if k == 1 then 0.95 else 1.25), life = life, color = if k == 1 then hot else c, scale = up, at = function(_i, t)
				return along(math.min(1, t * life / time)) * ANG(t * 9, 0, t * 14)
			end })
		end
		K.swarm({ n = K.many(6), mesh = "Onda", size = V(1, 0.5, 1) * thick * 1.1, life = life, color = hot, scale = up, at = function(i, t) -- anéis de pressão ao longo do feixe
			return along(math.min(1, t * life / time) * i / 6) * ANG(rad(90), 0, 0) * ANG(0, t * 8 + i, 0)
		end })
		K.swarm({ n = if big then 9 else 5, mesh = "Estrela", size = width * 0.17, life = time + 0.2, color = hot, scale = up, at = function(i, t)
			return along(math.min(1, t * 1.2)) * ANG(0, 0, i * 1.3 + t * 9) * CF(0, width * 0.42, i * 1.1)
		end })
	end,
	mark = function(ground, _dir, size, k, _c, hot)
		K.loose(ground + V(0, 0.4, 0), { mesh = "Estrela", n = 2, size = 0.4, spread = size * 0.4, up = 3 + k * 3, life = 0.6, color = hot, drop = 3, matte = false })
	end,
	ring = { mesh = "Estrela", n = 7, size = 0.7, at = function(i, n, _t, clock) return ANG(rad(24) * sin(i), clock * 2 + i / n * TAU, 0) * CF(0, 0, -4) * ANG(0, 0, clock * 3) end },
}

-- 9. RIO: a água corre pelo chão, levanta em gotas e uma carpa salta no golpe grande
local function carp(at: Along, size: number, life: number, c: Color3)
	size = math.min(size, 3.2) -- maior que isto tapava o personagem e a tela
	K.swarm({ n = 1, mesh = "Carpa", size = size, life = life, color = c, scale = up, at = function(_i, t) return at(t) * ANG(0, sin(t * 16) * 0.24, 0) end })
end
local function splash(p: Vector3, r: number, n: number, c: Color3, hot: Color3)
	K.loose(p, { mesh = "Gota", n = n, size = r * 0.09, spread = r, up = r * 0.7, life = 0.8, color = function(i) return if i % 2 == 0 then hot else c end, drop = r * 1.1, matte = false })
end
THEMES[9] = {
	hold = function(p, dir, size, time, c, hot)
		K.swarm({ n = 7, mesh = "Gota", size = 0.6, life = time + 0.1, color = function(i) return if i % 2 == 0 then hot else c end, at = function(i, t)
			return CF(p + dir * 1.4) * ANG(0, t * 9 + i, 0) * CF(0, -2.4 + t * 3.4 + i * 0.2, -size * 0.5 * (1 - t * 0.6)) * ANG(0, rad(90), 0)
		end })
	end,
	burst = function(p, ground, dir, r, i, big, c, hot)
		local face = K.aim(p, dir) * ANG(0, rad(90), 0)
		for k = 0, 1 do -- a água vem em lâminas largas com espuma no fio
			task.delay(k * 0.06, function()
				VfxDesenho.slash(face * ANG(rad(i * 66 + k * 74 - 20), 0, 0), if k == 0 then c else c:Lerp(rgb(20, 50, 120), 0.45), r * (0.9 - k * 0.14), r * 0.3, 0.46, hot:Lerp(WHITE, 0.5))
			end)
		end
		VfxMalha.burst("Vortice", CF(ground + V(0, 0.8, 0)), { Color = c, Life = 0.55, From = V(0.3, 0.1, 0.3) * r, To = V(0.95, 0.3, 0.95) * r, Turn = 5, Hold = 0.3 })
		splash(ground + V(0, 0.4, 0), r * 0.7, if big then 14 else 5, c, hot)
		if big then
			local way = K.aim(ground, dir)
			carp(function(t) return way * CF(0, sin(t * math.pi) * r * 0.9, r * 0.8 - t * r * 1.6) * ANG(rad(60 - t * 120), 0, 0) end, r * 0.5, 0.8, hot)
		end
	end,
	wave = function(along, width, time, big, c, hot)
		for k = 0, 1 do -- a onda: uma crista larga na frente e outra escura atrás
			VfxDesenho.fly(function(t) return along(t) * CF(0, 0.6 + sin(t * 9 + k) * 0.5, k * 2.2) end, width * (0.75 - k * 0.12), time, if k == 0 then c else c:Lerp(rgb(20, 50, 120), 0.45), hot:Lerp(WHITE, 0.5), rad(k * 24 - 12), true)
		end
		K.swarm({ n = K.many(9), mesh = "Gota", size = V(0.07, 0.07, 0.11) * width, life = time, color = function(i) return if i % 3 == 0 then hot else c end, scale = up, at = function(i, t)
			local x = (i - 5) / 4
			return along(t) * CF(x * width * 0.6, 0.4 + math.abs(sin(t * 12 + i * 2)) * width * 0.3, width * (0.3 + 0.1 * (i % 3)))
		end })
		if big then
			carp(function(t) return along(t) * CF(0, 2 + sin(t * TAU) * 2, 0) end, width * 0.42, time, hot)
		end
	end,
	mark = function(ground, _dir, size, k, c, _hot)
		local p = K.piece(if k > 0.5 then "Respingo1" else "Respingo2", CF(ground + V(0, 0.12, 0)) * ANG(0, k * 9, 0), V(1, 1, 1) * size * 0.3, c, 0.9)
		kit.tween(p.part, 0.9, { Transparency = 1 })
	end,
	ring = { mesh = "Gota", n = 14, size = 0.7, at = function(i, n, _t, clock) local a = clock * 3 + i / n * TAU return ANG(0, a, 0) * CF(0, sin(a * 2) * 1.6, -4) * ANG(0, rad(90), 0) end },
}

-- 10. LENTES: molduras quadradas uma atrás da outra, cada uma um pouco girada; o espaço parece dobrar entre elas
local function frame(cf: CFrame, r: number, color: Color3, width: number, life: number, grow: number?)
	for k = 0, 3 do
		local home = cf * ANG(0, 0, k * rad(90)) * CF(0, r, 0)
		local bar = kit.solid(Enum.PartType.Block, Enum.Material.Neon, color, V(r * 2, width, width), home, life)
		local to = cf * ANG(0, 0, k * rad(90) + rad(45)) * CF(0, r * (grow or 1.3), 0)
		kit.tween(bar, life, { CFrame = to, Size = V(r * 2 * (grow or 1.3), width * 0.2, width * 0.2), Transparency = 0.8 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
end
THEMES[10] = {
	hold = function(p, dir, size, time, c, hot)
		local at = K.aim(p + dir * 2 + V(0, 0.6, 0), dir)
		for k = 0, 2 do
			frame(at * CF(0, 0, -k * 1.1) * ANG(0, 0, k * 0.3), size * (0.6 - k * 0.14), if k == 1 then hot else c, 0.12, time + 0.1, 0.3)
		end
	end,
	burst = function(p, ground, dir, r, i, big, c, hot)
		for k = 0, if big then 4 else 2 do
			local tilt = ANG(k * 0.6 + i, k * 0.9, i * 0.7)
			frame(if big then CF(p) * tilt else K.aim(p + dir * k * r * 0.22, dir) * ANG(0, 0, k * 0.35), r * (0.3 + k * 0.1), if k % 2 == 0 then c else hot, r * 0.025, 0.42 + k * 0.05, if big then 2 else 1.5)
		end
		if big then
			for k = 1, 3 do
				frame(CF(ground + V(0, 0.3, 0)) * ANG(rad(90), 0, 0), r * k * 0.28, c, 0.35, 0.8, 1.2)
			end
		end
	end,
	wave = function(along, width, time, _big, c, hot)
		task.spawn(function()
			for i = 1, 7 do
				frame(along(i / 7) * ANG(0, 0, i * 0.26), width * 0.5, if i % 2 == 0 then hot else c, 0.22, 0.4, 0.4)
				task.wait(time / 7)
			end
		end)
	end,
	mark = function(ground, _dir, size, k, c, _hot)
		frame(CF(ground + V(0, 0.2, 0)) * ANG(rad(90), 0, k * 2), size * 0.3, c, 0.12, 0.5, 1.2)
	end,
	ring = { mesh = "Placa", n = 8, size = V(1.2, 1.2, 1.2), at = function(i, n, _t, clock) return ANG(0, i / n * TAU + math.floor(clock * 3) * rad(22.5), 0) * CF(0, 0.4, -4) end },
}

-- 11. O AR CORTADO: riscos retos e finíssimos atravessam o alvo em ângulos sorteados, um atrás do outro, seguram um instante e o ar se solta em lascas
local function fracture(p: Vector3, cf: CFrame, r: number, arms: number, life: number, c: Color3, hot: Color3)
	local lean = rand(0, TAU)
	for i = 1, arms do
		local a = lean + i * 2.399 + rand(-0.2, 0.2)
		local way = cf:VectorToWorldSpace(V(cos(a), sin(a), rand(-0.25, 0.25))).Unit
		local mid = p + cf:VectorToWorldSpace(V(-sin(a), cos(a), 0)) * rand(-0.22, 0.22) * r
		local long = r * rand(0.65, 1.1)
		task.delay((i - 1) * math.min(0.03, life * 0.06), function()
			K.wire({ mid - way * long, mid + way * long }, if i % 2 == 0 then hot else c, math.min(0.26, r * 0.02), life, math.min(0.07, life * 0.2))
		end)
	end
end
THEMES[11] = {
	hold = function(p, dir, size, time, c, hot)
		fracture(p + dir * 2.4 + V(0, 0.5, 0), K.aim(Vector3.zero, dir), size * 0.5, 5, time + 0.1, c, hot)
	end,
	burst = function(p, ground, dir, r, i, big, c, hot)
		local at = p + dir * r * 0.4 + K.polar(i * 2.2, r * 0.25, rand(-1, 2))
		fracture(at, K.aim(Vector3.zero, dir), r * (if big then 0.9 else 0.55), if big then 9 else 6, 0.4, c, hot)
		task.delay(0.18, function()
			K.loose(at, { mesh = "Placa", n = if big then 10 else 4, size = r * 0.06, spread = r * 0.7, up = 4, life = 0.8, color = function(k) return if k % 2 == 0 then c else rgb(46, 10, 16) end, drop = 12 })
		end)
		if big then
			fracture(ground + V(0, 0.3, 0), ANG(rad(-90), 0, 0), r, 10, 1.2, c, hot)
		end
	end,
	wave = function(along, width, time, _big, c, hot)
		local roll = rand(0.3, 1.1) * (if math.random() < 0.5 then -1 else 1)
		VfxDesenho.fly(along, width * 0.62, time, c, hot, roll, true) -- o corte grande, cada vez num ângulo
		VfxDesenho.fly(function(t) return along(t) * CF(0, 0, width * 0.16) end, width * 0.42, time, hot, c, -roll * 0.8, false)
		task.spawn(function()
			for i = 1, 4 do -- por onde passa, o ar abre em riscos
				task.wait(time / 5)
				local at = along(i / 5)
				fracture(at.Position, at.Rotation, width * 0.42, 3, 0.3, c, hot)
			end
		end)
	end,
	mark = function(ground, dir, size, _k, c, hot)
		kit.gash(ground + V(0, 0.1, 0), dir, 7, size * 0.07, rgb(40, 12, 16), hot, c, 0.9)
	end,
	ring = { mesh = "Placa", n = 10, size = V(1, 1.6, 1), at = function(i, n, _t, clock) return ANG(0, i / n * TAU, 0) * CF(0, sin(clock * 9 + i * 3) * 0.3 + (i % 3 - 1) * 1.6, -3.8) * ANG(rad(90), i, 0) end },
}

-- 12. POÇA DE SOMBRA: o chão escurece em poça e dela saem estacas; o golpe vem sempre de baixo
local function stakes(ground: Vector3, r: number, n: number, tall: number, life: number, c: Color3, hot: Color3)
	K.swarm({ n = K.many(n), mesh = function(i) return "Cristal" .. (i % 3 + 1) end, size = function(i) return V(tall * 0.3, tall * (0.6 + (i % 3) * 0.2), tall * 0.3) end, life = life, matte = true,
		color = function(i) return if i % 4 == 0 then c else rgb(22, 14, 36) end, at = function(i, t)
			local a = i * 2.4
			local rise = K.out(math.min(1, t * 4)) - (if t > 0.75 then (t - 0.75) * 4 else 0)
			return CF(ground + K.polar(a, r * math.sqrt(i / n), (rise - 1) * tall)) * ANG(sin(a) * 0.3, a, cos(a) * 0.3)
		end })
	kit.groundRing(ground + V(0, 0.2, 0), hot, r * 1.05, life * 0.6, 0.3)
end
local function pool(ground: Vector3, r: number, life: number)
	local spin = rand(0, TAU)
	for k = 1, 2 do -- mancha de tinta: a beira roxa por baixo e o preto por cima
		local at = CF(ground + V(0, 0.06 + k * 0.04, 0)) * ANG(0, spin, 0)
		K.swarm({ n = 1, mesh = if r > 5 then "Respingo1" else "Respingo2", size = if k == 1 then V(r * 1.1, 0.4, r * 1.1) else V(r, 1.2, r), life = life, matte = k == 2, color = if k == 1 then rgb(120, 60, 230) else rgb(12, 8, 22), fade = 1,
			scale = function(t) return K.out(math.min(1, t * 4)) * (1 - math.max(0, (t - 0.65) / 0.35) ^ 2) end, at = function() return at end })
	end
end
THEMES[12] = {
	hold = function(p, _dir, size, time, _c, _hot)
		pool(K.floor(p), size * 0.9, time + 0.4)
	end,
	burst = function(_p, ground, dir, r, i, big, c, hot)
		local at = if big then ground else ground + dir * r * 0.4 + K.polar(i * 2.3, r * 0.35)
		pool(at, r * (if big then 0.95 else 0.4), 0.9)
		stakes(at, r * (if big then 0.8 else 0.3), if big then 18 else 5, r * (if big then 0.5 else 0.4), 0.75, c, hot)
	end,
	wave = function(along, width, time, _big, c, hot)
		task.spawn(function()
			for i = 1, 7 do
				task.wait(time / 7)
				local ground = K.floor(along(i / 7).Position)
				pool(ground, width * 0.5, 0.8)
				stakes(ground, width * 0.35, 4, width * 0.55, 0.6, c, hot)
			end
		end)
	end,
	mark = function(ground, _dir, size, _k, _c, _hot)
		pool(ground, size * 0.32, 0.7)
	end,
	ring = { mesh = "Cristal1", n = 7, size = V(0.8, 2.4, 0.8), matte = true, color = function(i) return if i % 3 == 0 then rgb(130, 80, 220) else rgb(24, 14, 40) end, at = function(i, n, _t, clock) return ANG(0, i / n * TAU - clock * 1.5, 0) * CF(0, -2.6, -3.8) * ANG(rad(14), 0, 0) end },
}

THEMES[19], THEMES[21], THEMES[22] = THEMES[4], THEMES[4], THEMES[4] -- a Saber: os cortes limpos do clique
for index, theme in pairs(Temas.List) do -- 13 matilha de raio · 14 jade · 15 corvos · 16 raiz (Modo Sábio)
	THEMES[index] = theme
end

--------------------------------------------------------------------------------
-- MONTAGEM: um desenho para cada formato de golpe, com o tema do personagem
--------------------------------------------------------------------------------
-- o que TODO golpe tem quando bate: a fumaça desenhada na cor do poder, o chão que racha, pedra e poeira. O tema desenha o resto por cima
local FORMS: { [Theme]: string } = {} -- como a fumaça de cada um se abre (VfxDesenho.boom)
for index, form in pairs({ [1] = "Espiral", [3] = "Jato", [4] = "Jato", [6] = "Coluna", [7] = "Coluna", [9] = "Anel", [11] = "Jato", [12] = "Coluna", [13] = "Jato", [15] = "Coluna" }) do
	if THEMES[index] then
		FORMS[THEMES[index]] = form
	end
end
local BARE: { [Theme]: boolean } = { [THEMES[5]] = true } -- a borracha não solta fumaça colorida
local CLEAN: { [Theme]: boolean } = { [THEMES[4]] = true, [THEMES[14]] = true } -- as lâminas do 4 são só corte limpo; o jade traz a fumaça branca dele
-- a fumaça também se reveza: num golpe abre do jeito do personagem, no seguinte de outro jeito
local OTHER: { [string]: string } = { Espiral = "Anel", Jato = "Espiral", Coluna = "Anel", Anel = "Espiral" }
local function puff(theme: Theme): string?
	local own = FORMS[theme]
	return if VfxVaria.turn(theme, 3) < 3 then own else OTHER[own or "Anel"]
end
local INDEX: { [Theme]: number } = {}
for index, theme in pairs(THEMES) do
	INDEX[theme] = index
end
local function strike(theme: Theme, p: Vector3, ground: Vector3, dir: Vector3, r: number, i: number, big: boolean, c: Color3, hot: Color3)
	theme.burst(p, ground, dir, r, i, big, c, hot)
	local packed = VfxGolpes.covers(INDEX[theme]) -- o acerto é o efeito do pacote: a forma, a fumaça e a estrela genéricas saem da frente dele
	if not packed and (big or i <= 1 or i % 2 == 0) then -- a forma do acerto, uma diferente a cada golpe
		VfxVaria.impact(INDEX[theme], p, ground, dir, r, big, c, hot)
	end
	if BARE[theme] then
		return
	end
	local floor = p.Y - ground.Y < r * 0.8 + 4
	if big then
		if not CLEAN[theme] and not packed then
			VfxDesenho.boom(p:Lerp(ground, 0.4) + V(0, r * 0.12, 0), c, r * 0.72, 0.5, hot, nil, puff(theme), dir)
		end
		if not packed then
			Formas.starburst(p, math.clamp(r * 0.14, 1, 3), hot, 0.2)
		end
		kit.groundRing(ground + V(0, 0.3, 0), hot, r * 1.4, 0.45, 1.8)
		kit.cracks(ground, r * 0.8, c, 9, 1.6)
		kit.debris(ground, r * 0.35, 9, 38, 1.1)
		kit.dust(ground, r, kit.soil(ground).color)
	elseif i <= 1 or i % 3 == 0 then -- nos golpes repetidos, só de vez em quando
		if not CLEAN[theme] and not packed then
			VfxDesenho.boom(p + dir * r * 0.2, c, r * (if i <= 1 then 0.6 else 0.42), 0.34, hot, nil, puff(theme), dir)
		end
		if not packed then
			Formas.starburst(p + dir * r * 0.3, math.clamp(r * 0.1, 0.6, 1.6), hot, 0.14)
		end
		if floor then
			kit.dust(ground, r * 0.7, kit.soil(ground).color)
			kit.debris(ground, r * 0.25, 4, 26, 0.8)
		end
	end
end
local function element(theme: Theme): K.Element
	return {
		trail = function(host, size, _c, hot)
			return { kit.emitter(kit.at(host), kit.TEX.glow, hot, { Rate = 24, Lifetime = NumberRange.new(0.2, 0.4), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, size * 0.3, 1, 0) }) }
		end,
		charge = function(p, size, time, c, hot)
			theme.hold(p, V(0, 0, -1), size, time, c, hot)
		end,
		impact = function(p, ground, size, c, hot)
			strike(theme, p, ground, V(0, 0, -1), size, 1, false, c, hot)
		end,
		path = function(ground, dir, size, k, c, hot)
			theme.mark(ground, dir, size, k, c, hot)
		end,
	}
end

local function draws(theme: Theme): { [string]: K.Draw }
	local guard = K.guard({ ring = { theme.ring }, broken = function(s, ground, radius)
		strike(theme, s.pos, ground, s.dir, radius, 1, false, s.c, s.hot)
	end })
	return {
		Bolt = K.bolts({ mesh = theme.ring.mesh, size = 0.9 }),
		Dash = K.dash({
			leave = function(s, ground) theme.mark(ground, s.dir, s.ability.Size, 0, s.c, s.hot) end,
			ride = function(s, along, time) theme.wave(function(t) return along(t) * CF(0, 0, 1.5) end, s.ability.Size * 0.6, time, false, s.c, s.hot) end,
			step = function(s, ground, i) theme.mark(ground, s.dir, s.ability.Size, i / 8, s.c, s.hot) end,
			arrive = function(s, goal, ground) strike(theme, goal, ground, s.dir, s.ability.Size, 1, s.ability.Slot == "V", s.c, s.hot) end,
		}),
		Blink = K.blink({
			leave = function(s, ground) theme.mark(ground, s.dir, s.ability.Size * 1.4, 0.2, s.c, s.hot) end,
			arrive = function(s, goal, ground) strike(theme, goal, ground, s.dir, s.ability.Size, 2, s.ability.Slot == "V", s.c, s.hot) end,
		}),
		Burst = K.burst({
			cast = function(s, _ground, radius, time) theme.hold(s.pos, s.dir, math.min(8, radius * 0.6), time, s.c, s.hot) end,
			hit = function(s, ground, radius, i) strike(theme, s.pos, ground, s.dir, radius, i, s.ability.Hits == 1 and (s.ability.Slot == "V" or radius >= 16), s.c, s.hot) end,
			finish = function(s, ground, radius)
				if s.ability.Hits > 1 then
					strike(theme, s.pos, ground, s.dir, radius, s.ability.Hits + 1, s.ability.Slot == "V", s.c, s.hot)
				end
			end,
		}),
		Lane = K.lane({
			cast = function(s, _ground, width, time) theme.hold(s.pos + V(0, 1, 0), s.dir, math.min(8, width * 0.7), time, s.c, s.hot) end,
			launch = function(s, along, width, time) theme.wave(along, width, time, s.ability.Slot == "V", s.c, s.hot) end,
			step = function(s, ground, k, width) theme.mark(ground, s.dir, width, k, s.c, s.hot) end,
			finish = function(s, goal, ground, width) strike(theme, goal, ground, s.dir, width, 1, s.ability.Slot == "V", s.c, s.hot) end,
		}),
		Cone = K.cone({ blow = function(s, mouth, open)
			for i = -1, 1 do
				local dir = K.aim(Vector3.zero, s.dir):VectorToWorldSpace(V(sin(i * open * 0.7), 0, -cos(i * open * 0.7)))
				theme.wave(function(t) return K.aim(mouth + dir * s.ability.Range * t, dir) end, 6, 0.35, false, s.c, s.hot)
			end
			strike(theme, mouth + s.dir * 8, K.floor(mouth + s.dir * 8), s.dir, 9, 1, false, s.c, s.hot)
		end }),
		Orb = K.orb({
			hold = function(s, spot, time) theme.hold(spot.Position + V(0, 2, 0), s.dir, 6, time, s.c, s.hot) end,
			fly = function(s, along, time) theme.wave(along, math.clamp(s.ability.Size * 0.4, 4, 9), time, true, s.c, s.hot) end,
			boom = function(s, goal, ground, radius) strike(theme, goal, ground, s.dir, radius * 0.8, 1, true, s.c, s.hot) end,
		}),
		Strikes = K.strikes({
			cast = function(s, _ground, radius, total) theme.hold(s.pos, s.dir, math.min(9, radius * 0.5), math.min(1.2, total), s.c, s.hot) end,
			fall = function(s, ground) strike(theme, ground + V(0, 2, 0), ground, s.dir, 9, math.random(1, 6), false, s.c, s.hot) end,
		}),
		Chain = K.chain({ link = function(s, _from, to, i) strike(theme, to, K.floor(to), s.dir, 6, i, false, s.c, s.hot) end }),
		Shield = guard, Counter = guard, Fly = guard,
	}
end

-- golpes com cena própria, por Id. `nil` nos personagens 2 e 10 = o desenho original deles (VfxElementos), que é como o dono quer
local RED = rgb(255, 22, 34)
local function handOf(s: K.Scene): BasePart?
	local arm = s.model and (s.model:FindFirstChild("Right Arm") or s.model:FindFirstChild("RightHand"))
	return if arm and arm:IsA("BasePart") then arm else nil
end
local function palm(s: K.Scene): Vector3
	local arm = handOf(s)
	return if arm then (K.limb(arm) * CF(0, -arm.Size.Y / 2 - 0.4, 0)).Position else s.pos + s.dir * 2
end
-- AZUL: a esfera sai da palma, vai até o ponto e o redemoinho puxa tudo para ela antes de implodir
local function azul(): K.Draw
	return K.burst({
		cast = function(s, _ground, radius, time)
			task.spawn(Infinito.pull, s.pos, radius * 0.9, time + 0.5, 3, palm(s), time, true)
		end,
		hit = function(s, ground, radius)
			kit.debris(ground, radius * 0.5, 6, 20, 0.8)
			if s.mine then
				s.mine.punch(-7, 0.4)
			end
		end,
	})
end
-- VERMELHO: a bola densa sai da mão e estoura na frente, empurrando tudo
local function vermelho(big: number): K.Draw
	return K.burst({
		cast = function(s, _ground, radius, time)
			Infinito.repel(s.pos - s.dir * (s.ability.Range + 1), s.dir * 5, radius * 0.55 * big, time, 70, 3, true)
		end,
		hit = function(s, ground, radius)
			for i = -2, 2 do -- o chão é arrancado em leque, para a frente
				local out = CFrame.Angles(0, i * 0.34, 0) * s.dir
				kit.gash(ground + out * 3 + V(0, 0.1, 0), out, radius * 0.8, 1.1, kit.soil(ground).color:Lerp(Color3.new(0, 0, 0), 0.5), RED, rgb(90, 10, 16), 2)
			end
			kit.debris(ground + s.dir * 4, radius * 0.4, 9, 34, 0.9)
		end,
	})
end
-- ROXO: a cena completa do Vazio Roxo (VfxVazio): a vermelha nasce numa mão, a azul na outra, as duas viram uma só e ela apaga o que houver no caminho
local function ROXO(s: K.Scene)
	local a = s.ability
	local width = math.clamp(if type(s.more) == "number" then s.more * 0.8 else a.Size, 8, 20)
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local lens = s.mine
	VfxVazio.play(s.pos, s.dir, a.Range, width, cast, a.Speed, if lens then { sound = function(name: string, volume: number, pitch: number)
		Audio.play(name, volume, pitch)
	end, flash = lens.flash } else nil, true)
end

-- o que se soma ao desenho original do golpe
type Extra = (s: K.Scene) -> ()
-- BOLA DE FOGO: os sinais de mão, o ar entrando e o sopro pela boca; a esfera que voa é a de sempre
local function mouth(s: K.Scene): CFrame?
	local head = s.model and s.model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return nil
	end
	local at = K.limb(head) * V(0, -head.Size.Y * 0.2, -head.Size.Z * 0.56)
	return CFrame.lookAt(at, at + s.dir)
end
local function sinais(s: K.Scene)
	local cast = if type(s.time) == "number" then s.time else s.ability.CastTime
	local steps, close = HeroPose.fireSeals(cast)
	local where = if s.mine then nil else s.pos
	HandSign.sequence(s.model, steps, close + 0.02, s.hot, function(n)
		Audio.play(if n == #steps then "SinalFim" else "SinalMao", 0.8, 1 + (n * 5 % 4) * 0.04, where)
	end)
	task.wait(close)
	Audio.play("Dash", 0.45, 0.55, where) -- o ar entrando
	local at = mouth(s)
	if at then
		VfxArtes.breath(function() return mouth(s) end, 5, cast - close + 0.4)
	end
end
local function sopro(s: K.Scene) -- a labareda que empurra a bola para fora da boca
	if s.more == "tiro" then
		VfxArtes.breath(function() return mouth(s) end, 13, 0.35)
	end
end
-- CHAMAS NEGRAS: fogo preto de borda roxa que fica queimando no chão depois do golpe
local RIM, COAL = rgb(112, 60, 220), rgb(12, 8, 18)
local function negras(at: () -> Vector3, r: number, n: number, tall: number, life: number)
	for layer = 1, 2 do -- a clara aparece pelas beiras da escura
		K.swarm({ n = K.many(n), mesh = "Labareda", size = function(i)
			return V(1, 1, 1) * tall * (0.55 + (i % 4) * 0.2) * (if layer == 1 then 1 else 1.1)
		end, life = life, color = if layer == 1 then RIM else COAL, matte = layer == 2, scale = function(t, i)
			return math.min(1, t * 6) * (1 - math.max(0, (t - 0.7) / 0.3)) * (0.82 + 0.18 * sin(t * life * 12 + i * 2))
		end, at = function(i, t)
			local a = i * 2.4
			return CF(at() + K.polar(a, r * math.sqrt(i / n))) * ANG(0, a + t * 0.6, rad(9) * sin(t * life * 6 + i))
		end })
	end
end
local CHAMAS: K.Draw = K.orb({
	hold = function(s, spot, time)
		negras(function() return spot.Position + s.dir * 2.4 - V(0, 0.8, 0) end, 0.8, 5, 1.6, time + 0.1)
	end,
	fly = function(_s, along, time)
		local here = along(0).Position
		negras(function() return here end, 2.2, 12, 4.4, time + 0.05)
		task.spawn(function()
			local done = 0
			Formas.animate(time, function(t)
				here = along(t).Position - V(0, 1.4, 0)
				if t * 6 >= done then -- deixa um rastro que continua queimando
					done += 1
					local ground = K.floor(here)
					negras(function() return ground end, 1.8, 4, 2.4, 2.2)
					kit.scorch(ground, 3, 3)
				end
			end)
		end)
	end,
	boom = function(_s, goal, ground, radius)
		kit.flash(goal, RIM, 3)
		negras(function() return ground end, radius * 0.72, 26, radius * 0.42, 4) -- fica queimando o tempo da Queimadura
		VfxMalha.burst("Coroa", CF(goal), { Color = COAL, Life = 0.6, From = V(1, 1, 1), To = V(1, 1, 1) * radius * 0.8, Turn = 0.5, Matte = true })
		VfxMalha.burst("Onda", CF(ground + V(0, 1, 0)), { Color = RIM, Life = 0.6, From = V(1, 1, 1), To = V(radius, radius * 0.5, radius), Turn = 1.2 })
		kit.scorch(ground, radius * 0.8, 5)
		kit.cracks(ground, radius * 0.7, RIM, 8, 1.6)
		kit.debris(ground, radius * 0.4, 6, 24, 0.8)
	end,
})

-- BOLA DE FOGO: a esfera em chamas e a explosão são os efeitos do arquivo do dono (VfxGolpes: BolaDeFogo, FogoGrande e AcertoFogo); aqui fica o que o fogo faz no chão
local BOLA: K.Draw = K.orb({
	hold = function() end, -- antes de sair valem os sinais de mão (HOLD)
	fly = function(_s, along, time)
		local host = kit.anchor(along(0), time + 0.2)
		kit.light(host, rgb(255, 140, 50), 34, time, true)
		task.spawn(function()
			local done = 0
			Formas.animate(time, function(t)
				host.CFrame = along(t)
				if t * 7 >= done then -- o chão fica chamuscado por onde ela passa
					done += 1
					kit.scorch(K.floor(host.Position), 2.6, 2.4)
				end
			end)
		end)
	end,
	boom = function(_s, goal, ground, radius)
		kit.light(kit.anchor(CF(goal), 0.9), rgb(255, 130, 40), 50, 0.8)
		kit.groundRing(ground + V(0, 0.3, 0), rgb(255, 170, 80), radius * 1.3, 0.45, 1.6)
		kit.scorch(ground, radius * 0.85, 5)
		kit.cracks(ground, radius * 0.7, rgb(255, 96, 24), 8, 1.6)
		kit.debris(ground, radius * 0.4, 8, 32, 1)
		kit.dust(ground, radius * 0.8, kit.soil(ground).color)
		kit.embers(ground + V(0, 2, 0), rgb(255, 130, 40), 26, 26, 6)
	end,
})

local SPECIAL: { [string]: K.Draw } = {
	ArcoVoltaicoBaseX = BOLA,
	ParalaxeBaseZ = azul(), ParalaxeAltaZ = azul(), ParalaxeBaseX = vermelho(1), ParalaxeAltaX = vermelho(1.2), ParalaxeAltaC = ROXO, ArcoVoltaicoAltaX = CHAMAS,
	-- o feixe azul do arquivo do dono do jogo; o do modo desperto é o mesmo, menor e rápido
	ZeniteBaseV = VfxKame.draw({ Model = "Kamehameha", Stay = 0.55, Power = 2, Reach = 1.6 }), ZeniteAltaZ = VfxKame.draw({ Model = "KamehamehaRapido", Stay = 0.16, Power = 1, Reach = 1 }),
	ParalaxeAltaV = function() end, -- a expansão de domínio é uma cena do ClientController
	-- o Vigia da Tempestade levanta atrás de quem usa, corta com uma lâmina e crava as duas; sem a malha dele vem o guardião de ossos
	ArcoVoltaicoAltaC = K.burst({ -- s.pos = onde as lâminas batem. Da primeira vez chama o gigante; com ele em campo, só repete o golpe
		cast = function(s, ground, radius, time)
			local a = s.ability
			local where = if s.mine then nil else s.pos
			local feet = s.pos - s.dir * a.Range
			local arrive = time > 2 -- o servidor manda um tempo maior na primeira vez: é a chegada
			local birth = GameConfig.Vigia.Birth
			local fresh = VigiaCliente.call(s.model, GameConfig.Vigia.Time + 1, if arrive then VigiaChegada.Rise else time * 0.62, if arrive then time - birth else nil, if arrive then birth else nil)
			if not arrive then
				Audio.play("Awaken", if fresh then 0.6 else 0.35, 0.7, where)
			end
			if not Vigia.active(s.model) then -- guardião de ossos: ele mesmo bate com as mãos na frente de quem chamou
				task.delay(time, VigiaCliente.crash, feet + s.dir * 12, feet + kit.GROUND, 12, true)
				return
			end
			local hits = { time }
			for i = 2, a.Hits do
				hits[i] = time + (i - 1) * a.Interval
			end
			if fresh and arrive then
				VigiaChegada.play(s.model :: Model, s.mine, feet, s.dir, hits[#hits])
			end
			Vigia.strike(s.model, s.dir, hits, function(i, tip)
				Audio.play(if i == 1 then "SusanooCorte" else "Slam", 0.9, 0.7, where)
				if i < #hits then -- o corte: uma lua de luz varre a frente
					kit.slash(K.aim(V(tip.X, ground.Y + 5, tip.Z), s.dir) * ANG(0, 0, rad(-24)), Vigia.Lilac, radius * 2.4, 2.4, 0.34)
					VigiaCliente.crash(tip, ground, radius, false)
					return
				end
				VigiaCliente.crash(tip, ground, radius * 1.6, true)
				for k = 1, 4 do -- raios sobem das lâminas cravadas
					local q = V(tip.X, ground.Y, tip.Z) + K.polar(k * 1.6, radius * 0.8, 0)
					kit.bolt(q, q + V(rand(-6, 6), rand(20, 34), rand(-6, 6)), if k % 2 == 0 then Vigia.Pale else Vigia.Lilac, 0.9, 0.2, 1)
				end
			end)
		end,
	}),
}

for id, draw in pairs(VfxNika.Draw) do -- os golpes do Gear 5
	SPECIAL[id] = draw
end
for id, draw in pairs(VfxShikai.Draw) do -- o Umbral sem a Bankai: Getsuga azul, combo, passo, guarda e o Getsuga gigante
	SPECIAL[id] = draw
end
for id, draw in pairs(VfxIchigo.Draw) do -- Getsuga, Scream e Cero da Bankai, com os arquivos do dono do jogo
	SPECIAL[id] = draw
end
for id, draw in pairs(VfxGuts.Draw) do -- os golpes do Guts, com os arquivos do dono do jogo
	SPECIAL[id] = draw
end
for id, draw in pairs(VfxAizen.Draw) do -- os golpes do Aizen
	SPECIAL[id] = draw
end
for id, draw in pairs(VfxSaber.Draw) do -- os golpes da Saber, com os arquivos do dono do jogo
	SPECIAL[id] = draw
end
for id, draw in pairs(VfxSukuna.Draw) do -- os golpes do Ruptura, com os arquivos do dono do jogo
	SPECIAL[id] = draw
end
for id, draw in pairs(VfxRastro.Draw) do -- os golpes do Shinra nas três formas
	SPECIAL[id] = draw
end
for id, draw in pairs(LutasVento.Draw) do -- esfera, disco e clones do Vendaval
	SPECIAL[id] = draw
end
for id, draw in pairs(ArcoArtes.Draw) do -- os golpes do ArcoVoltaico com cena própria
	SPECIAL[id] = draw
end

-- CORPO DE BORRACHA (MolaRubra): em cada golpe um braço, uma mão ou um pé estica até onde o golpe acerta (Borracha)
local function reach(s: K.Scene, o: Borracha.Stretch)
	if type(s.more) ~= "string" then
		task.spawn(Borracha.stretch, s.model, o)
	end
end
local function long(s: K.Scene, far: number, x: number?, y: number?): (Vector3) -> Vector3
	local goal = s.pos + s.dir * far + K.side(s.dir) * (x or 0) + V(0, y or 0.6, 0)
	return function()
		return goal
	end
end
local function castOf(s: K.Scene): number
	return if type(s.time) == "number" then s.time else s.ability.CastTime
end
local function soco(size: number, hold: number): Extra -- o braço estica para trás, pega embalo e vai num soco reto até o fim do alcance
	return function(s)
		local a = s.ability
		local cast = castOf(s)
		reach(s, { limb = "Right Arm", goal = long(s, -math.min(4 + cast * 9, 13), 1.6, 1.2), out = cast * 0.66, hold = cast * 0.24, back = cast * 0.1, size = 1 + (size - 1) * 0.35, bend = 0.4 })
		reach(s, { limb = "Right Arm", goal = long(s, a.Range), wait = castOf(s), out = a.Range / a.Speed, hold = hold, back = 0.24, size = size, bend = 1.5 })
	end
end
local function rajada(size: number, far: number): Extra -- os braços se revezam, cada um por um caminho
	return function(s)
		local a: any = s.ability
		local cast = castOf(s)
		for i = 1, a.Hits do
			local x = if i % 2 == 0 then -1 else 1
			reach(s, { limb = if x > 0 then "Right Arm" else "Left Arm", goal = long(s, far, x * rand(-0.5, 3.4), rand(-1.4, 3)), wait = math.max(0, cast + (i - 1) * a.Interval - 0.05), out = 0.07, hold = 0.04, back = 0.12, size = size, bend = rand(1, 3.4) })
		end
	end
end
local function agarra(size: number): Extra -- as duas mãos agarram lá na frente e puxam o corpo
	return function(s)
		local a = s.ability
		local time = a.Range / a.Speed
		for _, x in ipairs({ -1, 1 }) do
			reach(s, { limb = if x > 0 then "Right Arm" else "Left Arm", goal = long(s, a.Range + 5, x * 1.3), out = 0.07, hold = math.max(0.05, time - 0.07), back = 0.14, size = size, bend = 0.4 })
		end
	end
end
local function pisao(s: K.Scene) -- a perna sobe até o alto e o pé desce esmagando
	if type(s.more) == "string" then
		return
	end
	local cast = castOf(s)
	local t0 = os.clock()
	local top = s.pos + V(0, 24, 0) + s.dir * 3
	local ground = K.floor(s.pos + s.dir * 1.5)
	local rise = cast * 0.62
	reach(s, { limb = "Right Leg", goal = function()
		local k = math.clamp((os.clock() - t0 - cast + 0.13) / 0.13, 0, 1)
		return top:Lerp(ground, k * k)
	end, out = rise, hold = cast - rise + 0.22, back = 0.16, size = 2.6, bend = 2 })
end

local EXTRA: { [string]: Extra } = {
	MolaRubraBaseZ = soco(1.5, 0.1), MolaRubraBaseX = rajada(1.3, 12), MolaRubraBaseC = agarra(1.4), MolaRubraBaseV = pisao,
	ArcoVoltaicoBaseX = sopro,
}
for id, draw in pairs(VfxRastro.Extra) do -- a decolagem do Shinra
	EXTRA[id] = draw
end
-- preparação própria de um golpe que, depois de sair, usa o desenho de sempre
local HOLD: { [string]: Extra } = { ArcoVoltaicoBaseX = sinais }
local ORIGINAL: { [number]: boolean } = { [2] = true, [10] = true } -- Sasuke e Gojo: os golpes sem cena própria usam o desenho de antes

local LutasMarcas = {}
LutasMarcas.Themes = THEMES
local made: { [number]: { element: K.Element, draw: { [string]: K.Draw } } } = {}
function LutasMarcas.of(index: number): { element: K.Element, draw: { [string]: K.Draw } }
	local found = made[index]
	if not found then
		local theme = THEMES[index]
		found = { element = element(theme), draw = draws(theme) }
		made[index] = found
	end
	return found
end
-- desenho de uma habilidade: a cena própria dela ou o formato no tema do personagem
function LutasMarcas.draw(index: number, a: any): K.Draw?
	return SPECIAL[a.Id] or Temas.Special[a.Id] or (if ORIGINAL[index] then nil else LutasMarcas.of(index).draw[a.Shape])
end
-- material do personagem (rastro, preparação, impacto); nil = o do elemento, como era antes
function LutasMarcas.element(index: number): K.Element?
	return if ORIGINAL[index] then nil else LutasMarcas.of(index).element
end
function LutasMarcas.extra(id: string): Extra?
	return EXTRA[id]
end
function LutasMarcas.hold(id: string): Extra?
	return HOLD[id]
end

-- socos de quem não tem roupa: o braço e a perna esticam de verdade
LutasMarcas.Punches = {
	[5] = K.luta({
		blow = function(here, dir, step, color)
			local model = Borracha.at(here)
			if model and VfxNika.awake(model) then
				VfxNika.blow(model, here, dir, step)
				return
			end
			local x = if step % 2 == 0 then -0.9 else 0.9
			local home = K.aim(here + V(0, 0.8, 0), dir) * CF(x, 0, -0.6)
			local far = home * CF(0, 0, -7)
			task.spawn(Borracha.stretch, Borracha.at(here), { limb = if step == 5 then "Right Leg" elseif x > 0 then "Right Arm" else "Left Arm", goal = function() -- o quinto golpe é um chute
				return far.Position + V(0, if step == 5 then 2 else 0, 0)
			end, out = 0.07, hold = 0.06, back = 0.14, size = if step >= 3 then 1.6 else 1.25, bend = 0.8 })
			kit.flash(far.Position, WHITE, if step >= 3 then 0.6 else 0.45)
		end,
		flurry = function(here, dir, n, color)
			local model = Borracha.at(here)
			if model and VfxNika.awake(model) then
				VfxNika.flurry(model, here, dir, n)
				return
			end
			local home = K.aim(here + V(0, rand(0.2, 1.4), 0), dir) * CF(if n % 2 == 0 then 0.9 else -0.9, 0, -0.4)
			local far = home * CF(rand(-1.4, 1.4), rand(-0.6, 1.2), -rand(6, 8))
			task.spawn(Borracha.stretch, Borracha.at(here), { limb = if n % 2 == 0 then "Right Arm" else "Left Arm", goal = function()
				return far.Position
			end, out = 0.05, hold = 0.02, back = 0.09, size = 1.25, bend = rand(0.5, 2) })
			kit.flash(far.Position, WHITE, 0.35)
		end,
		final = function(center, ground, dir, radius, color)
			local model = Borracha.at(center - dir * 8) or Borracha.at(center)
			if model and VfxNika.awake(model) then
				VfxNika.final(center, ground, dir, radius)
				return
			end
			THEMES[5].burst(center, ground, dir, radius, 1, true, color, WHITE)
			kit.dust(ground, radius * 0.6, kit.soil(ground).color)
		end,
	}),
} :: { [number]: any }

return LutasMarcas
