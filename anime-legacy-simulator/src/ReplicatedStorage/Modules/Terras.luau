--!strict
-- Terras (ModuleScript) — ReplicatedStorage > Modules > Terras
-- A terra grande da ilha inicial: 5000 x 5000 studs de terreno em volta da Vila (que continua inteira, no meio).
-- Aqui ficam a planta (estradas, regiões, lagos, montanhas) e a conta do relevo. Quem constrói as casas é o TerraBuilder.
-- Para mudar o tamanho da ilha mexa em Half; para mover uma região mexa em Places e nas estradas que chegam nela.
-- Medidas em studs a partir do meio da ilha: x cresce para leste, z cresce para sul. O chão da ilha fica na altura 0.

local Modules = script.Parent
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local MapConfig = require(Modules:WaitForChild("MapConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))

local Terras = {}
local WATER = SeaConfig.Water
local M = Enum.Material
local noise, sqrt, abs, max, min, clamp = math.noise, math.sqrt, math.abs, math.max, math.min, math.clamp

Terras.Half = 2500 -- metade do lado da ilha
Terras.Corner = 430 -- quanto os cantos são arredondados
Terras.Home = "Vila"
local home = GameConfig.getIsland("Vila") :: any
Terras.Village = home.Radius -- raio da vila antiga: ali o chão são as peças do MapBuilder

--------------------------------------------------------------------------------
-- PLANTA
--------------------------------------------------------------------------------
-- regiões: Id, nome que aparece na tela, meio e raio (dentro dele a mata sorteada não entra)
export type Place = { Id: string, Name: string, X: number, Z: number, R: number }
Terras.Places = {
	{ Id = "PracaNorte", Name = "Praça do Norte", X = 0, Z = -1250, R = 95 },
	{ Id = "Santuario", Name = "Santuário da Montanha", X = 0, Z = -1960, R = 235 },
	{ Id = "Castelo", Name = "Castelo do Lago", X = -620, Z = -975, R = 262 },
	{ Id = "Arrozais", Name = "Arrozais do Sol", X = 620, Z = -975, R = 262 },
	{ Id = "Haras", Name = "Haras do Vento", X = 760, Z = -385, R = 235 },
	{ Id = "Academia", Name = "Academia dos Mestres", X = -880, Z = -365, R = 235 },
	{ Id = "Gigantes", Name = "Floresta dos Gigantes", X = -1850, Z = -1850, R = 330 },
	{ Id = "Termas", Name = "Vila das Termas", X = -1760, Z = -625, R = 235 },
	{ Id = "Poente", Name = "Mirante do Poente", X = -2230, Z = 0, R = 110 },
	{ Id = "Bambuzal", Name = "Bambuzal Sereno", X = -1850, Z = 700, R = 270 },
	{ Id = "Flores", Name = "Campos de Flores", X = -850, Z = 800, R = 265 },
	{ Id = "Pescadores", Name = "Vila dos Pescadores", X = -1960, Z = 1960, R = 250 },
	{ Id = "Cerejeiras", Name = "Vale das Cerejeiras", X = -650, Z = 1940, R = 285 },
	{ Id = "Mercado", Name = "Mercado do Leste", X = 1250, Z = -60, R = 265 },
	{ Id = "Espelho", Name = "Lago Espelho", X = 760, Z = 500, R = 245 },
	{ Id = "Espadas", Name = "Colina das Espadas", X = 1880, Z = -760, R = 190 },
	{ Id = "Ruinas", Name = "Ruínas Antigas", X = 1850, Z = -1850, R = 290 },
	{ Id = "Fortaleza", Name = "Forte da Fronteira", X = 1960, Z = 560, R = 200 },
	{ Id = "PortoSol", Name = "Porto do Sol", X = 1920, Z = 1960, R = 265 },
	{ Id = "Colinas", Name = "Colinas do Sul", X = 1000, Z = 2080, R = 200 },
} :: { Place }
local byId: { [string]: Place } = {}
for _, p in ipairs(Terras.Places) do
	byId[p.Id] = p
end
function Terras.place(id: string): Place
	return byId[id]
end

-- estradas: a primeira medida é a largura; depois, os pontos por onde ela passa. São planas, para andar, cavalgar e dirigir
type Road = { Width: number, Points: { { number } } }
Terras.Roads = {
	-- avenidas que saem da vila
	{ Width = 20, Points = { { 60, -346 }, { 62, -520 }, { 0, -700 }, { 0, -1250 }, { 0, -1650 } } },
	{ Width = 20, Points = { { 344, -95 }, { 560, -60 }, { 1250, -60 }, { 1900, -60 } } },
	-- o grande anel
	{ Width = 24, Points = { { -1250, -1250 }, { 0, -1250 }, { 1250, -1250 }, { 1250, -60 }, { 1250, 780 }, { 1050, 960 }, { 1050, 1046 } } },
	{ Width = 24, Points = { { -1250, -1250 }, { -1250, 0 }, { -1250, 1350 }, { -650, 1350 }, { -120, 1350 } } },
	{ Width = 24, Points = { { 60, 1350 }, { 746, 1350 } } },
	-- cantos da ilha
	{ Width = 18, Points = { { -1250, -1250 }, { -1610, -1610 }, { -1850, -1850 } } },
	{ Width = 18, Points = { { 1250, -1250 }, { 1640, -1640 }, { 1850, -1850 } } },
	{ Width = 18, Points = { { -1250, 1350 }, { -1700, 1700 }, { -1960, 1960 } } },
	{ Width = 22, Points = { { 1354, 1350 }, { 1920, 1350 }, { 1920, 1960 } } },
	-- costa leste
	{ Width = 18, Points = { { 1900, -60 }, { 1960, 300 }, { 1960, 560 }, { 1920, 1000 }, { 1920, 1350 } } },
	{ Width = 18, Points = { { 1900, -60 }, { 1880, -760 }, { 1850, -1300 }, { 1850, -1850 } } },
	-- ruas do meio
	{ Width = 18, Points = { { 0, -700 }, { -620, -700 }, { -1250, -700 } } },
	{ Width = 18, Points = { { 0, -700 }, { 620, -700 }, { 1250, -700 }, { 1880, -760 } } },
	{ Width = 16, Points = { { 760, -60 }, { 760, -385 } } },
	{ Width = 16, Points = { { -880, -700 }, { -880, -365 } } },
	{ Width = 16, Points = { { -620, -700 }, { -620, -766 } } },
	{ Width = 12, Points = { { 620, -700 }, { 620, -1180 } } },
	{ Width = 12, Points = { { 400, -975 }, { 840, -975 } } },
	{ Width = 14, Points = { { -1960, 1960 }, { -1960, 2470 } } },
	{ Width = 10, Points = { { -1960, 1960 }, { -2215, 2215 } } },
	{ Width = 18, Points = { { 1920, 1960 }, { 1920, 2470 } } },
	{ Width = 10, Points = { { 1920, 1960 }, { 2212, 2212 } } },
	{ Width = 16, Points = { { -1250, -625 }, { -1760, -625 } } },
	{ Width = 18, Points = { { -1250, 0 }, { -1700, 0 }, { -2470, 0 } } },
	{ Width = 16, Points = { { -1250, 700 }, { -1600, 700 } } },
	{ Width = 16, Points = { { -1250, 800 }, { -850, 800 } } },
	{ Width = 18, Points = { { -650, 1350 }, { -650, 1940 } } },
	{ Width = 16, Points = { { 1250, 500 }, { 930, 500 } } },
	{ Width = 18, Points = { { 1250, 500 }, { 1960, 560 } } },
	{ Width = 18, Points = { { 1050, 1654 }, { 1000, 2080 } } },
	{ Width = 18, Points = { { 1000, 2080 }, { 1500, 1990 }, { 1920, 1960 } } },
} :: { Road }

-- a única ponte grande: passa por cima do canal que leva os barcos até o porto da Vila
Terras.Bridge = { X1 = -140, X2 = 80, Z = 1350, Width = 24, Rise = 24 }

-- áreas planas das regiões (Y = altura do chão ali)
export type Pad = { X: number, Z: number, R: number, Y: number, Soft: number? }
Terras.Pads = {
	{ X = 0, Z = -1950, R = 165, Y = 58, Soft = 55 },
	{ X = -20, Z = -465, R = 62, Y = 3.4, Soft = 26 }, -- a grande cerejeira da vila
	{ X = 1880, Z = -760, R = 62, Y = 22, Soft = 110 },
	{ X = 2230, Z = 2230, R = 26, Y = -8, Soft = 40 }, -- faróis
	{ X = -2230, Z = 2230, R = 26, Y = -8, Soft = 40 },
} :: { Pad }
for _, p in ipairs(Terras.Places) do
	if p.Id ~= "Santuario" and p.Id ~= "Espadas" and p.Id ~= "Gigantes" and p.Id ~= "Colinas" then
		table.insert(Terras.Pads, { X = p.X, Z = p.Z, R = p.R - 25, Y = 0 })
	end
end

-- subidas suaves (escadarias): de um ponto a outro, cada ponta com a sua altura
export type Ramp = { X1: number, Z1: number, Y1: number, X2: number, Z2: number, Y2: number, Half: number }
Terras.Ramps = {
	{ X1 = 0, Z1 = -1640, Y1 = 0, X2 = 0, Z2 = -1800, Y2 = 58, Half = 17 },
	{ X1 = 1880, Z1 = -640, Y1 = 0, X2 = 1880, Z2 = -712, Y2 = 22, Half = 12 },
} :: { Ramp }

-- lagos de água doce, rasos (dá para atravessar andando); Isles são as ilhotas no meio
export type Lake = { X: number, Z: number, R: number, Level: number, Isles: { Pad } }
Terras.Lakes = {
	{ X = -620, Z = -1000, R = 215, Level = -2, Isles = { { X = -620, Z = -1000, R = 96, Y = 1.5, Soft = 16 } } },
	{ X = 740, Z = 500, R = 165, Level = -2, Isles = { { X = 740, Z = 500, R = 40, Y = 1.5, Soft = 14 }, { X = 655, Z = 420, R = 20, Y = 1.5, Soft = 12 }, { X = 690, Z = 600, R = 18, Y = 1.5, Soft = 12 } } },
	{ X = -470, Z = 1980, R = 70, Level = -2, Isles = {} },
	{ X = -1690, Z = -1990, R = 62, Level = -2, Isles = {} },
} :: { Lake }

-- montanhas: raio e altura
export type Peak = { X: number, Z: number, R: number, H: number }
Terras.Peaks = {
	{ X = -420, Z = -2110, R = 400, H = 250 },
	{ X = 430, Z = -2100, R = 390, H = 215 },
	{ X = 0, Z = -2330, R = 270, H = 190 },
	{ X = -860, Z = -1980, R = 330, H = 150 },
	{ X = 880, Z = -1960, R = 330, H = 140 },
	{ X = 1000, Z = 2110, R = 230, H = 34 }, -- colinas do sul
	{ X = 2210, Z = -1240, R = 210, H = 70 },
	{ X = -2180, Z = -1270, R = 230, H = 95 },
	{ X = -2150, Z = 1330, R = 220, H = 60 },
	{ X = 420, Z = 1980, R = 230, H = 58 },
} :: { Peak }

-- água do mar que entra na ilha até a Vila: cada pedaço é um risco grosso, com as pontas redondas
type Bay = { X1: number, Z1: number, X2: number, Z2: number, R: number }
local BAY: { Bay } = {
	{ X1 = -10, Z1 = 520, X2 = 10, Z2 = 560, R = 330 }, -- o porto da Vila
	{ X1 = -500, Z1 = 60, X2 = -170, Z2 = 470, R = 165 }, -- a oeste, com o torii do mar e a cachoeira
	{ X1 = 0, Z1 = 760, X2 = 40, Z2 = 1080, R = 150 }, -- o canal
	{ X1 = 40, Z1 = 1080, X2 = -30, Z2 = 1350, R = 120 },
	{ X1 = -30, Z1 = 1350, X2 = 20, Z2 = 2900, R = 150 },
}

--------------------------------------------------------------------------------
-- CONTAS
--------------------------------------------------------------------------------
local function smooth(a: number, b: number, x: number): number
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function segment(x: number, z: number, x1: number, z1: number, x2: number, z2: number): (number, number)
	local gx, gz = x2 - x1, z2 - z1
	local t = clamp(((x - x1) * gx + (z - z1) * gz) / (gx * gx + gz * gz), 0, 1)
	local ox, oz = x - x1 - gx * t, z - z1 - gz * t
	return sqrt(ox * ox + oz * oz), t
end
Terras.segment = segment

local HALF, CORNER = Terras.Half, Terras.Corner
local VILLAGE = Terras.Village
-- quanto falta andar até a água (negativo = no mar). A costa e a baía têm curvas naturais
function Terras.inland(x: number, z: number): number
	local qx, qz = abs(x) - HALF + CORNER, abs(z) - HALF + CORNER
	local mx, mz = max(qx, 0), max(qz, 0)
	local d = CORNER - sqrt(mx * mx + mz * mz) - min(max(qx, qz), 0)
	if d < -700 then
		return d
	end
	local wave = 62 * noise(x / 560, z / 560, 1.9) + 34 * noise(x / 240, z / 240, 4.7) + 13 * noise(x / 74, z / 74, 9.1)
	d += wave
	if z > -440 and x > -1000 and x < 660 then
		local bay = 1e3
		for _, b in ipairs(BAY) do
			local away = segment(x, z, b.X1, b.Z1, b.X2, b.Z2) - b.R
			local k = clamp(0.5 + (bay - away) / 160, 0, 1) -- os pedaços se juntam em curva
			bay = bay + (away - bay) * k - 80 * k * (1 - k)
		end
		d = min(d, bay + wave * 0.6)
	end
	return d
end

-- distância até a beira da ilha inteira, contando a vila antiga (que tem paredão próprio na baía)
function Terras.coast(x: number, z: number): number
	return max(Terras.inland(x, z), VILLAGE + 9 - sqrt(x * x + z * z))
end
function Terras.contains(x: number, z: number): boolean
	return abs(x) < HALF + 130 and abs(z) < HALF + 130 and Terras.coast(x, z) > 0
end

-- cidades em cima da ilha: o chão delas é o asfalto do CityBuilder
type Box = { x: number, z: number, half: number }
local cities: { Box } = {}
for _, map in ipairs(MapConfig.Maps) do
	if map.GateIsland == "Vila" then
		table.insert(cities, { x = map.Center.X, z = map.Center.Z, half = MapConfig.half(map) })
	end
end

-- o que há perto de cada quadrado do mapa, para a conta não olhar a planta inteira toda vez
type Line = { x1: number, z1: number, x2: number, z2: number, half: number }
type Near = { roads: { Line }, pads: { Pad }, ramps: { Ramp }, lakes: { Lake }, peaks: { Peak }, cities: { Box } }
local lines: { Line } = {}
for _, road in ipairs(Terras.Roads) do
	for i = 1, #road.Points - 1 do
		local a, b = road.Points[i], road.Points[i + 1]
		table.insert(lines, { x1 = a[1], z1 = a[2], x2 = b[1], z2 = b[2], half = road.Width / 2 })
	end
end
Terras.Lines = lines
local CELL, CALM = 160, 110 -- CALM = de quão longe os morros começam a baixar perto de estrada e construção
local cache: { [number]: Near } = {}
local function nearOf(x: number, z: number): Near
	local ix, iz = x // CELL, z // CELL
	local key = ix * 4096 + iz
	local found = cache[key]
	if found then
		return found
	end
	local cx, cz, reach = (ix + 0.5) * CELL, (iz + 0.5) * CELL, CELL * 0.71
	local near: Near = { roads = {}, pads = {}, ramps = {}, lakes = {}, peaks = {}, cities = {} }
	for _, l in ipairs(lines) do
		if segment(cx, cz, l.x1, l.z1, l.x2, l.z2) < l.half + CALM + reach then
			table.insert(near.roads, l)
		end
	end
	local function within(list: { any }, out: { any }, more: (any) -> number)
		for _, p in ipairs(list) do
			if sqrt((p.X - cx) ^ 2 + (p.Z - cz) ^ 2) < p.R + more(p) + reach then
				table.insert(out, p)
			end
		end
	end
	within(Terras.Pads, near.pads, function(p: Pad)
		return max(CALM, p.Soft or 0)
	end)
	within(Terras.Lakes, near.lakes, function()
		return CALM + 20
	end)
	within(Terras.Peaks, near.peaks, function()
		return 0
	end)
	for _, r in ipairs(Terras.Ramps) do
		if segment(cx, cz, r.X1, r.Z1, r.X2, r.Z2) < r.Half + 50 + reach then
			table.insert(near.ramps, r)
		end
	end
	for _, c in ipairs(cities) do
		if max(abs(cx - c.x), abs(cz - c.z)) < c.half + CALM + reach then
			table.insert(near.cities, c)
		end
	end
	cache[key] = near
	return near
end

-- distância da estrada mais próxima, contada da beira dela (negativa = em cima)
function Terras.road(x: number, z: number): number
	local best = 1e3
	for _, l in ipairs(nearOf(x, z).roads) do
		best = min(best, (segment(x, z, l.x1, l.z1, l.x2, l.z2)) - l.half)
	end
	return best
end

-- altura da água doce neste ponto, ou nil fora dos lagos
function Terras.lake(x: number, z: number): number?
	for _, l in ipairs(nearOf(x, z).lakes) do
		local dx, dz = x - l.X, z - l.Z
		if dx * dx + dz * dz < (l.R + 14) ^ 2 then
			return l.Level
		end
	end
	return nil
end

local SKIN = -0.35 -- o terreno fica um fio abaixo das peças de chão (vila e cidade), para uma não piscar na outra
function Terras.height(x: number, z: number): number
	local inland = Terras.inland(x, z)
	local r = sqrt(x * x + z * z)
	if inland <= 0 then
		return WATER + inland * 0.3 - inland * inland * 0.0072
	end
	if r < VILLAGE - 8 then
		return -9 -- embaixo do chão de peças da vila
	end
	local near = nearOf(x, z)
	-- quanto o lugar é livre para ter morro: 0 em cima de estrada e construção
	local free = smooth(VILLAGE + 20, VILLAGE + 190, r)
	local road = 1e3
	for _, l in ipairs(near.roads) do
		road = min(road, (segment(x, z, l.x1, l.z1, l.x2, l.z2)) - l.half)
	end
	free = min(free, smooth(6, CALM, road))
	for _, p in ipairs(near.pads) do
		free = min(free, smooth(p.R, p.R + CALM, sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2)))
	end
	for _, l in ipairs(near.lakes) do
		free = min(free, smooth(l.R + 14, l.R + CALM, sqrt((x - l.X) ^ 2 + (z - l.Z) ^ 2)))
	end
	for _, c in ipairs(near.cities) do
		free = min(free, smooth(c.half + 10, c.half + CALM, max(abs(x - c.x), abs(z - c.z))))
	end

	-- praia, encosta e o alto da ilha
	local steep = 0.5 + noise(x / 420, z / 420, 21) -- em alguns trechos a costa é um barranco, em outros uma praia comprida
	local wide = 215 - 120 * clamp(steep, 0, 1)
	local shore = WATER + 8 * smooth(0, 60, inland)
	local rise = smooth(48, wide, inland)
	-- a estrada e as praças chegam planas até bem perto da água
	local firm = 1 - smooth(4, 60, road)
	rise = max(rise, firm * smooth(6, 34, inland))
	local y = shore + (SKIN - shore) * rise
	local hills = max(0, 0.2 + noise(x / 210, z / 210, 3.3) + 0.35 * noise(x / 70, z / 70, 7.9))
	y += 24 * hills * free * rise
	for _, p in ipairs(near.peaks) do
		local px, pz = x - p.X, z - p.Z
		local d = sqrt(px * px + pz * pz)
		if d < p.R then
			local t = 1 - d / p.R
			local ridge = if p.H > 80 then 1 + 0.2 * noise(x / 52, z / 52, p.X) + 0.14 * math.sin(math.atan2(pz, px) * 7 + p.X) * smooth(0, 70, d) else 1
			y += p.H * (if p.H > 80 then t ^ 1.6 else t * t * (3 - 2 * t)) * ridge * smooth(40, 170, inland) * (if p.H > 80 then smooth(0, 60, road) else 1)
		end
	end
	for _, l in ipairs(near.lakes) do
		local dx, dz = x - l.X, z - l.Z
		local d = sqrt(dx * dx + dz * dz) + 9 * noise(x / 46, z / 46, l.R)
		if d < l.R + 6 then
			local floor = l.Level - 3.4 * smooth(-6, 26, l.R - d) + 1.8 * (1 - smooth(-6, 4, l.R - d))
			y = min(y, floor)
			for _, isle in ipairs(l.Isles) do
				local away = sqrt((x - isle.X) ^ 2 + (z - isle.Z) ^ 2) + 3 * noise(x / 22, z / 22, isle.R)
				y += (isle.Y - y) * (1 - smooth(isle.R, isle.R + (isle.Soft :: number), away))
			end
		end
	end
	for _, p in ipairs(near.pads) do
		if p.Y ~= 0 then
			local d = sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2)
			y += (p.Y - y) * (1 - smooth(p.R, p.R + (p.Soft or 60), d))
		end
	end
	for _, p in ipairs(near.ramps) do
		local d, t = segment(x, z, p.X1, p.Z1, p.X2, p.Z2)
		if d < p.Half + 46 then
			y += (p.Y1 + (p.Y2 - p.Y1) * t - y) * (1 - smooth(p.Half, p.Half + 46, d))
		end
	end
	if r < VILLAGE + 12 then
		y = -9 + (min(y, -0.8) + 9) * smooth(VILLAGE - 8, VILLAGE + 4, r)
	end
	for _, c in ipairs(near.cities) do
		if max(abs(x - c.x), abs(z - c.z)) < c.half + 2 then
			y = -9
		end
	end
	return y
