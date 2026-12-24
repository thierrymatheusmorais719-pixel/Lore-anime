--!strict
-- MapVillage (ModuleScript) — ServerScriptService > World > MapVillage
-- Construções de vila: portão monumental, caminho de pedras com musgo, barraca de lámen, fonte, torre do conselho, cachoeira no
-- paredão, mirante, árvore gigante com raízes e cipós. Usado na Aldeia das Mil Folhas e na Vila Inicial.
-- Nomes que os scripts do cliente reconhecem: PaperLantern/Lamp/WindowPaper (acendem à noite), Banner e Vine (balançam no vento),
-- Leaves (ganham folhas de verdade no FoliageClient).

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local World = ServerScriptService:WaitForChild("World")
local Kit = require(World:WaitForChild("MapKit"))
local Props = require(World:WaitForChild("MapProps"))
local SeaConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SeaConfig"))

local Village = {}
local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local rng = Kit.rng
local block, disc, limb, blob, wedge, ghost, shade = Kit.block, Kit.disc, Kit.limb, Kit.blob, Kit.wedge, Kit.ghost, Kit.shade
local WOOD, DARK, STONE, MOSS, GOLD, CREAM = rgb(142, 98, 62), rgb(74, 50, 38), rgb(150, 144, 134), rgb(104, 136, 74), rgb(214, 170, 78), rgb(240, 228, 202)
local LAMP = rgb(255, 176, 96) -- luz quente das lanternas

