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
	jaw: number, crouch: number, air: number, claw: number, -- boca aberta, agachada, no ar, garra (0 = parada; 0,5 = erguida; 1 = bateu)
	roar: number, charge: number, dash: number, rage: number, sleep: number, fall: number,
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
	return { walk = 0, phase = 0, jaw = 0, crouch = 0, air = 0, claw = 0, roar = 0, charge = 0, dash = 0, rage = 0, sleep = 0, fall = 0, look = 0, nod = 0 }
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
	local idle = 1 - math.max(s.walk, s.crouch, s.air, s.dash, s.sleep, s.fall, s.charge)
	local low = idle * 4.2 + s.walk * 2.4 + s.crouch * 4 + s.sleep * 9 + s.fall * 1.5 + s.charge * 2 + s.roar * 1.2
	local bob = math.abs(sin(s.phase)) * 0.9 * s.walk
	local shake = (s.roar + s.charge * 0.5) * sin(t * 46) * 0.25
	local pitch = idle * -2.5 + s.crouch * -3 + s.air * 14 + s.roar * 6 + s.dash * -4 + s.charge * 3 + sin(s.phase * 2) * 2 * s.walk
	-- o corpo gira em volta do peito; parada, ela balança devagar de um lado para o outro, como quem escolhe a hora do bote
	local sway = sin(t * 0.55) * idle
	local PIVOT = V(0, 15, 0) * k
	local body = foot * CF(shake * k + sway * 1.3 * k, (bob - low + breath * 0.35) * k, sin(t * 0.8) * 0.7 * idle * k) * CF(PIVOT) * A(rad(pitch), rad(sway * -3), rad(sin(s.phase) * 3 * s.walk + s.fall * 62)) * CF(-PIVOT)
	local trunk = bone("Body", body, CFrame.identity)
	local headUp = s.roar * 24 + s.charge * 14 + s.crouch * 3 - s.sleep * 12 + s.dash * 6 + s.air * -10 + breath * 1.6 + idle * 5 + sin(t * 0.8 + 1) * 3 * idle
	local head = bone("Head", trunk, A(rad(headUp + s.nod), s.look, rad(sin(t * 0.55 + 0.8) * 5 * idle)))
	bone("Dentes", head, CFrame.identity)
	local glow = bone("Glow", head, CFrame.identity)
	local eyes = rig.Bones.Glow
	if eyes then -- olho comum quando calma; na fúria ele acende
		local look = if s.rage > 0.5 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		if rig.Parts[eyes.n].Material ~= look then
			rig.Parts[eyes.n].Material = look
		end
	end
	-- pisca; aperta os olhos no rugido e na investida, e dorme ou cai de olho fechado
	Blink.step(rig.Eyes, math.clamp(t - rig.Time, 0, 0.1), 0.3 * math.max(s.roar, s.charge, s.dash), math.clamp(math.max(s.sleep, s.fall) * 1.5, 0, 1))
	rig.Time = t
	bone("Fechado", glow, CFrame.identity) -- olho fechado de desenho: a placa cobre o olho por um instante
	local shut = rig.Bones.Fechado
	if shut then
		rig.Parts[shut.n].Transparency = if rig.Eyes.Shut > 0.55 then 0 else 1
	end
	local snarl = 8 * (1 - s.sleep) + 1.5 * math.abs(breath) -- de dentes à mostra o tempo todo; só fecha a boca dormindo
	local jaw = bone("Jaw", head, A(rad(-1 - snarl - 24 * math.clamp(s.jaw, 0, 1)), 0, 0))
	bone("Presas", jaw, CFrame.identity)
	-- patas: cada mão tem um lugar no chão; o ombro e o cotovelo se ajeitam para ela chegar lá
	local up, down = math.clamp(s.claw / 0.5, 0, 1), math.clamp((s.claw - 0.5) / 0.5, 0, 1)
	local free = math.clamp(math.max(s.air, s.dash), 0, 1)
	for i, leg in ipairs(rig.Legs) do
		local swing, lift = sin(s.phase + leg.beat), math.max(0, cos(s.phase + leg.beat))
		local move = V(0, lift * 3.4 * s.walk, -swing * STRIDE * s.walk)
		local tip = -lift * 24 * s.walk -- a ponta dos dedos cai quando a mão sai do chão
		if leg.front then
			move += V(leg.side * -3, 5, -6) * s.air + V(leg.side * -4, 3, -5) * s.dash + V(leg.side * -1.5, 0, -2) * s.sleep + V(leg.side * 1.2, 0, 0) * s.roar
			tip -= 26 * free
			if i == 2 and s.claw > 0 then -- garra direita: ergue ao lado da cabeça e desce rasgando para o meio
				move += V(1.5, 21, -1) * (up - down) + V(-9, 0.6, -8) * down
				tip += 58 * (up - down)
			end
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
	local anger = math.max(s.rage * 0.6, s.roar, s.charge)
	local speed = 1 + s.rage * 0.8
	for _, tail in ipairs(rig.Tails) do
		-- as de cima deitam; as de baixo já estão perto do chão
		local flat = (s.dash * 30 + s.air * 22 + s.walk * 8 + s.sleep * 40 + s.fall * 30) * tail.rise
		local at = trunk * tail.base * A(rad(flat - anger * 9), rad(-tail.spread * anger * 4), 0)
		for i = 1, FoxConfig.TailSegments do
			local wave = t * speed + tail.seed * 2.1 - i * 0.55
			local curl = CURL[i] * (1 + anger * 0.25) + s.charge * i * 1.5 -- carregando, as pontas se curvam para a frente
			local own = (math.clamp(tail.spread * 3, -1, 1) + 0.5 * sin(tail.seed * 4.3)) * (if i < 6 then -2 else 8) -- nenhuma cauda é igual à outra: cada uma faz o seu S
			at *= A(rad(-curl * (1 + 0.28 * sin(tail.seed * 6.1)) + sin(wave) * (0.9 + i * 0.62)), rad(own + sin(t * speed * 0.63 - i * 0.4 + tail.seed) * (0.4 + i * 0.36)), 0)
			put(tail.first + i - 1, at)
			at *= CF(0, 0, SEGMENT * k)
		end
	end
	return parts, frames
end

function FoxPose.destroy(rig: Rig)
	rig.Folder:Destroy()
end

return FoxPose
