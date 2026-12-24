--!strict
-- MapDistricts (ModuleScript) — ServerScriptService > World > MapDistricts
-- Os bairros em volta do centro de cada ilha principal: tudo que fica entre o centro antigo (`core`) e a beira (`big`).
-- O MapBuilder entrega as ferramentas (chão, reserva de lugar, sorteio) e aqui fica só ONDE cada coisa vai.
-- O tamanho de cada ilha está em GameConfig.Islands (campo Radius).

local ServerScriptService = game:GetService("ServerScriptService")
local Kit = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapKit"))
local Props = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapProps"))
local Wonders = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapWonders"))

local SeaConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("SeaConfig"))

local rgb = Color3.fromRGB
local V, CF, M = Vector3.new, CFrame.new, Enum.Material
local rng = Kit.rng

export type Land = {
	deco: Instance,
	center: Vector3,
	core: number, -- raio do centro antigo
	big: number, -- raio da ilha
	ground: Color3,
	groundMat: Enum.Material,
	path: Color3,
	pathMat: Enum.Material,
	rock: Color3,
	lamp: Color3,
	hills: { { x: number, z: number, r: number, h: number } },
	reserve: (x: number, z: number, r: number) -> (),
	enemy: (x: number, z: number) -> (), -- mais um ponto de inimigo desta ilha
	dock: number, -- lado do cais (radianos)
}

local Districts = {}

--------------------------------------------------------------------------------
-- FERRAMENTAS
--------------------------------------------------------------------------------
local function height(land: Land, x: number, z: number): number
	local y = 0
	for _, hill in ipairs(land.hills) do
		local d2 = (x - hill.x) ^ 2 + (z - hill.z) ^ 2
		if d2 < hill.r * hill.r then
			y = math.max(y, hill.h - hill.r + math.sqrt(hill.r * hill.r - d2))
		end
	end
	return y
end

local function at(land: Land, x: number, z: number): Vector3
	return land.center + V(x, height(land, x, z), z)
end

local function face(land: Land, x: number, z: number, tx: number, tz: number): CFrame
	local p = at(land, x, z)
	return CFrame.lookAt(p, V(land.center.X + tx, p.Y, land.center.Z + tz))
end

-- morro redondo que dá para subir. O resto da bola fica escondido dentro da ilha.
local function hill(land: Land, x: number, z: number, r: number, h: number)
	Kit.mound(land.deco, land.center + V(x, 0, z), r, h, Kit.shade(land.ground, 0.04), land.groundMat)
	table.insert(land.hills, { x = x, z = z, r = r, h = h })
end

-- estrada larga com meio-fio e lampiões; reserva o lugar para nada nascer em cima
local function road(land: Land, ax: number, az: number, bx: number, bz: number, width: number, lamps: boolean)
	local a, b = land.center + V(ax, 0, az), land.center + V(bx, 0, bz)
	local length = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	Kit.block(land.deco, "Road", V(width, 0.2, length), cf * CF(0, 0.08, 0), Kit.shade(land.path, -0.12), land.pathMat)
	local n = math.floor(length / 16)
	for i = 0, n do
		local z = length / 2 - i / n * length
		for side = -1, 1, 2 do
			Kit.block(land.deco, "RoadCurb", V(1, 0.6, math.min(15, length / n - 0.6)), cf * CF(side * (width / 2 + 0.3), 0.2, math.clamp(z, -length / 2 + 8, length / 2 - 8)), Kit.shade(land.path, -0.3), M.Slate)
		end
		if lamps and i % 2 == 1 then
			Kit.stoneLantern(land.deco, (cf * CF((if i % 4 == 1 then 1 else -1) * (width / 2 + 3), -0.0, z)).Position, land.lamp, Kit.shade(land.rock, 0.15))
		end
		local p = (cf * CF(0, 0, z)).Position - land.center
		land.reserve(p.X, p.Z, width / 2 + 5)
	end
end

local function free(land: Land, taken: { { x: number, z: number, r: number } }, x: number, z: number, radius: number): boolean
	for _, t in ipairs(taken) do
		if (x - t.x) ^ 2 + (z - t.z) ^ 2 < (t.r + radius) ^ 2 then
			return false
		end
	end
	return true
end

