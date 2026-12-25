--!strict
-- Borracha (ModuleScript) — ReplicatedStorage > Modules > Borracha
-- CORPO DE BORRACHA: braço, mão, perna e pé que esticam de verdade até o alvo e voltam num estalo.
-- O braço do boneco continua no lugar (com a pose do golpe) e a parte esticada nasce da ponta dele, na mesma cor. Só desenho, só no CLIENTE.

local Players = game:GetService("Players")
local K = require(script.Parent:WaitForChild("LutaKit"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local kit, V, CF, ANG = K.kit, K.V, K.CF, K.ANG
local rad, sin, pi = math.rad, math.sin, math.pi

local Borracha = {}
export type Stretch = {
	limb: string, -- "Right Arm", "Left Arm", "Right Leg", "Left Leg"
	goal: (from: Vector3) -> Vector3, -- até onde a ponta vai (pode andar)
	out: number, hold: number, back: number, -- segundos: indo, parada lá na frente, voltando
	size: number?, -- tamanho da mão ou do pé na ponta (1 = o normal)
	bend: number?, -- quanto o braço faz curva no caminho
	wait: number?, -- segundos antes de começar
}
-- um braço só, com um caminho inteiro (vai para trás, soca, volta por cima...). O meio dele atrasa em relação à mão e forma as curvas
export type Arm = {
	limb: string, life: number,
	at: (now: number, from: Vector3) -> Vector3, -- onde a mão está; `from` = ponta do braço do boneco
	size: (now: number) -> number, -- tamanho da mão e do inchaço (1 = mão normal)
	fist: number?, -- mão maior e inchaço menor (1 = os tamanhos de sempre)
	lag: number?, -- quanto o meio acompanha a mão (padrão 15; menor = mais mole)
	tint: ((now: number) -> number)?, -- 0 = pele, 1 = cor `hot`
	hot: Color3?, veins: Color3?, -- cor da ponta quente e das veias de brasa que acendem nela
	alive: (() -> boolean)?, -- falso = recolhe na hora
}
type Rig = { draw: (points: { Vector3 }, thin: number, size: number, dir: Vector3, heat: number) -> (), clear: () -> () }

local LINKS = 13
local R15: { [string]: string } = { ["Right Arm"] = "RightHand", ["Left Arm"] = "LeftHand", ["Right Leg"] = "RightFoot", ["Left Leg"] = "LeftFoot" }

-- a ponta de um braço ou perna, já com a pose do golpe
local function tip(model: Model, limb: string): (BasePart?, CFrame)
	local part = model:FindFirstChild(limb) or model:FindFirstChild(R15[limb])
	if not part or not part:IsA("BasePart") then
		return nil, CF()
	end
	return part, K.limb(part) * CF(0, -part.Size.Y * 0.36, 0)
end

-- quem está em `here` (os socos comuns só avisam o lugar)
function Borracha.at(here: Vector3): Model?
	local best, near = nil :: Model?, 5
	for _, who in ipairs(Players:GetPlayers()) do
		local root = who.Character and who.Character.PrimaryPart
		if root and (root.Position - here).Magnitude < near then
			best, near = who.Character, (root.Position - here).Magnitude
		end
	end
	return best
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- as peças de um braço esticado: gomos finos no ombro que engrossam, o inchaço antes da mão e o punho (na perna, um pé e sem inchaço)
local function rig(host: BasePart, leg: boolean, life: number, hot: Color3?, veins: Color3?, hand: number?): Rig
	local skin = host.Color
	local links: { BasePart } = {}
	for i = 1, LINKS do
		links[i] = kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, skin, V(0.1, 0.1, 0.1), host.CFrame, life + 0.3)
	end
	local grip = hand or 1
	local tiny = V(0.05, 0.05, 0.05)
	local fist = if leg then nil else K.piece("Punho", host.CFrame, tiny, skin, life + 0.3, true)
	local bulb = if leg or not VfxMalha.has("Bulbo") then nil else K.piece("Bulbo", host.CFrame, tiny, skin, life + 0.3, true)
	local vein = if veins and bulb and VfxMalha.has("Veias") then K.piece("Veias", host.CFrame, tiny, veins, life + 0.3, false, 1) else nil
	local foot = if leg then kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, skin, V(0.1, 0.1, 0.1), host.CFrame, life + 0.3) else nil
	if fist then
		fist.part.CastShadow = true
	end
	if bulb then
		bulb.part.CastShadow = true
	end
	local function draw(points: { Vector3 }, thin: number, size: number, dir: Vector3, heat: number)
		local tip, total = points[LINKS + 1], 0
		for i = 1, LINKS do
			total += (points[i + 1] - points[i]).Magnitude
		end
		local round = if leg then thin * 0.6 else size * 0.74 / grip ^ 0.6 -- raio do inchaço
		local color = if hot then skin:Lerp(hot, heat) else skin
		local gone, back = 0, tip -- `back` = onde o inchaço começa
		local room = math.min(total * 0.7, round * 3.3)
		for i, link in ipairs(links) do
			local a, b = points[i], points[i + 1]
			local step = b - a
			local gap = math.max(step.Magnitude, 0.02)
			local k = (gone + gap / 2) / math.max(total, 0.05)
			local wide = thin * (0.86 + 0.14 * k) + math.max(0, round * 0.9 - thin) * smooth((k - 0.3) / 0.7) * 0.8
			link.Size = V(gap + wide * 0.3, wide, wide)
			link.CFrame = CFrame.lookAt((a + b) / 2, (a + b) / 2 + (if step.Magnitude > 0.02 then step else dir)) * ANG(0, rad(90), 0)
			if hot then
				link.Color = skin:Lerp(hot, heat * smooth((k - 0.15) / 0.6))
			end
			if gone < total - room then
				back = a:Lerp(b, math.clamp((total - room - gone) / gap, 0, 1))
			end
			gone += gap
		end
		local axis = tip - back
		local way = if axis.Magnitude > 0.3 then axis.Unit else dir
		if bulb then
			local long = math.max(axis.Magnitude, 0.1)
			local cf, wide = K.aim((tip + back) / 2, way), round / 0.6
			bulb.move(cf, V(wide, wide, long / 2))
			bulb.part.Color = color
			if vein then
				vein.move(cf, V(wide, wide, long / 2))
				vein.part.Transparency = 1 - heat
			end
		end
		if fist then
			fist.move(K.aim(tip, way) * CF(0, 0, -0.3 * size), V(1, 1, 1) * 0.56 * size * grip)
			fist.part.Color = if hot and veins then skin:Lerp(hot:Lerp(veins, 0.72), heat) else color -- a mão é a parte mais quente
		elseif foot then
			foot.Size = V(1.08, 0.62, 1.7) * size
			foot.CFrame = K.aim(tip, dir) * ANG(rad(90), 0, 0) * CF(0, 0, -0.3 * size) -- a sola bate de frente
		end
	end
	return { draw = draw, clear = function()
		for _, link in ipairs(links) do
			link:Destroy()
		end
		for _, piece in ipairs({ fist or false, bulb or false, vein or false } :: { any }) do
			if piece then
				piece.part:Destroy()
			end
		end
		if foot then
			foot:Destroy()
		end
	end }