local function group(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function lantern(parent: Instance, pos: Vector3, size: number)
	local p = blob(parent, "PaperLantern", V(size, size * 1.25, size), CF(pos), LAMP, M.Neon)
	disc(parent, "LanternCap", 0.18 * size, 0.6 * size, CF(pos + V(0, size * 0.56, 0)), DARK, M.Wood)
	disc(parent, "LanternCap", 0.18 * size, 0.6 * size, CF(pos - V(0, size * 0.74, 0)), DARK, M.Wood)
	Kit.pointLight(p, LAMP, 14 + size * 3, 1)
end

-- partículas suaves: gotas, névoa ou folhas
local function emitter(host: Instance, name: string, props: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	for key, value in pairs(props) do
		(e :: any)[key] = value
	end
	e.Parent = host
end

--------------------------------------------------------------------------------
-- CAMINHO: pedras irregulares de rio, com musgo nas beiradas
--------------------------------------------------------------------------------
-- `ground` devolve o ponto no chão; assim o caminho sobe e desce junto com o relevo
function Village.path(parent: Instance, points: { Vector2 }, width: number, color: Color3, ground: (number, number) -> Vector3)
	local lanes = math.max(1, math.floor(width / 5 + 0.5))
	for k = 1, #points - 1 do
		local a, b = points[k], points[k + 1]
		local along = (b - a).Unit
		local side = Vector2.new(-along.Y, along.X)
		local n = math.max(1, math.floor((b - a).Magnitude / 5.2))
		for i = 0, n - 1 do
			for lane = 1, lanes do
				local off = (lane - (lanes + 1) / 2) * (width / lanes) + rng:NextNumber(-0.5, 0.5) + (i % 2) * 0.7
				local at = a + along * ((i + 0.5) * (b - a).Magnitude / n + rng:NextNumber(-0.6, 0.6)) + side * off
				local p = ground(at.X, at.Y)
				local px, pz = ground(at.X + 1.5, at.Y), ground(at.X, at.Y + 1.5)
				local up = (pz - p):Cross(px - p).Unit
				local edge = lanes > 1 and (lane == 1 or lane == lanes)
				local mossy = rng:NextNumber() < (if edge then 0.5 else 0.12)
				local tone = shade(if mossy then color:Lerp(MOSS, 0.6) else color, rng:NextNumber(-0.14, 0.1))
				local s = rng:NextNumber(4.6, 6.4)
				-- a pedra fica quase toda enterrada, inclinada como o chão
				local flat = CFrame.fromMatrix(p, up:Cross(V(0, 0, 1)).Unit * -1, up) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
				ghost(blob(parent, "PathStone", V(s, 0.8, s * rng:NextNumber(0.7, 0.95)), flat * CF(0, 0.02, 0), tone, M.Slate)).CastShadow = false
			end
		end
	end
end

--------------------------------------------------------------------------------
-- PORTÃO: dois pilares largos, viga dupla com telhado e portas de madeira abertas
--------------------------------------------------------------------------------
function Village.gate(parent: Instance, cf: CFrame, roof: Color3, crest: Color3)
	local m = group(parent, "GreatGate")
	for sx = -1, 1, 2 do
		block(m, "GateFoot", V(9, 3, 9), cf * CF(sx * 18, 1.5, 0), STONE, M.Cobblestone)
		block(m, "GatePillar", V(5.6, 34, 5.6), cf * CF(sx * 18, 20, 0), rgb(158, 62, 44), M.Wood)
		for _, y in ipairs({ 5, 18, 31 }) do
			block(m, "GateBand", V(6.2, 1.1, 6.2), cf * CF(sx * 18, y, 0), DARK, M.Metal)
		end
		-- porta aberta, de tábuas, com o símbolo da folha
		local door = cf * CF(sx * 15, 0, 0) * CFrame.Angles(0, math.rad(sx * -78), 0) * CF(sx * -6.6, 0, 0)
		for i = -2, 2 do
			block(m, "GateDoor", V(2.5, 24, 1), door * CF(i * 2.6, 13.4, 0), shade(rgb(92, 124, 84), i % 2 * 0.06), M.WoodPlanks)
		end
		for _, y in ipairs({ 5, 13, 22 }) do
			block(m, "GateBolt", V(13.2, 0.9, 1.5), door * CF(0, y, 0), DARK, M.Metal)
		end
		-- muro que sai do portão, com telhado de barro
		block(m, "GateWall", V(30, 16, 4), cf * CF(sx * 36, 8, 0), rgb(226, 206, 172), M.Plaster)
		block(m, "GateWallFoot", V(30.4, 3, 5), cf * CF(sx * 36, 1.5, 0), STONE, M.Cobblestone)
		for side = -1, 1, 2 do
			wedge(m, "GateWallRoof", V(31, 2.6, 4), cf * CF(sx * 36, 17.2, side * 2) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), roof, M.ClayRoofTiles)
		end
		lantern(m, (cf * CF(sx * 13, 24.4, -4.4)).Position, 2.6)
		Kit.banner(parent, cf * CF(sx * 25, 0, -9), roof, CREAM)
	end
	block(m, "GateBeam", V(46, 4, 6.6), cf * CF(0, 33, 0), DARK, M.Wood)
	block(m, "GateBeam", V(41, 2.4, 5), cf * CF(0, 27.6, 0), rgb(158, 62, 44), M.Wood)
	Kit.eaves(m, cf * CF(0, 35.4, 0), 27, 8, 5, 6, roof, CREAM)
	block(m, "GateRidge", V(42, 2, 2.4), cf * CF(0, 41, 0), shade(roof, -0.3), M.ClayRoofTiles)
	-- placa: três folhas em leque (símbolo original da aldeia)
	disc(m, "GateCrest", 1, 8.4, cf * CF(0, 33, -3.9) * CFrame.Angles(math.rad(90), 0, 0), CREAM, M.Wood)
	for i = -1, 1 do
		local leaf = cf * CF(0, 31.6, -4.6) * CFrame.Angles(0, 0, i * 0.75)
		ghost(blob(m, "GateLeaf", V(1.9, 5, 0.5), leaf * CF(0, 2, 0), crest, M.SmoothPlastic))
	end
	return m
end

-- casinha simples (umas 30 peças): telhado de duas águas, madeira aparente, janelas acesas e toldo na porta
function Village.cottage(parent: Instance, cf: CFrame, w: number, d: number, wall: Color3, roof: Color3)
	local m = group(parent, "House")
	local h, a, b = 9.5, w / 2, d / 2
	block(m, "Foundation", V(w + 1.4, 1.6, d + 1.4), cf * CF(0, 0.6, 0), STONE, M.Cobblestone)
	block(m, "Wall", V(w, h, d), cf * CF(0, 1.4 + h / 2, 0), wall, M.Plaster)
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			block(m, "HousePost", V(1, h, 1), cf * CF(sx * a, 1.4 + h / 2, sz * b), DARK, M.Wood)
		end
		block(m, "HouseBeam", V(0.7, 0.8, d), cf * CF(sx * (a + 0.1), h * 0.62 + 1.4, 0), DARK, M.Wood)
		block(m, "WindowFrame", V(3.8, 3.6, 0.5), cf * CF(sx * w * 0.3, 6.4, -b - 0.1), DARK, M.Wood)
		block(m, "WindowPaper", V(3.1, 2.9, 0.7), cf * CF(sx * w * 0.3, 6.4, -b - 0.1), LAMP, M.Neon)
		block(m, "WindowPaper", V(0.7, 2.9, 3.1), cf * CF(sx * (a + 0.05), 6.4, 0), LAMP, M.Neon)
		-- empena de triângulo e as duas águas do telhado
		wedge(m, "Gable", V(w * 0.98, 5.4, b), cf * CF(0, h + 4.1, sx * b / 2) * CFrame.Angles(0, if sx > 0 then math.pi else 0, 0), wall, M.Plaster)
		local slope = math.atan2(5.8, b + 1.8)
		local side = cf * CFrame.Angles(0, if sx > 0 then math.pi else 0, 0)
		block(m, "Roof", V(w + 3.4, 0.9, (b + 1.8) / math.cos(slope) + 0.4), side * CF(0, h + 4.4, -(b + 1.8) / 2) * CFrame.Angles(slope, 0, 0), roof, M.ClayRoofTiles)
		block(m, "RoofEdge", V(w + 3.8, 0.7, 0.8), side * CF(0, h + 1.6, -b - 1.9), shade(roof, -0.3), M.Wood)
	end
	block(m, "RoofRidge", V(w + 4, 1.1, 1.5), cf * CF(0, h + 7.5, 0), shade(roof, -0.25), M.ClayRoofTiles)
	block(m, "HouseDoor", V(3.6, 7, 0.6), cf * CF(0, 4.9, -b - 0.1), rgb(112, 74, 50), M.WoodPlanks)
	block(m, "DoorStep", V(5, 0.7, 2.4), cf * CF(0, 0.4, -b - 1.7), STONE, M.Slate)
	wedge(m, "DoorRoof", V(6.4, 1.6, 3.2), cf * CF(0, 9.8, -b - 1.5), shade(roof, 0.08), M.ClayRoofTiles)
	lantern(m, (cf * CF(2.7, 7.6, -b - 1.4)).Position, 1.3)
	Kit.enlarge(m, cf, Kit.HouseScale)
	return m
end

--------------------------------------------------------------------------------
-- LÁMEN: balcão com bancos, pano na frente, tigelas com vapor e letreiro
--------------------------------------------------------------------------------
function Village.ramen(parent: Instance, cf: CFrame, cloth: Color3, sign: (BasePart) -> ())
	local m = group(parent, "RamenStall")
	block(m, "RamenFloor", V(17, 0.6, 12), cf * CF(0, 0.3, 0), WOOD, M.WoodPlanks)
	block(m, "RamenBack", V(16, 11, 0.8), cf * CF(0, 5.8, 5.4), rgb(214, 186, 144), M.WoodPlanks)
	for sx = -1, 1, 2 do
		block(m, "RamenSide", V(0.8, 11, 7), cf * CF(sx * 7.8, 5.8, 2.2), rgb(200, 170, 128), M.WoodPlanks)
		block(m, "RamenPost", V(0.8, 11, 0.8), cf * CF(sx * 7.8, 5.8, -5.2), DARK, M.Wood)
		lantern(m, (cf * CF(sx * 8.4, 8.6, -6.2)).Position, 1.9)
	end
	block(m, "RamenCounter", V(15, 3.4, 1.8), cf * CF(0, 2.2, -2.2), shade(WOOD, -0.15), M.WoodPlanks)
	block(m, "RamenTop", V(15.6, 0.4, 2.8), cf * CF(0, 4.1, -2.4), shade(WOOD, 0.25), M.Wood)
	for i = -2, 2 do
		local x = i * 2.9
		disc(m, "RamenStool", 2, 1.7, cf * CF(x, 0.6, -5), if i % 2 == 0 then rgb(176, 58, 48) else shade(WOOD, -0.1), M.Wood)
		ghost(block(m, "RamenCloth", V(2.8, 2.6, 0.14), cf * CF(x, 9.2, -5.6), if i % 2 == 0 then cloth else CREAM, M.Fabric))
		disc(m, "RamenBowl", 0.7, 1.5, cf * CF(x, 4.3, -2.5), if i % 2 == 0 then rgb(196, 60, 48) else rgb(56, 84, 132), M.SmoothPlastic)
		disc(m, "RamenSoup", 0.1, 1.3, cf * CF(x, 4.95, -2.5), rgb(240, 192, 104), M.SmoothPlastic)
	end
	local pot = disc(m, "RamenPot", 2.4, 2.8, cf * CF(3.6, 3.6, 2.6), rgb(70, 70, 78), M.Metal)
	block(m, "RamenStove", V(9, 3.4, 3), cf * CF(1.6, 2, 3.2), STONE, M.Brick)
	emitter(pot, "Steam", { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(250, 246, 240)), Rate = 7, Lifetime = NumberRange.new(1.6, 2.6), Speed = NumberRange.new(2, 3.4),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.7), NumberSequenceKeypoint.new(1, 1) }), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 5) }) })
	for side = -1, 1, 2 do
		wedge(m, "RamenRoof", V(20, 4.4, 8), cf * CF(0, 13.4, side * 4 - 0.4) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), cloth, M.ClayRoofTiles)
	end
	block(m, "RamenRidge", V(20.6, 0.9, 1.2), cf * CF(0, 15.6, -0.4), DARK, M.Wood)
	local board = block(m, "RamenSign", V(9, 2.6, 0.6), cf * CF(0, 12.6, -7.6), CREAM, M.WoodPlanks)
	sign(board)
	block(m, "RamenSignTrim", V(9.8, 0.5, 0.9), cf * CF(0, 14, -7.6), DARK, M.Wood)
