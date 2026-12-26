--!strict
-- FoxPose (ModuleScript) — ReplicatedStorage > Modules > FoxPose
-- Monta e anima a raposa Enko no CLIENTE: corpo, cabeça, mandíbula, quatro patas com dois ossos e nove caudas independentes,
-- cada uma com nove gomos. `FoxPose.pose` recebe quanto cada movimento está ativo (0 a 1) e põe todas as peças no lugar.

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
export type Rig = { Folder: Folder, Parts: { BasePart }, Offsets: { CFrame }, Bones: { [string]: { step: CFrame, n: number, turn: Vector3? } }, Eyes: Blink.Eyes, Time: number, Tails: { Tail }, Size: number, Frames: { [string]: CFrame } }

local SEGMENT = 4.9 -- o mesmo SEG de tools/fauna/raposa.py: os gomos são fatias de uma cauda só
local CURL = { 0, 8, 11, 12, 10, 5, -4, -12, -14 } -- curva de cada gomo parado, em graus: sobe e a ponta vira para trás
local FAN = { { 0, 36 }, { 26, 28 }, { 31, 18 }, { 41, 5 }, { 45, -8 } } -- da cauda do meio para as de fora: quanto abre para o lado e quanto sobe na raiz (graus)
local KNEE = { 2, -7, 6, -9 } -- parada: quanto dobra a parte de baixo, medido para o pé ficar chato
local STANCE = { -7, 12, -6, 10 } -- parada, uma pata fica um pouco à frente da outra (graus)

function FoxPose.blank(): State
	return { walk = 0, phase = 0, jaw = 0, crouch = 0, air = 0, claw = 0, roar = 0, charge = 0, dash = 0, rage = 0, sleep = 0, fall = 0, look = 0, nod = 0 }
end

