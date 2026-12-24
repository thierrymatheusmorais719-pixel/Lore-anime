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
-- MONTAGEM: cada quadrado do mapa tem sempre o mesmo recife (o sorteio nasce da posição)
--------------------------------------------------------------------------------
type Swaying = { part: BasePart, base: CFrame, offset: CFrame, amount: number, phase: number }
type Cell = { folder: Folder, center: Vector3, sway: { Swaying } }
local cells: { [string]: Cell } = {}
local lair, rock = SeaLifeConfig.Kraken.Lair, SeaLifeConfig.Kraken.Rock

local function build(ix: number, iz: number): Cell
	local rng = Random.new(ix * 7919 + iz * 104729 + 17)
	local center = Vector3.new((ix + 0.5) * Reef.Cell, BED, (iz + 0.5) * Reef.Cell)
	local home = Instance.new("Folder")
	home.Name = "Recife"
	local cell: Cell = { folder = home, center = center, sway = {} }
	local shores = SeaTerrain.shoresNear(center.X, center.Z, Reef.Coast + Reef.Cell)
	local pieces = SeaMesh.pieces("Corais")
	local yaw, phase = 0, 0 -- da última peça (a lâmpada balança junto com o caule)
	local function put(name: string, x: number, z: number, y: number, scale: number, follow: boolean?): BasePart?
		local piece = pieces[name]
		local at = Vector3.new(x, BED, z)
		if not piece or SeaTerrain.coastDistance(x, z, shores) < Reef.Coast or ((at - lair) * FLAT).Magnitude < 120 or ((at - rock) * FLAT).Magnitude < 60 then
			return nil
		end
		local part, offset = SeaMesh.clone(piece, scale, home)
		if not follow then
			yaw, phase = rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28)
		end
		local base = CFrame.new(x, BED + y, z) * CFrame.Angles(0, yaw, 0)
		part.CFrame = base * offset
		part.CastShadow = name ~= "Duna" and name ~= "Capim" and name ~= "Glow"
		if name == "Duna" then
			part.Material = Enum.Material.Sand
		end
		local amount = SWAY[name]
		if amount then
			table.insert(cell.sway, { part = part, base = base, offset = offset, amount = amount, phase = phase })
		end
		return part
	end
	local function around(middle: Vector3, radius: number): (number, number)
		local a, d = rng:NextNumber(0, 6.28), radius * math.sqrt(rng:NextNumber(0, 1))
		return middle.X + math.cos(a) * d, middle.Z + math.sin(a) * d
	end
	local reef = center + Vector3.new(rng:NextNumber(-14, 14), 0, rng:NextNumber(-14, 14))
	if rng:NextNumber() < Reef.Chance then
		put("Duna", reef.X, reef.Z, 0, rng:NextNumber(0.9, 1.4))
		local main, second = rng:NextInteger(1, #CORALS), rng:NextInteger(1, #CORALS) -- cada recife tem as suas espécies mais comuns
		for i = 1, Reef.Corals do
			local kind = if i % 3 == 0 then main elseif i % 4 == 0 then second else rng:NextInteger(1, #CORALS)
			local x, z = around(reef, Reef.Radius)
			put(CORALS[kind], x, z, 0, rng:NextNumber(0.75, 1.5))
		end
		for _ = 1, 4 do
			local x, z = around(reef, Reef.Radius * 1.1)
			put("Pedra", x, z, 0, rng:NextNumber(0.5, 1.4))
		end
	else
		put("Duna", reef.X, reef.Z, 0, rng:NextNumber(1, 1.7))
	end
	for _ = 1, some(Reef.Weeds) do
		local x, z = around(center, Reef.Cell * 0.55)
		put("Alga", x, z, 0, rng:NextNumber(0.8, 1.7))
	end
	local forest = rng:NextNumber() < Reef.Forest
	local grove = center + Vector3.new(rng:NextNumber(-16, 16), 0, rng:NextNumber(-16, 16))
	for _ = 1, if forest then some(Reef.Kelp) else rng:NextInteger(0, 2) do
		local x, z = around(grove, Reef.Cell * 0.42)
		put("AlgaGigante", x, z, 0, rng:NextNumber(0.75, 1.45))
	end
	local meadows = { center, center } -- o capim nasce em canteiros
	for i = 1, 2 do
		local x, z = around(center, Reef.Cell * 0.45)
		meadows[i] = Vector3.new(x, 0, z)
	end
	for i = 1, some(Reef.Grass) do
		local x, z = around(meadows[i % 2 + 1], 15)
		put("Capim", x, z, 0, rng:NextNumber(0.9, 1.7))
	end
	for _ = 1, some(Reef.Ferns) do
		local x, z = around(center, Reef.Cell * 0.5)
		put("Samambaia", x, z, 0, rng:NextNumber(0.7, 1.4))
	end
	for _ = 1, some(Reef.Lamps) do
		local x, z = around(center, Reef.Cell * 0.45)
		local scale = rng:NextNumber(0.9, 1.5)
		if put("Lampada", x, z, 0, scale) then
			local glow = put("Glow", x, z, 0, scale, true)
			if glow then
				local light = Instance.new("PointLight")
				light.Color, light.Range, light.Brightness = Color3.fromRGB(96, 236, 226), 22, 1.6
				light.Shadows = false
				light.Parent = glow
			end
		end
	end
	for _ = 1, 2 do
		local x, z = around(center, Reef.Cell * 0.45)
		put("Estrela", x, z, 0.35, rng:NextNumber(0.8, 1.3))
	end
	home.Parent = folder
	return cell
end

local building = false
local function refresh(eye: Vector3)
	for key, cell in pairs(cells) do
		if ((cell.center - eye) * FLAT).Magnitude > Reef.View + Reef.Cell then
			cell.folder:Destroy()
			cells[key] = nil
		end
	end
	if building then
		return
	end
	building = true
	task.spawn(function()
		SeaMesh.pieces("Corais") -- a primeira vez espera as malhas ficarem prontas
		local reach = math.ceil(Reef.View / Reef.Cell)
		local cx, cz = math.floor(eye.X / Reef.Cell), math.floor(eye.Z / Reef.Cell)
		for ix = cx - reach, cx + reach do
			for iz = cz - reach, cz + reach do
				local key = ix .. "," .. iz
				local far = ((Vector3.new((ix + 0.5) * Reef.Cell, 0, (iz + 0.5) * Reef.Cell) - eye) * FLAT).Magnitude
				if not cells[key] and far < Reef.View and math.abs(ix * Reef.Cell) < SeaConfig.Half and math.abs(iz * Reef.Cell) < SeaConfig.Half then
					cells[key] = build(ix, iz)
					task.wait() -- um quadrado por quadro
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
	if now >= nextCheck then
		nextCheck = now + 0.5
		if eye.Y < WATER + 60 then
			refresh(eye)
		end
	end
	if not under then
		return
	end
	darken(below)
	specks.CFrame = CFrame.new(eye - Vector3.new(0, 6, 0))
	sunRays(eye, below, now)
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for _, cell in pairs(cells) do
		if ((cell.center - eye) * FLAT).Magnitude < 130 then
			for _, s in ipairs(cell.sway) do
				local t = now * 0.9 + s.phase
				table.insert(parts, s.part)
				table.insert(frames, s.base * CFrame.Angles(math.sin(t) * s.amount, 0, math.sin(t * 0.7 + 1) * s.amount) * s.offset)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
