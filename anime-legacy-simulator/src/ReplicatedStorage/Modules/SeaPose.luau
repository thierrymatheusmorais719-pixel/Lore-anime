--!strict
-- SeaPose (ModuleScript) — ReplicatedStorage > Modules > SeaPose
-- Monta e anima os bichos do mar no CLIENTE: cauda do tubarão, nadadeiras da tartaruga, braços do polvo e tentáculos do Kraken.
-- Cada bicho é uma lista de peças ancoradas; `pose` calcula onde cada uma fica e `SeaPose.flush` move todas de uma vez.

local Modules = script.Parent
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))

local SeaPose = {}
local Kraken = SeaLifeConfig.Kraken
local A, rad, sin, cos = CFrame.Angles, math.rad, math.sin, math.cos

export type Rig = {
	Species: string,
	Folder: Folder,
	Size: number,
	Parts: { BasePart },
	Offsets: { CFrame },
	Names: { string },
	Joints: { [string]: Vector3 },
	Seed: number,
	Arms: { { cf: CFrame, first: number } }?, -- primeira peça de cada braço
	Steps: { CFrame }?, -- distância até a próxima junta
	Bite: number, -- 0 = boca quase fechada, 1 = escancarada (tubarão)
}

local moveParts: { BasePart }, moveFrames: { CFrame } = {}, {}
local function place(part: BasePart, cf: CFrame)
	table.insert(moveParts, part)
	table.insert(moveFrames, cf)
end
function SeaPose.flush()
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
end

local OCTOPUS = { Arms = 8, Segments = 14, Length = 1.095, Shrink = 0.905, Start = 2.7, Height = 0.3 } -- o último gomo é a ponta (Tip)

