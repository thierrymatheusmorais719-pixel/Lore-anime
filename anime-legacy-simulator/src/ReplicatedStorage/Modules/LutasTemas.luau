--!strict
-- LutasTemas (ModuleScript) — ReplicatedStorage > Modules > LutasTemas
-- O desenho dos golpes de Kakashi (13), Shisui (14) e Ituchi (15), no mesmo formato dos temas do LutasMarcas:
--   17 sol: garras de luz dourada, caudas que descem do alto e a Bijudama · 16 raízes do Modo Sábio
--   13 matilha: lobos de raio que mordem · 14 jade: agulhas, cortes cruzados e a broca que gira · 15 corvos: bandos de asas negras e fogo rubro
-- Tudo desenho original do jogo. Só no CLIENTE: dano, alcance e tempos ficam na ficha (PowerConfig) e no servidor.

local K = require(script.Parent:WaitForChild("LutaKit"))
local OrbeRachada = require(script.Parent:WaitForChild("OrbeRachada"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local rad, sin, cos = math.rad, math.sin, math.cos
local UP = Vector3.yAxis
local VIOLET, BLOOD = Color3.fromRGB(150, 70, 255), Color3.fromRGB(255, 40, 70)
local INKY, WINE = Color3.fromRGB(24, 14, 22), Color3.fromRGB(96, 10, 18)
type Along = (t: number) -> CFrame

local LutasTemas = {}

local function up(t: number): number -- nasce com um tranco e some no fim
	return math.min(1, t * 7) * (if t > 0.7 then math.max(0.02, 1 - (t - 0.7) / 0.3) else 1)
end

--------------------------------------------------------------------------------
-- 13. MATILHA: a cabeça de um lobo de raio que avança e morde, com faíscas soltas da juba
--------------------------------------------------------------------------------
-- `at` = o caminho da cabeça; a mordida é um tranco para a frente perto do fim
local function wolf(at: Along, size: number, life: number, c: Color3, hot: Color3)
	K.swarm({ n = 1, mesh = "Lobo", size = size, color = c, life = life, trail = size * 0.5, glow = hot, scale = up, at = function(_i, t)
		return at(t) * CF(0, sin(t * 26) * size * 0.05, 0)
	end })
	task.spawn(function()
		for k = 1, 3 do -- a juba solta raios
			task.wait(life / 4)
			local here = at(k / 4)
			local tail = here * CF(rand(-0.6, 0.6) * size, rand(0, 0.8) * size, size * 1.5)
			kit.bolt(here.Position, tail.Position, hot, size * 0.05, 0.2, 1)
		end
	end)
end
local function jolt(ground: Vector3, r: number, n: number, c: Color3, hot: Color3)
	for i = 1, n do
		local out = K.polar(i / n * TAU + rand(-0.3, 0.3), r, 0.3)
		kit.bolt(ground + V(0, 0.4, 0), ground + out, if i % 2 == 0 then hot else c, 0.18, 0.3, 1)
	end
end
local pack = {
	hold = function(p: Vector3, dir: Vector3, size: number, time: number, c: Color3, hot: Color3)
		local front = K.aim(p + dir * 2.6 + V(0, 0.4, 0), dir)
		K.swarm({ n = 1, mesh = "Lobo", size = size * 0.42, color = c, life = time + 0.12, scale = function(t) return math.min(1, 0.15 + t) end, at = function(_i, t)
			return front * CF(rand(-0.05, 0.05), rand(-0.05, 0.05), 1.4 * (1 - t))
		end })
		jolt(K.floor(p), size * 0.6, 4, c, hot)
	end,
	burst = function(p: Vector3, ground: Vector3, dir: Vector3, r: number, i: number, big: boolean, c: Color3, hot: Color3)
		local n = if big then 3 else 1
		for k = 1, n do
			local turn = if big then (k - 2) * 0.8 else (if i % 2 == 0 then 0.55 else -0.55)
			local way = K.aim(p + V(0, r * 0.08, 0), dir) * ANG(0, turn, 0)
			wolf(function(t) return way * CF(0, sin(t * math.pi) * r * 0.16, r * 0.5 - K.out(t) * r * 1.05) end, math.clamp(r * (if big then 0.36 else 0.34), 2, 9), 0.42, c, hot)
		end
		jolt(ground, r * 0.7, if big then 8 else 4, c, hot)
		if big then
			kit.bolt(p + V(rand(-4, 4), 38, rand(-4, 4)), ground, hot, 1, 0.35, 3)
			kit.cracks(ground, r * 0.7, c, 8, 1.5)
			kit.flash(p, c, 1.1)
		end
	end,
	wave = function(along: Along, width: number, time: number, big: boolean, c: Color3, hot: Color3)
		wolf(along, width * 0.55, time + 0.1, hot, c)
		for _, s in ipairs({ -1, 1 }) do -- dois companheiros correm ao lado, um pouco atrás
			wolf(function(t) return along(math.max(0, t - 0.08)) * CF(s * width * (0.55 + 0.1 * sin(t * 9)), -width * 0.08, width * 0.35) end, width * (if big then 0.3 else 0.22), time + 0.1, c, hot)
		end
	end,
	mark = function(ground: Vector3, dir: Vector3, size: number, _k: number, c: Color3, hot: Color3)
		local side = K.side(dir) * size * 0.3
		kit.bolt(ground - side + V(0, 0.4, 0), ground + side + V(0, 0.4, 0), hot, 0.14, 0.24, 1)
		kit.scorch(ground, size * 0.2, 0.7)
	end,
	ring = { mesh = "Lobo", n = 5, size = 1.2, at = function(i: number, n: number, _t: number, clock: number)
		return ANG(0, clock * 3.4 + i / n * TAU, 0) * CF(4.2, 0.3 + sin(clock * 5 + i * 2) * 0.5, 0)
	end },
}

--------------------------------------------------------------------------------
-- 14. JADE: cortes que se cruzam, agulhas que furam e uma broca que gira
--------------------------------------------------------------------------------
local function needles(p: Vector3, dir: Vector3, r: number, n: number, life: number, hot: Color3)
	K.swarm({ n = K.many(n), mesh = "Lanca", size = V(r * 0.05, r * 0.05, r * 0.24), life = life, color = hot, trail = r * 0.04, scale = up, at = function(i, t)
		local open = K.aim(p, dir) * ANG(sin(i * 2.4) * 0.5, cos(i * 2.4) * 0.7, 0)
		return open * CF(0, 0, -K.out(t) * r)
	end })
end
local function drill(at: Along, size: number, life: number, c: Color3, hot: Color3) -- lâminas em espiral, finas na ponta
	K.swarm({ n = K.many(15), mesh = "Folha", size = V(size * 0.34, size * 0.3, size * 0.36), life = life, color = function(i) return if i % 3 == 0 then hot else c end, trail = size * 0.12, glow = hot, scale = up,
		at = function(i, t)
			local u = (i % 15) / 14
			return at(t) * CF(0, 0, -size * (1 - 1.9 * u)) * ANG(0, 0, u * 9 - t * 30) * CF(0, size * (0.08 + 0.46 * u), 0) * ANG(rad(16), rad(66), 0)
		end })
end
local jade = {
	hold = function(p: Vector3, dir: Vector3, size: number, time: number, c: Color3, hot: Color3)
		K.swarm({ n = 8, mesh = "Folha", size = size * 0.12, life = time + 0.1, color = function(i) return if i % 2 == 0 then hot else c end, at = function(i, t)
			return K.aim(p + dir * 1.6, dir) * ANG(0, 0, i / 8 * TAU + t * 7) * CF(0, size * 0.55 * (1 - t * 0.75), 0) * ANG(0, 0, rad(60))
		end })
	end,
	burst = function(p: Vector3, ground: Vector3, dir: Vector3, r: number, i: number, big: boolean, c: Color3, hot: Color3)
		local cf = K.aim(p + V(0, 0.8, 0), dir)
		for k = 1, if big then 4 else 2 do -- cortes cruzados, cada um num ângulo
			local host = kit.anchor(cf * CF(rand(-0.1, 0.1) * r, rand(-0.05, 0.15) * r, 0), 0.4)
			Formas.arc(host, ANG(0, 0, rad(38 + k * 74 + i * 31)), r * 0.8, -2.5, 1.9, r * 0.16, c, 0.12, 0.34)
			Formas.arc(host, ANG(0, 0, rad(38 + k * 74 + i * 31)), r * 0.84, -2.4, 1.7, r * 0.04, hot, 0, 0.3)
		end
		needles(p, dir, r, if big then 12 else 4, 0.32, hot)
		if big then
			drill(function(t) return CF(p + V(0, r * (0.9 - t), 0)) * ANG(rad(-90), 0, 0) end, r * 0.62, 0.55, c, hot)
			Formas.swirl(CF(ground + V(0, 0.6, 0)), r * 0.8, 5, 0.5, hot, 0.5)
			kit.cracks(ground, r * 0.7, c, 8, 1.5)
		end
		K.loose(p, { mesh = "Folha", n = 5, size = 0.45, spread = r * 0.8, up = 4, life = 0.9, color = c, float = true, drop = 5, matte = false })
	end,
	wave = function(along: Along, width: number, time: number, big: boolean, c: Color3, hot: Color3)
		drill(along, width * (if big then 1 else 0.7), time + 0.08, c, hot)
		if big then
			Formas.windDome(along(0).Position, width * 0.7, 4, 1.4, hot, 0.35)
		end
	end,
	mark = function(ground: Vector3, _dir: Vector3, size: number, _k: number, _c: Color3, hot: Color3)
		Formas.swirl(CF(ground + V(0, 0.4, 0)), size * 0.3, 2, 0.2, hot, 0.35)
		kit.dust(ground, size * 0.25, kit.soil(ground).color)
	end,
	ring = { mesh = "Folha", n = 12, size = 0.8, at = function(i: number, n: number, _t: number, clock: number)
		local layer = i % 2
		return ANG(0, (if layer == 0 then 1 else -1) * clock * 4 + i / n * TAU, 0) * CF(0, layer * 2 - 0.6, -3.8) * ANG(0, rad(90), rad(20))
	end },
}

--------------------------------------------------------------------------------
-- 15. CORVOS: um bando de asas negras com olhos e bordas de fogo rubro
--------------------------------------------------------------------------------
-- as asas batem mudando a altura da peça
local function flock(o: { n: number, size: number, life: number, at: (i: number, t: number) -> CFrame, glow: Color3? })
	local n = K.many(o.n)
	local birds = table.create(n)
	for i = 1, n do
		birds[i] = K.piece("Corvo", o.at(i, 0), V(0.05, 0.05, 0.05), if i % 4 == 0 then WINE else INKY, o.life + 0.3, true)
		if o.glow and i % 2 == 1 then
			local a, b = kit.at(birds[i].part, V(-o.size * 0.25, 0, 0)), kit.at(birds[i].part, V(o.size * 0.25, 0, 0))
			local line = Instance.new("Trail")
			line.Attachment0, line.Attachment1, line.Color, line.Lifetime = a, b, ColorSequence.new(o.glow), 0.2
			line.FaceCamera, line.LightEmission, line.LightInfluence, line.MinLength = true, 0.7, 0, 0.1
			line.Transparency, line.WidthScale = NumberSequence.new(0.35, 1), NumberSequence.new(1, 0)
			line.Parent = birds[i].part
		end
	end
	task.spawn(function()
		local clock = 0
		Formas.animate(o.life, function(t: number, dt: number)
			clock += dt
			local s = o.size * up(t)
			for i, bird in ipairs(birds) do
				bird.move(o.at(i, t), V(s, s * (0.55 + 0.75 * sin(clock * 24 + i * 1.7)), s))
			end
		end)
		for _, bird in ipairs(birds) do
			bird.part:Destroy()
		end
	end)
end
local crows = {
	hold = function(p: Vector3, _dir: Vector3, size: number, time: number, c: Color3, _hot: Color3)
		flock({ n = 6, size = 0.9, life = time + 0.12, glow = c, at = function(i, t)
			local a = i / 6 * TAU + t * 5
			return CF(p) * ANG(0, -a, 0) * CF(size * 0.45 * (1.25 - t * 0.5), -1 + i * 0.5 + t, 0)
		end })
	end,
	burst = function(p: Vector3, ground: Vector3, dir: Vector3, r: number, i: number, big: boolean, c: Color3, hot: Color3)
		flock({ n = if big then 18 else 7, size = math.clamp(r * 0.12, 1, 2.6), life = if big then 1 else 0.6, glow = c, at = function(k, t)
			local a = k * 2.399 + i
			if big then -- o redemoinho: sobe girando e abre
				return CF(ground) * ANG(0, -(a + t * 6), 0) * CF(r * (0.25 + 0.55 * t) * (0.6 + 0.4 * sin(k)), 1 + (k % 6) * r * 0.12 + t * r * 0.35, 0) * ANG(rad(12), 0, rad(-18))
			end
			local way = K.aim(p, (dir + K.polar(a, 0.9, 0.35 + 0.3 * sin(k))).Unit)
			return way * CF(0, t * r * 0.2, r * 0.3 - K.out(t) * r)
		end })
		kit.blaze(ground, r * (if big then 0.55 else 0.3), r * (if big then 0.7 else 0.4), c, hot, if big then 0.9 else 0.45)
		if big then
			Formas.swirl(CF(ground + V(0, 1, 0)), r * 0.8, 5, 0.7, c, 0.6)
			kit.scorch(ground, r * 0.5, 3)
			kit.flash(p, c, 1)
		end
	end,
	wave = function(along: Along, width: number, time: number, big: boolean, c: Color3, hot: Color3)
		flock({ n = if big then 14 else 8, size = math.clamp(width * 0.18, 1, 2.4), life = time + 0.12, glow = hot, at = function(i, t)
			local a = i * 2.399 + t * 8
			return along(math.max(0, t - (i % 4) * 0.03)) * CF(cos(a) * width * 0.42, sin(a) * width * 0.3 + 0.5, (i % 5) * 0.7) * ANG(0, 0, cos(a) * 0.5)
		end })
		if big then -- o fogo no meio do bando
			K.swarm({ n = 3, mesh = "Labareda", size = width * 0.28, life = time, color = function(i) return if i == 1 then hot else c end, alpha = 0.25, scale = up, at = function(i, t)
				return along(t) * ANG(0, 0, i * 2 + t * 12)
			end })
		end
	end,
	mark = function(ground: Vector3, _dir: Vector3, size: number, _k: number, c: Color3, hot: Color3)
		kit.blaze(ground, size * 0.16, size * 0.3, c, hot, 0.4)
		K.loose(ground + V(0, 1, 0), { mesh = "Pena", n = 2, size = 0.4, spread = size * 0.3, up = 2, life = 0.8, color = INKY, float = true, drop = 3 })
	end,
	ring = { mesh = "Corvo", n = 8, size = 1, matte = true, color = function(i: number): Color3 return if i % 4 == 0 then WINE else INKY end, at = function(i: number, n: number, _t: number, clock: number)
		return ANG(0, -(clock * 3 + i / n * TAU), 0) * CF(4, (i % 3) * 1.4 - 1 + sin(clock * 4 + i) * 0.3, 0) * ANG(0, 0, rad(-14))
	end },
}

--------------------------------------------------------------------------------
-- 16. RAIZ (Modo Sábio do Vendaval): madeira, espinhos e pedra, com folhas soltas. Tudo fosco: é a natureza, não energia
--------------------------------------------------------------------------------
local BARK, MOSS, STONE, LEAF = Color3.fromRGB(176, 124, 78), Color3.fromRGB(134, 146, 74), Color3.fromRGB(188, 180, 166), Color3.fromRGB(88, 176, 78)
local function leaves(p: Vector3, n: number, spread: number)
	K.loose(p, { mesh = "Folha", n = n, size = 0.5, spread = spread, up = 5, life = 1.3, color = function(i) return if i % 3 == 0 then LEAF:Lerp(Color3.new(1, 1, 0.6), 0.35) else LEAF end, float = true, drop = 5, matte = true })
end
local function thorns(ground: Vector3, r: number, n: number, size: number, life: number) -- brotam inclinados para fora e voltam para a terra
	K.swarm({ n = K.many(n), mesh = "Espinho", size = size, life = life, matte = true, color = function(i) return if i % 3 == 0 then BARK else MOSS end, at = function(i, t)
		local a, far = i * 2.399, r * math.sqrt((i % n + 0.5) / n)
		local grow = math.min(1, t * 6) * (if t > 0.75 then 1 - (t - 0.75) / 0.25 else 1)
		return CF(ground + K.polar(a, far, size * (1.5 * grow - 1.35))) * ANG(0, -a, 0) * ANG(0, 0, rad(-26 * far / r)) * ANG(0, i * 1.3, 0)
	end })
end
local root = {
	hold = function(p: Vector3, dir: Vector3, size: number, time: number, c: Color3, hot: Color3)
		leaves(K.floor(p) + V(0, 1, 0), 5, size * 0.4)
		thorns(K.floor(p), size * 0.5, 5, 1.2, time + 0.3)
		kit.dust(K.floor(p), size * 0.4, kit.soil(p).color)
	end,
	burst = function(p: Vector3, ground: Vector3, _dir: Vector3, r: number, _i: number, big: boolean, c: Color3, _hot: Color3)
		thorns(ground, r * 0.7, if big then 16 else 6, math.clamp(r * 0.22, 1.6, 5), if big then 1.1 else 0.8)
		kit.debris(ground, r * 0.3, 5, 26, 0.9)
		kit.dust(ground, r * 0.7, kit.soil(ground).color)
		leaves(p, if big then 10 else 4, r * 0.7)
	end,
	wave = function(along: Along, width: number, time: number, _big: boolean, _c: Color3, _hot: Color3)
		K.swarm({ n = 1, mesh = "PunhoTronco", size = width * 0.5, life = time + 0.12, matte = true, color = BARK, scale = up, at = function(_i, t) return along(t) * ANG(0, 0, t * 2) end })
	end,
	mark = function(ground: Vector3, _dir: Vector3, size: number, _k: number, _c: Color3, _hot: Color3)
		thorns(ground, size * 0.3, 2, 1.2, 0.7)
		kit.dust(ground, size * 0.3, kit.soil(ground).color)
	end,
	ring = { mesh = "Folha", n = 10, size = 0.7, matte = true, color = function(): Color3 return LEAF end, at = function(i: number, n: number, _t: number, clock: number)
		return ANG(0, clock * 2.4 + i / n * TAU, 0) * CF(3.6, sin(clock * 3 + i) * 0.9, 0) * ANG(rad(20), clock, 0)
	end },
}

--------------------------------------------------------------------------------
-- 17. SOL (Modo Rikudou e a Kurama): garras de luz dourada, caudas que descem do alto e a Bijudama
--------------------------------------------------------------------------------
local AMBER, SEAL = Color3.fromRGB(255, 112, 14), Color3.fromRGB(64, 22, 14)
LutasTemas.Mouths = {} :: { [Model]: () -> Vector3 } -- quem está com a Kurama em campo: a frente da boca dela (GuardiaoCliente)
-- três riscos de garra lado a lado; `at` = o meio deles
local function claws(at: Along, size: number, life: number, c: Color3, hot: Color3)
	K.swarm({ n = 6, mesh = "Lamina", size = function(i) return V(size * 0.3, size * 0.5, size * (if i > 3 then 0.36 else 0.5)) end, life = life, trail = size * 0.24, glow = c, scale = up,
		color = function(i) return if i > 3 then hot elseif i == 2 then c else c:Lerp(AMBER, 0.6) end, at = function(i, t)
			local k = (i - 1) % 3 - 1
			return at(t) * CF(k * size * 0.42, size * (0.34 - 0.1 * math.abs(k)), math.abs(k) * size * 0.24) * ANG(rad(-14), k * 0.12, rad(90 + k * 8))
		end })
end
-- uma cauda de luz que desce do alto fazendo um arco, bate em `goal` e volta. Gomos emendados, mais finos na ponta
local function lash(goal: Vector3, from: Vector3, thick: number, life: number, c: Color3)
	local n = 13
	local top = from:Lerp(goal, 0.35) + V(0, (goal - from).Magnitude * 0.55 + 10, 0)
	local function curve(k: number, tip: Vector3): Vector3
		return from:Lerp(top, k):Lerp(top:Lerp(tip, k), k)
	end
	K.swarm({ n = n, mesh = "Gota", life = life, size = 1, color = function(i) return if i > n - 2 then SEAL:Lerp(AMBER, 0.35) else c:Lerp(AMBER, i / n * 0.8) end, scale = function() return 1 end, at = function(i, t)
		return CF(from:Lerp(goal, i / n))
	end, frame = function(i, t)
		local down = math.min(1, t / 0.38)
		local back = math.clamp((t - 0.62) / 0.38, 0, 1)
		local tip = (from + V(0, 34, 0)):Lerp(goal, down * down)
		local reach = math.min(1, 0.25 + down) * (1 - back * back)
		local a, b = curve((i - 1) / n * reach, tip), curve(i / n * reach, tip)
		local long = math.max(0.05, (b - a).Magnitude)
		local wide = thick * (1.2 - 0.95 * (i / n) ^ 1.6) * (1 - 0.6 * back)
		return CFrame.lookAt((a + b) / 2, b + V(0, 0.01, 0)), V(wide / 0.7, wide / 0.7, long * 3 / 1.6) -- cada gomo entra bem no vizinho: por fora fica uma cauda lisa
	end })
end
local solar = {
	hold = function(p: Vector3, dir: Vector3, size: number, time: number, c: Color3, hot: Color3)
		local front = K.aim(p + dir * 1.8 + V(0, 0.4, 0), dir)
		K.swarm({ n = K.many(8), mesh = "Gota", size = size * 0.09, life = time + 0.1, color = function(i) return if i % 2 == 0 then hot else c end, at = function(i, t)
			return front * ANG(0, 0, i * 0.8 + t * 5) * CF(size * 0.5 * (1 - t) + 0.5, 0, 0) * ANG(0, rad(90), 0)
		end })
	end,
	burst = function(p: Vector3, ground: Vector3, dir: Vector3, r: number, i: number, big: boolean, c: Color3, hot: Color3)
		local way = K.aim(p, dir) * ANG(0, 0, if i % 2 == 0 then rad(32) else rad(-32)) -- a garra passa na diagonal
		claws(function(t) return way * CF(0, r * (0.42 - 0.9 * K.out(t)), -r * 0.12) end, math.clamp(r * (if big then 0.7 else 0.6), 3, 18), 0.32, c, hot)
		K.loose(ground + V(0, 1, 0), { mesh = "Gota", n = if big then 9 else 5, size = math.clamp(r * 0.035, 0.25, 0.8), spread = r * 0.5, up = 20, life = 0.8, color = function(k) return if k % 2 == 0 then hot else c end })
		kit.cracks(ground, r * 0.7, c, if big then 9 else 5, 1.4)
		kit.debris(ground, r * 0.35, if big then 9 else 4, 34, 1)
		kit.dust(ground, r * 0.7, kit.soil(ground).color)
	end,
	wave = function(along: Along, width: number, time: number, _big: boolean, c: Color3, hot: Color3)
		claws(function(t) return along(t) * CF(0, width * 0.1, 0) end, width * 0.7, time + 0.12, c, hot)
	end,
	mark = function(ground: Vector3, dir: Vector3, size: number, _k: number, c: Color3, _hot: Color3)
		local side = K.side(dir)
		for k = -1, 1 do -- três sulcos acesos no chão
			local at = ground + side * k * size * 0.28 + V(0, 0.15, 0)
			K.wire({ at - dir * 3.6, at + dir * 3.6 }, c:Lerp(AMBER, 0.5), 0.5, 0.7)
		end
		kit.dust(ground, size * 0.3, kit.soil(ground).color)
	end,
	ring = { mesh = "Gota", n = 9, size = 0.8, matte = false, color = function(): Color3 return AMBER end, at = function(i: number, n: number, _t: number, clock: number)
		return ANG(0, clock * 2 + i / n * TAU, 0) * CF(3.6, sin(clock * 2.4 + i) * 0.7, 0)
	end },
}

LutasTemas.List = { [13] = pack, [14] = jade, [15] = crows, [16] = root, [17] = solar } :: { [number]: any }

-- golpes que pedem um desenho próprio, por Id
local function shots(mesh: string, size: number | Vector3, theme: any, matte: boolean?): K.Draw
	return function(s, el)
		K.bolts({ mesh = mesh, size = size, matte = matte, color = function(i) return if mesh == "Corvo" then (if i % 3 == 0 then WINE else INKY) elseif i % 2 == 0 then s.hot else s.c end,
			curve = function(i) return V((if i % 2 == 0 then 1 else -1) * (2 + i * 0.9), 1 + (i % 3) * 1.1, 0) end,
			hit = function(goal, ground, i) theme.burst(goal, ground, s.dir, s.ability.Size, i, false, s.c, s.hot) end })(s, el)
	end
end
LutasTemas.Special = {
	TrovoadaBaseX = shots("Lobo", 2.6, pack), TrovoadaAltaX = shots("Lobo", 3.6, pack),
	MiragemBaseC = shots("Folha", V(1, 1, 1.5), jade), MiragemAltaC = shots("Lanca", V(0.5, 0.5, 2.6), jade),
	CorvosBaseZ = shots("Corvo", 1.5, crows, true),
	-- PUNHO DE TRONCO: o braço de madeira cresce sem parar de quem bate até o fim do caminho
	VendavalSabioZ = K.lane({
		cast = function(s, _ground, width, time) root.hold(s.pos + V(0, 1, 0), s.dir, width * 0.6, time, s.c, s.hot) end,
		launch = function(s, along, width, time)
			local reach, size = s.ability.Range, width * 0.62
			local n = math.ceil(reach / (size * 1.5))
			K.swarm({ n = n, mesh = "PunhoTronco", size = size, life = time + 0.75, matte = true, color = function(i) return if i == 1 then BARK:Lerp(Color3.new(1, 0.9, 0.7), 0.12) else BARK end, at = function(i, t)
				local head = math.min(1, t * (time + 0.75) / time)
				local back = math.max(0, (t - 0.8) / 0.2) -- no fim o tronco volta para a terra
				local far = head * reach - (i - 1) * size * 1.5
				return along(math.max(0, far) / reach) * CF(0, size * 0.1 - back * size * 2.2 - (if far < size * 1.3 then 60 else 0), 0) * ANG(0, 0, if i == 1 then 0 else i * 1.9)
			end })
		end,
		step = function(s, ground, _k, width)
			kit.dust(ground, width * 0.35, kit.soil(ground).color)
			kit.debris(ground, 2, 2, 18, 0.7)
		end,
		finish = function(s, goal, ground, width)
			kit.groundRing(ground + V(0, 0.3, 0), s.hot, width * 1.4, 0.4, 1)
			kit.cracks(ground, width, BARK, 7, 1.6)
			kit.debris(ground, width * 0.4, 8, 36, 1.1)
			leaves(goal, 9, width)
		end,
	}),
	-- JARDIM DE ESPINHOS: um golpe por vez, cada um com o seu canteiro
	VendavalSabioX = K.strikes({
		cast = function(_s, ground, radius, total)
			thorns(ground, radius * 0.9, 22, 3.2, total + 0.5)
			leaves(ground + V(0, 1, 0), 10, radius * 0.7)
		end,
		fall = function(_s, ground)
			thorns(ground, 5, 6, 4.6, 0.9)
			kit.dust(ground, 5, kit.soil(ground).color)
			kit.debris(ground, 2, 3, 24, 0.8)
		end,
	}),
	-- NOVE CAUDAS: uma cauda de luz por golpe, cada uma de um lado, na ordem
	VendavalRikudouX = K.strikes({
		cast = function(s, ground, radius, total)
			solar.hold(s.pos, s.dir, 8, 0.4, s.c, s.hot)
			kit.groundRing(ground + V(0, 0.3, 0), s.c, radius, total * 0.8, 1)
		end,
		fall = function(s, ground)
			local behind = ground - s.dir * rand(26, 34) + K.side(s.dir) * rand(-20, 20)
			lash(ground, behind + V(0, 3, 0), 3, 0.62, s.c)
			task.wait(0.2)
			kit.groundRing(ground + V(0, 0.3, 0), s.hot, 10, 0.3, 0.9)
			kit.cracks(ground, 6, s.c, 5, 1.3)
			kit.debris(ground, 2, 4, 28, 0.9)
			kit.dust(ground, 6, kit.soil(ground).color)
		end,
	}),
	-- BIJUDAMA: a mesma esfera rachada da Enko. Com a Kurama em campo ela se junta na boca dela e desce de lá até o alvo
	VendavalRikudouC = K.orb({
		hold = function(s, spot, time)
			local mouth = s.model and LutasTemas.Mouths[s.model]
			local size = if mouth then 15 else 5
			local orb = OrbeRachada.new(kit.folder())
			local born = os.clock()
			local function here(): Vector3
				return if mouth then mouth() else spot.Position + V(0, 5.5, 0) + s.dir * 2
			end
			K.swarm({ n = K.many(16), mesh = "Gota", size = size * 0.09, life = time, color = function(i) return if i % 2 == 0 then VIOLET else BLOOD end, at = function(i, t)
				local near = (i / 16 + t * 2.6) % 1 -- a energia vem de todos os lados e some dentro dela
				return CF(here()) * ANG(i * 1.9, i * 2.4 + t * 4, 0) * CF(0, 0, size * (0.5 + 2 * (1 - near)))
			end })
			task.spawn(function()
				while os.clock() - born < time do
					local k = (os.clock() - born) / time
					orb.set(here(), size * (0.15 + 0.85 * k ^ 0.7), Vector3.zero)
					task.wait()
				end
				orb.destroy()
			end)
		end,
		fly = function(s, along, time)
			local mouth = s.model and LutasTemas.Mouths[s.model]
			local from = if mouth then mouth() else nil
			local size = if from then 15 else 7
			local orb = OrbeRachada.new(kit.folder())
			local born, last = os.clock(), from or along(0).Position
			kit.flash(last, VIOLET, if from then 7 else 3)
			task.spawn(function()
				while os.clock() - born < time do
					local k = (os.clock() - born) / time
					local p = along(k).Position + V(0, size * 0.25, 0)
					p = if from then from:Lerp(p, k) else p
					orb.set(p, size, if (p - last).Magnitude > 0.01 then (last - p).Unit else Vector3.zero)
					last = p
					task.wait()
				end
				orb.destroy()
			end)
		end,
		boom = function(s, goal, ground, radius)
			kit.flash(goal, VIOLET, radius * 0.3)
			Formas.windDome(ground + UP * 6, radius * 0.8, 6, 3, VIOLET, 0.6)
			kit.groundRing(ground + V(0, 0.4, 0), BLOOD, radius * 1.5, 0.6, 2.6)
			kit.groundRing(ground + V(0, 0.4, 0), VIOLET, radius * 1.1, 0.45, 1.8)
			kit.cracks(ground, radius * 0.95, VIOLET, 13, 3)
			kit.debris(ground, radius * 0.5, 16, 60, 1.8)
			kit.rocks(ground, radius * 0.7, 9, 3)
			kit.dust(ground, radius * 1.2, kit.soil(ground).color)
			if s.mine then
				s.mine.shake(2.2, 0.6)
			end
		end,
	}),
	-- QUEDA DA MONTANHA: a rocha desce do céu, racha o chão e se parte
	VendavalSabioC = K.burst({
		cast = function(s, ground, radius, time)
			local size = radius * 0.55
			kit.dust(ground, radius * 0.6, kit.soil(ground).color)
			K.swarm({ n = 1, mesh = "Rocha", size = size, life = time + 0.05, matte = true, color = STONE, at = function(_i, t)
				return CF(ground + V(0, size * 0.55 + 95 * (1 - t ^ 2.4), 0) - s.dir * 30 * (1 - t)) * ANG(t * 2.2, 0.6, t * 1.3)
			end })
		end,
		hit = function(s, ground, radius)
			local size = radius * 0.55
			K.swarm({ n = 1, mesh = "Rocha", size = size, life = 1.5, matte = true, color = STONE, at = function(_i, t)
				return CF(ground + V(0, size * (0.5 - 1.9 * math.max(0, t - 0.6) / 0.4), 0)) * ANG(2.2, 0.6, 1.3)
			end })
			K.loose(ground + V(0, 2, 0), { mesh = "Rocha", n = 9, size = radius * 0.09, spread = radius * 0.5, up = 26, life = 1.4, color = STONE, matte = true })
			kit.groundRing(ground + V(0, 0.3, 0), Color3.fromRGB(226, 214, 190), radius * 1.4, 0.55, 2)
			kit.cracks(ground, radius, STONE, 11, 2.4)
			kit.debris(ground, radius * 0.6, 14, 54, 1.6)
			kit.dust(ground, radius * 1.1, kit.soil(ground).color)
			leaves(ground + V(0, 3, 0), 8, radius * 0.7)
			if s.mine then
				s.mine.shake(1.5, 0.45)
			end
		end,
	}),
} :: { [string]: K.Draw }

-- onde a pancada do guardião cai (GuardiaoCliente)
function LutasTemas.smash(index: number, goal: Vector3, dir: Vector3, r: number, step: number, c: Color3, hot: Color3)
	local theme = LutasTemas.List[index]
	if theme then
		theme.burst(goal + UP * 3, goal, dir, r, step, false, c, hot)
	end
	kit.groundRing(goal + UP * 0.3, hot, r * 1.3, 0.5, 1.3)
	kit.dust(goal, r, kit.soil(goal).color)
	kit.cracks(goal, r, c, 7, 1.8)
	kit.debris(goal, r * 0.4, 7, 40, 1.2)
end

return LutasTemas
