--!strict
--!optimize 2
-- SeaPose (ModuleScript) — ReplicatedStorage > Modules > SeaPose
-- Monta e anima os bichos do mar no CLIENTE. O corpo é uma fila de vértebras: uma onda corre da cabeça até a cauda, e nas
-- curvas a cauda chega atrasada, como num bicho de verdade. Nadadeiras e braços também dobram em gomos.
-- `swim` calcula onde cada peça fica e `SeaPose.flush` move todas de uma vez.

local Modules = script.Parent
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))

local Blink = require(Modules:WaitForChild("Blink"))
local MountConfig = require(Modules:WaitForChild("MountConfig"))
local Visao = require(Modules:WaitForChild("Visao"))

local SeaPose = {}
local Kraken = SeaLifeConfig.Kraken
local A, rad, sin, cos = CFrame.Angles, math.rad, math.sin, math.cos

type Link = { parent: number, step: CFrame, kind: string, index: number, count: number, side: number, turn: Vector3? }
export type Rig = {
	Species: string,
	Folder: Folder,
	Size: number,
	Parts: { BasePart },
	Offsets: { CFrame },
	Names: { string },
	Links: { Link }, -- como cada peça se prende na outra (mesma ordem de Parts)
	Frames: { CFrame }, -- onde cada peça ficou no último quadro
	Phase: number, -- fase da batida; anda com o tempo, então mudar o ritmo não dá tranco
	Clock: number,
	Last: CFrame?,
	Turn: number, -- quanto está virando (radianos por segundo, suavizado)
	Lift: number, -- quanto está subindo ou descendo o focinho
	Effort: number,
	Floor: number?, -- altura do chão: os braços do polvo se deitam nele
	Stream: number, -- 0 = andando, 1 = nadando a jato, com os braços para trás
	Seed: number,
	Arms: { { cf: CFrame, first: number } }?, -- primeira peça de cada braço
	Beard: { { root: CFrame, first: number, steps: { CFrame } } }?, -- barba do Kraken, presa na mandíbula
	Steps: { CFrame }?, -- distância até a próxima junta
	Hold: number?, -- peça que fica firme (a da sela); o resto do corpo ondula em volta dela
	HoldRest: CFrame?, -- onde ela fica com o bicho parado
	Eyes: Blink.Eyes?, -- quem tem pálpebra pisca
	Bell: Vector3?, -- tamanho do sino da água-viva em repouso
	Fear: number, -- susto: arregala os olhos
	Loose: boolean?, -- bicho solto no mar: fora da tela o corpo não é recalculado (quem chama usa Visao.look antes)
	Reach: number?, -- raio que cobre o corpo inteiro
	Shown: Vector3?, -- onde o corpo foi desenhado pela última vez
	Bite: number, -- 0 = boca quase fechada, 1 = escancarada (tubarão)
}

local moveParts: { BasePart }, moveFrames: { CFrame } = {}, {}
local function place(part: BasePart, cf: CFrame)
	table.insert(moveParts, part)
	table.insert(moveFrames, cf)
end
SeaPose.place = place -- LandPose usa a mesma fila
function SeaPose.flush()
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
end

-- para miniaturas: em vez de mover no mundo, põe cada peça no lugar na hora
function SeaPose.settle()
	for i, part in ipairs(moveParts) do
		part.CFrame = moveFrames[i]
	end
	table.clear(moveParts)
	table.clear(moveFrames)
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

