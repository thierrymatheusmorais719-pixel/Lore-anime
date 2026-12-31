--!strict
-- SegurarPoder (ModuleScript) — ReplicatedStorage > Modules > SegurarPoder
-- O que aparece enquanto um personagem SEGURA um golpe: cada um tem a sua pose e o seu efeito, preso na mão (ou no pé, no corpo, no chão).
--   Naruto: esfera de vento na palma · Sasuke: a mão cheia de raios · Ichigo: lua preta no punho · Zoro: três lâminas em cruz · Luffy: o punho
--   incha · Shinra: fogo nos pés · Benimaru: braços em brasa · Goku: energia entre as mãos · Tanjiro: água subindo pelo corpo ·
--   Gojo: azul na palma, vermelho na mão, os dois se juntando · Sukuna: o ar cortado em volta dos dedos · Sung Jinwoo: sombra no chão
-- A mão é a do próprio corpo R6 (quadrada). Só desenho, no CLIENTE: o tempo e o tamanho da carga são do servidor (Combat.Carga).

local K = require(script.Parent:WaitForChild("LutaKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Poses = require(script.Parent:WaitForChild("PosePoderes"))
local VfxOrbe = require(script.Parent:WaitForChild("VfxOrbe"))
local VfxFaisca = require(script.Parent:WaitForChild("VfxFaisca"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local VfxBijudama = require(script.Parent:WaitForChild("VfxBijudama"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P, D = Poses.P, Poses.D
local TEX = kit.TEX
local rad, sin, cos, min, max, floor = math.rad, math.sin, math.cos, math.min, math.max, math.floor
local rgb = Color3.fromRGB
local WHITE, BLACK = Color3.new(1, 1, 1), rgb(10, 8, 14)
local BLUE, ICE, RED, ROSE, PURPLE = rgb(24, 104, 255), rgb(176, 232, 255), rgb(255, 22, 34), rgb(255, 150, 140), rgb(150, 56, 255)

export type Hold = {
	root: BasePart, life: number, c: Color3, hot: Color3, awake: boolean, mine: boolean,
	right: () -> CFrame, left: () -> CFrame, -- a ponta de cada mão; o lado de fora do braço é o -Y
	ground: () -> Vector3,
	keep: (thing: any) -> (), -- some quando soltar (peça ou função)
}
type Tick = (t: number, k: number) -> () -- t em segundos, k = carga de 0 a 1
export type Style = { pose: (t: number, k: number) -> any, make: (h: Hold) -> Tick }

--------------------------------------------------------------------------------
-- FERRAMENTAS
--------------------------------------------------------------------------------
local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function mix(a: number, b: number, k: number): number
	return a + (b - a) * k
end
local function shake(t: number, k: number, power: number): number -- esforço: treme mais quanto mais cheio
	return sin(t * 71) * power * (0.25 + 0.75 * k)
end
-- grupo de peças movido a cada quadro: at(i, t, k) devolve o lugar e o tamanho (0 = escondida)
local function group(h: Hold, n: number, mesh: (i: number) -> string, size: Vector3, color: (i: number) -> Color3, matte: boolean, at: (i: number, t: number, k: number) -> (CFrame, number)): Tick
	local list = {}
	n = K.many(n)
	for i = 1, n do
		local piece = K.piece(mesh(i), h.root.CFrame, size * 0.02, color(i), h.life, matte)
		h.keep(piece.part)
		list[i] = piece
	end
	return function(t, k)
		for i, piece in ipairs(list) do
			local cf, s = at(i, t, k)
			piece.move(cf, size * max(0.02, s))
		end
	end
end
local function named(name: string): (number) -> string
	return function()
		return name
	end
end
local function flat(color: Color3): (number) -> Color3
	return function()
		return color
	end
end
-- repete `fn` a cada `step` segundos
local function every(step: number, fn: (t: number, k: number) -> ()): Tick
	local due = 0
	return function(t, k)
		if t >= due then
			due = t + step
			fn(t, k)
		end
	end
end
local function host(h: Hold, cf: CFrame): Part
	local p = kit.anchor(cf, h.life)
	h.keep(p)
	return p
end
local function lamp(h: Hold, part: BasePart, color: Color3, range: number): PointLight
	local l = kit.light(part, color, range, h.life, true)
	l.Brightness = 1
	return l
end
-- pingos de luz que correm de fora para o centro
local function inflow(part: BasePart, color: Color3, rate: number, reach: number): ParticleEmitter
	return kit.emitter(kit.at(part), TEX.glow, color, { Rate = rate, Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(-reach * 2.6, -reach * 1.8), Shape = Enum.ParticleEmitterShape.Sphere, SpreadAngle = Vector2.new(180, 180),
		Size = kit.seq(0, 0, 0.5, 0.34, 1, 0.08), Squash = kit.seq(0, 2.4, 1, 1), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 1, Brightness = 4 })
end
local function orb(h: Hold, color: Color3, hot: Color3, size: number, dark: boolean?, model: string?): VfxOrbe.Orb
	local o = VfxOrbe.new(h.root.CFrame, { Color = color, Hot = hot:Lerp(WHITE, 0.3), Size = size, Life = h.life, Dark = dark, Zigzags = if dark then 3 else 0, Model = model })
	h.keep(o.stop)
	return o
end
-- o ponto logo depois da mão, no sentido do braço
local function past(hand: CFrame, far: number): Vector3
	return hand.Position - hand.UpVector * far
end
local function all(...: Tick): Tick
	local list = { ... }
	return function(t, k)
		for _, fn in ipairs(list) do
			fn(t, k)
		end
	end
end

local STYLE: { [string]: Style } = {}

--------------------------------------------------------------------------------
-- GOJO
--------------------------------------------------------------------------------
-- AZUL: braço esticado, a esfera flutua na frente da palma e suga tudo: poeira, pedra e luz entram girando. Anda junto com a pessoa
STYLE.Azul = {
	pose = function(t, k)
		return P(8, 10, V(-4, 22, 0), V(0, -20, 0), V(86 + shake(t, k, 1.2), 0, 4), 6, V(-14, 0, -16), 28, { rw = V(-62, 0, 0) })
	end,
	make = function(h)
		local ball = orb(h, BLUE, ICE, 2, false, "OrbeAzul")
		local core = host(h, h.root.CFrame)
		local flow = inflow(core, ICE, 60, 6)
		local light = lamp(h, core, BLUE, 26)
		local center, size = h.root.Position, 0
		local stones = {}
		local soil = kit.soil(h.ground())
		for i = 1, K.many(12) do -- pedaços do chão que sobem em espiral e somem dentro dela
			local p = kit.solid(Enum.PartType.Block, Enum.Material.Slate, soil.color, V(0.5, 0.5, 0.5), h.root.CFrame, h.life)
			h.keep(p)
			stones[i] = p
		end
		return function(t, k)
			local hand = h.right()
			size = (0.6 + 0.75 * k) * (if h.awake then 1.25 else 1) * (1 + 0.04 * sin(t * 17))
			center = past(hand, 0.25 + size * 0.8)
			core.CFrame = CF(center)
			ball.move(CF(center), size * 0.8)
			flow.Rate, light.Brightness = 50 + 70 * k, 0.7 + 1.1 * k
			local foot, reach = h.ground(), 5 + 5 * k
			for i, p in ipairs(stones) do
				local u = (t * 0.75 + i / #stones) % 1
				local a = i * 2.4 + u * 5
				local from = V(center.X, foot.Y, center.Z) + K.polar(a, reach)
				local pull = u * u
				local s = (0.35 + (i % 4) * 0.16) * (1 - pull) * min(1, u * 8)
				p.CFrame = CF(from:Lerp(center + K.polar(a, size * 0.4), pull)) * ANG(t * 4 + i, t * 3, 0)
				p.Size = V(s, s * 0.8, s * 1.2) + V(0.02, 0.02, 0.02)
			end
		end
	end,
}
-- VERMELHO: a força fica presa na mão. Bola pequena e densa, que pulsa; em vez de puxar, ela empurra o ar em ondas curtas
STYLE.Vermelho = {
	pose = function(t, k)
		return P(12, -14, V(2, -30 + 8 * k, 0), V(-2, 28, 0), V(78 + 10 * k + shake(t, k, 2.6), 18, 14), mix(62, 22, k), V(-28, 0, -24), 48, { rw = V(-40, 0, 0) })
	end,
	make = function(h)
		local ball = orb(h, RED, ROSE, 1.5, false, "OrbeVermelho")
		local core = host(h, h.root.CFrame)
		local light = lamp(h, core, RED, 22)
		local center = h.root.Position
		kit.emitter(kit.at(core), TEX.glow, RED, { Rate = 26, Lifetime = NumberRange.new(0.16, 0.3), Speed = NumberRange.new(9, 20), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0.34, 1, 0),
			Squash = kit.seq(0, 3, 1, 1), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, LightEmission = 1, Brightness = 4 })
		return all(function(t, k)
			local size = (0.45 + 0.4 * k) * (if h.awake then 1.25 else 1)
			local beat = 1 + 0.16 * max(0, sin(t * (10 + 14 * k))) ^ 3 -- bate como um coração, cada vez mais rápido
			center = past(h.right(), 0.35 + size * 0.5)
			core.CFrame = CF(center)
			ball.move(CF(center), size * beat)
			light.Brightness = (0.7 + 1.1 * k) * beat
		end, every(0.2, function(_t, k) -- ondas que saem da mão
			kit.ring(K.aim(center, h.root.CFrame.LookVector) * ANG(rad(90), 0, 0), if rand(0, 1) < 0.4 then ROSE else RED, 0.4, 1.4 + 1.3 * k, 0.26, 0.12 + 0.1 * k)
			kit.bolt(center, center + kit.randomDir() * (1.4 + 1.8 * k), RED, 0.12, 0.12, 0)
		end), every(0.5, function(_t, k) -- o chão é varrido para fora
			kit.groundRing(h.ground(), RED, 4 + 5 * k, 0.4, 0.35)
			kit.dust(h.ground(), 2.5 + 2 * k, kit.soil(h.ground()).color)
		end))
	end,
}
-- ROXO: o azul em uma mão, o vermelho na outra; as mãos se aproximam e os dois viram um só
STYLE.Roxo = {
	pose = function(t, k)
		local shut = ease(k * 1.15)
		return D(10, 8, V(-4, 0, 0), V(2, 0, 0), V(mix(66, 84, shut) + shake(t, k, 1.8), mix(-6, 24, shut), mix(46, 4, shut)), mix(24, 12, shut), -40)
	end,
	make = function(h)
		local blue, red, void = orb(h, BLUE, ICE, 1.5, false, "OrbeAzul"), orb(h, RED, ROSE, 1.5, false, "OrbeVermelho"), orb(h, PURPLE, rgb(230, 190, 255), 2.4, true, "OrbeRoxo")
		local core = host(h, h.root.CFrame)
		local light, flow = lamp(h, core, PURPLE, 26), inflow(core, rgb(210, 160, 255), 0, 6)
		local a, b = Vector3.zero, Vector3.zero
		return all(function(t, k)
			local shut = ease(k * 1.15)
			local r, l = past(h.right(), 0.9), past(h.left(), 0.9)
			local mid = (r + l) / 2 + h.root.CFrame.LookVector * 0.7
			local near = ease((k - 0.25) / 0.6)
			local swing = CFrame.fromAxisAngle(h.root.CFrame.LookVector, t * (2 + 9 * near) * near)
			a, b = mid + swing * ((l - mid) * (1 - near * 0.8)), mid + swing * ((r - mid) * (1 - near * 0.8))
			local small = (0.6 + 0.3 * k) * (1 - ease((k - 0.8) / 0.2) * 0.98)
			blue.move(CF(a) * ANG(t * 4, t * 6, 0), small)
			red.move(CF(b) * ANG(t * 6, 0, t * 5), small)
			void.move(CF(mid) * ANG(t * 3, t * 4, 0), ease((k - 0.7) / 0.3) * (1 + 0.05 * sin(t * 23)))
			core.CFrame = CF(mid)
			light.Brightness, flow.Rate = 3.5 * shut, 80 * near
		end, every(0.07, function(_t, k)
			if k > 0.2 and k < 0.9 then
				kit.bolt(a, b, if rand(0, 1) < 0.5 then PURPLE else WHITE, 0.14 + 0.1 * k, 0.1, 1)
			end
		end))
	end,
}
-- DOMÍNIO: parado de verdade. Uma mão erguida na frente do rosto e aros de luz que se fecham em volta do corpo
STYLE.Dominio = {
	pose = function(t, k)
		return P(2, 3, V(2, 0, 0), V(-4 - 4 * k, 0, 0), V(78 + shake(t, k, 0.4), 34, 0), 104, V(-6, 0, -8), 14)
	end,
	make = function(h)
		local core = host(h, h.root.CFrame)
		local light, hoops = lamp(h, core, ICE, 24), {}
		for i = 1, 4 do
			hoops[i] = Formas.hoop(core, ANG(i * 0.8, 0, i * 1.3), 4.4 + i * 0.3, 0.09, if i % 2 == 0 then PURPLE else ICE, 0.2)
		end
		local stars = group(h, 14, named("Estrela"), V(0.4, 0.4, 0.4), function(i) return if i % 3 == 0 then PURPLE else ICE end, false, function(i, t, k)
			local a, y = i * 2.4 + t * 0.7, (i % 5 - 2) * 1.2
			return CF(h.root.Position + K.polar(a, mix(8, 3.2, k), y + sin(t + i) * 0.5)) * ANG(t, t + i, 0), min(1, k * 3)
		end)
		return all(stars, function(t, k)
			core.CFrame = CF(h.root.Position) * ANG(0, t * 1.1, 0)
			light.Brightness = 0.6 + 1.5 * k
			for i, hoop in ipairs(hoops) do
				hoop.size(mix(1.05, 0.62 + i * 0.05, k))
			end
		end)
	end,
}

--------------------------------------------------------------------------------
-- SASUKE
--------------------------------------------------------------------------------
-- a mão tomada por raios: descargas para todo lado, arcos girando no punho e fios que batem no chão, com o canto agudo da eletricidade
local ELECTRIC, SKY = rgb(58, 160, 255), rgb(206, 246, 255)
-- Com a malha "Faisca" os raios são os canais em 3D (VfxFaisca): duas descargas vivas na mão e fios que chicoteiam o ar e o chão. Sem ela, os de fita.
local function storm(h: Hold, hand: () -> CFrame, sound: boolean): Tick
	local drawn = VfxMalha.has("Estalo3")
	local ball = host(h, h.root.CFrame)
	local main, hot = if h.awake then h.c else ELECTRIC, SKY
	local light = lamp(h, ball, main, 30)
	if not drawn then
		kit.emitter(kit.at(ball), TEX.star, hot, { Rate = 46, Lifetime = NumberRange.new(0.06, 0.13), Speed = NumberRange.new(0), Rotation = NumberRange.new(-180, 180), LockedToPart = true, Size = kit.seq(0, 2.6, 1, 1.2), LightEmission = 1, Brightness = 5 })
		kit.emitter(kit.at(ball), TEX.glow, main, { Rate = 16, Lifetime = NumberRange.new(0.2), Speed = NumberRange.new(0), LockedToPart = true, Size = kit.seq(0, 3.6, 1, 4.4), Transparency = kit.seq(0, 0.45, 1, 1), LightEmission = 1, Brightness = 2 })
		for i = 1, 4 do -- os arcos no punho
			Formas.arc(ball, ANG(i * 1.3, 0, i * 0.7), 0.85 + i * 0.12, 0, 5.2, 0.2, if i % 2 == 0 then hot else main, 0.05, h.life)
		end
	end
	kit.emitter(kit.at(ball), TEX.glow, hot, { Rate = 60, Lifetime = NumberRange.new(0.15, 0.4), Speed = NumberRange.new(8, 26), SpreadAngle = Vector2.new(180, 180), Size = kit.seq(0, 0.2, 1, 0), Squash = kit.seq(0, 3, 1, 2),
		Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, Acceleration = V(0, -40, 0), LightEmission = 1, Brightness = 5 })
	local tip = h.root.Position
	local tints: VfxFaisca.Tints = if h.awake then { body = main, core = hot:Lerp(WHITE, 0.4) } else VfxFaisca.Blue
	local size = 1
	local function here(): Vector3
		return tip
	end
	if drawn then -- o miolo aceso, a coroa de descargas maior e o ar que brilha em volta da mão
		kit.emitter(kit.at(ball), TEX.glow, main, { Rate = 20, Lifetime = NumberRange.new(0.1, 0.18), Speed = NumberRange.new(0), LockedToPart = true, Rotation = NumberRange.new(-180, 180), Size = kit.seq(0, 2.2, 1, 3.2), Transparency = kit.seq(0, 0.55, 1, 1), LightEmission = 1, Brightness = 2 })
		for i = 1, 2 do
			local stop = VfxFaisca.star(here, function()
				return size * (if i == 1 then 1.5 else 3)
			end, h.life, tints)
			if stop then
				h.keep(stop)
			end
		end
	end
	local hush, sings = function() end, function(): boolean
		return true
	end
	if sound then
		hush, sings = Audio.loop("Chidori", ball, if h.mine then 0.7 else 0.5)
		h.keep(hush)
	end
	return all(function(t, k)
		tip, size = past(hand(), 0.35), 0.55 + 0.75 * k
		ball.CFrame = CF(tip) * ANG(t * 13, t * 19, t * 7)
		light.Brightness = (1.4 + 1.8 * k) * (0.7 + 0.3 * sin(t * 53)) * (if drawn then 0.5 else 1)
	end, every(if drawn then 0.06 else 0.04, function(_t, k)
		local long = 1.8 + 3 * k
		if drawn then
			local reach = kit.randomDir() * long * rand(0.8, 1.35)
			VfxFaisca.bolt(here, function()
				return tip + reach
			end, 0.7 + 0.3 * k, 0.12, tints)
			return
		end
		for i = 1, if h.mine then 3 else 2 do
			kit.bolt(tip, tip + kit.randomDir() * long * rand(0.6, 1.15), if i == 1 then hot else main, 0.12 + 0.08 * k, 0.09, if i == 1 then 1 else 0)
		end
	end), every(0.11, function(_t, k)
		local foot = h.ground() + K.polar(rand(0, TAU), rand(1, 3 + 3 * k), 0.1)
		if not drawn or not VfxFaisca.bolt(here, foot, 0.8 + 0.4 * k, 0.14, tints) then
			kit.bolt(tip, foot, main, 0.18 + 0.1 * k, 0.12, 2)
		end
		kit.sparks(foot, hot, 3, 16)
		if sound and not sings() then -- reserva enquanto o som do Chidori não carrega
			Audio.play("RaioPassaro", 0.32 + 0.2 * k, 0.94 + 0.16 * k, if h.mine then nil else tip)
		end
	end), every(0.5, function()
		kit.scorch(h.ground() + V(rand(-2, 2), 0, rand(-2, 2)), 1.2, 1.2)
	end))
end
-- corpo baixo, a mão dos raios para baixo e para trás, a outra segurando o braço
STYLE.Raios = {
	pose = function(t, k)
		return P(20, 16, V(-22 - 5 * k, -14, 0), V(18, 10, 0), V(8 + shake(t, k, 3.4), 0, 44), 6, V(44, 52, 0), 40)
	end,
	make = function(h)
		return storm(h, h.right, true)
	end,
}
STYLE.RaiosDuplos = {
	pose = function(t, k)
		return D(16, 12, V(-16, 0, 0), V(12, 0, 0), V(14 + shake(t, k, 3.2), 0, 46), 26)
	end,
	make = function(h)
		return all(storm(h, h.right, true), storm(h, h.left, false))
	end,
}
-- a lança de raio cresce atravessada na mão, pronta para sair
STYLE.LancaRaio = {
	pose = function(t, k)
		return P(14, 20, V(6, -44, 0), V(-2, 40, 0), V(124 + shake(t, k, 2.4), -30, 26), 74, V(84, 8, -6), 6)
	end,
	make = function(h)
		local rods = {}
		for i = 1, 2 do
			rods[i] = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, if i == 1 then SKY else h.c, V(0.1, 0.1, 0.1), h.root.CFrame, h.life)
			h.keep(rods[i])
		end
		rods[2].Transparency = 0.45
		local base = storm(h, h.right, true)
		local line = h.root.CFrame
		return all(base, function(t, k)
			local long = 3 + 9 * ease(k)
			line = K.aim(past(h.right(), 0.3), h.root.CFrame.LookVector)
			for i, rod in ipairs(rods) do
				local w = (if i == 1 then 0.16 else 0.42) * (1 + 0.3 * sin(t * 47 + i))
				rod.Size, rod.CFrame = V(long * (if i == 1 then 1 else 0.9), w, w), line * CF(0, 0, -long * 0.18) * ANG(0, rad(90), 0)
			end
		end, every(0.06, function(_t, k)
			local long = 3 + 9 * ease(k)
			kit.bolt((line * CF(0, 0, long * 0.3)).Position, (line * CF(0, 0, -long * 0.66)).Position, SKY, 0.2, 0.1, 2)
		end))
	end,
}
-- fogo: a mão na boca, a brasa é engolida e o peito acende
STYLE.Fogo = {
	pose = function(t, k)
		return P(8, 8, V(10 + 6 * k, 0, 0), V(-10 - 8 * k, 0, 0), V(82 + shake(t, k, 1), 40, 0), 118, V(20, 30, -4), 70)
	end,
	make = function(h)
		local fire, warm = rgb(255, 88, 20), rgb(255, 214, 110)
		local mouth, chest = host(h, h.root.CFrame), host(h, h.root.CFrame)
		local flow, light = inflow(mouth, warm, 50, 6), lamp(h, chest, fire, 14)
		kit.emitter(kit.at(chest), TEX.glow, fire, { Rate = 12, Lifetime = NumberRange.new(0.3), Speed = NumberRange.new(0), LockedToPart = true, Size = kit.seq(0, 1.8, 1, 2.4), Transparency = kit.seq(0, 0.5, 1, 1), LightEmission = 1, Brightness = 3 })
		return all(function(_t, k)
			mouth.CFrame, chest.CFrame = h.root.CFrame * CF(0, 1.5, -1.1), h.root.CFrame * CF(0, 0.3, -0.7)
			flow.Rate, light.Brightness = 40 + 90 * k, 0.6 + 2.2 * k
		end, every(0.13, function(_t, k)
			kit.tongue((mouth.CFrame * CF(rand(-0.4, 0.4), 0, -0.2)).Position, 0.8 + 1.2 * k, h.root.CFrame.LookVector * -1.2, fire, warm, 0.5 + 0.4 * k, 0.2)
		end))
	end,
}
-- chamas negras: a mão tapa um olho e o fogo preto nasce em volta, com a borda roxa
STYLE.ChamaNegra = {
	pose = function(t, k)
		return P(10, 6, V(-8 - 6 * k, 14, 0), V(6, -8, 0), V(96 + shake(t, k, 1.6), 46, 0), 128, V(-16, 0, -30), 34)
	end,
	make = function(h)
		local rim = rgb(112, 60, 220)
		local core = host(h, h.root.CFrame)
		local light = lamp(h, core, rim, 20)
		local eye = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, rgb(255, 24, 40), V(0.2, 0.2, 0.2), h.root.CFrame, h.life)
		h.keep(eye)
		local function flames(n: number, color: Color3, matte: boolean, wide: number): Tick
			return group(h, n, named("Labareda"), V(1, 1, 1), flat(color), matte, function(i, t, k)
				local a = i * 2.4 + t * 1.6
				local lick = 0.75 + 0.25 * sin(t * 11 + i * 2)
				return CF(h.ground() + K.polar(a, 3.2 + (i % 3) * 0.7, 0)) * ANG(0, -a, 0) * ANG(0, 0, rad(12) * sin(t * 6 + i)), (0.5 + 1.1 * k) * lick * wide
			end)
		end
		return all(flames(9, rim, false, 1), flames(9, BLACK, true, 1.12), function(_t, k)
			core.CFrame = h.root.CFrame
			light.Brightness = 0.6 + 1.5 * k
			eye.CFrame = h.root.CFrame * CF(-0.22, 1.62, -0.6)
			eye.Size = V(1, 1, 1) * (0.14 + 0.14 * k)
		end, every(0.16, function(_t, k)
			kit.energy(h.ground() + K.polar(rand(0, TAU), 3.4), rgb(40, 20, 80), 2, 5, 0.7 + 0.6 * k, 5)
		end))
	end,
}
-- as costelas do guardião se fecham em volta do corpo
STYLE.Costelas = {
	pose = function(t, k)
		return D(16, 6, V(-14 + 8 * k, 0, 0), V(8, 0, 0), V(30 + shake(t, k, 2.4), 18, mix(12, 48, k)), 62)
	end,
	make = function(h)
		local lilac = rgb(196, 160, 255)
		local core = host(h, h.root.CFrame)
		local light = lamp(h, core, lilac, 22)
		local bones: { { p: Part, a: Vector3, b: Vector3, row: number } } = {}
		local ivory = rgb(238, 230, 250)
		local function bone(a: Vector3, b: Vector3, thick: number, row: number)
			local p = kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, if row % 2 == 0 then ivory else ivory:Lerp(lilac, 0.35), V((b - a).Magnitude + thick * 0.4, thick, thick), h.root.CFrame, h.life)
			h.keep(p)
			table.insert(bones, { p = p, a = a, b = b, row = row })
		end
		for row = 0, 3 do -- cada costela é uma curva de ossos curtos, da coluna até a frente do peito
			local y, wide = -1.7 + row * 1.25, 2.5 + sin((row + 1) / 4 * 2.5) * 0.6
			for _, side in ipairs({ -1, 1 }) do
				local last: Vector3? = nil
				for i = 0, 5 do
					local a = i / 5 * rad(152)
					local p = V(side * sin(a) * wide, y - i * 0.13 + 0.7, 2.3 * cos(a))
					if last then
						bone(last, p, 0.5 - i * 0.05, row)
					end
					last = p
				end
			end
		end
		for i = 0, 5 do -- coluna
			bone(V(0, -2.4 + i * 0.95, 2.4), V(0, -1.65 + i * 0.95, 2.4), 0.72, min(3, i))
		end
		local function frame(t: number, k: number)
			for _, b in ipairs(bones) do
				local grow = ease(k * 2.4 - b.row * 0.4) -- sobem do chão, uma fileira de cada vez, e fecham
				local open = CF(0, (grow - 1) * 4 + 0.06 * sin(t * 4 + b.row), 0)
				b.p.CFrame = h.root.CFrame * open * CFrame.lookAt((b.a + b.b) / 2, b.b, V(0.02, 0.05, 1)) * ANG(0, rad(90), 0)
				b.p.Transparency = 1 - 0.92 * grow
			end
		end
		return all(frame, function(_t, k)
			core.CFrame = h.root.CFrame
			light.Brightness = 0.4 + 0.9 * k
		end, every(0.35, function(_t, k)
			kit.groundRing(h.ground(), lilac, 4 + 3 * k, 0.4, 0.3)
		end))
	end,
}
-- a mão para o céu chama a tempestade
STYLE.Tempestade = {
	pose = function(t, k)
		return P(8, 8, V(14, 8, 0), V(-18, 0, 0), V(172 + shake(t, k, 2.4), 0, 8), 4, V(-20, 0, -28), 36)
	end,
	make = function(h)
		local cloud = host(h, h.root.CFrame)
		local smoke = kit.emitter(cloud, TEX.smoke, rgb(44, 42, 70), { Rate = 22, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 20), Size = kit.seq(0, 3, 1, 6), Transparency = kit.seq(0, 1, 0.3, 0.35, 1, 1), LightEmission = 0, RotSpeed = NumberRange.new(-40, 40) })
		cloud.Size = V(9, 0.5, 9)
		return all(storm(h, h.right, true), function(t, k)
			cloud.CFrame = CF(h.root.Position + V(0, 13, 0)) * ANG(0, t, 0)
			smoke.Rate = 12 + 26 * k
		end, every(0.13, function(_t, k)
			kit.bolt(cloud.Position + K.polar(rand(0, TAU), rand(0, 5)), past(h.right(), 0.4), if rand(0, 1) < 0.4 then SKY else h.c, 0.24 + 0.24 * k, 0.14, 2)
		end))
	end,
}

--------------------------------------------------------------------------------
-- OS OUTROS PERSONAGENS
--------------------------------------------------------------------------------
-- NARUTO: a palma para cima com a esfera e a outra mão girando em cima dela. A do Naruto é a do arquivo do dono; a do Shisui é de vento, com folhas em volta
local function vento(model: string?): Style
	return {
		pose = function(t, k)
			local stir = t * 15
			return P(12, 14, V(-6, 26, 0), V(-6, -18, 0), V(30 + shake(t, k, 1.4), 0, 26), 66, V(58 + 8 * sin(stir), 40 + 10 * cos(stir), 0), 58, { rw = V(40, 0, 0) })
		end,
		make = function(h)
			local ball = orb(h, h.c:Lerp(rgb(40, 150, 255), if h.awake then 0 else 0.8), WHITE, 1.7, false, model)
			local center = h.root.Position
			local leaves = if model then function() end else group(h, 8, named("Folha"), V(0.5, 0.5, 0.5), function(i) return if i % 2 == 0 then h.hot else h.c end, false, function(i, t, k)
				local tilt = ANG(i * 0.8, 0, i * 1.1)
				return CF(center) * tilt * ANG(0, t * 13 + i / 8 * TAU, 0) * CF(0, 0, -(0.9 + 1.1 * k)) * ANG(0, rad(90), 0), 0.5 + 0.7 * k
			end)
			return all(function(t, k)
				local size = 0.45 + 0.75 * k
				center = past(h.right(), 0.4 + size * 0.7) + V(0, size * 0.3, 0)
				ball.move(CF(center) * ANG(0, t * 14, 0), size)
			end, leaves, every(0.22, function(_t, k)
				Formas.swirl(CF(h.ground() + V(0, 0.5, 0)), 2.4 + 2.4 * k, 4, 0.18, h.hot, 0.3)
			end), every(0.6, function(_t, k)
				kit.dust(h.ground(), 2 + 2 * k, kit.soil(h.ground()).color)
			end))
		end,
	}
end
STYLE.Vento, STYLE.Rasengan = vento(), vento("OrbeRasengan")
-- ICHIGO: a lâmina para trás e uma lua preta de borda vermelha crescendo no punho; penas sobem
STYLE.Lua = {
	pose = function(t, k)
		return P(18, 18, V(4, -52, 0), V(0, 46, 0), V(mix(40, 128, k) + shake(t, k, 2), -20, 40), 46, V(50, 30, 0), 70)
	end,
	make = function(h)
		local core = host(h, h.root.CFrame)
		local light = lamp(h, core, h.c, 18)
		local face = h.root.CFrame
		local function moon(color: Color3, matte: boolean, wide: number, back: number): Tick
			local list = {}
			for i = 1, 13 do
				local p = kit.solid(Enum.PartType.Block, if matte then Enum.Material.SmoothPlastic else Enum.Material.Neon, color, V(0.2, 0.2, 0.2), face, h.life)
				h.keep(p)
				list[i] = p
			end
			return function(t, k)
				local r = 1 + 0.9 * k
				for i, p in ipairs(list) do
					local u = (i - 7) / 6
					local thick = (0.06 + 0.62 * (1 - u * u)) * wide * (0.6 + 0.5 * k)
					p.CFrame = face * ANG(0, 0, t * (2 + 5 * k) + u * 1.9) * CF(0, r + (wide - 1) * 0.12, back)
					p.Size = V(r * 0.36, thick, if matte then 0.24 else 0.1)
				end
			end
		end
		local dark, edge = moon(rgb(14, 6, 12), true, 1, 0), moon(h.hot:Lerp(rgb(255, 30, 40), 0.6), false, 1.3, 0)
		local center = h.root.Position
		local feathers = group(h, 12, named("Pena"), V(0.8, 0.8, 0.8), function(i) return if i % 4 == 0 then h.c else rgb(26, 18, 30) end, true, function(i, t, k)
			local u = (t * 0.6 + i / 12) % 1
			local a = i * 2.4 + t * 1.4
			return CF(h.ground() + K.polar(a, 2.6 - u, u * 7)) * ANG(rad(60), a, t * 3 + i), (0.5 + 0.7 * k) * sin(u * math.pi)
		end)
		return all(function(t, k)
			center = past(h.right(), 0.3)
			face = K.aim(center, h.root.CFrame.RightVector)
			dark(t, k)
			edge(t, k)
			core.CFrame = CF(center)
			light.Brightness = 0.6 + 1.5 * k
		end, feathers, every(0.1, function(_t, k)
			kit.energy(center, rgb(20, 6, 12), 2, 4, 0.8 + 1 * k, 5)
			kit.sparks(center, h.hot, 2, 12)
		end))
	end,
}
-- ZORO: braços cruzados no peito e três lâminas girando devagar na frente, que travam em cruz quando enche
STYLE.TresLaminas = {
	pose = function(t, k)
		return D(20, 14, V(-10 - 6 * k, 0, 0), V(10, 0, 0), V(76 + shake(t, k, 2.2), 52, 0), 64)
	end,
	make = function(h)
		local green = h.c
		local blades = group(h, 3, named("Lamina"), V(1.5, 1.5, 2.3), function(i) return if i == 2 then h.hot else green end, false, function(i, t, k)
			local turn = i / 3 * TAU + (1 - ease(k)) * t * 5 + k * 0.5
			return h.root.CFrame * CF(0, 0.6, -2.4 - 0.5 * k) * ANG(0, 0, turn) * CF(0, 1.2 + 1.2 * k, 0) * ANG(rad(90), 0, 0), 0.6 + 0.6 * k
		end)
		return all(blades, every(0.09, function(_t, k) -- vento cortado na diagonal
			local p = h.root.Position + K.polar(rand(0, TAU), rand(2, 4.5), rand(-2, 3))
			Formas.thrust(p, (V(-0.7, 1, 0.2)).Unit, 2 + 3 * k, 0.12, if rand(0, 1) < 0.5 then h.hot else green, 0.18)
		end), every(0.4, function(_t, k)
			kit.cutLine(h.ground() + K.polar(rand(0, TAU), 2.5, 0.2), K.polar(rand(0, TAU), 1), 3 + 3 * k, 0.12, h.hot, 0.5)
		end))
	end,
}
-- LUFFY: o braço vai para trás e o punho incha como um balão, soltando vapor
STYLE.Punho = {
	pose = function(t, k)
		return P(16, 20, V(6, -56 - 8 * k, 0), V(-2, 50, 0), V(mix(10, 60, k) + shake(t, k, 3), -50, 60), 40, V(78, 10, -8), 20)
	end,
	make = function(h)
		local skin = rgb(234, 188, 152)
		local char = h.root.Parent
		local arm = char and (char:FindFirstChild("Right Arm") or char:FindFirstChild("RightHand"))
		if arm and arm:IsA("BasePart") then
			skin = arm.Color -- a cor da pele de quem está jogando
		end
		if h.awake then
			skin = skin:Lerp(WHITE, 0.55)
		end
		local center = h.root.Position
		local fist = group(h, 1, named("Punho"), V(1, 1, 1), flat(skin), true, function(_, t, k)
			local size = 0.8 + 1.9 * ease(k) + 0.08 * sin(t * 20) * k
			local hand = h.right()
			center = past(hand, size * 0.55)
			return CF(center) * hand.Rotation * ANG(rad(-90), 0, 0), size
		end)
		local steam = host(h, h.root.CFrame)
		local breath = kit.emitter(steam, TEX.smoke, WHITE, { Rate = 14, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(3, 8), SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, 6, 0), Size = kit.seq(0, 0.5, 1, 2), Transparency = kit.seq(0, 0.45, 1, 1), LightEmission = 0.4, RotSpeed = NumberRange.new(-60, 60) })
		return all(fist, function(_t, k) -- vapor branco saindo do punho
			steam.CFrame = CF(center)
			breath.Rate = 10 + 26 * k
		end, every(0.45, function(_t, k)
			kit.ring(CF(center) * ANG(rand(0, 3), rand(0, 3), 0), WHITE, 1, 2 + 2 * k, 0.3, 0.14)
			kit.dust(h.ground(), 2 + k, kit.soil(h.ground()).color)
		end))
	end,
}
-- SHINRA: agachado como um corredor; o fogo sai dos pés para trás e deixa o chão marcado
STYLE.Pes = {
	pose = function(t, k)
		return D(30, 26, V(-34 - 8 * k, 0, 0), V(30, 0, 0), V(-46 + shake(t, k, 2), 0, 26), 24)
	end,
	make = function(h)
		local fire, warm = rgb(255, 96, 24), rgb(255, 226, 140)
		local feet = { host(h, h.root.CFrame), host(h, h.root.CFrame) }
		local light = lamp(h, feet[1], fire, 22)
		local function foot(i: number): Vector3
			local side = if i == 1 then 0.6 else -0.6
			return V(0, 0, 0) + (h.root.CFrame * CF(side, 0, 0.5)).Position * V(1, 0, 1) + V(0, h.ground().Y + 0.3, 0)
		end
		return all(function(_t, k)
			for i, p in ipairs(feet) do
				p.CFrame = CF(foot(i))
			end
			light.Brightness = 0.8 + 2.4 * k
		end, every(0.08, function(_t, k)
			local back = -h.root.CFrame.LookVector
			for i = 1, 2 do
				kit.tongue(foot(i) + back * rand(0, 1.5), 1.8 + 2.4 * k, (back + K.side(back) * rand(-0.5, 0.5)) * (3 + 6 * k), fire, warm, 1 + 0.8 * k, 0.26)
			end
		end), every(0.3, function(_t, k)
			kit.scorch(foot(1) - h.root.CFrame.LookVector * 2, 1.4 + k, 1.6)
			kit.groundRing(h.ground(), fire, 3 + 4 * k, 0.3, 0.3)
			kit.embers(h.ground(), warm, 5, 16, 10)
		end))
	end,
}
-- BENIMARU: braços abertos e baixos; a brasa sobe das mãos até os ombros e pinga metal quente
STYLE.Brasa = {
	pose = function(t, k)
		return D(10, 10, V(4 + 6 * k, 0, 0), V(-6, 0, 0), V(14 + shake(t, k, 1.4), 0, mix(30, 54, k)), 18, -30)
	end,
	make = function(h)
		local fire, warm = rgb(255, 74, 18), rgb(255, 208, 96)
		local hosts = { host(h, h.root.CFrame), host(h, h.root.CFrame) }
		local lights = { lamp(h, hosts[1], fire, 16), lamp(h, hosts[2], fire, 16) }
		local rows = 5
		local plates = group(h, rows * 2, named("Brasa"), V(1.14, 0.2, 1.14), function(i) return fire:Lerp(warm, (i % rows) / rows * 0.6) end, false, function(i, t, k)
			local hand = if i % 2 == 0 then h.right() else h.left()
			local row = floor((i - 1) / 2)
			local on = ease(k * 1.5 * rows - row * 1.1)
			return hand * CF(0, 0.1 + row * 0.38, 0), on * (1 + 0.04 * sin(t * 14 + row))
		end)
		return all(plates, function(_t, k)
			hosts[1].CFrame, hosts[2].CFrame = h.right(), h.left()
			lights[1].Brightness, lights[2].Brightness = 0.6 + 1.9 * k, 0.6 + 1.9 * k
		end, every(0.1, function(_t, k)
			for i = 1, 2 do
				local p = past(hosts[i].CFrame, 0.2)
				kit.tongue(p, 0.9 + 1.3 * k, V(rand(-0.6, 0.6), 0, rand(-0.6, 0.6)), fire, warm, 0.5 + 0.5 * k, 0.2)
				kit.sparks(p, warm, 2, 8)
			end
		end), every(0.4, function(_t, k)
			kit.fireRing(h.ground(), 2.6 + 2 * k, 5, 1.4 + 1.6 * k, fire, warm, 0.4)
		end))
	end,
}
-- GOKU: as duas mãos juntas do lado do corpo, a energia cresce entre elas e pontos de luz se ligam em volta como uma constelação
STYLE.Constelacao = {
	pose = function(t, k)
		return P(22, 16, V(-6, -48, 0), V(2, 46, 0), V(20 + shake(t, k, 1.8), -14, 10), 82, V(46, 62, 0), 44, { rw = V(-50, 0, 0), lw = V(-50, 0, 0) })
	end,
	make = function(h)
		local ball = orb(h, h.c, h.hot, 1.6)
		local core = host(h, h.root.CFrame)
		local flow = inflow(core, h.hot, 40, 5)
		local center = h.root.Position
		local dots: { Vector3 } = {}
		local stars = group(h, 7, named("Estrela"), V(0.5, 0.5, 0.5), flat(h.hot), false, function(i, t, k)
			local p = h.root.Position + K.polar(i / 7 * TAU + t * 0.9, 3.4 + (i % 3) * 0.5, sin(i * 2.1 + t) * 1.8)
			dots[i] = p
			return CF(p) * ANG(t * 2, t * 3 + i, 0), min(1, k * 7 - i + 1)
		end)
		return all(function(t, k)
			local size = 0.4 + 0.95 * k
			center = (h.right().Position + h.left().Position) / 2 - h.root.CFrame.LookVector * 0.1
			core.CFrame = CF(center)
			ball.move(CF(center) * ANG(t * 4, t * 6, 0), size)
			flow.Rate = 30 + 60 * k
		end, stars, every(0.14, function(t, k) -- a linha que liga as estrelas já acesas
			local lit = min(#dots, floor(k * 7) + 1)
			if lit >= 2 then
				local i = floor(t / 0.14) % (lit - 1) + 1
				K.wire({ dots[i], dots[i + 1] }, h.hot, 0.07, 0.3)
			end
		end), every(0.4, function(_t, k)
			kit.groundRing(h.ground(), h.c, 4 + 4 * k, 0.4, 0.3)
			kit.debris(h.ground(), 2.5, 2, 12, 0.6)
		end))
	end,
}
-- TANJIRO: a água sobe em fita, dando voltas no corpo até a mão erguida; no Despertar vira fogo do sol
STYLE.Agua = {
	pose = function(t, k)
		return P(14, 16, V(2, -30, 0), V(-6, 26, 0), V(mix(90, 150, k) + shake(t, k, 1.4), 0, 16), 24, V(60, 40, 0), 70)
	end,
	make = function(h)
		local deep, foam = if h.awake then rgb(255, 104, 30) else rgb(30, 110, 230), if h.awake then rgb(255, 224, 130) else rgb(206, 240, 255)
		local n = 26
		local function spot(u: number, t: number): Vector3 -- caminho da fita: do pé até a mão
			local a = u * 9 - t * 6
			local wide = 2.9 - 1.3 * u
			local up = h.ground() + V(0, 0.4 + u * 6, 0)
			return (V(h.root.Position.X, up.Y, h.root.Position.Z) + K.polar(a, wide)):Lerp(past(h.right(), 0.3), max(0, u - 0.75) * 4)
		end
		local ribbon = group(h, n, named("Gota"), V(1, 1, 1), function(i) return if i % 3 == 0 then foam else deep end, false, function(i, t, k)
			local u = i / n * min(1, 0.2 + k)
			local p = spot(u, t)
			local ahead = spot(u + 0.02, t) - p
			return K.aim(p, if ahead.Magnitude > 0.01 then ahead else V(0, 1, 0)), 0.75 + 0.35 * sin(t * 9 + i)
		end)
		local fish = group(h, if h.awake then 0 else 2, named("Carpa"), V(0.8, 0.8, 0.8), flat(foam), false, function(i, t, k)
			local u = (t * 0.45 + i / 2) % 1 * min(1, 0.2 + k)
			local p = spot(u, t) + V(0, 0.5, 0)
			return K.aim(p, spot(u + 0.03, t) + V(0, 0.5, 0) - p + V(0, 0.01, 0)), 0.5 + 0.4 * k
		end)
		return all(ribbon, fish, every(0.18, function(_t, k)
			kit.sparks(past(h.right(), 0.4), foam, 3, 10)
			kit.groundRing(h.ground(), foam, 2.5 + 2.5 * k, 0.4, 0.25)
		end))
	end,
}
-- SUKUNA: a mão aberta na frente do rosto; riscos finos cortam o ar em volta dela, cada vez mais
STYLE.Cortes = {
	pose = function(t, k)
		return P(6, 8, V(6, 20, 0), V(-10, -14, 0), V(98 + shake(t, k, 1.2), 26, 6), 70, V(-14, 0, -26), 50)
	end,
	make = function(h)
		local core = host(h, h.root.CFrame)
		local light = lamp(h, core, h.c, 16)
		return all(function(_t, k)
			core.CFrame = CF(past(h.right(), 0.9))
			light.Brightness = 0.6 + 1.5 * k
		end, every(0.05, function(_t, k)
			local p = core.Position + kit.randomDir() * rand(0, 1 + 2.4 * k)
			local long = rand(1.6, 3) + 2.6 * k
			local dir = (V(rand(-1, 1), rand(-1, 1), rand(-0.4, 0.4)) + V(0.01, 0, 0)).Unit
			for i = 0, 1 do -- o risco preto com a beira vermelha
				local w = if i == 0 then 0.13 else 0.05
				local cut = kit.solid(Enum.PartType.Block, if i == 0 then Enum.Material.SmoothPlastic else Enum.Material.Neon, if i == 0 then BLACK else h.hot:Lerp(h.c, 0.5), V(w, w, 0.2), K.aim(p + V(0, i * 0.09, 0), dir), 0.24)
				kit.tween(cut, 0.07, { Size = V(w, w, long) })
				task.delay(0.1, kit.tween, cut, 0.12, { Size = V(0.02, 0.02, long * 1.2) })
			end
		end), every(0.35, function(_t, k)
			kit.cutLine(h.ground() + K.polar(rand(0, TAU), rand(1.5, 4), 0.2), K.polar(rand(0, TAU), 1), 3 + 4 * k, 0.14, h.c, 0.6)
		end))
	end,
}
-- a flecha: um braço segura o arco de fogo, o outro puxa a corda até o rosto
STYLE.Arco = {
	pose = function(t, k)
		return P(18, 22, V(2, -56, 0), V(0, 52, 0), V(90 + shake(t, k, 1.6), -24, 40), mix(40, 128, k), V(92, 54, 0), 2)
	end,
	make = function(h)
		local fire, warm = rgb(255, 84, 20), rgb(255, 220, 120)
		local grip = host(h, h.root.CFrame)
		local light = lamp(h, grip, fire, 22)
		local shaft = kit.solid(Enum.PartType.Block, Enum.Material.Neon, warm, V(0.2, 0.2, 1), h.root.CFrame, h.life)
		h.keep(shaft)
		local limbs = group(h, 14, named("Labareda"), V(0.7, 0.7, 0.7), function(i) return if i % 3 == 0 then warm else fire end, false, function(i, t, k)
			local u = (i - 7.5) / 6.5 -- curva do arco, de uma ponta à outra
			return grip.CFrame * CF(0, u * (2.2 + 1.2 * k), 1.5 * u * u) * ANG(rad(-60) * u, 0, 0), 0.7 + 0.3 * sin(t * 13 + i)
		end)
		return all(function(_t, k)
			local bow, pull = past(h.left(), 0.2), past(h.right(), 0.1)
			local dir = bow - pull
			grip.CFrame = K.aim(bow, if dir.Magnitude > 0.3 then dir else h.root.CFrame.LookVector)
			light.Brightness = 0.6 + 1.9 * k
			local long = max(1, dir.Magnitude + 1.6)
			shaft.Size = V(0.16 + 0.16 * k, 0.16 + 0.16 * k, long)
			shaft.CFrame = grip.CFrame * CF(0, 0, long / 2 - 1.6)
		end, limbs, every(0.12, function(_t, k)
			kit.tongue((grip.CFrame * CF(0, 0, -1.6)).Position, 0.8 + k, V(0, 0, 0), fire, warm, 0.4 + 0.4 * k, 0.2)
			kit.embers(grip.Position, warm, 2, 10, 6)
		end))
	end,
}
-- SUNG JINWOO: o chão escurece em poça e as sombras sobem dela em pontas, enquanto a mão puxa para cima
STYLE.Sombra = {
	pose = function(t, k)
		return P(8, 8, V(-10 + 14 * k, 10, 0), V(8 - 14 * k, -6, 0), V(mix(26, 74, k) + shake(t, k, 1.6), 0, 22), 26, V(-10, 0, -16), 24, { rw = V(50, 0, 0) })
	end,
	make = function(h)
		local pool = kit.solid(Enum.PartType.Cylinder, Enum.Material.Slate, rgb(8, 5, 16), V(0.12, 1, 1), h.root.CFrame, h.life)
		local rim = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, rgb(118, 62, 230), V(0.1, 1, 1), h.root.CFrame, h.life)
		h.keep(pool)
		h.keep(rim)
		local stakes = group(h, 14, function(i) return "Cristal" .. (i % 3 + 1) end, V(0.8, 2.6, 0.8), function(i) return if i % 4 == 0 then rgb(130, 76, 236) else rgb(20, 12, 34) end, true, function(i, t, k)
			local a, on = i * 2.4, ease(k * 1.6 - (i % 5) * 0.14)
			return CF(h.ground() + K.polar(a, 2.2 + (i % 4) * 0.8, (on - 1) * 3 + 0.12 * sin(t * 6 + i))) * ANG(sin(a) * 0.35, a, cos(a) * 0.35), on
		end)
		return all(function(t, k)
			local r = (2 + 3.6 * ease(k * 1.4)) * 2
			local foot = CF(h.ground()) * ANG(0, 0, rad(90))
			pool.Size, pool.CFrame = V(0.12, r, r), foot * CF(0.1, 0, 0)
			local wide = r + 0.35 + 0.15 * sin(t * 9)
			rim.Size, rim.CFrame = V(0.08, wide, wide), foot * CF(0.06, 0, 0)
		end, stakes, every(0.12, function(_t, k)
			kit.energy(h.ground() + K.polar(rand(0, TAU), rand(1, 4.5)), rgb(58, 26, 120), 2, 4, 0.8 + 0.6 * k, 7)
		end))
	end,
}

-- BIJUDAMA (Modo Rikudou): braços erguidos sustentando a esfera, que cresce até ficar enorme
STYLE.Bijudama = {
	pose = STYLE.Azul.pose,
	make = function(h)
		return VfxBijudama.hold(h.root, h.life, h.keep, "VendavalRikudouC")
	end,
}
-- a das Quatro Caudas: a mesma esfera, menor, na frente da boca; quem a sustenta são as caudas (QuatroCaudas)
STYLE.BijudamaCaudas = {
	pose = STYLE.Azul.pose,
	make = function(h)
		return VfxBijudama.hold(h.root, h.life, h.keep, "VendavalCaudasC")
	end,
}

--------------------------------------------------------------------------------
-- QUEM USA O QUÊ (o número é o Marca da ficha; por Id = golpe com efeito só dele)
--------------------------------------------------------------------------------
local BY_MARK: { [number]: string } = { "Rasengan", "Raios", "Lua", "TresLaminas", "Punho", "Pes", "Brasa", "Constelacao", "Agua", "Azul", "Cortes", "Sombra", "Raios", "Vento", "Brasa", "Rasengan" }
local BY_ID: { [string]: string } = {
	ParalaxeBaseX = "Vermelho", ParalaxeAltaX = "Vermelho", ParalaxeAltaC = "Roxo", ParalaxeAltaV = "Dominio",
	ArcoVoltaicoBaseX = "Fogo", ArcoVoltaicoBaseC = "RaiosDuplos", ArcoVoltaicoAltaZ = "LancaRaio", ArcoVoltaicoAltaX = "ChamaNegra", ArcoVoltaicoAltaC = "Costelas", ArcoVoltaicoAltaV = "Tempestade",
	RupturaBaseV = "Arco", RupturaAltaC = "Arco", VendavalRikudouC = "Bijudama", VendavalCaudasC = "BijudamaCaudas",
}

local SegurarPoder = {}
SegurarPoder.Styles = STYLE
SegurarPoder.storm = storm -- a mão de raios também acompanha o avanço (LutasMarcas)

-- o efeito de segurar deste golpe; nil = o personagem não tem um próprio
function SegurarPoder.of(ability: any): (Style?, string?)
	local name = ability and (BY_ID[ability.Id] or (ability.Marca and BY_MARK[ability.Marca]))
	return if name then STYLE[name] else nil, name
end

-- as pontas das mãos do corpo: braço do R6 ou mão do R15
local function handOf(model: Model, root: BasePart, r6: string, r15: string, side: number): () -> CFrame
	local arm = model:FindFirstChild(r6)
	local long = 1
	if not arm or not arm:IsA("BasePart") then
		arm, long = model:FindFirstChild(r15), 0.2
	end
	return function()
		return if arm and arm:IsA("BasePart") and arm.Parent then K.limb(arm) * CF(0, -long, 0) else root.CFrame * CF(side * 1.5, -0.5, -1)
	end
end

-- começa o efeito preso em `model`; devolve o que chamar a cada quadro e o que chamar no fim
function SegurarPoder.start(style: Style, model: Model, root: BasePart, life: number, c: Color3, hot: Color3, awake: boolean, mine: boolean): (Tick, () -> ())
	local bag: { any } = {}
	local spot, seen = K.floor(root.Position), os.clock()
	local before = kit.folder()
	local tick = style.make({
		root = root, life = life, c = c, hot = hot, awake = awake, mine = mine,
		right = handOf(model, root, "Right Arm", "RightHand", 1), left = handOf(model, root, "Left Arm", "LeftHand", -1),
		ground = function() -- o raio para achar o chão é lançado no máximo dez vezes por segundo
			if os.clock() - seen > 0.1 then
				seen, spot = os.clock(), K.floor(root.Position)
			end
			return V(root.Position.X, spot.Y, root.Position.Z)
		end,
		keep = function(thing)
			table.insert(bag, thing)
		end,
	})
	local over = false
	return tick, function()
		if over or not before.Parent then
			return
		end
		over = true
		for _, thing in ipairs(bag) do
			if type(thing) == "function" then
				thing()
			else
				thing:Destroy()
			end
		end
	end
end

return SegurarPoder
