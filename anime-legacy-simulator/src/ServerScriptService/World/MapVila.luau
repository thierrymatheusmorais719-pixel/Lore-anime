--!strict
-- MapVila (ModuleScript) — ServerScriptService > World > MapVila
-- A planta da Vila Inicial inteira, num lugar só. Tudo sai de uma praça redonda no centro da ilha, com a fonte:
--   OESTE   chegada, os dois portais, a pousada, alameda de cerejeiras e o mirante do mar
--   NORTE   rua das casas; no fim dela, arrozais, bosque de bambu e a escadaria do santuário
--   SUL     feira, laguinho, dojo e a rua do porto até o cais; dela saem as trilhas do lago e do acampamento pequeno
--   LESTE   portão da vila; do lado de fora ficam os bandidos e o acampamento grande
-- Dentro da vila só há árvore plantada em lugar escolhido; a mata sorteada começa depois dela. x cresce para leste, z para sul.
-- O MapBuilder faz o chão, a chegada, os pontos de inimigos e o portal (posições em THEMES.Vila).

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local World = ServerScriptService:WaitForChild("World")
local Kit = require(World:WaitForChild("MapKit"))
local Props = require(World:WaitForChild("MapProps"))
local Village = require(World:WaitForChild("MapVillage"))
local Wonders = require(World:WaitForChild("MapWonders"))
local Districts = require(World:WaitForChild("MapDistricts"))
local MapConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MapConfig"))

local rgb, V, CF, M = Color3.fromRGB, Vector3.new, CFrame.new, Enum.Material
local rng, pi = Kit.rng, math.pi
local at, face, hill, road, free, camp, paddy = Districts.at, Districts.face, Districts.hill, Districts.road, Districts.free, Districts.camp, Districts.paddy

local MapVila = {}
MapVila.Plaza = 28 -- raio da praça
MapVila.Village = 122 -- até aqui é vila: nenhuma árvore sorteada

MapVila.Arvores = 2.2 -- as árvores da ilha inicial são este tanto maiores que o desenho original

local LEAF, FOREST, BARK = rgb(94, 146, 70), rgb(98, 176, 78), rgb(98, 66, 58)
local PINKS = { rgb(244, 164, 190), rgb(248, 188, 208), rgb(232, 142, 174) }
local PETAL = rgb(255, 190, 215)
local BLUE, RED, GREEN, CREAM = rgb(66, 92, 140), rgb(176, 66, 58), rgb(70, 120, 104), rgb(246, 234, 210)
local CLOTHS = { RED, BLUE, GREEN }
local GLOWS = { rgb(255, 160, 88), rgb(255, 206, 132), rgb(255, 184, 108) }
local STONES = rgb(172, 162, 144)
local FALL = V(-0.62, 0, 0.785).Unit -- por onde corre o córrego

type Spots = { { x: number, z: number, r: number } }