end

--------------------------------------------------------------------------------
-- FONTE: bacia de pedra em dois andares, água translúcida e gotas
--------------------------------------------------------------------------------
function Village.fountain(parent: Instance, pos: Vector3, k: number)
	local m = group(parent, "Fountain")
	local cf = CF(pos)
	for i = 0, 15 do -- borda de pedras encaixadas, cada uma um pouco diferente
		local a = i / 16 * math.pi * 2
		local at = cf * CFrame.Angles(0, a, 0)
		block(m, "FountainRim", V(3.3, rng:NextNumber(2.1, 2.6), 1.9) * k, at * CF(0, 1.1 * k, -7.6 * k), shade(if i % 5 == 0 then STONE:Lerp(MOSS, 0.5) else STONE, rng:NextNumber(-0.1, 0.1)), M.Limestone)
	end
	disc(m, "FountainFloor", 0.5 * k, 14.6 * k, cf, shade(STONE, -0.3), M.Pebble)
	local function water(name: string, height: number, size: number, at: CFrame): BasePart
		local w = ghost(disc(m, name, height, size, at, SeaConfig.Pond:Lerp(rgb(150, 224, 240), 0.55), M.Glass))
		w.Transparency = 0.45
		w.Reflectance = 0.12
		w.CastShadow = false
		return w
	end
	water("FountainWater", 1.3 * k, 14 * k, cf * CF(0, 0.45 * k, 0))
	disc(m, "FountainStem", 5.4 * k, 2.4 * k, cf, STONE, M.Limestone)
	disc(m, "FountainBowl", 0.9 * k, 7.6 * k, cf * CF(0, 5 * k, 0), shade(STONE, 0.08), M.Limestone)
	disc(m, "FountainBowlRim", 0.5 * k, 8.4 * k, cf * CF(0, 5.8 * k, 0), STONE, M.Limestone)
	water("FountainWater", 0.3 * k, 7.4 * k, cf * CF(0, 6.1 * k, 0))
	disc(m, "FountainStem", 3 * k, 1.3 * k, cf * CF(0, 5.8 * k, 0), STONE, M.Limestone)
	blob(m, "FountainBud", V(2.2, 2.8, 2.2) * k, cf * CF(0, 9.4 * k, 0), shade(STONE, 0.12), M.Limestone)
	for i = 0, 7 do -- fios de água caindo do prato
		local a = i / 8 * math.pi * 2
		local out = V(math.cos(a), 0, math.sin(a))
		local fall = ghost(limb(m, "FountainFall", pos + (out * 4 + V(0, 6, 0)) * k, pos + (out * 5 + V(0, 1.7, 0)) * k, 0.45 * k, rgb(190, 234, 246), M.Glass))
		fall.Transparency = 0.5
		fall.CastShadow = false
	end
	local spray = ghost(block(m, "FountainSpray", V(1, 1, 1) * k, cf * CF(0, 10.6 * k, 0), CREAM, M.SmoothPlastic))
	spray.Transparency = 1
	emitter(spray, "Drops", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(rgb(206, 240, 255)), Rate = 26, Lifetime = NumberRange.new(0.9, 1.4), Speed = NumberRange.new(9 * k, 12 * k),
		SpreadAngle = Vector2.new(24, 24), Acceleration = V(0, -26 * k, 0), LightInfluence = 0.7, Transparency = NumberSequence.new(0.35, 1), Size = NumberSequence.new(0.42 * k, 0.12 * k) })
	emitter(spray, "Mist", { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(232, 246, 255)), Rate = 4, Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(1, 2), SpreadAngle = Vector2.new(180, 180),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.86), NumberSequenceKeypoint.new(1, 1) }), Size = NumberSequence.new(3 * k, 7 * k) })
