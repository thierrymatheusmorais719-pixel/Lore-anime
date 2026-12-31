--!strict
-- VfxRastro (ModuleScript) — ReplicatedStorage > Modules > VfxRastro
-- Os golpes do Shinra (RastroSolar) nas três formas: fogo dos pés (normal), chamas azuis (Pressão da Morte) e Shinra Banshoman. Cada golpe tem uma forma só dele:
-- lança, círculos no ar, anéis que sobem, queda do céu, coluna, peso que desce, onda, pilares, estrela, rasgo e jardim. Os tempos são os do LutaKit, iguais aos do
-- servidor; aqui só há desenho e pose. O que gasta mais fica perto do chão ou fino, para a luta nunca sumir atrás do efeito. Roda só no CLIENTE.

local Audio = require(script.Parent:WaitForChild("Audio"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local Movimento = require(script.Parent:WaitForChild("VfxMovimento"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local VfxDesenho = require(script.Parent:WaitForChild("VfxDesenho"))
local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local sin, cos, rad = math.sin, math.cos, math.rad
local rgb, UP = Color3.fromRGB, V(0, 1, 0)
local WHITE, INK = Color3.new(1, 1, 1), rgb(12, 10, 16)

local VfxRastro = {}
local Draw: { [string]: K.Draw } = {}
VfxRastro.Draw = Draw

-- as tintas de cada forma: corpo da chama, miolo claro, beirada escura; `pack` recolore os efeitos do pacote do dono (nil = as cores do arquivo)
export type Ink = { c: Color3, hot: Color3, deep: Color3, pack: Color3? }
local FIRE: Ink = { c = rgb(255, 98, 20), hot = rgb(255, 210, 92), deep = rgb(206, 34, 10) }
local BLUE: Ink = { c = rgb(26, 128, 255), hot = rgb(176, 244, 255), deep = rgb(14, 30, 140), pack = rgb(40, 150, 255) }
local STAR: Ink = { c = rgb(255, 206, 84), hot = rgb(255, 250, 224), deep = rgb(214, 40, 60) }
VfxRastro.Extra = {} :: { [string]: (s: any) -> () } -- somam ao desenho de sempre
VfxRastro.Fire, VfxRastro.Blue, VfxRastro.Star = FIRE, BLUE, STAR

local function pass(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function hear(s: K.Scene): Vector3?
	return if s.mine then nil else s.pos
end

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
-- LÍNGUAS DE FOGO: o corpo na cor da chama, meio transparente, e o miolo claro aceso por dentro. `at` põe a base; o fogo sobe para o lado de cima dela
export type Flames = { n: number, size: number | (number) -> number, life: number, at: (i: number, t: number) -> CFrame, scale: ((t: number, i: number) -> number)?, tall: number? }
local function flames(ink: Ink, o: Flames)
	local tall = o.tall or 1.35
	local function size(i: number): Vector3
		local h: number = if type(o.size) == "function" then o.size(i) else o.size :: any
		return V(h, h * tall, h)
	end
	local function flick(t: number, i: number): number -- o fogo nunca fica do mesmo tamanho
		return (0.88 + 0.12 * sin(t * o.life * 23 + i * 1.9)) * (if o.scale then o.scale(t, i) else math.min(1, t * 7) * (if t > 0.6 then 1 - ((t - 0.6) / 0.4) ^ 1.6 else 1))
	end
	for layer = 1, 2 do
		K.swarm({ n = o.n, mesh = function(i) return (if layer == 1 then "Fogo" else "FogoLuz") .. (i % 3 + 1) end, life = o.life, size = size, alpha = if layer == 1 then 0.18 else 0,
			color = function(i) return if layer == 2 then ink.hot elseif i % 4 == 0 then ink.deep else ink.c end, at = o.at, scale = flick })
	end
end
VfxRastro.flames = flames
-- COMETA: cabeça e caudas de fogo girando, com a ponta para onde vai
local function comet(ink: Ink, size: number, long: number, time: number, at: (t: number) -> CFrame)
	for layer, name in ipairs({ "Cometa", "CometaLuz" }) do
		K.swarm({ n = 1, mesh = name, life = time, size = V(size, size, long), color = if layer == 1 then ink.c else ink.hot, alpha = if layer == 1 then 0.12 else 0, at = function(_i, t)
			return at(t) * ANG(0, 0, -t * time * 34)
		end, scale = function(t) return math.min(1, 0.25 + t * 6) * (if t > 0.82 then 1 - (t - 0.82) / 0.18 * 0.9 else 1) end })
	end
end

-- o jato que sai do pé: labaredas curtas presas no pé de verdade, com a ponta para trás
local function jet(s: K.Scene, ink: Ink, name: string, size: number, time: number)
	local foot = s.model and s.model:FindFirstChild(name)
	if not foot or not foot:IsA("BasePart") then
		return
	end
	local leg: BasePart = foot
	local function sole(): CFrame
		return K.limb(leg) * CF(0, -1.1, 0)
	end
	VfxGolpes.ride("Chama", sole, size * 1.5, time, ink.pack)
	flames(ink, { n = 2, size = size * 1.5, tall = 1.5, life = time, at = function(i, t)
		return sole() * ANG(math.pi, 0, 0) * ANG(rand(-0.12, 0.12), i * 1.7 + t * 9, rand(-0.12, 0.12))
	end, scale = function(t) return math.min(1, t * 8) * (1 - t ^ 4) end })
end
VfxRastro.jet = jet

-- chute: a meia-lua de fogo com a borda escura atrás e um risco de vento branco na frente. `cf` = o meio do giro, deitado
local function crescent(cf: CFrame, radius: number, ink: Ink, time: number)
	kit.slash(cf * CF(0, -0.12, 0) * ANG(0, -0.16, 0), ink.deep, radius * 1.05, radius * 0.2, time * 1.25)
	VfxDesenho.slash(cf, ink.c, radius, radius * 0.17, time, ink.hot)
	VfxDesenho.slash(cf * CF(0, 0.2, 0) * ANG(0, 0.2, 0), WHITE, radius * 1.16, radius * 0.05, time * 0.8, WHITE)
end

-- brasas compridas que saem numa direção
local function sprays(p: Vector3, dir: Vector3, ink: Ink, n: number, far: number, life: number)
	local right = K.side(if math.abs(dir.Y) > 0.9 then V(0, 0, -1) else dir)
	K.swarm({ n = K.many(n), mesh = "Gota", life = life, size = function() return rand(0.5, 1.1) end, color = function(i) return if i % 3 == 0 then ink.hot else ink.c end, trail = 0.35, glow = ink.c, at = function(i, t)
		local open = (i / n - 0.5) * 1.6
		local way = (dir + right * open + UP * (0.2 + (i * 0.37) % 0.7)).Unit
		return K.aim(p + way * far * (0.5 + (i * 0.29) % 0.5) * K.out(t) - UP * 9 * t * t, way - UP * t)
	end })
end

-- CÍRCULO DE FOGO que corre pelo chão para fora, com as línguas deitadas para onde ele vai
local function bloom(floor: Vector3, radius: number, ink: Ink, n: number, time: number)
	local many = K.many(n)
	flames(ink, { n = many, size = radius * 0.34, tall = 1.2, life = time, at = function(i, t)
		local out = K.polar(i / many * TAU + 0.2, 1)
		return CFrame.lookAt(floor + out * radius * (0.25 + 0.95 * K.out(t)), floor + out * radius * 6) * ANG(rad(-58), i, 0)
	end })
	kit.groundRing(floor + V(0, 0.3, 0), ink.hot, radius * 1.35, time * 0.7, 1.4)
end

-- marca no chão: rachadura acesa, pedras de verdade e a poeira do lugar
local function ground(p: Vector3, radius: number, ink: Ink, power: number, hold: number)
	ImpactoSolo.play({ Position = p, Radius = radius, Intensity = power, Duration = hold, Glow = ink.c })
	kit.groundRing(p + V(0, 0.25, 0), ink.hot, radius * 1.5, 0.45, 1.2)
end

-- quem apanha no golpe que segue uma pessoa
local function target(s: K.Scene): (() -> Vector3, number)
	local foe = if typeof(s.more) == "Instance" and s.more:IsA("Model") then s.more else nil
	local mark = foe and (foe:FindFirstChild("HumanoidRootPart") or foe.PrimaryPart)
	local lost = s.pos + s.dir * math.min(12, s.ability.Range * 0.5)
	return function()
		if mark and mark:IsA("BasePart") and mark.Parent then
			lost = mark.Position
		end
		return lost
	end, if foe then math.clamp(foe:GetExtentsSize().Magnitude * 0.3, 2.4, 14) else 2.8
end

--------------------------------------------------------------------------------
-- Z: CHUTE A JATO / RASTRO AZUL. Uma lança de fogo: a ponta fina na frente, a espiral em volta e o rastro queimando no chão
--------------------------------------------------------------------------------
local function lance(ink: Ink, big: number, far: boolean): K.Draw
	return K.dash({
		ghosts = ink.c,
		leave = function(s, floor)
			Audio.play("Fogo", 0.9, if far then 1.35 else 1.1, hear(s))
			kit.flash(s.pos - s.dir * 1.5 - V(0, 1.5, 0), ink.hot, 1.6)
			kit.groundRing(floor + V(0, 0.25, 0), ink.hot, 8 * big, 0.35, 1.1)
			kit.cracks(floor, 5 * big, ink.c, 5, 1.2)
			kit.dust(floor, 5 * big, kit.soil(floor).color)
			sprays(floor + V(0, 1, 0), -s.dir, ink, 9, 11 * big, 0.45) -- o jato que empurra
			VfxDesenho.boom(floor - s.dir * 2 + V(0, 1.4, 0), ink.c, 3.6 * big, 0.3, ink.hot, nil, "Jato", -s.dir)
		end,
		ride = function(s, along, time)
			jet(s, ink, "Right Leg", 2.2 * big, time + 0.12)
			comet(ink, 3.6 * big, 6.5 * big, time + 0.14, function(t) return along(math.min(1, t * 1.06)) * CF(0, -0.4, 0.5) end)
			local n = K.many(6)
			flames(ink, { n = n, size = 2.6 * big, tall = 1.7, life = time + 0.24, at = function(i, t) -- a espiral que fica para trás, com a ponta no sentido contrário
				local back = math.max(0, math.min(1, t * 1.15) - i * 0.05)
				local a = t * 20 + i / n * TAU
				return along(back) * CF(cos(a) * 1.7 * big, sin(a) * 1.7 * big, 1.5) * ANG(rad(90), 0, 0)
			end })
			for i = 0, 2 do -- o ar que se abre na frente do pé
				task.delay(time * (0.15 + i * 0.27), function()
					local at = along(0.15 + i * 0.27)
					kit.ring(at * ANG(rad(90), 0, 0), if i % 2 == 0 then WHITE else ink.hot, 1.4 * big, (4 + i) * big, 0.28, 0.35)
				end)
			end
		end,
		step = function(s, floor, i)
			local side = K.side(s.dir) * (if i % 2 == 0 then 0.7 else -0.7)
			kit.tongue(floor + side, 2.4 * big, -s.dir * 1.4, ink.c, ink.hot, 1.5 * big, if far then 1.5 else 1)
		end,
		arrive = function(s, goal, floor)
			local face = K.aim(goal + V(0, 0.4, 0), s.dir)
			crescent(face * ANG(0, 0, rad(68)) * ANG(0, rad(90), 0), 6.2 * big, ink, 0.3)
			task.delay(0.07, function() crescent(face * ANG(0, 0, rad(-30)) * ANG(0, rad(90), 0), 5 * big, ink, 0.28) end)
			VfxGolpes.hit("AcertoFogo", face, 8.5 * big, ink.pack)
			Formas.thrust(goal, s.dir, 13 * big, 1.5 * big, ink.c, 0.3)
			sprays(goal, s.dir, ink, 12, 13 * big, 0.55)
			ground(floor, 5 * big, ink, 0.8, 1.8)
			Audio.play("Impact", 0.8, if far then 1.25 else 1, goal)
		end,
	})
end
Draw.RastroSolarBaseZ, Draw.RastroSolarAltaZ = lance(FIRE, 1, false), lance(BLUE, 1.15, true)

--------------------------------------------------------------------------------
-- X (e C do Banshoman): PERSEGUIÇÃO. Joga para o alto e chuta de todos os lados; os riscos ficam no ar formando uma flor em volta de quem apanha
--------------------------------------------------------------------------------
local function chase(ink: Ink, big: number, star: boolean): K.Draw
	return function(s, _el)
		if s.more == "crava" then
			local floor = K.floor(s.pos)
			local top = floor + V(0, if star then 46 else 18, 0) - s.dir * (if star then 16 else 6)
			comet(ink, 4.4 * big, 9 * big, 0.2, function(t) return K.aim(top:Lerp(floor + V(0, 2, 0), t ^ 1.6), floor - top) end)
			task.wait(0.18)
			local radius = s.ability.Size
			Audio.play("Slam", 1, 0.85, floor)
			ground(floor, radius * 0.7, ink, 1.4, if star then 4 else 2.4)
			VfxGolpes.hit("FogoGrande", CF(floor + V(0, 2, 0)), radius * 1.1, ink.pack)
			bloom(floor, radius * 0.62, ink, 9, 0.8)
			kit.debris(floor, radius * 0.4, 8, 38, 1)
			if star then -- a estrela de cinco pontas fica queimada no chão
				local tips = {}
				for i = 0, 5 do
					tips[i + 1] = floor + K.polar(i * TAU * 2 / 5 - TAU / 4, radius * 1.15, 0.3)
				end
				K.wire(tips, ink.hot, 0.55, 2.6, 0.22)
				Formas.meteors(floor + V(0, 2, 0), ink.c, 9, 52, 1, floor.Y)
				kit.pillar(floor, ink.c, ink.hot, 3, 60)
				if s.mine then
					s.mine.impact(0.7, floor, INK)
				end
			end
			K.hit(s, if star then 1.9 else 1.2, floor, true)
			return
		end
		local a = s.ability
		local cast = if type(s.time) == "number" then s.time else a.CastTime
		local there, reach = target(s)
		local floor = K.floor(s.pos)
		Audio.play("Dash", 0.9, 1.1, hear(s))
		kit.groundRing(floor + V(0, 0.25, 0), ink.hot, 7 * big, 0.35, 1)
		jet(s, ink, "Right Leg", 2 * big, cast + a.Hits * a.Interval)
		jet(s, ink, "Left Leg", 1.5 * big, cast + a.Hits * a.Interval)
		Formas.thrust(s.pos, (there() - s.pos + s.dir * 0.1).Unit, (there() - s.pos).Magnitude + 2, 2.2 * big, ink.c, cast + 0.15)
		task.wait(cast)
		local first = K.floor(there())
		kit.pillar(first, ink.c, ink.hot, 1.2 * big, 18) -- a subida
		kit.dust(first, 6 * big, kit.soil(first).color)
		for i = 1, a.Hits do
			local p = there()
			local turn = i * 2.399
			local from = p + K.polar(turn, reach + 5, if i % 2 == 0 then 4 else -2.5)
			local look = K.aim(p, (p - from).Unit)
			crescent(look * ANG(0, 0, rad(if i % 2 == 0 then 55 else -55)) * ANG(0, rad(90), 0), math.clamp(reach + 3.2, 5, 13) * big, ink, 0.26)
			Formas.thrust(from, (p - from).Unit, reach * 2 + 9, 0.8 * big, if star and i % 2 == 0 then ink.deep else ink.c, 0.22)
			VfxGolpes.hit("GiroFogo", look, (reach + 3.5) * big, ink.pack)
			kit.sparks(p, ink.hot, 7, 30)
			if s.model and i % 2 == 0 then
				Movimento.afterimage(s.model, ink.c, 0.3)
			end
			if i % 3 == 0 then
				kit.ring(K.aim(p, (p - from).Unit) * ANG(rad(90), 0, 0), WHITE, 2, reach + 7, 0.3, 0.5)
			end
			if s.mine then
				s.mine.shake(0.35, 0.1)
			end
			Audio.play("Impact", 0.5, 1 + i * 0.05, p)
			task.wait(a.Interval)
		end
	end
end
Draw.RastroSolarBaseX, Draw.RastroSolarAltaX, Draw.RastroSolarBanshoC = chase(FIRE, 1, false), chase(BLUE, 1.15, false), chase(STAR, 1.35, true)

--------------------------------------------------------------------------------
-- C: SUBIDA ARDENTE. O corpo gira dentro de um cone de fogo, um anel por acerto, cada um mais alto, e o último chute abre no topo
--------------------------------------------------------------------------------
Draw.RastroSolarBaseC = K.burst({
	clean = true,
	cast = function(s, floor, radius, time)
		local a = s.ability
		local whole = time + a.Hits * a.Interval
		Audio.play("Fogo", 0.8, 0.9, hear(s))
		jet(s, FIRE, "Right Leg", 2, whole)
		local n = K.many(10)
		flames(FIRE, { n = n, size = 3.6, tall = 1.5, life = whole, at = function(i, t)
			local q = pass(t, 0, 0.45)
			local r = radius * (0.62 - 0.3 * q) * (1 + 0.5 * pass(t, 0.5, 1))
			local angle = i / n * TAU + t * t * 15
			return CF(floor + K.polar(angle, r, pass(t, 0.45, 1) * 7 * ((i % 4) / 3))) * ANG(0, -angle, 0) * ANG(rad(-46), 0, rad(-12))
		end })
		kit.dust(floor, radius * 0.4, kit.soil(floor).color)
	end,
	hit = function(s, floor, radius, i)
		local at = CF(floor + V(0, i * 2.8 - 1, 0)) * ANG(rad(8), i * 2.1, rad(8))
		crescent(at, radius * (0.95 - i * 0.1), FIRE, 0.28)
		if i == 1 then
			ground(floor, radius * 0.45, FIRE, 0.7, 1.6)
		end
		Audio.play("Impact", 0.45, 0.9 + i * 0.1, floor)
		if s.mine then
			s.mine.shake(0.4, 0.12)
		end
	end,
	finish = function(s, floor, radius)
		local top = floor + V(0, 11, 0)
		crescent(CF(top) * K.aim(Vector3.zero, s.dir).Rotation * ANG(0, 0, rad(82)) * ANG(0, rad(90), 0), radius * 0.72, FIRE, 0.4)
		VfxGolpes.hit("AcertoFogo", CF(top), radius * 0.8)
		flames(FIRE, { n = K.many(8), size = 3.8, tall = 1.5, life = 0.6, at = function(i, t) -- lascas de chama que abrem lá em cima
			local out = K.polar(i / 8 * TAU, 1)
			return CFrame.lookAt(top + out * (2 + radius * 0.6 * K.out(t)) + V(0, 4 * K.out(t) - 9 * t * t, 0), top + out * 60 + V(0, 20, 0)) * ANG(rad(-90), 0, 0)
		end })
		kit.fireRing(floor, radius * 0.7, 7, 2.6, FIRE.c, FIRE.hot, 1.4)
		K.hit(s, 1.1, top, true)
	end,
})

--------------------------------------------------------------------------------
-- V: MERGULHO INFERNAL. Sobe em jato, brilha no alto e cai: o chão abre como uma flor, com costelas de fogo curvas e as frestas acesas
--------------------------------------------------------------------------------
local function ribs(floor: Vector3, radius: number, ink: Ink, n: number, life: number)
	flames(ink, { n = K.many(n), size = function(i) return radius * (0.42 + 0.16 * (i % 3) / 2) end, tall = 1.35, life = life, at = function(i, t)
		local out = K.polar(i / n * TAU, 1)
		local go = K.out(math.min(1, t * 3))
		return CFrame.lookAt(floor + out * radius * (0.2 + 0.5 * go), floor + out * radius * 4) * ANG(rad(-46 - 10 * sin(t * 9 + i)), i, 0)
	end, scale = function(t) return K.rise(math.min(1, t * 6)) * (1 - pass(t, 0.6, 1) ^ 2) end })
end
Draw.RastroSolarBaseV = K.burst({
	clean = true,
	cast = function(s, floor, radius, time)
		local start = K.floor(s.pos - s.dir * s.ability.Range)
		Audio.play("Fogo", 1, 0.7, hear(s))
		ground(start, 6, FIRE, 0.8, 2)
		jet(s, FIRE, "Right Leg", 2.6, time * 0.95)
		jet(s, FIRE, "Left Leg", 2.6, time * 0.95)
		kit.pillar(start, FIRE.c, FIRE.hot, 1.6, 34)
		kit.ring(CF(floor + V(0, 0.4, 0)), FIRE.c, radius, radius * 0.1, time * 0.96, 0.6) -- o alvo que se fecha
		K.swarm({ n = K.many(12), mesh = "Gota", life = time, size = 0.9, color = FIRE.hot, trail = 0.3, glow = FIRE.c, at = function(i, t) -- brasas sugadas para o ponto da queda
			local r = radius * (1 - t ^ 1.5) * (0.6 + 0.4 * (i % 3) / 2)
			local a = i * 2.399 + t * 3
			return K.aim(floor + K.polar(a, r, 0.6 + 6 * t * (i % 4) / 3), -K.polar(a, 1) + V(0, 0.2, 0))
		end })
		task.delay(time * 0.62, function()
			local high = start + V(0, 30, 0)
			Formas.starburst(high, 1.6, FIRE.hot, 0.25)
			Audio.play("Energia", 0.7, 1.6, high)
			task.wait(time * 0.2)
			local fall = time * 0.18
			comet(FIRE, 6, 13, fall + 0.03, function(t) return K.aim(high:Lerp(floor + V(0, 2, 0), t ^ 1.7), floor - high) end)
		end)
	end,
	hit = function(s, floor, radius)
		Audio.play("Blast", 1, 0.75, floor)
		ground(floor, radius * 0.62, FIRE, 1.7, 5)
		kit.cracks(floor, radius * 1.1, FIRE.c, 11, 3.4)
		ribs(floor, radius, FIRE, 13, 2)
		VfxGolpes.hit("FogoGrande", CF(floor + V(0, 3, 0)), radius * 0.95)
		bloom(floor, radius, FIRE, 14, 0.7)
		VfxDesenho.boom(floor + V(0, 1, 0), FIRE.deep, radius * 0.5, 0.5, FIRE.hot, nil, "Anel")
		kit.debris(floor, radius * 0.4, 14, 56, 1.4)
		kit.scorch(floor, radius * 0.7, 9)
		K.hit(s, 2, floor, true)
	end,
	finish = function(_s, floor, radius)
		task.wait(0.5)
		kit.fireRing(floor, radius * 0.6, 8, 3, FIRE.c, FIRE.hot, 2.4)
		kit.embers(floor + V(0, 1, 0), FIRE.hot, 24, 8, 12)
	end,
})

--------------------------------------------------------------------------------
-- C AZUL: PRECE DE FOGO. O fogo do lugar inteiro volta para o corpo, um pulso por acerto, e sai de uma vez numa coluna trançada até o céu
--------------------------------------------------------------------------------
Draw.RastroSolarAltaC = K.burst({
	clean = true,
	cast = function(s, floor, radius, time)
		local a = s.ability
		local whole = time + a.Hits * a.Interval
		Audio.play("Energia", 0.9, 0.6, hear(s))
		local n = K.many(14)
		flames(BLUE, { n = n, size = 3.2, tall = 1.5, life = whole, at = function(i, t)
			local q = (t * 2.2 + i / n) % 1 -- corre para dentro e recomeça
			local angle = i * 2.399 + q * 2.6
			return K.aim(floor + K.polar(angle, radius * (1.05 - q), 0.3 + 2.6 * q), K.polar(angle + 0.9, 1)) * ANG(rad(-38), 0, 0)
		end, scale = function(t, i)
			local q = (t * 2.2 + i / n) % 1
			return sin(q * math.pi) * (1 - pass(t, 0.94, 1))
		end })
		VfxGolpes.ride("Redemoinho", function() return CF(floor + V(0, 1, 0)) end, radius * 0.8, whole, BLUE.pack)
	end,
	hit = function(s, floor, radius, i)
		kit.ring(CF(floor + V(0, 0.5 + i * 0.3, 0)), if i % 2 == 0 then BLUE.hot else BLUE.c, radius * 1.05, 2, 0.3, 0.7)
		Audio.play("Energia", 0.5, 0.7 + i * 0.12, floor)
		if s.mine then
			s.mine.shake(0.35, 0.1)
		end
	end,
	finish = function(s, floor, radius)
		Audio.play("Blast", 1, 1.1, floor)
		kit.pillar(floor, BLUE.c, BLUE.hot, radius * 0.16, 110)
		flames(BLUE, { n = K.many(20), size = 4.6, tall = 1.6, life = 0.95, at = function(i, t) -- duas tranças de fogo até o céu
			local up = (i // 2) * 2.8 + 26 * K.out(t)
			local a = (i % 2) * math.pi + up * 0.22 + t * 9
			return CF(floor + K.polar(a, 2.6 + up * 0.06, up)) * ANG(0, -a, 0) * ANG(rad(-20), 0, rad(-24))
		end })
		bloom(floor, radius * 0.7, BLUE, 10, 0.6)
		ground(floor, radius * 0.55, BLUE, 1.3, 3.4)
		VfxGolpes.hit("GiroFogo", CF(floor + V(0, 3, 0)), radius * 0.9, BLUE.pack)
		for i = 0, 2 do
			task.delay(i * 0.08, kit.ring, CF(floor + V(0, 5 + i * 9, 0)), if i % 2 == 0 then BLUE.hot else BLUE.c, 2, radius * (0.95 - i * 0.2), 0.5, 0.9)
		end
		K.hit(s, 1.5, floor, true)
	end,
})

--------------------------------------------------------------------------------
-- V AZUL: PRESSÃO DA MORTE. O chão escurece, o ar pesa e anéis descem do céu um dentro do outro até esmagar tudo; do meio saem cacos azuis
--------------------------------------------------------------------------------
Draw.RastroSolarAltaV = K.burst({
	clean = true,
	cast = function(s, floor, radius, time)
		Audio.play("RegentePortal", 0.9, 0.6, hear(s))
		local shade = K.piece("Disco", CF(floor + V(0, 0.25, 0)), V(1, 0.1, 1), INK, time + 1.2, true, 0.25)
		task.spawn(function()
			Formas.animate(time + 1, function(t)
				local q = K.out(math.min(1, t * 1.8))
				shade.move(CF(floor + V(0, 0.25, 0)) * ANG(0, -t * 3, 0), V(radius * q, 0.12, radius * q))
				shade.part.Transparency = 0.25 + 0.75 * pass(t, 0.7, 1)
			end)
			shade.part:Destroy()
		end)
		for k = 0, 3 do -- cada anel começa mais alto e chega na mesma hora
			local wait = k * time * 0.16
			task.delay(wait, function()
				local r, life = radius * (1.05 - k * 0.2), time - wait
				local function high(t: number): Vector3
					return floor + V(0, 0.6 + (30 + k * 5) * (1 - t ^ 2.6), 0)
				end
				local host = kit.anchor(CF(high(0)), life + 0.1)
				Formas.hoop(host, CF(), r, 0.32, if k % 2 == 0 then BLUE.c else BLUE.deep, 0.3)
				if k < 2 then -- o fogo que vem de cabeça para baixo, preso no anel
					local n = K.many(9)
					flames(BLUE, { n = n, size = radius * 0.24, tall = 1.4, life = life, at = function(i, t)
						local a = i / n * TAU + t * (2 + k)
						return CF(high(t) + K.polar(a, r)) * ANG(math.pi, a, 0)
					end, scale = function(t) return math.min(1, t * 5) end })
				end
				Formas.animate(life, function(t)
					host.CFrame = CF(high(t)) * ANG(0, t * (2 + k), 0)
				end)
			end)
		end
		K.swarm({ n = K.many(18), mesh = "Gota", life = time, size = V(0.35, 0.35, 3), color = function(i) return if i % 2 == 0 then BLUE.hot else BLUE.c end, at = function(i, t) -- riscos de peso: caem retos, sem parar
			local q = (t * 2.4 + i * 0.37) % 1
			return K.aim(floor + K.polar(i * 2.399, radius * math.sqrt(i / 18), 22 * (1 - q)), -UP)
		end })
	end,
	hit = function(s, floor, radius)
		Audio.play("Blast", 1, 0.6, floor)
		Audio.play("Slam", 1, 0.7, floor)
		ground(floor, radius * 0.72, BLUE, 1.9, 6)
		kit.cracks(floor, radius * 1.15, BLUE.c, 12, 4)
		local n = K.many(18)
		K.swarm({ n = n, mesh = "Lanca", life = 0.8, size = function(i) return V(1.1, 1.1, 7 + i % 4 * 2.4) end, color = function(i) return if i % 3 == 0 then WHITE elseif i % 3 == 1 then BLUE.hot else BLUE.c end, fade = 0.6, at = function(i, t)
			local a = i / n * TAU
			local way = (K.polar(a, 1) + UP * (0.12 + 0.5 * ((i * 0.41) % 1))).Unit
			return K.aim(floor + V(0, 1.5, 0) + way * radius * (0.15 + 1.05 * K.out(t)), way) * ANG(0, 0, i)
		end })
		ribs(floor, radius * 0.9, BLUE, 12, 2.4)
		bloom(floor, radius * 1.1, BLUE, 14, 0.7)
		VfxGolpes.hit("FogoGrande", CF(floor + V(0, 3, 0)), radius * 0.8, BLUE.pack)
		kit.debris(floor, radius * 0.5, 14, 50, 1.5)
		K.hit(s, 2, floor, true)
	end,
	finish = function(_s, floor, radius)
		task.wait(0.4)
		kit.fireRing(floor, radius * 0.7, 9, 3.4, BLUE.c, BLUE.hot, 3)
	end,
})

--------------------------------------------------------------------------------
-- BANSHOMAN Z: MARÉ VIVA. Uma parede de água com a crista de espuma dobrando para a frente, e um cardume dourado que salta de dentro dela
--------------------------------------------------------------------------------
local SEA, CREST, GOLD = rgb(28, 150, 214), rgb(222, 250, 255), rgb(255, 214, 110)
local FOAM = { body = { rgb(120, 214, 246), rgb(52, 160, 220), rgb(20, 90, 160) }, spot = { WHITE, rgb(214, 246, 255), rgb(130, 206, 240) } }
Draw.RastroSolarBanshoZ = K.lane({
	cast = function(s, floor, width, time)
		Audio.play("Vento", 0.9, 0.7, hear(s))
		VfxMalha.burst("Vortice", CF(floor + V(0, 0.4, 0)), { Color = SEA, Life = time + 0.2, From = V(1.1, 0.1, 1.1) * width * 0.6, To = V(0.2, 0.3, 0.2) * width * 0.6, Turn = -5 })
	end,
	launch = function(s, along, width, time)
		local floor = K.floor(s.pos)
		local lift = floor.Y - s.pos.Y
		local over = 0.55 -- a onda ainda anda um pouco e desaba
		for layer, name in ipairs({ "Mare", "MareEspuma" }) do -- a parede de água e a espuma da crista
			K.swarm({ n = 1, mesh = name, life = time + over, size = V(width * 0.85, width * 1, width * 0.6), color = if layer % 2 == 0 then CREST else SEA, matte = true, alpha = if layer % 2 == 0 then 0 else 0.08, fade = 0.86,
				at = function() return along(0) end, frame = function(_i, t) -- nasce subindo do chão e, no fim, a crista cai
					local real = t * (time + over) / time
					local up = K.rise(math.min(1, t * 5)) * (1 - 0.75 * pass(t, 0.8, 1) ^ 2) * (0.95 + 0.05 * sin(t * 26))
					return along(math.min(1, real)) * CF(0, lift - 0.4, -math.max(0, real - 1) * 8), V(width * 1, math.max(0.05, width * 1 * up), width * 0.6)
				end })
		end
		local n = K.many(9)
		K.swarm({ n = n, mesh = "Carpa", life = time + 0.5, size = function(i) return if i % 3 == 0 then 3.6 else 2.4 end, color = function(i) return if i % 3 == 0 then GOLD else rgb(255, 246, 214) end, trail = 0.7, glow = GOLD, at = function(i, t)
			local q = pass(t, (i % 4) * 0.08, 0.7 + (i % 4) * 0.1)
			local x = ((i * 0.618) % 1 - 0.5) * width * 1.2
			local place = along(math.min(1, t)) * CF(x, lift + 1 + width * 0.75 * sin(q * math.pi), -3 - 9 * q)
			return place * ANG(rad(62 * cos(q * math.pi)), 0, sin(t * 26 + i) * 0.25)
		end })
	end,
	step = function(s, floor, k, width)
		local right = K.side(s.dir)
		for j = -1, 1 do
			VfxDesenho.boom(floor + right * j * width * 0.5 + V(0, 1.2, 0), SEA, width * 0.2, 0.42, CREST, FOAM :: any, "Jato", s.dir)
		end
		if k * 10 % 2 < 1 then
			kit.debris(floor, width * 0.3, 3, 24, 0.8)
		end
	end,
	finish = function(s, goal, floor, width)
		Audio.play("Blast", 0.8, 1.3, goal)
		VfxDesenho.boom(floor + V(0, 2, 0), SEA, width * 0.7, 0.6, CREST, FOAM :: any, "Coluna")
		K.loose(floor + V(0, 5, 0), { mesh = "Respingo1", n = 14, size = 1.3, spread = width, up = width * 0.8, life = 0.9, color = function(i) return if i % 2 == 0 then CREST else SEA end, drop = 22, matte = false })
		kit.groundRing(floor + V(0, 0.3, 0), CREST, width * 1.3, 0.6, 1.6)
		K.hit(s, 1, goal, true)
	end,
	clean = true,
})

--------------------------------------------------------------------------------
-- BANSHOMAN X: PILARES DO MUNDO. Cada acerto levanta um pilar de pedra azul-escura de debaixo do inimigo, com a fresta acesa e pedras que ficam boiando
--------------------------------------------------------------------------------
local SLATE, VEIN = rgb(34, 42, 78), rgb(120, 190, 255)
local pillars = 0
Draw.RastroSolarBanshoX = K.strikes({
	cast = function(s, floor, radius, total)
		Audio.play("FeraPedra", 0.8, 0.9, hear(s))
		kit.cracks(floor, radius * 1.05, VEIN, 10, total)
		K.swarm({ n = K.many(11), mesh = "Rocha", life = total + 0.7, size = function(i) return 0.9 + (i * 0.37) % 1.3 end, color = function(i) return if i % 2 == 0 then SLATE else rgb(58, 66, 104) end, matte = true, fade = 0.85, at = function(i, t)
			local up = K.out(math.min(1, t * 1.6)) * (6 + i % 5 * 3)
			return CF(floor + K.polar(i * 2.399, radius * math.sqrt(i / 11), up + sin(t * 9 + i) * 0.6)) * ANG(t * 3 + i, t * 2, i)
		end })
	end,
	fall = function(s, floor)
		pillars += 1
		local k = pillars
		local tall, wide = 11 + k % 3 * 4, 4.2 + k % 2
		local lean = ANG(rad(k % 5 * 3 - 6), k * 1.1, rad(k % 4 * 4 - 6))
		for layer = 1, 2 do -- o cristal de pedra e, por dentro, um mais claro que aparece nas frestas
			local mesh = "Cristal" .. (k % 3 + 1)
			local p = K.piece(mesh, CF(floor), V(1, 1, 1), if layer == 1 then SLATE else VEIN, 1.7, layer == 1, 0)
			task.spawn(function()
				Formas.animate(1.5, function(t)
					local q = K.rise(math.min(1, t * 8)) * (1 - pass(t, 0.78, 1) ^ 2)
					local thin = if layer == 1 then 1 else 0.8
					p.move(CF(floor - V(0, 0.6, 0)) * lean * ANG(0, layer * 0.5, 0), V(wide * thin, math.max(0.05, tall * q * (if layer == 1 then 1 else 1.06)), wide * thin))
				end)
				p.part:Destroy()
			end)
		end
		kit.groundRing(floor + V(0, 0.25, 0), VEIN, 8, 0.32, 1)
		kit.debris(floor, 2.4, 5, 34, 0.9)
		kit.dust(floor, 5, kit.soil(floor).color)
		Formas.spikes(floor + V(0, 2, 0), VEIN, 5, 1, 8, 0.5, 0.22)
		Audio.play("Slam", 0.6, 1 + k % 4 * 0.08, floor)
	end,
})

--------------------------------------------------------------------------------
-- BANSHOMAN V: HORIZONTE RASGADO. As pétalas param no ar, um risco atravessa tudo e o mundo abre: um corte preto de borda branca que fica no ar e depois se fecha
--------------------------------------------------------------------------------
Draw.RastroSolarBanshoV = K.burst({
	clean = true,
	cast = function(s, floor, radius, time)
		Audio.play("RegentePortal", 0.8, 1.3, hear(s))
		local mid = s.pos - s.dir * s.ability.Range
		K.swarm({ n = K.many(26), mesh = "Petala", life = time + 0.1, size = function(i) return 0.7 + (i % 3) * 0.3 end, color = function(i) return if i % 3 == 0 then WHITE elseif i % 3 == 1 then rgb(255, 170, 196) else STAR.deep end, matte = true, at = function(i, t)
			local q = K.out(math.min(1, t * 1.25)) -- rodam e, no instante antes do corte, param
			local a = i * 2.399 + q * 5
			return CF(mid + K.polar(a, 4 + (i * 0.618 % 1) * 16 * (1 - 0.35 * q), (i * 0.41 % 1) * 12 - 2)) * ANG(q * 9 + i, i, q * 7)
		end })
		local right = K.side(s.dir)
		task.delay(time * 0.9, kit.cutLine, V(s.pos.X, floor.Y + 6, s.pos.Z), right, radius * 3, 0.5, WHITE, 0.2)
	end,
	hit = function(s, floor, radius)
		Audio.play("Lamina", 1, 0.55, floor)
		Audio.play("Blast", 0.9, 0.7, floor)
		local right = K.side(s.dir)
		local center = V(s.pos.X, floor.Y + 6, s.pos.Z)
		local long = radius * 2.6
		local frame = CFrame.fromMatrix(center, right, UP) * ANG(0, 0, rad(-7))
		for layer, tint in ipairs({ WHITE, STAR.deep, INK }) do -- a fenda: três folhas finas, uma menor que a outra
			local gap = K.piece("Fenda", frame, V(1, 1, 1), tint, 1.7, layer == 3, 0)
			task.spawn(function()
				Formas.animate(1.45, function(t)
					local open = K.rise(math.min(1, t * 7)) * (1 - pass(t, 0.72, 1) ^ 2)
					gap.move(frame, V(long * 0.5 * (1.04 - layer * 0.04) * K.out(math.min(1, t * 10)), math.max(0.02, (4.4 - layer * 0.8) * open), 0.7 + layer * 0.25))
				end)
				gap.part:Destroy()
			end)
		end
		local n = K.many(16)
		K.swarm({ n = n, mesh = "Estrela", life = 1.3, size = 0.8, color = function(i) return if i % 2 == 0 then STAR.hot else STAR.c end, at = function(i, t) -- estrelas vazam da fenda e são puxadas de volta
			local q = sin(math.min(1, t * 1.15) * math.pi)
			return frame * CF((i / n - 0.5) * long * 0.9, ((i * 0.618) % 1 - 0.5) * 11 * q, (if i % 2 == 0 then 1 else -1) * 5 * q) * ANG(t * 6 + i, i, 0)
		end })
		for j = -1, 1, 2 do -- os dois lados do chão se afastam da linha
			local side = floor + s.dir * j * radius * 0.35
			kit.groundRing(side + V(0, 0.3, 0), STAR.hot, radius * 0.5, 0.5, 1.4)
			kit.dust(side, radius * 0.45, kit.soil(side).color)
		end
		ground(floor, radius * 0.6, STAR, 1.8, 6)
		for j = -2, 2 do -- o corte marcado no chão
			kit.cracks(floor + right * j * radius * 0.4, radius * 0.3, STAR.c, 4, 4)
		end
		if s.mine then
			s.mine.impact(0.9, center, INK)
		end
		K.hit(s, 2, center, true)
	end,
})

--------------------------------------------------------------------------------
-- BANSHOMAN F: JARDIM DA CRIAÇÃO. Flores de luz brotam em espiral a partir dos pés; em volta, uma cerca baixa de fogo marca até onde vai o dano
--------------------------------------------------------------------------------
Draw.RastroSolarBanshoF = K.burst({
	clean = true,
	cast = function(s, floor, radius, time)
		local a = s.ability
		local life = time + a.Hits * a.Interval
		Audio.play("Energia", 0.9, 1.3, hear(s))
		kit.ring(CF(floor + V(0, 0.4, 0)), STAR.hot, radius * 0.05, radius, 0.7, 0.2)
		local wall = K.many(18) -- a cerca de fogo dourado
		flames({ c = STAR.c, hot = STAR.hot, deep = rgb(255, 150, 40) }, { n = wall, size = function(i) return 2.6 + i % 3 * 0.8 end, tall = 1.4, life = life, at = function(i, t)
			local a = i / wall * TAU + t * 1.2
			return CF(floor + K.polar(a, radius * 0.97)) * ANG(0, i, 0)
		end, scale = function(t) return math.min(1, t * 12) * (1 - pass(t, 0.92, 1)) end })
		local flowers = K.many(14)
		local spots = table.create(flowers)
		for i = 1, flowers do -- cada flor no chão dela
			spots[i] = K.floor(floor + K.polar(i * 2.399, radius * 0.88 * math.sqrt(i / flowers), 3)) - V(0, 0, 0)
		end
		local TINT = { rgb(255, 120, 164), rgb(255, 214, 110), rgb(236, 240, 255) }
		local function grown(t: number, i: number): number
			local late = 0.03 + 0.12 * i / flowers
			return K.rise(math.min(1, pass(t, late, late + 0.09))) * (1 - pass(t, 0.92, 1) ^ 2)
		end
		for layer, name in ipairs({ "Flor", "FlorMiolo", "Folha" }) do
			K.swarm({ n = flowers, mesh = name, life = life, size = 1, matte = layer ~= 2, color = function(i) return if layer == 1 then TINT[i % 3 + 1] elseif layer == 2 then STAR.hot else rgb(96, 170, 84) end,
				at = function(i) return CF(spots[i]) end, frame = function(i, t)
					local g = math.max(0.01, grown(t, i))
					local big = (2 + i % 3 * 0.6) * g
					local high = big * 0.75
					local sway = ANG(sin(t * 14 + i) * 0.12 + 0.18 * sin(i * 2.1), i * 1.3, cos(t * 11 + i) * 0.12)
					if layer == 3 then
						return CF(spots[i]) * sway * CF(0, high * 0.4, 0), V(big * 0.5, high * 1.1, big * 0.5)
					end
					return CF(spots[i]) * sway * CF(0, high, 0), V(big, big, big) -- abre de baixo para cima
				end })
		end
	end,
	hit = function(s, floor, radius, i)
		if i % 4 == 1 then
			K.loose(floor + K.polar(i * 2.399, radius * 0.5, 1), { mesh = "Petala", n = 7, size = 0.7, spread = radius * 0.4, up = 8, life = 1.3, color = function(k) return if k % 2 == 0 then rgb(255, 170, 196) else WHITE end, drop = 5, float = true })
			kit.ring(CF(floor + V(0, 0.4, 0)), if i % 8 == 1 then STAR.c else rgb(255, 150, 184), 2, radius, 0.5, 0.45)
		end
		if i == 1 then
			K.hit(s, 0.8, floor, true)
		end
	end,
})

-- F: a decolagem. O chão estoura embaixo dele e os dois pés viram propulsores
for id, ink in pairs({ RastroSolarBaseF = FIRE, RastroSolarAltaF = BLUE }) do
	VfxRastro.Extra[id] = function(s)
		local floor = K.floor(s.pos)
		Audio.play("Fogo", 0.9, 1.1, hear(s))
		ground(floor, 6, ink, 0.8, 2)
		bloom(floor, 9, ink, 8, 0.55)
		kit.pillar(floor, ink.c, ink.hot, 1.4, 22)
		jet(s, ink, "Right Leg", 2.2, 1.6)
		jet(s, ink, "Left Leg", 2.2, 1.6)
		kit.debris(floor, 4, 6, 26, 0.8)
	end
end

--------------------------------------------------------------------------------
-- POSES: ele luta com os pés e com as mãos no bolso; o Banshoman move o corpo inteiro, de braços abertos
--------------------------------------------------------------------------------
local P, D = PosePoderes.P, PosePoderes.D
local Poses: { [string]: any } = {}
VfxRastro.Poses = Poses
VfxRastro.Pecas = { crescent = crescent, sprays = sprays, bloom = bloom, ground = ground } -- usadas também pelo VfxShikai
local POCKET_R, POCKET_L = V(-14, 0, 16), V(-14, 0, -16) -- braços soltos para trás no chute
local COIL = P(38, 20, V(-18, 30, 0), V(8, -26, 0), V(-30, 0, 30), 40, V(40, 0, -20), 50, { up = -0.4 })
local THRUST = P(20, 0, V(24, 10, 0), V(-18, -8, 0), POCKET_R, 16, POCKET_L, 16, { root = V(-34, 0, 0), rh = V(96, 0, 6), rk = 2, lh = V(-6, 0, -8), lk = 84, up = 1, ahead = 0.8 })
local SPIN_A = P(16, 0, V(10, 70, 0), V(-6, -40, 0), V(-20, 0, 40), 20, V(20, 0, -50), 30, { rh = V(84, 40, 50), rk = 4, lh = V(8, 0, -6), lk = 14, up = 1.6 })
local SPIN_B = P(16, 0, V(8, -110, 0), V(-6, 50, 0), V(10, 0, 50), 20, V(-20, 0, -50), 30, { rh = V(80, -30, 56), rk = 2, lh = V(4, 0, -6), lk = 10, up = 2.2 })
local TOP = P(10, 0, V(34, 0, 0), V(-22, 0, 0), V(-40, 0, 40), 10, V(-40, 0, -40), 10, { root = V(28, 0, 0), rh = V(150, 0, 6), rk = 2, lh = V(-14, 0, -6), lk = 20, up = 4.6 })
local STAND = P(14, 14, V(-6, 12, 0), V(4, -10, 0), POCKET_R, 18, POCKET_L, 18)
for _, id in ipairs({ "RastroSolarBaseZ", "RastroSolarAltaZ" }) do
	Poses[id] = { Legs = true, Back = 0.3, Keys = { { 0.6, COIL }, { 1, THRUST, true }, { 1.3, THRUST }, { 1.5, STAND } } }
end
-- no ar, um chute por acerto, cada um virado para um lado; o corpo sobe com o inimigo (GameConfig.Aereo.Lift)
local function flurry(info: any): any
	local n, step = info.Hits or 5, info.Interval or 0.12
	local keys: { any } = { { 0.5, COIL }, { 1, P(10, 0, V(20, 0, 0), V(-14, 0, 0), V(-40, 0, 30), 10, V(-40, 0, -30), 10, { rh = V(140, 0, 6), rk = 4, lh = V(-10, 0, -6), lk = 20, up = 8 }), true } }
	for i = 1, n do
		local r = i % 2 == 1
		local yaw = if r then 60 else -60
		local high = 11.6 + (i % 3) * 0.7
		local more = if r then { root = V(-10, yaw * 0.6, 24), rh = V(92, 20, 40), rk = 2, lh = V(10, 0, -8), lk = 80, up = high } else { root = V(-10, yaw * 0.6, -24), lh = V(92, -20, -40), lk = 2, rh = V(10, 0, 8), rk = 80, up = high }
		table.insert(keys, { 1 + i * step, P(14, 0, V(10, yaw, 0), V(-8, -yaw * 0.6, 0), V(-20, 0, 50), 20, V(-20, 0, -50), 20, more :: any), true })
	end
	local fin = 1 + n * step
	table.insert(keys, { fin + 0.08, P(10, 0, V(20, 0, 0), V(-10, 0, 0), V(150, 0, 30), 10, V(150, 0, -30), 10, { rh = V(150, 0, 4), rk = 4, lh = V(-20, 0, -6), lk = 40, up = 14 }) })
	table.insert(keys, { fin + 0.22, P(50, 20, V(-34, 0, 0), V(16, 0, 0), V(-40, 0, 40), 20, V(-40, 0, -40), 20, { up = -0.4 }), true })
	table.insert(keys, { fin + 0.5, STAND })
	return { Keys = keys, Legs = true, Back = 0.3 }
end
Poses.RastroSolarBaseX, Poses.RastroSolarAltaX, Poses.RastroSolarBanshoC = flurry, flurry, flurry
Poses.RastroSolarBaseC = function(info: any): any
	local step = info.Interval or 0.12
	return { Legs = true, Back = 0.34, Keys = { { 0.4, COIL }, { 0.7, SPIN_A, true }, { 1, SPIN_B, true }, { 1 + step, SPIN_A, true }, { 1 + step * 2, SPIN_B, true }, { 1 + step * 3, TOP, true }, { 1.25 + step * 3, TOP }, { 1.5 + step * 3, STAND } } }
end
local HIGH = P(20, 10, V(-10, 0, 0), V(-10, 0, 0), V(-30, 0, 60), 10, V(-30, 0, -60), 10, { up = 30 })
Poses.RastroSolarBaseV = { Legs = true, Shake = 0.5, Back = 0.4, Keys = { { 0.12, COIL }, { 0.42, P(4, 4, V(6, 0, 0), V(20, 0, 0), V(-16, 0, 14), 6, V(-16, 0, -14), 6, { up = 26 }), true }, { 0.62, HIGH },
	{ 0.82, P(20, 0, V(10, 0, 0), V(-14, 0, 0), V(-50, 0, 40), 10, V(-50, 0, -40), 10, { root = V(-60, 0, 0), rh = V(20, 0, 4), rk = 2, lh = V(30, 0, -6), lk = 90, up = 30 }) },
	{ 1, P(56, 26, V(-30, 0, 0), V(18, 0, 0), V(-30, 0, 60), 10, V(-30, 0, -60), 10, { up = -0.3, ahead = 3 }), true }, { 1.5, P(50, 24, V(-26, 0, 0), V(16, 0, 0), V(-24, 0, 50), 16, V(-24, 0, -50), 16, { ahead = 3 }) }, { 1.8, STAND } } }
local PRAY = D(20, 6, V(-8, 0, 0), V(14, 0, 0), V(72, 42, 0), 78, 20)
local BLOOM = D(10, 8, V(22, 0, 0), V(24, 0, 0), V(150, 0, 46), 8, -20, { up = 1.6 })
Poses.RastroSolarAltaC = function(info: any): any
	local fin = 1 + ((info.Hits or 6) - 1) * (info.Interval or 0.13)
	return { Legs = true, Shake = 0.6, Back = 0.4, Keys = { { 0.5, PRAY }, { fin - 0.05, D(30, 6, V(-16, 0, 0), V(20, 0, 0), V(70, 44, 0), 84, 20) }, { fin + 0.08, BLOOM, true }, { fin + 0.7, BLOOM }, { fin + 1, STAND } } }
end
Poses.RastroSolarAltaV = { Legs = true, Shake = 1.2, Back = 0.4, Keys = { { 0.35, D(8, 6, V(16, 0, 0), V(20, 0, 0), V(168, 0, 20), 10, -40, { up = 1.5 }) }, { 0.85, D(4, 6, V(24, 0, 0), V(24, 0, 0), V(176, 0, 26), 6, -50, { up = 3 }) },
	{ 1, D(62, 18, V(-42, 0, 0), V(22, 0, 0), V(40, 0, 24), 4, 50, { up = -0.2 }), true }, { 1.6, D(56, 18, V(-38, 0, 0), V(20, 0, 0), V(38, 0, 24), 6, 50) }, { 1.9, STAND } } }
Poses.RastroSolarBanshoZ = { Legs = true, Back = 0.4, Keys = { { 0.6, P(24, -18, V(4, -60, 0), V(-2, 48, 0), V(-40, 0, 50), 20, V(60, 30, -20), 60) }, { 1, P(30, 26, V(-12, 56, 0), V(4, -46, 0), V(100, 20, 10), 4, V(-40, 0, -50), 20, { rw = V(-40, 0, 0) }), true }, { 1.5, P(26, 24, V(-8, 50, 0), V(4, -42, 0), V(96, 16, 10), 10, V(-36, 0, -46), 24) } } }
Poses.RastroSolarBanshoX = function(info: any): any
	local whole = (info.Hits or 10) * (info.Interval or 0.13)
	return { Legs = true, Shake = 0.8, Back = 0.4, Keys = { { 0.6, D(56, 14, V(-36, 0, 0), V(20, 0, 0), V(30, 0, 14), 6, 40) }, { 1, D(12, 10, V(14, 0, 0), V(12, 0, 0), V(130, 0, 30), 30, 60), true }, { 1 + whole, D(8, 10, V(20, 0, 0), V(16, 0, 0), V(158, 0, 34), 20, 60) } } }
end
Poses.RastroSolarBanshoV = { Legs = true, Back = 0.5, Keys = { { 0.5, P(10, 10, V(4, -40, 0), V(-4, 36, 0), V(70, 70, 0), 50, V(-10, 0, -14), 10) }, { 0.92, P(14, 12, V(6, -56, 0), V(-4, 50, 0), V(84, 84, 0), 60, V(-12, 0, -16), 10) },
	{ 1, P(18, 16, V(0, 58, 0), V(0, -52, 0), V(92, -70, 0), 2, V(-30, 0, -40), 14), true }, { 1.9, P(16, 14, V(2, 54, 0), V(0, -50, 0), V(88, -72, 0), 6, V(-26, 0, -36), 16) } } }
Poses.RastroSolarBanshoF = { Legs = true, Back = 0.5, Keys = { { 0.5, D(30, 6, V(-20, 0, 0), V(16, 0, 0), V(50, 30, 0), 70, 10) }, { 1, D(6, 6, V(14, 0, 0), V(18, 0, 0), V(80, 0, 70), 8, -60, { up = 1 }), true }, { 2.2, D(6, 6, V(12, 0, 0), V(16, 0, 0), V(76, 0, 66), 12, -60, { up = 0.6 }) } } }

-- as duas cenas de Despertar (CenaBansho)
local LOW = P(18, 8, V(-26, 0, 0), V(-26, 0, 0), V(-4, 0, 8), 8, V(-4, 0, -8), 8)
local BURST = D(10, 8, V(20, 0, 0), V(26, 0, 0), V(20, 0, 74), 14, -20)
Poses.AzulCena = { Legs = true, Shake = 1, Back = 0.4, Keys = { { 0.12, LOW }, { 0.42, D(30, 8, V(-30, 0, 0), V(-20, 0, 0), V(20, 20, 20), 60, 20) }, { 0.46, BURST, true }, { 0.9, BURST }, { 1, STAND } } }
local ARCH = P(18, -8, V(30, 0, 0), V(28, 0, 0), V(-34, 0, 72), 12, V(-34, 0, -72), 12, { up = 3 })
local CALM = P(8, 4, V(2, 0, 0), V(-4, 0, 0), V(-6, 0, 18), 14, V(-6, 0, -18), 14, { up = 3 })
-- de mãos dadas com a mãe (esquerda) e com o Sho (direita); sobem na luz; dentro do ovo; e o corpo novo parado no ar
local ONE = P(12, 6, V(-4, 6, 0), V(-6, 14, 0), V(-30, 0, 8), 30, V(0, 0, -76), 4)
local HOLD = P(16, 6, V(2, 0, 0), V(4, 0, 0), V(0, 0, 76), 4, V(0, 0, -76), 4)
local LIFTED = P(6, 4, V(12, 0, 0), V(22, 0, 0), V(0, 0, 84), 4, V(0, 0, -84), 4, { up = 2.6 })
local function sec(t: number): number return t / 17.6 end -- GameConfig.Banshoman.Scene
Poses.BanshoCena = { Legs = true, Back = 0.4, Keys = { { sec(0.25), ONE, true }, { sec(1.12), ONE }, { sec(1.3), HOLD, true }, { sec(2.4), HOLD }, { sec(3.5), LIFTED }, { sec(5.8), LIFTED }, { sec(6), ARCH }, { sec(10.4), ARCH }, { sec(10.6), CALM },
	{ sec(13.9), CALM }, { sec(14.2), P(8, 4, V(4, -6, 0), V(2, 6, 0), V(6, 0, 26), 20, V(-10, 0, -22), 16, { up = 3 }) }, { sec(16.8), CALM }, { sec(17), D(54, 22, V(-30, 0, 0), V(18, 0, 0), V(-30, 0, 50), 14, 0, { up = -0.2 }), true }, { sec(17.4), D(46, 20, V(-22, 0, 0), V(16, 0, 0), V(-26, 0, 44), 16, 0) }, { 1, STAND } } }

return VfxRastro
