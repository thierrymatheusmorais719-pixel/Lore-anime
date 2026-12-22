--!strict
-- MapBuilder (Script) — ServerScriptService > MapBuilder
-- Mapa inicial pronto: se NÃO existir Workspace.Islands, este script monta as 4 ilhas do GameConfig com
-- chão, decoração, Spawn, pontos de inimigos (atributo EnemyId) e Portais (atributo IslandId).
-- Se você já construiu o seu mapa no Studio (pasta Workspace.Islands), ele não faz nada.
-- Os outros scripts esperam Workspace.Islands com WaitForChild, então a ordem de execução não importa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

if workspace:FindFirstChild("Islands") then
	return
end

type Theme = {
	ground: Color3,
	groundMat: Enum.Material,
	path: Color3,
	accent: Color3,
	radius: number,
	enemies: number,
}

local THEMES: { [string]: Theme } = {
	Vila = { ground = Color3.fromRGB(110, 190, 90), groundMat = Enum.Material.Grass, path = Color3.fromRGB(200, 170, 120),
		accent = Color3.fromRGB(200, 70, 60), radius = 120, enemies = 8 },
	Floresta = { ground = Color3.fromRGB(60, 130, 70), groundMat = Enum.Material.Grass, path = Color3.fromRGB(110, 85, 60),
		accent = Color3.fromRGB(60, 60, 90), radius = 130, enemies = 8 },
	Templo = { ground = Color3.fromRGB(170, 160, 140), groundMat = Enum.Material.Slate, path = Color3.fromRGB(220, 210, 190),
		accent = Color3.fromRGB(90, 160, 255), radius = 130, enemies = 6 },
	Palacio = { ground = Color3.fromRGB(70, 50, 80), groundMat = Enum.Material.Marble, path = Color3.fromRGB(200, 170, 90),
		accent = Color3.fromRGB(255, 200, 60), radius = 150, enemies = 1 },
}

local ISLAND_SPACING = 700 -- longe o bastante para Skills e inimigos não cruzarem ilhas

local islandsFolder = Instance.new("Folder")
islandsFolder.Name = "Islands"

local rng = Random.new(2024)

