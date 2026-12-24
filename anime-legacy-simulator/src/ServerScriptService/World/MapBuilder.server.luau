--!strict
-- MapBuilder (Script) — ServerScriptService > World > MapBuilder
-- Mapa inicial pronto: se NÃO existir Workspace.Islands, este script monta as 4 ilhas do GameConfig com
-- chão, cenário, Spawn, pontos de inimigos (atributo EnemyId) e Portais (atributo IslandId).
-- As peças (casas, árvores, castelo...) ficam no ModuleScript MapKit; aqui fica só ONDE cada coisa vai.
-- Se você já construiu o seu mapa no Studio (pasta Workspace.Islands), ele não faz nada.
-- Os outros scripts esperam Workspace.Islands com WaitForChild, então a ordem de execução não importa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Kit = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapKit"))
local Props = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapProps"))
local Wonders = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapWonders"))
local Village = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapVillage"))
local Districts = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapDistricts"))
local SeaConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SeaConfig"))

if workspace:FindFirstChild("Islands") then
	return
end

type Theme = {
	ground: Color3,
	groundMat: Enum.Material,
	path: Color3,
	pathMat: Enum.Material,
	accent: Color3,
	rock: Color3,
	lamp: Color3,
	core: number, -- raio do centro da ilha; dali até a beira (GameConfig.Islands.Radius) quem monta é o MapDistricts
	enemies: number,
}

local rgb = Color3.fromRGB
local THEMES: { [string]: Theme } = {
	Vila = { ground = rgb(108, 150, 80), groundMat = Enum.Material.Grass, path = rgb(206, 182, 142), pathMat = Enum.Material.Cobblestone,
		accent = rgb(226, 126, 92), rock = rgb(142, 126, 112), lamp = rgb(255, 190, 110), core = 120, enemies = 8 },
	Floresta = { ground = rgb(72, 120, 72), groundMat = Enum.Material.Grass, path = rgb(140, 112, 82), pathMat = Enum.Material.Ground,
		accent = rgb(120, 230, 150), rock = rgb(104, 104, 104), lamp = rgb(255, 190, 110), core = 130, enemies = 8 },
	Templo = { ground = rgb(168, 196, 168), groundMat = Enum.Material.Grass, path = rgb(226, 220, 208), pathMat = Enum.Material.Limestone,
		accent = rgb(90, 170, 255), rock = rgb(158, 162, 178), lamp = rgb(140, 210, 255), core = 130, enemies = 6 },
	Palacio = { ground = rgb(112, 88, 120), groundMat = Enum.Material.Slate, path = rgb(150, 126, 120), pathMat = Enum.Material.Slate,
		accent = rgb(255, 170, 60), rock = rgb(74, 60, 88), lamp = rgb(255, 120, 60), core = 150, enemies = 1 },
}

local islandsFolder = Instance.new("Folder")
islandsFolder.Name = "Islands"

local rng = Kit.rng
local V, CF = Vector3.new, CFrame.new

local function label(parent: BasePart, text: string, color: Color3, height: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 60)
	bb.StudsOffset = Vector3.new(0, height, 0)
	bb.MaxDistance = 200
	bb.Parent = parent
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Fondamento
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = bb
end

local FALL = V(-0.62, 0, 0.785).Unit -- por onde sai o córrego da Vila
-- lado (radianos) da cachoeira de cada ilha: ali o penhasco fica aberto
local WATERFALL: { [string]: number } = { Vila = math.rad(131), Floresta = math.atan2(-0.515, -0.857) }

