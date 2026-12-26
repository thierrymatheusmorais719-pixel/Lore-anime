--!strict
-- ReefClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > ReefClient
-- Fundo do mar em volta da câmera: recifes de coral, florestas de algas gigantes, capim, plantas que brilham, pedras, estrelas-do-mar e montes de areia.
-- Ao mergulhar, a água é azul perto da superfície e escurece até o fundo; uma luz fraca acompanha a câmera. Existe só nesta tela.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))
local Visao = require(Modules:WaitForChild("Visao"))

local Reef = SeaLifeConfig.Reef
local WATER, BED = SeaConfig.Water, SeaConfig.Bed
local FLAT = Vector3.new(1, 0, 1)
local CORALS = { "GalhoRosa", "GalhoAzul", "Dedos", "Leque", "Cerebro", "Tubos", "Mesa", "Anemona" }
local SWAY = { Alga = 0.11, Leque = 0.05, Anemona = 0.06, AlgaGigante = 0.035, Capim = 0.13, Samambaia = 0.08, Lampada = 0.05, Glow = 0.05 } -- quanto balança com a corrente, em radianos

local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local function some(count: number): number
	return if PHONE then math.ceil(count * Reef.Mobile) else count
end

local folder = Instance.new("Folder")
folder.Name = "Reef"

--------------------------------------------------------------------------------
-- PLANO: cada quadrado do mapa tem sempre o mesmo recife (o sorteio nasce da posição)
--------------------------------------------------------------------------------
type Item = { name: string, base: CFrame, scale: number, phase: number }
type Placed = { part: BasePart, name: string, base: CFrame, offset: CFrame, amount: number?, phase: number, light: PointLight? }
-- grupo 1 = peças grandes; grupo 2 = o resto. shown = quanto aparece, de 0 a 1
type Group = { items: { Item }, placed: { Placed }, shown: number }
type Cell = { folder: Folder, center: Vector3, groups: { Group } }
local cells: { [string]: Cell } = {}
local lair, rock = SeaLifeConfig.Kraken.Lair, SeaLifeConfig.Kraken.Rock
local FAR, NEAR = if PHONE then Reef.FarPhone else Reef.Far, if PHONE then Reef.NearPhone else Reef.Near
local REACH = { FAR, NEAR }

-- altura do chão de areia; nil = perto demais de terra para ter coral
local function floorAt(x: number, z: number, shores: { any }): number?
	local coast = SeaTerrain.coastDistance(x, z, shores)
	if coast >= Reef.Coast then
		return BED
	elseif coast < Reef.Slope then
		return nil
	end
	for _, shore in ipairs(shores) do -- encosta das ilhas de terreno; as outras têm parede reta
		if not shore.Isle and SeaTerrain.coastDistance(x, z, { shore }) < Reef.Coast then
			return nil
		end
	end
	return math.max(BED, WATER - coast * 0.3 - coast * coast * 0.0072 - 0.6) -- mesma conta do SeaTerrain.height
end