local function part(parent: Instance, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function tree(parent: Instance, pos: Vector3, scale: number, leaf: Color3)
	local m = Instance.new("Model")
	m.Name = "Tree"
	part(m, { Name = "Trunk", Size = Vector3.new(2, 10, 2) * scale, CFrame = CFrame.new(pos + Vector3.new(0, 5 * scale, 0)),
		Color = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Wood })
	part(m, { Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(11, 11, 11) * scale, CFrame = CFrame.new(pos + Vector3.new(0, 12 * scale, 0)),
		Color = leaf, Material = Enum.Material.Grass })
	part(m, { Name = "Leaves2", Shape = Enum.PartType.Ball, Size = Vector3.new(7, 7, 7) * scale,
		CFrame = CFrame.new(pos + Vector3.new(2.5 * scale, 16 * scale, 1 * scale)), Color = leaf:Lerp(Color3.new(1, 1, 1), 0.12), Material = Enum.Material.Grass })
	m.Parent = parent
end

local function house(parent: Instance, cf: CFrame, wall: Color3, roof: Color3)
	local m = Instance.new("Model")
	m.Name = "House"
	part(m, { Name = "Walls", Size = Vector3.new(16, 10, 14), CFrame = cf * CFrame.new(0, 5, 0), Color = wall, Material = Enum.Material.WoodPlanks })
	part(m, { Name = "Door", Size = Vector3.new(4, 7, 0.4), CFrame = cf * CFrame.new(0, 3.5, -7.1), Color = Color3.fromRGB(90, 60, 40), Material = Enum.Material.Wood })
	local r1 = Instance.new("WedgePart")
	r1.Anchored = true
	r1.Size = Vector3.new(18, 5, 8)
	r1.CFrame = cf * CFrame.new(0, 12.5, -4)
	r1.Color = roof
	r1.Material = Enum.Material.Slate
	r1.Parent = m
	local r2 = r1:Clone()
	r2.CFrame = cf * CFrame.new(0, 12.5, 4) * CFrame.Angles(0, math.pi, 0)
	r2.Parent = m
	m.Parent = parent
end

local function pillar(parent: Instance, pos: Vector3, height: number, color: Color3)
	part(parent, { Name = "Pillar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, 4, 4),
		CFrame = CFrame.new(pos + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Material = Enum.Material.Marble })
	part(parent, { Name = "PillarCap", Size = Vector3.new(5.5, 1.2, 5.5), CFrame = CFrame.new(pos + Vector3.new(0, height + 0.6, 0)),
		Color = color:Lerp(Color3.new(0, 0, 0), 0.15), Material = Enum.Material.Marble })
end

local function torii(parent: Instance, cf: CFrame, color: Color3)
	part(parent, { Name = "ToriiL", Size = Vector3.new(2, 18, 2), CFrame = cf * CFrame.new(-8, 9, 0), Color = color })
	part(parent, { Name = "ToriiR", Size = Vector3.new(2, 18, 2), CFrame = cf * CFrame.new(8, 9, 0), Color = color })
	part(parent, { Name = "ToriiTop", Size = Vector3.new(24, 2, 3), CFrame = cf * CFrame.new(0, 18, 0), Color = color })
	part(parent, { Name = "ToriiBar", Size = Vector3.new(20, 1.2, 1.6), CFrame = cf * CFrame.new(0, 14.5, 0), Color = color })
end

local function rock(parent: Instance, pos: Vector3, s: number)
	part(parent, { Name = "Rock", Size = Vector3.new(6, 4, 5) * s, CFrame = CFrame.new(pos + Vector3.new(0, 1.5 * s, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2)),
		Color = Color3.fromRGB(120, 120, 125), Material = Enum.Material.Slate })
end

local function label(parent: BasePart, text: string, color: Color3, height: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 60)
	bb.StudsOffset = Vector3.new(0, height, 0)
	bb.MaxDistance = 200
	bb.Parent = parent
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = bb
end


-- luz quente em poste de pedra (as luzes ficam sem sombra, para pesar pouco)
local function lantern(parent: Instance, pos: Vector3, glow: Color3)
	local m = Instance.new("Model")
	m.Name = "Lantern"
	part(m, { Name = "Base", Size = Vector3.new(2.2, 1, 2.2), CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0)), Color = Color3.fromRGB(120, 115, 110), Material = Enum.Material.Slate })
	part(m, { Name = "Post", Size = Vector3.new(0.9, 4, 0.9), CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)), Color = Color3.fromRGB(130, 125, 118), Material = Enum.Material.Slate })
	local lamp = part(m, { Name = "Lamp", Size = Vector3.new(1.6, 1.4, 1.6), CFrame = CFrame.new(pos + Vector3.new(0, 5.7, 0)), Color = glow, Material = Enum.Material.Neon })
	part(m, { Name = "Roof", Size = Vector3.new(2.6, 0.6, 2.6), CFrame = CFrame.new(pos + Vector3.new(0, 6.7, 0)), Color = Color3.fromRGB(90, 70, 60), Material = Enum.Material.Wood })
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 16
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = lamp
	m.Parent = parent
end

