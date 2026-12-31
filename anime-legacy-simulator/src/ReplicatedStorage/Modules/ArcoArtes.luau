--!strict
-- ArcoArtes (ModuleScript) — ReplicatedStorage > Modules > ArcoArtes
-- As cenas do ArcoVoltaico: a corrida com o Chidori na mão, a corrente no chão, o passo sombrio, o contra-golpe, a lança de raio, a gaiola e o
-- Kirin (VfxKirin); e a luta dele (clique): espada reta de saque com raio correndo no fio, chute giratório e a estocada final.
-- Só desenho e pose, no CLIENTE. Dano, alcance, velocidade da corrida e tempos são do servidor (Elementos) e da ficha (PowerConfig).

local K = require(script.Parent:WaitForChild("LutaKit"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local SegurarPoder = require(script.Parent:WaitForChild("SegurarPoder"))
local Movimento = require(script.Parent:WaitForChild("VfxMovimento"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local Espada = require(script.Parent:WaitForChild("Espada"))
local VfxKirin = require(script.Parent:WaitForChild("VfxKirin"))
local VfxFaisca = require(script.Parent:WaitForChild("VfxFaisca"))
local VfxDesenho = require(script.Parent:WaitForChild("VfxDesenho"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local P = PosePoderes.P
local rad, sin = math.rad, math.sin
local rgb = Color3.fromRGB
local WHITE, SKY, ELECTRIC, DEEP = Color3.new(1, 1, 1), rgb(150, 216, 255), rgb(44, 128, 255), rgb(26, 58, 190)

local ArcoArtes = {}
type Scene = K.Scene

local function rootOf(model: Model?): BasePart?
	local root = model and model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end
local function palm(s: Scene): Vector3
	local arm = s.model and (s.model:FindFirstChild("Right Arm") or s.model:FindFirstChild("RightHand"))
	return if arm and arm:IsA("BasePart") then (K.limb(arm) * CF(0, -arm.Size.Y / 2 - 0.4, 0)).Position else s.pos + s.dir * 2
end
local function from(s: Scene): Vector3?
	return if s.mine then nil else s.pos
end
local function hue(i: number): Color3
	return if i % 4 == 0 then SKY elseif i % 4 == 2 then DEEP else ELECTRIC
end
-- O ESTOURO do raio: pontas esculpidas em duas tintas (a azul-escura maior, por trás, faz o contorno) e a fumaça azul para onde o golpe vai
local function burst(p: Vector3, r: number, way: Vector3?)
	for i, look in ipairs({ { DEEP, 1 }, { ELECTRIC, 0.74 }, { SKY, 0.4 } } :: { { any } }) do
		VfxMalha.burst("Coroa", CF(p) * ANG(i * 0.7, 0, i * 0.4), { Color = look[1], Life = 0.36 - i * 0.03, From = V(1, 1, 1) * r * 0.2, To = V(1, 1, 1) * r * look[2], Turn = 0.4 })
	end
	VfxDesenho.boom(p, DEEP, r * 0.8, 0.42, ELECTRIC, nil, if way then "Jato" else "Anel", way)
end
local creep = VfxKirin.creep
-- poeira de verdade, macia e iluminada pelo sol: rente ao chão para todo lado ou, com `way`, soprada para onde o golpe vai
local function haze(ground: Vector3, r: number, n: number, way: Vector3?)
	local tint = kit.soil(ground).color:Lerp(WHITE, 0.25)
	local host = kit.anchor(if way then CFrame.lookAt(ground + V(0, 0.8, 0), ground + V(0, 0.8, 0) + way) else CF(ground + V(0, 0.8, 0)), 2)
	kit.emitter(kit.at(host), kit.TEX.smoke, tint, { Lifetime = NumberRange.new(0.6, 1.4), Speed = NumberRange.new(r * 0.6, r * 2.4), Drag = 3.6, EmissionDirection = Enum.NormalId.Front, SpreadAngle = if way then Vector2.new(24, 10) else Vector2.new(180, 8),
		Acceleration = V(0, 2.4, 0), Size = kit.seq(0, r * 0.12, 0.3, r * 0.4, 1, r * 0.75), Rotation = NumberRange.new(-180, 180), RotSpeed = NumberRange.new(-30, 30), Transparency = kit.seq(0, 0.5, 0.4, 0.75, 1, 1), LightEmission = 0, LightInfluence = 1 }):Emit(n)
end
-- o chão continua estalando por um instante depois do golpe
local function linger(center: Vector3, radius: number, n: number)
	task.spawn(function()
		for i = 1, n do
			task.wait(0.09)
			local p = K.floor(center + K.polar(rand(0, TAU), rand(0.5, radius), 2))
			kit.bolt(p, p + K.polar(rand(0, TAU), rand(1, 3.4), rand(0.6, 3.4) * (1 - i / (n + 2))), hue(i), 0.2, 0.14, 0)
		end
	end)
end

--------------------------------------------------------------------------------
-- CHIDORI: os raios juntam na mão, a pessoa corre com eles e o golpe estoura no primeiro alvo
--------------------------------------------------------------------------------
local RUN = "Chidori" -- nome da pose, para encerrar só ela
local runs: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local smooth = function(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function runPose(t: number, cast: number): any
	local shake = sin(t * 97) * 1.6
	if t < cast then -- agachado, a mão dos raios para baixo e a outra segurando o pulso
		local k = smooth(t / (cast * 0.6))
		return P(10 + 24 * k, 18, V(-36 * k, -16 * k, 0), V(26 * k, 12 * k, 0), V(26 * k + shake, 4 * k, 26 * k), 8, V(56 * k, 50 * k, 0), 40 * k)
	end
	local u = (t - cast) * 13 -- correndo: tronco quase deitado para a frente, os dois braços para trás e a mão dos raios rente ao chão
	return P(20, 16, V(-46 + 2 * sin(u), -9 + 4 * sin(u * 0.5), 0), V(40, 8, 0), V(-34 + shake, 0, 30), 6, V(-58 + 3 * sin(u), 0, -20), 10)
end
local THRUST = P(40, 38, V(-30, 48, 0), V(12, -40, 0), V(96, 0, 0), 0, V(-54, 0, -34), 26, { ahead = 0.7 })
local THRUST_END = P(34, 32, V(-22, 40, 0), V(8, -34, 0), V(92, 0, 0), 4, V(-44, 0, -28), 32, { ahead = 0.6 })

local function stab(s: Scene) -- a mão entra no alvo e a energia sai do outro lado
	local dir, pos = s.dir, s.pos
	local r = if type(s.time) == "number" then s.time else s.ability.Size
	local ground = K.floor(pos)
	HeroMoves.play(s.model, function(t)
		return if t < 0.34 then THRUST else THRUST_END
	end, 0.6, true)
	local soil = kit.soil(ground).color
	-- 1. o contato: o estalo abre na mão
	VfxFaisca.star(pos, r * 0.45, 0.12)
	kit.scorch(ground, r * 0.6, 4)
	kit.gash(ground + V(0, 0.1, 0), dir, r * 1.4, 1, soil:Lerp(K.BLACK, 0.5), ELECTRIC, DEEP, 2.2)
	-- 2. atravessa: os raios furam o alvo e saem do outro lado, com a poeira atrás deles
	task.delay(0.05, function()
		local heart = pos + dir * r * 0.35
		VfxFaisca.star(heart, r * 1.1, 0.3)
		VfxFaisca.star(heart, r * 0.6, 0.36)
		for i = 1, 8 do -- a coroa: descargas para todo lado, de tamanhos diferentes
			local a = i / 8 * TAU + rand(-0.25, 0.25)
			local side = dir:Cross(Vector3.yAxis)
			local way = (side * math.cos(a) + Vector3.yAxis * math.sin(a) + dir * rand(0.1, 0.7)).Unit
			VfxFaisca.bolt(heart, heart + way * r * (if i % 3 == 0 then 1.5 else rand(0.7, 1.1)), rand(0.8, 1.2), rand(0.2, 0.36))
		end
		kit.light(kit.anchor(CF(heart), 0.4), VfxFaisca.Blue.body, r * 4, 0.35)
		for i = 1, 6 do
			local way = (dir * 2.4 + kit.randomDir() * (if i == 1 then 0.1 else 1)).Unit
			local far = r * (if i == 1 then 2.6 else rand(1.2, 2.1))
			if not VfxFaisca.bolt(pos, pos + way * far, if i == 1 then 2 else rand(0.9, 1.4), if i == 1 then 0.44 else rand(0.24, 0.4)) then
				kit.bolt(pos, pos + way * far, hue(i), 0.5, 0.28, 1)
			end
		end
		kit.cracks(ground, r * 0.8, ELECTRIC, 8, 2.2)
		kit.debris(ground, r * 0.4, 7, 30, 0.8)
		haze(ground, r * 0.8, 12)
		haze(ground, r * 1.3, 10, dir)
	end)
	-- 3. sobra: a carga pula do alvo para o chão em volta
	task.spawn(function()
		for i = 1, 7 do
			task.wait(0.075)
			local way = K.polar(rand(0, TAU), r * rand(0.5, 1.1), 0)
			VfxFaisca.bolt(pos + dir * 1.5, K.floor(pos + way), 0.9, 0.16)
			if i % 3 == 0 then
				VfxFaisca.star(pos + dir * r * 0.12 * i + V(0, rand(-0.5, 1.5), 0), r * 0.3, 0.14)
			end
		end
	end)
	linger(ground, r, 12)
	Audio.play("ChidoriGolpe", 1, 1, from(s))
	Audio.play("Impact", 0.7, 0.9, from(s))
	K.hit(s, 1.5, pos)
end
local function chidori(s: Scene, _el: any)
	local model = s.model
	if not model then
		return
	end
	local serial = (runs[model] or 0) + 1
	runs[model] = serial
	if type(s.more) == "string" then
		HeroMoves.stop(model, RUN)
		if s.more == "bate" then
			stab(s)
		end
		return
	end
	local root = rootOf(model)
	if not root then
		return
	end
	local cast = if type(s.time) == "number" then s.time else s.ability.CastTime
	local life = cast + (if type(s.more) == "number" then s.more else 4)
	local big = math.clamp(s.ability.Size / 9, 1, 2) -- carregado: raios maiores
	local tick, clean = SegurarPoder.start(SegurarPoder.Styles.Raios :: any, model, root, life + 0.3, ELECTRIC, SKY, false, s.mine ~= nil)
	HeroMoves.play(model, function(t)
		return runPose(t, cast)
	end, life + 0.3, false, RUN)
	local start, due, ghost, launched = os.clock(), 0, 0, false
	local last = palm(s)
	local foot = K.floor(root.Position)
	while runs[model] == serial and root.Parent and os.clock() - start < life do
		local t = os.clock() - start
		tick(t, math.min(1, 0.35 + 0.4 * t / cast) * big)
		if t >= cast and not launched then -- a arrancada
			launched = true
			haze(foot, 5, 10)
			kit.cracks(foot, 5, ELECTRIC, 6, 1.6)
			kit.debris(foot, 2, 5, 20, 0.6)
			Audio.play("Dash", 0.8, 0.8, from(s))
			if s.mine then
				s.mine.punch(12, 0.5)
				s.mine.shake(0.5, 0.2)
			end
		end
		if t >= due then
			due = t + 0.055
			local now = palm(s)
			local moved = (now - last).Magnitude
			if launched and moved > 1.2 and moved < 14 then -- o caminho da mão fica riscado no ar e no chão
				local back = (last - now).Unit
				if not VfxFaisca.bolt(now, last + back * (2.5 + 2 * big) + kit.randomDir() * 0.8, 1.1 * big, 0.26) then
					kit.bolt(last, now, SKY, 0.36 * big, 0.3, 1)
				end
				foot = K.floor(root.Position)
				local low = K.floor(now) + V(0, 0.2, 0)
				kit.sparks(low, SKY, 4, 22)
				if t >= ghost then
					ghost = t + 0.16
					Movimento.afterimage(model, ELECTRIC, 0.32)
					VfxFaisca.bolt(now, low + back * rand(2, 5), 1 * big, 0.22)
					kit.scorch(low, 1.4, 2.2)
					kit.debris(low, 0.6, 2, 16, 0.4)
					haze(low, 2.4, 3)
				end
			end
			last = now
		end
		task.wait()
	end
	clean()
	if runs[model] == serial then
		HeroMoves.stop(model, RUN)
	end
end

--------------------------------------------------------------------------------
-- CORRENTE NO CHÃO: a palma bate no chão e a energia sai em volta, rente ao solo, em ondas
--------------------------------------------------------------------------------
local corrente = K.burst({
	cast = function(s, ground, radius, time)
		for i = 1, 8 do -- a energia do chão corre para a mão
			local a = i / 8 * TAU
			task.delay(time * 0.1 * (i % 4), function()
				local hand = palm(s)
				kit.bolt(K.floor(s.pos + K.polar(a, radius * 0.7, 1)) + V(0, 0.4, 0), hand, hue(i), 0.24, time * 0.6, 1)
			end)
		end
		kit.groundRing(ground, ELECTRIC, radius * 0.5, time, 0.4)
	end,
	hit = function(s, ground, radius, i)
		local turn = i * 0.37
		VfxMalha.burst("Coroa", CF(ground) * ANG(0, turn, 0), { Color = if i % 2 == 0 then ELECTRIC else DEEP, Life = 0.3, From = V(0.2, 0.2, 0.2) * radius, To = V(0.8, 0.5, 0.8) * radius, Turn = 0.6 })
		for k = 1, 8 do
			task.spawn(creep, s.pos, turn + k / 8 * TAU, radius * 1.1, 0.62, 3, 0.03)
		end
		for k = 1, 5 do -- lascas de raio que sobem do chão
			local p = K.floor(s.pos + K.polar(turn + k * 1.26, radius * rand(0.35, 0.95), 1))
			kit.bolt(p, p + V(rand(-1.4, 1.4), rand(4, 8.5), rand(-1.4, 1.4)), hue(k), 0.42, 0.22, 1)
			kit.sparks(p, SKY, 3, 22)
		end
		if i % 2 == 1 then
			kit.groundRing(ground, if i == 1 then SKY else ELECTRIC, radius * 1.1, 0.35, 0.6)
		end
		Audio.play("Raio", 0.55, 1.1 + i * 0.05, from(s))
	end,
	finish = function(s, ground, radius)
		kit.cracks(ground, radius * 0.8, ELECTRIC, 9, 2)
		kit.scorch(ground, radius * 0.6, 3)
		kit.dust(ground, radius * 0.7, kit.soil(ground).color)
		burst(ground + V(0, 1.5, 0), radius * 0.75)
		linger(s.pos, radius, 12)
	end,
})

--------------------------------------------------------------------------------
-- PASSO SOMBRIO: some numa mancha escura, risca o caminho e aparece do outro lado; um instante depois os cortes abrem
--------------------------------------------------------------------------------
local INK = rgb(20, 18, 34)
local function crescent(cf: CFrame, r: number, roll: number, color: Color3, width: number)
	kit.slash(cf * ANG(0, rad(90), 0) * ANG(rad(roll), 0, 0), color, r, width, 0.3)
end
local passo = K.blink({
	leave = function(s, ground)
		kit.puffs(s.pos - V(0, 1, 0), 2.4, 3, INK, INK, 8, 0.4)
		kit.dust(ground, 4, INK)
		Audio.play("Dash", 0.8, 1.3, from(s))
		Espada.swing(s.model, 0.7)
	end,
	between = function(s, a, b)
		local side = K.side(s.dir)
		for i = -1, 1 do
			kit.bolt(a + side * i * 0.8, b + side * i * 0.8 + V(0, i * 0.5, 0), if i == 0 then SKY else DEEP, if i == 0 then 0.5 else 0.3, 0.3, 2)
		end
		Formas.thrust(a, s.dir, (b - a).Magnitude, 1.2, SKY, 0.24)
	end,
	arrive = function(s, goal, ground)
		kit.sparks(ground, SKY, 10, 24)
		kit.dust(ground, 4, kit.soil(ground).color)
		task.wait(0.16) -- a pausa antes do corte aparecer
		local a, dist = s.pos, (goal - s.pos).Magnitude
		for i = 1, 5 do
			local face = K.aim(a + s.dir * dist * (i - 0.5) / 5 + V(0, 0.6, 0), s.dir)
			local roll = if i % 2 == 0 then 44 else -44
			VfxDesenho.slash(face * ANG(0, rad(90), 0) * ANG(rad(roll), 0, 0), INK:Lerp(DEEP, 0.35), 7, 2.2, 0.42, SKY)
			crescent(face, 5.6, roll + 9, ELECTRIC, 0.5)
			kit.sparks(face.Position, SKY, 5, 30)
			Audio.play("Lamina", 0.6, 1 + i * 0.06, from(s))
			task.wait(0.035)
		end
		local mid = K.floor(a + s.dir * dist * 0.5)
		burst(goal, 6, s.dir)
		kit.gash(K.floor(a + s.dir * 2) + V(0, 0.1, 0), s.dir, dist, 0.9, kit.soil(mid).color:Lerp(K.BLACK, 0.5), ELECTRIC, DEEP, 2)
		for k = 1, 6 do
			local p = K.floor(a + s.dir * dist * k / 6)
			kit.bolt(p, p + V(rand(-2, 2), rand(5, 10), rand(-2, 2)), hue(k), 0.5, 0.26, 1)
		end
		Audio.play("Raio", 0.8, 1.1, from(s))
		K.hit(s, 1.6, mid)
	end,
})

--------------------------------------------------------------------------------
-- CONTRA-GOLPE: em guarda, com a corrente passeando pelo corpo; ao ser tocado, saca e corta em roda
--------------------------------------------------------------------------------
local guards: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local function hold(s: Scene, time: number, step: number, draw: (root: BasePart, n: number) -> ())
	local model, root = s.model, rootOf(s.model)
	if not model or not root then
		return
	end
	local serial = (guards[model] or 0) + 1
	guards[model] = serial
	local start, n = os.clock(), 0
	while guards[model] == serial and root.Parent and os.clock() - start < time do
		n += 1
		draw(root, n)
		task.wait(step)
	end
end
local function release(s: Scene)
	if s.model then
		guards[s.model] = (guards[s.model] or 0) + 1
	end
end
local function wheel(p: Vector3, r: number) -- o corte em roda, em quatro meias-luas
	for i = 1, 4 do
		local face = CF(p) * ANG(0, i * TAU / 4, 0)
		VfxDesenho.slash(face * ANG(0, 0, rad(6)), if i % 2 == 0 then DEEP else ELECTRIC, r, r * 0.17, 0.36, SKY)
		if i % 2 == 0 then
			VfxDesenho.slash(face * ANG(0, 0, rad(-9)), ELECTRIC, r * 0.78, r * 0.05, 0.26, WHITE)
		end
	end
end
local function retorno(s: Scene, _el: any)
	if type(s.more) == "string" then
		release(s)
		if s.more == "quebra" then
			local r = if type(s.time) == "number" then s.time else s.ability.Size
			local ground = K.floor(s.pos)
			Espada.swing(s.model, 0.5)
			wheel(s.pos + V(0, 0.4, 0), r * 0.62)
			for k = 1, 10 do
				task.spawn(creep, s.pos, k / 10 * TAU, r, 0.55, 3, 0.03)
			end
			burst(s.pos, r * 0.4)
			kit.groundRing(ground, ELECTRIC, r, 0.4, 0.7)
			kit.dust(ground, r * 0.5, kit.soil(ground).color)
			Audio.play("Lamina", 0.9, 0.9, from(s))
			Audio.play("RetornoCorte", 1, 1, from(s))
			K.hit(s, 1.3)
		end
		return
	end
	local time = if type(s.more) == "number" then s.more else s.ability.Duration
	Espada.swing(s.model, 0.3)
	kit.groundRing(K.floor(s.pos), ELECTRIC, 5, 0.35, 0.4)
	Audio.play("Lamina", 0.5, 1.4, from(s))
	hold(s, time, 0.06, function(root, n)
		local p = root.Position
		local a = n * 1.9
		kit.bolt(p + K.polar(a, 1.3, rand(-2.4, 2)), p + K.polar(a + 1.4, 1.5, rand(-2.4, 2)), hue(n), 0.14, 0.12, 0)
		if n % 3 == 0 then -- um anel baixo de faíscas marca o alcance da guarda
			local low = K.floor(p) + V(0, 0.4, 0)
			kit.bolt(low + K.polar(a, 4), low + K.polar(a + 0.9, 4), SKY, 0.16, 0.16, 0)
		end
	end)
end

--------------------------------------------------------------------------------
-- LANÇA DE RAIO: a energia da mão se estica numa lâmina comprida, presa à palma, e se abre em galhos na ponta
--------------------------------------------------------------------------------
local lanca = K.lane({
	cast = function(s, _ground, _width, time)
		local model, root = s.model, rootOf(s.model)
		if model and root then
			local tick, clean = SegurarPoder.start(SegurarPoder.Styles.Raios :: any, model, root, time + 0.9, ELECTRIC, SKY, false, s.mine ~= nil)
			Formas.animate(time + 0.7, function(t)
				tick(t * (time + 0.7), 0.7)
			end)
			clean()
		end
	end,
	launch = function(s, along, width, time)
		local keep = 0.24
		local life = time + keep
		local layers = {}
		for i, l in ipairs({ { 0.5, SKY, 0 }, { 1.3, ELECTRIC, 0.35 }, { 2.3, DEEP, 0.6 } }) do -- miolo claro, corpo e o brilho em volta
			local rod = kit.solid(Enum.PartType.Block, Enum.Material.Neon, l[2] :: Color3, V(0.1, 0.1, 0.1), along(0), life + 0.2)
			rod.Transparency = l[3] :: number
			layers[i] = { rod = rod, w = l[1] :: number }
		end
		Audio.play("Raio", 0.9, 1.25, from(s))
		local due = 0
		task.spawn(function()
			Formas.animate(life, function(t)
				local now = t * life
				local a = palm(s)
				local b = along(math.min(1, now / time)).Position + V(0, 0.4, 0)
				local long = math.max(0.5, (b - a).Magnitude)
				local thin = if now > time then math.max(0.03, 1 - (now - time) / keep) else 1
				for i, l in ipairs(layers) do
					local w = l.w * thin * (1 + 0.25 * sin(now * 90 + i))
					l.rod.Size = V(w * 0.45, w, long)
					l.rod.CFrame = CFrame.lookAt((a + b) / 2, b) * ANG(0, 0, now * 9)
				end
				if now >= due and thin > 0.3 then
					due = now + 0.04
					for k = 1, 3 do -- raios enrolados na lâmina
						local u = rand(0, 0.8)
						local p, q = a:Lerp(b, u), a:Lerp(b, math.min(1, u + 7 / long))
						kit.bolt(p + kit.randomDir() * 0.8, q + kit.randomDir() * 1.4, hue(k), 0.26, 0.12, 1)
					end
				end
			end)
		end)
		task.delay(time, function() -- a ponta se abre em galhos
			local tip = along(1).Position
			for k = 1, 9 do
				kit.bolt(tip, tip + (s.dir * 1.1 + kit.randomDir()) * rand(width * 0.5, width * 1.1), hue(k), 0.5, 0.3, 2)
			end
		end)
	end,
	step = function(s, ground, k, _width)
		kit.cutLine(ground + V(0, 0.2, 0), s.dir, 7, 0.3, ELECTRIC, 0.8)
		if k * 8 % 2 < 1 then
			kit.sparks(ground, SKY, 4, 20)
		end
	end,
	finish = function(s, goal, ground, width)
		burst(goal, width * 0.7, s.dir)
		kit.cracks(ground, width * 0.6, ELECTRIC, 7, 1.8)
		kit.scorch(ground, width * 0.4, 3)
		kit.debris(ground, width * 0.3, 5, 24, 0.7)
		linger(ground, width * 0.7, 8)
		Audio.play("Impact", 0.7, 1.1, if s.mine then nil else goal)
	end,
})

--------------------------------------------------------------------------------
-- GAIOLA DE LUZ: grades de raio descem do alto em volta do corpo; aguentam os golpes e, quando quebram, voam para fora
--------------------------------------------------------------------------------
local BARS, WIDE, TALL = 9, 6.4, 9
local function gaiola(s: Scene, _el: any)
	local ground = K.floor(s.pos)
	if type(s.more) == "string" then
		release(s)
		if s.more == "quebra" then
			local r = if type(s.time) == "number" then s.time else s.ability.Size
			for k = 1, BARS do
				local out = K.polar(k / BARS * TAU, 1)
				kit.bolt(s.pos + out * WIDE * 0.6 + V(0, 5, 0), K.floor(s.pos + out * r), hue(k), 0.9, 0.34, 2)
				task.spawn(creep, s.pos + out * WIDE, k / BARS * TAU, r * 0.6, 0.5, 2, 0.04)
			end
			burst(s.pos, r * 0.5)
			kit.groundRing(ground, SKY, r, 0.45, 1.2)
			kit.cracks(ground, r * 0.6, ELECTRIC, 9, 2)
			kit.dust(ground, r * 0.6, kit.soil(ground).color)
			Audio.play("Raio", 1, 0.9, from(s))
			K.hit(s, 1.3)
		end
		return
	end
	local time = if type(s.more) == "number" then s.more else s.ability.Duration
	kit.flash(s.pos + V(0, TALL, 0), SKY, 2.4)
	kit.groundRing(ground, ELECTRIC, WIDE * 1.3, 0.5, 0.7)
	Audio.play("Raio", 0.9, 0.8, from(s))
	hold(s, time, 0.075, function(root, n)
		local top = root.Position + V(0, TALL - 3, 0)
		local low = root.Position - V(0, 2.8, 0)
		for k = 1 + n % 2, BARS, 2 do -- metade das grades a cada passo: parece que tremem, e custa metade
			local out = K.polar(k / BARS * TAU + n * 0.012, 1)
			local hip = root.Position + out * WIDE + V(0, 1.6, 0)
			kit.bolt(top, hip, hue(k), 0.34, 0.2, 0)
			kit.bolt(hip, low + out * WIDE * 0.92, hue(k + 1), 0.34, 0.2, 0)
			if n % 4 == 0 then
				local nextOut = K.polar((k + 1) / BARS * TAU + n * 0.012, 1)
				kit.bolt(hip, root.Position + nextOut * WIDE + V(0, 1.6, 0), SKY, 0.2, 0.2, 0)
			end
		end
	end)
end

--------------------------------------------------------------------------------
-- KIRIN: a cena inteira mora no VfxKirin
--------------------------------------------------------------------------------
local function kirin(s: Scene, _el: any)
	if type(s.more) == "string" then
		return
	end
	local a = s.ability
	VfxKirin.scene({
		ground = K.floor(s.pos), hero = s.pos - s.dir * a.Range, dir = s.dir, radius = math.min(if type(s.more) == "number" then s.more else a.Size, 44),
		hit = if type(s.time) == "number" then s.time else a.CastTime, mine = s.mine ~= nil, model = s.model,
		struck = function(ground: Vector3)
			K.hit(s, 2, ground)
		end,
	})
end

ArcoArtes.Draw = {
	ArcoVoltaicoBaseZ = chidori, ArcoVoltaicoBaseC = corrente, ArcoVoltaicoBaseV = passo, ArcoVoltaicoBaseF = retorno,
	ArcoVoltaicoAltaZ = lanca, ArcoVoltaicoAltaF = gaiola, ArcoVoltaicoAltaV = kirin,
} :: { [string]: K.Draw }

--------------------------------------------------------------------------------
-- POSES DOS GOLPES (o Chidori e o Kirin têm as deles)
--------------------------------------------------------------------------------
local GUARD = P(24, 24, V(-8, -34, 0), V(4, 30, 0), V(34, 10, 14), 46, V(30, -20, -10), 60)
ArcoArtes.Poses = {
	ArcoVoltaicoBaseC = { Legs = true, Shake = 1.2, Keys = { -- ergue a mão, bate a palma no chão e segura a corrente
		{ 0.5, P(16, 14, V(10, -20, 0), V(-6, 16, 0), V(150, 0, 14), 30, V(-20, 0, -30), 30) }, { 1, P(76, 22, V(-54, 10, 0), V(40, -6, 0), V(56, 0, 4), 0, V(-30, 0, -44), 24), true },
		{ 1.5, P(74, 22, V(-52, 10, 0), V(38, -6, 0), V(58, 0, 4), 0, V(-28, 0, -42), 26) }, { 1.8, GUARD } } },
	ArcoVoltaicoBaseV = { Legs = true, Keys = { -- já do outro lado, de costas para o corte, com a lâmina estendida
		{ 0.4, P(50, 26, V(-40, -50, 0), V(30, 40, 0), V(40, 70, 0), 70, V(-40, 0, -20), 30, { rw = V(0, -30, 0) }) }, { 1, P(44, 44, V(-26, 40, 0), V(14, -30, 0), V(84, -62, 20), 0, V(-56, 0, -30), 14, { ahead = 0.5 }), true },
		{ 1.5, P(42, 42, V(-22, 44, 0), V(12, -34, 0), V(78, -66, 24), 4, V(-52, 0, -28), 18, { ahead = 0.4 }) }, { 1.8, GUARD } } },
	ArcoVoltaicoBaseF = { Legs = true, Keys = { -- a mão no cabo, esperando
		{ 1, P(40, 30, V(-22, -44, 0), V(12, 38, 0), V(8, 34, 0), 60, V(-24, 0, -20), 50), true }, { 2, P(42, 30, V(-24, -46, 0), V(13, 40, 0), V(8, 34, 0), 62, V(-24, 0, -20), 50) }, { 2.3, GUARD } } },
	ArcoVoltaicoAltaZ = { Keys = {
		{ 0.6, P(26, 22, V(-6, -46, 0), V(2, 40, 0), V(-30, 0, 24), 50, V(60, 10, 0), 20) }, { 1, P(34, 36, V(-16, 46, 0), V(6, -40, 0), V(94, 0, 0), 0, V(-46, 0, -30), 30, { ahead = 0.5 }), true },
		{ 1.7, P(32, 34, V(-14, 44, 0), V(5, -38, 0), V(93, 0, 0), 0, V(-44, 0, -28), 32, { ahead = 0.5 }) }, { 2, GUARD } } },
	ArcoVoltaicoAltaF = { Keys = { -- a mão sobe, chama as grades e fecha o punho
		{ 0.6, P(18, 14, V(8, -10, 0), V(8, 8, 0), V(172, 0, 8), 6, V(-20, 0, -24), 30) }, { 1, P(22, 16, V(-6, -8, 0), V(2, 6, 0), V(92, 20, 6), 96, V(-20, 0, -26), 40), true }, { 1.6, GUARD } } },
} :: { [string]: any }

--------------------------------------------------------------------------------
-- A LUTA (clique): saque, volta, chute giratório, rajada de cortes, corte que sobe e a estocada que descarrega no chão
--------------------------------------------------------------------------------
local TILT = { 14, -13, 4, 0, 20 } -- a mesma inclinação da lâmina nas animações (Espada.Clips)
local function fio(face: CFrame, r: number, n: number) -- o raio corre na beira do corte
	for i = 1, n do
		local a, b = rad(-60 + 120 * (i - 1) / n), rad(-60 + 120 * i / n)
		kit.bolt((face * ANG(0, a, 0) * CF(0, 0, -r)).Position, (face * ANG(0, b, 0) * CF(0, 0, -r)).Position, hue(i), 0.16, 0.16, if i % 2 == 0 then 1 else 0)
	end
end
ArcoArtes.Luta = {
	Guard = GUARD, Sound = "Lamina", Limbs = { [3] = { "RightFoot" } },
	Cuts = {
		-- 1 SAQUE: a mão cruza até o cabo e a lâmina abre na horizontal
		{ { 0.16, P(34, 22, V(-20, 46, 0), V(10, -38, 0), V(44, 72, 0), 84, V(10, 0, -16), 50, { rw = V(0, -30, 0) }) }, { 0.38, P(32, 34, V(-14, -46, 0), V(8, 40, 0), V(90, -58, 20), 0, V(-44, 0, -30), 24, { ahead = 0.5 }), true },
			{ 1, P(28, 28, V(-10, -50, 0), V(6, 42, 0), V(80, -60, 26), 14, V(-36, 0, -26), 34, { ahead = 0.4 }) } },
		-- 2 VOLTA: de cima, em diagonal, para o outro lado
		{ { 0.16, P(24, 20, V(6, -52, 0), V(-2, 44, 0), V(150, -30, 30), 60, V(-20, 0, -24), 40, { rw = V(40, 0, 0) }) }, { 0.4, P(34, -28, V(-26, 40, 0), V(14, -34, 0), V(60, 48, 0), 4, V(-40, 0, -34), 26, { ahead = 0.5, rw = V(-16, 0, 0) }), true },
			{ 1, P(28, -24, V(-18, 46, 0), V(10, -38, 0), V(44, 56, 0), 18, V(-30, 0, -28), 36, { ahead = 0.4 }) } },
		-- 3 CHUTE GIRATÓRIO: a perna direita passa na altura do peito, a espada fica para trás
		{ { 0.18, P(38, 12, V(-10, 50, 0), V(4, -40, 0), V(-30, 0, 30), 50, V(40, -30, 0), 70, { rh = V(40, 0, 20), rk = 90 }) }, { 0.42, P(12, 0, V(22, -50, 0), V(-12, 44, 0), V(-40, 0, 60), 20, V(30, 0, -60), 40, { rh = V(98, 0, 26), rk = 4, up = 0.2, ahead = 0.4 }), true },
			{ 1, P(24, 18, V(4, -40, 0), V(-2, 34, 0), V(-10, 0, 40), 40, V(24, 0, -40), 50, { rh = V(46, 0, 14), rk = 50 }) } },
		-- 5 CORTE QUE SOBE: do chão ao alto, levantando o alvo
		{ { 0.2, P(54, 24, V(-40, -46, 0), V(28, 38, 0), V(-24, 0, 26), 20, V(40, 20, 0), 50, { rw = V(-40, 0, 0) }) }, { 0.44, P(6, 22, V(20, 30, 0), V(-22, -20, 0), V(170, 0, 8), 4, V(-40, 0, -44), 16, { rw = V(-20, 0, 0), up = 0.6, ahead = 0.4 }), true },
			{ 1, P(14, 18, V(12, 30, 0), V(-14, -22, 0), V(150, 10, 12), 26, V(-28, 0, -34), 34, { ahead = 0.3 }) } },
	},
	Flurry = {
		P(32, 30, V(-18, 42, 0), V(8, -34, 0), V(66, 50, 0), 4, V(-44, 0, -26), 30, { ahead = 0.4 }), P(30, 28, V(-10, -44, 0), V(6, 36, 0), V(92, -54, 24), 4, V(-40, 0, -30), 30, { ahead = 0.4 }),
		P(34, 34, V(-24, 36, 0), V(12, -30, 0), V(96, 6, 0), 0, V(-50, 0, -28), 24, { ahead = 0.6 }), P(26, 24, V(8, -36, 0), V(-6, 30, 0), V(150, -20, 20), 20, V(-30, 0, -34), 30, { ahead = 0.3 }),
	},
	Final = {
		{ 0.3, P(56, 16, V(-44, -20, 0), V(30, 16, 0), V(-30, 0, 26), 30, V(-44, 0, -30), 10) }, { 0.72, P(16, 0, V(22, 0, 0), V(-6, 0, 0), V(176, 6, 4), 62, V(168, -10, 0), 70, { up = 4.8, rw = V(60, 0, 0), rh = V(-16, 0, 6), rk = 70, lh = V(60, 0, -6), lk = 100 }) },
		{ 1, P(74, 24, V(-50, 0, 0), V(30, 0, 0), V(58, 14, 0), 10, V(56, -18, 0), 16, { rw = V(-34, 0, 0), ahead = 0.4 }), true }, { 1.6, P(70, 22, V(-44, 0, 0), V(26, 0, 0), V(54, 14, 0), 14, V(52, -18, 0), 20, { rw = V(-34, 0, 0), ahead = 0.4 }) },
	},
	Draw = K.luta({
		blow = function(here, dir, step, _color)
			local at = K.aim(here + dir * 2.4 + V(0, if step == 5 then 1.4 else 0.6, 0), dir)
			if step == 3 then
				crescent(at, 5, 6, WHITE, 0.3)
				Formas.starburst(here + dir * 4.6 + V(0, 0.8, 0), 0.9, SKY, 0.12)
				kit.dust(here + kit.GROUND, 3, kit.soil(here).color)
				return
			end
			local r = if step == 5 then 5.6 else 4.8
			crescent(at, r, TILT[step] or 0, SKY, 0.3)
			crescent(at, r * 0.93, (TILT[step] or 0) + 3, ELECTRIC, 0.62)
			fio(at * ANG(0, 0, -rad(TILT[step] or 0)), r, 4)
		end,
		flurry = function(here, dir, n, _color)
			local at = K.aim(here + dir * 2.8 + V(rand(-0.4, 0.4), rand(0, 1.3), 0), dir)
			crescent(at, rand(3.4, 4.6), (n * 67) % 170 - 85, if n % 2 == 0 then SKY else ELECTRIC, 0.3)
			if n % 2 == 0 then
				kit.bolt(at.Position + kit.randomDir(), at.Position + dir * 3 + kit.randomDir() * 2, SKY, 0.18, 0.14, 1)
			end
		end,
		final = function(center, ground, _dir, radius, _color)
			kit.bolt(center + V(0, 22, 0), ground, SKY, 1, 0.3, 3)
			kit.flash(ground + V(0, 1, 0), SKY, 3.4)
			for k = 1, 9 do
				task.spawn(creep, center, k / 9 * TAU, radius * 1.1, 0.7, 3, 0.035)
			end
			kit.groundRing(ground, SKY, radius * 1.2, 0.45, 1)
			kit.cracks(ground, radius * 0.8, ELECTRIC, 9, 2.4)
			kit.scorch(ground, radius * 0.5, 4)
			kit.debris(ground, radius * 0.4, 8, 30, 0.9)
			kit.dust(ground, radius * 0.8, kit.soil(ground).color)
			linger(ground, radius, 10)
			Audio.play("Raio", 0.9, 0.95, ground)
		end,
	}),
} :: any

return ArcoArtes
