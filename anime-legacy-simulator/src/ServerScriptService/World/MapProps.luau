--!strict
-- MapProps (ModuleScript) — ServerScriptService > World > MapProps
-- Objetos que dão vida às ilhas: poço, varal, horta, carroça, sino, acampamento, casa na árvore, jardim de areia, tambores...
-- Usa as formas do MapKit. A FRENTE de cada objeto é o lado -Z do CFrame recebido.

local Kit = require(script.Parent:WaitForChild("MapKit"))

local Props = {}

local V = Vector3.new
local CF = CFrame.new
local M = Enum.Material
local rgb = Color3.fromRGB
local rng = Kit.rng
local block, disc, limb, blob, wedge, ghost, shade = Kit.block, Kit.disc, Kit.limb, Kit.blob, Kit.wedge, Kit.ghost, Kit.shade

local WOOD, DARK, STONE, GOLD = rgb(140, 94, 58), rgb(78, 52, 38), rgb(152, 148, 142), rgb(236, 186, 70)
local ROPE, STRAW, IRON = rgb(214, 190, 138), rgb(226, 192, 112), rgb(72, 72, 82)

local function group(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

--------------------------------------------------------------------------------
-- CHÃO
--------------------------------------------------------------------------------
-- Trilha de pedras soltas, com uma curva leve
function Props.trail(parent: Instance, from: Vector3, to: Vector3, color: Color3)
	local d = to - from
	local side = V(-d.Z, 0, d.X).Unit
	local n = math.floor(d.Magnitude / 3)
	local bend = rng:NextNumber(-3, 3)
	for i = 0, n do
		local t = i / n
		local p = from + d * t + side * (math.sin(t * math.pi) * bend + (if i % 2 == 0 then 0.8 else -0.8))
		ghost(disc(parent, "TrailStone", rng:NextNumber(0.12, 0.2), rng:NextNumber(2, 3), CF(p), shade(color, rng:NextNumber(-0.15, 0.1)), M.Slate))
	end
end

-- Folhas e pétalas caídas
function Props.litter(parent: Instance, pos: Vector3, color: Color3, radius: number)
	for i = 1, 5 do
		local a, d = i * 1.3 + rng:NextNumber(0, 1), radius * math.sqrt(rng:NextNumber(0.05, 1))
		ghost(disc(parent, "FallenLeaf", 0.08 + i * 0.01, rng:NextNumber(0.5, 1), CF(pos + V(math.cos(a) * d, 0, math.sin(a) * d)), shade(color, rng:NextNumber(-0.1, 0.15)), M.SmoothPlastic))
	end
end

function Props.pebbles(parent: Instance, pos: Vector3, color: Color3)
	for _ = 1, 4 do
		local s = rng:NextNumber(0.4, 1.1)
		blob(parent, "Pebble", V(s, s * 0.6, s * 0.8), CF(pos + V(rng:NextNumber(-1.6, 1.6), s * 0.15, rng:NextNumber(-1.6, 1.6))) * CFrame.Angles(0, s * 5, 0), shade(color, rng:NextNumber(-0.15, 0.15)), M.Slate)
	end
end

-- Samambaia: folhas arqueadas em roda
function Props.fern(parent: Instance, pos: Vector3, s: number, color: Color3)
	for i = 0, 4 do
		local cf = CF(pos) * CFrame.Angles(0, i * 1.257 + rng:NextNumber(-0.2, 0.2), 0)
		ghost(wedge(parent, "FernLeaf", V(0.9 * s, 0.14, 2.2 * s), cf * CFrame.Angles(0.75, 0, 0) * CF(0, 0, -1 * s), color, M.LeafyGrass))
		ghost(wedge(parent, "FernLeaf", V(0.8 * s, 0.14, 2 * s), cf * CF(0, 1.4 * s, -1.5 * s) * CFrame.Angles(-0.25, 0, 0) * CF(0, 0, -0.9 * s), shade(color, 0.12), M.LeafyGrass))
	end
end

-- Lírio-aranha vermelho
function Props.spiderLily(parent: Instance, pos: Vector3, color: Color3)
	local h = rng:NextNumber(1.6, 2.3)
	ghost(block(parent, "Stem", V(0.12, h, 0.12), CF(pos + V(0, h / 2, 0)), rgb(96, 160, 84), M.SmoothPlastic))
	for i = 0, 3 do
		ghost(wedge(parent, "LilyPetal", V(0.16, 0.7, 0.9), CF(pos + V(0, h, 0)) * CFrame.Angles(0, i * 1.57, 0) * CF(0, 0.2, 0.5), color, M.SmoothPlastic))
	end
end

function Props.fence(parent: Instance, a: Vector3, b: Vector3)
	local d = b - a
	local n = math.max(1, math.floor(d.Magnitude / 4 + 0.5))
	for i = 0, n do
		local p = a + d * i / n
		limb(parent, "FencePost", p - V(0, 0.2, 0), p + V(0, 3, 0), 0.5, shade(WOOD, rng:NextNumber(-0.12, 0.08)), M.Wood)
	end
	for _, y in ipairs({ 1.2, 2.3 }) do
		block(parent, "FenceRail", V(0.25, 0.4, d.Magnitude), CFrame.lookAt((a + b) / 2 + V(0, y, 0), b + V(0, y, 0)), WOOD, M.Wood)
	end
end

--------------------------------------------------------------------------------
-- OBJETOS PEQUENOS
--------------------------------------------------------------------------------
function Props.barrel(parent: Instance, cf: CFrame, s: number)
	disc(parent, "Barrel", 3 * s, 2.2 * s, cf, WOOD, M.WoodPlanks)
	for _, y in ipairs({ 0.5, 2.2 }) do
		disc(parent, "BarrelHoop", 0.25 * s, 2.35 * s, cf * CF(0, y * s, 0), IRON, M.Metal)
	end
	disc(parent, "BarrelLid", 0.12, 1.9 * s, cf * CF(0, 2.95 * s, 0), shade(WOOD, 0.2), M.WoodPlanks)
end

function Props.crate(parent: Instance, cf: CFrame, s: number)
	block(parent, "Crate", V(2.2, 2.2, 2.2) * s, cf * CF(0, 1.1 * s, 0), shade(WOOD, 0.12), M.WoodPlanks)
	for _, y in ipairs({ 0.2, 2 }) do
		block(parent, "CrateBand", V(2.35, 0.35, 2.35) * s, cf * CF(0, y * s, 0), DARK, M.Wood)
	end
end

function Props.pot(parent: Instance, pos: Vector3, s: number, clay: Color3, leaf: Color3, flower: Color3?)
	disc(parent, "Pot", 1.4 * s, 1.5 * s, CF(pos), clay, M.CeramicTiles)
	disc(parent, "PotRim", 0.3 * s, 1.8 * s, CF(pos + V(0, 1.2 * s, 0)), shade(clay, 0.12), M.CeramicTiles)
	blob(parent, "PotPlant", V(2.1, 1.9, 2.1) * s, CF(pos + V(0, 2.1 * s, 0)), leaf)
	if flower then
		for i = 0, 2 do
			blob(parent, "Flower", V(0.6, 0.6, 0.6) * s, CF(pos + V(math.cos(i * 2.1) * 0.8, 2.6, math.sin(i * 2.1) * 0.8) * s), flower, M.SmoothPlastic)
		end
	end
end

-- Canto de uma casa: vasos, barril, caixas e lenha
function Props.houseCorner(parent: Instance, cf: CFrame, leaf: Color3, flower: Color3)
	local m = group(parent, "HouseCorner")
	Props.barrel(m, cf * CF(0, 0, 0), 1)
	Props.crate(m, cf * CF(2.6, 0, 0.4) * CFrame.Angles(0, 0.25, 0), 1)
	Props.crate(m, cf * CF(2.4, 2.2, 0.4) * CFrame.Angles(0, -0.3, 0), 0.7)
	Props.pot(m, (cf * CF(-2.4, 0, -0.6)).Position, 1, rgb(176, 96, 66), leaf, flower)
	for row = 0, 2 do -- lenha empilhada
		for k = 0, 3 - row do
			local p = cf * CF(5 + k * 0.85 + row * 0.42, 0.45 + row * 0.75, 0)
			limb(m, "Firewood", (p * CF(0, 0, -1.4)).Position, (p * CF(0, 0, 1.4)).Position, 0.82, shade(WOOD, rng:NextNumber(-0.2, 0.1)), M.Wood)
		end
	end
end

function Props.bench(parent: Instance, cf: CFrame)
	block(parent, "Bench", V(6, 0.4, 1.8), cf * CF(0, 1.7, 0), shade(WOOD, 0.1), M.WoodPlanks)
	for sx = -1, 1, 2 do
		block(parent, "BenchLeg", V(0.5, 1.5, 1.5), cf * CF(sx * 2.4, 0.75, 0), DARK, M.Wood)
	end
	ghost(block(parent, "Cushion", V(1.8, 0.3, 1.5), cf * CF(-1.4, 2, 0), rgb(190, 60, 60), M.Fabric))
end

function Props.signpost(parent: Instance, cf: CFrame)
	limb(parent, "SignPole", cf.Position, (cf * CF(0, 7, 0)).Position, 0.6, DARK, M.Wood)
	for i = 0, 2 do
		local turn = cf * CF(0, 6 - i * 1.4, 0) * CFrame.Angles(0, (i - 1) * 0.5 + (if i == 1 then math.pi else 0), rng:NextNumber(-0.05, 0.05))
		block(parent, "SignBoard", V(3.6, 1, 0.3), turn * CF(1.7, 0, 0), shade(WOOD, 0.15), M.WoodPlanks)
		ghost(block(parent, "SignTip", V(0.75, 0.75, 0.3), turn * CF(3.5, 0, 0) * CFrame.Angles(0, 0, math.rad(45)), shade(WOOD, 0.15), M.WoodPlanks))
	end
end

-- Mural de avisos com telhadinho e papéis
function Props.noticeBoard(parent: Instance, cf: CFrame, roof: Color3)
	local m = group(parent, "NoticeBoard")
	for sx = -1, 1, 2 do
		block(m, "BoardPost", V(0.6, 7.4, 0.6), cf * CF(sx * 3.6, 3.7, 0), DARK, M.Wood)
	end
	block(m, "Board", V(6.8, 4, 0.4), cf * CF(0, 4.4, 0), shade(WOOD, 0.1), M.WoodPlanks)
	for i = 0, 4 do
		ghost(block(m, "Paper", V(1, 1.4, 0.06), cf * CF(-2.5 + i * 1.25, 4.4 + (i % 2) * 0.8 - 0.4, -0.25) * CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12)), if i == 2 then rgb(240, 120, 100) else rgb(248, 240, 220), M.SmoothPlastic))
	end
	for side = 0, 1 do
		wedge(m, "BoardRoof", V(9, 1.2, 1.7), cf * CF(0, 7.9, 0) * CFrame.Angles(0, side * math.pi, 0) * CF(0, 0, -0.85), roof, M.ClayRoofTiles)
	end