end

-- chão onde se anda, contando a vila e a cidade (peças na altura 0)
function Terras.ground(x: number, z: number): number
	if x * x + z * z < VILLAGE * VILLAGE then
		return 0
	end
	for _, c in ipairs(cities) do
		if max(abs(x - c.x), abs(z - c.z)) < c.half + 8 then
			return 0
		end
	end
	return Terras.height(x, z)
end

-- tipo de mata em cada canto da ilha
function Terras.forest(x: number, z: number): string
	x, z = x + 320 * noise(x / 300, z / 300, 40.2), z + 320 * noise(x / 300, z / 300, 50.6) -- divisas em curva, sem linha reta
	if z < -1500 and abs(x) < 1350 then
		return "Pinheiro"
	elseif x > 900 and z < -900 then
		return "Outono"
	elseif x < -1150 and z < -950 then
		return "Gigante"
	elseif x < -250 and z > 1150 then
		return "Rosa"
	elseif z > 1000 or x > 1500 then
		return "Litoral"
	end
	return "Verde"
end

local FARM = byId.Arrozais
local FLOWERS = byId.Flores
-- slope: quanto o chão sobe por stud andado
function Terras.material(x: number, z: number, y: number, slope: number): Enum.Material
	local rel = y - WATER
	local ragged = noise(x / 17, z / 17, 5.5)
	if rel < 1.5 + ragged * 0.9 then
		return if rel > -7 then M.Mud else M.Sand
	elseif rel < 7 + ragged * 3 then
		return M.Sand
	end
	local road = Terras.road(x, z)
	if road < 0.5 then
		return M.Cobblestone
	elseif road < 4 + ragged * 3 then
		return M.Ground
	end
	for _, l in ipairs(nearOf(x, z).lakes) do
		if (x - l.X) ^ 2 + (z - l.Z) ^ 2 < (l.R + 20) ^ 2 and y < l.Level + 1 + ragged then
			return M.Sand
		end
	end
	if y > 150 + ragged * 26 and slope < 2.4 then
		return M.Snow
	elseif slope > 0.85 then
		return M.Rock
	end
	if (x - FARM.X) ^ 2 + (z - FARM.Z) ^ 2 < (FARM.R - 30) ^ 2 and ragged > 0.28 then
		return M.Ground
	elseif (x - FLOWERS.X) ^ 2 + (z - FLOWERS.Z) ^ 2 < FLOWERS.R ^ 2 then
		return M.Grass
	end
	local kind = Terras.forest(x, z)
	if kind == "Gigante" or kind == "Pinheiro" then
		return M.LeafyGrass
	end
	return if noise(x / 130, z / 130, 12.2) > 0.18 then M.LeafyGrass else M.Grass