end

function Borracha.stretch(model: Model?, o: Stretch)
	if not model then
		return
	end
	local body: Model = model
	if o.wait then
		task.wait(o.wait)
	end
	local host = tip(body, o.limb)
	if not host or not body.Parent then
		return
	end
	local leg = string.find(o.limb, "Leg") ~= nil
	local life, big, bend = o.out + o.hold + o.back, o.size or 1, o.bend or 0
	local arm = rig(host, leg, life)
	local side = if string.find(o.limb, "Right") then 1 else -1
	local points: { Vector3 } = table.create(LINKS + 1)
	K.Formas.animate(life, function(t: number)
		local now = t * life
		local go: number
		if now < o.out then
			go = 1 - (1 - now / o.out) ^ 2.4
		elseif now < o.out + o.hold then -- chega passando um pouco do ponto e treme
			local h = (now - o.out) / o.hold
			go = 1 + 0.05 * sin(h * pi * 3) * (1 - h)
		else
			go = 1 - ((now - o.out - o.hold) / o.back) ^ 2 -- volta devagar no começo e rápido no fim
		end
		local _, start = tip(body, o.limb)
		local from = start.Position
		local whole = o.goal(from) - from
		local reach = whole * math.max(0.02, go)
		local dir = if whole.Magnitude > 0.05 then whole.Unit else V(0, 0, -1)
		local across = K.aim(V(), dir).RightVector
		local thin = math.max(0.5, 0.96 - reach.Magnitude * 0.007) * (if leg then 1.02 * (0.6 + 0.4 * math.min(big, 5)) else 0.8 + 0.2 * math.min(big, 5)) -- borracha esticada afina
		local loose = if now > o.out + o.hold then 1 - go else 0 -- na volta o braço fica frouxo e ondula
		for i = 0, LINKS do
			local k = i / LINKS
			local arch = sin(k * pi)
			points[i + 1] = from + reach * k + across * side * bend * arch * go + V(0, 1, 0) * sin(k * 9 + now * 34) * arch * (0.12 + loose * 1.4) * math.min(1, reach.Magnitude / 12)
		end
		arm.draw(points, thin, big * (0.55 + 0.45 * math.min(1, go * 1.6)), dir, 0)
	end)
	arm.clear()