function MapVila.build(land: Districts.Land, taken: Spots, label: (BasePart, string, Color3, number) -> ())
	local d, center, big = land.deco, land.center, land.big
	local function sakura(x: number, z: number, scale: number, tone: number)
		scale *= MapVila.Arvores
		Kit.tree(d, at(land, x, z) - V(0, 0.3, 0), scale, PINKS[tone % 3 + 1], BARK, PETAL)
		Props.litter(d, at(land, x, z), PINKS[tone % 3 + 1], 14)
		land.reserve(x, z, 8)
	end
	local function ground(x: number, z: number): Vector3
		return at(land, x, z) + V(0, 0.16, 0)
	end
	-- caminho estreito de pedras, para onde não passa avenida
	local function footpath(points: { Vector2 })
		Village.path(d, points, 5, STONES, ground)
		for i = 1, #points - 1 do
			for t = 0, 1, 0.1 do
				local p = points[i]:Lerp(points[i + 1], t)
				land.reserve(p.X, p.Y, 4)
			end
		end
	end
	local function lanterns(ax: number, az: number, bx: number, bz: number)
		Props.lanternString(d, center + V(ax, 0, az), center + V(bx, 0, bz), 14, GLOWS)
	end
	-- casa virada para a rua, com vasos na porta e a lenha no lado de fora do quarteirão
	local function home(x: number, z: number, tx: number, tz: number, w: number, depth: number, floors: number, tone: Color3, corner: number)
		local door, grow = face(land, x, z, tx, tz), Kit.HouseScale
		Kit.house(d, door, { w = w, d = depth, floors = floors, wall = CREAM, roof = tone, trim = rgb(236, 226, 206), cloth = tone })
		for side = -1, 1, 2 do
			Props.pot(d, (door * CF(side * 4.6 * grow, 0, (-depth / 2 - 5.6) * grow)).Position, 0.9, rgb(96, 118, 160), LEAF, PINKS[1])
		end
		if corner ~= 0 then
			Props.houseCorner(d, door * CF(corner * ((w / 2 + 1) * grow + 3.6), 0, -2) * CFrame.Angles(0, corner * -pi / 2, 0), LEAF, PINKS[2])
		end
		land.reserve(x, z, 20)
	end

	------------------------------------------------------------------ praça
	local R = MapVila.Plaza
	Kit.disc(d, "Plaza", 0.1, R * 2, CF(center), rgb(150, 136, 114), M.Cobblestone)
	for _, r in ipairs({ 13, 19, 25 }) do
		local ring: { Vector2 } = {}
		for i = 0, 16 do
			table.insert(ring, Vector2.new(math.cos(i / 8 * pi), math.sin(i / 8 * pi)) * r)
		end
		Village.path(d, ring, 6, if r == 19 then rgb(190, 178, 156) else rgb(158, 150, 136), ground)
	end
	Village.fountain(d, center, 1.1)
	Village.fallingLeaves(d, center + V(0, 34, 0), V(90, 2, 90), rgb(240, 186, 204), 9) -- pétalas soltas no vento
	land.reserve(0, 0, R + 3)
	-- quatro cantos: mural (noroeste), sino (nordeste), cerejeira grande com bancos (sudeste) e feira (sudoeste)
	Props.noticeBoard(d, face(land, -25, -25, 0, 0), RED)
	land.reserve(-25, -25, 6)
	Props.bellTower(d, face(land, 29, -29, 0, 0), rgb(70, 84, 120), rgb(150, 56, 48))
	land.reserve(29, -29, 11)
	sakura(33, 33, 1.5, 0)
	for _, b in ipairs({ { 34, 21 }, { 21, 34 } }) do
		Props.bench(d, face(land, b[1], b[2], 0, 0))
		land.reserve(b[1], b[2], 4)
	end
	for i, deg in ipairs({ 112, 134, 156 }) do
		local a = math.rad(deg)
		local x, z = math.cos(a) * 44, math.sin(a) * 44
		local stall = face(land, x, z, 0, 0)
		Kit.stall(d, stall, CLOTHS[i])
		for k = 0, 1 do -- mercadoria atrás da barraca
			Props.barrel(d, stall * CF(-3 + k * 2.6, 0, 6), 0.85 + k * 0.1)
		end
		Props.crate(d, stall * CF(3, 0, 6) * CFrame.Angles(0, i * 0.5, 0), 1)
		land.reserve(x, z, 9)
	end

	------------------------------------------------------------------ avenidas
	local ux, uz = math.cos(land.dock), math.sin(land.dock)
	road(land, -R, 0, -big + 22, 0, 14, true) -- oeste
	road(land, R, 0, 204, 0, 14, true) -- leste
	road(land, 0, -R, 0, -150, 13, false) -- norte
	road(land, ux * (big - 6), uz * (big - 6), ux * R, uz * R, 16, true) -- sul, até o cais
	lanterns(-40, -11.6, -40, 11.6)
	lanterns(40, -11.6, 40, 11.6)
	lanterns(-11, -40, 11, -40)

	------------------------------------------------------------------ oeste: chegada, portais, pousada e mirante
	land.reserve(-84, 0, 15)
	land.reserve(-64, -30, 15) -- portal da próxima ilha
	local gate = MapConfig.Maps[1].GateOffset
	land.reserve(gate.X, gate.Z, 10)
	Kit.torii(d, CF(center + V(-54, 0, 0)) * CFrame.Angles(0, pi / 2, 0), rgb(178, 58, 46))
	Props.signpost(d, face(land, -100, 12, -84, 0))
	land.reserve(-100, 12, 4)
	for i = 0, 6 do -- alameda; do lado norte ela para antes da pousada
		local x = -272 + i * 26
		sakura(x, 19, 1.15, i)
		if x < -185 then
			sakura(x, -19, 1.15, i + 1)
		end
	end
	Kit.torii(d, CF(at(land, -big + 40, 0)) * CFrame.Angles(0, pi / 2, 0), rgb(212, 58, 46))
	for side = -1, 1, 2 do
		Props.bench(d, face(land, -big + 22, side * 14, -big - 40, side * 6))
		Wonders.foxGuardian(d, face(land, -big + 44, side * 18, -big, side * 10), 1.3, rgb(255, 190, 120))
		land.reserve(-big + 40, side * 16, 12)
	end

	------------------------------------------------------------------ norte: rua das casas, com quintais atrás
	home(-32, -62, 0, -62, 18, 14, 1, RED, 0)
	home(-32, -100, 0, -100, 20, 15, 2, BLUE, 1)
	home(32, -62, 0, -62, 20, 14, 2, GREEN, 0)
	home(32, -100, 0, -100, 18, 14, 1, RED, -1)
	for _, z in ipairs({ -81, -121 }) do
		for side = -1, 1, 2 do
			Kit.stoneLantern(d, center + V(side * 10.5, 0, z), land.lamp, Kit.shade(land.rock, 0.15))
		end
	end
	Props.garden(d, face(land, -62, -62, -40, -62))
	land.reserve(-62, -62, 11)
	Props.clothesline(d, center + V(-54, 0, -90), center + V(-54, 0, -106))
	land.reserve(-54, -98, 8)
	for col = 0, 2 do -- pomar em fileiras
		for row = 0, 2 do
			sakura(-74 - col * 19, -84 - row * 19, 0.95, col + row)
		end
	end
	Props.fence(d, center + V(-64, 0, -72), center + V(-64, 0, -132))
	Props.well(d, face(land, -20, -132, 0, -132), rgb(120, 78, 60))
	land.reserve(-20, -132, 7)
	Props.cart(d, face(land, 62, -78, 62, -40))
	land.reserve(62, -78, 6)

	-- estrada dos arrozais, da casa da fazenda e do bambu
	road(land, 0, -148, -196, -148, 10, true)
	for col = 0, 3 do
		for row = 0, 2 do
			if col ~= 3 or row ~= 0 then
				paddy(land, -92 + col * 40, -178 - row * 32, 35, 26)
			end
		end
	end
	Kit.house(d, face(land, -136, -190, -136, -150), { w = 22, d = 15, floors = 1, wall = CREAM, roof = rgb(126, 98, 62), trim = rgb(196, 170, 120), cloth = GREEN })
	Kit.house(d, face(land, -20, -294, -20, -240), { w = 20, d = 14, floors = 2, wall = CREAM, roof = rgb(126, 98, 62), trim = rgb(196, 170, 120), cloth = BLUE })
	land.reserve(-136, -190, 21)
	land.reserve(-20, -294, 20)
	footpath({ Vector2.new(8, -156), Vector2.new(8, -262), Vector2.new(-18, -274) }) -- entre os canteiros, até a outra fazenda
	Props.cart(d, face(land, -164, -166, -140, -160))
	Props.garden(d, face(land, -62, -292, -40, -292))
	land.reserve(-164, -166, 7)
	land.reserve(-62, -292, 12)

	-- bosque de bambu com pagode pequeno e jardim zen
	Kit.pagoda(d, face(land, -242, -134, -190, -134), 3, 9, CREAM, RED, GREEN, rgb(222, 180, 84), rgb(255, 214, 140))
	Props.zenGarden(d, face(land, -206, -108, -206, -140), LEAF)
	land.reserve(-242, -134, 20)
	land.reserve(-206, -108, 17)
	footpath({ Vector2.new(-198, -148), Vector2.new(-220, -140) })
	for i = 0, 27 do
		local a, r = i * 2.4, 24 + i * 1.7
		local x, z = -232 + math.cos(a) * r, -122 + math.sin(a) * r * 0.8
		if math.sqrt(x * x + z * z) < big - 14 and free(land, taken, x, z, 4) then
			Kit.bamboo(d, at(land, x, z))
			land.reserve(x, z, 4)
		end
	end

	-- colina do santuário (nordeste): a rua leva à escadaria de torii, que sobe até o pagode
	local hx, hz = 158, -186
	hill(land, hx, hz, 110, 24)
	road(land, 0, -132, 80, -111, 9, false)
	footpath({ Vector2.new(78, -100), Vector2.new(84, -104), Vector2.new(144, -170) })
	for i = 0, 6 do
		local x, z = hx - 72 + 58 * i / 6, hz + 80 - 64 * i / 6
		Kit.torii(d, face(land, x, z, hx, hz), if i % 2 == 0 then rgb(212, 58, 46) else rgb(196, 48, 40))
		land.reserve(x, z, 13)
	end
	Kit.pagoda(d, face(land, hx + 4, hz - 6, hx - 60, hz + 60), 4, 11, CREAM, RED, rgb(58, 62, 84), rgb(222, 180, 84), rgb(255, 214, 140))
	land.reserve(hx, hz, 26)
	for i = 0, 5 do
		if i ~= 2 then
			local a = i * 1.05 + 0.3
			sakura(hx + math.cos(a) * 40, hz + math.sin(a) * 40, 1.5, i)
		end
	end

	------------------------------------------------------------------ sul: laguinho, dojo e rua do porto
	local pond = V(-60, 0, 62)
	local across = CFrame.lookAt(Vector3.zero, V(-FALL.Z, 0, FALL.X)).Rotation
	Kit.pond(d, center + pond, 15, FALL, 108, true) -- o córrego segue até o lago grande...
	local lake = pond + FALL * 140
	Kit.pond(d, center + lake, 34, FALL, math.sqrt(big * big - lake.Magnitude ^ 2 + lake:Dot(FALL) ^ 2) - lake:Dot(FALL)) -- ...e de lá cai no mar
	land.reserve(lake.X, lake.Z, 41)
	for t = 30, 260, 12 do
		if t < 100 or t > 176 then
			land.reserve(pond.X + FALL.X * t, pond.Z + FALL.Z * t, 8)
		end
	end
	land.reserve(pond.X, pond.Z, 20)
	Kit.bridge(d, CF(center + pond + FALL * 5) * across, 37, 6, rgb(206, 62, 50))
	Kit.bridge(d, CF(center + pond + FALL * 86) * across, 24, 7, rgb(206, 62, 50))
	Props.waterWheel(d, CFrame.lookAt(center + pond + FALL * 25, center + pond + FALL * 40))
	Props.crane(d, face(land, -44, 82, -60, 62))
	Props.crane(d, face(land, -84, 66, -66, 66))
	for _, b in ipairs({ { -36, 62 }, { -60, 38 } }) do
		Props.bench(d, face(land, b[1], b[2], pond.X, pond.Z))
		land.reserve(b[1], b[2], 4)
	end
	sakura(-84, 42, 1.25, 1)
	sakura(-26, 90, 1.25, 2)
	Props.carpFlags(d, CF(center + V(-22, 0, 66)))
	land.reserve(-22, 66, 7)
	-- da avenida, por cima do laguinho, até a chegada; e da rua do porto até o lago grande
	footpath({ Vector2.new(-3, 77), Vector2.new(-46, 77) })
	footpath({ Vector2.new(-80, 54), Vector2.new(-112, 30), Vector2.new(-118, 9) })
	footpath({ Vector2.new(0, 112), Vector2.new(-60, 122), Vector2.new(-103, 137) })
	footpath({ Vector2.new(-124, 121), Vector2.new(-158, 122) })
	for _, b in ipairs({ { -146, 126 }, { -170, 128 } }) do
		Props.bench(d, face(land, b[1], b[2], lake.X, lake.Z))
		land.reserve(b[1], b[2], 4)
	end

	-- dojo de frente para a avenida, com o pátio de treino na porta
	Kit.house(d, face(land, 54, 80, 6, 80), { w = 32, d = 18, floors = 2, wall = rgb(250, 240, 220), roof = rgb(58, 62, 84), trim = rgb(222, 180, 84), cloth = rgb(150, 40, 44) })
	land.reserve(54, 80, 29)
	land.reserve(26, 80, 20)
	for i, z in ipairs({ 58, 67, 93 }) do
		local post = Kit.dummy(d, face(land, 24, z, 0, z))
		if i == 2 then
			label(post, "Clique em Treinar!", rgb(120, 210, 255), 7)
		end
	end
	for _, z in ipairs({ 74, 87 }) do
		Kit.banner(d, face(land, 21, z, 0, z), rgb(176, 44, 46), rgb(250, 236, 200))
	end

	-- rua do porto: casas em pares e, entre elas, as barracas
	for i = 0, 3 do
		local along = 136 + i * 48
		for side = -1, 1, 2 do
			home(ux * along - uz * side * 32, uz * along + ux * side * 32, ux * along, uz * along, 19 + i % 2 * 2, 15, if (i + side) % 2 == 0 then 2 else 1, CLOTHS[(i + (if side > 0 then 1 else 0)) % 3 + 1], 0)
		end
		if i < 3 then
			along += 24
			lanterns(ux * along - uz * 11.5, uz * along + ux * 11.5, ux * along + uz * 11.5, uz * along - ux * 11.5)
			local x, z = ux * along - uz * 21, uz * along + ux * 21
			Kit.stall(d, face(land, x, z, ux * along, uz * along), CLOTHS[i + 1])
			land.reserve(x, z, 8)
		end
	end
	for i = 0, 5 do
		Props.barrel(d, CF(at(land, ux * 322 + uz * (14 + i % 3 * 4), uz * 322 - ux * 14 - (i // 3) * 4)), 1.1)
	end
	land.reserve(ux * 322 + uz * 18, uz * 322 - 4, 10)
	-- acampamento pequeno, a sudeste, com estrada própria
	road(land, ux * 160 + 9, uz * 160, 76, 160, 9, false) -- entre as casas, sem lanternas
	road(land, 76, 160, 164, 162, 9, true)
	camp(land, 196, 190, 38, 6, rgb(70, 52, 44))
	Kit.watchtower(d, face(land, 152, 222, 60, 120), rgb(70, 52, 44))
	land.reserve(152, 222, 11)

	------------------------------------------------------------------ leste: portão da vila e, lá fora, os bandidos
	Village.gate(d, CF(center + V(58, 0, 0)) * CFrame.Angles(0, -pi / 2, 0), RED, GREEN)
	for z = -48, 48, 16 do
		land.reserve(58, z, 9)
	end
	land.reserve(98, 0, 46) -- área de luta: sem nada no caminho
	camp(land, 246, 6, 44, 7, rgb(120, 34, 34))
	Kit.watchtower(d, face(land, 286, -48, 200, 0), rgb(120, 34, 34))
	land.reserve(286, -48, 11)

	------------------------------------------------------------------ fora da vila: morros, mata e mar
	for i, p in ipairs({ { -262, 96, 60, 13 }, { 96, 246, 66, 12 }, { 262, 104, 58, 12 } }) do
		hill(land, p[1], p[2], p[3], p[4])
		sakura(p[1], p[2], 1.9, i)
		land.reserve(p[1], p[2], 13)
	end
	Wonders.seaTorii(d, CF(center + V(-big - 130, -36, 0)) * CFrame.Angles(0, pi / 2, 0), 3.4)
	Wonders.greatSakura(d, center + V(-20, 4, -big - 125), 3.6, land.ground, land.rock, PINKS[1])
	Props.boat(d, CF(center + V(-big - 60, -34, 110)) * CFrame.Angles(0, 0.7, 0), RED)
	Props.boat(d, CF(center + V(190, -34, big + 40)) * CFrame.Angles(0, -1.1, 0), BLUE)

	-- sorteia lugares livres entre as distâncias r0 e r1 do centro
	local function scatter(count: number, radius: number, r0: number, r1: number, place: (Vector3, number, number) -> ())
		for _ = 1, count do
			for _ = 1, 25 do
				local a, r = rng:NextNumber(-pi, pi), math.sqrt(rng:NextNumber(r0 * r0, r1 * r1))
				local x, z = math.cos(a) * r, math.sin(a) * r
				if free(land, taken, x, z, radius) then
					if radius > 2 then
						land.reserve(x, z, radius)
					end
					place(at(land, x, z) - V(0, 0.1, 0), x, z)
					break
				end
			end
		end
	end
	local edge = big - 9
	-- a mata tem bosques: em cada pedaço da ilha as árvores são quase todas da mesma cor
	scatter(96, 7.5, MapVila.Village, edge, function(p, x, z)
		local pink = math.sin(x * 0.019 + 1) + math.cos(z * 0.021) + rng:NextNumber(-0.25, 0.25) > 0.2
		if pink then
			Kit.tree(d, p, rng:NextNumber(1, 1.5) * MapVila.Arvores, PINKS[rng:NextInteger(1, 3)], BARK, PETAL)
			Props.litter(d, p, PINKS[1], 14)
		else
			Kit.tree(d, p, rng:NextNumber(1, 1.6) * MapVila.Arvores, Kit.shade(FOREST, rng:NextNumber(-0.1, 0.1)), rgb(112, 78, 50))
		end
	end)
	scatter(52, 3, MapVila.Village - 20, edge, function(p)
		Kit.bush(d, p, rng:NextNumber(0.9, 1.5), FOREST, PINKS[rng:NextInteger(1, 3)])
	end)
	scatter(22, 4, big * 0.7, edge, function(p)
		Kit.boulder(d, p, rng:NextNumber(0.8, 1.7), land.rock, LEAF)
	end)
	scatter(210, 1, R, edge, function(p)
		Kit.tuft(d, p, 1.1, Kit.shade(land.ground, 0.1))
	end)
	for _, zone in ipairs({ { 34, R, MapVila.Village }, { 84, MapVila.Village, edge } }) do
		scatter(zone[1], 1.5, zone[2], zone[3], function(p)
			Wonders.tallGrass(d, p, 1.1, Kit.shade(land.ground, 0.04))
		end)
	end
	local petals = { rgb(255, 255, 250), rgb(255, 210, 90), rgb(255, 150, 190), rgb(170, 150, 255) }
	scatter(110, 1.5, R, edge, function(p)
		Kit.flowers(d, p, petals[rng:NextInteger(1, 4)])
	end)
	scatter(20, 1.5, big * 0.5, edge, function(p)
		Props.pebbles(d, p, land.rock)
	end)
	Kit.motes(d, center + V(0, 12, 0), V(190, 16, 190), rgb(255, 225, 150), 6, 0.3)
end

return MapVila