end

--------------------------------------------------------------------------------
-- TORRE DO CONSELHO: três tambores vermelhos com varandas e telhado de cone
--------------------------------------------------------------------------------
function Village.council(parent: Instance, cf: CFrame, wall: Color3, roof: Color3)
	local m = group(parent, "CouncilTower")
	disc(m, "CouncilFoot", 2.4, 46, cf, STONE, M.Cobblestone)
	local y = 2.4
	for f, r in ipairs({ 19, 15, 10.5 }) do
		local h = if f == 1 then 15 else 11
		disc(m, "CouncilWall", h, r * 2, cf * CF(0, y, 0), shade(wall, (f - 1) * 0.06), M.Plaster)
		local n = 10 - f
		for i = 0, n - 1 do
			local at = cf * CFrame.Angles(0, (i + 0.5) / n * math.pi * 2, 0)
			block(m, "CouncilPost", V(1.1, h, 1.1), at * CFrame.Angles(0, math.pi / n, 0) * CF(0, y + h / 2, -r - 0.1), DARK, M.Wood)
			if not (f == 1 and i == 0) then
				block(m, "WindowFrame", V(3.9, 4.9, 0.7), at * CF(0, y + h * 0.55, -r), DARK, M.Wood)
				block(m, "WindowPaper", V(3.1, 4.1, 0.9), at * CF(0, y + h * 0.55, -r), LAMP, M.Neon)
			end
		end
		-- beiral de telhas em roda: gomos virados para fora
		for i = 0, 15 do
			local at = cf * CFrame.Angles(0, i / 16 * math.pi * 2, 0)
			wedge(m, "CouncilEave", V((r + 5) * 0.41, 2.6, 6.4), at * CF(0, y + h + 0.5, -r - 1.8), shade(roof, i % 2 * 0.05), M.ClayRoofTiles)
		end
		disc(m, "CouncilRim", 0.8, r * 2 + 1.6, cf * CF(0, y + h + 0.6, 0), GOLD, M.Metal)
		y += h + 1.4
	end
	for i = 0, 15 do -- cone do topo
		local at = cf * CFrame.Angles(0, i / 16 * math.pi * 2, 0)
		wedge(m, "CouncilRoof", V(4.6, 9, 11.4), at * CF(0, y + 4.4, -5.7), shade(roof, i % 2 * 0.05), M.ClayRoofTiles)
	end
	limb(m, "CouncilSpire", (cf * CF(0, y + 6, 0)).Position, (cf * CF(0, y + 15, 0)).Position, 1, GOLD, M.Metal)
	blob(m, "CouncilBall", V(2.6, 2.6, 2.6), cf * CF(0, y + 15, 0), GOLD, M.Metal)
	-- entrada: marquise, porta e escada
	block(m, "CouncilDoor", V(8, 9.6, 1), cf * CF(0, 7.2, -19.2), rgb(96, 62, 42), M.WoodPlanks)
	block(m, "CouncilDoorTrim", V(10, 1.2, 2), cf * CF(0, 12.6, -19.4), GOLD, M.Metal)
	for i = 0, 3 do
		block(m, "CouncilStep", V(13 - i * 0.6, 0.7, 2.2), cf * CF(0, 0.3 + i * 0.6, -28.6 + i * 1.8), STONE, M.Slate)
	end
	for sx = -1, 1, 2 do
		lantern(m, (cf * CF(sx * 6.6, 10.4, -21)).Position, 2.4)
		block(m, "CouncilBanner", V(4, 13, 0.2), cf * CF(sx * 9.6, 24, -17.4) * CFrame.Angles(math.rad(-3), 0, 0), if sx < 0 then roof else rgb(74, 122, 78), M.Fabric)
	end
