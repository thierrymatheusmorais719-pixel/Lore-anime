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

	model.Parent = islandsFolder
end

islandsFolder.Parent = workspace
print("[MapBuilder] Mapa inicial criado (" .. #GameConfig.Islands .. " ilhas)")