local function cherryTree(parent: Instance, pos: Vector3, scale: number)
	local m = Instance.new("Model")
	m.Name = "CherryTree"
	part(m, { Name = "Trunk", Size = Vector3.new(1.6, 9, 1.6) * scale, CFrame = CFrame.new(pos + Vector3.new(0, 4.5 * scale, 0)) * CFrame.Angles(0, 0, math.rad(6)),
		Color = Color3.fromRGB(95, 60, 55), Material = Enum.Material.Wood })
	part(m, { Name = "Branch", Size = Vector3.new(1, 6, 1) * scale, CFrame = CFrame.new(pos + Vector3.new(1.8 * scale, 8.5 * scale, 0)) * CFrame.Angles(0, 0, math.rad(-50)),
		Color = Color3.fromRGB(95, 60, 55), Material = Enum.Material.Wood })
	local pinks = { Color3.fromRGB(255, 170, 205), Color3.fromRGB(255, 196, 222), Color3.fromRGB(250, 145, 190) }
	for i, off in ipairs({ Vector3.new(0, 11, 0), Vector3.new(3.5, 10, 1), Vector3.new(-3, 10, -1), Vector3.new(1, 12.5, -2.5), Vector3.new(-1, 12, 2.6) }) do
		local d = (i == 1 and 9 or 6.5) * scale
		part(m, { Name = "Blossom", Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), CFrame = CFrame.new(pos + off * scale),
			Color = pinks[(i - 1) % #pinks + 1], Material = Enum.Material.Grass, CanCollide = false })
	end
	-- pétalas caindo
	local emitterPart = part(m, { Name = "Petals", Size = Vector3.new(10, 1, 10) * scale, CFrame = CFrame.new(pos + Vector3.new(0, 11 * scale, 0)),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Petals"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 190, 215))
	e.LightInfluence = 0.6
	e.Size = NumberSequence.new(0.35)
	e.Lifetime = NumberRange.new(4, 6)
	e.Rate = 4
	e.Speed = NumberRange.new(1, 2)
	e.Acceleration = Vector3.new(1.5, -2, 0.5)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Parent = emitterPart
	m.Parent = parent
end

local function bamboo(parent: Instance, pos: Vector3)
	for i = 1, rng:NextInteger(4, 7) do
		local h = rng:NextNumber(14, 24)
		local off = Vector3.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5))
		local tilt = CFrame.Angles(rng:NextNumber(-0.08, 0.08), 0, rng:NextNumber(-0.08, 0.08))
		part(parent, { Name = "Bamboo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 0.9, 0.9),
			CFrame = CFrame.new(pos + off + Vector3.new(0, h / 2, 0)) * tilt * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(110 + i * 6, 170, 70), Material = Enum.Material.SmoothPlastic })
	end
end

local function crystal(parent: Instance, pos: Vector3, color: Color3, scale: number)
	for i = 1, 4 do
		local h = rng:NextNumber(4, 9) * scale
		local w = rng:NextNumber(1.2, 2.2) * scale
		part(parent, { Name = "Crystal", Size = Vector3.new(w, h, w),
			CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-1.5, 1.5) * scale, h * 0.4, rng:NextNumber(-1.5, 1.5) * scale))
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)),
			Color = color, Material = i == 1 and Enum.Material.Neon or Enum.Material.Glass, Transparency = i == 1 and 0 or 0.25 })
	end
	local glow = part(parent, { Name = "CrystalGlow", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(pos + Vector3.new(0, 3 * scale, 0)),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14 * scale
	light.Brightness = 2
	light.Shadows = false
	light.Parent = glow
end

local function brazier(parent: Instance, pos: Vector3)
	part(parent, { Name = "BrazierStand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5, 1.6, 1.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(60, 45, 40), Material = Enum.Material.Metal })
	local bowl = part(parent, { Name = "BrazierBowl", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 5, 5),
		CFrame = CFrame.new(pos + Vector3.new(0, 5.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(180, 140, 50), Material = Enum.Material.Metal })
	local fire = Instance.new("Fire")
	fire.Size = 7
	fire.Heat = 14
	fire.Color = Color3.fromRGB(255, 110, 30)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 80)
	fire.Parent = bowl
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 60)
	light.Range = 22
	light.Brightness = 2.5
	light.Shadows = false
	light.Parent = bowl
end

-- vaga-lumes / brasas / poeira de luz: uma área invisível com ParticleEmitter
local function motes(parent: Instance, pos: Vector3, size: Vector3, color: Color3, rate: number, rise: number)
	local area = part(parent, { Name = "Motes", Size = size, CFrame = CFrame.new(pos), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	local e = Instance.new("ParticleEmitter")
	e.Name = "Motes"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(3, 6)
	e.Rate = rate
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, rise, 0)
	e.Parent = area
end

for index, island in ipairs(GameConfig.Islands) do
	local theme = THEMES[island.Id] or THEMES.Vila
	local center = Vector3.new((index - 1) * ISLAND_SPACING, 0, 0)
	local model = Instance.new("Model")
	model.Name = island.Id

	-- chão em camadas (topo + "terra" + base)
	local r = theme.radius
	part(model, { Name = "Ground", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, r * 2, r * 2),
		CFrame = CFrame.new(center + Vector3.new(0, -2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = theme.ground, Material = theme.groundMat })
	part(model, { Name = "Dirt", Shape = Enum.PartType.Cylinder, Size = Vector3.new(16, r * 2 - 6, r * 2 - 6),
		CFrame = CFrame.new(center + Vector3.new(0, -12, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 90, 60), Material = Enum.Material.Ground })
	part(model, { Name = "Base", Shape = Enum.PartType.Cylinder, Size = Vector3.new(24, r * 1.4, r * 1.4),
		CFrame = CFrame.new(center + Vector3.new(0, -30, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(95, 85, 80), Material = Enum.Material.Rock })
	-- caminho central (do Spawn ao Portal)
	part(model, { Name = "Path", Size = Vector3.new(r * 1.7, 0.2, 14), CFrame = CFrame.new(center + Vector3.new(0, 0.1, 0)),
		Color = theme.path, Material = Enum.Material.Pebble })

	-- Spawn
	local spawnCf = CFrame.new(center + Vector3.new(-r * 0.7, 0.5, 0))
	local spawnPart: BasePart
	if index == 1 then
		local sl = Instance.new("SpawnLocation")
		sl.Anchored = true
		sl.Size = Vector3.new(12, 1, 12)
		sl.CFrame = spawnCf
		sl.Color = theme.accent
		sl.Material = Enum.Material.Neon
		sl.Duration = 0
		sl.Parent = model
		spawnPart = sl
	else
		spawnPart = part(model, { Size = Vector3.new(12, 1, 12), CFrame = spawnCf, Color = theme.accent, Material = Enum.Material.Neon, CanCollide = true })
	end
	spawnPart.Name = "Spawn"
	label(spawnPart, island.Name, Color3.new(1, 1, 1), 8)

	-- pontos de inimigos (do lado direito da ilha, longe do Spawn)
	local enemyFolder = Instance.new("Folder")
	enemyFolder.Name = "EnemySpawns"
	enemyFolder.Parent = model
	local enemyId: string? = nil
	for _, e in ipairs(GameConfig.Enemies) do
		if e.IslandId == island.Id then
			enemyId = e.Id
			break
		end
	end
	if enemyId then
		for i = 1, theme.enemies do
			local pos: Vector3
			if theme.enemies == 1 then
				pos = center + Vector3.new(r * 0.25, 0.5, 0)
			else
				local a = (i - 1) / theme.enemies * math.pi * 2
				pos = center + Vector3.new(r * 0.2 + math.cos(a) * r * 0.3, 0.5, math.sin(a) * r * 0.35)
			end
			local sp = part(enemyFolder, { Name = "Spawn" .. i, Size = Vector3.new(4, 1, 4), CFrame = CFrame.new(pos),
				Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
			sp:SetAttribute("EnemyId", enemyId)
		end
	end

	-- portal para a PRÓXIMA ilha (na ponta direita)
	local nextIsland = GameConfig.Islands[index + 1]
	if nextIsland then
		local portalCf = CFrame.new(center + Vector3.new(r * 0.82, 0, 0)) * CFrame.Angles(0, math.rad(90), 0)
		local ring = Instance.new("Model")
		ring.Name = "PortalFrame"
		part(ring, { Size = Vector3.new(2, 16, 2), CFrame = portalCf * CFrame.new(-6, 8, 0), Color = theme.accent, Material = Enum.Material.Neon })
		part(ring, { Size = Vector3.new(2, 16, 2), CFrame = portalCf * CFrame.new(6, 8, 0), Color = theme.accent, Material = Enum.Material.Neon })
		part(ring, { Size = Vector3.new(14, 2, 2), CFrame = portalCf * CFrame.new(0, 16, 0), Color = theme.accent, Material = Enum.Material.Neon })
		ring.Parent = model
		local portal = part(model, { Name = "Portal", Size = Vector3.new(10, 14, 1), CFrame = portalCf * CFrame.new(0, 8, 0),
			Color = Color3.fromRGB(150, 90, 255), Material = Enum.Material.ForceField, Transparency = 0.2, CanCollide = false })
		portal:SetAttribute("IslandId", nextIsland.Id)
		label(portal, "→ " .. nextIsland.Name, Color3.fromRGB(230, 200, 255), 10)
	end

	-- decoração por tema
	local deco = Instance.new("Folder")
	deco.Name = "Decoration"
	deco.Parent = model
	local function ringPos(minR: number, maxR: number): Vector3
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(minR, maxR)
		return center + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
	end
	if island.Id == "Vila" then
		for i = 1, 5 do
			local a = math.rad(-150 + i * 22)
			house(deco, CFrame.new(center + Vector3.new(-r * 0.25 + math.cos(a) * 60, 0, math.sin(a) * 60)) * CFrame.Angles(0, -a + math.pi / 2, 0),
				Color3.fromRGB(235, 215, 180), theme.accent)
		end
		for _ = 1, 18 do
			tree(deco, ringPos(r * 0.75, r * 0.92), rng:NextNumber(0.9, 1.3), Color3.fromRGB(80, 170, 70))
		end
		-- poste de treino (visual)
		local dummy = part(deco, { Name = "TrainingPost", Size = Vector3.new(3, 7, 3), CFrame = CFrame.new(center + Vector3.new(-r * 0.5, 3.5, 22)),
			Color = Color3.fromRGB(170, 120, 70), Material = Enum.Material.Wood })
		label(dummy, "Clique em Treinar!", Color3.fromRGB(120, 210, 255), 6)
	elseif island.Id == "Floresta" then
		for _ = 1, 45 do
			tree(deco, ringPos(r * 0.55, r * 0.95), rng:NextNumber(1.2, 2.0), Color3.fromRGB(40, 110, 55))
		end
		for _ = 1, 10 do
			rock(deco, ringPos(r * 0.3, r * 0.9), rng:NextNumber(0.8, 1.6))
		end
		torii(deco, CFrame.new(center + Vector3.new(-r * 0.4, 0, 0)) * CFrame.Angles(0, math.rad(90), 0), theme.accent)
	elseif island.Id == "Templo" then
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			pillar(deco, center + Vector3.new(r * 0.2 + math.cos(a) * r * 0.55, 0, math.sin(a) * r * 0.55), 22, Color3.fromRGB(230, 225, 215))
		end
		part(deco, { Name = "Altar", Size = Vector3.new(20, 2, 20), CFrame = CFrame.new(center + Vector3.new(r * 0.2, 1, 0)), Color = Color3.fromRGB(200, 195, 185), Material = Enum.Material.Marble })
		part(deco, { Name = "SpiritOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(6, 6, 6), CFrame = CFrame.new(center + Vector3.new(r * 0.2, 14, 0)),
			Color = theme.accent, Material = Enum.Material.Neon, CanCollide = false })
		torii(deco, CFrame.new(center + Vector3.new(-r * 0.4, 0, 0)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(210, 60, 50))
		for _ = 1, 8 do
			rock(deco, ringPos(r * 0.8, r * 0.95), rng:NextNumber(1, 2))
		end
	elseif island.Id == "Palacio" then
		local arena = center + Vector3.new(r * 0.25, 0, 0)
		part(deco, { Name = "Arena", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 90, 90),
			CFrame = CFrame.new(arena + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(50, 35, 60), Material = Enum.Material.Marble })
		-- borda de neon: um pouco maior e mais baixa que a arena (só o aro aparece, sem brigar com o piso)
		part(deco, { Name = "ArenaRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 93, 93),
			CFrame = CFrame.new(arena + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = theme.accent, Material = Enum.Material.Neon })
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			pillar(deco, arena + Vector3.new(math.cos(a) * 55, 0, math.sin(a) * 55), 30, Color3.fromRGB(90, 60, 110))
		end
		-- palácio ao fundo
		part(deco, { Name = "Keep", Size = Vector3.new(40, 40, 60), CFrame = CFrame.new(center + Vector3.new(r * 0.8, 20, 0)), Color = Color3.fromRGB(80, 55, 95), Material = Enum.Material.Brick })
		part(deco, { Name = "Roof", Size = Vector3.new(46, 4, 66), CFrame = CFrame.new(center + Vector3.new(r * 0.8, 42, 0)), Color = theme.accent, Material = Enum.Material.Metal })
	end


	----------------------------------------------------------------------------
	-- DETALHES: base de ilha flutuante, rochas no ar, lanternas no caminho e temas
	----------------------------------------------------------------------------
	local rockColor = island.Id == "Palacio" and Color3.fromRGB(60, 45, 70) or Color3.fromRGB(105, 92, 84)
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local d = rng:NextNumber(r * 0.35, r * 0.8)
		local h = rng:NextNumber(18, 46)
		local w = rng:NextNumber(10, 22)
		part(model, { Name = "UnderRock", Size = Vector3.new(w, h, w * 0.9),
			CFrame = CFrame.new(center + Vector3.new(math.cos(a) * d, -14 - h / 2, math.sin(a) * d)) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), a, rng:NextNumber(-0.2, 0.2)),
			Color = rockColor, Material = Enum.Material.Rock })
	end
	for _ = 1, 8 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = r + rng:NextNumber(18, 60)
		local s = rng:NextNumber(4, 11)
		local rockPos = center + Vector3.new(math.cos(a) * d, rng:NextNumber(6, 40), math.sin(a) * d)
		part(deco, { Name = "FloatingRock", Size = Vector3.new(s, s * 0.7, s), CFrame = CFrame.new(rockPos) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6), rng:NextNumber(-0.5, 0.5)),
			Color = rockColor, Material = Enum.Material.Rock })
		part(deco, { Name = "FloatingGrass", Size = Vector3.new(s * 0.9, 0.6, s * 0.9), CFrame = CFrame.new(rockPos + Vector3.new(0, s * 0.38, 0)),
			Color = theme.ground, Material = theme.groundMat })
	end
	local lampColor = island.Id == "Templo" and Color3.fromRGB(140, 210, 255) or island.Id == "Palacio" and Color3.fromRGB(255, 120, 60) or Color3.fromRGB(255, 190, 110)
	for x = -r * 0.55, r * 0.7, 32 do
		lantern(deco, center + Vector3.new(x, 0, 10), lampColor)
		lantern(deco, center + Vector3.new(x + 16, 0, -10), lampColor)
	end
	if island.Id == "Vila" then
		for i = 1, 10 do
			local side = i % 2 == 0 and 1 or -1
			cherryTree(deco, center + Vector3.new(-r * 0.6 + i * 18, 0, side * rng:NextNumber(20, 30)), rng:NextNumber(0.9, 1.25))
		end
		torii(deco, CFrame.new(center + Vector3.new(-r * 0.55, 0, 0)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(215, 50, 45))
		motes(deco, center + Vector3.new(0, 12, 0), Vector3.new(r * 1.6, 16, r * 1.6), Color3.fromRGB(255, 225, 150), 6, 0.3)
	elseif island.Id == "Floresta" then
		for _ = 1, 12 do
			bamboo(deco, ringPos(r * 0.3, r * 0.7))
		end
		-- árvore anciã
		local gp = center + Vector3.new(-r * 0.15, 0, -r * 0.45)
		part(deco, { Name = "AncientTrunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(40, 9, 9),
			CFrame = CFrame.new(gp + Vector3.new(0, 20, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(85, 60, 45), Material = Enum.Material.Wood })
		for i, off in ipairs({ Vector3.new(0, 42, 0), Vector3.new(10, 37, 4), Vector3.new(-10, 37, -3), Vector3.new(3, 36, -11), Vector3.new(-3, 38, 10) }) do
			local d = i == 1 and 26 or 18
			part(deco, { Name = "AncientCanopy", Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), CFrame = CFrame.new(gp + off),
				Color = Color3.fromRGB(35, 105 + i * 6, 55), Material = Enum.Material.Grass })
		end
		motes(deco, center + Vector3.new(0, 6, 0), Vector3.new(r * 1.6, 10, r * 1.6), Color3.fromRGB(200, 255, 120), 14, 0.1)
	elseif island.Id == "Templo" then
		for _ = 1, 9 do
			crystal(deco, ringPos(r * 0.25, r * 0.85), Color3.fromRGB(110, 190, 255), rng:NextNumber(0.8, 1.5))
		end
		local orb = deco:FindFirstChild("SpiritOrb")
		if orb then
			local light = Instance.new("PointLight")
			light.Color = theme.accent
			light.Range = 40
			light.Brightness = 3
			light.Parent = orb
			local e = Instance.new("ParticleEmitter")
			e.Color = ColorSequence.new(Color3.fromRGB(160, 220, 255), Color3.fromRGB(90, 140, 255))
			e.LightEmission = 1
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
			e.Lifetime = NumberRange.new(1.5, 2.5)
			e.Rate = 20
			e.Speed = NumberRange.new(3, 6)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Parent = orb
		end
		motes(deco, center + Vector3.new(r * 0.2, 10, 0), Vector3.new(r, 14, r), Color3.fromRGB(150, 210, 255), 10, 0.8)
	elseif island.Id == "Palacio" then
		local arena = center + Vector3.new(r * 0.25, 0, 0)
		for i = 0, 7 do
			local a = (i + 0.5) / 8 * math.pi * 2
			brazier(deco, arena + Vector3.new(math.cos(a) * 50, 0.5, math.sin(a) * 50))
		end
		for i = -1, 1, 2 do
			-- estandartes vermelhos no palácio
			part(deco, { Name = "Banner", Size = Vector3.new(0.4, 22, 8), CFrame = CFrame.new(center + Vector3.new(r * 0.8 - 20.5, 22, i * 16)),
				Color = Color3.fromRGB(170, 20, 35), Material = Enum.Material.Fabric })
			part(deco, { Name = "BannerTrim", Size = Vector3.new(0.5, 1, 8.4), CFrame = CFrame.new(center + Vector3.new(r * 0.8 - 20.5, 11, i * 16)),
				Color = theme.accent, Material = Enum.Material.Neon })
		end
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2 + 0.4
			local op = center + Vector3.new(math.cos(a) * r * 0.75, 0, math.sin(a) * r * 0.75)
			part(deco, { Name = "Obelisk", Size = Vector3.new(5, 34, 5), CFrame = CFrame.new(op + Vector3.new(0, 17, 0)), Color = Color3.fromRGB(35, 25, 45), Material = Enum.Material.Basalt })
			part(deco, { Name = "ObeliskRune", Size = Vector3.new(5.2, 20, 1), CFrame = CFrame.new(op + Vector3.new(0, 17, 0)), Color = Color3.fromRGB(255, 70, 50), Material = Enum.Material.Neon })
		end
		motes(deco, arena + Vector3.new(0, 8, 0), Vector3.new(100, 14, 100), Color3.fromRGB(255, 130, 50), 18, 2)
	end

	model.Parent = islandsFolder
end

islandsFolder.Parent = workspace
print("[MapBuilder] Mapa inicial criado (" .. #GameConfig.Islands .. " ilhas)")