end

--------------------------------------------------------------------------------
-- CACHOEIRA NO PAREDÃO: lençóis translúcidos em camadas, espuma, névoa e poço de pedras
--------------------------------------------------------------------------------
function Village.falls(parent: Instance, top: Vector3, base: Vector3, out: Vector3, width: number)
	local m = group(parent, "GreatFalls")
	local flat = V(out.X, 0, out.Z).Unit
	local side = V(-flat.Z, 0, flat.X)
	local height = top.Y - base.Y
	for i = 1, 5 do
		local x = (i - 3) * width / 5
		local lip = top + side * x + flat * (1 + (i % 2) * 0.7)
		local foot = V(lip.X, base.Y, lip.Z) + flat * (3.4 + (i % 2) * 0.8)
		local middle = lip:Lerp(foot, 0.5)
		local fall = ghost(block(m, "Waterfall", V(width / 5 * 1.25, (foot - lip).Magnitude, 0.7), CFrame.fromMatrix(middle, side, (lip - foot).Unit), SeaConfig.Pond:Lerp(rgb(226, 246, 255), 0.62 + (i % 2) * 0.16), M.Glass))
		fall.Transparency = 0.22 + (i % 2) * 0.12
		fall.CastShadow = false
	end
	block(m, "FallLip", V(width + 5, 3, 7), CFrame.lookAt(top - V(0, 1.6, 0) - flat * 1.5, top - V(0, 1.6, 0) + flat), rgb(124, 114, 108), M.Rock)
	for sx = -1, 1, 2 do
		Kit.boulder(m, top + side * sx * (width / 2 + 2.4), 2.4, rgb(124, 114, 108), MOSS)
		for i = 1, 3 do
			Kit.boulder(m, V(top.X, base.Y, top.Z) + flat * (1 + i * 2) + side * sx * (width / 2 + 1 + i % 2 * 2), 1.3 + i % 2, rgb(124, 114, 108), MOSS)
		end
	end
	local mist = ghost(block(m, "Mist", V(width + 6, 3, 8), CFrame.lookAt(V(top.X, base.Y + 1, top.Z) + flat * 6, V(top.X, base.Y + 1, top.Z) + flat * 12), CREAM, M.SmoothPlastic))
	mist.Transparency = 1
	emitter(mist, "Mist", { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(236, 248, 255)), Rate = 16, Lifetime = NumberRange.new(1.8, 3.2), Speed = NumberRange.new(3, 8), SpreadAngle = Vector2.new(50, 50),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.62), NumberSequenceKeypoint.new(1, 1) }), Size = NumberSequence.new(5, 14) })
	local veil = ghost(block(m, "FallVeil", V(width, 1, 2), CFrame.lookAt(top + flat * 2, top + flat * 4), CREAM, M.SmoothPlastic))
	veil.Transparency = 1
	emitter(veil, "Veil", { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(240, 250, 255)), Rate = 14, Lifetime = NumberRange.new(math.sqrt(height / 34), math.sqrt(height / 28)), Speed = NumberRange.new(1, 3),
		EmissionDirection = Enum.NormalId.Bottom, Acceleration = V(0, -58, 0), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(1, 0.9) }), Size = NumberSequence.new(3, 8) })