local function plan(ix: number, iz: number): Cell
	local rng = Random.new(ix * 7919 + iz * 104729 + 17)
	local center = Vector3.new((ix + 0.5) * Reef.Cell, BED, (iz + 0.5) * Reef.Cell)
	local home = Instance.new("Folder")
	home.Name = "Recife"
	local big: { Item }, small: { Item } = {}, {}
	local shores = SeaTerrain.shoresNear(center.X, center.Z, Reef.Coast + Reef.Cell)
	local function put(name: string, x: number, z: number, y: number, scale: number, far: boolean?)
		local at = Vector3.new(x, BED, z)
		local floor = floorAt(x, z, shores)
		if not floor or ((at - lair) * FLAT).Magnitude < 120 or ((at - rock) * FLAT).Magnitude < 60 then
			return
		end
		if name == "AlgaGigante" then -- não sai da água onde é raso
			scale = math.min(scale, (WATER - 5 - floor) / 49)
			if scale < 0.35 then
				return
			end
		elseif name == "Duna" and floor > BED + 0.1 then
			return -- monte de areia só no plano
		end
		local item: Item = { name = name, base = CFrame.new(x, floor + y, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), scale = scale, phase = rng:NextNumber(0, 6.28) }
		table.insert(if far then big else small, item)
		if name == "Lampada" then -- a parte que brilha balança junto com o caule
			table.insert(small, { name = "Glow", base = item.base, scale = scale, phase = item.phase })
		end
	end
	local function around(middle: Vector3, radius: number): (number, number)
		local a, d = rng:NextNumber(0, 6.28), radius * math.sqrt(rng:NextNumber(0, 1))
		return middle.X + math.cos(a) * d, middle.Z + math.sin(a) * d
	end
	local function spread(count: number, name: string, middle: Vector3, radius: number, low: number, high: number, far: number?)
		for i = 1, count do
			local x, z = around(middle, radius)
			put(name, x, z, if name == "Estrela" then 0.35 else 0, rng:NextNumber(low, high), i <= (far or 0))
		end
	end
	local reef = center + Vector3.new(rng:NextNumber(-14, 14), 0, rng:NextNumber(-14, 14))
	put("Duna", reef.X, reef.Z, 0, rng:NextNumber(0.9, 1.6), true)
	local main, second = rng:NextInteger(1, #CORALS), rng:NextInteger(1, #CORALS) -- cada recife tem as suas espécies mais comuns
	for i = 1, Reef.Corals do
		local kind = if i % 3 == 0 then main elseif i % 4 == 0 then second else rng:NextInteger(1, #CORALS)
		local x, z = around(reef, Reef.Radius)
		put(CORALS[kind], x, z, 0, rng:NextNumber(0.75, 1.5), i <= 4)
	end
	for i = 1, some(Reef.Loose) do -- soltos por todo o quadrado: não fica areia vazia entre um recife e outro
		put(CORALS[rng:NextInteger(1, #CORALS)], center.X + rng:NextNumber(-0.5, 0.5) * Reef.Cell, center.Z + rng:NextNumber(-0.5, 0.5) * Reef.Cell, 0, rng:NextNumber(0.6, 1.35), i <= 3)
	end
	spread(4, "Pedra", reef, Reef.Radius * 1.1, 0.5, 1.4)
	spread(some(Reef.Weeds), "Alga", center, Reef.Cell * 0.55, 0.8, 1.7)
	local forest = rng:NextNumber() < Reef.Forest
	local grove = center + Vector3.new(rng:NextNumber(-16, 16), 0, rng:NextNumber(-16, 16))
	spread(if forest then some(Reef.Kelp) else rng:NextInteger(0, 2), "AlgaGigante", grove, Reef.Cell * 0.42, 0.75, 1.45, 2)
	for _ = 1, 2 do -- o capim nasce em canteiros
		local x, z = around(center, Reef.Cell * 0.45)
		spread(some(Reef.Grass) // 2, "Capim", Vector3.new(x, 0, z), 15, 0.9, 1.7)
	end
	spread(some(Reef.Ferns), "Samambaia", center, Reef.Cell * 0.5, 0.7, 1.4)
	spread(some(Reef.Lamps), "Lampada", center, Reef.Cell * 0.45, 0.9, 1.5)
	spread(2, "Estrela", center, Reef.Cell * 0.45, 0.8, 1.3)
	home.Parent = folder
	return { folder = home, center = center, groups = { { items = big, placed = {}, shown = -1 }, { items = small, placed = {}, shown = -1 } } }
end

--------------------------------------------------------------------------------
-- MONTAGEM: as peças de um quadrado que ficou para trás são guardadas e servem para o próximo
--------------------------------------------------------------------------------
local spare: { [string]: { Placed } } = {}

local function place(item: Item, piece: SeaMesh.Piece, home: Folder): Placed
	local stock = spare[item.name]
	local kept = stock and table.remove(stock)
	local offset = CFrame.new(piece.center * item.scale)
	local one: Placed
	if kept then
		one = kept
		one.part.Size = piece.size * item.scale
		one.base, one.offset, one.phase = item.base, offset, item.phase
	else
		local part = SeaMesh.clone(piece, item.scale, home)
		part.CastShadow = item.name ~= "Duna" and item.name ~= "Capim" and item.name ~= "Glow" and item.name ~= "Samambaia"
		if item.name == "Duna" then
			part.Material = Enum.Material.Sand
		end
		one = { part = part, name = item.name, base = item.base, offset = offset, amount = SWAY[item.name], phase = item.phase, light = nil }
		if item.name == "Glow" then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = Color3.fromRGB(96, 236, 226), 22, 0
			light.Shadows = false
			light.Parent = part
			one.light = light
		end
	end
	one.part.LocalTransparencyModifier = 1 -- quem mostra é o `reveal`
	one.part.CFrame = item.base * offset
	one.part.Parent = home
	return one
end

local function store(group: Group)
	for _, one in ipairs(group.placed) do
		one.part.Parent = nil
		local stock = spare[one.name] or {}
		spare[one.name] = stock
		table.insert(stock, one)
	end
	table.clear(group.placed)
	group.shown = -1
end

-- tudo fica inteiro até o começo da névoa; só a beirada mais distante, que a névoa já cobre, clareia aos poucos
local function reveal(eye: Vector3)
	for _, cell in pairs(cells) do
		local far = ((cell.center - eye) * FLAT).Magnitude
		for g, group in ipairs(cell.groups) do
			local k = math.clamp((REACH[g] - far) / Reef.Fade, 0, 1)
			if #group.placed > 0 and (math.abs(k - group.shown) > 0.03 or (k ~= group.shown and (k == 0 or k == 1))) then
				group.shown = k
				for _, one in ipairs(group.placed) do
					one.part.LocalTransparencyModifier = 1 - k
					if one.light then
						one.light.Brightness = 1.6 * k
					end
				end
			end
		end
	end
end

local building = false
local wanted = Vector3.zero -- onde a câmera está agora: a montagem segue quem se move
local function refresh(eye: Vector3)
	wanted = eye
	for key, cell in pairs(cells) do
		local far = ((cell.center - eye) * FLAT).Magnitude
		if far > FAR + Reef.Ready * 2 then
			store(cell.groups[1])
			store(cell.groups[2])
			cell.folder:Destroy()
			cells[key] = nil
		elseif far > NEAR + Reef.Ready * 2 and #cell.groups[2].placed > 0 then
			store(cell.groups[2])
		end
	end
	if building then
		return
	end
	building = true
	task.spawn(function()
		local pieces = SeaMesh.pieces("Corais") -- a primeira vez espera as malhas ficarem prontas
		local start = wanted
		local todo: { { key: string, ix: number, iz: number, group: number, far: number } } = {}
		local reach = math.ceil((FAR + Reef.Ready) / Reef.Cell)
		local cx, cz = math.floor(start.X / Reef.Cell), math.floor(start.Z / Reef.Cell)
		for ix = cx - reach, cx + reach do
			for iz = cz - reach, cz + reach do
				local far = ((Vector3.new((ix + 0.5) * Reef.Cell, 0, (iz + 0.5) * Reef.Cell) - start) * FLAT).Magnitude
				if math.abs(ix * Reef.Cell) < SeaConfig.Half and math.abs(iz * Reef.Cell) < SeaConfig.Half then
					local key = ix .. "," .. iz
					local cell = cells[key]
					for g = 1, 2 do
						local group = cell and cell.groups[g]
						if far < REACH[g] + Reef.Ready and (not group or (#group.placed == 0 and #group.items > 0)) then
							table.insert(todo, { key = key, ix = ix, iz = iz, group = g, far = far - REACH[g] })
						end
					end
				end
			end
		end
		table.sort(todo, function(a, b) -- primeiro o que está mais para dentro da vista
			return a.far < b.far
		end)
		local count = 0
		for _, job in ipairs(todo) do
			if ((wanted - start) * FLAT).Magnitude > Reef.Cell then
				break -- andou bastante: refaz a lista a partir daqui
			end
			local cell = cells[job.key]
			if not cell then
				cell = plan(job.ix, job.iz)
				cells[job.key] = cell
				count += 10
			end
			local group = cell.groups[job.group]
			if #group.placed == 0 then
				local ready: { Placed } = {}
				for _, item in ipairs(group.items) do
					local piece = pieces[item.name]
					if cells[job.key] ~= cell then
						break -- ficou para trás enquanto montava: as peças já foram embora com a pasta
					elseif piece then
						table.insert(ready, place(item, piece, cell.folder))
						count += 1
						if count >= Reef.Budget then
							count = 0
							task.wait()
						end
					end
				end
				if cells[job.key] == cell then
					group.placed = ready
				end
			end
		end
		building = false
	end)
end

--------------------------------------------------------------------------------
-- MERGULHO: azul perto da superfície, quase preto lá no fundo; só enquanto a câmera está embaixo
--------------------------------------------------------------------------------
local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "Mergulho"
tint.TintColor = Color3.fromRGB(196, 236, 255)
tint.Saturation = 0.12
tint.Enabled = false
tint.Parent = Lighting
local specks = Instance.new("Part") -- poeirinha e bolhas em volta da câmera
specks.Name = "Bolhas"
specks.Size = Vector3.new(70, 24, 70)
specks.Transparency = 1
specks.Anchored = true
specks.CanCollide, specks.CanTouch, specks.CanQuery = false, false, false
local bubbles = Instance.new("ParticleEmitter")
bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
bubbles.Rate = 22
bubbles.Lifetime = NumberRange.new(3, 5)
bubbles.Speed = NumberRange.new(0.6, 1.8)
bubbles.EmissionDirection = Enum.NormalId.Top
bubbles.SpreadAngle = Vector2.new(25, 25)
bubbles.Size = NumberSequence.new(0.16)
bubbles.Color = ColorSequence.new(Color3.fromRGB(214, 244, 255))
bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 1) })
bubbles.Parent = specks
local torch = Instance.new("PointLight") -- luz fraca em volta de quem mergulha: no fundo quase não chega sol
torch.Color, torch.Range, torch.Brightness = Color3.fromRGB(170, 214, 255), 60, 0
torch.Shadows = false
torch.Parent = specks

-- raios de sol que descem da superfície e balançam devagar; somem com a profundidade
local rays: { { beam: Beam, top: Attachment, foot: Attachment, x: number, z: number, phase: number } } = {}
for i = 1, 9 do
	local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
	top.Parent, foot.Parent = specks, specks
	local beam = Instance.new("Beam")
	beam.Name = "RaioDeSol"
	beam.Attachment0, beam.Attachment1 = top, foot
	beam.FaceCamera = true
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(Color3.fromRGB(196, 240, 255), Color3.fromRGB(90, 170, 220))
	beam.Segments = 1
	beam.Parent = specks
	local a, d = i * 2.4, 14 + i * 6.5
	rays[i] = { beam = beam, top = top, foot = foot, x = math.cos(a) * d, z = math.sin(a) * d, phase = i * 1.7 }
end
local function sunRays(eye: Vector3, below: number, now: number)
	local sun = Lighting:GetSunDirection()
	local glow = math.clamp(sun.Y * 2.2, 0, 1) * math.clamp(1 - below * 1.5, 0, 1)
	local lean = Vector3.new(-sun.X, 0, -sun.Z) * 16
	for _, r in ipairs(rays) do
		-- presos ao mar (não à câmera): só trocam de lugar quando ficam para trás
		local x = eye.X + (r.x - eye.X + 70) % 140 - 70
		local z = eye.Z + (r.z - eye.Z + 70) % 140 - 70
		local sway = math.sin(now * 0.35 + r.phase)
		r.top.WorldPosition = Vector3.new(x + sway * 2, WATER, z)
		r.foot.WorldPosition = Vector3.new(x + sway * 5, WATER - 58, z) + lean
		r.beam.Width0, r.beam.Width1 = 2.5 + sway * 0.6, 10 + sway * 2
		local fade = math.clamp(1 - math.sqrt((x - eye.X) ^ 2 + (z - eye.Z) ^ 2) / 72, 0, 1)
		local alpha = 1 - 0.34 * glow * fade * (0.7 + 0.3 * math.sin(now * 0.9 + r.phase * 2))
		r.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, math.min(1, alpha + 0.03)), NumberSequenceKeypoint.new(0.25, alpha), NumberSequenceKeypoint.new(1, 1) })
		r.beam.Enabled = alpha < 0.995
	end
end
local dust = bubbles:Clone() -- poeirinha parada na água, que dá noção de movimento
dust.Rate = 34
dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
dust.Size = NumberSequence.new(0.09)
dust.Speed = NumberRange.new(0.05, 0.25)
dust.SpreadAngle = Vector2.new(180, 180)
dust.Lifetime = NumberRange.new(4, 7)
dust.Parent = specks

local terrain = workspace.Terrain
local under = false
local kept: { color: Color3, clear: number, shine: number } = { color = terrain.WaterColor, clear = terrain.WaterTransparency, shine = terrain.WaterReflectance }
local shade = -1
local function darken(k: number) -- k = 0 na superfície, 1 na areia
	if math.abs(k - shade) < 0.01 then
		return
	end
	shade = k
	terrain.WaterColor = Color3.fromRGB(16, 84, 134):Lerp(Color3.fromRGB(3, 18, 42), k)
	terrain.WaterTransparency = 1 - 0.2 * k
	tint.TintColor = Color3.fromRGB(190, 230, 255):Lerp(Color3.fromRGB(132, 176, 232), k)
	tint.Brightness = 0.02 - 0.07 * k
	torch.Brightness = 1.3 * k
end
-- a névoa do céu vira água: o DayCycle muda a do céu de tempos em tempos, por isso ela é reposta a cada quadro lá embaixo
local air: { density: number, offset: number, color: Color3, decay: Color3, glare: number, haze: number }? = nil
local function haze(inside: boolean)
	local fog = Lighting:FindFirstChildOfClass("Atmosphere")
	if not fog then
		return
	end
	if inside then
		air = air or { density = fog.Density, offset = fog.Offset, color = fog.Color, decay = fog.Decay, glare = fog.Glare, haze = fog.Haze }
		fog.Density, fog.Offset, fog.Glare, fog.Haze = Reef.Haze, 0, 0, 2
		fog.Color = Color3.fromRGB(38, 104, 148):Lerp(Color3.fromRGB(6, 26, 54), math.max(shade, 0))
		fog.Decay = Color3.fromRGB(14, 50, 84):Lerp(Color3.fromRGB(2, 10, 26), math.max(shade, 0))
	elseif air then
		fog.Density, fog.Offset, fog.Color, fog.Decay, fog.Glare, fog.Haze = air.density, air.offset, air.color, air.decay, air.glare, air.haze
		air = nil
	end
end
local function dive(inside: boolean)
	under = inside
	tint.Enabled = inside
	if inside then
		kept = { color = terrain.WaterColor, clear = terrain.WaterTransparency, shine = terrain.WaterReflectance }
		terrain.WaterReflectance = 0.1
		shade = -1
	else
		terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = kept.color, kept.clear, kept.shine
	end
	-- de cima a água esconde o fundo: os corais saem da cena e não pesam
	folder.Parent = if inside then workspace else nil
	specks.Parent = if inside then folder else nil
end

local nextCheck = 0
RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye, now = camera.CFrame.Position, workspace:GetServerTimeNow()
	local inside, below = false, 0
	if eye.Y > BED - 6 and eye.Y < WATER + SeaWaves.Max and math.abs(eye.X) < SeaConfig.Half + 300 and math.abs(eye.Z) < SeaConfig.Half + 300 then
		local surface = WATER + (if SeaWaves.On then SeaWaves.height(eye.X, eye.Z, now) else 0)
		below = math.clamp((surface - eye.Y) / SeaConfig.Depth, 0, 1)
		inside = eye.Y < surface - (if under then 0 else 0.4) -- a folga evita piscar na linha d'água
	end
	if inside ~= under then
		dive(inside)
	end
	haze(inside)
	if now >= nextCheck then
		nextCheck = now + 0.25
		if eye.Y < WATER + Reef.Wake then
			refresh(eye)
		end
	end
	if not under then
		return
	end
	darken(below)
	reveal(eye)
	specks.CFrame = CFrame.new(eye - Vector3.new(0, 6, 0))
	sunRays(eye, below, now)
	Visao.look(camera)
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for _, cell in pairs(cells) do
		if ((cell.center - eye) * FLAT).Magnitude < 130 and Visao.sees(cell.center, Reef.Cell * 0.75 + 40) then
			for _, group in ipairs(cell.groups) do
				for _, s in ipairs(group.placed) do
					local amount = s.amount
					if amount then
						local t = now * 0.9 + s.phase
						table.insert(parts, s.part)
						table.insert(frames, s.base * CFrame.Angles(math.sin(t) * amount, 0, math.sin(t * 0.7 + 1) * amount) * s.offset)
					end
				end
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
