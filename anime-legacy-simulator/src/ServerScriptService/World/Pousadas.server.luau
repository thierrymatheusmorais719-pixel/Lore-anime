--!strict
-- Pousadas (Script) — ServerScriptService > World > Pousadas
-- Constrói as pousadas de PousadaConfig (dá para entrar) e cuida do descanso. O cliente não pede nada: quem dispara é o
-- ProximityPrompt, e aqui o servidor confere distância, vida e o intervalo entre dois descansos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local PousadaConfig = require(Modules:WaitForChild("PousadaConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local World = ServerScriptService:WaitForChild("World")
local Kit = require(World:WaitForChild("MapKit"))
local Quebraveis = require(World:WaitForChild("Quebraveis"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local EnemySkin = require(ServerScriptService:WaitForChild("Combat"):WaitForChild("EnemySkin"))

local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local DARK, PLANK, IVORY, STONE, GOLD, GLOW = rgb(58, 40, 36), rgb(150, 104, 70), rgb(238, 226, 204), rgb(128, 122, 118), rgb(255, 214, 130), rgb(255, 214, 150)
local HALF_W, HALF_D = 17, 12 -- metade da casa por dentro
local RISE = 1.6 -- o piso fica este tanto acima do ponto mais alto do chão

local folder = Instance.new("Folder")
folder.Name = "Pousadas"

--------------------------------------------------------------------------------
-- ONDE FICA
--------------------------------------------------------------------------------
-- devolve o meio do piso (frente = -Z) e a altura do chão em qualquer ponto
local function siteOf(inn: PousadaConfig.Inn): (CFrame?, ((number, number) -> number)?)
	local ground: (number, number) -> number
	local x, z, tx, tz
	local isle = SeaConfig.get(inn.Place)
	if isle then
		local land = SeaTerrain.landing(isle)
		x, z, tx, tz = isle.Center.X + inn.At.X, isle.Center.Z + inn.At.Z, isle.Center.X + land.X, isle.Center.Z + land.Z
		ground = function(gx, gz)
			return SeaTerrain.ground(isle, gx - isle.Center.X, gz - isle.Center.Z)
		end
	else
		local home = workspace:WaitForChild("Islands", 60)
		local island = home and home:WaitForChild(inn.Place, 60)
		local start = island and island:WaitForChild("Spawn", 60)
		if not start or not start:IsA("BasePart") then
			return nil, nil
		end
		local top = start.Position.Y - 0.5
		x, z, tx, tz = start.Position.X + inn.At.X, start.Position.Z + inn.At.Z, start.Position.X, start.Position.Z
		ground = function()
			return top
		end
	end
	local flat = CFrame.lookAt(V(x, 0, z), V(tx, 0, tz)) * CFrame.Angles(0, math.rad(inn.Turn), 0)
	local high = -math.huge
	for a = -20, 20, 10 do
		for b = -18, 14, 8 do
			local p = flat * V(a, 0, b)
			high = math.max(high, ground(p.X, p.Z))
		end
	end
	return flat + V(0, high + RISE, 0), ground
end

--------------------------------------------------------------------------------
-- A CASA
--------------------------------------------------------------------------------
local function lattice(m: Instance, cf: CFrame, w: number, h: number) -- janela de papel: moldura, luz e treliça fina
	Kit.block(m, "WindowFrame", V(w + 0.7, h + 0.7, 1.1), cf, DARK, M.Wood)
	local paper = Kit.ghost(Kit.block(m, "WindowPaper", V(w, h, 1.2), cf, GLOW, M.Neon))
	paper.CastShadow, paper.Transparency = false, 0.15
	for i = 1, 2 do
		Kit.ghost(Kit.block(m, "WindowBar", V(0.16, h, 1.36), cf * CF(-w / 2 + w * i / 3, 0, 0), DARK, M.Wood))
	end
	Kit.ghost(Kit.block(m, "WindowBar", V(w, 0.16, 1.36), cf * CF(0, h * 0.16, 0), DARK, M.Wood))
end

local function furnish(m: Instance, f: CFrame, inn: PousadaConfig.Inn)
	-- balcão do dono, estante com potes e placas de quarto
	Kit.block(m, "Counter", V(12, 2.3, 2), f * CF(0, 1.15, 4), PLANK, M.WoodPlanks)
	Kit.block(m, "CounterTop", V(13, 0.35, 2.7), f * CF(0, 2.45, 4), DARK, M.Wood)
	local bell = Kit.ghost(Kit.blob(m, "Bell", V(0.7, 0.6, 0.7), f * CF(4.2, 2.9, 4), GOLD, M.Metal))
	bell.CastShadow = false
	for row = 0, 1 do
		Kit.block(m, "Shelf", V(12, 0.25, 1.4), f * CF(0, 4.8 + row * 2.4, HALF_D - 1.3), DARK, M.Wood)
		for i = -1.5, 1.5 do
			local tone = if (i + 1.5 + row) % 3 == 0 then inn.Roof elseif (i + 1.5 + row) % 3 == 1 then rgb(214, 190, 150) else rgb(92, 120, 132)
			Kit.ghost(Kit.disc(m, "Jar", 1.1, 0.9, f * CF(i * 2.8, 5.48 + row * 2.4, HALF_D - 1.3), tone, M.SmoothPlastic)).CastShadow = false
		end
	end
	-- fogareiro no meio da sala, com almofadas em volta
	for side = -1, 1, 2 do
		local hearth = f * CF(side * 10.5, 0, -2)
		Kit.block(m, "Tatami", V(9, 0.16, 13), hearth * CF(0, 0.08, 0), rgb(186, 178, 122), M.Fabric)
		Kit.block(m, "Table", V(3.6, 0.3, 5.4), hearth * CF(0, 1.5, 0), DARK, M.Wood)
		for sx = -1, 1, 2 do
			Kit.block(m, "TableLeg", V(3, 1.3, 0.35), hearth * CF(0, 0.7, sx * 2.2), DARK, M.Wood)
			for sz = -1, 1, 2 do
				Kit.ghost(Kit.block(m, "Cushion", V(2, 0.4, 2), hearth * CF(sx * 3, 0.36, sz * 1.5), inn.Roof:Lerp(Color3.new(1, 1, 1), 0.12), M.Fabric))
			end
			Kit.ghost(Kit.disc(m, "Cup", 0.4, 0.5, hearth * CF(sx * 0.9, 1.65, sx * 1.5), IVORY, M.SmoothPlastic)).CastShadow = false
		end
		Kit.ghost(Kit.blob(m, "Teapot", V(1, 0.85, 1), hearth * CF(0, 2, 0), rgb(70, 74, 82), M.Metal))
		Kit.paperLantern(m, (f * CF(side * 10.5, 9.4, -2)).Position, GOLD, 1.5)
	end
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = rgb(255, 206, 146), 30, 1.1, false
	local holder = Kit.ghost(Kit.block(m, "RoomLight", V(0.4, 0.4, 0.4), f * CF(0, 9.6, -1), GOLD, M.SmoothPlastic))
	holder.Transparency = 1
	lamp.Parent = holder
end

local function build(inn: PousadaConfig.Inn, f: CFrame, ground: (number, number) -> number): Model
	local m = Instance.new("Model")
	m.Name = inn.Place
	local a, b, tall = HALF_W, HALF_D, 11
	-- alicerce até embaixo do ponto mais baixo do chão, piso e varanda na frente
	local low = math.huge
	for _, p in ipairs({ V(-a - 2, 0, -b - 7), V(a + 2, 0, -b - 7), V(-a - 2, 0, b + 2), V(a + 2, 0, b + 2), V(0, 0, -b - 7), V(0, 0, b) }) do
		local at = f * p
		low = math.min(low, ground(at.X, at.Z))
	end
	local deep = f.Position.Y - low + 1.5
	Kit.block(m, "Foundation", V(a * 2 + 2, deep, b * 2 + 8), f * CF(0, -deep / 2 - 0.4, -3), STONE, M.Cobblestone)
	Kit.block(m, "Floor", V(a * 2 + 3, 0.5, b * 2 + 9), f * CF(0, -0.25, -3), PLANK, M.WoodPlanks)
	-- degraus até o chão da frente
	local door = f * V(0, 0, -b - 10)
	local drop = math.clamp(f.Position.Y - ground(door.X, door.Z), 0.8, 14)
	local steps = math.ceil(drop / 0.95)
	for i = 1, steps do
		Kit.block(m, "Step", V(9, 1.15, 1.5), f * CF(0, -0.575 - i * drop / steps, -b - 7.4 - i * 1.15), if i % 2 == 0 then STONE else Kit.shade(STONE, 0.06), M.Slate)
	end
	-- paredes com pé-direito alto; na frente sobra o vão da porta
	local wall = IVORY:Lerp(inn.Roof, 0.05)
	Kit.block(m, "Wall", V(a * 2, tall, 0.8), f * CF(0, tall / 2, b), wall, M.Plaster)
	for s = -1, 1, 2 do
		Kit.block(m, "Wall", V(0.8, tall, b * 2), f * CF(s * a, tall / 2, 0), wall, M.Plaster)
		Kit.block(m, "Wall", V(a - 3.6, tall, 0.8), f * CF(s * (a + 3.6) / 2, tall / 2, -b), wall, M.Plaster)
		Kit.block(m, "Wainscot", V(a - 3.6, 2.6, 1), f * CF(s * (a + 3.6) / 2, 1.3, -b), DARK, M.WoodPlanks)
		Kit.block(m, "Wainscot", V(1, 2.6, b * 2), f * CF(s * a, 1.3, 0), DARK, M.WoodPlanks)
		lattice(m, f * CF(s * (a + 3.6) / 2, 6, -b), 8.4, 5)
		lattice(m, f * CF(s * a, 6, 0) * CFrame.Angles(0, math.pi / 2, 0), 9, 4.6)
		for _, x in ipairs({ 3.6, a }) do
			for _, z in ipairs({ -b, -b - 6.6 }) do
				Kit.block(m, "Post", V(0.9, tall, 0.9), f * CF(s * x, tall / 2, z), DARK, M.Wood)
			end
		end
		Kit.block(m, "Post", V(0.9, tall, 0.9), f * CF(s * a, tall / 2, b), DARK, M.Wood)
		Kit.block(m, "Rail", V(a - 3.6, 0.3, 0.3), f * CF(s * (a + 3.6) / 2, 2.6, -b - 6.6), DARK, M.Wood)
		Kit.block(m, "Rail", V(a - 3.6, 0.2, 0.2), f * CF(s * (a + 3.6) / 2, 1.5, -b - 6.6), DARK, M.Wood)
		-- pano da porta, em duas metades, e lanternas da entrada
		Kit.ghost(Kit.block(m, "Noren", V(3.2, 2.6, 0.14), f * CF(s * 1.75, 8.6, -b - 0.6), inn.Roof, M.Fabric))
		Kit.paperLantern(m, (f * CF(s * 5.4, 8, -b - 6.4)).Position, rgb(255, 156, 86), 1.7)
		-- vasos com planta ao lado da porta
		local pot = f * CF(s * 5.2, 0, -b - 1.8)
		Kit.disc(m, "Pot", 1.4, 1.7, pot * CF(0, 0.7, 0), Kit.shade(inn.Roof, -0.1), M.SmoothPlastic)
		Kit.ghost(Kit.blob(m, "Plant", V(2.2, 2, 2.2), pot * CF(0, 2.2, 0), rgb(70, 118, 58), M.Grass))
	end
	Kit.block(m, "Lintel", V(a * 2 + 1, 1, 1), f * CF(0, tall - 0.5, -b - 6.6), DARK, M.Wood)
	Kit.block(m, "Lintel", V(8, 1.2, 1), f * CF(0, tall - 0.6, -b), DARK, M.Wood)
	-- telhado grande, com a varanda embaixo dele, e a placa com o nome
	Kit.roofTop(m, f * CF(0, tall, -3), a + 3.4, b + 7, 11, inn.Roof, Kit.shade(inn.Roof, -0.22), wall)
	local skip = false
	for _, row in ipairs(m:GetChildren()) do -- telhado grande: uma fileira de telha sim, outra não, já desenha bem
		if row.Name == "TileRow" then
			skip = not skip
			if skip then
				row:Destroy()
			end
		end
	end
	local sign = Kit.block(m, "Sign", V(9.5, 2.3, 0.4), f * CF(0, tall - 1.9, -b - 7.3), DARK, M.Wood)
	Kit.block(m, "SignTrim", V(10, 0.25, 0.6), f * CF(0, tall - 0.7, -b - 7.3), GOLD, M.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize = Enum.NormalId.Front, Vector2.new(760, 184)
	gui.Parent = sign
	local text = Instance.new("TextLabel")
	text.Size, text.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	text.Font, text.TextScaled = Enum.Font.Fondamento, true
	text.TextColor3, text.Text = GOLD, "Pousada " .. inn.Name
	text.Parent = gui
	furnish(m, f, inn)
	return m
end

--------------------------------------------------------------------------------
-- O DONO E O DESCANSO
--------------------------------------------------------------------------------
local restAt: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player)
	restAt[player] = nil
end)

local function rest(player: Player, inn: PousadaConfig.Inn, spot: Vector3)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 or (root.Position - spot).Magnitude > PousadaConfig.Distance + 3 then
		return
	end
	local text = inn.Host .. ": " .. inn.Tip
	if humanoid.Health < humanoid.MaxHealth then
		local wait = (restAt[player] or -math.huge) + PousadaConfig.Cooldown - os.clock()
		if wait <= 0 then
			restAt[player] = os.clock()
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * PousadaConfig.Heal)
			text = "Você descansou e recuperou vida. " .. text
		else
			text = string.format("O chá fica pronto em %d s. ", math.ceil(wait)) .. text
		end
	end
	DataManager.notify(player, text, GOLD)
end

local function host(inn: PousadaConfig.Inn, f: CFrame)
	local model = EnemySkin.wear("Host" .. inn.Host, inn.Skin, 1):Clone()
	model.Name = inn.Host
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	EnemySkin.stand(model, f * CF(0, 0, 6.4))
	root.Anchored = true
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Rest"
	prompt.ActionText = "Descansar"
	prompt.ObjectText = inn.Host .. " • Pousada " .. inn.Name
	prompt.KeyboardKeyCode = PousadaConfig.Key
	prompt.MaxActivationDistance = PousadaConfig.Distance
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	model.Parent = folder
	local greet = EnemySkin.idle(model, inn.Skin)
	prompt.Triggered:Connect(function(player)
		greet()
		rest(player, inn, root.Position)
	end)
end

for _, inn in ipairs(PousadaConfig.Inns) do
	task.spawn(function()
		local f, ground = siteOf(inn)
		if not f or not ground then
			warn("[Pousadas] sem lugar para " .. inn.Name .. " em " .. inn.Place)
			return
		end
		build(inn, f, ground).Parent = folder
		for side = -1, 1, 2 do
			Quebraveis.crate(f * CF(side * 13.5, 1.75, -HALF_D - 4))
		end
		host(inn, f)
	end)
end
folder.Parent = workspace