end

-- Cordão de lanternas atravessando o caminho
function Props.lanternString(parent: Instance, a: Vector3, b: Vector3, height: number, colors: { Color3 })
	local m = group(parent, "LanternString")
	for _, p in ipairs({ a, b }) do
		limb(m, "StringPole", p, p + V(0, height, 0), 0.55, DARK, M.Wood)
		blob(m, "PoleCap", V(0.9, 0.9, 0.9), CF(p + V(0, height + 0.3, 0)), GOLD, M.Metal)
	end
	local last = a + V(0, height, 0)
	for i = 1, 8 do
		local t = i / 8
		local p = a:Lerp(b, t) + V(0, height - 2.2 * (1 - (t * 2 - 1) ^ 2), 0)
		ghost(limb(m, "StringRope", last, p, 0.12, DARK, M.Fabric))
		if i < 8 then
			blob(m, "PaperLantern", V(1.3, 1.6, 1.3), CF(p - V(0, 1.1, 0)), colors[i % #colors + 1], M.Neon)
			disc(m, "LanternCap", 0.18, 0.7, CF(p - V(0, 0.4, 0)), DARK, M.Wood)
		end
		last = p
	end
end

--------------------------------------------------------------------------------
-- VILA
--------------------------------------------------------------------------------
function Props.well(parent: Instance, cf: CFrame, roof: Color3)
	local m = group(parent, "Well")
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		for row = 0, 1 do
			block(m, "WellStone", V(1.3, 1.4, 2), cf * CFrame.Angles(0, -a - row * 0.3, 0) * CF(2.9, 0.7 + row * 1.3, 0), shade(STONE, rng:NextNumber(-0.15, 0.1)), M.Slate)
		end
	end
	disc(m, "WellWater", 1.6, 5, cf, rgb(18, 62, 118), M.SmoothPlastic)
	for sx = -1, 1, 2 do
		block(m, "WellPost", V(0.6, 8, 0.6), cf * CF(sx * 3.2, 4, 0), DARK, M.Wood)
	end
	limb(m, "WellAxle", (cf * CF(-3.2, 6.4, 0)).Position, (cf * CF(3.2, 6.4, 0)).Position, 0.6, WOOD, M.Wood)
	limb(m, "WellRope", (cf * CF(0, 6.4, 0)).Position, (cf * CF(0, 3.8, 0)).Position, 0.18, ROPE, M.Fabric)
	disc(m, "WellBucket", 1.2, 1.3, cf * CF(0, 2.7, 0), WOOD, M.WoodPlanks)
	for side = 0, 1 do
		wedge(m, "WellRoof", V(9, 2.4, 3.6), cf * CF(0, 9, 0) * CFrame.Angles(0, side * math.pi, 0) * CF(0, 0, -1.8), roof, M.ClayRoofTiles)
	end
	limb(m, "WellRidge", (cf * CF(-4.8, 10.3, 0)).Position, (cf * CF(4.8, 10.3, 0)).Position, 0.6, shade(roof, 0.5), M.SmoothPlastic)
end

function Props.clothesline(parent: Instance, a: Vector3, b: Vector3)
	local m = group(parent, "Clothesline")
	for _, p in ipairs({ a, b }) do
		limb(m, "LinePole", p, p + V(0, 7, 0), 0.4, WOOD, M.Wood)
	end
	ghost(limb(m, "LineRope", a + V(0, 6.6, 0), b + V(0, 6.6, 0), 0.12, ROPE, M.Fabric))
	local tones = { rgb(250, 245, 235), rgb(96, 130, 190), rgb(214, 90, 80), rgb(245, 214, 130) }
	for i = 1, 4 do
		local face = CFrame.lookAt(a:Lerp(b, i / 5) + V(0, 6.6, 0), b + V(0, 6.6, 0)) * CFrame.Angles(0, math.rad(90), 0)
		ghost(block(m, "Cloth", V(1.9, 2.4 + (i % 2), 0.1), face * CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, 0) * CF(0, -1.2 - (i % 2) / 2, 0), tones[i], M.Fabric))
	end
end

-- Horta cercada, com fileiras de verduras e um espantalho
function Props.garden(parent: Instance, cf: CFrame)
	local m = group(parent, "Garden")
	local function w(x: number, z: number): Vector3
		return cf:PointToWorldSpace(V(x, 0, z))
	end
	Props.fence(m, w(-8, -6), w(-8, 6))
	Props.fence(m, w(-8, 6), w(8, 6))
	Props.fence(m, w(8, 6), w(8, -6))
	for row = 0, 3 do
		block(m, "Soil", V(13, 0.5, 1.7), cf * CF(0, 0.2, -4 + row * 2.6), rgb(104, 74, 52), M.Ground)
		for i = 0, 5 do
			local spot = cf * CF(-5.4 + i * 2.15, 0.6, -4 + row * 2.6)
			if row % 2 == 0 then
				blob(m, "Cabbage", V(1.3, 1, 1.3), spot, rgb(132, 200, 96))
				blob(m, "Cabbage", V(0.8, 0.9, 0.8), spot * CF(0, 0.2, 0), rgb(180, 226, 130))
			else
				blob(m, "Pumpkin", V(1.2, 0.95, 1.2), spot, rgb(240, 140, 50), M.SmoothPlastic)
			end
		end
	end
	limb(m, "ScarecrowPole", w(0, 2.5), w(0, 2.5) + V(0, 6, 0), 0.4, DARK, M.Wood)
	limb(m, "ScarecrowArms", (cf * CF(-2.6, 4.4, 2.5)).Position, (cf * CF(2.6, 4.4, 2.5)).Position, 0.4, DARK, M.Wood)
	ghost(block(m, "ScarecrowCoat", V(2.6, 2.6, 0.9), cf * CF(0, 3.6, 2.5), rgb(80, 104, 160), M.Fabric))
	blob(m, "ScarecrowHead", V(1.5, 1.6, 1.5), cf * CF(0, 5.8, 2.5), STRAW, M.Fabric)
	Kit.pyramid(m, "ScarecrowHat", cf * CF(0, 6.3, 2.5), 1.6, 1.1, shade(STRAW, -0.15), M.Fabric)
end

function Props.cart(parent: Instance, cf: CFrame)
	local m = group(parent, "Cart")
	block(m, "CartBed", V(5, 0.4, 7), cf * CF(0, 2.2, 0), WOOD, M.WoodPlanks)
	for sx = -1, 1, 2 do
		block(m, "CartSide", V(0.3, 1.4, 7), cf * CF(sx * 2.4, 3, 0), DARK, M.WoodPlanks)
		local hub = cf * CF(sx * 2.9, 1.9, 0.6)
		local wheel = block(m, "CartWheel", V(0.4, 3.8, 3.8), hub, DARK, M.Wood)
		wheel.Shape = Enum.PartType.Cylinder
		local inner = block(m, "CartWheel", V(0.5, 2.9, 2.9), hub, shade(WOOD, 0.2), M.WoodPlanks)
		inner.Shape = Enum.PartType.Cylinder
		limb(m, "CartHandle", (cf * CF(sx * 1.9, 2.2, -3.4)).Position, (cf * CF(sx * 1.9, 0.6, -7.4)).Position, 0.35, WOOD, M.Wood)
	end
	for i = 0, 3 do
		blob(m, "Hay", V(2.8, 2, 2.6), cf * CF((i % 2) * 1.6 - 0.8, 3.3 + (i // 2) * 0.5, i * 1.3 - 2), shade(STRAW, i * 0.05), M.Fabric)
	end
end

-- Mastro de carpas de pano (koinobori)
function Props.carpFlags(parent: Instance, cf: CFrame)
	local m = group(parent, "CarpFlags")
	limb(m, "CarpPole", cf.Position, (cf * CF(0, 25, 0)).Position, 0.6, WOOD, M.Wood)
	blob(m, "CarpBall", V(1.5, 1.5, 1.5), cf * CF(0, 25.4, 0), GOLD, M.Metal)
	for i, c in ipairs({ rgb(48, 54, 84), rgb(216, 66, 58), rgb(74, 140, 214) }) do
		local len = 9.5 - i * 1.3
		local body = cf * CF(0, 26 - i * 4.2, 0) * CFrame.Angles(0, 0, -0.12 - i * 0.03) * CF(len / 2 + 0.4, 0, 0)
		blob(m, "Carp", V(len, 2.3, 1.6), body, c, M.Fabric)
		blob(m, "CarpBelly", V(len * 0.8, 1.5, 1.66), body * CF(0.1, -0.45, 0), rgb(250, 246, 236), M.Fabric)
		blob(m, "CarpEye", V(0.7, 0.7, 1.75), body * CF(-len * 0.34, 0.25, 0), rgb(255, 255, 255), M.SmoothPlastic)
		blob(m, "CarpPupil", V(0.35, 0.35, 1.85), body * CF(-len * 0.35, 0.25, 0), rgb(20, 20, 24), M.SmoothPlastic)
		for s = -1, 1, 2 do
			ghost(block(m, "CarpTail", V(2, 0.9, 0.2), body * CF(len * 0.5 + 0.4, s * 0.55, 0) * CFrame.Angles(0, 0, s * 0.45), c, M.Fabric))
		end
	end
end

-- Roda d'água ao lado do córrego (eixo da roda = X)
function Props.waterWheel(parent: Instance, cf: CFrame)
	local m = group(parent, "WaterWheel")
	local hub = cf * CF(0, 3.6, 0)
	for sx = -1, 1, 2 do
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			block(m, "WheelRim", V(0.4, 0.6, 2.7), hub * CFrame.Angles(a, 0, 0) * CF(sx * 1.3, 4.8, 0), DARK, M.Wood)
			if i % 2 == 0 then
				block(m, "WheelSpoke", V(0.3, 4.8, 0.4), hub * CFrame.Angles(a, 0, 0) * CF(sx * 1.3, 2.4, 0), WOOD, M.Wood)
			end
		end
		limb(m, "WheelStand", (cf * CF(sx * 2.4, 0, -2.4)).Position, (hub * CF(sx * 2.4, 0.3, 0)).Position, 0.7, WOOD, M.Wood)
		limb(m, "WheelStand", (cf * CF(sx * 2.4, 0, 2.4)).Position, (hub * CF(sx * 2.4, 0.3, 0)).Position, 0.7, WOOD, M.Wood)
	end
	for i = 0, 11 do
		block(m, "WheelPaddle", V(2.6, 1.5, 0.25), hub * CFrame.Angles((i + 0.5) / 12 * math.pi * 2, 0, 0) * CF(0, 4.5, 0), shade(WOOD, 0.1), M.WoodPlanks)
	end
	limb(m, "WheelAxle", (hub * CF(-3, 0, 0)).Position, (hub * CF(3, 0, 0)).Position, 0.9, DARK, M.Wood)
end

function Props.crane(parent: Instance, cf: CFrame)
	local m = group(parent, "Crane")
	local white, black = rgb(250, 250, 248), rgb(36, 36, 44)
	for sx = -1, 1, 2 do
		ghost(limb(m, "CraneLeg", (cf * CF(sx * 0.25, 0, 0)).Position, (cf * CF(sx * 0.2, 2.2, 0)).Position, 0.12, black, M.SmoothPlastic))
	end
	blob(m, "CraneBody", V(1.1, 1.2, 2.3), cf * CF(0, 2.7, 0.1) * CFrame.Angles(0.25, 0, 0), white, M.SmoothPlastic)
	blob(m, "CraneTail", V(0.9, 0.7, 1.4), cf * CF(0, 2.5, 1.2), black, M.SmoothPlastic)
	ghost(limb(m, "CraneNeck", (cf * CF(0, 3, -0.8)).Position, (cf * CF(0, 4.6, -1.1)).Position, 0.3, black, M.SmoothPlastic))
	blob(m, "CraneHead", V(0.55, 0.5, 0.8), cf * CF(0, 4.75, -1.25), white, M.SmoothPlastic)
	blob(m, "CraneCrown", V(0.35, 0.25, 0.45), cf * CF(0, 5, -1.2), rgb(220, 50, 50), M.SmoothPlastic)
	ghost(limb(m, "CraneBeak", (cf * CF(0, 4.7, -1.5)).Position, (cf * CF(0, 4.6, -2.3)).Position, 0.12, rgb(200, 170, 90), M.SmoothPlastic))
end

-- Barco a vela no mar (cf na linha d'água)
function Props.boat(parent: Instance, cf: CFrame, sail: Color3)
	local m = group(parent, "Boat")
	Kit.frustum(m, "Hull", cf * CF(0, 2.2, 0) * CFrame.Angles(math.pi, 0, 0), 4, 11, 4, 2.4, WOOD, M.WoodPlanks)
	block(m, "BoatRim", V(8.4, 0.5, 22.4), cf * CF(0, 2.3, 0), DARK, M.Wood)
	block(m, "BoatDeck", V(7.2, 0.3, 21), cf * CF(0, 2.6, 0), shade(WOOD, 0.2), M.WoodPlanks)
	limb(m, "Mast", (cf * CF(0, 2, -1)).Position, (cf * CF(0, 22, -1)).Position, 0.7, DARK, M.Wood)
	for i = 0, 4 do
		block(m, "Sail", V(11 - i * 0.8, 2.9, 0.2), cf * CF(0, 7 + i * 2.9, -1.6 - math.sin(i * 0.8) * 0.5), if i % 2 == 0 then sail else rgb(248, 242, 228), M.Fabric)
		block(m, "SailRib", V(11.4 - i * 0.8, 0.25, 0.35), cf * CF(0, 5.5 + i * 2.9, -1.6), DARK, M.Wood)
	end
	block(m, "Cabin", V(5, 3.4, 5), cf * CF(0, 4.3, 6), rgb(238, 226, 200), M.Plaster)
	Kit.pyramid(m, "CabinRoof", cf * CF(0, 6, 6), 3.6, 2.2, sail, M.ClayRoofTiles)
end

-- Pavilhão do sino (vila e templo)
function Props.bellTower(parent: Instance, cf: CFrame, roof: Color3, frame: Color3)
	local m = group(parent, "BellTower")
	Kit.frustum(m, "BellBase", cf, 8, 8, 2.4, 1, STONE, M.Cobblestone)
	for i = 0, 2 do
		block(m, "BellStep", V(5, 0.8, 1.3), cf * CF(0, 0.4 + i * 0.7, -9.4 + i * 1.1), shade(STONE, 0.1), M.Slate)
	end
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			limb(m, "BellPost", (cf * CF(sx * 5.6, 2.2, sz * 5.6)).Position, (cf * CF(sx * 4.8, 12.4, sz * 4.8)).Position, 1, frame, M.Wood)
		end
		block(m, "BellBeam", V(0.7, 0.8, 11), cf * CF(sx * 4.9, 11, 0), frame, M.Wood)
		block(m, "BellBeam", V(11, 0.8, 0.7), cf * CF(0, 11.4, sx * 4.9), frame, M.Wood)
	end
	Kit.roofTop(m, cf * CF(0, 12.6, 0), 8, 7.4, 6.4, roof, rgb(232, 224, 206), rgb(240, 232, 214))
	local bronze = rgb(118, 146, 112)
	limb(m, "BellChain", (cf * CF(0, 12.6, 0)).Position, (cf * CF(0, 10.4, 0)).Position, 0.4, IRON, M.Metal)
	disc(m, "Bell", 4.6, 3.8, cf * CF(0, 5.4, 0), bronze, M.Metal)
	blob(m, "BellTop", V(3.8, 2.2, 3.8), cf * CF(0, 10, 0), bronze, M.Metal)
	for _, y in ipairs({ 5.3, 7.2, 9 }) do
		disc(m, "BellBand", 0.35, 4.05, cf * CF(0, y, 0), shade(bronze, -0.25), M.Metal)
	end
	limb(m, "BellHammer", (cf * CF(-7.4, 6.6, 0)).Position, (cf * CF(-2.6, 6.6, 0)).Position, 0.8, WOOD, M.Wood)
	for _, x in ipairs({ -6.4, -3.8 }) do
		ghost(limb(m, "HammerRope", (cf * CF(x, 6.8, 0)).Position, (cf * CF(x, 12, 0)).Position, 0.14, ROPE, M.Fabric))
	end
end

--------------------------------------------------------------------------------
-- FLORESTA
--------------------------------------------------------------------------------
-- Acampamento: fogueira com caldeirão, troncos de sentar e barracas
function Props.camp(parent: Instance, cf: CFrame, cloth: Color3)
	local m = group(parent, "Camp")
	for i = 0, 8 do
		local a = i / 9 * math.pi * 2
		block(m, "FireStone", V(1.2, 0.9, 1), cf * CFrame.Angles(0, a, 0) * CF(2.3, 0.35, 0), shade(STONE, rng:NextNumber(-0.25, 0)), M.Slate)
	end
	for i = 0, 2 do
		local a = i * 2.09
		limb(m, "FireLog", (cf * CF(math.cos(a) * 1.5, 0.2, math.sin(a) * 1.5)).Position, (cf * CF(math.cos(a + 3) * 0.4, 1.4, math.sin(a + 3) * 0.4)).Position, 0.55, DARK, M.Wood)
		limb(m, "PotTripod", (cf * CF(math.cos(a + 1) * 2.8, 0, math.sin(a + 1) * 2.8)).Position, (cf * CF(0, 6.4, 0)).Position, 0.25, IRON, M.Metal)
	end
	local ember = disc(m, "Embers", 0.4, 2.6, cf, rgb(255, 120, 40), M.Neon)
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 8
	fire.Color = rgb(255, 130, 40)
	fire.SecondaryColor = rgb(255, 220, 90)
	fire.Parent = ember
	Kit.pointLight(ember, rgb(255, 160, 80), 22, 2)
	blob(m, "Cauldron", V(2, 1.5, 2), cf * CF(0, 3.6, 0), rgb(48, 48, 56), M.Metal)
	for i = 0, 2 do
		local seat = cf * CFrame.Angles(0, i * 1.1 - 1.1, 0) * CF(0, 0.8, -5.6)
		limb(m, "SeatLog", (seat * CF(-2.4, 0, 0)).Position, (seat * CF(2.4, 0, 0)).Position, 1.5, WOOD, M.Wood)
	end
	for i = 0, 1 do
		local tent = cf * CFrame.Angles(0, 2.4 + i * 1.3, 0) * CF(0, 0, -11)
		for side = 0, 1 do
			wedge(m, "Tent", V(7.5, 5.4, 3.6), tent * CFrame.Angles(0, math.rad(90) + side * math.pi, 0) * CF(0, 2.7, -1.8), if i == 0 then cloth else shade(cloth, 0.2), M.Fabric)
		end
		ghost(block(m, "TentDoor", V(1.6, 3.4, 0.2), tent * CF(0, 1.7, 3.8), rgb(36, 32, 46), M.Fabric))
		ghost(block(m, "TentDoor", V(1.6, 3.4, 0.2), tent * CF(0, 1.7, -3.8), rgb(36, 32, 46), M.Fabric))
	end
end

-- Alvo de palha com kunais cravadas
function Props.target(parent: Instance, cf: CFrame)
	for sx = -1, 1, 2 do
		limb(parent, "TargetLeg", (cf * CF(sx * 1.6, 0, 1.2)).Position, (cf * CF(sx * 0.6, 5.8, 0.3)).Position, 0.4, DARK, M.Wood)
	end
	for i, c in ipairs({ STRAW, rgb(214, 70, 60), rgb(250, 244, 230), rgb(214, 70, 60) }) do
		local p = block(parent, "TargetRing", V(0.5 + i * 0.08, 5.4 - i * 1.1, 5.4 - i * 1.1), cf * CF(0, 3.8, 0) * CFrame.Angles(0, math.rad(90), 0), c, M.Fabric)
		p.Shape = Enum.PartType.Cylinder
	end
	for _ = 1, 3 do
		local hit = cf * CF(rng:NextNumber(-1.2, 1.2), 3.8 + rng:NextNumber(-1.2, 1.2), -0.3) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(-0.25, 0.25), 0)
		ghost(block(parent, "Kunai", V(0.3, 0.12, 1.1), hit * CF(0, 0, -0.5), IRON, M.Metal))
		ghost(block(parent, "KunaiGrip", V(0.18, 0.18, 0.8), hit * CF(0, 0, -1.4), rgb(170, 50, 50), M.Fabric))
	end
end

-- Casa na árvore com escada e ponte de corda curta
function Props.treehouse(parent: Instance, cf: CFrame, leaf: Color3, roof: Color3)
	local m = group(parent, "Treehouse")
	local bark = rgb(96, 70, 52)
	local function w(x: number, y: number, z: number): Vector3
		return cf:PointToWorldSpace(V(x, y, z))
	end
	limb(m, "HouseTrunk", w(0, -1, 3), w(0.6, 24, 2.4), 5.4, bark, M.Wood)
	for i = 0, 5 do
		local a = i * 1.05
		limb(m, "Root", w(math.cos(a) * 1.6, 3, 3 + math.sin(a) * 1.6), w(math.cos(a) * 6, -0.6, 3 + math.sin(a) * 6), 1.7, bark, M.Wood)
		limb(m, "DeckBrace", w(math.cos(a) * 2, 7, 3 + math.sin(a) * 2), w(math.cos(a) * 6, 11.4, 1 + math.sin(a) * 6), 0.6, DARK, M.Wood)
	end
	block(m, "Deck", V(16, 0.7, 16), cf * CF(0, 11.8, 0), WOOD, M.WoodPlanks)
	for side = 0, 3 do
		local face = cf * CF(0, 12.1, 0) * CFrame.Angles(0, side * math.pi / 2, 0)
		block(m, "DeckRail", V(if side == 0 then 6 else 16, 0.35, 0.35), face * CF(if side == 0 then 5 else 0, 2.7, -7.8), DARK, M.Wood)
		for i = -1, 1 do
			block(m, "DeckPost", V(0.45, 3, 0.45), face * CF(i * 7.8, 1.5, -7.8), DARK, M.Wood)
		end
	end
	Kit.storey(m, cf * CF(0, 12.1, 1.5), 4.6, 4.2, 6.4, rgb(206, 186, 150), DARK, rgb(255, 206, 130), true)
	block(m, "Door", V(2.6, 5, 0.4), cf * CF(0, 14.7, -2.8), shade(WOOD, -0.2), M.WoodPlanks)
	Kit.roofTop(m, cf * CF(0, 18.5, 1.5), 7, 6.4, 6, roof, rgb(214, 206, 180), rgb(206, 186, 150))
	for i = 0, 3 do
		local a = i * 1.57 + 0.6
		blob(m, "Leaves", V(11, 7, 11), CF(w(math.cos(a) * 6, 27 + (i % 2) * 2, 3 + math.sin(a) * 6)), shade(leaf, -0.15 + i * 0.06))
	end
	blob(m, "Leaves", V(12, 7.5, 12), CF(w(0, 31, 3)), shade(leaf, 0.15))
	for i = 0, 10 do
		block(m, "LadderRung", V(2.4, 0.25, 0.3), cf * CF(-3.6, 1 + i, -10.2 + i * 0.2), DARK, M.Wood)
	end
	for sx = -1, 1, 2 do
		limb(m, "LadderSide", w(-3.6 + sx * 1.2, 0, -10.4), w(-3.6 + sx * 1.2, 13, -7.9), 0.35, WOOD, M.Wood)
	end
	Kit.paperLantern(m, w(5.6, 16.4, -6), rgb(255, 170, 90), 1.5)
end

-- Estatuazinha de pedra com babador vermelho (jizo)
function Props.jizo(parent: Instance, cf: CFrame, s: number)
	block(parent, "JizoBase", V(2.4, 0.8, 2.2) * s, cf * CF(0, 0.4 * s, 0), shade(STONE, -0.15), M.Slate)
	blob(parent, "JizoBody", V(1.7, 2.8, 1.5) * s, cf * CF(0, 1.9 * s, 0), STONE, M.Slate)
	blob(parent, "JizoHead", V(1.35, 1.4, 1.3) * s, cf * CF(0, 3.6 * s, 0), shade(STONE, 0.1), M.Slate)
	blob(parent, "JizoBib", V(1.6, 1.1, 1.3) * s, cf * CF(0, 2.65 * s, -0.22 * s), rgb(206, 50, 46), M.Fabric)
	for sx = -1, 1, 2 do -- olhos fechados, sorrindo
		ghost(block(parent, "JizoEye", V(0.32, 0.07, 0.1) * s, cf * CF(sx * 0.28 * s, 3.65 * s, -0.63 * s), rgb(70, 66, 64), M.SmoothPlastic))
	end
	blob(parent, "Moss", V(1.1, 0.4, 1) * s, cf * CF(0.1 * s, 4.25 * s, 0.1 * s), rgb(100, 160, 80))
end

-- Oratório pequeno de madeira
function Props.miniShrine(parent: Instance, cf: CFrame, roof: Color3)
	local m = group(parent, "MiniShrine")
	Kit.frustum(m, "ShrineBase", cf, 3.6, 3.2, 1.8, 0.5, STONE, M.Slate)
	block(m, "ShrineBody", V(4, 3.6, 3.2), cf * CF(0, 3.6, 0.2), rgb(176, 58, 48), M.WoodPlanks)
	block(m, "ShrineInside", V(2.4, 2.6, 0.2), cf * CF(0, 3.5, -1.42), rgb(255, 206, 120), M.Neon)
	for x = -1, 1 do
		block(m, "ShrineBar", V(0.2, 2.8, 0.3), cf * CF(x * 0.8, 3.5, -1.5), DARK, M.Wood)
	end
	Kit.roofTop(m, cf * CF(0, 5.4, 0), 3.4, 3.2, 3, roof, GOLD, rgb(238, 228, 206))
	block(m, "OfferingBox", V(2.4, 1.1, 1.2), cf * CF(0, 0.55, -4.6), WOOD, M.WoodPlanks)
end

--------------------------------------------------------------------------------
-- TEMPLO
--------------------------------------------------------------------------------
-- Jardim zen: areia penteada em volta de pedras
function Props.zenGarden(parent: Instance, cf: CFrame, moss: Color3)
	local m = group(parent, "ZenGarden")
	local sand = rgb(238, 230, 210)
	block(m, "ZenSand", V(26, 0.3, 18), cf * CF(0, 0.15, 0), sand, M.Sand)
	for i = 0, 10 do
		ghost(block(m, "SandLine", V(25, 0.08, 0.35), cf * CF(0, 0.32, -8 + i * 1.6), shade(sand, -0.14), M.Sand))
	end
	for side = 0, 3 do
		local len, out = if side % 2 == 0 then 27.4 else 19.4, if side % 2 == 0 then 9.2 else 13.2
		block(m, "ZenBorder", V(len, 0.9, 1), cf * CFrame.Angles(0, side * math.pi / 2, 0) * CF(0, 0.4, -out), rgb(120, 116, 124), M.Slate)
	end
	for i, spot in ipairs({ { -6, 1.5, 1.1 }, { 5, -3, 0.8 }, { 7.5, 4, 0.55 } }) do
		local p = cf:PointToWorldSpace(V(spot[1], 0.2, spot[2]))
		for k = 1, 3 do -- ondas em volta da pedra
			ghost(disc(m, "SandRing", 0.2 - k * 0.012, (3.4 + k * 1.6) * spot[3] * 1.5, CF(p), if k % 2 == 0 then sand else shade(sand, -0.14), M.Sand))
		end
		Kit.boulder(m, p, spot[3] * 0.8, rgb(112, 116, 128), if i == 1 then moss else nil)
	end
end

-- Queimador de incenso com fumaça
function Props.incense(parent: Instance, cf: CFrame)
	local m = group(parent, "Incense")
	for i = 0, 2 do
		local a = i * 2.09
		limb(m, "IncenseLeg", (cf * CF(math.cos(a) * 1.7, 0, math.sin(a) * 1.7)).Position, (cf * CF(math.cos(a) * 1.2, 2, math.sin(a) * 1.2)).Position, 0.6, IRON, M.Metal)
	end
	disc(m, "IncenseBowl", 1.8, 4.4, cf * CF(0, 1.6, 0), rgb(96, 92, 88), M.Metal)
	disc(m, "IncenseRim", 0.4, 4.9, cf * CF(0, 3.2, 0), GOLD, M.Metal)
	local ash = disc(m, "IncenseAsh", 0.2, 4, cf * CF(0, 3.45, 0), rgb(206, 200, 192), M.Sand)
	for i = 0, 4 do
		ghost(block(m, "IncenseStick", V(0.12, 1.8, 0.12), cf * CF(math.cos(i * 1.25) * 1, 4.3, math.sin(i * 1.25) * 1), rgb(176, 60, 50), M.SmoothPlastic))
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = "Incense"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(rgb(235, 238, 250))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 3) })
	e.Lifetime = NumberRange.new(3, 4)
	e.Rate = 4
	e.Speed = NumberRange.new(1.5, 2.5)
	e.Parent = ash
end

-- Painel de plaquinhas de desejos (ema)
function Props.wishRack(parent: Instance, cf: CFrame, roof: Color3)
	local m = group(parent, "WishRack")
	for sx = -1, 1, 2 do
		block(m, "RackPost", V(0.6, 7, 0.6), cf * CF(sx * 4.4, 3.5, 0), rgb(170, 56, 48), M.Wood)
	end
	for row = 0, 2 do
		block(m, "RackBar", V(8.6, 0.25, 0.25), cf * CF(0, 6 - row * 1.8, 0), DARK, M.Wood)
		for i = 0, 5 do
			local tag = cf * CF(-3.5 + i * 1.4, 5.2 - row * 1.8, -0.2) * CFrame.Angles(0, 0, rng:NextNumber(-0.08, 0.08))
			ghost(block(m, "WishPlate", V(1.1, 0.9, 0.12), tag, shade(WOOD, rng:NextNumber(0.2, 0.45)), M.Wood))
		end
	end
	for side = 0, 1 do
		wedge(m, "RackRoof", V(11, 1.4, 1.9), cf * CF(0, 7.6, 0) * CFrame.Angles(0, side * math.pi, 0) * CF(0, 0, -0.95), roof, M.ClayRoofTiles)
	end
end

-- Cordão de bandeirinhas coloridas entre dois pontos altos
function Props.prayerFlags(parent: Instance, a: Vector3, b: Vector3, sag: number)
	local colors = { rgb(90, 150, 235), rgb(250, 250, 250), rgb(226, 80, 76), rgb(110, 200, 130), rgb(250, 210, 90) }
	local n = math.floor((b - a).Magnitude / 2.4)
	local last = a
	for i = 1, n do
		local t = i / n
		local p = a:Lerp(b, t) - V(0, sag * (1 - (t * 2 - 1) ^ 2), 0)
		ghost(limb(parent, "FlagRope", last, p, 0.1, ROPE, M.Fabric))
		if i < n then
			local flat = V(b.X - a.X, 0, b.Z - a.Z).Unit
			ghost(block(parent, "PrayerFlag", V(1.5, 1.7, 0.08), CFrame.lookAt(p - V(0, 0.9, 0), p - V(0, 0.9, 0) + flat) * CFrame.Angles(0, math.rad(90), 0), colors[i % 5 + 1], M.Fabric))
		end
		last = p
	end
end

-- Lanterna de papel boiando na água
function Props.floatingLantern(parent: Instance, pos: Vector3)
	block(parent, "FloatBase", V(1.8, 0.2, 1.8), CF(pos + V(0, 0.1, 0)) * CFrame.Angles(0, pos.X, 0), DARK, M.Wood)
	ghost(block(parent, "FloatLamp", V(1.2, 1.4, 1.2), CF(pos + V(0, 0.9, 0)) * CFrame.Angles(0, pos.X, 0), rgb(255, 206, 130), M.Neon)).Transparency = 0.1
end

--------------------------------------------------------------------------------
-- PALÁCIO
--------------------------------------------------------------------------------
-- Tambor taiko no cavalete
function Props.taiko(parent: Instance, cf: CFrame)
	local m = group(parent, "Taiko")
	local red = rgb(156, 36, 40)
	local c = cf * CF(0, 5.4, 0)
	limb(m, "DrumBody", (c * CF(0, 0, -2.4)).Position, (c * CF(0, 0, 2.4)).Position, 6.4, red, M.Wood)
	for sz = -1, 1, 2 do
		limb(m, "DrumRim", (c * CF(0, 0, sz * 2.2)).Position, (c * CF(0, 0, sz * 2.7)).Position, 6.7, GOLD, M.Metal)
		limb(m, "DrumSkin", (c * CF(0, 0, sz * 2.6)).Position, (c * CF(0, 0, sz * 2.8)).Position, 6, rgb(246, 234, 208), M.Fabric)
		for k = 0, 2 do
			ghost(blob(m, "DrumCrest", V(1.5, 1.5, 0.2), c * CFrame.Angles(0, 0, k * 2.09) * CF(0, 1, sz * 2.82), rgb(40, 32, 44), M.SmoothPlastic))
		end
	end
	for sx = -1, 1, 2 do
		block(m, "DrumStand", V(0.8, 6, 6), cf * CF(sx * 3.4, 2.6, 0), DARK, M.Wood)
		block(m, "DrumFoot", V(1.4, 0.7, 7.4), cf * CF(sx * 3.4, 0.35, 0), DARK, M.Wood)
	end
end

-- Suporte com lanças, espadas e escudos
function Props.weaponRack(parent: Instance, cf: CFrame)
	local m = group(parent, "WeaponRack")
	for sx = -1, 1, 2 do
		block(m, "RackPost", V(0.6, 5, 0.6), cf * CF(sx * 4.2, 2.5, 0), DARK, M.Wood)
	end
	for _, y in ipairs({ 1.4, 4.2 }) do
		block(m, "RackBar", V(9, 0.4, 0.5), cf * CF(0, y, 0), WOOD, M.Wood)
	end
	for i = 0, 3 do -- lanças
		local p = cf * CF(-3.3 + i * 1.5, 0, -0.5) * CFrame.Angles(0.07, 0, 0)
		limb(m, "Spear", (p * CF(0, 0.2, 0)).Position, (p * CF(0, 8, 0)).Position, 0.25, WOOD, M.Wood)
		Kit.pyramid(m, "SpearTip", p * CF(0, 8, 0), 0.35, 1.6, rgb(210, 216, 228), M.Metal)
		ghost(block(m, "SpearTassel", V(0.5, 0.7, 0.5), p * CF(0, 7.6, 0), rgb(196, 40, 44), M.Fabric))
	end
	local shield = block(m, "Shield", V(0.4, 3.4, 3.4), cf * CF(3, 2.4, -0.7) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, 0.15), rgb(150, 34, 44), M.Metal)
	shield.Shape = Enum.PartType.Cylinder
	blob(m, "ShieldBoss", V(1.3, 1.3, 0.7), cf * CF(3, 2.4, -0.95), GOLD, M.Metal)
