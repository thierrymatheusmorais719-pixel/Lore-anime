--!strict
-- FoxPose (ModuleScript) — ReplicatedStorage > Modules > FoxPose
-- Monta e anima a raposa Enko no CLIENTE: corpo agachado, cabeça, mandíbula, quatro patas (braço, antebraço e mão) e nove caudas
-- independentes, cada uma com nove gomos. As mãos ficam presas no chão enquanto o corpo balança: o cotovelo se dobra sozinho. `FoxPose.pose` recebe quanto cada movimento está ativo (0 a 1) e põe todas as peças no lugar.

local Modules = script.Parent
local Blink = require(script.Parent:WaitForChild("Blink"))
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))
local FoxConfig = require(Modules:WaitForChild("FoxConfig"))

local FoxPose = {}
local A, rad, sin, cos, V, CF = CFrame.Angles, math.rad, math.sin, math.cos, Vector3.new, CFrame.new

export type State = {
	walk: number, phase: number, -- força e fase do passo
	jaw: number, crouch: number, air: number, rear: number, slam: number, -- boca aberta, agachada, no ar, de pé com as duas patas erguidas, e as duas patas cravadas no chão
	gulp: number, roar: number, -- puxa o ar encolhida; e solta o rugido
	charge: number, spit: number, -- boca para o céu com as caudas apontadas para a esfera; e o arremesso
	 dash: number, rage: number, sleep: number, fall: number,
	look: number, nod: number, -- para onde a cabeça vira
}
type Tail = { base: CFrame, first: number, spread: number, seed: number, rise: number }
export type Rig = { Folder: Folder, Parts: { BasePart }, Offsets: { CFrame }, Bones: { [string]: { step: CFrame, n: number, turn: Vector3? } }, Eyes: Blink.Eyes, Time: number, Tails: { Tail }, Legs: { Leg }, Size: number, Frames: { [string]: CFrame } }

local SEGMENT = 6.2 -- o mesmo SEG de tools/fauna/raposa.py: os gomos são fatias de uma cauda só
local CURL = { 0, 8, 13, 16, 13, 5, -7, -15, -18 } -- curva de cada gomo parado, em graus: sobe e a ponta vira para trás
local FAN = { { 0, 46 }, { 20, 43 }, { 40, 40 }, { 60, 37 }, { 79, 34 } } -- da cauda do meio para as de fora: quanto tomba para o lado e quanto sobe na raiz (graus)
local STRIDE = 5 -- metade do passo, nas medidas da malha
FoxPose.Stride = STRIDE
type Leg = { name: string, front: boolean, side: number, beat: number, hip: Vector3, knee: Vector3, foot: Vector3, upper: number, lower: number, bend: Vector3 }

function FoxPose.blank(): State
	return { walk = 0, phase = 0, jaw = 0, crouch = 0, air = 0, rear = 0, slam = 0, gulp = 0, roar = 0, charge = 0, spit = 0, dash = 0, rage = 0, sleep = 0, fall = 0, look = 0, nod = 0 }
end

