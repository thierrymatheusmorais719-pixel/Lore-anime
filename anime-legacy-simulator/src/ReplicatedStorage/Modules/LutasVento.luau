--!strict
-- LutasVento (ModuleScript) — ReplicatedStorage > Modules > LutasVento
-- O desenho dos golpes do Vendaval (Naruto): a esfera de vento na mão, o disco cortante, os clones e a multidão deles, e os dois golpes a mais
-- do Modo Rikudou. Desenho próprio do jogo: a esfera do Rasengan do arquivo do dono do jogo, disco de três foices, fumaça clara e esferas negras com anel.
-- Só no CLIENTE: dano, alcance e tempos ficam na ficha (PowerConfig) e no servidor (Combat.Elementos).

local K = require(script.Parent:WaitForChild("LutaKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Clones = require(script.Parent:WaitForChild("Clones"))
local VfxBijudama = require(script.Parent:WaitForChild("VfxBijudama"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local Movimento = require(script.Parent:WaitForChild("VfxMovimento"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local VfxDesenho = require(script.Parent:WaitForChild("VfxDesenho"))
local OrbeRachada = require(script.Parent:WaitForChild("OrbeRachada"))
local OrbeModelo = require(script.Parent:WaitForChild("OrbeModelo"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local rad, sin, cos = math.rad, math.sin, math.cos
local P = PosePoderes.P
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local BLUE, ICE, GOLD, INK, VIOLET = rgb(28, 128, 255), rgb(206, 244, 255), rgb(255, 196, 64), rgb(8, 6, 12), rgb(150, 70, 255)
type Look = { c: Color3, hot: Color3, line: Color3 }
local AIR: Look = { c = BLUE, hot = ICE, line = GOLD }

local LutasVento = {}

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
-- ESFERA DO RASENGAN: a do arquivo do dono do jogo (OrbeModelo). Devolve a função que a move a cada quadro. A de baixo é a reserva, para o
-- caso de o modelo não chegar: miolo branco, casca da cor e fitas esculpidas correndo em dois sentidos
local FAR = CF(0, -500, 0)
local function sphere(life: number, look: Look, bands: number): (at: Vector3, size: number) -> ()
	local ready = OrbeModelo.new("OrbeRasengan", FAR, 1, life, BLUE, bands <= 6)
	if ready then
		return function(at, size)
			ready.move(CF(at), size)
		end
	end
	local folder = kit.folder()
	local heart = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, Color3.new(1, 1, 1), V(0.1, 0.1, 0.1), FAR, life)
	local skin = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, look.c, V(0.1, 0.1, 0.1), FAR, life)
	skin.Transparency = 0.3
	heart.Parent, skin.Parent = folder, folder
	if bands > 6 then -- as pequenas, nas mãos dos clones, não acendem o chão
		kit.light(heart, look.c, 14, life, true)
	end
	local fast = VfxMalha.new("Redemoinho", FAR, V(0.1, 0.1, 0.1), { Color = look.hot, Life = life })
	local slow = if bands > 6 then VfxMalha.new("Redemoinho", FAR, V(0.1, 0.1, 0.1), { Color = look.c:Lerp(K.BLACK, 0.25), Life = life }) else nil
	local list = {}
	if not fast then -- sem a malha: folhas de luz
		for i = 1, K.many(bands) do
			list[i] = K.piece("Folha", FAR, V(0.05, 0.05, 0.05), if i % 3 == 0 then look.line else look.hot, life, false)
		end
	end
	return function(at, size)
		local now = os.clock()
		heart.Size, heart.CFrame = Vector3.one * size * (0.52 + 0.05 * sin(now * 30)), CF(at)
		skin.Size, skin.CFrame = Vector3.one * size * 0.94, CF(at)
		if fast then
			fast.move(CF(at) * ANG(0.5, 0, 0.35) * ANG(0, now * 19, 0), Vector3.one * size * 0.53)
		end
		if slow then
			slow.move(CF(at) * ANG(1.9, 0.6, 0) * ANG(0, -now * 13, 0), Vector3.one * size * 0.5)
		end
		for i, p in ipairs(list) do -- cada fita corre numa volta diferente, rente à casca
			p.move(CF(at) * ANG(i * 1.1, i * 2.4, 0) * ANG(0, now * (13 + i % 3 * 3), 0) * CF(0, 0, -size * 0.52) * ANG(0, rad(90), 0), V(size * 0.16, size * 0.5, size * 0.34))
		end
	end
end
-- DISCO: a esfera no meio, quatro lâminas compridas que afinam até a ponta e a espiral de vento entre elas, girando deitados
local function disc(life: number, look: Look, dark: boolean?): (cf: CFrame, size: number) -> ()
	local core = if dark then nil else sphere(life, look, 8)
	local blades: { { p: K.Piece, back: boolean } } = {}
	for arm = 1, 8 do -- cada lâmina: uma tinta escura por baixo e a clara por cima
		local back = arm <= 4
		local p = K.piece("Lamina", FAR, V(0.05, 0.05, 0.05), if back then look.c else look.hot, life, false)
		table.insert(blades, { p = p, back = back })
		if not back then
			local a, b = kit.at(p.part, V(0, 0, 0)), kit.at(p.part, V(0, 0, 0))
			local line = Instance.new("Trail")
			line.Attachment0, line.Attachment1, line.Lifetime = a, b, 0.07
			line.Color, line.LightEmission, line.LightInfluence, line.MinLength = ColorSequence.new(look.hot, look.c), 0.8, 0, 0.1
			line.Transparency = NumberSequence.new(0.45, 1)
			line.Parent = p.part
		end
	end
	local wind = VfxMalha.new("Vortice", FAR, V(0.1, 0.1, 0.1), { Color = look.c, Life = life, Alpha = 0.15 })
	local rim = VfxMalha.new("Onda", FAR, V(0.1, 0.1, 0.1), { Color = look.line, Life = life })
	return function(cf, size)
		local now = os.clock()
		if core then
			core(cf.Position, size * 0.34)
		end
		for i, one in ipairs(blades) do
			local long = size * (if one.back then 0.56 else 0.5)
			local wide = size * (if one.back then 0.62 else 0.36)
			one.p.move(cf * ANG(0, now * 24 + i * TAU / 4 - (if one.back then 0.12 else 0), 0) * CF(0, if one.back then -size * 0.012 else 0, -long * 0.52), V(wide, size * 0.16, long * 0.5))
			local tip, foot = one.p.part:FindFirstChildOfClass("Trail"), one.p.part.Size
			if tip and tip.Attachment0 and tip.Attachment1 then
				tip.Attachment0.Position, tip.Attachment1.Position = V(0, 0, -foot.Z * 0.48), V(0, 0, -foot.Z * 0.1)
			end
		end
		if wind then
			wind.move(cf * ANG(0, now * 15, 0), V(size * 0.42, size * 0.1, size * 0.42))
		end
		if rim then
			rim.move(cf * ANG(0, -now * 9, 0), V(size * 0.52, size * 0.05, size * 0.52))
		end
	end
end
-- segue `at` durante `life`
local function ride(life: number, fn: (t: number) -> ())
	task.spawn(Formas.animate, life, fn)
end
-- a palma de quem usa, com a pose do golpe
local function palm(s: K.Scene, name: string): () -> Vector3
	local arm = s.model and s.model:FindFirstChild(name)
	local x = if name == "Right Arm" then 1.2 else -1.2
	return function()
		if arm and arm:IsA("BasePart") and arm.Parent then
			return (K.limb(arm) * CF(0, -1.3, 0)).Position
		end
		return s.pos + s.dir * 2 + K.side(s.dir) * x
	end
end
-- ESTOURO DE VENTO: a esfera abre em espirais que saem na direção do golpe, a fumaça desenhada rola para fora e o chão racha
local function gust(at: Vector3, ground: Vector3, dir: Vector3, r: number, look: Look, big: boolean)
	local drawn = VfxDesenho.boom(at, look.c, r * (if big then 0.8 else 0.62), 0.42, look.hot, nil, "Espiral")
	local ball = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, Color3.new(1, 1, 1), Vector3.one * r * 0.4, CF(at), 0.3)
	ball.Transparency = 0.1
	kit.tween(ball, 0.2, { Size = Vector3.one * r * 0.95, Transparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	Formas.starburst(at, math.clamp(r * 0.15, 1, 3), look.c, 0.24)
	local lie = K.aim(at, dir) * ANG(rad(-90), 0, 0) -- o eixo das espirais aponta para onde o golpe vai
	for i = 1, if big then 3 else 2 do
		local k = i * 0.3
		if not VfxMalha.burst("Vortice", lie * CF(0, r * (k - 0.2), 0), { Color = if i == 2 then look.c else look.hot, Life = 0.34 + i * 0.07, From = V(0.25, 0.2, 0.25) * r, To = V(1.15 - k * 0.5, 0.5, 1.15 - k * 0.5) * r, Turn = 7 - i, Hold = 0.3 }) then
			Formas.swirl(lie * CF(0, (i - 1) * r * 0.25, 0), r * (0.5 + i * 0.16), 5, r * 0.05, if i % 2 == 0 then look.line else look.c, 0.36 + i * 0.05)
		end
	end
	if not drawn then
		Formas.windDome(at, r, if big then 14 else 8, math.clamp(r * 0.09, 0.4, 2), look.hot, 0.5)
	end
	kit.groundRing(ground + V(0, 0.3, 0), look.hot, r * 1.5, 0.45, if big then 2 else 1)
	kit.cracks(ground, r * 0.8, look.c, if big then 11 else 6, 1.6)
	kit.debris(ground, r * 0.35, if big then 12 else 5, 40, 1.1)
	kit.dust(ground, r, kit.soil(ground).color)
end
local function stand(p: Vector3): Vector3 -- a raiz de um corpo em pé neste ponto do chão
	return K.floor(p) + V(0, 3, 0)
end
local function face(from: Vector3, to: Vector3, back: Vector3): CFrame
	local d = (to - from) * K.FLAT
	return CFrame.lookAt(from, from + (if d.Magnitude > 0.1 then d.Unit else back))
end
local function ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- UM CLONE QUE ATACA: aparece em `from`, corre até perto de `goal`, bate em `at` segundos (soco, chute ou esfera) e some
local function striker(s: K.Scene, from: Vector3, goal: Vector3, at: number, kind: string, look: Look, i: number)
	local start, center = stand(from), stand(goal)
	local away = (start - center) * K.FLAT
	local stop = center + (if away.Magnitude > 0.1 then away.Unit else -s.dir) * 2.6
	local life = at + 0.34
	local air = kind == "chute" or kind == "mergulho"
	local ball = if kind == "esfera" or kind == "mergulho" then sphere(life, look, 5) else nil
	Clones.act(s.model, {
		life = life, quiet = i % 2 == 0,
		path = function(t)
			local now = t * life
			local k = math.clamp((now - 0.1) / math.max(0.05, at - 0.1), 0, 1)
			local p = start:Lerp(stop, k * k)
			local jump = if kind == "mergulho" then (1 - k) * 0 + sin(k * math.pi) * 9 elseif air then sin(k * math.pi) * 5 else math.abs(sin(now * 20)) * 0.25
			local body = face(p + V(0, jump, 0), center + V(0, 0, 0), s.dir)
			return body * ANG(rad(if k < 0.8 and not air then -26 else -10), 0, 0)
		end,
		pose = function(t)
			local now = t * life
			local k = ease((now - at + 0.12) / 0.12)
			if kind == "mergulho" then
				return Clones.Dive
			elseif now < at - 0.13 then
				return if ball then Clones.palm(0.5) else Clones.run(now * 20 + i)
			end
			return if ball then Clones.palm(1) elseif kind == "chute" then Clones.kick(k) else Clones.punch(k, i % 2 == 0)
		end,
		hand = ball and function(_t, right)
			ball(right.Position, 2.2)
		end or nil,
	})
end
local function tap(s: K.Scene, p: Vector3, r: number, i: number) -- o estalo de cada pancada
	Formas.starburst(p, r * 0.45, if i % 2 == 0 then s.c else GOLD, 0.16)
	Audio.play("Hit", 0.45, 0.95 + i % 4 * 0.08, if s.mine then nil else p)
end

--------------------------------------------------------------------------------
-- FORMA NORMAL
--------------------------------------------------------------------------------
local Draw: { [string]: K.Draw } = {}
LutasVento.Draw = Draw

-- RASENGAN NA CORRIDA: a esfera nasce na palma e vai junto com a mão enquanto a pessoa corre para onde quiser; estoura no primeiro alvo.
-- Quem decide a velocidade, o toque e o fim é o servidor (Combat.Elementos)
local RUN = "Rasengan" -- nome da pose, para encerrar só ela
local runs: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local THRUST = P(40, 38, V(-28, 46, 0), V(12, -40, 0), V(94, 0, 0), 0, V(-50, 0, -34), 26, { ahead = 0.7 })
local function carryPose(t: number, cast: number, high: boolean): any
	if t < cast then -- a esquerda gira em volta da palma direita, formando a esfera
		local k = ease(t / (cast * 0.7))
		return P(8 + 16 * k, 16, V(-14 * k, -22 * k, 0), V(8 * k, 18 * k, 0), V(48 * k, 14 * k, 8), 62 * k, V(62 * k + sin(t * 40) * 10, 40 * k, 0), 60 * k)
	end
	local u = (t - cast) * 12.5
	if high then -- a esfera grande vai erguida acima da cabeça
		return P(16, 14, V(-20 + 2 * sin(u), -8 + 4 * sin(u * 0.5), 0), V(16, 6, 0), V(168 + 3 * sin(u), 0, 8), 6, V(30 * sin(u), 0, -22), 60)
	end
	-- correndo: corpo para a frente, a mão da esfera aberta para trás e para o lado
	return P(18, 14, V(-32 + 2 * sin(u), -10 + 5 * sin(u * 0.5), 0), V(28, 8, 0), V(-30 + 4 * sin(u), 0, 40), 24, V(26 * sin(u), 0, -16), 62)
end
local function carry(look: Look, size: number, bands: number): K.Draw
	return function(s)
		local model = s.model
		if not model then
			return
		end
		local serial = (runs[model] or 0) + 1
		runs[model] = serial
		if type(s.more) == "string" then
			HeroMoves.stop(model, RUN)
			if s.more == "bate" then
				local r = if type(s.time) == "number" then s.time else s.ability.Size
				local ground = K.floor(s.pos)
				HeroMoves.play(model, function() return THRUST end, 0.55, true)
				Audio.play("RasenganGolpe", 1, 1, if s.mine then nil else s.pos)
				Audio.play("Impact", 0.7, 0.85, if s.mine then nil else s.pos)
				local move = sphere(0.34, look, bands)
				ride(0.32, function(t) -- entra no alvo, incha e só então abre
					move(s.pos + s.dir * r * 0.35 * t, size * (1 + 1.2 * ease(t)))
				end)
				task.wait(0.12)
				gust(s.pos, ground, s.dir, r, look, size > 4)
				Formas.thrust(s.pos, s.dir, r * 2.2, r * 0.3, look.hot, 0.34)
				if size > 4 then
					Formas.crater(ground, r * 0.4, look.c, 5)
				end
				K.hit(s, if size > 4 then 1.6 else 1.2, s.pos)
			end
			return
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local cast = if type(s.time) == "number" then s.time else s.ability.CastTime
		local life = cast + (if type(s.more) == "number" then s.more else 5)
		local base: any = PowerConfig.ability("Vendaval", s.ability.Id)
		local full = size * math.clamp(s.ability.Size / (if base then base.Size else s.ability.Size), 1, 2) -- carregada: esfera maior
		HeroMoves.play(model, function(t)
			return carryPose(t, cast, size > 4)
		end, life + 0.3, false, RUN)
		local host = kit.anchor(root.CFrame, life + 0.5)
		local hush, sings = Audio.loop("Rasengan", host, if s.mine then 0.8 else 0.55)
		local move, at = sphere(life + 0.3, look, bands), palm(s, "Right Arm")
		local high = size > 4
		local start, due, ghost, gone = os.clock(), 0, 0, false
		while runs[model] == serial and root.Parent and os.clock() - start < life do
			local t = os.clock() - start
			local grown = full * (0.12 + 0.88 * ease(t / cast))
			local hand = at()
			local away = (hand - root.Position).Unit * grown * 0.36 -- maior que a mão: fica encostada nela, fora do corpo
			local p = hand + (if high then away:Lerp(UP * grown * 0.5, ease((t - cast * 0.5) / (cast * 0.5))) else away)
			host.CFrame = CF(p)
			move(p, grown * (1 + 0.03 * sin(t * 44)))
			if t >= cast and not gone then
				gone = true
				local foot = K.floor(root.Position)
				kit.dust(foot, 5, kit.soil(foot).color)
				kit.groundRing(foot + V(0, 0.3, 0), look.hot, 8, 0.4, 0.7)
				Audio.play("Dash", 0.7, 0.9, if s.mine then nil else p)
			end
			if t >= due then
				due = t + 0.12
				local low = K.floor(p)
				if p.Y - low.Y < full + 4 then -- o vento da esfera risca o chão
					kit.cutLine(low + V(0, 0.2, 0), root.CFrame.LookVector, full * 1.6, 0.24, look.hot, 0.5)
				end
				Formas.swirl(CF(p) * ANG(rand(0, TAU), rand(0, TAU), 0), full * 0.8, 3, full * 0.05, look.hot, 0.2)
				if not sings() then -- reserva enquanto o som não carrega
					Audio.play("Vento", 0.3, 1.5, if s.mine then nil else p)
				end
			end
			if gone and t >= ghost and root.AssemblyLinearVelocity.Magnitude > 8 then
				ghost = t + 0.2
				Movimento.afterimage(model, look.c, 0.3)
				kit.dust(K.floor(root.Position), 3, kit.soil(root.Position).color)
			end
			task.wait()
		end
		hush()
		move(V(0, -500, 0), 0.05)
		if runs[model] == serial then
			HeroMoves.stop(model, RUN)
		end
	end
end
Draw.VendavalBaseZ = carry(AIR, 2.7, 9)

-- JUTSU CLONES DAS SOMBRAS: um clone por golpe, cada um vindo de um lado; o último chega pelo alto
Draw.VendavalBaseX = K.burst({
	cast = function(s, ground, radius, time)
		local a = s.ability
		Audio.play("Dash", 0.6, 0.9, if s.mine then nil else s.pos)
		for i = 1, Clones.room(a.Hits) do
			local last = i == a.Hits
			local turn = (i - (a.Hits + 1) / 2) * 1.15
			local out = K.aim(Vector3.zero, -s.dir) * ANG(0, turn, 0)
			striker(s, ground + out.LookVector * radius * 0.95, ground, time + (i - 1) * a.Interval, if last then "chute" elseif i % 2 == 0 then "chute" else "soco", AIR, i)
		end
	end,
	hit = function(s, ground, _radius, i)
		tap(s, ground + V(rand(-1, 1), 2.4 + i * 0.3, rand(-1, 1)), 1.6, i)
	end,
	finish = function(s, ground, radius)
		kit.groundRing(ground + V(0, 0.3, 0), s.hot, radius, 0.4, 1)
		kit.cracks(ground, radius * 0.6, s.c, 6, 1.4)
		kit.dust(ground, radius * 0.7, kit.soil(ground).color)
	end,
})

-- o disco: cresce acima da mão erguida, voa deitado e abre uma cúpula de cortes que dura todos os cortes do servidor
local function shuriken(look: Look, scale: number, dark: boolean): K.Draw
	local function shell(life: number): (at: Vector3, size: number) -> ()
		if not dark then
			return function() end
		end
		local orb: OrbeRachada.Orbe?, over = nil, false
		task.delay(life, function()
			over = true
			if orb then
				orb.destroy()
				orb = nil
			end
		end)
		task.spawn(function() -- na primeira vez a malha pode demorar: o golpe não espera por ela
			local made = OrbeRachada.new(kit.folder())
			if over then
				made.destroy()
			else
				orb = made
			end
		end)
		return function(at, size)
			if orb then
				orb.set(at, size, Vector3.zero)
			end
		end
	end
	return K.orb({
		hold = function(s, _spot, time)
			local hand = palm(s, "Right Arm")
			local move, core = disc(time + 0.1, look, dark), shell(time + 0.1)
			Audio.play("Vento", 0.7, if dark then 0.7 else 1.1, if s.mine then nil else s.pos)
			ride(time + 0.08, function(t)
				local size = scale * (0.12 + 0.88 * ease(t * 1.25))
				local at = hand():Lerp(s.pos + V(0, 3.4 + size * 0.16, 0), ease(t * 2))
				move(CF(at) * ANG(rad(6) * sin(t * 9), 0, rad(6) * cos(t * 9)), size)
				core(at, size * 0.36)
			end)
			local ground = K.floor(s.pos)
			for i = 1, 3 do
				task.delay(time * i / 4, kit.groundRing, ground + V(0, 0.3, 0), if i % 2 == 0 then look.hot else look.c, scale * (0.5 + i * 0.2), 0.35, 1)
			end
			kit.dust(ground, scale * 0.6, kit.soil(ground).color)
		end,
		fly = function(s, along, time)
			local move, core = disc(time + 0.05, look, dark), shell(time + 0.05)
			Audio.play("Vento", 0.8, 1.4, s.pos)
			local n = 0
			ride(time, function(t)
				local here = along(t)
				move(here * ANG(rad(9), 0, rad(8)), scale)
				core(here.Position, scale * 0.36)
				if t * 6 > n then -- o vento risca o chão por onde ele passa
					n += 1
					kit.dust(K.floor(here.Position), scale * 0.4, kit.soil(here.Position).color)
				end
			end)
		end,
		boom = function(s, goal, ground, radius)
			local a: any = s.ability
			local total = 0.15 + (a.Cortes or 0) * a.Interval
			local mid = ground + UP * radius * 0.35
			Audio.play("Blast", 0.9, if dark then 0.7 else 1.1, goal)
			gust(mid, ground, s.dir, radius, look, true)
			local cage = {} -- a cúpula onde o vento corta: fitas soltas girando em sentidos contrários, sem bolha
			for i, color in ipairs({ look.c, look.hot, look.line }) do
				cage[i] = VfxMalha.new(if i == 1 and radius < 14 then "Rede" else "Redemoinho", CF(mid), Vector3.one, { Color = color, Life = total + 0.5 })
			end
			ride(total + 0.35, function(t)
				local open = K.out(math.min(1, t * 4)) * (if t > 0.7 then math.max(0.01, 1 - ((t - 0.7) / 0.3) ^ 2) else 1)
				for i, one in pairs(cage) do
					one.move(CF(mid) * ANG(i * 0.8, 0, i * 0.5) * ANG(0, (if i == 2 then 26 else -17 - i) * t * total, 0), V(1, 0.8, 1) * radius * (1.04 - i * 0.06) * open)
				end
			end)
			local move, core = disc(total + 0.2, look, dark), shell(total + 0.2)
			ride(total + 0.18, function(t)
				move(CF(mid) * ANG(t * 2, 0, rad(12)), radius * (if dark then 1.25 else 1.5) * math.min(1, 0.4 + t * 4) * (if t > 0.8 then (1 - t) / 0.2 + 0.01 else 1))
				core(mid, radius * 0.5 * math.max(0.02, 1 - t * t))
			end)
			for i = 1, a.Cortes or 0 do
				task.delay(i * a.Interval, function()
					local cut = CF(mid) * ANG(rand(-0.9, 0.9), rand(0, TAU), rand(-0.9, 0.9))
					kit.slash(cut, if i % 2 == 0 then look.hot else look.line, radius * 0.95, radius * 0.12, 0.22)
					Formas.swirl(CF(ground + V(0, 1.5 + i * radius * 0.1, 0)), radius * 0.9, 5, radius * 0.05, look.hot, 0.3)
				end)
			end
			task.wait(total)
			if dark then
				VfxBijudama.glare(ground, radius, 0.45)
				Formas.thrust(ground, UP, radius * 3, radius * 0.4, look.c, 0.7)
			end
			kit.groundRing(ground + V(0, 0.4, 0), look.hot, radius * 1.8, 0.6, 2.4)
			Formas.crater(ground, radius * 0.4, look.c, 6)
			kit.debris(ground, radius * 0.5, 14, 60, 1.6)
			kit.dust(ground, radius * 1.3, kit.soil(ground).color)
		end,
	})
end
Draw.VendavalBaseC = shuriken(AIR, 9, false)

-- JUTSU MULTICLONES DAS SOMBRAS: a roda se enche de clones, todos em guarda, e eles atacam em ondas até a última, que cai do alto
Draw.VendavalBaseV = K.burst({
	power = 1.4,
	cast = function(s, ground, radius, time)
		local a = s.ability
		Audio.play("Dash", 0.8, 0.7, if s.mine then nil else s.pos)
		local n = Clones.room(16)
		for i = 1, n do
			local wait = i / n * time * 0.6
			task.delay(wait, function()
				local ang = i * 2.399
				local from = ground + K.polar(ang, radius * (0.62 + 0.36 * (i % 3) / 2))
				local beat = 1 + (i * 7) % a.Hits -- em qual golpe ele bate
				local spread = K.polar(ang + 2, radius * 0.16 * (i % 3))
				striker(s, from, ground + spread, time - wait + (beat - 1) * a.Interval, if beat >= a.Hits - 1 then "mergulho" elseif i % 3 == 0 then "chute" else "soco", AIR, i)
			end)
		end
	end,
	hit = function(s, ground, radius, i)
		tap(s, ground + K.polar(i * 2.4, radius * 0.2, 2.6), 2.2, i)
		if i % 3 == 0 then
			kit.groundRing(ground + V(0, 0.3, 0), s.hot, radius * 0.7, 0.3, 1)
			kit.debris(ground, radius * 0.2, 4, 30, 0.8)
		end
	end,
	finish = function(s, ground, radius)
		gust(ground + V(0, 3, 0), ground, s.dir, radius * 0.8, AIR, true)
		Clones.puff(ground + V(0, 3, 0), radius * 0.4)
	end,
})

-- JUTSU DE SUBSTITUIÇÃO: quem leva o golpe é um tronco com a cor da roupa; o de verdade volta batendo
local function log(at: CFrame, look: Color3)
	local cf = at * CF(0, -0.4, 0)
	local wood = kit.solid(Enum.PartType.Cylinder, Enum.Material.Wood, rgb(132, 88, 52), V(4.4, 1.9, 1.9), cf * ANG(0, 0, rad(90)), 1.3)
	local band = kit.solid(Enum.PartType.Cylinder, Enum.Material.Fabric, look, V(0.6, 2.05, 2.05), cf, 1.3)
	ride(1.25, function(t)
		local fall = cf * CF(0, 1.6 * sin(math.min(1, t * 2) * math.pi) - 1.7 * math.min(1, t * 2), 0) * ANG(rad(86) * math.min(1, t * 2), 0, 0)
		wood.CFrame, band.CFrame = fall * ANG(0, 0, rad(90)), fall * ANG(0, 0, rad(90)) * CF(1, 0, 0)
	end)
end
local LEAFY = { mesh = "Folha", n = 7, size = 0.7, color = function(i: number): Color3 return if i % 3 == 0 then GOLD else ICE end, at = function(i: number, n: number, _t: number, clock: number)
	return ANG(0, clock * 3.4 + i / n * TAU, 0) * CF(3.2, sin(clock * 3 + i) * 1.2, 0) * ANG(rad(24), clock, 0)
end }
Draw.VendavalBaseF = K.guard({
	ring = { LEAFY },
	broken = function(s, ground, radius)
		Clones.puff(s.pos, 5)
		log(CFrame.lookAt(s.pos, s.pos + s.dir), GOLD)
		Audio.play("Dash", 0.7, 1.2, if s.mine then nil else s.pos)
		gust(s.pos, ground, s.dir, radius * 0.7, AIR, false)
		K.loose(s.pos, { mesh = "Folha", n = 9, size = 0.6, spread = radius * 0.5, up = 6, life = 1.2, color = rgb(120, 190, 96), float = true, drop = 5 })
	end,
})

--------------------------------------------------------------------------------
-- CHAKRA DESPERTO: as mesmas ideias, maiores e douradas
--------------------------------------------------------------------------------
local SUN: Look = { c = rgb(255, 140, 28), hot = rgb(255, 240, 180), line = BLUE }

-- RASENGAN GIGANTE: a esfera cresce acima da cabeça com um clone de cada lado sustentando
Draw.VendavalAltaZ = K.orb({
	hold = function(s, _spot, time)
		local move = sphere(time + 0.08, SUN, 14)
		ride(time + 0.06, function(t)
			local size = 1 + 7 * ease(t * 1.2)
			move(s.pos + V(0, 3.4 + size * 0.5, 0), size)
		end)
	end,
	fly = function(_s, along, time)
		local move = sphere(time + 0.03, SUN, 14)
		ride(time, function(t)
			move(along(t).Position + V(0, 1.4, 0), 8)
		end)
	end,
	boom = function(s, _goal, ground, radius)
		gust(ground + UP * radius * 0.3, ground, s.dir, radius, SUN, true)
		Formas.crater(ground, radius * 0.35, SUN.c, 5)
	end,
})

-- BARRAGEM DE CLONES: chutam de baixo para cima, um por golpe, e o último desce
Draw.VendavalAltaX = K.burst({
	cast = function(s, ground, radius, time)
		local a = s.ability
		for i = 1, Clones.room(a.Hits + 2) do
			local beat = math.min(i, a.Hits)
			striker(s, ground + K.polar(i * 2.399, radius * 0.95), ground, time + (beat - 1) * a.Interval, if i >= a.Hits then "mergulho" else "chute", SUN, i)
		end
	end,
	hit = function(s, ground, radius, i)
		tap(s, ground + V(0, 2 + i * 0.9, 0), 2, i)
		Formas.thrust(ground + V(0, 1, 0), UP, radius * 0.9, 1, SUN.c, 0.2)
	end,
	finish = function(s, ground, radius)
		gust(ground + V(0, 2, 0), ground, s.dir, radius * 0.9, SUN, false)
	end,
})

-- RASENGAN DUPLO: avança com uma esfera em cada mão e um clone correndo de cada lado
Draw.VendavalAltaC = K.dash({
	ghosts = SUN.c,
	ride = function(s, along, time)
		for _, name in ipairs({ "Right Arm", "Left Arm" }) do
			local x = if name == "Right Arm" then 1.5 else -1.5
			local move = sphere(time + 0.05, SUN, 7)
			ride(time, function(t)
				move((along(t) * CF(x, 0.4, -2.4)).Position, 2.8)
			end)
		end
		for i = 1, Clones.room(2) do
			local x = if i == 1 then 4.5 else -4.5
			local ball = sphere(time + 0.12, AIR, 4)
			Clones.act(s.model, { life = time + 0.1, path = function(t)
				return along(t) * CF(x * (1 - 0.4 * t), 0, 1.5) * ANG(rad(-24), 0, 0)
			end, pose = function()
				return Clones.palm(1)
			end, hand = function(_t, right)
				ball(right.Position, 2)
			end })
		end
	end,
	arrive = function(s, goal, ground)
		gust(goal, ground, s.dir, s.ability.Size * 1.1, SUN, true)
	end,
})

-- CHUVA DE RASENGANS: os clones pulam da roda para o céu e caem, cada um com uma esfera, um estouro por golpe
Draw.VendavalAltaV = K.burst({
	cast = function(s, ground, radius, time)
		local a = s.ability
		Audio.play("Dash", 0.8, 0.7, if s.mine then nil else s.pos)
		for i = 1, Clones.room(a.Hits + 4) do
			local beat = (i - 1) % a.Hits
			local at = time + beat * a.Interval
			local goal = stand(ground + K.polar(beat * 2.399, radius * 0.6 * math.sqrt((beat + 0.5) / a.Hits)) + K.polar(i, if i > a.Hits then 4 else 0))
			local from = stand(ground + K.polar(i * 2.399, radius * 0.5))
			local high = from:Lerp(goal, 0.5) + V(0, 17 + i % 3 * 4, 0)
			local ball = sphere(at + 0.05, if i % 2 == 0 then AIR else SUN, 6)
			Clones.act(s.model, { life = at, quiet = true, path = function(t)
				local up = 0.55 -- sobe devagar, para no alto e despenca
				local p = if t < up then from:Lerp(high, ease(t / up)) else high:Lerp(goal, ((t - up) / (1 - up)) ^ 2.4)
				return face(p, goal, s.dir) * ANG(rad(if t < up then 0 else -62), 0, 0)
			end, pose = function(t)
				return if t < 0.4 then Clones.Seal else Clones.Dive
			end, hand = function(t, right)
				ball(right.Position, 0.5 + 4.5 * ease((t - 0.3) * 2.4))
			end })
		end
	end,
	hit = function(s, ground, radius, i)
		local spot = K.floor(ground + K.polar((i - 1) * 2.399, radius * 0.6 * math.sqrt((i - 0.5) / s.ability.Hits)) + V(0, 3, 0))
		gust(spot + V(0, 2, 0), spot, UP, radius * 0.36, if i % 2 == 0 then AIR else SUN, false)
		Audio.play("Blast", 0.55, 1.2, spot)
	end,
	finish = function(s, ground, radius)
		gust(ground + V(0, 4, 0), ground, UP, radius * 0.9, SUN, true)
		Formas.crater(ground, radius * 0.4, SUN.c, 6)
	end,
})

-- REVIDE DOS CLONES: o golpe defendido estoura em clones que saem socando para todos os lados
Draw.VendavalAltaF = K.guard({
	ring = { LEAFY },
	broken = function(s, ground, radius)
		Clones.puff(s.pos, 5)
		for i = 1, Clones.room(6) do
			local out = K.polar(i / 6 * TAU, 1)
			local from = stand(ground)
			Clones.act(s.model, { life = 0.5, path = function(t)
				return CFrame.lookAt(from + out * (2 + radius * 0.6 * K.out(t)), from + out * 90) * ANG(rad(-16), 0, 0)
			end, pose = function(t)
				return Clones.punch(ease(t * 3), i % 2 == 0)
			end })
		end
		gust(s.pos, ground, UP, radius * 0.6, SUN, false)
	end,
})

--------------------------------------------------------------------------------
-- MODO SÁBIO: a energia da natureza deixa tudo maior, com o dourado e o laranja da pintura dos olhos
--------------------------------------------------------------------------------
local WISE: Look = { c = rgb(40, 150, 255), hot = rgb(255, 246, 210), line = rgb(255, 150, 40) }
local AMBER, OIL = rgb(255, 170, 60), rgb(196, 128, 34)

-- GRANDE RASENGAN SÁBIO: a corrida com uma esfera do tamanho do corpo
Draw.VendavalSenninZ = carry(WISE, 6.5, 14)

-- PUNHO DO SAPO: o soco para no ar; quem bate é o punho de energia em volta dele, que ninguém vê chegar
local function toadFist(s: K.Scene, center: Vector3, i: number, big: boolean)
	local side = K.side(s.dir)
	local x = if i % 2 == 0 then 1 else -1
	local from = s.pos + side * x * 2.4 + V(0, 0.4, 0) - s.dir
	local goal = center + side * x * (if big then 0 else 1.6) + V(0, 2.6 + i % 3 * 0.7, 0)
	local size = if big then 5.5 else 3
	K.swarm({ n = 1, mesh = "Punho", size = size, color = AMBER, alpha = 0.12, life = 0.36, fade = 0.55, scale = function(t) return 0.5 + 0.6 * K.out(t) end, at = function(_i, t)
		return K.aim(from:Lerp(goal, K.out(t)), goal - from)
	end })
	Formas.windDome(goal, size * 1.1, 6, size * 0.08, WISE.hot, 0.28) -- o ar empurrado
	Formas.starburst(goal + s.dir * size * 0.6, size * 0.2, AMBER, 0.16)
	if big then
		Formas.thrust(goal, s.dir, size * 2.6, size * 0.3, WISE.hot, 0.22)
	end
end
Draw.VendavalSenninX = K.burst({
	cast = function(s, _ground, _radius, time)
		Audio.play("Energia", 0.5, 1.3, if s.mine then nil else s.pos)
		K.swarm({ n = K.many(12), mesh = "Gota", size = 0.45, color = AMBER, life = time + 0.05, at = function(i, t)
			return CF(s.pos) * ANG(i * 1.9, i * 2.4 + t * 5, 0) * CF(0, 0, 1 + 6 * (1 - t))
		end })
	end,
	hit = function(s, ground, _radius, i)
		local last = i == s.ability.Hits
		toadFist(s, ground, i, last)
		Audio.play(if last then "Peso" else "Hit", 0.6, 0.8 + i % 3 * 0.07, if s.mine then nil else ground)
	end,
	finish = function(s, ground, radius)
		kit.groundRing(ground + V(0, 0.3, 0), WISE.hot, radius * 1.3, 0.4, 1.5)
		kit.cracks(ground, radius * 0.9, AMBER, 8, 1.8)
		kit.debris(ground, radius * 0.4, 8, 42, 1.1)
		kit.dust(ground, radius, kit.soil(ground).color)
	end,
})

-- RASEN SHURIKEN SÁBIO: o disco mais largo de todos, azul e dourado
Draw.VendavalSenninC = shuriken(WISE, 15, false)

-- ÓLEO, VENTO E FOGO: o óleo se espalha pelo chão, o vento passa por cima e o fogo toma tudo
Draw.VendavalSenninV = K.cone({
	cast = function(s, time)
		local a = s.ability
		local mouth = s.pos + V(0, 1.6, 0) + s.dir * 1.2
		Audio.play("Vento", 0.7, 0.8, if s.mine then nil else s.pos)
		local n = K.many(26)
		K.swarm({ n = n, mesh = "Gota", size = function() return rand(0.9, 1.7) end, matte = true, color = OIL, life = time, scale = function() return 1 end, at = function(i, t)
			local now = math.clamp(t * 1.5 - i / n * 0.5, 0, 1)
			local turn = (i * 0.618 % 1 - 0.5) * rad(a.Size) * 0.9
			local out = (K.aim(V(0, 0, 0), s.dir) * ANG(0, turn, 0)).LookVector
			local far = a.Range * (0.25 + 0.65 * (i * 0.377 % 1))
			local p = mouth + out * far * now
			return K.aim(p + V(0, sin(now * math.pi) * 7 - (mouth.Y - K.floor(s.pos).Y) * now, 0), out + V(0, 1 - 2 * now, 0))
		end })
		task.delay(time * 0.5, function() -- as poças brilhando no chão
			for i = 1, 7 do
				local out = (K.aim(V(0, 0, 0), s.dir) * ANG(0, (i % 3 - 1) * rad(a.Size) * 0.3, 0)).LookVector
				local g = K.floor(s.pos + out * a.Range * i / 8)
				local pool = kit.solid(Enum.PartType.Cylinder, Enum.Material.Glass, OIL, V(0.12, 1, 1), CF(g + V(0, 0.08, 0)) * ANG(0, 0, rad(90)), 1.6)
				kit.tween(pool, 0.3, { Size = V(0.12, 5 + i * 1.3, 5 + i * 1.3) })
			end
		end)
	end,
	blow = function(s, mouth, open)
		local a = s.ability
		Audio.play("Fogo", 1, 0.75, if s.mine then nil else mouth)
		Audio.play("Blast", 0.7, 0.9, if s.mine then nil else mouth)
		for i = -2, 2 do -- o sopro do vento abre o caminho
			local out = (K.aim(V(0, 0, 0), s.dir) * ANG(0, open * i / 2.4, 0)).LookVector
			Formas.thrust(mouth, out, a.Range * 0.95, 2.6, WISE.hot, 0.35)
			task.spawn(function()
				for j = 1, 5 do -- e o fogo corre por cima do óleo, cada vez mais alto
					task.wait(0.055)
					local far = a.Range * (j - 0.4) / 5
					local g = K.floor(mouth + out * far)
					kit.pack("Explosao", g + V(0, 1.5 + j * 1.2, 0), { Scale = 0.5 + j * 0.34, Color = rgb(255, 120, 30), Hot = rgb(255, 232, 150) })
					if j % 2 == 1 then
						kit.scorch(g, 3 + j, 6)
					end
				end
			end)
		end
		Formas.swirl(K.aim(mouth + s.dir * a.Range * 0.3, s.dir) * ANG(rad(-90), 0, 0), a.Range * 0.28, 6, 1.6, rgb(255, 170, 60), 0.6)
		task.wait(0.3)
		local mid = K.floor(mouth + s.dir * a.Range * 0.55)
		kit.embers(mid + V(0, 4, 0), rgb(255, 150, 50), 50, 40, -6)
		kit.light(kit.anchor(CF(mid + V(0, 8, 0)), 1.2), rgb(255, 140, 50), 50, 1)
		kit.dust(mid, a.Range * 0.4, kit.soil(mid).color)
	end,
})

-- CANTO DOS SAPOS: as ondas de som saem do corpo, uma por acerto, em anéis dourados e verdes
Draw.VendavalSenninF = K.burst({
	cast = function(s, ground, radius, time)
		Audio.play("RegentePortal", 0.6, 1.4, if s.mine then nil else s.pos)
		for i = 1, 3 do
			task.delay(time * i / 4, kit.groundRing, ground + V(0, 0.3, 0), AMBER, radius * 0.25 * i, 0.35, 0.8)
		end
	end,
	hit = function(s, ground, radius, i)
		local tint = if i % 2 == 0 then AMBER else rgb(120, 226, 120)
		Audio.play("Energia", 0.6, 0.6 + i % 2 * 0.22, if s.mine then nil else s.pos)
		Formas.windDome(s.pos, radius * 0.95, 10, 0.7, tint, 0.55)
		kit.groundRing(ground + V(0, 0.4, 0), tint, radius * 1.05, 0.55, 1.6)
		for j = 1, 3 do -- as cristas de cada onda, uma dentro da outra e cada vez mais altas
			task.delay(j * 0.06, kit.ring, CF(s.pos + V(0, j * 1.6 - 2, 0)), if j == 2 then WISE.hot else tint, radius * (1 - j * 0.12), radius * (0.95 - j * 0.12), 0.5, 0.25)
		end
	end,
	finish = function(_s, ground, radius)
		kit.dust(ground, radius * 0.6, kit.soil(ground).color)
	end,
})

--------------------------------------------------------------------------------
-- MODO RIKUDOU
--------------------------------------------------------------------------------
-- RASEN SHURIKEN BIJUDAMA: a esfera negra rachada no meio do disco, com foices de luz roxa e dourada
Draw.VendavalRikudouV = shuriken({ c = VIOLET, hot = rgb(255, 214, 110), line = rgb(255, 60, 90) }, 16, true)

-- MURALHA DAS ORBES: nove esferas negras de anel dourado correm em volta do corpo; ao quebrar, saem todas para fora
local function orbs(size: number): { K.Ring }
	local function place(i: number, n: number, _t: number, clock: number): CFrame
		return ANG(0, clock * 2.6 + i / n * TAU, 0) * CF(5.4, sin(clock * 2.2 + i * TAU / 3) * 2.2, 0)
	end
	return {
		{ mesh = "Esfera", n = 9, size = size, matte = true, color = function(): Color3 return INK end, at = place },
		{ mesh = "Anel", n = 9, size = V(0.09, size * 1.6, size * 1.6), color = function(): Color3 return GOLD end, at = function(i: number, n: number, t: number, clock: number)
			return place(i, n, t, clock) * ANG(sin(clock * 1.7 + i) * 0.5, 0, rad(66))
		end },
	}
end
Draw.VendavalRikudouF = K.guard({
	ring = orbs(1.5),
	start = function(s, ground)
		kit.groundRing(ground + V(0, 0.3, 0), GOLD, 9, 0.45, 1.4)
		Audio.play("Awaken", 0.5, 1.2, if s.mine then nil else s.pos)
	end,
	broken = function(s, ground, radius)
		K.swarm({ n = 9, mesh = "Esfera", size = 1.7, matte = true, color = INK, life = 0.42, trail = 1.2, glow = GOLD, scale = function(t) return 1 - 0.7 * t * t end, at = function(i, t)
			return CF(s.pos + K.polar(i / 9 * TAU, 4 + radius * 0.8 * K.out(t)))
		end })
		kit.groundRing(ground + V(0, 0.3, 0), GOLD, radius * 1.2, 0.5, 2)
		kit.cracks(ground, radius, GOLD, 9, 1.8)
		kit.debris(ground, radius * 0.4, 9, 44, 1.2)
		kit.dust(ground, radius, kit.soil(ground).color)
		Audio.play("Blast", 0.8, 0.9, s.pos)
	end,
})

return LutasVento