end

-- em que região está este ponto? (nil = mata, praia ou estrada)
function Terras.placeAt(x: number, z: number): Place?
	for _, p in ipairs(Terras.Places) do
		if (x - p.X) ^ 2 + (z - p.Z) ^ 2 < p.R * p.R then
			return p
		end
	end
	return nil
end

--------------------------------------------------------------------------------
-- DESENHO DO TERRENO (servidor): só a casca de cima vai célula por célula; o miolo é preenchido em blocos, muito mais rápido
--------------------------------------------------------------------------------
local STUD, SIDE = 4, 16
local FLOOR = WATER - SeaConfig.Depth

local function writeChunk(terrain: Terrain, x0: number, z0: number): boolean
	local size = SIDE * STUD
	local heights: { { number } } = table.create(SIDE + 2)
	local low, high = math.huge, FLOOR
	for i = 0, SIDE + 1 do
		local row = table.create(SIDE + 2, 0)
		for k = 0, SIDE + 1 do
			local h = Terras.height(x0 + (i - 0.5) * STUD, z0 + (k - 0.5) * STUD)
			row[k + 1] = h
			low, high = min(low, h), max(high, h)
		end
		heights[i + 1] = row
	end
	if high <= FLOOR then
		return false
	end
	-- um pouco de terra embaixo da casca, para o miolo nunca aparecer
	local base = max(FLOOR, math.floor((low - 9) / STUD) * STUD)
	if base > FLOOR then
		terrain:FillBlock(CFrame.new(x0 + size / 2, (base + FLOOR) / 2, z0 + size / 2), Vector3.new(size, base - FLOOR, size), M.Rock)
	end
	local top = max(high + 1, if low < WATER then WATER else high + 1)
	local wet = Terras.lake(x0 + size / 2, z0 + size / 2) or Terras.lake(x0, z0) or Terras.lake(x0 + size, z0) or Terras.lake(x0, z0 + size) or Terras.lake(x0 + size, z0 + size)
	if wet then
		top = max(top, wet)
	end
	local layers = max(1, math.ceil((top - base) / STUD))
	local materials, solid, liquid = table.create(SIDE) :: any, table.create(SIDE) :: any, table.create(SIDE) :: any
	for i = 1, SIDE do
		materials[i], solid[i], liquid[i] = table.create(layers), table.create(layers), table.create(layers)
		for j = 1, layers do
			materials[i][j], solid[i][j], liquid[i][j] = table.create(SIDE, M.Air), table.create(SIDE, 0), table.create(SIDE, 0)
		end
		for k = 1, SIDE do
			local h = heights[i + 1][k + 1]
			local slope = max(abs(heights[i + 2][k + 1] - heights[i][k + 1]), abs(heights[i + 1][k + 2] - heights[i + 1][k])) / (2 * STUD)
			local x, z = x0 + (i - 0.5) * STUD, z0 + (k - 0.5) * STUD
			local mat = Terras.material(x, z, h, slope)
			local level = if h < WATER then WATER elseif wet and Terras.lake(x, z) then wet else -1e6
			for j = 1, layers do
				local y = base + (j - 1) * STUD
				local fill = clamp((h - y) / STUD, 0, 1)
				if fill > 0 then
					materials[i][j][k], solid[i][j][k] = mat, fill
				end
				if fill < 1 and y < level then
					liquid[i][j][k] = clamp((level - y) / STUD, 0, 1)
				end
			end
		end
	end
	local region = Region3.new(Vector3.new(x0, base, z0), Vector3.new(x0 + size, base + layers * STUD, z0 + size))
	terrain:WriteVoxelChannels(region, STUD, { SolidMaterial = materials, SolidOccupancy = solid, LiquidOccupancy = liquid })
	return true
end

function Terras.write(): number
	local size = SIDE * STUD
	local reach = HALF + 220
	local first = math.floor(-reach / size) * size
	local chunks, started = 0, os.clock()
	for x = first, reach, size do
		for z = first, reach, size do
			if writeChunk(workspace.Terrain, x, z) then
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

return Terras