end

--------------------------------------------------------------------------------
-- MIRANTE: deque de madeira na beira do paredão, guarda-corpo, lunetas e bandeiras
--------------------------------------------------------------------------------
function Village.lookout(parent: Instance, cf: CFrame, width: number, cloth: Color3)
	local m = group(parent, "Lookout")
	block(m, "LookoutDeck", V(width, 1, 20), cf * CF(0, 0.6, 0), WOOD, M.WoodPlanks)
	block(m, "LookoutBeam", V(width + 1, 1.2, 1.2), cf * CF(0, 0.2, -10), DARK, M.Wood)
	local n = math.floor(width / 8)
	for i = 0, n do
		local x = -width / 2 + i * width / n
		block(m, "LookoutPost", V(0.9, 4.4, 0.9), cf * CF(x, 3.2, -9.4), rgb(158, 62, 44), M.Wood)
		blob(m, "LookoutCap", V(1.3, 1.3, 1.3), cf * CF(x, 5.8, -9.4), GOLD, M.Metal)
	end
	for _, y in ipairs({ 2.6, 4.6 }) do
		block(m, "LookoutRail", V(width, 0.5, 0.5), cf * CF(0, y, -9.4), rgb(158, 62, 44), M.Wood)
	end
	for sx = -1, 1, 2 do
		local foot = cf * CF(sx * width * 0.28, 1.1, -6.4)
		limb(m, "SpyglassLeg", foot.Position, (foot * CF(0, 3.4, 0)).Position, 0.5, DARK, M.Metal)
		limb(m, "Spyglass", (foot * CF(0, 3.2, 1.2)).Position, (foot * CF(0, 4, -2)).Position, 0.9, GOLD, M.Metal)
		Props.bench(parent, cf * CF(sx * width * 0.22, 1.1, 3.4))
		Kit.banner(parent, cf * CF(sx * (width / 2 - 1.4), 1, 6), cloth, CREAM)
	end