function FoxPose.new(size: number, parent: Instance): Rig
	local pieces = SeaMesh.pieces("Raposa")
	local folder = Instance.new("Folder")
	folder.Name = "Enko"
	local rig: Rig = { Folder = folder, Parts = {}, Offsets = {}, Bones = {}, Eyes = Blink.new(1.7), Time = 0, Tails = {}, Legs = {}, Size = size, Frames = {} }
	for name, piece in pairs(pieces) do
		if not string.find(name, "Tail") then
			local part, offset = SeaMesh.clone(piece, size, folder)
			part.CastShadow = false -- a do chão é feita por FoxClient; as dobras já vêm escuras na pintura
			table.insert(rig.Parts, part)
			table.insert(rig.Offsets, offset)
			local up = piece.parent
			rig.Bones[name] = { step = CF((piece.joint - (if up then pieces[up].joint else Vector3.zero)) * size), n = #rig.Parts, turn = piece.turn }
		end
	end
	for k = 1, FoxConfig.Tails do
		local a = (k - 5) / 4 -- de -1 (um lado) a 1 (outro)
		local wide = math.abs(a)
		local open = FAN[math.abs(k - 5) + 1]
		local base = CF(V(-a * 1.2, 2.2 - wide * 1.6, 19.6) * size) * A(0, 0, rad(math.sign(a) * open[1])) * A(rad(-open[2]), 0, 0)
		table.insert(rig.Tails, { base = base, first = #rig.Parts + 1, spread = a, seed = k * 0.62, rise = math.clamp((open[2] + 8) / 44, 0, 1) })
		for i = 1, FoxConfig.TailSegments do
			local piece = pieces["Tail" .. i]
			local part = SeaMesh.clone(piece, size, folder)
			part.CastShadow = false
			table.insert(rig.Parts, part)
			table.insert(rig.Offsets, CF(piece.center * size))
		end
	end
	for i, name in ipairs({ "FrontL", "FrontR", "BackL", "BackR" }) do
		local hip, knee, foot = pieces[string.sub(name, 1, -2) .. "U" .. string.sub(name, -1)].joint, pieces[string.sub(name, 1, -2) .. "D" .. string.sub(name, -1)].joint, pieces[string.sub(name, 1, -2) .. "P" .. string.sub(name, -1)].joint
		local way = (foot - hip).Unit
		rig.Legs[i] = { name = name, front = i <= 2, side = if i % 2 == 1 then -1 else 1, beat = if i == 1 or i == 4 then 0 else math.pi, hip = hip, knee = knee, foot = foot, upper = (knee - hip).Magnitude, lower = (foot - knee).Magnitude, bend = ((knee - hip) - way * (knee - hip):Dot(way)).Unit }
	end
	folder.Parent = parent
	return rig
end

-- eixos de um osso: X ao longo dele, Z de través do plano em que a pata dobra
local function axes(along: Vector3, across: Vector3): CFrame
	local x, z = along.Unit, across.Unit
	return CFrame.fromMatrix(Vector3.zero, x, z:Cross(x).Unit, z)
end

-- onde a esfera fica: na frente da boca aberta, seguindo a cabeça
local MOUTH = V(0, -4.6, -19.5)
function FoxPose.mouth(rig: Rig): Vector3?
	local head = rig.Frames.Head
	return if head then head * (MOUTH * rig.Size) else nil
end
-- ponta da cauda `i` (de 1 a 9)
function FoxPose.tip(rig: Rig, i: number): Vector3
	local last = rig.Parts[rig.Tails[i].first + FoxConfig.TailSegments - 1]
	return (last.CFrame * CF(0, 0, SEGMENT * 0.45 * rig.Size)).Position
end

-- curva suave de `a` até `d` com o comprimento da cauda: sai na direção `out` e chega na direção `into`. Devolve a direção de cada gomo
local ways: { Vector3 } = table.create(9, Vector3.zero)
local function arch(a: Vector3, out: Vector3, d: Vector3, into: Vector3, length: number): { Vector3 }
	local low, high = 0, length
	local n = FoxConfig.TailSegments
	for _ = 1, 6 do -- acha a barriga da curva que gasta o comprimento certo
		local h = (low + high) / 2
		local b, c = a + out * h, d - into * h * 0.55
		local last, total = a, 0
		for i = 1, n do
			local t = i / n
			local m = 1 - t
			local at = a * (m * m * m) + b * (3 * m * m * t) + c * (3 * m * t * t) + d * (t * t * t)
			ways[i] = at - last
			total += ways[i].Magnitude
			last = at
		end
		if total < length then
			low = h
		else
			high = h
		end
	end
	return ways
end

-- `foot` = ponto no chão, no meio das patas, olhando para onde ela olha. Devolve as listas para o BulkMoveTo
function FoxPose.pose(rig: Rig, foot: CFrame, t: number, s: State): ({ BasePart }, { CFrame })
	local k = rig.Size
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local function put(n: number, cf: CFrame)
		table.insert(parts, rig.Parts[n])
		table.insert(frames, cf * rig.Offsets[n])
	end
	local function bone(name: string, base: CFrame, turn: CFrame): CFrame
		local b = rig.Bones[name]
		if not b then
			return base
		end
		local cf = base * b.step * turn
		put(b.n, cf)
		rig.Frames[name] = cf
		return cf
	end
	local breath = sin(t * 1.6) * (1 - s.walk)
	local idle = 1 - math.max(s.walk, s.crouch, s.air, s.dash, s.sleep, s.fall, s.charge, s.spit, s.rear, s.slam, s.gulp, s.roar)
	local low = idle * 4.2 + s.walk * 2.4 + s.crouch * 4 + s.sleep * 9 + s.fall * 1.5 + s.charge * 1.5 + s.spit * 5 + s.roar * 2 + s.gulp * 5.5 + s.slam * 3.2 - s.rear * 3.5
	local bob = math.abs(sin(s.phase)) * 0.9 * s.walk
	local shake = (s.roar * 1.3 + s.charge * 0.6) * sin(t * 46) * 0.25
	local pitch = idle * -2.5 + s.crouch * -3 + s.air * 14 + s.roar * 9 - s.gulp * 7 + s.dash * -4 + s.charge * 23 - s.spit * 7 + s.rear * 30 - s.slam * 8 + sin(s.phase * 2) * 2 * s.walk
	-- o corpo gira em volta do peito; parada, ela balança devagar de um lado para o outro, como quem escolhe a hora do bote
	local sway = sin(t * 0.55) * idle
	local PIVOT = V(0, 15, 0) * k
	local body = foot * CF(shake * k + sway * 1.3 * k, (bob - low + breath * 0.35) * k, (sin(t * 0.8) * 0.7 * idle + s.gulp * 4 - s.roar * 3 + s.rear * 3 - s.slam * 5 + s.charge * 2.5 - s.spit * 4.5) * k) * CF(PIVOT) * A(rad(pitch), rad(sway * -3), rad(sin(s.phase) * 3 * s.walk + s.fall * 62)) * CF(-PIVOT)
	local trunk = bone("Body", body, CFrame.identity)
	local headUp = s.roar * (20 + sin(t * 31) * 1.6) - s.gulp * 26 + s.charge * 74 - s.spit * 2 - s.rear * 24 + s.slam * 19 + s.crouch * 3 - s.sleep * 12 + s.dash * 6 + s.air * -10 + breath * 1.6 + idle * 5 + sin(t * 0.8 + 1) * 3 * idle
	local head = bone("Head", trunk, A(rad(headUp + s.nod), s.look * (1 - math.max(s.charge, s.spit)) + rad(sin(t * 2.6) * 13) * s.roar, rad(sin(t * 0.55 + 0.8) * 5 * idle + sin(t * 2.6 + 0.7) * 7 * s.roar)))
	bone("Dentes", head, CFrame.identity)
	local glow = bone("Glow", head, CFrame.identity)
	local eyes = rig.Bones.Glow
	if eyes then -- olho molhado de verdade: liso e com um pouco de reflexo
		local look = Enum.Material.SmoothPlastic
		if rig.Parts[eyes.n].Material ~= look then
			rig.Parts[eyes.n].Material = look
			rig.Parts[eyes.n].Reflectance = 0.1
		end
	end
	-- pisca; aperta os olhos no rugido e na investida, e dorme ou cai de olho fechado
	Blink.step(rig.Eyes, math.clamp(t - rig.Time, 0, 0.1), 0.3 * math.max(s.roar, s.charge * 0.6, s.spit, s.dash, s.slam), math.clamp(math.max(s.sleep, s.fall) * 1.5, 0, 1))
	rig.Time = t
	bone("Fechado", glow, CFrame.identity) -- olho fechado de desenho: a placa cobre o olho por um instante
	local shut = rig.Bones.Fechado
	if shut then
		rig.Parts[shut.n].Transparency = if rig.Eyes.Shut > 0.55 then 0 else 1
	end
	local snarl = 8 * (1 - s.sleep) + 1.5 * math.abs(breath) -- de dentes à mostra o tempo todo; só fecha a boca dormindo
	local jaw = bone("Jaw", head, A(rad(-1 - snarl * (1 - s.gulp * 0.8) - (24 + s.roar * (9 + sin(t * 37) * 2) + s.charge * 6) * math.clamp(s.jaw, 0, 1)), 0, 0))
	bone("Presas", jaw, CFrame.identity)
	-- patas: cada mão tem um lugar no chão; o ombro e o cotovelo se ajeitam para ela chegar lá
	local free = math.clamp(math.max(s.air, s.dash), 0, 1)
	for i, leg in ipairs(rig.Legs) do
		local swing, lift = sin(s.phase + leg.beat), math.max(0, cos(s.phase + leg.beat))
		local move = V(0, lift * 3.4 * s.walk, -swing * STRIDE * s.walk)
		local tip = -lift * 24 * s.walk -- a ponta dos dedos cai quando a mão sai do chão
		if leg.front then
			move += V(leg.side * -3, 5, -6) * s.air + V(leg.side * -4, 3, -5) * s.dash + V(leg.side * -1.5, 0, -2) * s.sleep + V(leg.side * 2.4, 0, -1) * s.roar + V(leg.side * 1.5, 0, 2) * s.gulp + V(leg.side * 2, 0, -1) * s.charge
			tip -= 26 * free
			-- as duas patas: sobem abertas acima da cabeça, a direita um nada atrasada, e descem juntas lá na frente
			local up = math.clamp(s.rear * 1.15 - (if i == 2 then 0.15 * (1 - s.rear) else 0), 0, 1)
			move += V(leg.side * 1.5, 33, -9) * up + V(leg.side * -1, 0.3, -12) * s.slam
			tip += 62 * up
		else
			move += V(0, 4, 8) * s.air + V(0, 2, 8) * s.dash
			tip -= 50 * free
		end
		local spot = body:PointToObjectSpace((foot * CF((leg.foot + move) * k)).Position) / k
		spot = spot:Lerp(leg.foot + V(leg.side * -2, 2, 0), s.fall) -- caída, as patas vão com o corpo
		local way = spot - leg.hip
		local far = math.clamp(way.Magnitude, math.abs(leg.upper - leg.lower) + 0.4, leg.upper + leg.lower - 0.1)
		way = way.Unit
		local side = leg.bend - way * leg.bend:Dot(way)
		side = if side.Magnitude > 0.05 then side.Unit else leg.bend
		local along = (leg.upper ^ 2 - leg.lower ^ 2 + far * far) / (2 * far)
		local knee = leg.hip + way * along + side * math.sqrt(math.max(0, leg.upper ^ 2 - along * along))
		local wrist = leg.hip + way * far
		local rest, now = (leg.foot - leg.hip):Cross(leg.bend), way:Cross(side)
		local upper = axes(knee - leg.hip, now) * axes(leg.knee - leg.hip, rest):Inverse()
		local lower = axes(wrist - knee, now) * axes(leg.foot - leg.knee, rest):Inverse()
		local flat = body.Rotation:Inverse() * foot.Rotation * A(rad(tip), 0, 0)
		local base, ending = string.sub(leg.name, 1, -2), string.sub(leg.name, -1)
		for part, cf in pairs({ U = CF(leg.hip * k) * upper, D = CF(knee * k) * lower, P = CF(wrist * k) * flat:Lerp(lower, s.fall) }) do
			local name = base .. part .. ending
			local at = body * cf
			put(rig.Bones[name].n, at)
			rig.Frames[name] = at
		end
	end
	-- nove caudas: cada uma tem o seu ritmo; abrem em leque na fúria e no rugido, deitam para trás na corrida
	local anger = math.max(s.rage * 0.6, s.roar, s.charge, s.spit, s.rear * 0.8)
	local speed = 1 + s.rage * 0.8
	local aim = s.charge * s.charge * (3 - 2 * s.charge) -- quanto as caudas já apontam para a esfera
	local ball = FoxPose.mouth(rig)
	for _, tail in ipairs(rig.Tails) do
		-- as de cima deitam; as de baixo já estão perto do chão
		local flat = (s.dash * 30 + s.air * 22 + s.walk * 8 + s.sleep * 40 + s.fall * 30) * tail.rise
		local at = trunk * tail.base * A(rad(flat - anger * 9), rad(-tail.spread * anger * 4), 0)
		local bent: { Vector3 }? = nil
		if ball and aim > 0.01 then -- sobem por cima das costas e as pontas cercam a esfera, cada uma do seu lado
			local a = tail.spread
			local ring = rad(a * 118)
			local out = body:VectorToWorldSpace(V(sin(rad(a * 62)) * 1.05, cos(rad(a * 62)) * 0.8 + 0.25, 1.15 - math.abs(a) * 0.35)).Unit
			local around = body:VectorToWorldSpace(V(sin(ring), cos(ring) * 0.95 + 0.25, 0.4)).Unit
			local breathe = 1 + 0.12 * sin(t * 3 + tail.seed * 3)
			bent = arch(at.Position, out, ball + around * 11 * breathe * k, -around, SEGMENT * 9 * k)
		end
		for i = 1, FoxConfig.TailSegments do
			local wave = t * speed + tail.seed * 2.1 - i * 0.55
			local curl = CURL[i] * (1 + anger * 0.25) + s.charge * i * 1.5 -- carregando, as pontas se curvam para a frente
			local own = (math.clamp(tail.spread * 3, -1, 1) + 0.5 * sin(tail.seed * 4.3)) * (if i < 6 then -2 else 8) -- nenhuma cauda é igual à outra: cada uma faz o seu S
			at *= A(rad(-curl * (1 + 0.28 * sin(tail.seed * 6.1)) + sin(wave) * (0.9 + i * 0.62)), rad(own + sin(t * speed * 0.63 - i * 0.4 + tail.seed) * (0.4 + i * 0.36)), 0)
			local show = at
			if bent then
				local way = bent[i].Unit
				local x = at.RightVector - way * at.RightVector:Dot(way)
				if x.Magnitude > 0.05 then
					x = x.Unit
					show = at:Lerp(CFrame.fromMatrix(at.Position, x, way:Cross(x), way), aim)
				end
			end
			put(tail.first + i - 1, show)
			at = show
			at *= CF(0, 0, SEGMENT * k)
		end
	end
	return parts, frames
end

function FoxPose.destroy(rig: Rig)
	rig.Folder:Destroy()
end

return FoxPose
