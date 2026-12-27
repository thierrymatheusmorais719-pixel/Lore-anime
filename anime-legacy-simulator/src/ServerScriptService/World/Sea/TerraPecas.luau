--!strict
-- TerraPecas (ModuleScript) — ServerScriptService > World > Sea > TerraPecas
-- Construções que só existem na terra grande da ilha inicial: moinho, celeiro, fonte termal, ponte grande, escadaria, tablado de
-- treino, canteiro de flores, varal de peixe, pavilhão... Tudo com peças nativas. A FRENTE é o lado -Z do CFrame recebido.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local World = ServerScriptService:WaitForChild("World")
local Kit = require(World:WaitForChild("MapKit"))
local Wonders = require(World:WaitForChild("MapWonders"))
local SeaConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SeaConfig"))

local Pecas = {}
local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local rng = Kit.rng
local WOOD, DARK, CREAM, STONE = rgb(150, 104, 66), rgb(82, 56, 42), rgb(244, 232, 208), rgb(156, 150, 142)

local function group(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- uma construção pronta, aumentada em volta do pé dela
function Pecas.big(parent: Instance, name: string, cf: CFrame, k: number, build: (Instance, CFrame) -> ())
	local m = group(parent, name)
	build(m, cf)
	Kit.enlarge(m, cf, k)
end

function Pecas.windmill(parent: Instance, cf: CFrame, cap: Color3)
	local m = group(parent, "Moinho")
	Kit.frustum(m, "MillFoot", cf, 11, 11, 4, 0.5, STONE, M.Cobblestone)
	Kit.frustum(m, "MillWall", cf * CF(0, 4, 0), 10, 10, 32, 3.4, CREAM, M.Plaster)
	for i = 0, 3 do -- vigas nos cantos
		local a = i * math.pi / 2 + math.pi / 4
		Kit.limb(m, "MillBeam", (cf * CF(math.cos(a) * 14, 4, math.sin(a) * 14)).Position, (cf * CF(math.cos(a) * 9.3, 36, math.sin(a) * 9.3)).Position, 1.1, DARK, M.Wood)
	end
	Kit.block(m, "MillBalcony", V(24, 0.8, 24), cf * CF(0, 18, 0), WOOD, M.WoodPlanks)
	Kit.pyramid(m, "MillRoof", cf * CF(0, 36, 0), 9.4, 11, cap, M.Slate)
	Kit.block(m, "MillDoor", V(6, 10, 0.6), cf * CF(0, 7, -10.9) * CFrame.Angles(math.rad(6), 0, 0), DARK, M.WoodPlanks)
	for _, y in ipairs({ 14, 25 }) do
		local lit = Kit.block(m, "WindowPaper", V(4, 4, 0.5), cf * CF(0, y, -9.4 + y * 0.08), rgb(255, 214, 150), M.Neon)
		lit.CastShadow = false
	end
	local hub = cf * CF(0, 34, -10) * CFrame.Angles(0, 0, 0.4)
	Kit.limb(m, "MillAxle", (hub * CF(0, 0, 5)).Position, (hub * CF(0, 0, -2)).Position, 2.2, DARK, M.Wood)
	for i = 0, 3 do
		local arm = hub * CFrame.Angles(0, 0, i * math.pi / 2)
		Kit.block(m, "MillArm", V(1, 24, 0.8), arm * CF(0, 12, -1), DARK, M.Wood)
		Kit.ghost(Kit.block(m, "MillSail", V(6.4, 18, 0.3), arm * CF(3.4, 14, -1), if i % 2 == 0 then CREAM else cap, M.Fabric))
	end
end

function Pecas.barn(parent: Instance, cf: CFrame, color: Color3)
	local m = group(parent, "Celeiro")
	Kit.block(m, "BarnFloor", V(38, 1, 28), cf * CF(0, 0.3, 0), STONE, M.Cobblestone)
	for side = -1, 1, 2 do
		Kit.block(m, "BarnWall", V(1.2, 15, 26), cf * CF(side * 17.4, 8, 0), color, M.WoodPlanks)
		Kit.block(m, "BarnWall", V(11.5, 15, 1.2), cf * CF(side * 11.6, 8, -13), color, M.WoodPlanks)
		for z = -1, 1, 2 do
			Kit.limb(m, "BarnPost", (cf * CF(side * 17.6, 0, z * 13)).Position, (cf * CF(side * 17.6, 16, z * 13)).Position, 1.6, CREAM, M.Wood)
			-- telhado em dois tombos, como celeiro de verdade
			local low = cf * CF(side * 15.6, 18.6, 0) * CFrame.Angles(0, 0, side * math.rad(-58))
			local high = cf * CF(side * 6.6, 25.2, 0) * CFrame.Angles(0, 0, side * math.rad(-24))
			if z == 1 then
				Kit.block(m, "BarnRoof", V(11.5, 1.1, 31), low, rgb(96, 62, 52), M.WoodPlanks)
				Kit.block(m, "BarnRoof", V(15.4, 1.1, 31), high, rgb(112, 72, 58), M.WoodPlanks)
			end
		end
		-- porta aberta com o X branco
		local door = cf * CF(side * 6, 7, -13) * CFrame.Angles(0, side * math.rad(-100), 0) * CF(side * -3, 0, 0)
		Kit.block(m, "BarnDoor", V(6, 13, 0.7), door, color, M.WoodPlanks)
		Kit.block(m, "BarnCross", V(0.9, 13.6, 0.9), door * CFrame.Angles(0, 0, 0.42), CREAM, M.Wood)
		Kit.block(m, "BarnCross", V(0.9, 13.6, 0.9), door * CFrame.Angles(0, 0, -0.42), CREAM, M.Wood)
	end
	Kit.block(m, "BarnWall", V(34, 15, 1.2), cf * CF(0, 8, 13), color, M.WoodPlanks)
	for z = -1, 1, 2 do
		Kit.block(m, "BarnGable", V(30, 6, 1), cf * CF(0, 18, z * 12.9), color, M.WoodPlanks)
		Kit.block(m, "BarnGable", V(18, 5, 1), cf * CF(0, 22.6, z * 12.9), color, M.WoodPlanks)
		Kit.disc(m, "BarnWindow", 0.6, 5, cf * CF(0, 20, z * 13.3) * CFrame.Angles(math.rad(90), 0, 0), CREAM, M.Wood)
	end
	for i = 0, 4 do
		Pecas.hay(m, cf * CF(-12 + (i % 3) * 6, 0.8 + (i // 3) * 4, 8), 1)
	end
end

function Pecas.hay(parent: Instance, cf: CFrame, s: number)
	Kit.block(parent, "Hay", V(5.4, 4, 4) * s, cf * CF(0, 2 * s, 0), Kit.shade(rgb(222, 188, 96), rng:NextNumber(-0.08, 0.06)), M.Grass)
	Kit.block(parent, "HayRope", V(0.4, 4.1, 4.1) * s, cf * CF(1.2 * s, 2 * s, 0), rgb(150, 104, 60), M.Fabric)
end

-- fonte termal: poço redondo com água leitosa, pedras em volta e vapor
function Pecas.onsen(parent: Instance, pos: Vector3, r: number)
	local m = group(parent, "Onsen")
	Kit.disc(m, "OnsenBed", 0.5, r * 2 + 4, CF(pos), STONE, M.Cobblestone)
	local water = Kit.ghost(Kit.disc(m, "OnsenWater", 1.4, r * 2, CF(pos + V(0, 0.4, 0)), rgb(128, 204, 206), M.SmoothPlastic))
	water.Transparency = 0.25
	water.Reflectance = 0.12
	water.CastShadow = false
	local n = math.floor(r * 0.95)
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local s = rng:NextNumber(1.7, 2.6) * r / 11
		if i ~= 0 then -- entrada
			Kit.blob(m, "OnsenRock", V(4.2, 2.9, 3.6) * s, CF(pos + V(math.cos(a) * (r + 0.8), 0.7, math.sin(a) * (r + 0.8))) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Kit.shade(rgb(120, 114, 112), rng:NextNumber(-0.12, 0.12)), M.Slate)
		end
	end
	Wonders.vapor(m, pos + V(0, 3, 0), r * 0.9, rgb(240, 246, 250), 1.6, 5, V(1.5, 4, 0.6))
end

-- escadaria larga que acompanha uma subida do terreno
function Pecas.stairs(parent: Instance, from: Vector3, to: Vector3, width: number, stone: Color3)
	local m = group(parent, "Escadaria")
	local cf = CFrame.lookAt(from, V(to.X, from.Y, to.Z))
	local run, rise = ((to - from) * V(1, 0, 1)).Magnitude, to.Y - from.Y
	local n = math.ceil(run / 4.4)
	for i = 0, n - 1 do
		local y = rise * (i + 1) / n
		Kit.block(m, "Step", V(width, 2.6, run / n + 0.6), cf * CF(0, y - 1.1, -(i + 0.5) * run / n), Kit.shade(stone, i % 2 * 0.06 - 0.03), M.Slate)
	end
	local a, b = cf * CF(0, 0.6, 0), cf * CF(0, rise + 0.6, -run)
	for side = -1, 1, 2 do
		local p, q = (a * CF(side * (width / 2 + 1), 0, 0)).Position, (b * CF(side * (width / 2 + 1), 0, 0)).Position
		Kit.block(m, "StairWall", V(2.2, 4, (q - p).Magnitude), CFrame.lookAt((p + q) / 2, q), Kit.shade(stone, -0.12), M.Slate)
	end
end

-- ponte em arco com corrimão vermelho; `rise` = altura do meio. As pontas ficam exatamente em `a` e `b`
function Pecas.arch(parent: Instance, a: Vector3, b: Vector3, width: number, rise: number, color: Color3, legs: number?)
	local m = group(parent, "Ponte")
	local n = math.max(6, math.floor((b - a).Magnitude / 16))
	local dir = (b - a).Unit
	local side = V(-dir.Z, 0, dir.X)
	local function point(i: number): Vector3
		local t = i / n
		return a:Lerp(b, t) + V(0, rise * 4 * t * (1 - t), 0)
	end
	for i = 0, n - 1 do
		local p, q = point(i), point(i + 1)
		local cf = CFrame.lookAt((p + q) / 2, q)
		local long = (q - p).Magnitude + 0.4
		Kit.block(m, "Deck", V(width, 1.4, long), cf * CF(0, -0.6, 0), Kit.shade(WOOD, i % 2 * 0.05), M.WoodPlanks)
		for s = -1, 1, 2 do
			Kit.block(m, "DeckBeam", V(1.4, 2.6, long), cf * CF(s * (width / 2), -0.6, 0), Kit.shade(color, -0.2), M.Wood)
			Kit.block(m, "Handrail", V(0.9, 0.9, long), cf * CF(s * (width / 2), 4.4, 0), color, M.Wood)
			local foot = p + side * s * width / 2
			Kit.limb(m, "RailPost", foot, foot + V(0, 5.2, 0), 1.1, color, M.Wood)
			if legs and i > 0 and i % 2 == 0 then
				Kit.limb(m, "BridgeLeg", foot - V(0, 1, 0), V(foot.X, legs, foot.Z), 3, Kit.shade(color, -0.25), M.Wood)
			end
		end
	end
end

-- tablado redondo de treino, com cordas e bandeiras
function Pecas.ring(parent: Instance, cf: CFrame, r: number, cloth: Color3)
	local m = group(parent, "Tablado")
	Kit.disc(m, "RingBase", 1.2, r * 2, cf, rgb(126, 92, 64), M.WoodPlanks)
	Kit.disc(m, "RingFloor", 1.35, r * 2 - 4, cf, rgb(214, 190, 146), M.Fabric)
	Kit.ghost(Kit.disc(m, "RingMark", 1.42, r * 0.9, cf, cloth, M.Fabric))
	Kit.ghost(Kit.disc(m, "RingMark", 1.48, r * 0.76, cf, rgb(214, 190, 146), M.Fabric))
	local last: Vector3? = nil
	for i = 0, 12 do
		local a = i / 12 * math.pi * 2
		local p = (cf * CF(math.cos(a) * (r + 0.6), 0, math.sin(a) * (r + 0.6))).Position
		if i < 12 then
			Kit.limb(m, "RingPost", p, p + V(0, 5, 0), 0.8, DARK, M.Wood)
		end
		if last and i % 3 ~= 1 then
			Kit.ghost(Kit.limb(m, "RingRope", last + V(0, 4, 0), p + V(0, 4, 0), 0.35, rgb(222, 200, 150), M.Fabric))
		end
		last = p
	end
end

-- canteiro comprido de flores: fileiras coloridas em cima de terra fofa
function Pecas.flowerBed(parent: Instance, cf: CFrame, w: number, d: number, colors: { Color3 })
	local m = group(parent, "Canteiro")
	Kit.ghost(Kit.block(m, "BedSoil", V(w, 0.5, d), cf * CF(0, 0.1, 0), rgb(118, 86, 58), M.Ground)).CastShadow = false
	local rows = math.floor(d / 6)
	for i = 0, rows - 1 do
		local z = -d / 2 + (i + 0.5) * d / rows
		local green = Kit.ghost(Kit.block(m, "BedLeaves", V(w - 3, 1.5, 2.6), cf * CF(0, 0.9, z), rgb(84, 142, 68), M.LeafyGrass))
		green.CastShadow = false
		local n = math.floor(w / 7)
		for k = 0, n - 1 do
			local p = Kit.ghost(Kit.blob(m, "BedFlower", V(5.8, 1.6, 2.8), cf * CF(-w / 2 + (k + 0.5) * w / n, 1.8, z) * CFrame.Angles(0, rng:NextNumber(-0.2, 0.2), 0), Kit.shade(colors[i % #colors + 1], rng:NextNumber(-0.06, 0.1)), M.Grass))
			p.CastShadow = false
		end
	end
end

-- varal de peixe seco dos pescadores
function Pecas.fishRack(parent: Instance, cf: CFrame)
	local m = group(parent, "VaralDePeixe")
	for side = -1, 1, 2 do
		for z = -1, 1, 2 do
			Kit.limb(m, "RackPole", (cf * CF(side * 6, 0, z * 2)).Position, (cf * CF(side * 6, 7.4, 0)).Position, 0.6, DARK, M.Wood)
		end
	end
	Kit.limb(m, "RackBar", (cf * CF(-7, 7, 0)).Position, (cf * CF(7, 7, 0)).Position, 0.5, WOOD, M.Wood)
	for i = 0, 6 do
		Kit.ghost(Kit.blob(m, "DriedFish", V(0.7, 2.6, 1.1), cf * CF(-5.2 + i * 1.75, 5.4, 0), rgb(196, 176, 150), M.SmoothPlastic))
	end
end

-- pavilhão aberto: quatro pilares, telhado de beiral e um banco no meio
function Pecas.pavilion(parent: Instance, cf: CFrame, half: number, roof: Color3)
	local m = group(parent, "Pavilhao")
	Kit.block(m, "PavilionBase", V(half * 2 + 4, 1.2, half * 2 + 4), cf * CF(0, 0.3, 0), STONE, M.Slate)
	Kit.block(m, "PavilionFloor", V(half * 2 + 1, 0.4, half * 2 + 1), cf * CF(0, 1.1, 0), WOOD, M.WoodPlanks)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			Kit.limb(m, "PavilionPost", (cf * CF(x * half, 1, z * half)).Position, (cf * CF(x * half, 12, z * half)).Position, 1.2, rgb(168, 56, 46), M.Wood)
		end
	end
	Kit.roofTop(m, cf * CF(0, 11.6, 0), half + 1, half + 1, 6, roof, rgb(226, 190, 104), CREAM)
	Kit.block(m, "PavilionBench", V(half * 1.2, 1.6, 2), cf * CF(0, 2, half - 1.8), DARK, M.Wood)
	Kit.paperLantern(m, (cf * CF(0, 9.4, 0)).Position, rgb(255, 196, 120), 1.4)
end

-- espada fincada no chão
function Pecas.blade(parent: Instance, pos: Vector3, s: number, grip: Color3)
	local cf = CF(pos) * CFrame.Angles(rng:NextNumber(-0.16, 0.16), rng:NextNumber(0, 6.28), rng:NextNumber(-0.16, 0.16))
	Kit.block(parent, "FieldBlade", V(0.9, 7, 0.22) * s, cf * CF(0, 2.6 * s, 0), rgb(186, 192, 204), M.Metal)
	Kit.block(parent, "FieldGuard", V(2, 0.35, 1.3) * s, cf * CF(0, 6.2 * s, 0), rgb(204, 164, 84), M.Metal)
	Kit.block(parent, "FieldGrip", V(0.6, 3, 0.6) * s, cf * CF(0, 7.8 * s, 0), grip, M.Fabric)
end

-- placa de madeira com o nome da região
function Pecas.nameplate(parent: Instance, cf: CFrame, text: string)
	local m = group(parent, "Placa")
	for side = -1, 1, 2 do
		Kit.limb(m, "PlatePost", (cf * CF(side * 6, -0.5, 0)).Position, (cf * CF(side * 6, 9, 0)).Position, 1, DARK, M.Wood)
	end
	local board = Kit.block(m, "Plate", V(13, 4.4, 0.7), cf * CF(0, 6, 0), WOOD, M.WoodPlanks)
	Kit.block(m, "PlateRoof", V(15.4, 0.7, 3), cf * CF(0, 9.3, 0), rgb(150, 56, 48), M.Wood)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.MaxDistance = 220
		gui.Parent = board
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.Fondamento
		t.TextScaled = true
		t.TextColor3 = rgb(255, 240, 208)
		t.TextStrokeTransparency = 0.3
		t.Text = text
		t.Parent = gui
	end
end

Pecas.Water = SeaConfig.Water
return Pecas