-- sorteia pontos só na faixa nova da ilha
local function scatter(land: Land, taken: { { x: number, z: number, r: number } }, count: number, radius: number, place: (Vector3) -> ())
	local r0, r1 = land.core * 0.98, land.big - 9
	for _ = 1, count do
		for _ = 1, 25 do
			local a = rng:NextNumber(-math.pi, math.pi)
			local d = math.sqrt(rng:NextNumber(r0 * r0, r1 * r1))
			local x, z = math.cos(a) * d, math.sin(a) * d
			if free(land, taken, x, z, radius) then
				if radius > 2 then
					land.reserve(x, z, radius)
				end
				place(at(land, x, z) - V(0, 0.1, 0))
				break
			end
		end
	end
end

-- acampamento de inimigos: paliçada, barracas, fogueira e pontos de nascimento em roda
local function camp(land: Land, x: number, z: number, r: number, count: number, cloth: Color3)
	local n = math.floor(r * 0.62)
	local open = math.atan2(-z, -x) -- a entrada olha para o centro da ilha
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		if math.abs(math.atan2(math.sin(a - open), math.cos(a - open))) > 0.42 then
			local h = rng:NextNumber(8, 11)
			local cf = CF(at(land, x + math.cos(a) * r, z + math.sin(a) * r)) * CFrame.Angles(0, -a, 0)
			Kit.block(land.deco, "Palisade", V(1.4, h, r * math.pi * 2 / n - 0.4), cf * CF(0, h / 2 - 0.5, 0), Kit.shade(rgb(116, 82, 54), rng:NextNumber(-0.1, 0.1)), M.WoodPlanks)
			if i % 3 == 0 then
				Kit.limb(land.deco, "PalisadeSpike", (cf * CF(2, 1, 0)).Position, (cf * CF(5, 5.5, 0)).Position, 0.8, rgb(150, 112, 74), M.Wood)
			end
		end
	end
	for i = 0, 2 do
		local a = open + math.pi + (i - 1) * 0.95
		Props.camp(land.deco, face(land, x + math.cos(a) * (r - 13), z + math.sin(a) * (r - 13), x, z), if i == 1 then Kit.shade(cloth, -0.15) else cloth)
	end
	for side = -1, 1, 2 do
		local a = open + side * 0.52
		Kit.banner(land.deco, face(land, x + math.cos(a) * (r + 2), z + math.sin(a) * (r + 2), 0, 0), cloth, rgb(30, 26, 28))
		Kit.brazier(land.deco, at(land, x + math.cos(open + side * 0.36) * (r - 5), z + math.sin(open + side * 0.36) * (r - 5)))
	end
	for i = 0, 4 do
		local a = open + 1.45 + i * 0.09
		Props.crate(land.deco, CF(at(land, x + math.cos(a) * (r - 6), z + math.sin(a) * (r - 6))) * CFrame.Angles(0, i, 0), 1.2)
	end
	for i = 1, count do
		local a = i / count * math.pi * 2 + open
		land.enemy(x + math.cos(a) * r * 0.34, z + math.sin(a) * r * 0.34)
	end
	land.reserve(x, z, r + 6)
end

-- arrozal: espelho d'água com barrancos e pés de arroz
local function paddy(land: Land, x: number, z: number, w: number, d: number)
	local p = land.center + V(x, 0, z)
	local water = Kit.block(land.deco, "PaddyWater", V(w, 0.24, d), CF(p + V(0, 0.12, 0)), SeaConfig.Pond, M.SmoothPlastic)
	water.Reflectance = 0.28
	water.CastShadow = false
	for side = -1, 1, 2 do
		Kit.block(land.deco, "PaddyBank", V(w + 3, 1, 1.8), CF(p + V(0, 0.3, side * (d / 2 + 0.6))), rgb(134, 104, 68), M.Ground)
		Kit.block(land.deco, "PaddyBank", V(1.8, 1, d), CF(p + V(side * (w / 2 + 0.6), 0.3, 0)), rgb(134, 104, 68), M.Ground)
	end
	for i = 0, 2 do -- fileiras inteiras em vez de um pé por peça: leve
		for k = -1, 1, 2 do
			local row = Kit.block(land.deco, "RiceRow", V(w - 5, rng:NextNumber(1.1, 1.6), 1.5), CF(p + V(0, 0.55, (i - 1) * d * 0.3 + k * 1.9)), Kit.shade(rgb(142, 190, 74), rng:NextNumber(-0.08, 0.1)), M.LeafyGrass)
			Kit.ghost(row)
			row.CastShadow = false
		end
	end
	land.reserve(x, z, math.max(w, d) * 0.62)