end

function Borracha.arm(model: Model?, o: Arm)
	local host = if model then tip(model, o.limb) else nil
	if not model or not host then
		return
	end
	local body: Model = model
	local arm = rig(host, false, o.life, o.hot, o.veins, o.fist)
	local points: { Vector3 } = {}
	local last, lag = 0, o.lag or 15
	K.Formas.animate(o.life, function(t: number)
		local now = t * o.life
		if not body.Parent or (o.alive and not o.alive()) then
			arm.clear()
			return
		end
		local dt = math.clamp(now - last, 0, 0.1)
		last = now
		local _, start = tip(body, o.limb)
		local from = start.Position
		local hand = o.at(now, from)
		for i = 0, LINKS do
			local k = i / LINKS
			local ideal = from:Lerp(hand, k)
			local was = points[i + 1]
			if was then -- as pontas seguem na hora; o meio chega depois
				local free = sin(k * pi) ^ 0.7
				ideal = was:Lerp(ideal, 1 - math.exp(-dt * lag / math.max(free, 0.02) ^ 2))
			end
			points[i + 1] = ideal
		end
		local reach = hand - from
		local size = o.size(now)
		local thin = math.max(0.55, 1 - reach.Magnitude * 0.006) * (0.82 + 0.18 * math.min(size, 7))
		arm.draw(points, thin, size, if reach.Magnitude > 0.1 then reach.Unit else V(0, 0, -1), if o.tint then math.clamp(o.tint(now), 0, 1) else 0)
	end)
	arm.clear()
end

--------------------------------------------------------------------------------
-- CABELO COM MOLA
--------------------------------------------------------------------------------
type Springs = { spin: Vector3, speed: Vector3, last: Vector3?, clock: number }
local springs: { [BasePart]: { [number]: Springs } } = setmetatable({}, { __mode = "k" }) :: any
local LIMIT = 0.62 -- a mecha nunca tomba mais do que isto (rad)

-- balanço de uma mecha: `home` = para que lado ela aponta (na cabeça), `n` = número dela. Devolve a rotação para usar na raiz da mecha.
-- A mecha fica para trás quando a cabeça anda, abre quando cai, passa do ponto e volta, como cabelo macio
function Borracha.sway(head: BasePart, n: number, home: Vector3, clock: number): CFrame
	local mine = springs[head]
	if not mine then
		mine = {}
		springs[head] = mine
	end
	local s = mine[n]
	if not s then
		s = { spin = V(), speed = V(), last = nil, clock = clock }
		mine[n] = s
	end
	local dt = math.clamp(clock - s.clock, 0, 0.1)
	s.clock = clock
	local where = head.Position
	local before = s.last or where
	s.last = where
	if dt <= 0 then
		return ANG(s.spin.X, 0, s.spin.Z)
	end
	local move = (where - before) / dt
	if move.Magnitude > 220 then -- teleporte: não chicoteia
		move = V()
	end
	local v = head.CFrame:VectorToObjectSpace(move)
	local fall = math.clamp(-v.Y * 0.011, -0.3, 0.5)
	local lean = V(-v.X * 0.017 + home.X * fall, 0, -v.Z * 0.017 + home.Z * fall)
	lean += V(sin(clock * 1.7 + n * 1.3) * 0.035, 0, sin(clock * 1.3 + n * 2.1) * 0.035) -- parado, ainda respira
	if lean.Magnitude > LIMIT * 0.8 then
		lean = lean.Unit * LIMIT * 0.8
	end
	local goal = V(lean.Z, 0, -lean.X) -- giro que leva a ponta de cima para `lean`
	local stiff = 95 + (n * 37 % 5) * 14 -- cada mecha no seu ritmo
	local left = dt
	while left > 0 do -- passos curtos: a mola não explode com poucos quadros
		local h = math.min(left, 1 / 60)
		s.speed += ((goal - s.spin) * stiff - s.speed * 7.5) * h
		s.spin += s.speed * h
		left -= h
	end
	if s.spin.Magnitude > LIMIT then
		s.spin = s.spin.Unit * LIMIT
		s.speed *= 0.4
	end
	return ANG(s.spin.X, 0, s.spin.Z)
end

return Borracha