end

--------------------------------------------------------------------------------
-- ÁRVORES
--------------------------------------------------------------------------------
-- árvore leve da mata: tronco torto, raízes à mostra e poucas copas (o cliente cobre de folhas)
function Village.leafTree(parent: Instance, pos: Vector3, s: number, leaf: Color3)
	local m = group(parent, "Tree")
	local bark = shade(rgb(104, 76, 54), rng:NextNumber(-0.12, 0.1))
	local a = rng:NextNumber(0, 6.28)
	local lean = V(math.cos(a), 0, math.sin(a))
	local p1, p2 = pos + (lean * 1.4 + V(0, 7, 0)) * s, pos + (lean * 0.4 + V(0, 13, 0)) * s
	limb(m, "Trunk", pos - V(0, 1, 0), p1, 2.3 * s, bark, M.Wood)
	limb(m, "Trunk", p1 - V(0, 0.4 * s, 0), p2, 1.7 * s, bark, M.Wood)
	for i = 0, 2 do
		local r = a + i * 2.1
		limb(m, "Root", pos + V(0, 1.6 * s, 0), pos + V(math.cos(r) * 2.9, -0.5, math.sin(r) * 2.9) * s, 0.9 * s, shade(bark, -0.1), M.Wood)
	end
	Kit.rooted(m, "Tronco" .. rng:NextInteger(1, 3), pos, 1.2 * s, 1.4 * s, a)
	local tip = p1 + (lean * -5 + V(0, 4.6, 0)) * s
	limb(m, "Branch", p1, tip, 0.9 * s, bark, M.Wood)
	local side = V(-lean.Z, 0, lean.X)
	for i = -1, 1 do
		blob(m, "Leaves", V(11, 7.4, 11) * s, CF(p2 + (side * i * 4 + lean * (1 - i * i) * 3 + V(0, 2.4 + (1 - math.abs(i)) * 2.2, 0)) * s), shade(leaf, i * 0.07))
	end
end