end

--------------------------------------------------------------------------------
-- VILA: porto, arrozais, colina do santuário, bosque de bambu, lago e dois acampamentos de bandidos
--------------------------------------------------------------------------------
local BUILD: { [string]: (Land, { { x: number, z: number, r: number } }) -> () } = {}

BUILD.Vila = function(land, taken)
	local d = land.deco
	local leaf, bark = rgb(98, 176, 78), rgb(98, 66, 58)
	local pinks = { rgb(244, 164, 190), rgb(248, 188, 208), rgb(232, 142, 174) }
	local blue, red, green, cream = rgb(66, 92, 140), rgb(176, 66, 58), rgb(70, 120, 104), rgb(246, 234, 210)
	local cloths = { red, blue, green }

	-- rua do porto: do cais até o centro, com casas dos dois lados
	local ux, uz = math.cos(land.dock), math.sin(land.dock)
	road(land, ux * (land.big - 6), uz * (land.big - 6), ux * 122, uz * 122, 16, true)
	for i = 0, 3 do
		for side = -1, 1, 2 do
			local along = 158 + i * 42
			local x, z = ux * along - uz * side * 29, uz * along + ux * side * 29
			local tone = cloths[(i + (if side > 0 then 1 else 0)) % 3 + 1]
			local door = face(land, x, z, ux * along, uz * along)
			Kit.house(d, door, { w = 19 + (i % 2) * 3, d = 15, floors = if (i + side) % 2 == 0 then 2 else 1, wall = cream, roof = tone, trim = rgb(236, 226, 206), cloth = tone })
			Props.pot(d, (door * CF(6.8, 0, -19.5)).Position, 0.9, rgb(96, 118, 160), leaf, pinks[1])
			land.reserve(x, z, 22)
		end
		if i < 3 then
			local along = 179 + i * 42
			local a, b = at(land, ux * along - uz * 10.5, uz * along + ux * 10.5), at(land, ux * along + uz * 10.5, uz * along - ux * 10.5)
			Props.lanternString(d, a, b, 14, { rgb(255, 160, 88), rgb(255, 206, 132), rgb(255, 184, 108) })
			Kit.stall(d, face(land, ux * along - uz * 17, uz * along + ux * 17, ux * along, uz * along), cloths[i + 1])
			land.reserve(ux * along - uz * 17, uz * along + ux * 17, 8)
		end
	end
	for i = 0, 5 do
		Props.barrel(d, CF(at(land, ux * 322 + uz * (14 + i % 3 * 4), uz * 322 - ux * 14 - (i // 3) * 4)), 1.1)
	end
	land.reserve(ux * 322 + uz * 18, uz * 322 - 4, 10)

	-- estrada do oeste até o mirante do torii do mar
	road(land, -118, 0, -land.big + 22, 0, 14, true)
	Kit.torii(d, CF(at(land, -land.big + 40, 0)) * CFrame.Angles(0, math.rad(90), 0), rgb(212, 58, 46))
	for side = -1, 1, 2 do
		Props.bench(d, face(land, -land.big + 22, side * 14, -land.big - 40, side * 6))
		Wonders.foxGuardian(d, face(land, -land.big + 44, side * 18, -land.big, side * 10), 1.3, rgb(255, 190, 120))
		land.reserve(-land.big + 40, side * 16, 12)
	end

	-- colina do santuário (nordeste): escadaria de torii até o topo
	local hx, hz = 158, -186
	hill(land, hx, hz, 110, 24)
	for i = 0, 6 do
		local t = i / 6
		local x, z = hx - 72 + 58 * t, hz + 80 - 64 * t
		Kit.torii(d, face(land, x, z, hx, hz), if i % 2 == 0 then rgb(212, 58, 46) else rgb(196, 48, 40))
		land.reserve(x, z, 13)
	end
	Kit.pagoda(d, face(land, hx + 4, hz - 6, hx - 60, hz + 60), 4, 11, cream, red, rgb(58, 62, 84), rgb(222, 180, 84), rgb(255, 214, 140))
	land.reserve(hx, hz, 26)
	for i = 0, 5 do
		local a = i * 1.05 + 0.3
		local p = at(land, hx + math.cos(a) * 40, hz + math.sin(a) * 40)
		if i ~= 2 then
			Kit.tree(d, p - V(0, 0.6, 0), 1.5, pinks[i % 3 + 1], bark, rgb(255, 190, 215))
			land.reserve(hx + math.cos(a) * 40, hz + math.sin(a) * 40, 9)
		end
	end

	-- arrozais (norte) com casas de fazenda
	for col = 0, 3 do
		for row = 0, 2 do
			if (col ~= 3 or row ~= 0) then
				paddy(land, -92 + col * 40, -176 - row * 32, 35, 26)
			end
		end
	end
	Kit.house(d, face(land, -132, -196, -70, -196), { w = 22, d = 15, floors = 1, wall = cream, roof = rgb(126, 98, 62), trim = rgb(196, 170, 120), cloth = green })
	Kit.house(d, face(land, -20, -292, -20, -240), { w = 20, d = 14, floors = 2, wall = cream, roof = rgb(126, 98, 62), trim = rgb(196, 170, 120), cloth = blue })
	land.reserve(-132, -196, 17)
	land.reserve(-20, -292, 17)
	Props.cart(d, face(land, -118, -160, -80, -140))
	Props.garden(d, face(land, -62, -290, -40, -250))
	Props.well(d, face(land, -46, -142, 0, 0), rgb(120, 78, 60))
	land.reserve(-118, -160, 7)
	land.reserve(-62, -290, 12)
	land.reserve(-46, -142, 7)

	-- bosque de bambu com pagode pequeno e jardim zen (noroeste)
	Kit.pagoda(d, face(land, -238, -128, -180, -90), 3, 9, cream, red, green, rgb(222, 180, 84), rgb(255, 214, 140))
	Props.zenGarden(d, face(land, -206, -100, -170, -80), leaf)
	land.reserve(-238, -128, 20)
	land.reserve(-206, -100, 17)
	for i = 0, 25 do
		local a, r = i * 2.4, 26 + i * 1.7
		local x, z = -232 + math.cos(a) * r, -118 + math.sin(a) * r * 0.8
		if math.sqrt(x * x + z * z) < land.big - 14 and free(land, taken, x, z, 4) then
			Kit.bamboo(d, at(land, x, z))
			land.reserve(x, z, 4)
		end
	end

	-- acampamentos dos bandidos: leste (grande) e sudeste
	road(land, 122, 0, 196, 0, 13, false)
	camp(land, 246, 6, 44, 7, rgb(120, 34, 34))
	Kit.watchtower(d, face(land, 286, -48, 200, 0), rgb(120, 34, 34))
	land.reserve(286, -48, 11)
	camp(land, 196, 190, 38, 6, rgb(70, 52, 44))
	Kit.watchtower(d, face(land, 152, 222, 60, 120), rgb(70, 52, 44))
	land.reserve(152, 222, 11)

	-- morros verdes
	hill(land, -262, 96, 60, 13)
	hill(land, 96, 246, 66, 12)
	hill(land, 262, 104, 58, 12)
	for _, p in ipairs({ { -262, 96 }, { 96, 246 }, { 262, 104 } }) do
		Kit.tree(d, at(land, p[1], p[2]) - V(0, 0.5, 0), 1.9, pinks[1], bark, rgb(255, 190, 215))
		land.reserve(p[1], p[2], 13)
	end
	scatter(land, taken, 34, 8, function(p)
		Kit.tree(d, p, rng:NextNumber(1, 1.5), pinks[rng:NextInteger(1, 3)], bark, rgb(255, 190, 215))
		Props.litter(d, p, pinks[1], 8)
	end)
	scatter(land, taken, 46, 7, function(p)
		Kit.tree(d, p, rng:NextNumber(1, 1.6), Kit.shade(leaf, rng:NextNumber(-0.1, 0.1)), rgb(112, 78, 50))
	end)
	scatter(land, taken, 40, 3, function(p)
		Kit.bush(d, p, rng:NextNumber(0.9, 1.5), leaf, pinks[rng:NextInteger(1, 3)])
	end)
	scatter(land, taken, 18, 4, function(p)
		Kit.boulder(d, p, rng:NextNumber(0.8, 1.7), land.rock, leaf)
	end)
	scatter(land, taken, 120, 1, function(p)
		Kit.tuft(d, p, 1.1, Kit.shade(land.ground, 0.1))
	end)
	scatter(land, taken, 80, 1.5, function(p)
		Wonders.tallGrass(d, p, 1.1, Kit.shade(land.ground, 0.04))
	end)
	local petals = { rgb(255, 255, 250), rgb(255, 210, 90), rgb(255, 150, 190), rgb(170, 150, 255) }
	scatter(land, taken, 70, 1.5, function(p)
		Kit.flowers(d, p, petals[rng:NextInteger(1, 4)])
	end)
end

--------------------------------------------------------------------------------
-- FLORESTA: vila ninja, segunda árvore anciã, lagoa e mata fechada
--------------------------------------------------------------------------------
BUILD.Floresta = function(land, taken)
	local d = land.deco
	local pine, leaf = rgb(46, 118, 74), rgb(70, 146, 70)
	local dark, night = rgb(66, 78, 92), rgb(60, 62, 110)
	road(land, -land.big + 6, 0, -126, 0, 13, true)
	road(land, 128, 0, land.big - 30, 0, 13, true)
	Kit.torii(d, CF(at(land, land.big - 34, 0)) * CFrame.Angles(0, math.rad(90), 0), rgb(196, 56, 48))
	-- vila ninja
	for i, h in ipairs({ { 176, -44, 0 }, { 152, -84, 1 }, { 206, -20, 1 }, { 184, 44, 0 } }) do
		if i ~= 3 then
			Kit.house(d, face(land, h[1], h[2], h[1] * 0.6, 0), { w = 20, d = 14, floors = h[3] + 1, wall = rgb(214, 200, 172), roof = dark, trim = rgb(150, 160, 170), cloth = night })
			land.reserve(h[1], h[2], 17)
		end
	end
	camp(land, 104, 168, 36, 6, night)
	camp(land, -40, -186, 34, 5, night)
	Kit.watchtower(d, face(land, 60, 206, 60, 100), rgb(70, 60, 120))
	land.reserve(60, 206, 11)
	Kit.ancientTree(d, at(land, -112, 150), leaf)
	land.reserve(-112, 150, 25)
	for i = 0, 6 do
		Props.jizo(d, face(land, -86 + i * 3.4, 176 - i * 2, -112, 150), 0.8 + (i % 3) * 0.16)
	end
	land.reserve(-76, 170, 13)
	Kit.pond(d, at(land, -160, -96), 24, V(-0.857, 0, -0.515), math.sqrt(land.big ^ 2 - 0) - math.sqrt(160 ^ 2 + 96 ^ 2))
	land.reserve(-160, -96, 32)
	land.reserve(-196, -118, 14)
	Props.treehouse(d, face(land, 116, -150, 80, -90), leaf, rgb(110, 70, 58))
	land.reserve(116, -150, 18)
	Props.miniShrine(d, face(land, -180, 60, -120, 30), rgb(74, 88, 96))
	land.reserve(-180, 60, 8)
	hill(land, 176, 108, 52, 11)
	hill(land, -30, 190, 40, 9)
	scatter(land, taken, 78, 7, function(p)
		Kit.pine(d, p, rng:NextNumber(1.4, 2.6), if rng:NextNumber() < 0.5 then pine else Kit.shade(pine, 0.08))
	end)
	scatter(land, taken, 20, 7, function(p)
		Kit.tree(d, p, rng:NextNumber(1.2, 1.8), leaf, rgb(98, 70, 50))
	end)
	scatter(land, taken, 18, 5, function(p)
		Kit.bamboo(d, p)
	end)
	scatter(land, taken, 18, 4, function(p)
		Kit.boulder(d, p, rng:NextNumber(0.9, 2), land.rock, leaf)
	end)
	scatter(land, taken, 22, 3, function(p)
		Kit.mushroom(d, p, rng:NextNumber(0.6, 1.4), if rng:NextNumber() < 0.6 then rgb(90, 220, 235) else rgb(214, 66, 56), rng:NextNumber() < 0.25)
	end)
	scatter(land, taken, 50, 2, function(p)
		Props.fern(d, p, rng:NextNumber(1, 1.7), Kit.shade(leaf, rng:NextNumber(-0.15, 0.1)))
	end)
	scatter(land, taken, 60, 1.5, function(p)
		Wonders.tallGrass(d, p, 1.25, Kit.shade(land.ground, 0.06))
	end)
	scatter(land, taken, 40, 1, function(p)
		Kit.tuft(d, p, 1.2, Kit.shade(land.ground, 0.12))
	end)
end

--------------------------------------------------------------------------------
-- TEMPLO: caminho dos peregrinos, quatro pagodes e jardins de cristal
--------------------------------------------------------------------------------
BUILD.Templo = function(land, taken)
	local d = land.deco
	local marble, trim, mint = rgb(238, 236, 232), rgb(206, 184, 130), rgb(120, 206, 190)
	local ux, uz = math.cos(land.dock), math.sin(land.dock)
	road(land, ux * (land.big - 6), uz * (land.big - 6), ux * 132, uz * 132, 13, true)
	road(land, 128, 0, land.big - 34, 0, 13, true)
	for _, p in ipairs({ { 160, 116 }, { 158, -120 }, { -120, -164 } }) do
		Kit.pagoda(d, face(land, p[1], p[2], 26, 0), 3, 9, rgb(244, 240, 230), rgb(150, 50, 46), rgb(58, 104, 128), trim, rgb(150, 215, 255))
		land.reserve(p[1], p[2], 20)
		for i = 0, 3 do
			local a = i / 4 * math.pi * 2 + 0.78
			Kit.stoneLantern(d, at(land, p[1] + math.cos(a) * 21, p[2] + math.sin(a) * 21), land.lamp, marble)
		end
		land.reserve(p[1], p[2], 25)
	end
	-- círculo de meditação com monges (inimigos da ilha)
	for _, c in ipairs({ { 196, 0 }, { 0, 186 } }) do
		Kit.disc(d, "Meditation", 0.5, 54, CF(at(land, c[1], c[2])), marble, M.Marble)
		Kit.disc(d, "MeditationRing", 0.56, 40, CF(at(land, c[1], c[2])), trim, M.Marble)
		Kit.disc(d, "MeditationCore", 0.62, 37, CF(at(land, c[1], c[2])), Kit.shade(marble, -0.08), M.Marble)
		for i = 0, 7 do
			local a = (i + 0.5) / 8 * math.pi * 2
			Kit.column(d, at(land, c[1] + math.cos(a) * 30, c[2] + math.sin(a) * 30), if i % 3 == 1 then 9 else 17, marble, trim, i % 3 == 1)
		end
		for i = 1, 5 do
			local a = i / 5 * math.pi * 2
			land.enemy(c[1] + math.cos(a) * 14, c[2] + math.sin(a) * 14)
		end
		land.reserve(c[1], c[2], 36)
	end
	Props.zenGarden(d, face(land, -60, 170, -40, 100), mint)
	land.reserve(-60, 170, 18)
	Props.bellTower(d, face(land, 60, -186, 30, -100), rgb(58, 104, 128), rgb(150, 50, 46))
	land.reserve(60, -186, 13)
	Kit.disc(d, "SpiritPool", 0.24, 56, CF(at(land, -176, -40)), SeaConfig.Pond, M.SmoothPlastic).Reflectance = 0.3
	for i = 0, 27 do
		local a = i / 28 * math.pi * 2
		Kit.block(d, "PoolStone", V(3.2, 1.6, 2.4), CF(at(land, -176 + math.cos(a) * 28.6, -40 + math.sin(a) * 28.6)) * CFrame.Angles(0.15, -a, 0.1), marble, M.Marble)
	end
	Kit.crystal(d, at(land, -176, -40), rgb(110, 190, 255), 2.6)
	land.reserve(-176, -40, 33)
	hill(land, 96, 190, 40, 9)
	hill(land, 206, 62, 34, 7)
	scatter(land, taken, 46, 8, function(p)
		Kit.tree(d, p, rng:NextNumber(1.1, 1.7), if rng:NextNumber() < 0.5 then mint else rgb(178, 190, 255), rgb(206, 200, 206))
	end)
	scatter(land, taken, 20, 5, function(p)
		Kit.crystal(d, p, rgb(110, 190, 255), rng:NextNumber(0.9, 1.9))
	end)
	scatter(land, taken, 18, 4, function(p)
		Kit.boulder(d, p, rng:NextNumber(0.9, 2), land.rock, mint)
	end)
	scatter(land, taken, 26, 3, function(p)
		Kit.bush(d, p, rng:NextNumber(0.9, 1.4), mint, rgb(255, 255, 255))
	end)
	scatter(land, taken, 50, 1.5, function(p)
		Kit.flowers(d, p, if rng:NextNumber() < 0.5 then rgb(150, 190, 255) else rgb(255, 255, 255))
	end)
	scatter(land, taken, 60, 1.5, function(p)
		Wonders.tallGrass(d, p, 1.1, Kit.shade(mint, 0.1))
	end)
	scatter(land, taken, 40, 1, function(p)
		Kit.tuft(d, p, 1, Kit.shade(mint, -0.05))
	end)
end

--------------------------------------------------------------------------------
-- PALÁCIO: avenida imperial, cemitério de espadas, quartéis e bosque de bordos em brasa
--------------------------------------------------------------------------------
BUILD.Palacio = function(land, taken)
	local d = land.deco
	local gold, maple = rgb(236, 186, 70), { rgb(206, 48, 48), rgb(232, 88, 44), rgb(176, 34, 60) }
	local wall, roof, glow = rgb(176, 132, 176), rgb(96, 62, 128), rgb(255, 176, 84)
	road(land, -land.big + 6, 0, -146, 0, 15, false)
	for i = 0, 3 do
		local x = -land.big + 26 + i * 22
		for side = -1, 1, 2 do
			Kit.column(d, at(land, x, side * 14), 18, rgb(112, 78, 130), gold, i == 1 and side == 1)
			Kit.brazier(d, at(land, x + 11, side * 13))
			land.reserve(x, side * 14, 6)
		end
	end
	Kit.torii(d, CF(at(land, -land.big + 16, 0)) * CFrame.Angles(0, math.rad(90), 0), rgb(150, 28, 40))
	-- quartéis e torres
	for _, side in ipairs({ -1, 1 }) do
		for i = 0, 1 do
			local x, z = -96 + i * 40, side * (186 - i * -8)
			Kit.house(d, face(land, x, z, x, 0), { w = 26, d = 15, floors = 1 + i, wall = wall, roof = roof, trim = gold, cloth = rgb(150, 24, 40) })
			land.reserve(x, z, 20)
		end
		Props.guardTower(d, face(land, -176, side * 128, -120, 0), wall, roof, glow)
		Props.guardTower(d, face(land, 60, side * 214, 20, 0), wall, roof, glow)
		land.reserve(-176, side * 128, 13)
		land.reserve(60, side * 214, 13)
		Props.taiko(d, face(land, -76, side * 164, -76, 0))
		Props.weaponRack(d, face(land, -58, side * 166, -58, 0))
		land.reserve(-66, side * 165, 14)
	end
	-- cemitério de espadas
	for i = 0, 10 do
		local a, r = i * 2.4, 6 + i * 3.4
		Props.swordMonument(d, face(land, -186 + math.cos(a) * r, 66 + math.sin(a) * r * 0.7, -150, 40), rgb(255, 90, 60))
	end
	land.reserve(-186, 66, 44)
	for _, l in ipairs({ { -190, -62, 13 }, { -30, 214, 10 }, { 0, -226, 11 }, { 126, 186, 12 }, { 118, -192, 10 } }) do
		Props.lavaPool(d, at(land, l[1], l[2]), l[3])
		land.reserve(l[1], l[2], l[3] + 5)
	end
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + 0.55
		local x, z = math.cos(a) * (land.big - 26), math.sin(a) * (land.big - 26)
		if free(land, taken, x, z, 6) then
			Kit.obelisk(d, at(land, x, z), rgb(255, 80, 50))
			land.reserve(x, z, 7)
		end
	end
	scatter(land, taken, 58, 7, function(p)
		Kit.tree(d, p, rng:NextNumber(1.1, 1.8), maple[rng:NextInteger(1, 3)], rgb(62, 44, 52), rgb(255, 110, 70))
	end)
	scatter(land, taken, 24, 4, function(p)
		Kit.boulder(d, p, rng:NextNumber(0.9, 2.2), land.rock)
	end)
	scatter(land, taken, 16, 5, function(p)
		Kit.crystal(d, p, rgb(255, 90, 60), rng:NextNumber(0.8, 1.5))
	end)
	scatter(land, taken, 28, 3, function(p)
		Kit.bush(d, p, rng:NextNumber(0.9, 1.4), rgb(150, 50, 70), rgb(255, 190, 90))
	end)
	scatter(land, taken, 60, 1.5, function(p)
		Kit.tuft(d, p, 1.2, rgb(150, 70, 84))
	end)
	scatter(land, taken, 40, 1.5, function(p)
		Props.litter(d, p, maple[rng:NextInteger(1, 3)], 5)
	end)
end

function Districts.build(id: string, land: Land, taken: { { x: number, z: number, r: number } })
	local build = BUILD[id]
	if build then
		build(land, taken)
	end
end

return Districts