for index, island in ipairs(GameConfig.Islands) do
	local theme = THEMES[island.Id] or THEMES.Vila
	local center = island.Center
	local model = Instance.new("Model")
	model.Name = island.Id
	local r, big = theme.core, island.Radius
	local deco = Instance.new("Folder")
	deco.Name = "Decoration"
	deco.Parent = model

	----------------------------------------------------------------------------
	-- CHÃO: topo, terra, base, penhascos e caminho de pedras
	----------------------------------------------------------------------------
	Kit.disc(model, "Ground", 4, big * 2, CF(center - V(0, 4, 0)), theme.ground, theme.groundMat)
	Kit.disc(model, "Dirt", 16, big * 2 - 6, CF(center - V(0, 20, 0)), rgb(120, 90, 60), Enum.Material.Ground)
	Kit.disc(model, "Base", 24, big * 1.94, CF(center - V(0, 42, 0)), theme.rock, Enum.Material.Rock)
	Kit.cliffs(deco, center, big, theme.ground, theme.groundMat, theme.rock, WATERFALL[island.Id])

	Kit.block(model, "Path", V(r * 1.7, 0.2, 13), CF(center + V(0, 0.1, 0)), Kit.shade(theme.path, -0.25), theme.pathMat)
	local x = -r * 0.84
	if island.Id == "Vila" or island.Id == "Floresta" then -- pedras de rio irregulares, com musgo nas beiradas
		Village.path(deco, { Vector2.new(-r * 0.84, 0), Vector2.new(r * 0.82, 0) }, 14, if island.Id == "Vila" then rgb(172, 162, 144) else rgb(132, 128, 118), function(px: number, pz: number)
			return center + V(px, 0.16, pz)
		end)
		x = r
	end
	while x < r * 0.82 do -- lajes irregulares, com meio-fio
		local w = rng:NextNumber(4.5, 6.5)
		local split = rng:NextNumber(-2, 2)
		for _, lane in ipairs({ { -6, split }, { split, 6 } }) do
			local z0, z1 = lane[1], lane[2]
			Kit.block(deco, "Paver", V(w - 0.4, 0.3, z1 - z0 - 0.4), CF(center + V(x + w / 2, 0.15, (z0 + z1) / 2)) * CFrame.Angles(0, rng:NextNumber(-0.03, 0.03), 0),
				Kit.shade(theme.path, rng:NextNumber(-0.1, 0.12)), theme.pathMat)
		end
		for side = -1, 1, 2 do
			Kit.block(deco, "Curb", V(w - 0.6, rng:NextNumber(0.5, 0.8), 1), CF(center + V(x + w / 2, 0.25, side * 6.9)) * CFrame.Angles(0, rng:NextNumber(-0.08, 0.08), 0), Kit.shade(theme.path, -0.3), Enum.Material.Slate)
		end
		x += w
	end

	Wonders.groundPatches(deco, center, big, theme.ground, theme.groundMat, math.floor(big * 0.24))

	-- Spawn: a peça é invisível; quem aparece é a plataforma redonda
	local spawnCf = CF(center + V(-r * 0.7, 0.5, 0))
	Kit.landing(deco, center + V(-r * 0.7, 0, 0), theme.accent, Kit.shade(theme.rock, 0.25))
	local spawnPart: BasePart
	if index == 1 then
		local sl = Instance.new("SpawnLocation")
		sl.Anchored = true
		sl.Size = V(12, 1, 12)
		sl.CFrame = spawnCf
		sl.Duration = 0
		sl.Parent = model
		spawnPart = sl
	else
		spawnPart = Kit.block(model, "Spawn", V(12, 1, 12), spawnCf, theme.accent, Enum.Material.SmoothPlastic)
	end
	spawnPart.Name = "Spawn"
	spawnPart.Transparency = 1
	spawnPart.CastShadow = false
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
	local function enemyAt(pos: Vector3)
		local sp = Kit.ghost(Kit.block(enemyFolder, "Spawn" .. #enemyFolder:GetChildren() + 1, V(4, 1, 4), CF(pos), theme.accent, Enum.Material.SmoothPlastic))
		sp.Transparency = 1
		sp.CastShadow = false
		sp:SetAttribute("EnemyId", enemyId)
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
			enemyAt(pos)
		end
	end

	-- portal para a PRÓXIMA ilha (na ponta direita)
	local nextIsland = GameConfig.Islands[index + 1]
	if nextIsland then
		local portal = Kit.portal(model, CF(center + V(r * 0.82, 0, 0)) * CFrame.Angles(0, math.rad(90), 0), theme.accent)
		portal:SetAttribute("IslandId", nextIsland.Id)
		label(portal, "→ " .. nextIsland.Name, rgb(230, 200, 255), 13)
	end

	----------------------------------------------------------------------------
	-- LUGARES LIVRES: nada nasce no caminho, na área de luta nem em cima de outra coisa
	----------------------------------------------------------------------------
	local taken: { { x: number, z: number, r: number } } = {}
	local function reserve(px: number, pz: number, radius: number): ()
		table.insert(taken, { x = px, z = pz, r = radius })
	end
	local function isFree(px: number, pz: number, radius: number): boolean
		if math.abs(pz) < 9 + radius or math.sqrt(px * px + pz * pz) > r * 0.97 - radius * 0.4 then
			return false
		end
		local fx, fz = (px - r * 0.2) / (r * 0.38 + radius), pz / (r * 0.43 + radius)
		if fx * fx + fz * fz < 1 then
			return false -- onde os inimigos andam
		end
		for _, t in ipairs(taken) do
			local dx, dz = px - t.x, pz - t.z
			if dx * dx + dz * dz < (t.r + radius) ^ 2 then
				return false
			end
		end
		return true
	end
	-- tenta `count` vezes um ponto livre entre as distâncias minR e maxR do centro
	local function scatter(count: number, radius: number, minR: number, maxR: number, place: (Vector3) -> ())
		for _ = 1, count do
			for _ = 1, 25 do
				local a, d = rng:NextNumber(0, math.pi * 2), r * math.sqrt(rng:NextNumber(minR * minR, maxR * maxR))
				local px, pz = math.cos(a) * d, math.sin(a) * d
				if isFree(px, pz, radius) then
					reserve(px, pz, radius)
					place(center + V(px, 0, pz))
					break
				end
			end
		end
	end
	-- enfeite rasteiro (capim, flores): pode ficar também na área de luta, porque não atrapalha
	local function sprinkle(count: number, place: (Vector3) -> ())
		for _ = 1, count do
			local a, d = rng:NextNumber(0, math.pi * 2), r * 0.96 * math.sqrt(rng:NextNumber(0, 1))
			local px, pz = math.cos(a) * d, math.sin(a) * d
			if math.abs(pz) > 9 then
				place(center + V(px, 0, pz))
			end
		end
	end
	-- trilha de pedras do caminho principal até um ponto
	local function trailTo(fromX: number, toX: number, toZ: number)
		Props.trail(deco, center + V(fromX, 0, if toZ > 0 then 8.5 else -8.5), center + V(toX, 0, toZ), theme.path)
	end
	local function facing(px: number, pz: number, tx: number, tz: number): CFrame
		return CFrame.lookAt(center + V(px, 0, pz), center + V(tx, 0, tz))
	end
	reserve(-r * 0.7, 0, 15)
	reserve(r * 0.82, 0, 16)
	for lx = -r * 0.52, r * 0.68, 34 do
		for side = 0, 1 do
			local px = lx + side * 17
			if (island.Id ~= "Palacio" or px < -r * 0.1) and (island.Id ~= "Vila" or math.abs(px + 30) > 15) then -- livres: a arena do boss e a praça da fonte
				Kit.stoneLantern(deco, center + V(px, 0, if side == 0 then 9.6 else -9.6), theme.lamp, Kit.shade(theme.rock, 0.15))
			end
		end
	end
	for i = 1, 10 do -- manchas de grama em outro tom
		local a, d = i * 2.4, r * rng:NextNumber(0.3, 0.75)
		local p = Kit.disc(deco, "GrassPatch", 0.03 + i * 0.004, rng:NextNumber(18, 38), CF(center + V(math.cos(a) * d, 0, math.sin(a) * d)), Kit.shade(theme.ground, if i % 2 == 0 then -0.08 else 0.08), theme.groundMat)
		p.CanCollide = false
		p.CastShadow = false
	end

	if island.Id == "Vila" then
		local leaf, pinks = rgb(94, 146, 70), { rgb(244, 164, 190), rgb(248, 188, 208), rgb(232, 142, 174) }
		local bark = rgb(98, 66, 58)
		-- montanhas ao fundo do arquipélago
		Wonders.seaTorii(deco, CF(center + V(-big - 130, -36, 0)) * CFrame.Angles(0, math.rad(90), 0), 3.4)
		Wonders.greatSakura(deco, center + V(-20, 4, -big - 125), 3.6, theme.ground, theme.rock, pinks[1])
		-- casas em volta da praça
		local blue, red, green = rgb(66, 92, 140), rgb(176, 66, 58), rgb(70, 120, 104)
		for _, h in ipairs({ { -74, -48, 18, 14, 1, red }, { -47, -76, 20, 15, 2, blue }, { -8, -87, 20, 14, 1, green }, { 32, -88, 18, 14, 2, red } }) do
			local hx, hz = h[1] :: number, h[2] :: number
			Kit.house(deco, facing(hx, hz, hx * 0.35, 0), { w = h[3] :: number, d = h[4] :: number, floors = h[5] :: number, wall = rgb(246, 234, 210), roof = h[6] :: Color3,
				trim = rgb(236, 226, 206), cloth = h[6] :: Color3 })
			local door = facing(hx, hz, hx * 0.35, 0)
			local grow = Kit.HouseScale
			local step = door * CF(0, 0, (-(h[4] :: number) / 2 - 8) * grow) - center
			trailTo(math.clamp(hx + 14, -66, 20), step.X, step.Z)
			Props.houseCorner(deco, door * CF(((h[3] :: number) / 2 + 1) * grow + 3.6, 0, -2) * CFrame.Angles(0, math.rad(-90), 0), leaf, pinks[2])
			for side = -1, 1, 2 do
				Props.pot(deco, (door * CF(side * 4.6 * grow, 0, (-(h[4] :: number) / 2 - 6.4) * grow)).Position, 0.9, rgb(96, 118, 160), leaf, pinks[1])
			end
			reserve(hx, hz, 22)
		end
		-- dojo
		Kit.house(deco, facing(8, 88, 0, 0), { w = 32, d = 18, floors = 2, wall = rgb(250, 240, 220), roof = rgb(58, 62, 84), trim = rgb(222, 180, 84), cloth = rgb(150, 40, 44) })
		reserve(8, 88, 31)
		for side = -1, 1, 2 do
			Kit.banner(deco, facing(8 + side * 20, 70, 8 + side * 20, 0), rgb(176, 44, 46), rgb(250, 236, 200))
			reserve(8 + side * 20, 70, 4)
		end
		-- feira, bonecos de treino e entrada
		for _, s in ipairs({ { -58, -19, red }, { -40, -21, blue }, { -44, 21, green } }) do
			Kit.stall(deco, facing(s[1] :: number, s[2] :: number, s[1] :: number, 0), s[3] :: Color3)
			reserve(s[1] :: number, s[2] :: number, 8)
		end
		for i = 0, 2 do
			local post = Kit.dummy(deco, CF(center + V(-34 + i * 8, 0, 50 - i * 4)) * CFrame.Angles(0, 0.4 - i * 0.3, 0))
			reserve(-34 + i * 8, 50 - i * 4, 4)
			if i == 1 then
				label(post, "Clique em Treinar!", rgb(120, 210, 255), 7)
			end
		end
		Kit.torii(deco, CF(center + V(-r * 0.55, 0, 0)) * CFrame.Angles(0, math.rad(90), 0), rgb(178, 58, 46))
		-- lago com ponte e cachoeira
		local pond = V(-60, 0, 58)
		Kit.pond(deco, center + pond, 15, FALL, 108, true) -- o córrego segue até o lago grande...
		local lake = pond + FALL * 140
		Kit.pond(deco, center + lake, 34, FALL, math.sqrt(big * big - lake.Magnitude ^ 2 + lake:Dot(FALL) ^ 2) - lake:Dot(FALL)) -- ...e de lá cai no mar
		Kit.bridge(deco, CF(center + pond + FALL * 86) * CFrame.lookAt(Vector3.zero, V(-FALL.Z, 0, FALL.X)).Rotation, 24, 7, rgb(206, 62, 50))
		reserve(lake.X, lake.Z, 41)
		for t = 30, 260, 12 do
			if t < 100 or t > 176 then
				reserve(pond.X + FALL.X * t, pond.Z + FALL.Z * t, 8)
			end
		end
		Kit.bridge(deco, CF(center + pond + FALL * 5) * CFrame.lookAt(Vector3.zero, V(-FALL.Z, 0, FALL.X)).Rotation, 37, 6, rgb(206, 62, 50))
		reserve(pond.X, pond.Z, 20)
		reserve(pond.X + FALL.X * 26, pond.Z + FALL.Z * 26, 12)
		trailTo(-20, 8, 70)
		trailTo(-50, -52, 38)
		-- praça com a fonte no centro, cercada por um anel de pedras
		local ring: { Vector2 } = {}
		for i = 0, 12 do
			local a = i / 12 * math.pi * 2
			table.insert(ring, Vector2.new(-30 + math.cos(a) * 13, math.sin(a) * 13))
		end
		Village.path(deco, ring, 6, rgb(158, 150, 136), function(px: number, pz: number)
			return center + V(px, 0.18, pz)
		end)
		Village.fountain(deco, center + V(-30, 0, 0), 1)
		Village.fallingLeaves(deco, center + V(-24, 34, 0), V(110, 2, 90), rgb(240, 186, 204), 9) -- pétalas soltas no vento
		-- mercadoria ao lado das barracas e lanternas quentes na rua
		for i, b in ipairs({ { -67, -21 }, { -31, -23 }, { -53, 23 } }) do
			for k = 0, 2 do
				Props.barrel(deco, CF(center + V(b[1] + k % 2 * 2.6, 0, b[2] - k * 1.7)), 0.85 + k * 0.1)
			end
			Props.crate(deco, CF(center + V(b[1] + 5, 0, b[2] - 1)) * CFrame.Angles(0, i * 0.5, 0), 1)
			reserve(b[1] + 2, b[2] - 1, 5)
		end
		-- vida da vila
		Props.well(deco, facing(-27, -44, 0, 0), rgb(120, 78, 60))
		reserve(-27, -44, 6)
		trailTo(-32, -28, -39)
		Props.garden(deco, facing(-101, -31, -60, -10))
		reserve(-101, -31, 11)
		Props.clothesline(deco, center + V(-31, 0, -66), center + V(-22, 0, -76))
		reserve(-27, -71, 7)
		Props.cart(deco, facing(56, -84, 30, -40))
		reserve(56, -84, 6)
		Props.bellTower(deco, facing(98, -34, 70, -20), rgb(70, 84, 120), rgb(150, 56, 48))
		reserve(98, -34, 12)
		Props.carpFlags(deco, CF(center + V(44, 0, 80)))
		reserve(44, 80, 8)
		Props.waterWheel(deco, CFrame.lookAt(center + pond + FALL * 25, center + pond + FALL * 40))
		Props.noticeBoard(deco, facing(-63, 13, -63, 0), red)
		reserve(-63, 13, 5)
		Props.signpost(deco, facing(-101, 13, -80, 0))
		reserve(-101, 13, 4)
		for _, sx in ipairs({ -52, -12 }) do
			Props.lanternString(deco, center + V(sx, 0, -11.6), center + V(sx, 0, 11.6), 14, { rgb(255, 160, 88), rgb(255, 206, 132), rgb(255, 184, 108) })
		end
		for _, b in ipairs({ { -38, 66 }, { -80, 40 } }) do
			Props.bench(deco, facing(b[1], b[2], pond.X, pond.Z))
			reserve(b[1], b[2], 4)
		end
		Props.crane(deco, facing(-50, 71, -60, 58))
		Props.crane(deco, facing(-54, 74, -66, 70))
		reserve(-52, 73, 4)
		Props.boat(deco, CF(center + V(-big - 60, -34, 110)) * CFrame.Angles(0, 0.7, 0), red)
		Props.boat(deco, CF(center + V(190, -34, big + 40)) * CFrame.Angles(0, -1.1, 0), blue)
		Props.fence(deco, center + V(-90, 0, -58), center + V(-68, 0, -82))
		Props.fence(deco, center + V(12, 0, -104), center + V(46, 0, -102))
		-- árvores e morros
		for _, m in ipairs({ { 88, 52 }, { 70, -66 }, { -96, 26 } }) do
			Kit.mound(deco, center + V(m[1], 0, m[2]), 34, 5, Kit.shade(theme.ground, 0.05), theme.groundMat)
			Kit.tree(deco, center + V(m[1], 4.6, m[2]), 1.35, pinks[1], bark, rgb(255, 190, 215))
			reserve(m[1], m[2], 17)
		end
		scatter(9, 8, 0.3, 0.92, function(p)
			Kit.tree(deco, p, rng:NextNumber(0.95, 1.25), pinks[rng:NextInteger(1, 3)], bark, rgb(255, 190, 215))
			Props.litter(deco, p, pinks[1], 8)
			Props.litter(deco, p, pinks[2], 5)
		end)
		scatter(12, 7, 0.72, 0.98, function(p)
			Kit.tree(deco, p, rng:NextNumber(0.85, 1.15), leaf, rgb(112, 78, 50))
		end)
		scatter(16, 3, 0.35, 0.97, function(p)
			Kit.bush(deco, p, rng:NextNumber(0.9, 1.3), leaf, pinks[rng:NextInteger(1, 3)])
		end)
		scatter(6, 4, 0.6, 0.97, function(p)
			Kit.boulder(deco, p, rng:NextNumber(0.6, 1), theme.rock, leaf)
		end)
		sprinkle(110, function(p)
			Kit.tuft(deco, p, 1, Kit.shade(theme.ground, 0.1))
		end)
		local petals = { rgb(255, 255, 250), rgb(255, 210, 90), rgb(255, 150, 190), rgb(170, 150, 255) }
		sprinkle(44, function(p)
			Kit.flowers(deco, p, petals[rng:NextInteger(1, 4)])
		end)
		sprinkle(24, function(p)
			Props.pebbles(deco, p, theme.rock)
		end)
		sprinkle(34, function(p)
			Wonders.tallGrass(deco, p, 1, Kit.shade(theme.ground, 0.04))
		end)
		Kit.motes(deco, center + V(0, 12, 0), V(r * 1.6, 16, r * 1.6), rgb(255, 225, 150), 6, 0.3)
	elseif island.Id == "Floresta" then
		local pine, leaf = rgb(46, 118, 74), rgb(70, 146, 70)
		Kit.torii(deco, CF(center + V(-r * 0.48, 0, 0)) * CFrame.Angles(0, math.rad(90), 0), rgb(196, 56, 48))
		for side = -1, 1, 2 do
			Wonders.foxGuardian(deco, facing(-r * 0.48 + 1, side * 18, -r, side * 10), 1.45, rgb(110, 240, 190))
			reserve(-r * 0.48 + 1, side * 18, 8)
		end
		Kit.ancientTree(deco, center + V(-34, 0, -78), leaf)
		reserve(-34, -78, 24)
		Kit.watchtower(deco, facing(-42, 42, 0, 0), rgb(70, 60, 120))
		reserve(-42, 42, 11)
		Kit.watchtower(deco, facing(88, -58, 0, 0), rgb(70, 60, 120))
		reserve(88, -58, 11)
		Kit.house(deco, facing(14, 94, 6, 0), { w = 22, d = 14, floors = 1, wall = rgb(214, 200, 172), roof = rgb(66, 78, 92), trim = rgb(150, 160, 170), cloth = rgb(60, 62, 110) })
		reserve(14, 94, 18)
		-- mini santuário perto da árvore anciã
		Kit.torii(deco, facing(-24, -46, -34, -78) * CFrame.Angles(0, 0, 0), rgb(196, 56, 48))
		reserve(-24, -46, 12)
		trailTo(-20, -24, -40)
		trailTo(-30, -38, 32)
		trailTo(-20, 12, 78)
		Props.camp(deco, facing(-84, 58, -60, 20), rgb(92, 84, 130))
		reserve(-84, 58, 17)
		trailTo(-66, -78, 46)
		Props.treehouse(deco, facing(58, 86, 40, 40), leaf, rgb(110, 70, 58))
		reserve(58, 86, 15)
		reserve(46, 60, 13) -- clareira na frente, para a casa aparecer
		reserve(34, 36, 9)
		trailTo(20, 50, 72)
		for i = 0, 2 do
			Props.target(deco, facing(-88 + i * 7, -46 - i * 6, -60, -14))
			reserve(-88 + i * 7, -46 - i * 6, 5)
		end
		for i = 0, 4 do
			Props.jizo(deco, facing(-2 + i * 3.4, -68 - i * 0.6, -6 + i * 3.4, -40), 0.8 + (i % 3) * 0.14)
		end
		reserve(5, -69, 10)
		Props.miniShrine(deco, facing(98, 48, 70, 20), rgb(74, 88, 96))
		reserve(98, 48, 7)
		Props.signpost(deco, facing(-108, -13, -80, 0))
		for _, sx in ipairs({ -40, -26 }) do
			Props.lanternString(deco, center + V(sx, 0, -11.6), center + V(sx, 0, 11.6), 14, { rgb(255, 190, 100), rgb(140, 240, 170) })
		end
		scatter(9, 6, 0.35, 0.9, function(p)
			Kit.bamboo(deco, p)
		end)
		scatter(34, 7, 0.45, 0.99, function(p)
			Kit.pine(deco, p, rng:NextNumber(1.2, 2.1), if rng:NextNumber() < 0.5 then pine else Kit.shade(pine, 0.08))
		end)
		scatter(10, 7, 0.4, 0.95, function(p)
			Kit.tree(deco, p, rng:NextNumber(1.1, 1.6), leaf, rgb(98, 70, 50))
		end)
		scatter(12, 4, 0.3, 0.97, function(p)
			Kit.boulder(deco, p, rng:NextNumber(0.8, 1.6), theme.rock, leaf)
		end)
		scatter(16, 3, 0.3, 0.97, function(p)
			local glow = rng:NextNumber() < 0.6
			for i = 1, 3 do
				Kit.mushroom(deco, p + V(math.cos(i * 2.1) * 1.8, 0, math.sin(i * 2.1) * 1.8), 0.45 + i * 0.22, if glow then rgb(90, 220, 235) else rgb(214, 66, 56), glow and i == 3)
			end
		end)
		scatter(16, 3, 0.3, 0.97, function(p)
			Kit.bush(deco, p, rng:NextNumber(0.9, 1.4), leaf, nil)
		end)
		scatter(4, 5, 0.4, 0.8, function(p) -- troncos caídos com musgo
			local a = rng:NextNumber(0, 3)
			local d = V(math.cos(a), 0, math.sin(a)) * 6
			Kit.limb(deco, "FallenLog", p - d + V(0, 1.2, 0), p + d + V(0, 1.4, 0), 2.6, rgb(96, 70, 52), Enum.Material.Wood)
			Kit.blob(deco, "Moss", V(6, 1.2, 2.6), CF(p + V(0, 2.5, 0)) * CFrame.Angles(0, -a, 0), leaf)
		end)
		sprinkle(56, function(p)
			Kit.tuft(deco, p, 1.2, Kit.shade(theme.ground, 0.12))
		end)
		scatter(26, 3, 0.35, 0.98, function(p)
			Props.fern(deco, p, rng:NextNumber(0.9, 1.4), Kit.shade(leaf, rng:NextNumber(-0.15, 0.1)))
		end)
		sprinkle(46, function(p)
			Wonders.tallGrass(deco, p, 1.25, Kit.shade(theme.ground, 0.06))
		end)
		sprinkle(34, function(p)
			Props.spiderLily(deco, p, rgb(226, 50, 56))
		end)
		sprinkle(24, function(p)
			Props.litter(deco, p, if rng:NextNumber() < 0.5 then rgb(196, 150, 70) else rgb(120, 160, 70), 4)
		end)
		sprinkle(24, function(p)
			Props.pebbles(deco, p, theme.rock)
		end)
		Kit.motes(deco, center + V(0, 6, 0), V(r * 1.6, 10, r * 1.6), rgb(200, 255, 120), 14, 0.1)
	elseif island.Id == "Templo" then
		local marble, trim, mint = rgb(238, 236, 232), rgb(206, 184, 130), rgb(120, 206, 190)
		-- pagode sagrado e altar
		Kit.pagoda(deco, facing(8, -92, 14, 0), 5, 12, rgb(244, 240, 230), rgb(150, 50, 46), rgb(58, 104, 128), trim, rgb(150, 215, 255))
		reserve(8, -92, 24)
		local altar = center + V(r * 0.2, 0, 0)
		Wonders.halo(deco, CF(center + V(8, 46, -124)), 46, rgb(150, 215, 255))
		Wonders.spiritKoi(deco, altar + V(0, 17, 0))
		for i = 0, 2 do
			Kit.disc(deco, "Altar", 0.7 + i * 0.6, 24 - i * 5, CF(altar), if i == 1 then trim else marble, Enum.Material.Marble)
		end
		local orb = Kit.block(deco, "SpiritOrb", V(6, 6, 6), CF(altar + V(0, 14, 0)), theme.accent, Enum.Material.Neon)
		orb.Shape = Enum.PartType.Ball
		orb.CanCollide = false
		for k = 0, 1 do -- anéis de pedra flutuando em volta do orbe
			for i = 0, 9 do
				local a = i / 10 * math.pi * 2
				Kit.ghost(Kit.block(deco, "OrbRing", V(1, 3.2, 0.8), CF(altar + V(0, 14, 0)) * CFrame.Angles(0.5 - k * 1.1, 0, 0.35) * CFrame.Angles(0, a, 0) * CF(6 + k * 2.6, 0, 0) * CFrame.Angles(math.rad(90), 0, 0),
					if i % 2 == 0 then trim else marble, Enum.Material.Marble))
			end
		end
		Kit.pointLight(orb, theme.accent, 40, 3)
		local e = Instance.new("ParticleEmitter")
		e.Color = ColorSequence.new(rgb(160, 220, 255), rgb(90, 140, 255))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(1.5, 2.5)
		e.Rate = 20
		e.Speed = NumberRange.new(3, 6)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Parent = orb
		-- colunata em volta da área de luta, com vigas ligando as colunas
		local spots: { Vector3 } = {}
		for i = 0, 13 do
			local a = (i + 0.5) / 14 * math.pi * 2
			table.insert(spots, V(r * 0.2 + math.cos(a) * r * 0.46, 0, math.sin(a) * r * 0.49))
		end
		for i, p in ipairs(spots) do
			local broken = i == 4 or i == 9
			Kit.column(deco, center + p, if broken then 11 else 22, marble, trim, broken)
			reserve(p.X, p.Z, 5)
			local q = spots[i % #spots + 1]
			if not broken and i ~= 3 and i ~= 8 and i % 7 ~= 0 then
				local a, b = center + p + V(0, 24.6, 0), center + q + V(0, 24.6, 0)
				Kit.block(deco, "Architrave", V(4, 1.8, (b - a).Magnitude + 3), CFrame.lookAt((a + b) / 2, b), marble, Enum.Material.Marble)
				Kit.block(deco, "ArchitraveTrim", V(4.8, 0.6, (b - a).Magnitude + 4), CFrame.lookAt((a + b) / 2, b) * CF(0, 1.2, 0), trim, Enum.Material.Marble)
			end
		end
		Kit.torii(deco, CF(center + V(-r * 0.48, 0, 0)) * CFrame.Angles(0, math.rad(90), 0), rgb(232, 232, 240))
		-- lagoa espiritual (sem córrego) e natureza clara
		Kit.disc(deco, "SpiritPool", 0.24, 34, CF(center + V(-34, 0, 62)), SeaConfig.Pond, Enum.Material.SmoothPlastic).Reflectance = 0.3
		for i = 0, 21 do
			local a = i / 22 * math.pi * 2
			Kit.block(deco, "PoolStone", V(2.6, 1.4, 2), CF(center + V(-34 + math.cos(a) * 17.4, 0.4, 62 + math.sin(a) * 17.4)) * CFrame.Angles(0.15, -a, 0.1), marble, Enum.Material.Marble)
		end
		Kit.crystal(deco, center + V(-34, 0, 62), rgb(110, 190, 255), 1.5)
		reserve(-34, 62, 21)
		for i = 0, 5 do
			local a = i * 1.05 + 0.4
			Props.floatingLantern(deco, center + V(-34 + math.cos(a) * 11.5, 0.24, 62 + math.sin(a) * 11.5))
		end
		trailTo(-40, -36, 44)
		Props.bellTower(deco, facing(-70, -54, -50, -20), rgb(58, 104, 128), rgb(150, 50, 46))
		reserve(-70, -54, 13)
		trailTo(-66, -64, -42)
		Props.incense(deco, facing(-46, -38, -40, 0))
		reserve(-46, -38, 4)
		Props.wishRack(deco, facing(-38, -66, -34, -30), rgb(58, 104, 128))
		reserve(-38, -66, 6)
		Props.zenGarden(deco, facing(56, 92, 44, 40), mint)
		reserve(56, 92, 17)
		for _, l in ipairs({ { -6, -70 }, { 24, -72 }, { -26, -88 }, { 40, -84 } }) do
			Kit.stoneLantern(deco, center + V(l[1], 0, l[2]), theme.lamp, marble)
			reserve(l[1], l[2], 3)
		end
		local peak = center + V(8, 29, -92)
		Props.prayerFlags(deco, peak + V(-13, 0, 13), center + V(-34, 7, -44), 4)
		Props.prayerFlags(deco, peak + V(15, 0, 11), center + V(62, 9, -72), 4)
		Kit.disc(deco, "FlagPole", 9.2, 0.6, CF(center + V(62, 0, -72)), rgb(150, 50, 46), Enum.Material.Wood)
		Kit.disc(deco, "FlagPole", 7.2, 0.6, CF(center + V(-34, 0, -44)), rgb(150, 50, 46), Enum.Material.Wood)
		reserve(62, -72, 3)
		reserve(-34, -44, 3)
		scatter(8, 5, 0.3, 0.92, function(p)
			Kit.crystal(deco, p, rgb(110, 190, 255), rng:NextNumber(0.8, 1.4))
		end)
		scatter(12, 8, 0.45, 0.96, function(p)
			Kit.tree(deco, p, rng:NextNumber(1, 1.4), if rng:NextNumber() < 0.5 then mint else rgb(178, 190, 255), rgb(206, 200, 206))
		end)
		scatter(12, 4, 0.5, 0.97, function(p)
			Kit.boulder(deco, p, rng:NextNumber(0.8, 1.7), theme.rock, mint)
		end)
		scatter(14, 3, 0.35, 0.97, function(p)
			Kit.bush(deco, p, rng:NextNumber(0.9, 1.3), mint, rgb(255, 255, 255))
		end)
		sprinkle(30, function(p)
			Kit.flowers(deco, p, if rng:NextNumber() < 0.5 then rgb(150, 190, 255) else rgb(255, 255, 255))
		end)
		sprinkle(36, function(p)
			Kit.tuft(deco, p, 1, Kit.shade(mint, -0.05))
		end)
		sprinkle(30, function(p)
			Wonders.tallGrass(deco, p, 1, Kit.shade(mint, 0.1))
		end)
		sprinkle(26, function(p)
			Props.pebbles(deco, p, marble)
		end)
		sprinkle(24, function(p)
			Props.litter(deco, p, if rng:NextNumber() < 0.5 then mint else rgb(188, 198, 255), 4)
		end)
		scatter(12, 3, 0.4, 0.96, function(p)
			Props.fern(deco, p, 1, mint)
		end)
		Kit.motes(deco, center + V(r * 0.2, 10, 0), V(r, 14, r), rgb(150, 210, 255), 10, 0.8)
	elseif island.Id == "Palacio" then
		local gold, maple = rgb(236, 186, 70), { rgb(206, 48, 48), rgb(232, 88, 44), rgb(176, 34, 60) }
		local arena = center + V(r * 0.25, 0, 0)
		-- arena: piso em anéis, raios dourados e aro de luz (o topo continua em Y = 1)
		Kit.disc(deco, "ArenaRing", 0.8, 93, CF(arena), theme.accent, Enum.Material.Neon)
		Kit.disc(deco, "Arena", 1, 90, CF(arena), rgb(58, 42, 68), Enum.Material.Marble)
		Kit.disc(deco, "ArenaInlay", 1.03, 66, CF(arena), gold, Enum.Material.Metal)
		Kit.disc(deco, "ArenaInlay", 1.06, 64.4, CF(arena), rgb(78, 56, 88), Enum.Material.Marble)
		Kit.disc(deco, "ArenaInlay", 1.09, 26, CF(arena), gold, Enum.Material.Metal)
		Kit.disc(deco, "ArenaInlay", 1.12, 24.6, CF(arena), rgb(120, 28, 44), Enum.Material.Marble)
		for i = 0, 15 do
			Kit.block(deco, "ArenaRay", V(if i % 2 == 0 then 1.4 else 0.6, 0.1, 19), CF(arena) * CFrame.Angles(0, i / 16 * math.pi * 2, 0) * CF(0, 1.05, 22.6), gold, Enum.Material.Metal)
		end
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			if i ~= 0 and i ~= 4 then -- livre na entrada e na frente do castelo
				Kit.column(deco, arena + V(math.cos(a) * 54, 0, math.sin(a) * 54), 26, rgb(112, 78, 130), gold, false)
			end
			local b = (i + 0.5) / 8 * math.pi * 2
			Kit.brazier(deco, arena + V(math.cos(b) * 50, 0, math.sin(b) * 50))
		end
		reserve(r * 0.25, 0, 60)
		-- castelo, muros e jardim de bordos vermelhos
		Kit.castle(deco, facing(r * 0.78, 0, 0, 0), rgb(176, 132, 176), rgb(96, 62, 128), rgb(255, 176, 84))
		reserve(r * 0.78, 0, 42)
		Wonders.dragon(deco, center + V(r * 0.78, 0, 0))
		local last = V(math.cos(-1.25), 0, math.sin(-1.25)) * r * 0.9
		for i = 1, 14 do -- muralha fechando os fundos da ilha
			local a = -1.25 + 2.5 * i / 14
			local p = V(math.cos(a), 0, math.sin(a)) * r * 0.9
			Kit.wall(deco, center + last, center + p, 10, rgb(160, 122, 164), rgb(96, 62, 128))
			reserve(p.X, p.Z, 6)
			last = p
		end
		Kit.torii(deco, CF(center + V(-r * 0.5, 0, 0)) * CFrame.Angles(0, math.rad(90), 0), rgb(150, 28, 40))
		for i = 0, 5 do
			local side = if i % 2 == 0 then 1 else -1
			local bx = -r * 0.46 + (i // 2) * 15
			Kit.banner(deco, CF(center + V(bx, 0, side * 14)) * CFrame.Angles(0, math.rad(90) * side, 0), rgb(150, 24, 40), gold)
			reserve(bx, side * 14, 3)
		end
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2 + 0.95
			local ox, oz = math.cos(a) * r * 0.72, math.sin(a) * r * 0.72
			if isFree(ox, oz, 4) then
				Kit.obelisk(deco, center + V(ox, 0, oz), rgb(255, 80, 50))
				reserve(ox, oz, 6)
			end
		end
		local carpet = Kit.block(deco, "Carpet", V(52, 0.1, 5.4), CF(center + V(-35, 0.38, 0)), rgb(158, 26, 42), Enum.Material.Carpet)
		carpet.CanCollide = false
		for side = -1, 1, 2 do
			Kit.block(deco, "CarpetTrim", V(52, 0.12, 0.5), CF(center + V(-35, 0.38, side * 2.7)), gold, Enum.Material.Fabric).CanCollide = false
			Props.taiko(deco, facing(-28, side * 25, -28, 0))
			reserve(-28, side * 25, 6)
			Props.weaponRack(deco, facing(-48, side * 24, -48, 0))
			reserve(-48, side * 24, 6)
			Props.swordMonument(deco, facing(-22, side * 48, -10, 0), rgb(255, 90, 60))
			reserve(-22, side * 48, 7)
			Props.treasure(deco, facing(92, side * 50, 60, side * 40))
			reserve(92, side * 50, 5)
			Props.guardTower(deco, facing(36, side * 122, 36, 0), rgb(176, 132, 176), rgb(96, 62, 128), rgb(255, 176, 84))
			reserve(36, side * 122, 12)
		end
		for _, l in ipairs({ { -88, -66, 9 }, { -72, 84, 8 }, { -4, -104, 7 } }) do
			Props.lavaPool(deco, center + V(l[1], 0, l[2]), l[3])
			reserve(l[1], l[2], l[3] + 4)
		end
		scatter(18, 7, 0.3, 0.9, function(p)
			Kit.tree(deco, p, rng:NextNumber(1, 1.5), maple[rng:NextInteger(1, 3)], rgb(62, 44, 52), rgb(255, 110, 70))
		end)
		scatter(12, 4, 0.4, 0.97, function(p)
			Kit.boulder(deco, p, rng:NextNumber(0.8, 1.6), theme.rock)
		end)
		scatter(6, 5, 0.4, 0.95, function(p)
			Kit.crystal(deco, p, rgb(255, 90, 60), rng:NextNumber(0.7, 1.1))
		end)
		scatter(16, 3, 0.3, 0.95, function(p)
			Kit.bush(deco, p, rng:NextNumber(0.9, 1.3), rgb(150, 50, 70), rgb(255, 190, 90))
		end)
		sprinkle(40, function(p)
			Props.litter(deco, p, maple[rng:NextInteger(1, 3)], 4)
		end)
		sprinkle(30, function(p)
			Props.pebbles(deco, p, theme.rock)
		end)
		sprinkle(34, function(p)
			Kit.tuft(deco, p, 1.1, rgb(150, 70, 84))
		end)
		for i = 0, 11 do -- fendas de lava em volta da arena
			local a = i / 12 * math.pi * 2 + 0.2
			local d = rng:NextNumber(60, 66)
			local p = V(r * 0.25 + math.cos(a) * d, 0.06, math.sin(a) * d)
			if math.abs(p.Z) > 14 and p.X < r * 0.52 then
				Kit.block(deco, "LavaCrack", V(0.8, 0.1, 9), CF(center + p) * CFrame.Angles(0, -a + rng:NextNumber(-0.8, 0.8), 0), rgb(255, 96, 40), Enum.Material.Neon)
			end
		end
		Kit.motes(deco, arena + V(0, 8, 0), V(100, 14, 100), rgb(255, 130, 50), 18, 2)
	end

	-- bairros novos, do centro até a beira
	local dock = 180
	for _, spot in ipairs(SeaConfig.CliffDocks) do
		dock = if spot.Id == island.Id then spot.Dock else dock
	end
	Districts.build(island.Id, {
		deco = deco, center = center, core = r, big = big, ground = theme.ground, groundMat = theme.groundMat, path = theme.path, pathMat = theme.pathMat,
		rock = theme.rock, lamp = theme.lamp, hills = {}, reserve = reserve, dock = math.rad(dock),
		enemy = function(px: number, pz: number)
			enemyAt(center + V(px, 0.5, pz))
		end,
	}, taken)
	model:SetAttribute("LodRange", big + 120)

	-- rochedos no mar e pedras flutuantes em volta
	for i = 1, 3 do
		local a = i * 2.1 + index + (if index == 1 then 0.75 else 0) -- na Vila, desvia do torii do mar
		local dir = V(math.cos(a), 0, math.sin(a))
		local size = rng:NextNumber(0.8, 1.4)
		local foot = center + dir * (big + 95 + i * 22)
		Kit.disc(deco, "SeaStackRoot", -36 - SeaConfig.Bed, 17 * size, CF(foot.X, SeaConfig.Bed, foot.Z), theme.rock, Enum.Material.Rock)
		Kit.seaStack(deco, center + dir * (big + 95 + i * 22) - V(0, 38, 0), size, theme.rock, theme.ground, if island.Id == "Palacio" then rgb(150, 40, 54) else rgb(56, 124, 82))
	end
	for i = 1, 5 do
		local a = i * 1.26 + index * 0.7
		local p = center + V(math.cos(a), 0, math.sin(a)) * (big + rng:NextNumber(26, 60)) + V(0, rng:NextNumber(10, 34), 0)
		local s = rng:NextNumber(4, 8)
		Kit.pyramid(deco, "FloatingRock", CF(p) * CFrame.Angles(math.pi, a, 0), s, s * 1.7, theme.rock, Enum.Material.Rock)
		Kit.pyramid(deco, "FloatingRock", CF(p) * CFrame.Angles(math.pi, a + math.pi / 4, 0), s * 0.92, s * 1.3, Kit.shade(theme.rock, 0.08), Enum.Material.Rock)
		Kit.disc(deco, "FloatingGrass", 0.8, s * 2.2, CF(p), theme.ground, theme.groundMat)
		Kit.bush(deco, p + V(0, 0.8, 0), s * 0.22, theme.ground, nil)
	end

	model.Parent = islandsFolder
end

-- quantas peças cada ilha tem: com StreamingEnabled a tela espera chegar tudo antes de animar o cenário (SceneryLife)
for _, model in ipairs(islandsFolder:GetChildren()) do
	local deco = model:FindFirstChild("Decoration")
	model:SetAttribute("Pieces", if deco then #deco:GetDescendants() else 0)
end
islandsFolder.Parent = workspace
print("[MapBuilder] Mapa inicial criado (" .. #GameConfig.Islands .. " ilhas)")