-- barba: onde cada fio nasce (a mesma lista de tools/fauna/kraken.py), grossura e quantos gomos
local BEARD = { { 3.6, 17.6, -22.4, 2.1, 8 }, { 9, 18.4, -19.4, 2.5, 9 }, { 14.4, 20.4, -13.4, 2.3, 8 }, { 17.8, 23, -5, 2, 7 } }
local BEARD_SHRINK = 0.87
local function beard(rig: Rig, pieces: SeaMesh.Pieces)
	local piece, jaw = pieces.Barb, pieces.Jaw
	if not piece or not jaw then
		return
	end
	local list = {}
	for _, b in ipairs(BEARD) do
		for _, side in ipairs({ -1, 1 }) do
			local at = Vector3.new(b[1] * side, b[2], b[3])
			local one = { root = CFrame.new((at - jaw.joint) * rig.Size) * A(0, math.atan2(-at.X, -at.Z), 0) * A(rad(14), 0, 0), first = #rig.Parts + 1, steps = {} :: { CFrame } }
			for i = 1, b[5] do
				local thick = b[4] * BEARD_SHRINK ^ (i - 1) * rig.Size
				local part, offset = SeaMesh.clone(piece, thick, rig.Folder)
				table.insert(rig.Parts, part)
				table.insert(rig.Offsets, offset)
				table.insert(rig.Names, "Barb")
				one.steps[i] = CFrame.new(0, 0, -2 * thick)
			end
			table.insert(list, one)
		end
	end
	rig.Beard = list
end

-- "S7" = vértebra 7; "FinL2" = segundo gomo da nadadeira esquerda; o resto é uma peça só
local function read(name: string): (string, number, number)
	local spine = string.match(name, "^S(%d+)$")
	if spine then
		return "Spine", (tonumber(spine) or 2) - 1, 0
	end
	local tentacle, segment = string.match(name, "^T(%d+)_(%d+)$") -- água-viva: tentáculo e gomo
	if tentacle and segment then
		return "Tentacle", tonumber(segment) or 1, tonumber(tentacle) or 1
	end
	local throat = string.match(name, "^Gola(%d+)$")
	if throat then
		return "Throat", tonumber(throat) or 1, 0
	end
	local limb, side, number = string.match(name, "^(%a-)([LR])(%d*)$")
	if limb == "Fin" or limb == "Leg" then
		return limb, tonumber(number) or 1, if side == "L" then -1 else 1
	end
	return name, 1, 0
end

-- quanto a piscada demora: bicho grande é mais lento
local SLOW: { [string]: number } = { Kraken = 2.2, Baleia = 3, Orca = 1.7, Tubarao = 1.6, TubaraoBranco = 1.7, TubaraoMartelo = 1.5, ArraiaManta = 1.7, Polvo = 1.8, Tartaruga = 2, Dragao = 1.4, Urso = 1.3, Coruja = 1.2, Esquilo = 0.8 }

function SeaPose.new(species: string, size: number, parent: Instance): Rig
	local pieces = SeaMesh.pieces(species)
	local folder = Instance.new("Folder")
	folder.Name = species
	local rig: Rig = { Species = species, Folder = folder, Size = size, Parts = {}, Offsets = {}, Names = {}, Links = {}, Frames = {}, Phase = math.random() * 6.28, Clock = 0, Last = nil,
		Turn = 0, Lift = 0, Effort = 0.4, Floor = nil, Stream = 0, Seed = math.random() * 100, Arms = nil, Beard = nil, Steps = nil, Eyes = nil, Bell = nil, Fear = 0, Bite = 0 }
	local names = {}
	for name in pairs(pieces) do
		if name ~= "Arm" and name ~= "Tip" and name ~= "Barb" then
			table.insert(names, name)
		end
	end
	table.sort(names, function(a, b)
		return pieces[a].order < pieces[b].order
	end)
	local where, longest = {}, {}
	for _, name in ipairs(names) do
		local piece = pieces[name]
		for _, side in ipairs(if name == "Eye" then { -1, 1 } else { 0 }) do
			local part, offset = SeaMesh.clone(piece, size, folder)
			table.insert(rig.Parts, part)
			table.insert(rig.Offsets, offset)
			table.insert(rig.Names, if side == 0 then name elseif side < 0 then "EyeL" else "EyeR")
			local kind, index, hand = read(name)
			local up = piece.parent
			table.insert(rig.Links, { parent = if up then where[up] else 0, step = CFrame.new((piece.joint - (if up then pieces[up].joint else Vector3.zero)) * size), kind = kind, index = index, count = 1, side = hand, turn = piece.turn })
			if piece.turn and not rig.Eyes then
				rig.Eyes = Blink.new(SLOW[species] or 1)
			end
			where[name] = #rig.Parts
			longest[kind] = math.max(longest[kind] or 1, index)
		end
	end
	for _, link in ipairs(rig.Links) do
		link.count = longest[link.kind]
	end
	if species == "Polvo" then
		chain(rig, pieces, OCTOPUS.Arms, OCTOPUS.Segments, OCTOPUS.Length, OCTOPUS.Shrink, OCTOPUS.Start, OCTOPUS.Height, OCTOPUS.Segments - 1)
	elseif species == "Kraken" then
		chain(rig, pieces, Kraken.Arms, Kraken.Segments, Kraken.SegmentLength, Kraken.Shrink, Kraken.ArmStart, Kraken.ArmHeight, 9)
		beard(rig, pieces)
	end
	folder.Parent = parent
	return rig
end

-- prende uma peça de outra malha (sela, rédea) numa peça do corpo. As medidas das duas malhas são as mesmas
function SeaPose.attach(rig: Rig, species: string, name: string, on: string)
	local piece = SeaMesh.pieces(species)[name]
	local at = table.find(rig.Names, on)
	if not piece or not at then
		return
	end
	local part, offset = SeaMesh.clone(piece, rig.Size, rig.Folder)
	table.insert(rig.Parts, part)
	table.insert(rig.Offsets, offset)
	table.insert(rig.Names, "Gear")
	table.insert(rig.Links, { parent = at, step = CFrame.identity, kind = "Gear", index = 1, count = 1, side = 0 })
end

-- deixa uma peça firme no lugar de repouso (quem monta senta nela)
function SeaPose.hold(rig: Rig, name: string)
	local at = table.find(rig.Names, name)
	if at then
		local rest, i = CFrame.identity, at
		while i > 0 do
			rest = rig.Links[i].step * rest
			i = rig.Links[i].parent
		end
		rig.Hold, rig.HoldRest = at, rest
	end
end

-- uma montaria inteira: corpo, sela e a peça firme
function SeaPose.mount(mount: MountConfig.Mount, size: number, parent: Instance): Rig
	local rig = SeaPose.new(mount.Species, size, parent)
	for _, gear in ipairs(mount.Gear) do
		SeaPose.attach(rig, gear.Species, gear.Piece, gear.On)
	end
	if mount.Hold then
		SeaPose.hold(rig, mount.Hold)
	end
	return rig
end

function SeaPose.destroy(rig: Rig)
	rig.Folder:Destroy()
end

--------------------------------------------------------------------------------
-- NADO. Beat = batidas por segundo com esforço 0 e 1; Wave = quanto a cauda abre (radianos somados na coluna inteira);
-- Vertical = bate a cauda para cima e para baixo (baleia e orca)
-- Delay = atraso da onda da cabeça até a cauda; Head = quanto a cabeça balança; Lag = atraso da cauda nas curvas; Bank = inclina na curva
--------------------------------------------------------------------------------
type Style = { Beat: Vector2, Wave: Vector2, Delay: number, Head: number, Lag: number, Bank: number, Vertical: boolean? }
local STYLE: { [string]: Style } = {
	Tubarao = { Beat = Vector2.new(0.42, 1.15), Wave = Vector2.new(0.75, 1.5), Delay = 3.1, Head = 0.07, Lag = 0.75, Bank = 0.3 },
	TubaraoBranco = { Beat = Vector2.new(0.42, 1.15), Wave = Vector2.new(0.75, 1.5), Delay = 3.1, Head = 0.07, Lag = 0.75, Bank = 0.3 },
	TubaraoMartelo = { Beat = Vector2.new(0.46, 1.2), Wave = Vector2.new(0.8, 1.55), Delay = 3.2, Head = 0.1, Lag = 0.7, Bank = 0.42 },
	Baleia = { Beat = Vector2.new(0.2, 0.42), Wave = Vector2.new(0.35, 0.85), Delay = 2.4, Head = 0.03, Lag = 1.1, Bank = 0.5, Vertical = true },
	Orca = { Beat = Vector2.new(0.35, 0.95), Wave = Vector2.new(0.4, 1.05), Delay = 2.3, Head = 0.04, Lag = 0.9, Bank = 0.55, Vertical = true },
	Golfinho = { Beat = Vector2.new(0.6, 1.9), Wave = Vector2.new(0.45, 1.1), Delay = 2.4, Head = 0.05, Lag = 0.6, Bank = 0.6, Vertical = true },
	CavaloMarinho = { Beat = Vector2.new(0.2, 0.5), Wave = Vector2.new(0, 0), Delay = 0, Head = 0, Lag = 0.3, Bank = 0.15 },
	ArraiaManta = { Beat = Vector2.new(0.2, 0.5), Wave = Vector2.new(0.25, 0.5), Delay = 2.2, Head = 0.02, Lag = 0.7, Bank = 0.8 },
	Palhaco = { Beat = Vector2.new(1.1, 4.4), Wave = Vector2.new(0.45, 1.5), Delay = 2.7, Head = 0.11, Lag = 0.3, Bank = 0.12 },
	Cirurgiao = { Beat = Vector2.new(0.9, 3.8), Wave = Vector2.new(0.4, 1.35), Delay = 2.4, Head = 0.08, Lag = 0.28, Bank = 0.12 },
	Tartaruga = { Beat = Vector2.new(0.24, 0.6), Wave = Vector2.new(0, 0), Delay = 0, Head = 0, Lag = 0.5, Bank = 0.3 },
	PeixeEspada = { Beat = Vector2.new(0.7, 2.6), Wave = Vector2.new(0.5, 1.15), Delay = 2.3, Head = 0.045, Lag = 0.4, Bank = 0.6 },
	AguaViva = { Beat = Vector2.new(0.3, 0.75), Wave = Vector2.new(0, 0), Delay = 0, Head = 0, Lag = 0.3, Bank = 0 },
	Polvo = { Beat = Vector2.new(0.24, 0.9), Wave = Vector2.new(0, 0), Delay = 0, Head = 0, Lag = 0.4, Bank = 0 },
}
local clamp = math.clamp

-- desce depressa e sobe devagar: a batida de nadadeira não é um pêndulo
local function stroke(phase: number): number
	return sin(phase + 0.42 * sin(phase))
end

-- sino da água-viva: fecha depressa e abre devagar (0 = aberto, 1 = apertado)
function SeaPose.squeeze(phase: number): number
	local k = (phase / (2 * math.pi)) % 1
	return if k < 0.3 then sin(k / 0.3 * math.pi / 2) ^ 2 else cos((k - 0.3) / 0.7 * math.pi / 2) ^ 2
end

local function bend(rig: Rig, style: Style, link: Link): CFrame
	if link.turn and rig.Eyes then
		return Blink.lid(rig.Eyes, link.turn)
	end
	local kind, side, phase, clock = link.kind, link.side, rig.Phase, rig.Clock
	local effort = rig.Effort
	local u = link.index / link.count -- 0 = perto do corpo, 1 = ponta
	if kind == "Spine" then
		if rig.Species == "Polvo" then -- manto: respira, balança e pende para trás quando anda
			local sway = 0.045 + 0.03 * effort
			return A(sin(clock * 0.9 - u * 1.4) * sway + 0.05 * (1 - rig.Stream), 0, sin(clock * 0.63 - u * 1.7) * sway - clamp(rig.Turn * 0.08, -0.08, 0.08))
		end
		if rig.Species == "CavaloMarinho" then -- o rabo enrola e desenrola devagar
			return A(0.03 + 0.055 * sin(clock * 0.8 + rig.Seed - u * 1.2), 0, 0.02 * sin(clock * 0.6 - u * 2))
		end
		-- a onda cresce até a cauda; as primeiras vértebras quase não mexem
		local swing = (style.Wave.X + (style.Wave.Y - style.Wave.X) * effort) * (0.25 + 1.6 * u * u) / link.count
		local wave = sin(phase - u * style.Delay) * swing
		local yaw = -clamp(rig.Turn * style.Lag, -0.95, 0.95) * (0.6 + 0.8 * u) / link.count
		local pitch = -clamp(rig.Lift * style.Lag, -0.6, 0.6) * (0.6 + 0.8 * u) / link.count
		if style.Vertical then -- baleia bate a cauda para cima e para baixo
			return A(pitch + wave, yaw, 0)
		end
		return A(pitch, yaw + wave, 0)
	elseif kind == "Tentacle" then -- a onda do aperto desce pelo tentáculo; os oito de fora abrem mais que os babados do meio
		local outer = side <= 8
		local angle = rad(if outer then 22.5 + 45 * (side - 1) else 45 + 90 * (side - 9))
		local axis = Vector3.new(cos(angle), 0, -sin(angle)) -- gira a ponta para fora do sino
		local pull = SeaPose.squeeze(phase - link.index * 0.75)
		local open = (if outer then 0.2 else 0.08) * (1 - link.index * 0.12) - (if outer then 0.34 else 0.16) * pull * (if link.index == 1 then 1 else -0.35)
		local drift = (0.06 + 0.035 * link.index) * sin(clock * 0.9 + side * 1.7 - link.index * 0.9)
		return CFrame.fromAxisAngle(axis, open + drift) * A(0.05 * sin(clock * 0.6 + side - link.index), 0, 0.05 * cos(clock * 0.7 + side * 2 - link.index))
	elseif kind == "Jaw" or kind == "Throat" then -- respira devagar e abre toda na mordida; a pele da garganta acompanha, cada dobra um pouco menos
		local share = if kind == "Jaw" then 1 else 1 - link.index / (link.count + 1)
		return A(-rad(7 + 3 * sin(clock * 1.6) + 34 * rig.Bite) * share, 0, 0)
	elseif kind == "Dorsal" then -- cavalo-marinho: é a nadadeira das costas, tremendo depressa, que empurra
		return A(0, 0.3 * sin(clock * 26), 0.06 * sin(clock * 26 - 1))
	elseif kind == "Neck" or kind == "Head" then -- tartaruga: a cabeça espia os lados e se antecipa na curva
		local look = sin(clock * 0.37) * 0.16 + sin(clock * 0.83 + 1) * 0.07 + clamp(rig.Turn * 0.3, -0.25, 0.25)
		return A(0.06 * sin(clock * 0.51) + 0.045 * sin(phase - 0.6) - clamp(rig.Lift * 0.25, -0.2, 0.2), look, 0)
	elseif kind == "Fin" then
		local species = rig.Species
		if species == "Baleia" then -- asas compridas: sobem e descem devagar, com a ponta sempre atrasada
			local beat = stroke(phase * 0.5 - (link.index - 1) * 0.5)
			if link.index == 1 then
				return A(0.12 * cos(phase * 0.5), -side * (0.32 + 0.1 * sin(clock * 0.31)), -side * (0.3 + 0.2 * beat + side * rig.Turn * 0.25))
			end
			return A(0, -side * 0.05, side * (0.055 + 0.075 * beat))
		elseif species == "Tartaruga" then -- voo: puxa para baixo com força, volta de lado e plana um instante
			local beat = stroke(phase - (link.index - 1) * 0.5)
			local wide = 0.35 + 0.5 * effort
			if link.index == 1 then
				local speed = cos(phase)
				return A(0.42 * speed * wide, -side * (0.12 - 0.3 * speed * wide), side * (0.1 + 0.62 * beat * wide) - rig.Turn * 0.1)
			end
			return A(0.05 * cos(phase - link.index * 0.5), -side * 0.05, side * 0.27 * beat * wide)
		elseif species == "Orca" or species == "Golfinho" then -- remos largos: abrem e fecham devagar e viram o leme nas curvas
			local beat = stroke(phase * 0.5)
			return A(0.12 * cos(phase * 0.5) + side * clamp(rig.Turn * 0.2, -0.25, 0.25), -side * (0.12 + 0.1 * beat), side * 0.16 * beat)
		elseif species == "ArraiaManta" then -- voo: a batida nasce no ombro e corre até a ponta da asa
			local beat = stroke(phase - (link.index - 1) * 0.62)
			local wide = 0.55 + 0.6 * effort
			return A(0.05 * cos(phase - link.index * 0.62) * wide, 0, side * ((0.13 + 0.05 * link.index) * beat * wide - 0.03) - rig.Turn * 0.05)
		elseif species == "Tubarao" or species == "TubaraoBranco" or species == "TubaraoMartelo" then -- asas quase firmes: inclinam para virar e para subir
			return A(clamp(rig.Lift * 0.35, -0.25, 0.25) + side * clamp(rig.Turn * 0.12, -0.2, 0.2), 0, side * (0.05 * sin(phase * 0.5 + 1) - 0.04) + clamp(rig.Turn * 0.12, -0.16, 0.16))
		end
		-- peixinhos remam com as nadadeiras do lado, mais ainda quando estão devagar
		local paddle = sin(clock * (7 + 5 * effort) + side * 0.9)
		return A(0.12 * paddle, -side * (0.25 + 0.34 * paddle * (1.15 - 0.6 * effort)), side * 0.16 * cos(clock * 7 + side))
	elseif kind == "Leg" then -- pernas da tartaruga: leme e remo
		local kick = sin(phase + side * 0.5 - (link.index - 1) * 0.7)
		return A(0.1 * kick, -side * (0.14 + 0.16 * kick) + clamp(rig.Turn * 0.35, -0.35, 0.35) / link.count, side * (0.05 + 0.12 * kick))
	end
	return CFrame.identity
end

-- polvo: cada braço ondula no seu tempo, se deita no chão e, no jato, todos se juntam para trás
local function octopusArms(rig: Rig, body: CFrame)
	local arms, steps = rig.Arms, rig.Steps
	if not arms or not steps then
		return
	end
	local count, floor, stream, clock = #steps, rig.Floor, rig.Stream, rig.Clock
	for k, arm in ipairs(arms) do
		local at = body * arm.cf
		local walk = rig.Phase + k * 2.4 -- braços vizinhos nunca andam juntos
		local reach = sin(walk)
		for i = 1, count do
			local u = i / count
			local crawl = (if k % 2 == 0 then -5 else -9) + u * u * (if k % 3 == 0 then 62 else 40) + sin(walk - u * 6) * (6 + 15 * u) + reach * 7 * (1 - u)
			local side = sin(clock * 0.8 + k * 1.9 - u * 5.2) * (5 + 13 * u) + cos(walk) * 6 * (1 - u)
			local trail = -26 * math.max(0, 1 - u * 2.6) + sin(rig.Phase * 1.5 - u * 4) * (3 + 6 * u) - 5 * sin(rig.Phase * 1.5) * (1 - u)
			at *= A(rad(crawl + (trail - crawl) * stream) * 10 / count, rad(side * (1 - stream * 0.75)) * 10 / count, 0)
			if floor then -- não atravessa a areia: dobra o gomo para cima o quanto falta
				local long = -steps[i].Z
				local low = (at * steps[i]).Y - (floor + 0.55 * rig.Size * OCTOPUS.Shrink ^ i)
				if low < 0 then
					at *= A(math.asin(math.min(0.95, -low / long)), 0, 0)
				end
			end
			local n = arm.first + i - 1
			place(rig.Parts[n], at * rig.Offsets[n])
			at *= steps[i]
		end
	end
end

-- cf = onde o bicho está; effort = quanto se esforça (0 = planando, 1 = nadando forte)
function SeaPose.swim(rig: Rig, cf: CFrame, dt: number, effort: number)
	local style = STYLE[rig.Species]
	local last = rig.Last or cf
	rig.Last = cf
	if dt > 0 then
		local before = last:VectorToObjectSpace(cf.LookVector) -- para onde o focinho foi, visto de antes
		local ease = 1 - math.exp(-dt * 5)
		rig.Turn += (clamp(math.atan2(-before.X, -before.Z) / dt, -3, 3) - rig.Turn) * ease
		rig.Lift += (clamp(math.asin(clamp(before.Y, -1, 1)) / dt, -2, 2) - rig.Lift) * ease
		rig.Effort += (clamp(effort, 0, 1.2) - rig.Effort) * (1 - math.exp(-dt * 6))
		rig.Clock += dt
		if rig.Eyes then -- aperta um pouco nadando forte; na mordida fecha tudo
			Blink.step(rig.Eyes, dt, 0.16 * clamp(rig.Effort - 0.5, 0, 0.6) + 0.02 - 0.3 * rig.Fear, clamp(rig.Bite * 2.2 - 1, 0, 1))
		end
		rig.Phase += dt * 2 * math.pi * (style.Beat.X + (style.Beat.Y - style.Beat.X) * rig.Effort)
	end
	if rig.Loose and rig.Reach then -- o relógio e a batida já andaram: quando volta para a tela está no ponto certo do nado
		if not Visao.sees(cf.Position, rig.Reach) and not Visao.sees(rig.Shown :: Vector3, rig.Reach) then
			return
		end
	end
	rig.Shown = cf.Position
	local head = style.Head * (0.5 + rig.Effort) -- a cabeça vai para o lado contrário da cauda
	local body = cf
	if style.Vertical then
		body *= A(-sin(rig.Phase + 0.6) * head, 0, clamp(rig.Turn * style.Bank, -0.4, 0.4))
	else
		body *= A(0, -sin(rig.Phase + 0.6) * head, clamp(rig.Turn * style.Bank, -0.5, 0.5))
	end
	if rig.Species == "ArraiaManta" then -- o corpo sobe quando as asas descem
		body *= CFrame.new(0, -0.55 * rig.Size * sin(rig.Phase - 0.3) * (0.4 + rig.Effort), 0)
	elseif rig.Species == "Tartaruga" then -- o corpo sobe um pouco a cada puxada
		body *= CFrame.new(0, -0.22 * rig.Size * cos(rig.Phase) * rig.Effort, 0) * A(0.05 * sin(rig.Phase) * rig.Effort, 0, 0)
	end
	for i, link in ipairs(rig.Links) do
		local frame = (if link.parent > 0 then rig.Frames[link.parent] else body) * link.step * bend(rig, style, link)
		rig.Frames[i] = frame
		if not rig.Hold then
			place(rig.Parts[i], frame * rig.Offsets[i])
		end
	end
	if rig.Species == "AguaViva" then -- o sino estreita e estica a cada aperto
		local pull = SeaPose.squeeze(rig.Phase)
		rig.Bell = rig.Bell or rig.Parts[1].Size
		local thin, tall = 1.07 - 0.2 * pull, 0.95 + 0.16 * pull
		rig.Parts[1].Size = (rig.Bell :: Vector3) * Vector3.new(thin, tall, thin)
	end
	local hold = rig.Hold
	if hold then -- desloca o corpo todo para a peça da sela ficar exatamente onde quem monta está
		local fix = cf * (rig.HoldRest :: CFrame) * rig.Frames[hold]:Inverse()
		for i, frame in ipairs(rig.Frames) do
			rig.Frames[i] = fix * frame
			place(rig.Parts[i], fix * frame * rig.Offsets[i])
		end
	end
	octopusArms(rig, body)
	if rig.Loose and not rig.Reach then
		local far = 0
		for i, part in ipairs(rig.Parts) do
			local frame = rig.Frames[i]
			local away = if frame then (frame.Position - cf.Position).Magnitude else 0
			far = math.max(far, away + part.Size.Magnitude)
		end
		rig.Reach = far * 1.2 + 8 -- folga para as asas abertas, a cauda dobrada e a sombra
	end
end

--------------------------------------------------------------------------------
-- KRAKEN: cada tentáculo mistura três posturas — solto, erguido e batendo na água
--------------------------------------------------------------------------------
export type ArmState = { raise: number, slam: number, yaw: number, drag: number } -- 0 a 1, 0 a 1, radianos, -1 a 1 (ponta atrasada quando arrasta)
export type Face = { open: number, pitch: number, anger: number, look: Vector3? } -- boca 0 a 1; cabeça para cima (+) ou para a frente (-); fúria 0 a 1
local IDLE = {
	{ -6, -2, 4, 11, 18, 20, 18, 14, 10, 6, 14, 24, 30, 32, 32 },
	{ -4, 2, 9, 13, 15, 14, 10, 4, 0, -12, -26, -30, -32, -34, -34 },
}
local RAISE = { 22, 22, 18, 13, 8, 4, 2, 0, -4, -8, -12, -14, -14, -12, -10 }
local SLAM = { 14, 4, -6, -8, -5, -2, 0, 0, 0, 0, 1, 1, 2, 2, 2 }

local JAW_REST, JAW_WIDE = rad(3), rad(33)
local EYE_OUT = 0.369 -- os olhos nascem virados um pouco para os lados
-- base = centro na linha d'água, olhando para a frente. Quem chama faz o olho piscar (Blink.step em rig.Eyes)
function SeaPose.kraken(rig: Rig, base: CFrame, t: number, arms: { ArmState }, face: Face)
	local anger = face.anger
	local sway = base * CFrame.new(0, sin(t * 0.8) * 1.6, 0) * A(sin(t * 0.63) * 0.025 + anger * 0.03 * sin(t * 9), 0, sin(t * 0.5) * 0.03)
	local head = sway * A(face.pitch, 0, 0)
	for i, link in ipairs(rig.Links) do
		local frame = (if link.parent > 0 then rig.Frames[link.parent] else head) * link.step
		if link.turn and rig.Eyes then
			frame *= Blink.lid(rig.Eyes, link.turn)
		elseif link.kind == "Jaw" then
			frame *= A(-(JAW_REST + (JAW_WIDE - JAW_REST) * face.open), 0, 0)
		elseif face.look and (link.kind == "EyeL" or link.kind == "EyeR") then
			local rel = frame:PointToObjectSpace(face.look)
			local rest = if link.kind == "EyeL" then EYE_OUT else -EYE_OUT
			local yaw = clamp(math.atan2(-rel.X, -rel.Z) - rest, -0.5, 0.5)
			local pitch = clamp(math.atan2(rel.Y, math.sqrt(rel.X * rel.X + rel.Z * rel.Z)), -0.35, 0.25)
			frame *= A(0, yaw, 0) * A(pitch, 0, 0)
		end
		rig.Frames[i] = frame
		place(rig.Parts[i], frame * rig.Offsets[i])
	end
	for k, arm in ipairs(rig.Arms or {}) do
		local state = arms[k]
		local idle, slam, raise = IDLE[k % 2 + 1], state.slam, state.raise
		local held = math.max(slam, raise)
		local low = if k == 1 or k == 8 then 0.5 else 1 -- os dois da frente ficam baixos: não tapam o rosto
		local loose = 1 - held
		local at = sway * arm.cf * A(0, state.yaw * held, 0)
		local phase = t * (1 + anger * 0.8) + k * 1.7
		for i = 1, #(rig.Steps :: { CFrame }) do
			local free = idle[i] * low + sin(phase - i * 0.42) * (3 + i * 0.55)
			local pitch = free * loose + RAISE[i] * raise * (1 - slam) + SLAM[i] * slam
			local yaw = sin(phase * 0.6 + i * 0.4) * 5 * (loose + 0.15) - state.drag * (1 + i * 0.35)
			at *= A(rad(pitch), rad(yaw), 0)
			local n = arm.first + i - 1
			place(rig.Parts[n], at * rig.Offsets[n])
			at *= (rig.Steps :: { CFrame })[i]
		end
	end
end

-- fios da barba: caem para fora, balançam cada um no seu tempo e voam para a frente quando ele abre a boca com força
function SeaPose.beard(rig: Rig, t: number, blow: number)
	local jaw = table.find(rig.Names, "Jaw")
	if not rig.Beard or not jaw then
		return
	end
	for k, one in ipairs(rig.Beard) do
		local at = rig.Frames[jaw] * one.root * A(rad(24) * blow, 0, 0)
		for i, step in ipairs(one.steps) do
			local fall = (if i <= 5 then -11 else 16) * (1 - blow * 0.8)
			at *= A(rad(fall + sin(t * 1.5 + k * 1.3 - i * 0.6) * (4 + i * 0.6)), rad(sin(t * 1.1 + k * 2.1 - i * 0.5) * (5 + 9 * blow)), 0)
			local n = one.first + i - 1
			place(rig.Parts[n], at * rig.Offsets[n])
			at *= step
		end
	end
end

-- a boca do Kraken agora: a posição entre os dentes e para onde ela aponta
function SeaPose.mouth(rig: Rig): CFrame
	return (rig.Frames[1] or CFrame.identity) * CFrame.new(Vector3.new(0, 21, -21) * rig.Size)
end

return SeaPose
