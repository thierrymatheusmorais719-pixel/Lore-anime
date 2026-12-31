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
	size: (now: number) -> number, -- tamanho da mão (1 = mão normal)
	lag: number?, -- quanto o meio acompanha a mão (padrão 15; menor = mais mole)
	tint: ((now: number) -> number)?, -- 0 = pele, 1 = cor `hot`
	slim: number?, -- grossura do pulso perto da mão (padrão 0,7; menor = mão maior que o braço)
	hot: Color3?, glow: Color3?, -- cor do braço quente e da brasa na mão
	alive: (() -> boolean)?, -- falso = recolhe na hora
	sole: Vector3?, -- na perna: para onde a sola do pé olha (padrão: a direção em que ela estica)
}
type Rig = { draw: (points: { Vector3 }, thin: number, size: number, dir: Vector3, heat: number) -> (), clear: () -> () }

local LINKS = 14
local FINE = 0.84 -- quanto cada Funil afina (o mesmo número de tools/fauna/borracha.py)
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

-- as peças de um braço esticado: um tubo liso do ombro até o pulso e o punho fechado (na perna, um pé). As juntas tapam as frestas nas curvas
local function rig(host: BasePart, leg: boolean, life: number, hot: Color3?, glow: Color3?, slim: number?): Rig
	local skin = host.Color
	local links: { BasePart }, joints: { BasePart } = {}, {}
	local small = V(0.1, 0.1, 0.1)
	local cones: { [number]: any } = {} -- trechos que engrossam, criados só quando o braço cresce
	local clean = VfxMalha.has("Funil")
	local born = os.clock()
	for i = 1, LINKS do
		links[i] = kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, skin, small, host.CFrame, life + 0.3)
		joints[i] = kit.solid(Enum.PartType.Ball, Enum.Material.SmoothPlastic, skin, small, host.CFrame, life + 0.3)
		joints[i].Name = "Junta"
	end
	local fist = if leg then nil else K.piece("Punho", host.CFrame, V(0.05, 0.05, 0.05), skin, life + 0.3, true)
	local bare = leg and VfxMalha.has("Pe") -- pé de verdade com a sandália; sem a malha, um bloco
	local head = host.Parent and host.Parent:FindFirstChild("Head")
	local toes = if bare then K.piece("Pe", host.CFrame, small, if head and head:IsA("BasePart") then head.Color else skin, life + 0.3, true) else nil
	local straw = if bare then K.piece("Sandalia", host.CFrame, small, Color3.fromRGB(214, 172, 92), life + 0.3, true) else nil
	for _, one in ipairs({ toes, straw } :: { any }) do
		one.part.CastShadow = true
	end
	local foot = if leg and not bare then kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, skin, small, host.CFrame, life + 0.3) else nil
	if fist then
		fist.part.CastShadow = true
	end
	local function draw(points: { Vector3 }, thin: number, size: number, dir: Vector3, heat: number)
		local tip = points[LINKS + 1]
		local wrist = if leg then thin else math.max(thin, 1.12 * size * (slim or 0.7)) -- o pulso acompanha a mão; daí até o ombro o tubo afina por igual
		local steps = if clean then math.clamp(math.round(math.log(wrist / thin) / -math.log(FINE)), 0, LINKS) else 0
		local color = if hot then skin:Lerp(hot, heat) else skin -- uma cor só: em faixas, o braço parecia feito de anéis
		local done = 0
		for i, link in ipairs(links) do
			local a, b = points[i], points[i + 1]
			local step = b - a
			local gap = math.max(step.Magnitude, 0.02)
			local k = i / LINKS
			local cone = math.floor(i * steps / LINKS) > done -- este trecho engrossa; os outros são retos
			if cone then
				done += 1
			end
			local wide = if clean then wrist * FINE ^ (steps - done) else thin + (wrist - thin) * smooth(k)
			link.Size, link.Color = V(gap, wide, wide), color
			link.CFrame = CFrame.lookAt((a + b) / 2, (a + b) / 2 + (if step.Magnitude > 0.02 then step else dir)) * ANG(0, rad(90), 0)
			link.Transparency = if cone then 1 else 0
			local shape = cones[i]
			if cone and not shape then
				shape = K.piece("Funil", link.CFrame, small, color, math.max(0.1, life + 0.3 - (os.clock() - born)), true)
				if shape then
					shape.part.CastShadow = true
				end
				cones[i] = shape
			end
			if shape then
				shape.part.Transparency = if cone then 0 else 1
				if cone then
					shape.part.Color = color
					shape.move(K.aim((a + b) / 2, if step.Magnitude > 0.02 then step else dir), V(wide / 2, wide / 2, gap / 2))
				end
			end
			local ball = if cone then wide * math.cos(math.atan(wide * (1 - FINE) / 2 / gap)) else wide -- rente ao trecho que afina
			joints[i].Size, joints[i].Color, joints[i].CFrame = V(ball, ball, ball), color, CF(b)
		end
		local last = tip - points[LINKS]
		local way = if last.Magnitude > 0.05 then last.Unit else dir
		if fist then
			fist.move(K.aim(tip, way) * CF(0, 0, -0.42 * size), V(1, 1, 1) * 0.56 * size)
			fist.part.Color = if hot then skin:Lerp(if glow then hot:Lerp(glow, 0.72) else hot, heat) else skin -- a mão é a parte mais quente
		elseif toes and straw then -- a sola bate de frente
			local at = K.aim(tip, dir) * ANG(rad(90), 0, 0) * CF(0, 0.29 * size, -0.3 * size)
			toes.move(at, V(1, 1, 1) * 0.86 * size)
			straw.move(at, V(1, 1, 1) * 0.86 * size)
		elseif foot then
			foot.Size = V(1.08, 0.62, 1.7) * size
			foot.CFrame = K.aim(tip, dir) * ANG(rad(90), 0, 0) * CF(0, 0, -0.3 * size) -- a sola bate de frente
		end
	end
	return { draw = draw, clear = function()
		for i, link in ipairs(links) do
			link:Destroy()
			joints[i]:Destroy()
			if cones[i] then
				cones[i].part:Destroy()
			end
		end
		if fist then
			fist.part:Destroy()
		end
		if toes and straw then
			toes.part:Destroy()
			straw.part:Destroy()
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
		elseif now < o.out + o.hold then -- chega passando um pouco do ponto
			local h = (now - o.out) / o.hold
			go = 1 + 0.03 * sin(h * pi) * (1 - h)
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
		local loose = if now > o.out + o.hold then 1 - go else 0 -- na volta o braço fica frouxo e cede um pouco no meio
		for i = 0, LINKS do
			local k = i / LINKS
			local arch = sin(k * pi)
			points[i + 1] = from + reach * k + across * side * bend * arch * go + V(0, -1, 0) * arch * loose * 1.6 * math.min(1, reach.Magnitude / 12)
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
	local leg = string.find(o.limb, "Leg") ~= nil
	local arm = rig(host, leg, o.life, o.hot, o.glow, o.slim)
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
		arm.draw(points, thin, size, if o.sole then o.sole elseif reach.Magnitude > 0.1 then reach.Unit else V(0, 0, -1), if o.tint then math.clamp(o.tint(now), 0, 1) else 0)
	end)
	arm.clear()
end

--------------------------------------------------------------------------------
-- BALANÇO DO CABELO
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
