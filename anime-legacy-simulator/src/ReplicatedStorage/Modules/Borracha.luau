--!strict
-- Borracha (ModuleScript) — ReplicatedStorage > Modules > Borracha
-- CORPO DE BORRACHA: braço, mão, perna e pé que esticam de verdade até o alvo e voltam num estalo.
-- O braço do boneco continua no lugar (com a pose do golpe) e a parte esticada nasce da ponta dele, na mesma cor. Só desenho, só no CLIENTE.

local Players = game:GetService("Players")
local K = require(script.Parent:WaitForChild("LutaKit"))
local kit, V, CF, ANG = K.kit, K.V, K.CF, K.ANG
local rad, sin, pi = math.rad, math.sin, math.pi

local Borracha = {}
export type Side = "Right" | "Left"
export type Stretch = {
	limb: string, -- "Right Arm", "Left Arm", "Right Leg", "Left Leg"
	goal: (from: Vector3) -> Vector3, -- até onde a ponta vai (pode andar)
	out: number, hold: number, back: number, -- segundos: indo, parada lá na frente, voltando
	size: number?, -- tamanho da mão ou do pé na ponta (1 = o normal)
	bend: number?, -- quanto o braço faz curva no caminho
	wait: number?, -- segundos antes de começar
}

local LINKS = 9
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
	local skin = host.Color
	local links: { BasePart } = {}
	for i = 1, LINKS do
		links[i] = kit.solid(Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, skin, V(0.1, 0.1, 0.1), host.CFrame, life + 0.3)
	end
	-- a ponta: um punho fechado ou um pé com o bico para a frente
	local fist = if leg then nil else K.piece("Punho", host.CFrame, V(0.05, 0.05, 0.05), skin, life + 0.3, true)
	local foot = if leg then kit.solid(Enum.PartType.Block, Enum.Material.SmoothPlastic, skin, V(0.1, 0.1, 0.1), host.CFrame, life + 0.3) else nil
	local side = if string.find(o.limb, "Right") then 1 else -1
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
		local long = reach.Magnitude
		local dir = if whole.Magnitude > 0.05 then whole.Unit else V(0, 0, -1)
		local across = K.aim(V(), dir).RightVector
		local thin = math.max(0.5, 0.96 - long * 0.007) * (if leg then 1.02 else 1) * (0.6 + 0.4 * math.min(big, 5)) -- borracha esticada afina
		local loose = if now > o.out + o.hold then 1 - go else 0 -- na volta o braço fica frouxo e ondula
		local function point(k: number): Vector3
			local arch = sin(k * pi)
			return from + reach * k + across * side * bend * arch * go + V(0, 1, 0) * sin(k * 9 + now * 34) * arch * (0.12 + loose * 1.4) * math.min(1, long / 12)
		end
		local last = from
		for i, link in ipairs(links) do
			local next = point(i / LINKS)
			local step = next - last
			local gap = math.max(step.Magnitude, 0.02)
			link.Size = V(gap + thin * 0.34, thin, thin)
			link.CFrame = CFrame.lookAt((last + next) / 2, (last + next) / 2 + (if step.Magnitude > 0.02 then step else dir)) * ANG(0, rad(90), 0)
			last = next
		end
		local s = big * (0.55 + 0.45 * math.min(1, go * 1.6))
		local face = K.aim(last, dir)
		if fist then
			fist.move(face * CF(0, 0, -0.35 * s), V(1, 1, 1) * 0.78 * s)
		elseif foot then
			foot.Size = V(1.08, 0.62, 1.7) * s
			foot.CFrame = face * ANG(rad(90), 0, 0) * CF(0, 0, -0.3 * s) -- a sola bate de frente
		end
	end)
	for _, link in ipairs(links) do
		link:Destroy()
	end
	if fist then
		fist.part:Destroy()
	end
	if foot then
		foot:Destroy()
	end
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