-- gigante: tronco em leque, raízes que viram pequenos arcos, galhos, copas largas e cipós
function Village.giantTree(parent: Instance, pos: Vector3, s: number, leaf: Color3)
	local m = group(parent, "GiantTree")
	local bark = shade(rgb(92, 68, 50), rng:NextNumber(-0.08, 0.08))
	local a = rng:NextNumber(0, 6.28)
	local lean = V(math.cos(a), 0, math.sin(a))
	local p = { pos - V(0, 2, 0), pos + (lean * 2 + V(0, 18, 0)) * s, pos + (lean * -1 + V(0, 36, 0)) * s, pos + (lean * 1.5 + V(0, 50, 0)) * s }
	Kit.rooted(m, "TroncoAnciao", pos, 1.25 * s, 1.4 * s, a)
	limb(m, "GiantTrunk", p[1], p[2], 12 * s, bark, M.Wood)
	limb(m, "GiantTrunk", p[2] - V(0, 2, 0), p[3], 9 * s, shade(bark, 0.05), M.Wood)
	limb(m, "GiantTrunk", p[3] - V(0, 1.5, 0), p[4], 6 * s, bark, M.Wood)
	for i = 0, 6 do
		local r = a + i / 7 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local dir = V(math.cos(r), 0, math.sin(r))
		local knee = pos + (dir * 9 + V(0, rng:NextNumber(2.5, 5), 0)) * s
		limb(m, "GiantRoot", pos + (dir * 3 + V(0, 9, 0)) * s, knee, 3.8 * s, shade(bark, -0.08), M.Wood)
		limb(m, "GiantRoot", knee, pos + (dir * rng:NextNumber(14, 18) - V(0, 2, 0)) * s, 2.6 * s, shade(bark, -0.08), M.Wood)
	end
	for i = 0, 4 do
		local r = a + i / 5 * math.pi * 2
		local dir = V(math.cos(r), 0, math.sin(r))
		local tip = p[3] + (dir * 20 + V(0, 8 + i % 2 * 6, 0)) * s
		limb(m, "GiantBranch", p[3] - V(0, 3 * s, 0), tip, 3 * s, bark, M.Wood)
		blob(m, "Leaves", V(30, 17, 30) * s, CF(tip + V(0, 3 * s, 0)), shade(leaf, -0.12 + i % 3 * 0.08))
		Village.vines(m, tip - (dir * 7) * s, dir, 9 * s, (12 + i % 3 * 4) * s, shade(leaf, -0.1))
	end
	blob(m, "Leaves", V(36, 21, 36) * s, CF(p[4] + V(0, 8 * s, 0)), shade(leaf, 0.1))
	return m
end

-- cortina de cipós: uma peça só; o cliente troca por folhas pendentes
function Village.vines(parent: Instance, top: Vector3, facing: Vector3, width: number, length: number, leaf: Color3)
	local v = ghost(block(parent, "Vine", V(width, length, 0.3), CFrame.lookAt(top - V(0, length / 2, 0), top - V(0, length / 2, 0) + facing), leaf, M.LeafyGrass))
	v.Transparency = 0.25
	v.CastShadow = false
end

-- folhas caindo devagar numa área
function Village.fallingLeaves(parent: Instance, pos: Vector3, size: Vector3, color: Color3, rate: number)
	local area = ghost(block(parent, "LeafFall", size, CF(pos), color, M.SmoothPlastic))
	area.Transparency = 1
	area.CastShadow = false
	emitter(area, "Leaves", { Color = ColorSequence.new(color, color:Lerp(rgb(236, 180, 80), 0.5)), LightInfluence = 0.8, Size = NumberSequence.new(0.5), Lifetime = NumberRange.new(7, 10), Rate = rate, Speed = NumberRange.new(1, 2),
		Acceleration = V(0.9, -0.7, 0.4), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(40, 40),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) }) })
end

-- pedra quebrada da arena: laje rachada, inclinada, com musgo
function Village.brokenStone(parent: Instance, cf: CFrame, s: number)
	local tone = rgb(126, 122, 118)
	block(parent, "BrokenStone", V(4.4, 11, 3) * s, cf * CF(0, 4 * s, 0) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, rng:NextNumber(-0.25, 0.25)), tone, M.Slate)
	wedge(parent, "BrokenStone", V(3, 4.6, 4.4) * s, cf * CF(0, 11 * s, 0) * CFrame.Angles(0, math.rad(90), 0), shade(tone, -0.06), M.Slate)
	block(parent, "BrokenStone", V(5, 2.6, 3.4) * s, cf * CF(4.6 * s, 0.9 * s, 1.6 * s) * CFrame.Angles(0.2, 0.7, 0.3), shade(tone, 0.06), M.Slate)
	blob(parent, "StoneMoss", V(5, 1.6, 3.8) * s, cf * CF(0.6 * s, 0.6 * s, -1.4 * s), MOSS, M.LeafyGrass)
end

return Village