end

-- Monumento: espada gigante cravada na pedra
function Props.swordMonument(parent: Instance, cf: CFrame, rune: Color3)
	local m = group(parent, "SwordMonument")
	local steel = rgb(176, 180, 200)
	Kit.frustum(m, "MonumentBase", cf, 5.4, 5.4, 2, 1.4, rgb(74, 62, 88), M.Basalt)
	Kit.boulder(m, (cf * CF(0, 2, 0)).Position, 0.9, rgb(92, 80, 106))
	local s = cf * CF(0, 4, 0) * CFrame.Angles(0.06, 0, 0.1)
	block(m, "SwordBlade", V(2.6, 14, 0.5), s * CF(0, 6.4, 0), steel, M.Metal)
	for sx = -1, 1, 2 do
		wedge(m, "SwordEdge", V(14, 0.7, 0.25), s * CF(sx * 1.6, 6.4, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(if sx > 0 then math.pi else 0, 0, 0), shade(steel, 0.3), M.Metal)
	end
	block(m, "SwordRune", V(0.5, 11, 0.62), s * CF(0, 6.4, 0), rune, M.Neon)
	block(m, "SwordGuard", V(7, 1, 1.4), s * CF(0, 13.8, 0), GOLD, M.Metal)
	for sx = -1, 1, 2 do
		blob(m, "GuardGem", V(1.4, 1.4, 1.4), s * CF(sx * 3.6, 13.8, 0), rune, M.Neon)
	end
	limb(m, "SwordGrip", (s * CF(0, 14.2, 0)).Position, (s * CF(0, 18.4, 0)).Position, 0.9, rgb(120, 30, 40), M.Fabric)
	blob(m, "SwordPommel", V(1.7, 1.7, 1.7), s * CF(0, 18.9, 0), GOLD, M.Metal)
	Kit.pointLight(m:FindFirstChild("SwordRune") :: Instance, rune, 18, 1.6)
end

-- Poça de lava com borda de pedra
function Props.lavaPool(parent: Instance, pos: Vector3, radius: number)
	local m = group(parent, "LavaPool")
	disc(m, "LavaRim", 0.5, radius * 2 + 3, CF(pos), rgb(58, 44, 60), M.Basalt)
	local lava = disc(m, "Lava", 0.6, radius * 2, CF(pos), rgb(255, 96, 30), M.Neon)
	disc(m, "LavaHot", 0.63, radius * 1.2, CF(pos + V(radius * 0.15, 0, 0)), rgb(255, 160, 50), M.Neon)
	for i = 0, 4 do -- crosta boiando
		local a = i * 1.3
		disc(m, "LavaCrust", 0.72 + i * 0.01, rng:NextNumber(1.6, 3.2), CF(pos + V(math.cos(a) * radius * 0.6, 0, math.sin(a) * radius * 0.6)), rgb(70, 40, 44), M.Basalt)
	end
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		block(m, "LavaStone", V(2.8, rng:NextNumber(1.2, 2.6), 2.2), CF(pos + V(math.cos(a), 0, math.sin(a)) * (radius + 0.9) + V(0, 0.5, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), -a, rng:NextNumber(-0.3, 0.3)), shade(rgb(78, 62, 84), rng:NextNumber(-0.2, 0.1)), M.Basalt)
	end
	Kit.pointLight(lava, rgb(255, 120, 50), 26, 2.2)
end

function Props.treasure(parent: Instance, cf: CFrame)
	local m = group(parent, "Treasure")
	for i = 0, 5 do
		blob(m, "GoldPile", V(3.6, 1.8, 3.2), cf * CF(math.cos(i) * 2.2, 0.3, math.sin(i) * 2), shade(GOLD, (i % 3) * 0.1), M.Metal)
	end
	block(m, "Chest", V(4, 2, 2.6), cf * CF(0, 1.8, 0.6), rgb(120, 40, 44), M.WoodPlanks)
	limb(m, "ChestLid", (cf * CF(-2, 3.5, 1.6)).Position, (cf * CF(2, 3.5, 1.6)).Position, 2.4, rgb(120, 40, 44), M.WoodPlanks)
	block(m, "ChestGold", V(3.6, 0.5, 2.2), cf * CF(0, 2.8, 0.6), GOLD, M.Neon)
	for sx = -1, 1, 2 do
		block(m, "ChestBand", V(0.4, 2.2, 2.8), cf * CF(sx * 1.3, 1.8, 0.6), GOLD, M.Metal)
	end
	for i, c in ipairs({ rgb(255, 80, 90), rgb(90, 200, 255), rgb(140, 255, 150) }) do
		ghost(block(m, "Gem", V(0.8, 0.8, 0.8), cf * CF(-2 + i * 1.1, 1.6, -1.6) * CFrame.Angles(0.7, i, 0.7), c, M.Neon))
	end
end

-- Torre de guarda de pedra e madeira
function Props.guardTower(parent: Instance, cf: CFrame, wall: Color3, roof: Color3, glow: Color3)
	local m = group(parent, "GuardTower")
	Kit.frustum(m, "TowerBase", cf, 9, 9, 12, 2.4, rgb(92, 82, 102), M.Cobblestone)
	Kit.storey(m, cf * CF(0, 12, 0), 6, 6, 8, wall, rgb(38, 24, 44), glow, false)
	Kit.roofTop(m, cf * CF(0, 20, 0), 9, 8.6, 7.4, roof, GOLD, wall)
end

return Props
