--!strict
-- FoxPose (ModuleScript) — ReplicatedStorage > Modules > FoxPose
-- Monta a raposa Enko no CLIENTE com o modelo do arquivo .blend enviado pelo dono do jogo (SeaMeshes/Raposa*) e toca a animação que veio
-- nele (RaposaMovimento). Cada osso do esqueleto é uma peça. Nos golpes o corpo inteiro se inclina e a animação corre até o quadro de boca aberta.
-- A raposa anterior está guardada em guardado/raposa_antiga.

local Modules = script.Parent
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))
local FoxConfig = require(Modules:WaitForChild("FoxConfig"))
local Movimento = require(Modules:WaitForChild("RaposaMovimento"))
local CarMesh = require(Modules:WaitForChild("CarMesh"))

local FoxPose = {}
local A, rad, V, CF = CFrame.Angles, math.rad, Vector3.new, CFrame.new

export type State = {
	walk: number, phase: number, -- força e fase do passo
	jaw: number, crouch: number, air: number, rear: number, slam: number, -- boca aberta, agachada, no ar, de pé, e as patas cravadas no chão
	gulp: number, roar: number, charge: number, spit: number, -- puxa o ar, ruge, junta a esfera e arremessa
	dash: number, rage: number, sleep: number, fall: number,
	look: number, nod: number, -- para onde a cabeça vira
}
export type Rig = { Folder: Folder, Parts: { BasePart }, Offsets: { CFrame }, Owners: { number }, Bones: { [string]: { n: number } }, Tails: { { first: number } }, Frames: { [string]: CFrame }, Size: number, Clock: number, Last: number }

FoxPose.Stride = 5
local OPEN = 61 / 24 -- segundo da animação do arquivo em que a boca está aberta (quadro 62)
local HIND = V(0, 0, 38) -- onde as patas de trás pisam: o corpo se ergue em volta daqui
local FANG = V(0, 14, -52) -- na frente da boca

local slot: { [string]: number } = {}
for i, name in ipairs(Movimento.Bones) do
	slot[name] = i
end
local clip = Movimento.Clips[1]
local keys: { { CFrame } } = {}
do
	local data, at = CarMesh.decode(clip.Data), 0
	for f = 1, clip.Frames do
		local pose = table.create(#Movimento.Bones)
		for i = 1, #Movimento.Bones do
			local function read(k: number): number
				return buffer.readi16(data, at + k * 2)
			end
			pose[i] = CF(read(0) / 200, read(1) / 200, read(2) / 200, read(3) / 32767, read(4) / 32767, read(5) / 32767, read(6) / 32767)
			at += 14
		end
		keys[f] = pose
	end
end

function FoxPose.blank(): State
	return { walk = 0, phase = 0, jaw = 0, crouch = 0, air = 0, rear = 0, slam = 0, gulp = 0, roar = 0, charge = 0, spit = 0, dash = 0, rage = 0, sleep = 0, fall = 0, look = 0, nod = 0 }
end

function FoxPose.new(size: number, parent: Instance): Rig
	local folder = Instance.new("Folder")
	folder.Name = "Enko"
	local rig: Rig = { Folder = folder, Parts = {}, Offsets = {}, Owners = {}, Bones = {}, Tails = {}, Frames = {}, Size = size, Clock = 0, Last = 0 }
	for name, piece in pairs(SeaMesh.pieces("Raposa")) do
		local part, offset = SeaMesh.clone(piece, size, folder)
		part.CastShadow = false -- a do chão é feita por FoxClient; a luz do arquivo já está na pintura
		table.insert(rig.Parts, part)
		table.insert(rig.Offsets, offset)
		local bone = if string.find(name, "Olhos") then "Cabeca" else (string.gsub(name, "^%w+%-", ""))
		table.insert(rig.Owners, slot[bone] or 1)
		if name == bone then
			rig.Bones[bone] = { n = #rig.Parts }
		end
	end
	rig.Bones.Body = rig.Bones.Quadril or { n = 1 }
	for k = 1, FoxConfig.Tails do
		local last = rig.Bones["C0" .. k .. "_5"] or rig.Bones.Body
		rig.Tails[k] = { first = last.n - FoxConfig.TailSegments + 1 }
	end
	folder.Parent = parent
	return rig
end

-- onde a esfera fica: na frente da boca, seguindo a cabeça
function FoxPose.mouth(rig: Rig): Vector3?
	local head = rig.Frames.Cabeca
	return if head then head * (FANG * rig.Size) else nil
end
-- ponta da cauda `i` (de 1 a 9)
function FoxPose.tip(rig: Rig, i: number): Vector3
	local name = "C0" .. i .. "_5"
	local at = rig.Frames[name]
	return if at then at * (Movimento.Joints[name .. "Ponta"] * rig.Size) else Vector3.zero
end

local frames: { CFrame } = {}
local bones: { CFrame } = {}
-- `foot` = lugar no chão, olhando para a frente; `t` = relógio. Devolve as peças e onde cada uma vai
function FoxPose.pose(rig: Rig, foot: CFrame, t: number, s: State): ({ BasePart }, { CFrame })
	local dt = if rig.Last > 0 then math.clamp(t - rig.Last, 0, 0.1) else 0
	rig.Last = t
	local long, k = clip.Time, rig.Size
	if s.jaw > 0.5 then -- corre pela animação até o quadro de boca aberta, pelo lado mais perto, e fica ali
		local gap = (OPEN - rig.Clock + long / 2) % long - long / 2
		rig.Clock += math.clamp(gap, -dt * 7, dt * 7)
	else
		rig.Clock += dt * (1 + s.rage * 0.5) * (1 - s.sleep * 0.7) * (1 - s.fall)
	end
	rig.Clock %= long
	local x = rig.Clock / long * clip.Frames
	local i = math.floor(x)
	local from, to, mix = keys[i % clip.Frames + 1], keys[(i + 1) % clip.Frames + 1], x - i
	-- o corpo inteiro: ergue a frente antes da pancada, desce com ela (nunca abaixo do chão) e tomba quando cai
	local pitch = s.rear * 13 + s.air * 6 + s.charge * 7 + s.gulp * 3
	local hind = HIND * k
	local body = foot * CF(hind) * A(rad(pitch), 0, 0) * CF(-hind) * CF(0, -s.sleep * 2 * k, 0) * CF(0, s.fall * 9 * k, 0) * A(0, 0, rad(s.fall * 82))
	for n, name in ipairs(Movimento.Bones) do
		local pose = from[n]:Lerp(to[n], mix)
		local at = body * (CF(pose.Position * k) * pose.Rotation)
		bones[n] = at
		rig.Frames[name] = at
	end
	rig.Frames.Head = rig.Frames.Cabeca * CF(Movimento.Joints.Cabeca * k)
	for n, owner in ipairs(rig.Owners) do
		frames[n] = bones[owner] * rig.Offsets[n]
	end
	return rig.Parts, frames
end

function FoxPose.destroy(rig: Rig)
	rig.Folder:Destroy()
end

return FoxPose