function FoxPose.new(size: number, parent: Instance): Rig
	local pieces = SeaMesh.pieces("Raposa")
	local folder = Instance.new("Folder")
	folder.Name = "Enko"
	local rig: Rig = { Folder = folder, Parts = {}, Offsets = {}, Bones = {}, Eyes = Blink.new(1.7), Time = 0, Tails = {}, Size = size, Frames = {} }
	for name, piece in pairs(pieces) do
		if not string.find(name, "Tail") then
			local part, offset = SeaMesh.clone(piece, size, folder)
			part.CastShadow = false -- desenho 2.5D: sem sombra em cima dela mesma (a do chão é feita por FoxClient). Line... = o contorno preto, preso na peça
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
		local base = CF(V(-a * 1.2, 5.6 - wide * 2.4, 16.6) * size) * A(0, rad(-math.sign(a) * open[1]), 0) * A(rad(-open[2]), 0, 0)
		table.insert(rig.Tails, { base = base, first = #rig.Parts + 1, spread = a, seed = k * 0.62, rise = math.clamp((open[2] + 8) / 44, 0, 1) })
		for i = 1, FoxConfig.TailSegments do -- cada gomo e, logo depois, o contorno dele
			for _, name in ipairs({ "Tail", "LineTail" }) do
				local piece = pieces[name .. i]
				local part = SeaMesh.clone(piece, size, folder)
				part.CastShadow = false
				table.insert(rig.Parts, part)
				table.insert(rig.Offsets, CF(piece.center * size))
			end
		end
	end
	folder.Parent = parent
	return rig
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
		local line = rig.Bones["Line" .. name]
		if line then
			put(line.n, cf)
		end
		rig.Frames[name] = cf
		return cf
	end
	local breath = sin(t * 1.6) * (1 - s.walk)
	local low = s.crouch * 4.5 + s.sleep * 9 + s.fall * 13
	local bob = math.abs(sin(s.phase)) * 1.1 * s.walk
	local shake = (s.roar + s.charge * 0.5) * sin(t * 46) * 0.25
	local pitch = s.crouch * -3 + s.air * 14 - s.roar * 9 + s.dash * -6 - s.charge * 6 + sin(s.phase * 2) * 2 * s.walk
	-- o corpo: a junta fica a 19 studs do chão
	local body = foot * CF(shake * k, (bob - low + breath * 0.22) * k, 0) * A(rad(pitch), 0, rad(sin(s.phase) * 2 * s.walk + s.fall * 62))
	local trunk = bone("Body", body, CFrame.identity)
	local headUp = s.roar * 26 + s.charge * 12 - s.crouch * 6 - s.sleep * 34 - s.dash * 10 + s.air * -16 + breath * 1.6
	local head = bone("Head", trunk, A(rad(headUp + s.nod), s.look, rad(sin(t * 0.7) * 2 * (1 - s.roar))))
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
	bone("Jaw", head, A(rad(-1 - 30 * math.clamp(s.jaw, 0, 1) - math.abs(breath)), 0, 0))
	-- patas: a de cima gira no ombro, a de baixo dobra no joelho; parada, os pés ficam no chão
	for i, name in ipairs({ "FrontL", "FrontR", "BackL", "BackR" }) do
		local front = i <= 2
		local swing = sin(s.phase + (if i == 1 or i == 4 then 0 else math.pi))
		local lift = math.max(0, cos(s.phase + (if i == 1 or i == 4 then 0 else math.pi)))
		local still = 1 - math.max(s.walk, s.crouch, s.air, s.dash, s.sleep, s.fall)
		local upper, lower = swing * 26 * s.walk + STANCE[i] * still, -lift * 34 * s.walk + KNEE[i] * still
		-- agachada e deitada: ângulos medidos para as patas ficarem inteiras no chão
		if front then
			upper += s.crouch * -48 + s.sleep * -80 + s.air * 58 + s.dash * 48 - pitch
			lower += s.crouch * 50 + s.sleep * 84 - s.air * 40 - s.dash * 20
			if i == 2 and s.claw > 0 then -- garra direita: ergue e desce rasgando
				local up = math.clamp(s.claw / 0.5, 0, 1)
				local down = math.clamp((s.claw - 0.5) / 0.5, 0, 1)
				upper += 96 * up - 62 * down
				lower += -58 * up + 46 * down
			end
		else
			upper += s.crouch * 70 + s.sleep * 108 - s.air * 52 - s.dash * 46 - pitch
			lower += s.crouch * -74 + s.sleep * -111 + s.air * 26 + s.dash * 18
		end
		local top = bone(string.sub(name, 1, -2) .. "U" .. string.sub(name, -1), trunk, A(rad(upper), 0, 0))
		bone(string.sub(name, 1, -2) .. "D" .. string.sub(name, -1), top, A(rad(lower), 0, 0))
	end
	-- nove caudas: cada uma tem o seu ritmo; abrem em leque na fúria e no rugido, deitam para trás na corrida
	local anger = math.max(s.rage * 0.6, s.roar, s.charge)
	local speed = 1.15 + s.rage * 0.9
	for _, tail in ipairs(rig.Tails) do
		-- as de cima deitam; as de baixo já estão perto do chão
		local flat = (s.dash * 30 + s.air * 22 + s.walk * 8 + s.sleep * 40 + s.fall * 30) * tail.rise
		local at = trunk * tail.base * A(rad(flat - anger * 9), rad(-tail.spread * anger * 4), 0)
		for i = 1, FoxConfig.TailSegments do
			local wave = t * speed + tail.seed * 2.1 - i * 0.55
			local curl = CURL[i] * (1 + anger * 0.25) + s.charge * i * 1.5 -- carregando, as pontas se curvam para a frente
			at *= A(rad(-curl + sin(wave) * (0.6 + i * 0.32)), rad(sin(wave * 0.63 + tail.seed) * (0.5 + i * 0.28)), 0)
			put(tail.first + i * 2 - 2, at)
			put(tail.first + i * 2 - 1, at)
			at *= CF(0, 0, SEGMENT * k)
		end
	end
	return parts, frames
end

function FoxPose.destroy(rig: Rig)
	rig.Folder:Destroy()
end

return FoxPose