local function chain(rig: Rig, pieces: SeaMesh.Pieces, arms: number, segments: number, length: number, shrink: number, start: number, height: number, tipFrom: number)
	rig.Arms, rig.Steps = {}, {}
	for i = 1, segments do
		(rig.Steps :: { CFrame })[i] = CFrame.new(0, 0, -length * shrink ^ (i - 1) * rig.Size)
	end
	for k = 1, arms do
		local angle = rad(22.5 + 45 * (k - 1)) -- 0 = frente; cresce para a esquerda do bicho
		local base = CFrame.new(Vector3.new(-sin(angle) * start, height, -cos(angle) * start) * rig.Size) * A(0, angle, 0)
		table.insert(rig.Arms :: { any }, { cf = base, first = #rig.Parts + 1 })
		for i = 1, segments do
			local piece = if i > tipFrom and pieces.Tip then pieces.Tip else pieces.Arm
			local part, offset = SeaMesh.clone(piece, rig.Size * shrink ^ (i - 1), rig.Folder)
			table.insert(rig.Parts, part)
			table.insert(rig.Offsets, offset)
			table.insert(rig.Names, "Arm")
		end
	end
end

function SeaPose.new(species: string, size: number, joints: { [string]: Vector3 }, parent: Instance): Rig
	local pieces = SeaMesh.pieces(species)
	local folder = Instance.new("Folder")
	folder.Name = species
	local rig: Rig = { Species = species, Folder = folder, Size = size, Parts = {}, Offsets = {}, Names = {}, Joints = joints, Seed = math.random() * 100, Arms = nil, Steps = nil, Bite = 0 }
	for name, piece in pairs(pieces) do
		if name ~= "Arm" and name ~= "Tip" then
			for _, side in ipairs(if name == "Eye" then { -1, 1 } else { 0 }) do
				local part, offset = SeaMesh.clone(piece, size, folder)
				table.insert(rig.Parts, part)
				table.insert(rig.Offsets, offset)
				table.insert(rig.Names, if side == 0 then name elseif side < 0 then "EyeL" else "EyeR")
			end
		end
	end
	if species == "Polvo" then
		chain(rig, pieces, OCTOPUS.Arms, OCTOPUS.Segments, OCTOPUS.Length, OCTOPUS.Shrink, OCTOPUS.Start, OCTOPUS.Height, OCTOPUS.Segments - 1)
	elseif species == "Kraken" then
		chain(rig, pieces, Kraken.Arms, Kraken.Segments, Kraken.SegmentLength, Kraken.Shrink, Kraken.ArmStart, Kraken.ArmHeight, 9)
	end
	folder.Parent = parent
	return rig
end

function SeaPose.destroy(rig: Rig)
	rig.Folder:Destroy()
end

--------------------------------------------------------------------------------
-- NADO: t = relógio, effort = quanto bate a cauda (0 a 1,5)
--------------------------------------------------------------------------------
local function limb(rig: Rig, name: string, t: number, effort: number): CFrame
	local species = rig.Species
	if species == "Tubarao" then
		if name == "Jaw" then -- mandíbula: respira devagar e abre toda na mordida
			return A(-rad(7 + 3 * sin(t * 1.6) + 34 * rig.Bite), 0, 0)
		end
		return A(0, sin(t * (3 + 3 * effort)) * (0.2 + 0.24 * effort), 0)
	elseif species == "Baleia" then
		if name == "Tail" then
			return A(sin(t * 1.7) * (0.08 + 0.08 * effort), 0, 0)
		end
		local side = if name == "FinL" then 1 else -1
		return A(0, side * 0.35, side * (0.35 + 0.22 * sin(t * 0.9 + 1)))
	elseif species == "Tartaruga" then
		local side = if name == "FinL" or name == "LegL" then 1 else -1
		if name == "LegL" or name == "LegR" then
			return A(0, side * (0.35 + 0.3 * sin(t * 2.1 + side)), side * 0.15)
		end
		return A(0.25 * cos(t * 2.1), side * (0.1 + 0.25 * cos(t * 2.1)), -side * 0.62 * sin(t * 2.1))
	end
	return A(0, sin(t * (9 + 8 * effort)) * (0.3 + 0.2 * effort), 0) -- peixes
end

function SeaPose.swim(rig: Rig, cf: CFrame, t: number, effort: number)
	t += rig.Seed
	local species, size = rig.Species, rig.Size
	local body = cf
	if species == "Tubarao" then
		body = cf * A(0, -sin(t * (3 + 3 * effort) + 0.9) * 0.07 * (1 + effort), 0)
	elseif species == "Palhaco" or species == "Cirurgiao" then
		body = cf * A(0, -sin(t * (9 + 8 * effort) + 0.7) * 0.12, 0)
	end
	for i, part in ipairs(rig.Parts) do
		local name = rig.Names[i]
		if name == "Arm" then
			break
		end
		local joint = rig.Joints[name]
		place(part, (if joint then body * CFrame.new(joint * size) * limb(rig, name, t, effort) else body) * rig.Offsets[i])
	end
	local arms, steps = rig.Arms, rig.Steps
	if arms and steps then -- polvo: os braços ondulam, cada um no seu tempo
		for k, arm in ipairs(arms) do
			local at = body * arm.cf
			local phase = t * 1.5 + k * 1.9
			for i = 1, #steps do
				local u = i * 10 / #steps -- posição no braço, de 0 a 10
				local curl = (if k % 2 == 0 then -4 + u * 4 else -10 + u * 4.6) + sin(phase - u * 0.55) * (7 + u * 0.9)
				at *= A(rad(curl * 10 / #steps), rad(sin(phase * 0.7 + u * 0.5) * 5), 0)
				local n = arm.first + i - 1
				place(rig.Parts[n], at * rig.Offsets[n])
				at *= steps[i]
			end
		end
	end
end

--------------------------------------------------------------------------------
-- KRAKEN: cada tentáculo mistura três posturas — solto, erguido e batendo na água
--------------------------------------------------------------------------------
export type ArmState = { raise: number, slam: number, yaw: number } -- 0 a 1, 0 a 1, radianos
local IDLE = {
	{ -6, -2, 4, 11, 18, 20, 18, 14, 10, 6, 14, 24, 30, 32, 32 },
	{ -4, 2, 9, 13, 15, 14, 10, 4, 0, -12, -26, -30, -32, -34, -34 },
}
local RAISE = { 22, 22, 18, 13, 8, 4, 2, 0, -4, -8, -12, -14, -14, -12, -10 }
local SLAM = { 14, 4, -6, -8, -5, -2, 0, 0, 0, 0, 1, 1, 2, 2, 2 }

-- base = centro na linha d'água, olhando para a frente; anger de 0 a 1; look = para onde os olhos miram
function SeaPose.kraken(rig: Rig, base: CFrame, t: number, arms: { ArmState }, anger: number, look: Vector3?)
	local size = rig.Size
	local sway = base * CFrame.new(0, sin(t * 0.8) * 1.6, 0) * A(sin(t * 0.63) * 0.025 + anger * 0.03 * sin(t * 9), 0, sin(t * 0.5) * 0.03)
	for i, part in ipairs(rig.Parts) do
		local name = rig.Names[i]
		if name == "Arm" then
			break
		elseif name == "EyeL" or name == "EyeR" then
			local side = if name == "EyeL" then -1 else 1
			local at = sway * CFrame.new(Vector3.new(side * 11.8, 48.8, -14.4) * size)
			local yaw, pitch = -side * 0.24, 0
			if look then
				local rel = at:PointToObjectSpace(look)
				yaw = math.clamp(math.atan2(-rel.X, -rel.Z), -0.42, 0.42)
				pitch = math.clamp(math.atan2(rel.Y, math.sqrt(rel.X * rel.X + rel.Z * rel.Z)), -0.35, 0.25)
			end
			place(part, at * A(0, yaw, 0) * A(pitch, 0, 0) * rig.Offsets[i])
		else
			place(part, sway * rig.Offsets[i])
		end
	end
	for k, arm in ipairs(rig.Arms or {}) do
		local state = arms[k]
		local idle, slam, raise = IDLE[k % 2 + 1], state.slam, state.raise
		local loose = 1 - math.max(slam, raise)
		local at = sway * arm.cf * A(0, state.yaw * math.max(slam, raise), 0)
		local phase = t * (1 + anger * 0.8) + k * 1.7
		for i = 1, #(rig.Steps :: { CFrame }) do
			local free = idle[i] + sin(phase - i * 0.42) * (3 + i * 0.55)
			local pitch = free * loose + RAISE[i] * raise * (1 - slam) + SLAM[i] * slam
			local yaw = sin(phase * 0.6 + i * 0.4) * 5 * (loose + 0.15)
			at *= A(rad(pitch), rad(yaw), 0)
			local n = arm.first + i - 1
			place(rig.Parts[n], at * rig.Offsets[n])
			at *= (rig.Steps :: { CFrame })[i]
		end
	end
end

return SeaPose
