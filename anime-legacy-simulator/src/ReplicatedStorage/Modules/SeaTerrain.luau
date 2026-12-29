--!strict
-- SeaTerrain (ModuleScript) — ReplicatedStorage > Modules > SeaTerrain
-- O relevo das ilhas do SeaConfig em forma de conta: a mesma função desenha o terreno, apoia as construções no chão
-- e diz em que ilha você está. Assim nada fica enterrado nem voando.

local Modules = script.Parent
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local MapConfig = require(Modules:WaitForChild("MapConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SandConfig = require(Modules:WaitForChild("SandConfig"))
local Terras = require(Modules:WaitForChild("Terras"))
local Wano = require(Modules:WaitForChild("Wano"))

local SeaTerrain = {}
local WATER = SeaConfig.Water
local M = Enum.Material
type Isle = SeaConfig.Isle

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

--------------------------------------------------------------------------------
-- FORMA
--------------------------------------------------------------------------------
local function outline(radius: number, seed: number, angle: number): number
	return radius * (1 + 0.09 * math.sin(angle * 2 + seed) + 0.06 * math.sin(angle * 3 + seed * 1.7) + 0.035 * math.sin(angle * 5 + seed * 2.3))
end

-- distância do centro até a beira da água naquela direção (ângulo em radianos)
function SeaTerrain.shore(isle: Isle, angle: number): number
	if isle.Style == "Wano" then
		return Wano.shore(angle)
	end
	return outline(isle.Radius, isle.Seed, angle)
end

-- chegada: praça plana perto do cais (na ilha flutuante, fica lá em cima)
function SeaTerrain.landing(isle: Isle): Vector3
	local a = math.rad(isle.Dock)
	local d = if isle.Float then isle.Float.R * 0.6 else SeaTerrain.shore(isle, a) - 125
	return Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
end

local flats: { [string]: { SeaConfig.Pad } } = {}
local function padsOf(isle: Isle): { SeaConfig.Pad }
	local list = flats[isle.Id]
	if not list then
		list = table.clone(isle.Pads)
		local land = SeaTerrain.landing(isle)
		table.insert(list, { X = land.X, Z = land.Z, R = 46, Y = if isle.Float then 0 else 9 })
		for _, camp in ipairs(isle.Camps) do
			local inside = false
			for _, pad in ipairs(isle.Pads) do
				inside = inside or math.sqrt((pad.X - camp.X) ^ 2 + (pad.Z - camp.Z) ^ 2) + camp.R < pad.R
			end
			if not inside then
				table.insert(list, { X = camp.X, Z = camp.Z, R = camp.R + 10, Y = if isle.Float then 0 else 11 })
			end
		end
		flats[isle.Id] = list
	end
	return list
end

local function flatten(isle: Isle, x: number, z: number, y: number): number
	for _, pad in ipairs(padsOf(isle)) do
		local dx, dz = x - pad.X, z - pad.Z
		local reach = pad.R * 1.7
		if dx * dx + dz * dz < reach * reach then
			y += (pad.Y - y) * (1 - smooth(pad.R, reach, math.sqrt(dx * dx + dz * dz)))
		end
	end
	return y
end

local function hills(isle: Isle, x: number, z: number): number
	local s = isle.Seed * 7.31
	if isle.Style == "Dunas" then -- cristas compridas de areia
		local bend = math.noise(x / 170, z / 170, s) * 2.2
		return (1 - math.abs(math.sin(x / 62 + z / 150 + bend))) * (0.55 + 0.45 * math.noise(x / 220, s, z / 220))
	end
	return math.max(0, 0.32 + math.noise(x / 120, z / 120, s) + 0.4 * math.noise(x / 48, z / 48, s + 9))
end

-- paredão: frente quase reta com saliências, um degrau perto do topo, platô e descida suave por trás (dá para subir andando)
local BACK = 230 -- comprimento da descida
local function cliffAt(isle: Isle, cliff: any, x: number, z: number): number
	if z < -20 or z > cliff.D + BACK or math.abs(x) > cliff.W / 2 + 90 then
		return 0
	end
	local bulge = 3 * math.sin(x / 19 + isle.Seed) + 2 * math.sin(x / 7.3)
	local across = 1 - smooth(cliff.W / 2, cliff.W / 2 + 80, math.abs(x) + bulge)
	local front = 0.88 * smooth(0, 9, z + bulge) + 0.12 * smooth(14, 22, z + bulge)
	local back = 1 - smooth(cliff.D, cliff.D + BACK, z)
	return 12 + (cliff.H - 12) * across * front * back - (if front * across < 0.02 then 14 else 0)
end

-- muralha em volta da aldeia (SeaConfig.Wall): altura dela neste ponto, ou 0 fora dela e nas passagens
local Wall = SeaConfig.Wall
local function wallAt(isle: Isle, x: number, z: number): number
	local rz = z - Wall.Z
	local r = math.sqrt(x * x + rz * rz)
	if r < 120 then
		return 0
	end
	local e = ((math.abs(x) / Wall.A) ^ Wall.Power + (math.abs(rz) / (if rz < 0 then Wall.Front else Wall.Back)) ^ Wall.Power) ^ (1 / Wall.Power)
	local d = r * (1 - 1 / e) -- quanto passou da parede (negativo = dentro da aldeia)
	if d < -6 or d > Wall.Outer + 6 then
		return 0
	end
	local round = math.atan2(rz, x)
	d += 2.6 * math.sin(round * 31 + isle.Seed) + 1.6 * math.sin(round * 83)
	local k = (0.86 * smooth(0, Wall.Face, d) + 0.14 * smooth(Wall.Face + 3, Wall.Face + 9, d)) * (1 - smooth(Wall.Top, Wall.Outer, d))
	for _, gap in ipairs(Wall.Gaps) do
		local gx, gz = gap.X2 - gap.X1, gap.Z2 - gap.Z1
		local t = math.clamp(((x - gap.X1) * gx + (z - gap.Z1) * gz) / (gx * gx + gz * gz), 0, 1)
		local ox, oz = x - gap.X1 - gx * t, z - gap.Z1 - gz * t
		k *= smooth(gap.Half, gap.Half + 8, math.sqrt(ox * ox + oz * oz))
	end
	if k < 0.02 then
		return 0
	end
	return 12 + (Wall.Height + 5 * math.sin(round * 7) - 12) * k
end

-- altura do chão (no mundo) da ilha apoiada no mar
function SeaTerrain.height(isle: Isle, x: number, z: number): number
	local d = math.sqrt(x * x + z * z)
	if isle.Style == "Wano" then
		local rise = Wano.rise(x, z)
		if rise then
			return WATER + rise
		end
		local out = math.min(0, math.max(Wano.ring(x, z), Wano.shore(math.atan2(z, x)) - 34 - d))
		return WATER - 12 + out * 0.3 - out * out * 0.0072
	end
	local inland = SeaTerrain.shore(isle, math.atan2(z, x)) - d
	if inland <= 0 then
		-- fundo do mar: raso perto da praia e cada vez mais íngreme até o mar aberto
		return WATER + inland * 0.3 - inland * inland * 0.0072
	end
	local y = 9 * smooth(0, 70, inland)
	y += isle.Hill * smooth(48, 150, inland) * hills(isle, x, z)
	local peak = isle.Peak
	if peak then
		local px, pz = x - peak.X, z - peak.Z
		local r = math.sqrt(px * px + pz * pz)
		if r < peak.R then
			local ridge = 1 + 0.16 * math.sin(math.atan2(pz, px) * 7 + isle.Seed) * smooth(0, 60, r)
			local k = (1 - r / peak.R) ^ 1.7 * ridge
			if peak.Crater > 0 and r < peak.Crater * 1.35 then
				local rim = (1 - peak.Crater * 1.35 / peak.R) ^ 1.7
				k = rim - 0.13 * (1 - smooth(peak.Crater * 0.7, peak.Crater * 1.35, r))
			end
			y += peak.H * k * smooth(40, 140, inland)
		end
	end
	if not isle.Float then
		y = flatten(isle, x, z, y)
	end
	local cliff = isle.Cliff
	if cliff then
		y = math.max(y, cliffAt(isle, cliff, x - cliff.X, z - cliff.Z))
	end
	if isle.Id == Wall.Isle then
		y = math.max(y, wallAt(isle, x, z))
	end
	return WATER + math.max(y, 0)
end

-- ilha flutuante: devolve topo e fundo (no mundo), ou nil fora dela
function SeaTerrain.floating(isle: Isle, x: number, z: number): (number?, number?)
	local float = isle.Float
	if not float then
		return nil, nil
	end
	local d = math.sqrt(x * x + z * z)
	local t = d / outline(float.R, isle.Seed + 4, math.atan2(z, x))
	if t >= 1 then
		return nil, nil
	end
	local base = WATER + float.Y
	local top = flatten(isle, x, z, isle.Hill * smooth(0, 0.35, 1 - t) * hills(isle, x, z))
	local under = 10 + 120 * (1 - t) ^ 0.85 * (0.75 + 0.5 * math.noise(x / 40, z / 40, isle.Seed))
	return base + top, base - under
end

-- chão onde se anda: o de cima, se a ilha flutua
function SeaTerrain.ground(isle: Isle, x: number, z: number): number
	local top = SeaTerrain.floating(isle, x, z)
	return top or SeaTerrain.height(isle, x, z)
end

--------------------------------------------------------------------------------
-- MATERIAL: praia, chão, encosta e pontos especiais (neve, lava)
--------------------------------------------------------------------------------
type Look = { beach: Enum.Material, ground: Enum.Material, rock: Enum.Material }
local LOOKS: { [string]: Look } = {
	Praia = { beach = M.Sand, ground = M.Grass, rock = M.Rock },
	Bosque = { beach = M.Sand, ground = M.LeafyGrass, rock = M.Rock },
	Selva = { beach = M.Sand, ground = M.LeafyGrass, rock = M.Rock },
	Arena = { beach = M.Sand, ground = M.Grass, rock = M.Limestone },
	Dunas = { beach = M.Sand, ground = M.Sand, rock = M.Sandstone },
	Neve = { beach = M.Glacier, ground = M.Snow, rock = M.Slate },
	Forte = { beach = M.Sand, ground = M.Grass, rock = M.Rock },
	Ceu = { beach = M.Sand, ground = M.Grass, rock = M.Rock },
	Folhas = { beach = M.Sand, ground = M.Grass, rock = M.Rock },
	Toca = { beach = M.Sand, ground = M.Grass, rock = M.Rock },
	Wano = { beach = M.Sand, ground = M.Slate, rock = M.Slate },
	Magma = { beach = M.Basalt, ground = M.Basalt, rock = M.Slate },
}
SeaTerrain.Colors = {
	[M.Sand] = SandConfig.Dry,
	[M.Mud] = SandConfig.Wet, -- areia molhada
	[M.Grass] = Color3.fromRGB(104, 146, 76),
	[M.LeafyGrass] = Color3.fromRGB(74, 124, 62),
	[M.Snow] = Color3.fromRGB(238, 244, 255),
	[M.Glacier] = Color3.fromRGB(176, 214, 236),
	[M.Rock] = Color3.fromRGB(124, 114, 108),
	[M.Limestone] = Color3.fromRGB(206, 194, 170),
	[M.Sandstone] = Color3.fromRGB(206, 154, 98),
	[M.Slate] = Color3.fromRGB(96, 98, 112),
	[M.Basalt] = Color3.fromRGB(70, 58, 64),
	[M.CrackedLava] = Color3.fromRGB(240, 96, 40),
	[M.Cobblestone] = Color3.fromRGB(196, 176, 142), -- estradas da ilha inicial
	[M.Ground] = Color3.fromRGB(142, 112, 80),
} :: { [Enum.Material]: Color3 }

-- slope: quanto o chão sobe por stud andado
function SeaTerrain.material(isle: Isle, x: number, z: number, y: number, slope: number): Enum.Material
	local look = LOOKS[isle.Style]
	local rel = y - WATER
	local peak = isle.Peak
	if peak and peak.Crater > 0 then
		local px, pz = x - peak.X, z - peak.Z
		local r = math.sqrt(px * px + pz * pz)
		local flow = math.abs(math.sin(math.atan2(pz, px) * 2.5 + math.noise(r / 40, isle.Seed) * 1.1))
		if r < peak.Crater or (r < peak.R * 0.8 and flow < 0.05 + 4 / r) then
			return M.CrackedLava
		end
	end
	-- a grama entra na areia em línguas irregulares; perto da água a areia fica molhada, também sem linha reta
	local ragged = math.noise(x / 17, z / 17, isle.Seed)
	if look.beach == M.Sand and rel < SandConfig.WetHeight + ragged * 0.9 and rel > -7 then
		return M.Mud
	elseif rel < 4.5 + ragged * 2.2 then
		return look.beach
	elseif isle.Style == "Neve" and (rel > 105 or slope < 1.35) then
		return look.ground -- o alto do pico é sempre branco
	elseif slope > 0.95 then
		return look.rock
	end
	return look.ground
end

--------------------------------------------------------------------------------
-- DESENHO DO TERRENO (servidor): blocos de 64 x 64 studs, dividindo o trabalho em vários quadros
--------------------------------------------------------------------------------
local CELL, SIDE = 4, 16
local FLOOR = WATER - SeaConfig.Depth -- múltiplo de 4

local function writeChunk(isle: Isle, x0: number, z0: number): boolean
	local c = isle.Center
	local heights: { { number } } = {}
	local top, land = WATER, false
	for i = 0, SIDE + 1 do
		local row = table.create(SIDE + 2, 0)
		for k = 0, SIDE + 1 do
			local h = SeaTerrain.height(isle, x0 + (i - 0.5) * CELL - c.X, z0 + (k - 0.5) * CELL - c.Z)
			if isle.Style == "Wano" and h > WATER then
				h = WATER + 8 -- só o recheio: o chão de verdade são os blocos do SeaBuilder
			end
			row[k + 1] = h
			top = math.max(top, h)
			land = land or h > FLOOR
		end
		heights[i + 1] = row
	end
	local tops: { { number } }, unders: { { number } } = {}, {}
	if isle.Float then
		for i = 1, SIDE do
			local a, b = table.create(SIDE, -1e6), table.create(SIDE, 1e6)
			for k = 1, SIDE do
				local t, u = SeaTerrain.floating(isle, x0 + (i - 0.5) * CELL - c.X, z0 + (k - 0.5) * CELL - c.Z)
				if t and u then
					a[k], b[k] = t, u
					top = math.max(top, t)
					land = true
				end
			end
			tops[i], unders[i] = a, b
		end
	end
	if not land then
		return false
	end
	local layers = math.ceil((top + 1 - FLOOR) / CELL)
	local materials, solid, liquid = table.create(SIDE) :: any, table.create(SIDE) :: any, table.create(SIDE) :: any
	for i = 1, SIDE do
		materials[i], solid[i], liquid[i] = table.create(layers), table.create(layers), table.create(layers)
		for j = 1, layers do
			materials[i][j], solid[i][j], liquid[i][j] = table.create(SIDE, M.Air), table.create(SIDE, 0), table.create(SIDE, 0)
		end
		for k = 1, SIDE do
			local h = heights[i + 1][k + 1]
			local slope = math.max(math.abs(heights[i + 2][k + 1] - heights[i][k + 1]), math.abs(heights[i + 1][k + 2] - heights[i + 1][k])) / (2 * CELL)
			local lx, lz = x0 + (i - 0.5) * CELL - c.X, z0 + (k - 0.5) * CELL - c.Z
			local mat = SeaTerrain.material(isle, lx, lz, h, slope)
			for j = 1, layers do
				local y = FLOOR + (j - 1) * CELL
				local fill = math.clamp((h - y) / CELL, 0, 1)
				local m = mat
				if isle.Float and fill == 0 then
					fill = math.clamp((tops[i][k] - y) / CELL, 0, 1) * math.clamp((y + CELL - unders[i][k]) / CELL, 0, 1)
					m = if tops[i][k] - y < CELL * 2 then LOOKS[isle.Style].ground else LOOKS[isle.Style].rock
				end
				if fill > 0 then
					materials[i][j][k], solid[i][j][k] = m, fill
				end
				if fill < 1 and y < WATER then
					liquid[i][j][k] = math.clamp((WATER - y) / CELL, 0, 1)
				end
			end
		end
	end
	local region = Region3.new(Vector3.new(x0, FLOOR, z0), Vector3.new(x0 + SIDE * CELL, FLOOR + layers * CELL, z0 + SIDE * CELL))
	workspace.Terrain:WriteVoxelChannels(region, CELL, { SolidMaterial = materials, SolidOccupancy = solid, LiquidOccupancy = liquid })
	return true
end

function SeaTerrain.write(isle: Isle): number
	local size = SIDE * CELL
	local reach = math.max(isle.Radius * 1.2 + 100, if isle.Float then isle.Float.R * 1.2 else 0)
	local c = isle.Center
	local chunks, started = 0, os.clock()
	for x = math.floor((c.X - reach) / size) * size, c.X + reach, size do
		for z = math.floor((c.Z - reach) / size) * size, c.Z + reach, size do
			if writeChunk(isle, x, z) then
				chunks += 1
			end
			if os.clock() - started > 0.02 then
				task.wait()
				started = os.clock()
			end
		end
	end
	return chunks
end

--------------------------------------------------------------------------------
-- EM QUE ILHA ESTÁ ESTE PONTO? (nil = mar aberto)
--------------------------------------------------------------------------------
-- Kind: Main, Isle ou City. Half = a zona é um quadrado com esta metade de lado (a ilha inicial), e não um círculo
export type Zone = { Id: string, Name: string, Center: Vector3, Radius: number, Kind: string, Half: number? }
SeaTerrain.Zones = {} :: { Zone }
for _, map in ipairs(MapConfig.Maps) do -- a cidade fica em cima da ilha inicial: por isso vem antes dela
	table.insert(SeaTerrain.Zones, { Id = map.Id, Name = map.Name, Center = map.Center, Radius = MapConfig.half(map) * 1.42, Kind = "City" })
end
for _, island in ipairs(GameConfig.Islands) do
	local big = island.Id == Terras.Home
	table.insert(SeaTerrain.Zones, { Id = island.Id, Name = island.Name, Center = island.Center, Radius = if big then Terras.Half else island.Radius + 50, Kind = "Main", Half = if big then Terras.Half else nil })
end
for _, isle in ipairs(SeaConfig.Isles) do
	table.insert(SeaTerrain.Zones, { Id = isle.Id, Name = isle.Name, Center = isle.Center, Radius = math.max(isle.Radius, if isle.Float then isle.Float.R else 0) * 1.12, Kind = "Isle" })
end

-- quanto falta para chegar na zona (negativo = dentro dela)
function SeaTerrain.beyond(zone: Zone, x: number, z: number): number
	local dx, dz = x - zone.Center.X, z - zone.Center.Z
	local half = zone.Half
	if half then
		local qx, qz = math.abs(dx) - half, math.abs(dz) - half
		local mx, mz = math.max(qx, 0), math.max(qz, 0)
		return math.sqrt(mx * mx + mz * mz) + math.min(math.max(qx, qz), 0)
	end
	return math.sqrt(dx * dx + dz * dz) - zone.Radius
end

-- BEIRA DA ÁGUA: distância até a costa mais próxima (negativa = dentro da ilha). Conta leve, para a espuma da praia
export type Shore = { Center: Vector3, Reach: number, Isle: Isle?, Round: number?, Half: number?, Land: boolean? }
local shores: { Shore } = {}
for _, island in ipairs(GameConfig.Islands) do
	if island.Id == Terras.Home then
		table.insert(shores, { Center = island.Center, Reach = Terras.Half, Land = true })
	else
		table.insert(shores, { Center = island.Center, Reach = island.Radius, Round = island.Radius + 9 })
	end
end
for _, isle in ipairs(SeaConfig.Isles) do
	table.insert(shores, { Center = isle.Center, Reach = isle.Radius * 1.2, Isle = isle })
end
for _, map in ipairs(MapConfig.Maps) do
	table.insert(shores, { Center = map.Center, Reach = MapConfig.half(map) * 1.42, Half = MapConfig.half(map) })
end

function SeaTerrain.shoresNear(x: number, z: number, reach: number): { Shore }
	local list = {}
	for _, s in ipairs(shores) do
		if math.abs(x - s.Center.X) < s.Reach + reach + 60 and math.abs(z - s.Center.Z) < s.Reach + reach + 60 then
			table.insert(list, s)
		end
	end
	return list
end

function SeaTerrain.coastDistance(x: number, z: number, near: { Shore }): number
	local best = 1e3
	for _, s in ipairs(near) do
		local dx, dz = x - s.Center.X, z - s.Center.Z
		if s.Land then
			best = math.min(best, -Terras.coast(x, z))
		elseif s.Half then
			best = math.min(best, math.max(math.abs(dx), math.abs(dz)) - s.Half)
		else
			local d = math.sqrt(dx * dx + dz * dz)
			if d < s.Reach + 60 then
				best = math.min(best, d - (if s.Isle then SeaTerrain.shore(s.Isle, math.atan2(dz, dx)) else s.Round :: number))
			end
		end
	end
	return best
end

function SeaTerrain.zoneAt(pos: Vector3): Zone?
	for _, zone in ipairs(SeaTerrain.Zones) do
		if SeaTerrain.beyond(zone, pos.X, pos.Z) < 0 then
			return zone
		end
	end
	return nil
end

return SeaTerrain
