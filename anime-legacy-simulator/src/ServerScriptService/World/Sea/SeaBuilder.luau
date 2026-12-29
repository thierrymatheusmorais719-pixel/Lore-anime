--!strict
-- SeaBuilder (ModuleScript) — ServerScriptService > World > Sea > SeaBuilder
-- Enfeita as ilhas do SeaConfig (o relevo vem do SeaTerrain) e constrói os cais. Aqui fica só ONDE cada coisa vai.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local PousadaConfig = require(Modules:WaitForChild("PousadaConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local BoatConfig = require(Modules:WaitForChild("BoatConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Kit = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapKit"))
local Props = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapProps"))
local Wonders = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapWonders"))
local Village = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapVillage"))
local SeaProps = require(script.Parent:WaitForChild("SeaProps"))
local TerraBuilder = require(script.Parent:WaitForChild("TerraBuilder"))
local Terras = require(Modules:WaitForChild("Terras"))
local Wano = require(Modules:WaitForChild("Wano"))

local SeaBuilder = {}
local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local rng = Kit.rng
local WATER = SeaConfig.Water
local K = SeaConfig.Grow -- lugares fixos acompanham o tamanho da ilha; as construções não esticam
type Isle = SeaConfig.Isle

export type Site = {
	isle: Isle,
	deco: Instance,
	at: (x: number, z: number) -> Vector3, -- ponto no chão
	face: (x: number, z: number, tx: number, tz: number) -> CFrame, -- no chão, olhando para outro ponto
	reserve: (x: number, z: number, r: number) -> (),
	scatter: (count: number, radius: number, minT: number, maxT: number, place: (Vector3) -> ()) -> (),
	land: Vector3,
}

local function siteOf(isle: Isle, deco: Instance): Site
	local c = isle.Center
	local taken: { { number } } = {}
	local function at(x: number, z: number): Vector3
		return V(c.X + x, SeaTerrain.ground(isle, x, z), c.Z + z)
	end
	local function face(x: number, z: number, tx: number, tz: number): CFrame
		local p = at(x, z)
		return CFrame.lookAt(p, V(c.X + tx, p.Y, c.Z + tz))
	end
	local function reserve(x: number, z: number, r: number)
		table.insert(taken, { x, z, r })
	end
	for _, inn in ipairs(PousadaConfig.Inns) do -- a pousada da ilha fica livre da mata
		if inn.Place == isle.Id then
			reserve(inn.At.X, inn.At.Z, PousadaConfig.Clear)
		end
	end
	local function scatter(count: number, radius: number, minT: number, maxT: number, place: (Vector3) -> ())
		for _ = 1, math.floor(count * K ^ 1.2) do -- ilha maior, mais mato
			for _ = 1, 30 do
				local a = rng:NextNumber(-math.pi, math.pi)
				local reach = if isle.Float then isle.Float.R * 0.86 else SeaTerrain.shore(isle, a)
				local d = reach * math.sqrt(rng:NextNumber(minT * minT, maxT * maxT))
				local x, z = math.cos(a) * d, math.sin(a) * d
				local y = SeaTerrain.ground(isle, x, z)
				local free = y > WATER + 3.5 and math.abs(SeaTerrain.ground(isle, x + 5, z) - y) < 4 and math.abs(SeaTerrain.ground(isle, x, z + 5) - y) < 4
				for _, t in ipairs(taken) do
					free = free and (x - t[1]) ^ 2 + (z - t[2]) ^ 2 > (t[3] + radius) ^ 2
				end
				if free then
					reserve(x, z, radius)
					place(at(x, z) - V(0, 0.4, 0))
					break
				end
			end
		end
	end
	return { isle = isle, deco = deco, at = at, face = face, reserve = reserve, scatter = scatter, land = SeaTerrain.landing(isle) }
end

--------------------------------------------------------------------------------
-- O QUE CADA ILHA TEM
--------------------------------------------------------------------------------
local STYLE: { [string]: (Site) -> () } = {}

-- Wano: as construções são as malhas do arquivo do dono (WanoClient); aqui entram só os blocos invisíveis em que se pisa e as escadas de mão dos canais
STYLE.Wano = function(s: Site)
	local base = V(s.isle.Center.X, WATER, s.isle.Center.Z)
	local solid = Instance.new("Folder")
	solid.Name = "Colisao" -- fora da Decoration: o SceneryLod não esconde
	local function block(size: Vector3, cf: CFrame)
		local p = Kit.block(solid, "Chao", size, cf, rgb(255, 255, 255), M.SmoothPlastic)
		p.Transparency, p.CastShadow = 1, false
	end
	for _, b in ipairs(Wano.blocks()) do
		block(b.Size, CF(base + b.Center))
	end
	local stair, k, sea = Wano.Stair, 1 / 0.28, Wano.Sea -- a escadaria do cais: uma rampa por cima dos degraus
	local foot, top = V(stair.x, stair.low - sea, stair.foot) * k, V(stair.x, stair.high - sea, stair.top) * k
	block(V(stair.half * 2 * k, 2, (top - foot).Magnitude + 1), CFrame.lookAt(base + (foot + top) / 2, base + top) * CF(0, -1, 0))
	solid.Parent = s.deco.Parent
	for _, l in ipairs(Wano.ladders()) do
		local truss = Instance.new("TrussPart")
		truss.Name = "EscadaDeMao"
		truss.Anchored = true
		truss.Size = V(2, l.Height, 2)
		truss.Color, truss.Material = rgb(112, 62, 40), M.Wood
		truss.CFrame = CFrame.lookAt(base + l.Foot + V(0, l.Height / 2, 0), base + l.Foot + l.Out + V(0, l.Height / 2, 0))
		truss.Parent = solid
	end
end

-- a toca da raposa: campo aberto e queimado no meio (é onde ela luta), torii e braseiros na chegada, pedras quebradas e mata só na beirada
STYLE.Toca = function(s: Site)
	local d, land = s.deco, s.land
	local dirt, stone = rgb(146, 116, 84), rgb(158, 150, 138)
	local open = 470 -- raio sem nada no caminho
	s.reserve(0, 0, open)
	for i, r in ipairs({ 330, 190 }) do
		Kit.ghost(Kit.disc(d, "BurntGround", 0.2 + i * 0.06, r * 2, CF(s.at(0, 0) - V(0, 0.05, 0)), Kit.shade(dirt, -0.12 - i * 0.14), M.Ground))
	end
	Village.path(d, { Vector2.new(land.X, land.Z + 14), Vector2.new(0, -open + 20) }, 12, stone, s.at)
	Kit.torii(d, s.face(0, -open - 24, 0, 0), rgb(150, 52, 44))
	s.reserve(0, -open - 24, 40)
	for side = -1, 1, 2 do
		Wonders.foxGuardian(d, s.face(side * 34, -open - 10, side * 34, -open - 100), 1.7, rgb(255, 150, 70))
		Kit.brazier(d, s.at(side * 54, -open + 4))
		s.reserve(side * 44, -open - 4, 26)
	end
	for i = 0, 25 do -- a roda de árvores gigantes e pedras, com a abertura virada para o cais
		local a = math.rad(-90 + 22) + i / 25 * math.rad(316)
		local x, z = math.cos(a) * (open + 42), math.sin(a) * (open + 42)
		if i % 3 == 1 then
			Village.brokenStone(d, s.face(x, z, 0, 0), 2.6 + i % 4 * 0.4)
		else
			Village.giantTree(d, s.at(x, z), 1.25 + i % 3 * 0.16, Kit.shade(rgb(178, 104, 44), i % 3 * 0.06 - 0.06))
		end
		s.reserve(x, z, 24)
	end
	Kit.motes(d, s.at(0, 0) + V(0, 20, 0), V(420, 30, 420), rgb(255, 160, 80), 24, 1.6)
	Village.fallingLeaves(d, s.at(0, -open) + V(0, 48, 0), V(260, 2, 140), rgb(214, 128, 58), 8)
	s.scatter(60, 8, 0.7, 0.93, function(p)
		Village.leafTree(d, p, rng:NextNumber(1.1, 1.8), Kit.shade(rgb(190, 112, 46), rng:NextNumber(-0.14, 0.12)))
	end)
	s.scatter(26, 5, 0.7, 0.92, function(p)
		Kit.boulder(d, p, rng:NextNumber(1, 2.4), stone, rgb(150, 120, 70))
	end)
end

STYLE.Praia = function(s: Site)
	local isle, d = s.isle, s.deco
	-- naufrágio encalhado do lado oposto ao cais
	local a = math.rad(152)
	local r = SeaTerrain.shore(isle, a) - 36
	local spot = V(isle.Center.X + math.cos(a) * r, WATER + 1, isle.Center.Z + math.sin(a) * r)
	SeaProps.shipwreck(d, CFrame.lookAt(spot, spot + V(math.cos(a + 0.9), 0.05, math.sin(a + 0.9))) * CFrame.Angles(0, 0, math.rad(9)))
	s.reserve(math.cos(a) * r, math.sin(a) * r, 58)
	local land = s.land
	Props.camp(d, s.face(land.X - 30, land.Z + 34, land.X, land.Z), rgb(176, 60, 54))
	for i, p in ipairs({ { 30, 24 }, { -34, -12 }, { 14, -36 } }) do
		Kit.stall(d, s.face(land.X + p[1], land.Z + p[2], land.X, land.Z), if i == 2 then rgb(52, 104, 168) else rgb(196, 66, 52))
	end
	for i = 0, 5 do
		Props.barrel(d, CF(s.at(land.X + 6 - i * 4, land.Z + 40 + (i % 2) * 3)), 1)
		Props.crate(d, CF(s.at(land.X - 40 + (i % 3) * 4, land.Z - 30 - i * 2)) * CFrame.Angles(0, i, 0), 1.2)
	end
	Props.treasure(d, s.face(-130 * K, 40 * K, -90 * K, 20 * K))
	SeaProps.rockArch(d, CF(s.at(60 * K, 190 * K)) * CFrame.Angles(0, 0.5, 0), 1.7, rgb(150, 132, 116))
	s.reserve(60 * K, 190 * K, 44)
	for i = 0, 2 do
		SeaProps.cannon(d, s.face(-60 * K + i * 14, -190 * K + i * 3, -60 * K + i * 16, -260 * K))
	end
	s.reserve(-60 * K + 14, -190 * K + 4, 26)
	-- vila de pescadores no alto e farol na ponta
	for i, p in ipairs({ { 96, -30 }, { 150, 10 }, { 120, 70 }, { 60, 40 } }) do
		Kit.house(d, s.face(p[1], p[2], 104, 18), { w = 18, d = 13, floors = 1, wall = rgb(206, 176, 136), roof = if i % 2 == 0 then rgb(52, 104, 140) else rgb(176, 92, 56), trim = rgb(232, 214, 176), cloth = rgb(52, 104, 168) })
		s.reserve(p[1], p[2], 16)
	end
	Props.well(d, s.face(104, 18, 60, 0), rgb(120, 78, 60))
	s.reserve(104, 18, 14)
	local tip = math.rad(74)
	local far = SeaTerrain.shore(isle, tip) - 40
	SeaProps.lighthouse(d, s.at(math.cos(tip) * far, math.sin(tip) * far))
	s.reserve(math.cos(tip) * far, math.sin(tip) * far, 16)
	s.scatter(46, 7, 0.45, 0.93, function(p)
		SeaProps.palm(d, p, rng:NextNumber(0.9, 1.45))
	end)
	s.scatter(20, 4, 0.2, 0.9, function(p)
		Kit.boulder(d, p, rng:NextNumber(0.8, 1.8), rgb(150, 132, 116), rgb(104, 164, 84))
	end)
	s.scatter(34, 3, 0.1, 0.72, function(p)
		Kit.bush(d, p, rng:NextNumber(0.9, 1.5), rgb(88, 164, 76), rgb(255, 150, 120))
	end)
end

-- BOSQUE SELVAGEM: mata fechada em volta de uma clareira com a árvore anciã; trilhas levam às tocas das feras
STYLE.Bosque = function(s: Site)
	local d, land = s.deco, s.land
	local leaf, bark, rock = rgb(74, 128, 52), rgb(92, 66, 46), rgb(120, 118, 108)
	local autumn = { rgb(74, 128, 52), rgb(96, 140, 54), rgb(56, 108, 50), rgb(84, 136, 58), rgb(64, 118, 46), rgb(158, 136, 52), rgb(182, 104, 48) }
	local function trail(x1: number, z1: number, x2: number, z2: number)
		local steps = math.ceil(math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2) / 12)
		for i = 1, steps do -- em trechos curtos, para acompanhar o morro
			Props.trail(d, s.at(x1 + (x2 - x1) * (i - 1) / steps, z1 + (z2 - z1) * (i - 1) / steps), s.at(x1 + (x2 - x1) * i / steps, z1 + (z2 - z1) * i / steps), rgb(150, 122, 84))
		end
		for i = 0, 8 do
			s.reserve(x1 + (x2 - x1) * i / 8, z1 + (z2 - z1) * i / 8, 9)
		end
	end
	-- clareira do meio: árvore anciã, pedras de runa em roda e a guardiã
	Kit.ancientTree(d, s.at(0, 15), leaf)
	for i = 0, 8 do
		local a = i / 9 * math.pi * 2
		local x, z = math.cos(a) * 46, 15 + math.sin(a) * 46
		if i % 3 == 0 then
			Kit.obelisk(d, s.at(x, z), rgb(150, 255, 130))
		else
			Kit.boulder(d, s.at(x, z), rng:NextNumber(1.6, 2.6), rock, leaf)
		end
	end
	for side = -1, 1, 2 do
		Wonders.foxGuardian(d, s.face(land.X - 20, land.Z + side * 20, land.X + 60, land.Z + side * 20), 1.2, rgb(150, 255, 130))
	end
	Kit.motes(d, s.at(0, 15) + V(0, 12, 0), V(150, 22, 150), rgb(214, 255, 120), 18, 0.1)
	-- toca do Urso Ancião: morro de pedra com a boca escura virada para a arena dele
	local bx, bz = -210 * K, 10 * K
	local back = s.at(bx - 62, bz)
	for i = -3, 3 do
		local a = math.pi + i * 0.34
		local x, z = bx + math.cos(a) * 66, bz + math.sin(a) * 66
		if i ~= 0 then
			Kit.boulder(d, s.at(x, z), rng:NextNumber(6, 8), Kit.shade(rock, rng:NextNumber(-0.1, 0.05)), leaf)
			s.reserve(x, z, 20)
		end
	end
	Kit.boulder(d, back + V(-8, 0, 0), 11, Kit.shade(rock, -0.06), leaf)
	SeaProps.rockArch(d, CFrame.lookAt(back + V(6, -1, 0), back + V(60, -1, 0)), 1.5, Kit.shade(rock, -0.04))
	s.reserve(bx - 62, bz, 40)
	for i = 1, 9 do -- ossos e troncos arranhados na entrada
		local a, r = i * 2.4, 34 + i * 2.6
		local p = s.at(bx + math.cos(a) * r, bz + math.sin(a) * r)
		if i % 3 == 0 then
			Kit.limb(d, "FallenLog", p + V(-9, 1.6, 0), p + V(9, 2.2, 5), 3.4, bark, M.Wood)
		else
			Kit.limb(d, "Bone", p + V(-1.6, 0.5, 0), p + V(1.6, 0.6, 0.8), 0.5, rgb(232, 224, 204), M.SmoothPlastic)
		end
	end
	-- acampamento dos caçadores
	local cx, cz = -34 * K, 172 * K
	Props.camp(d, s.face(cx + 30, cz + 20, cx, cz), rgb(112, 92, 58))
	Props.camp(d, s.face(cx - 34, cz + 8, cx, cz), rgb(88, 98, 62))
	Kit.watchtower(d, s.face(cx + 4, cz + 46, cx, cz), rgb(140, 60, 44))
	Props.crate(d, s.face(cx + 18, cz - 22, cx, cz), 3)
	Props.crate(d, s.face(cx + 22, cz - 19, cx + 6, cz), 2.4)
	Props.barrel(d, s.face(cx - 20, cz - 20, cx, cz), 1.2)
	Props.weaponRack(d, s.face(cx - 10, cz + 30, cx, cz))
	s.reserve(cx, cz + 20, 50)
	-- lago com ponte de troncos
	local px, pz = 96 * K, 146 * K
	Kit.pond(d, s.at(px, pz), 21, V(-1, 0, -0.4).Unit, 30)
	for i = 1, 7 do
		local a = i * 0.9
		Props.fern(d, s.at(px + math.cos(a) * 28, pz + math.sin(a) * 28), rng:NextNumber(1.6, 2.6), leaf)
	end
	-- casas na árvore da guardiã, fora do alcance das feras
	for i, p in ipairs({ { 60, 62 }, { -62, 66 }, { 40, -52 } }) do
		Props.treehouse(d, s.face(p[1] * K, p[2] * K, 0, 15), leaf, if i == 2 then rgb(92, 110, 66) else rgb(132, 88, 54))
		s.reserve(p[1] * K, p[2] * K, 20)
	end
	trail(land.X, land.Z, 58, 30)
	trail(-52, 14, bx + 42, bz)
	trail(-14, 66, cx + 8, cz - 54)
	trail(40, 48, px - 36, pz - 30)
	trail(24, -32, 70 * K - 30, -130 * K + 50)
	trail(-34, -26, -118 * K + 42, -118 * K + 40)
	-- a selva, em andares: gigantes que furam o teto, a copa fechada, árvores médias, pinheiros nos morros, mudas e mato no chão
	local function tone(k: number): Color3
		return Kit.shade(autumn[rng:NextInteger(1, #autumn)], rng:NextNumber(-k, k))
	end
	s.scatter(17, 13, 0.2, 0.86, function(p)
		Kit.wild(d, p, rng:NextNumber(3, 3.9), rng:NextNumber(4.1, 5.6), Kit.shade(leaf, rng:NextNumber(-0.12, 0.06)), Kit.shade(bark, -0.08))
	end)
	s.scatter(92, 6, 0.16, 0.93, function(p)
		Kit.wild(d, p, rng:NextNumber(1.7, 2.5), rng:NextNumber(2.2, 3.3), tone(0.1), bark)
	end)
	s.scatter(94, 4, 0.14, 0.94, function(p)
		Kit.wild(d, p, rng:NextNumber(1, 1.6), rng:NextNumber(1.2, 1.9), tone(0.12), Kit.shade(bark, 0.06))
	end)
	s.scatter(34, 5, 0.3, 0.94, function(p)
		Kit.pine(d, p, rng:NextNumber(1, 2.9), Kit.shade(rgb(48, 98, 60), rng:NextNumber(-0.1, 0.1)))
	end)
	s.scatter(110, 2, 0.12, 0.95, function(p)
		Kit.wild(d, p, rng:NextNumber(0.5, 1), rng:NextNumber(0.4, 1), Kit.shade(leaf, rng:NextNumber(0, 0.16)), Kit.shade(bark, 0.1))
	end)
	s.scatter(44, 2, 0.1, 0.93, function(p)
		Props.fern(d, p, rng:NextNumber(1.4, 3.2), Kit.shade(leaf, rng:NextNumber(-0.1, 0.12)))
	end)
	s.scatter(46, 2, 0.1, 0.93, function(p)
		Kit.bush(d, p, rng:NextNumber(1, 2.4), Kit.shade(leaf, rng:NextNumber(-0.12, 0.1)), if rng:NextNumber() < 0.3 then rgb(226, 92, 96) else nil)
	end)
	s.scatter(20, 3, 0.1, 0.8, function(p)
		Kit.mushroom(d, p, rng:NextNumber(0.8, 1.7), if rng:NextNumber() < 0.7 then rgb(206, 58, 44) else rgb(150, 240, 190), rng:NextNumber() < 0.3)
	end)
	s.scatter(20, 5, 0.2, 0.9, function(p)
		Kit.boulder(d, p, rng:NextNumber(1, 2.8), rock, leaf)
	end)
	s.scatter(12, 9, 0.2, 0.85, function(p)
		local a = rng:NextNumber(0, 6.28)
		local out = V(math.cos(a), 0, math.sin(a)) * rng:NextNumber(5, 8)
		Kit.limb(d, "FallenLog", p - out + V(0, 1.7, 0), p + out + V(0, 1.7, 0), rng:NextNumber(2.4, 3.4), bark, M.Wood)
	end)
	s.scatter(70, 2, 0.1, 0.94, function(p)
		Wonders.tallGrass(d, p, rng:NextNumber(1.2, 2.4), rgb(112, 150, 62))
	end)
end

STYLE.Selva = function(s: Site)
	local d, land = s.deco, s.land
	local mossy, leaf = rgb(136, 146, 116), rgb(60, 138, 62)
	local front = math.atan2(land.Z - 40 * K, land.X)
	SeaProps.stepPyramid(d, s.face(0, 40 * K, math.cos(front) * 100, 40 * K + math.sin(front) * 100), 44, 6, 46, mossy, M.Cobblestone, rgb(90, 255, 170))
	Kit.ancientTree(d, s.at(-80 * K, 200 * K), leaf)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		Kit.column(d, s.at(math.cos(a) * 62, 40 * K + math.sin(a) * 62), if i % 3 == 0 then 9 else 16, mossy, rgb(96, 116, 84), i % 3 == 0)
	end
	for side = -1, 1, 2 do
		Wonders.foxGuardian(d, s.face(land.X + side * 20, land.Z + 24, land.X, land.Z - 60), 1.3, rgb(110, 240, 160))
	end
	Props.camp(d, s.face(land.X + 34, land.Z - 6, land.X, land.Z), rgb(92, 120, 74))
	for i, p in ipairs({ { 150, 180 }, { 196, 120 }, { -190, 130 } }) do -- aldeia nas árvores
		Props.treehouse(d, s.face(p[1] * K, p[2] * K, 0, 40 * K), leaf, if i == 2 then rgb(92, 110, 66) else rgb(120, 84, 56))
		s.reserve(p[1] * K, p[2] * K, 20)
	end
	for i, p in ipairs({ { -210, -120 }, { 40, 262 } }) do -- pirâmides menores, tomadas pela mata
		SeaProps.stepPyramid(d, s.face(p[1] * K, p[2] * K, 0, 40 * K), 24, 4 + i % 2, 26, Kit.shade(mossy, -0.06), M.Cobblestone, rgb(90, 255, 170))
		s.reserve(p[1] * K, p[2] * K, 40)
	end
	s.scatter(64, 10, 0.25, 0.9, function(p)
		Kit.tree(d, p, rng:NextNumber(1.5, 2.6), Kit.shade(leaf, rng:NextNumber(-0.12, 0.14)), rgb(96, 70, 50))
	end)
	s.scatter(26, 7, 0.7, 0.94, function(p)
		SeaProps.palm(d, p, rng:NextNumber(1, 1.5))
	end)
	s.scatter(30, 6, 0.2, 0.85, function(p)
		Kit.bamboo(d, p)
	end)
	s.scatter(50, 3, 0.1, 0.88, function(p)
		Props.fern(d, p, rng:NextNumber(1.4, 2.6), Kit.shade(leaf, rng:NextNumber(-0.1, 0.12)))
	end)
	s.scatter(22, 4, 0.2, 0.9, function(p)
		Kit.boulder(d, p, rng:NextNumber(1, 2.4), rgb(116, 118, 106), leaf)
	end)
	Kit.motes(d, s.at(0, 40 * K) + V(0, 14, 0), V(260, 26, 260), rgb(170, 255, 140), 16, 0.1)
end

STYLE.Arena = function(s: Site)
	local d, land = s.deco, s.land
	local toLand = math.atan2(land.Z + 60 * K, land.X + 40 * K)
	SeaProps.colosseum(d, CF(s.at(-40 * K, -60 * K)) * CFrame.Angles(0, -toLand, 0), 68)
	for i = 0, 3 do -- avenida de estátuas até a entrada
		for side = -1, 1, 2 do
			local t = 0.2 + i * 0.2
			local x, z = land.X + (-40 * K - land.X) * t, land.Z + (-60 * K - land.Z) * t
			local px, pz = x - math.sin(toLand) * side * 13, z + math.cos(toLand) * side * 13
			if (px + 40 * K) ^ 2 + (pz + 60 * K) ^ 2 > 80 ^ 2 then
				Kit.column(d, s.at(px, pz), 13, rgb(232, 220, 196), rgb(200, 160, 80), i == 2 and side == 1)
				Kit.brazier(d, s.at(px + math.cos(toLand) * 7, pz + math.sin(toLand) * 7))
			end
		end
	end
	Props.weaponRack(d, s.face(land.X + 30, land.Z - 14, land.X, land.Z))
	Kit.stall(d, s.face(land.X - 32, land.Z + 14, land.X, land.Z), rgb(176, 44, 46))
	Props.swordMonument(d, s.face(130 * K, -120 * K, 60, -60), rgb(255, 180, 70))
	s.reserve(130 * K, -120 * K, 14)
	for i = 0, 4 do -- alojamento dos gladiadores e alvos de treino
		local a = math.rad(-8 + i * 17)
		local x, z = -40 * K + math.cos(a) * 176, -60 * K + math.sin(a) * 176
		Kit.house(d, s.face(x, z, -40 * K, -60 * K), { w = 20, d = 14, floors = 1, wall = rgb(236, 224, 198), roof = rgb(186, 84, 56), trim = rgb(200, 160, 80), cloth = rgb(176, 44, 46) })
		s.reserve(x, z, 17)
		local tx, tz = -40 * K + math.cos(a + 0.15) * 140, -60 * K + math.sin(a + 0.15) * 140
		Props.target(d, s.face(tx, tz, x, z))
		s.reserve(tx, tz, 5)
	end
	s.scatter(44, 8, 0.35, 0.9, function(p)
		Kit.tree(d, p, rng:NextNumber(1.1, 1.7), if rng:NextNumber() < 0.5 then rgb(120, 170, 76) else rgb(224, 170, 70), rgb(116, 84, 60))
	end)
	s.scatter(18, 4, 0.3, 0.92, function(p)
		Kit.boulder(d, p, rng:NextNumber(0.9, 2), rgb(206, 194, 170), nil)
	end)
	s.scatter(40, 3, 0.3, 0.88, function(p)
		Kit.flowers(d, p, if rng:NextNumber() < 0.5 then rgb(255, 210, 90) else rgb(240, 90, 80))
	end)
end

STYLE.Dunas = function(s: Site)
	local d, land = s.deco, s.land
	local sand = rgb(226, 182, 118)
	SeaProps.stepPyramid(d, s.face(-130 * K, 40 * K, 200 * K, 0), 72, 9, 82, sand, M.Sandstone, rgb(255, 190, 70))
	for side = -1, 1, 2 do
		Kit.obelisk(d, s.at(-130 * K + 116, 40 * K - 14 + side * 34), rgb(80, 220, 230))
		SeaProps.stepPyramid(d, s.face(-190 * K, (40 + side * 175) * K, 200 * K, (40 + side * 175) * K), 28, 5, 32, Kit.shade(sand, -0.05), M.Sandstone, rgb(80, 220, 230))
		s.reserve(-190 * K, (40 + side * 175) * K, 46)
	end
	-- oásis
	local pool = Kit.disc(d, "OasisWater", 0.3, 50, CF(s.at(100 * K, 170 * K) + V(0, 0.3, 0)), SeaConfig.Pond, M.SmoothPlastic)
	pool.Reflectance = 0.25
	for i = 0, 13 do
		local a = i / 14 * math.pi * 2
		local p = s.at(100 * K + math.cos(a) * 30, 170 * K + math.sin(a) * 30)
		if i % 2 == 0 then
			SeaProps.palm(d, p, rng:NextNumber(1, 1.4))
		else
			Kit.bush(d, p, 1.2, rgb(96, 164, 78), rgb(255, 150, 190))
		end
	end
	for i, c in ipairs({ rgb(196, 84, 52), rgb(60, 116, 150), rgb(206, 156, 60) }) do
		Kit.stall(d, s.face(land.X - 30 + i * 4, land.Z - 44 + i * 22, land.X + 20, land.Z), c)
	end
	Props.camp(d, s.face(land.X + 10, land.Z + 36, land.X, land.Z), rgb(196, 120, 60))
	SeaProps.rockArch(d, CF(s.at(230 * K, -230 * K)) * CFrame.Angles(0, 1, 0), 2.2, rgb(206, 142, 92))
	s.reserve(230 * K, -230 * K, 54)
	for i = 0, 6 do -- cidade de barro em volta do oásis
		local a = i / 7 * math.pi * 1.5 + 0.3
		local x, z = 100 * K + math.cos(a) * 66, 170 * K + math.sin(a) * 66
		local h = 10 + (i % 3) * 5
		local cf = s.face(x, z, 100 * K, 170 * K)
		Kit.block(d, "ClayHouse", V(17, h + 6, 15), cf * CF(0, h / 2 - 3, 0), Kit.shade(sand, (i % 3) * 0.05 - 0.04), M.Sandstone)
		Kit.block(d, "ClayRim", V(18.4, 1.4, 16.4), cf * CF(0, h + 0.4, 0), Kit.shade(sand, -0.14), M.Sandstone)
		Kit.block(d, "ClayDoor", V(4.4, 7, 0.6), cf * CF(0, 3.4, -7.5), rgb(92, 60, 44), M.WoodPlanks)
		Kit.block(d, "ClayAwning", V(7.5, 0.4, 4.5), cf * CF(0, 8, -9.4) * CFrame.Angles(-0.28, 0, 0), ({ rgb(196, 84, 52), rgb(60, 116, 150), rgb(206, 156, 60) })[i % 3 + 1], M.Fabric)
		s.reserve(x, z, 14)
	end
	s.scatter(60, 5, 0.25, 0.92, function(p)
		SeaProps.cactus(d, p, rng:NextNumber(0.8, 1.6))
	end)
	s.scatter(34, 5, 0.2, 0.94, function(p)
		Kit.boulder(d, p, rng:NextNumber(1, 2.8), rgb(206, 148, 96), nil)
	end)
	s.scatter(16, 7, 0.82, 0.95, function(p)
		SeaProps.palm(d, p, rng:NextNumber(1, 1.4))
	end)
end

STYLE.Neve = function(s: Site)
	local d, land = s.deco, s.land
	local snow, ice = rgb(236, 242, 255), rgb(140, 214, 255)
	for i, p in ipairs({ { -36, -8, 0.4 }, { 34, 4, -0.4 }, { -6, -40, 0 } }) do
		Kit.house(d, s.face(land.X + p[1], land.Z + p[2], land.X, land.Z + 12), { w = 18, d = 14, floors = if i == 3 then 2 else 1, wall = rgb(150, 112, 82), roof = snow, trim = rgb(226, 234, 250), cloth = rgb(52, 92, 150) })
		s.reserve(land.X + p[1], land.Z + p[2], 17)
	end
	local lake = Kit.disc(d, "FrozenLake", 0.3, 66, CF(s.at(90 * K, 230 * K) + V(0, 0.3, 0)), rgb(176, 226, 250), M.Ice)
	lake.Reflectance = 0.2
	Kit.pagoda(d, s.face(-120 * K, 200 * K, 0, 260 * K), 4, 10, rgb(232, 232, 244), rgb(70, 92, 140), snow, rgb(206, 220, 244), rgb(255, 206, 130))
	s.reserve(-120 * K, 200 * K, 24)
	for i = 0, 6 do -- coroa de gelo em volta do pico
		local a = i / 7 * math.pi * 2
		Kit.crystal(d, s.at(40 * K + math.cos(a) * 150 * K, -110 * K + math.sin(a) * 150 * K), ice, 4)
	end
	Props.camp(d, s.face(190 * K, 160 * K, 150 * K, 130 * K), rgb(70, 110, 160))
	s.reserve(190 * K, 160 * K, 18)
	s.scatter(96, 8, 0.4, 0.92, function(p)
		SeaProps.snowPine(d, p, rng:NextNumber(1.3, 2.4), if rng:NextNumber() < 0.5 then rgb(66, 128, 118) else rgb(84, 146, 128))
	end)
	s.scatter(24, 5, 0.35, 0.95, function(p)
		Kit.crystal(d, p, ice, rng:NextNumber(0.9, 2))
	end)
	s.scatter(30, 5, 0.3, 0.95, function(p)
		Kit.boulder(d, p, rng:NextNumber(1, 2.6), rgb(170, 178, 196), snow)
	end)
	Kit.motes(d, s.at(0, 120) + V(0, 40, 0), V(500, 10, 400), rgb(255, 255, 255), 60, -3)
end

STYLE.Forte = function(s: Site)
	local d, land, isle = s.deco, s.land, s.isle
	local wall, navy, gold = rgb(222, 222, 228), rgb(44, 70, 124), rgb(236, 186, 70)
	local cx, cz, h = 55 * K, 45 * K, 84
	local base = s.at(cx, cz)
	-- a frente da muralha olha para o cais
	local turn = CF(base) * CFrame.Angles(0, -math.atan2(land.Z - cz, land.X - cx) - math.rad(90), 0)
	local function spot(x: number, z: number): Vector3
		return (turn * CF(x, 0, z)).Position
	end
	for k = 0, 3 do
		local side = turn * CFrame.Angles(0, k * math.pi / 2, 0)
		local a, b = (side * CF(-h, 0, -h)).Position, (side * CF(h, 0, -h)).Position
		if k == 0 then -- portão
			local gapA, gapB = (side * CF(-15, 0, -h)).Position, (side * CF(15, 0, -h)).Position
			Kit.wall(d, a, gapA, 20, wall, navy)
			Kit.wall(d, gapB, b, 20, wall, navy)
			Kit.block(d, "GateBeam", V(38, 5, 6), side * CF(0, 22, -h), wall, M.Limestone)
			Kit.block(d, "GateCrest", V(12, 6, 6.6), side * CF(0, 27, -h), navy, M.Limestone)
		else
			Kit.wall(d, a, b, 20, wall, navy)
		end
		Props.guardTower(d, CFrame.lookAt(a, base), wall, navy, rgb(255, 214, 130))
		for i = -1, 1, 2 do
			Kit.banner(d, side * CF(i * 24, 0, -h - 6), navy, gold)
			if k > 0 then
				SeaProps.cannon(d, side * CF(i * 44, 0, -h - 10))
			end
		end
	end
	Kit.castle(d, CFrame.lookAt(spot(0, 44), spot(0, 0)), wall, navy, rgb(255, 206, 120))
	Kit.disc(d, "ParadeRing", 0.6, 66, CF(s.at(35 * K, 25 * K)), gold, M.Metal)
	Kit.disc(d, "ParadeGround", 0.7, 62, CF(s.at(35 * K, 25 * K)), rgb(196, 200, 212), M.Marble)
	for i = 0, 3 do
		Kit.house(d, CFrame.lookAt(spot(if i % 2 == 0 then -64 else 64, -44 + (i // 2) * 44), spot(0, -44 + (i // 2) * 44)), { w = 20, d = 13, floors = 1, wall = wall, roof = navy, trim = gold, cloth = navy })
	end
	s.reserve(cx, cz, h * 1.45)
	for i = 0, 5 do -- vila dos marinheiros do lado de fora
		local a = math.atan2(land.Z - cz, land.X - cx) + math.pi + (i - 2.5) * 0.3
		local x, z = cx + math.cos(a) * 158, cz + math.sin(a) * 158
		Kit.house(d, s.face(x, z, cx, cz), { w = 18, d = 13, floors = 1 + i % 2, wall = wall, roof = navy, trim = gold, cloth = navy })
		s.reserve(x, z, 16)
	end
	local a = math.rad(isle.Dock + 34)
	local r = SeaTerrain.shore(isle, a) - 34
	SeaProps.lighthouse(d, s.at(math.cos(a) * r, math.sin(a) * r))
	s.reserve(math.cos(a) * r, math.sin(a) * r, 16)
	for i = 0, 5 do
		Props.crate(d, CF(s.at(land.X + 30 - (i % 3) * 4, land.Z - 26 - (i // 3) * 5)) * CFrame.Angles(0, i * 0.7, 0), 1.4)
		Props.barrel(d, CF(s.at(land.X - 30 - (i % 3) * 3.4, land.Z + 24 + (i // 3) * 4)), 1.1)
	end
	s.scatter(34, 7, 0.55, 0.92, function(p)
		SeaProps.palm(d, p, rng:NextNumber(1, 1.5))
	end)
	s.scatter(24, 8, 0.6, 0.88, function(p)
		Kit.tree(d, p, rng:NextNumber(1.1, 1.6), rgb(96, 168, 84), rgb(110, 80, 58))
	end)
	s.scatter(22, 4, 0.55, 0.94, function(p)
		Kit.boulder(d, p, rng:NextNumber(1, 2.2), rgb(150, 150, 160), rgb(110, 170, 92))
	end)
end

STYLE.Ceu = function(s: Site)
	local d, isle, land = s.deco, s.isle, s.land
	local c = isle.Center
	local marble, gold, pink = rgb(246, 242, 234), rgb(236, 196, 96), rgb(255, 176, 212)
	-- base no mar: pedras e o elevador de luz
	local down = V(c.X, SeaTerrain.height(isle, 0, 0), c.Z)
	local up = s.at(land.X, land.Z)
	local glow = rgb(150, 220, 255)
	SeaProps.lift(d, down, up + V(-math.cos(math.rad(isle.Dock)) * 24, 4, -math.sin(math.rad(isle.Dock)) * 24), glow, up.Y - down.Y - 40)
	SeaProps.lift(d, up, down + V(math.cos(math.rad(isle.Dock)) * 26, 4, math.sin(math.rad(isle.Dock)) * 26), glow, 40)
	s.reserve(land.X, land.Z, 34)
	for i = 0, 9 do
		local a = i * 0.7 + 1.4
		local r = (40 + (i % 3) * 26) * K
		local x, z = math.cos(a) * r, math.sin(a) * r
		Kit.crystal(d, V(c.X + x, SeaTerrain.height(isle, x, z) - 0.5, c.Z + z), glow, 1.6 + i % 3 * 0.7)
	end
	-- em cima: palácio, colunata e jardins
	Kit.pagoda(d, s.face(10 * K, -90 * K, land.X, land.Z), 6, 16, marble, gold, rgb(120, 170, 226), gold, rgb(255, 226, 160))
	Wonders.halo(d, CF(s.at(10 * K, -90 * K - 50) + V(0, 62, 0)), 52, rgb(255, 230, 160))
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		Kit.column(d, s.at(10 * K + math.cos(a) * 42, -90 * K + math.sin(a) * 42), 20, marble, gold, i == 5)
	end
	s.reserve(10 * K, -90 * K, 48)
	Wonders.greatSakura(d, s.at(-60 * K, 140 * K) - V(0, 1, 0), 2.2, rgb(120, 190, 100), rgb(150, 144, 156), pink)
	s.reserve(-60 * K, 140 * K, 40)
	Kit.pond(d, s.at(120 * K, 90 * K) + V(0, 0.4, 0), 14, V(1, 0, 0), 18)
	s.reserve(120 * K, 90 * K, 22)
	for i, p in ipairs({ { -150, -90 }, { 160, 10 }, { -170, 50 } }) do -- pagodes menores com lampiões
		Kit.pagoda(d, s.face(p[1] * K, p[2] * K, 0, 0), 3, 9, marble, gold, if i == 2 then pink else rgb(120, 170, 226), gold, rgb(255, 226, 160))
		s.reserve(p[1] * K, p[2] * K, 22)
	end
	s.scatter(38, 8, 0.2, 0.86, function(p)
		Kit.tree(d, p, rng:NextNumber(1.1, 1.8), if rng:NextNumber() < 0.55 then pink else rgb(255, 236, 200), rgb(196, 170, 160), pink)
	end)
	s.scatter(50, 3, 0.1, 0.9, function(p)
		Kit.flowers(d, p, if rng:NextNumber() < 0.5 then rgb(255, 240, 170) else rgb(190, 200, 255))
	end)
	s.scatter(18, 4, 0.2, 0.9, function(p)
		Kit.crystal(d, p, rgb(255, 220, 140), rng:NextNumber(0.8, 1.5))
	end)
	for i = 1, 8 do -- colchão de nuvens embaixo da ilha que flutua
		local a = i / 8 * math.pi * 2
		Wonders.vapor(d, V(c.X + math.cos(a) * 300 * K, WATER + 130 + (i % 4) * 16, c.Z + math.sin(a) * 300 * K), 70, rgb(252, 250, 252), 0.5, 18, V(1, 1.4, 0.4))
	end
end

-- ALDEIA DAS MIL FOLHAS: portão, avenida com feira e lámen, praça com fonte, torre do conselho aos pés do paredão com quatro
-- rostos de pedra, cachoeiras, mirante no alto, mata fechada e a clareira sagrada da raposa. Medidas em studs (já no tamanho final).
STYLE.Folhas = function(s: Site)
	local d, isle, land = s.deco, s.isle, s.land
	local red, green, leaf = rgb(170, 62, 50), rgb(66, 116, 82), rgb(92, 158, 70)
	local stone, dirt, cream = rgb(158, 150, 138), rgb(146, 116, 84), rgb(238, 224, 196)
	local cliff = isle.Cliff :: any
	local function path(points: { Vector2 }, width: number)
		Village.path(d, points, width, stone, s.at)
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			for t = 0, math.floor((b - a).Magnitude / 18) do
				local p = a + (b - a).Unit * t * 18
				s.reserve(p.X, p.Y, width / 2 + 5)
			end
		end
	end
	local v2 = Vector2.new
	-- entrada e avenida principal
	local gateZ = land.Z + 62
	Village.gate(d, s.face(0, gateZ, 0, land.Z - 100), green, rgb(92, 150, 74))
	for _, x in ipairs({ -36, 0, 36 }) do
		s.reserve(x, gateZ, 20)
	end
	path({ v2(0, land.Z + 14), v2(0, gateZ), v2(0, -146) }, 14)
	path({ v2(0, -60), v2(0, 30) }, 14)
	-- praça com fonte
	for ring = 1, 3 do
		local r = 17 + ring * 7
		local points = {}
		for i = 0, 14 do
			local a = i / 14 * math.pi * 2
			table.insert(points, v2(math.cos(a) * r, -103 + math.sin(a) * r))
		end
		Village.path(d, points, 6, Kit.shade(stone, ring % 2 * 0.06), s.at)
	end
	Village.fountain(d, s.at(0, -103), 1.55)
	s.reserve(0, -103, 48)
	for i = 0, 5 do
		local a = math.rad(30 + i * 60)
		Props.bench(d, s.face(math.cos(a) * 25, -103 + math.sin(a) * 25, 0, -103))
		Kit.stoneLantern(d, s.at(math.cos(a + 0.32) * 41, -103 + math.sin(a + 0.32) * 41), rgb(255, 196, 120), stone)
	end
	-- casas de telhado vermelho e verde: duas fileiras de cada lado da avenida
	local function home(x: number, z: number, tx: number, tz: number, i: number, rich: boolean)
		local roof = if i % 2 == 0 then red else green
		local w = 17 + i % 3 * 2
		s.reserve(x, z, 20)
		if not rich then
			Village.cottage(d, s.face(x, z, tx, tz), w, 13, if i % 3 == 0 then rgb(220, 194, 152) else cream, Kit.shade(roof, (i % 3 - 1) * 0.07))
			return
		end
		Kit.house(d, s.face(x, z, tx, tz), { w = w, d = 14, floors = if i % 3 == 1 then 2 else 1, wall = if i % 4 == 0 then rgb(226, 200, 158) else cream, roof = Kit.shade(roof, (i % 3 - 1) * 0.07), trim = rgb(222, 208, 180), cloth = roof })
	end
	local n = 0
	for i = 0, 5 do
		local z = gateZ + 40 + i * 36
		if z < -150 then
			for side = -1, 1, 2 do
				n += 1
				home(side * 47, z, 0, z, n, i % 3 == 0)
				if i % 2 == 0 then
					n += 1
					home(side * 92, z + 14, side * 60, z + 14, n, false)
				end
			end
		end
	end
	for i, p in ipairs({ { -78, -112 }, { 78, -112 }, { -72, -66 }, { 72, -66 }, { -98, -20 }, { 98, -20 } }) do -- em volta da praça
		home(p[1], p[2], 0, -103, i + n, i == 3 or i == 4)
	end
	for i, p in ipairs({ { -134, -122 }, { 136, -124 }, { -140, -44 }, { 138, -36 }, { -112, 22 }, { 116, 24 }, { -166, -156 }, { 170, -160 } }) do -- bairro em volta
		home(p[1], p[2], 0, -60, i, false)
	end
	for i, p in ipairs({ { -26, -152 }, { 28, -156 }, { -52, -84 }, { 54, -46 }, { -28, 2 }, { 30, -8 }, { -76, 52 }, { 78, 56 }, { -104, -66 }, { 104, -92 }, { -70, -206 }, { 70, -258 } }) do -- árvores de sombra dentro da aldeia
		Village.leafTree(d, s.at(p[1], p[2]), 1 + i % 3 * 0.16, Kit.shade(leaf, i % 4 * 0.06 - 0.1))
		s.reserve(p[1], p[2], 7)
		Kit.bush(d, s.at(p[1] + 7, p[2] + 4), 1.1, Kit.shade(leaf, 0.05), if i % 2 == 0 then rgb(236, 212, 150) else rgb(232, 170, 170))
	end
	-- feira: lámen, frutas, barris e caixotes na beira da avenida
	for i, p in ipairs({ { -22, -196, 0 }, { 23, -232, 1 }, { -22, -304, 1 } }) do
		Village.ramen(d, s.face(p[1], p[2], 0, p[2]), if p[3] == 0 then red else green, function(board)
			SeaProps.sign(board, if i == 1 then "LÁMEN DA HANAE" elseif i == 2 then "CASA DO CALDO" else "TIGELA CHEIA", rgb(120, 40, 34), 2, 120)
		end)
		s.reserve(p[1], p[2], 10)
	end
	for i, p in ipairs({ { 21, -178 }, { -21, -250 }, { 21, -286 }, { -21, -340 }, { 21, -340 } }) do
		Kit.stall(d, s.face(p[1], p[2], 0, p[2]), if i % 2 == 0 then green else red)
		s.reserve(p[1], p[2], 9)
		local side = if p[1] < 0 then -1 else 1
		for k = 0, 2 do
			Props.barrel(d, CF(s.at(p[1] + side * (3 + k % 2 * 3), p[2] + 9 + k * 1.6)), 0.9 + k * 0.1)
			Props.crate(d, CF(s.at(p[1] + side * (2 + k * 2.6), p[2] - 9)) * CFrame.Angles(0, k * 0.6, 0), 1.1)
		end
	end
	for i = 0, 3 do
		local z = -170 - i * 54
		Props.lanternString(d, s.at(-13, z), s.at(13, z), 15, { rgb(255, 170, 96), rgb(255, 206, 140) })
		for side = -1, 1, 2 do
			Kit.banner(d, s.face(side * 12, z - 26, side * 12, z - 80), if (i + side) % 2 == 0 then red else green, cream)
		end
	end
	Props.well(d, s.face(-46, -146, 0, -103), rgb(104, 74, 54))
	s.reserve(-46, -146, 7)
	Props.noticeBoard(d, s.face(40, -146, 0, -120), red)
	s.reserve(40, -146, 6)
	for i, p in ipairs({ { -126, -170 } }) do
		Props.garden(d, s.face(p[1], p[2], 0, p[2]))
		s.reserve(p[1], p[2], 12)
	end
	-- torre do conselho, com campo de treino do lado
	Village.council(d, s.face(0, 62, 0, -100), rgb(186, 74, 54), rgb(150, 50, 42))
	s.reserve(0, 62, 34)
	for i = 0, 2 do
		Kit.dummy(d, s.face(-56 + i * 9, 26, -56 + i * 9, -40))
		Props.target(d, s.face(52 + i * 9, 28, 52 + i * 9, -40))
	end
	s.reserve(-48, 26, 16)
	s.reserve(60, 28, 16)
	-- paredão: rostos (o GuardiansClient põe a malha; aqui fica o corpo que segura quem encosta) e cachoeiras
	local c = isle.Center
	for i, face in ipairs(SeaConfig.Faces) do
		local solid = Kit.block(d, "StoneFace", V(17, 30, 14) * face.Scale, CF(c.X + face.X, WATER + face.Y, c.Z + cliff.Z + 2), stone, M.Rock)
		solid.Transparency = 1
		solid.CastShadow = false
		solid:SetAttribute("Face", i)
		Kit.stoneLantern(d, s.at(face.X, cliff.Z - 26), rgb(255, 196, 120), stone)
		s.reserve(face.X, cliff.Z - 14, 24)
	end
	for side = -1, 1, 2 do
		local x = side * 138
		local top = s.at(x, cliff.Z + 25)
		Kit.pond(d, s.at(x, cliff.Z - 28), 17, V(0, 0, -1), 34, true)
		Village.falls(d, V(top.X, top.Y - 0.5, c.Z + cliff.Z - 6), s.at(x, cliff.Z - 18), V(0, 0, -1), 15)
		s.reserve(x, cliff.Z - 26, 26)
		for k = -1, 1, 2 do
			Village.vines(d, V(c.X + x + k * 21, WATER + 96, c.Z + cliff.Z - 5), V(0, 0, -1), 18, 38, rgb(78, 134, 62))
		end
	end
	for i, x in ipairs({ -54, 0, 54 }) do
		Village.vines(d, V(c.X + x, WATER + 101, c.Z + cliff.Z - 5), V(0, 0, -1), 13, 30 + i % 2 * 12, rgb(78, 134, 62))
	end
	-- muralha que fecha a aldeia: cipós e estandartes compridos na face de dentro
	local wall = SeaConfig.Wall
	for i = 0, 33 do
		local a = i / 34 * math.pi * 2
		local cos, sin = math.cos(a), math.sin(a)
		local x = wall.A * math.sign(cos) * math.abs(cos) ^ (2 / wall.Power)
		local z = wall.Z + (if sin < 0 then wall.Front else wall.Back) * math.sign(sin) * math.abs(sin) ^ (2 / wall.Power)
		local out = V(x, 0, z - wall.Z).Unit
		local function high(d: number): boolean
			return SeaTerrain.ground(isle, x + out.X * d, z + out.Z * d) > WATER + 70
		end
		if z < cliff.Z - 20 and high(18) then
			local inside = V(c.X + x, WATER + 70, c.Z + z) - out * 5
			if i % 3 == 0 then
				local cloth = CFrame.lookAt(inside - V(0, 19, 0), inside - V(0, 19, 0) - out)
				local tint = if i % 2 == 0 then red else green
				Kit.ghost(Kit.block(d, "WallBanner", V(11, 36, 0.4), cloth, tint, M.Fabric))
				Kit.ghost(Kit.block(d, "WallBannerRod", V(13, 1, 1), cloth * CF(0, 18.4, 0), rgb(96, 66, 46), M.Wood))
				Kit.ghost(Kit.disc(d, "WallBannerCrest", 0.3, 7, cloth * CF(0, 5, -0.3) * CFrame.Angles(math.rad(90), 0, 0), cream, M.Fabric))
			else
				Village.vines(d, inside + V(0, 1, 0), -out, 17, 26 + i % 4 * 6, rgb(78, 134, 62))
			end
		end
	end
	-- mirante no alto e trilha que sobe por trás do paredão
	local topZ = cliff.Z + 44
	Village.lookout(d, s.face(0, topZ - 12, 0, -100), 96, red)
	Kit.torii(d, s.face(0, topZ + 26, 0, topZ - 60), rgb(178, 66, 50))
	s.reserve(0, topZ, 54)
	path({ v2(-44, -90), v2(-150, -84), v2(-285, -74), v2(-290, 60), v2(-272, 190), v2(-196, 300), v2(-96, 356), v2(-20, 300), v2(0, topZ + 30) }, 7)
	-- clareira sagrada da raposa: árvores gigantes em roda, pedras quebradas, torii e chão queimado
	local bx, bz = 268 * K, 30 * K
	path({ v2(44, -90), v2(150, -76), v2(bx - 138, bz - 53), v2(bx - 96, bz - 36) }, 8)
	Kit.torii(d, s.face(bx - 140, bz - 54, bx, bz), rgb(150, 52, 44))
	s.reserve(bx, bz, 128)
	Kit.ghost(Kit.disc(d, "BurntGround", 0.24, 170, CF(s.at(bx, bz) - V(0, 0.05, 0)), Kit.shade(dirt, -0.3), M.Ground))
	Kit.ghost(Kit.disc(d, "BurntGround", 0.3, 92, CF(s.at(bx, bz) - V(0, 0.05, 0)), Kit.shade(dirt, -0.5), M.Ground))
	for i = 0, 27 do -- beirada da cratera
		local a = i / 28 * math.pi * 2
		Kit.ghost(Kit.blob(d, "CraterRim", V(15, 3 + i % 3, 8), s.face(bx + math.cos(a) * 88, bz + math.sin(a) * 88, bx, bz) * CF(0, -0.6, 0), Kit.shade(dirt, -0.2 + i % 3 * 0.06), M.Ground))
	end
	for i = 0, 12 do
		local a = math.rad(196 + 24) + i / 13 * math.rad(312) -- abertura virada para a aldeia
		Village.giantTree(d, s.at(bx + math.cos(a) * 146, bz + math.sin(a) * 146), 0.86 + i % 3 * 0.08, Kit.shade(rgb(84, 140, 66), i % 3 * 0.05 - 0.05))
		s.reserve(bx + math.cos(a) * 146, bz + math.sin(a) * 146, 17)
		if i % 2 == 0 then
			local b = a + 0.17
			Village.brokenStone(d, s.face(bx + math.cos(b) * 118, bz + math.sin(b) * 118, bx, bz), 1.1 + i % 3 * 0.2)
		end
	end
	for side = -1, 1, 2 do
		Wonders.foxGuardian(d, s.face(bx - 116, bz - 44 + side * 19, bx - 200, bz - 77 + side * 19), 1.5, rgb(255, 150, 70))
		Kit.brazier(d, s.at(bx - 98, bz - 36 + side * 30))
	end
	Kit.motes(d, s.at(bx, bz) + V(0, 14, 0), V(180, 20, 180), rgb(255, 160, 80), 20, 1.5)
	-- acampamentos dos ninjas errantes
	for _, camp in ipairs(isle.Camps) do
		if camp.Enemy == "NinjaErrante" then
			Props.camp(d, s.face(camp.X, camp.Z, 0, camp.Z), rgb(74, 92, 78))
		end
	end
	-- folhas caindo na avenida, na praça e na clareira
	Village.fallingLeaves(d, s.at(0, -103) + V(0, 44, 0), V(130, 2, 110), rgb(126, 176, 74), 9)
	Village.fallingLeaves(d, s.at(0, -270) + V(0, 40, 0), V(110, 2, 170), rgb(150, 184, 82), 8)
	Village.fallingLeaves(d, s.at(bx, bz) + V(0, 48, 0), V(230, 2, 230), rgb(214, 128, 58), 9)
	-- mata fechada em volta
	s.scatter(88, 8, 0.36, 0.93, function(p)
		Village.leafTree(d, p, rng:NextNumber(1.05, 1.75), Kit.shade(leaf, rng:NextNumber(-0.16, 0.12)))
	end)
	s.scatter(5, 7, 0.4, 0.88, function(p)
		Kit.bamboo(d, p)
	end)
	s.scatter(32, 3, 0.2, 0.92, function(p)
		Kit.bush(d, p, rng:NextNumber(1, 1.7), Kit.shade(leaf, rng:NextNumber(-0.1, 0.1)), if rng:NextNumber() < 0.3 then rgb(236, 212, 150) else nil)
	end)
	s.scatter(15, 3, 0.25, 0.92, function(p)
		Props.fern(d, p, rng:NextNumber(1.1, 1.8), rgb(74, 134, 62))
	end)
	s.scatter(40, 2, 0.1, 0.9, function(p)
		Wonders.tallGrass(d, p, rng:NextNumber(0.9, 1.4), rgb(112, 170, 78))
	end)
	s.scatter(16, 5, 0.4, 0.94, function(p)
		Kit.boulder(d, p, rng:NextNumber(1, 2.4), rgb(124, 114, 108), rgb(104, 136, 74))
	end)
end

STYLE.Magma = function(s: Site)
	local d, isle, land = s.deco, s.isle, s.land
	local rock, lava = rgb(74, 60, 66), rgb(255, 104, 40)
	local peak = isle.Peak :: any
	local rim = SeaTerrain.height(isle, peak.X, peak.Z)
	local pool = Kit.disc(d, "LavaLake", 5, peak.Crater * 1.9, CF(isle.Center.X + peak.X, rim - 1, isle.Center.Z + peak.Z), lava, M.Neon)
	Kit.pointLight(pool, lava, 60, 4)
	Kit.motes(d, V(isle.Center.X + peak.X, rim + 26, isle.Center.Z + peak.Z), V(70, 40, 70), rgb(255, 150, 60), 40, 8)
	Wonders.vapor(d, V(isle.Center.X + peak.X, rim + 20, isle.Center.Z + peak.Z), 44, rgb(74, 62, 68), 3, 14, V(9, 15, 4)) -- coluna de fumaça levada pelo vento
	-- forja
	Kit.house(d, s.face(-190 * K, -120 * K, land.X, land.Z), { w = 30, d = 18, floors = 2, wall = rgb(96, 78, 84), roof = rgb(120, 36, 34), trim = rgb(236, 150, 60), cloth = rgb(150, 34, 30) })
	for side = -1, 1, 2 do
		Kit.brazier(d, s.at(-190 * K + side * 22, -120 * K + 28))
		Props.weaponRack(d, s.face(land.X + side * 26, land.Z + 26, land.X, land.Z))
		Kit.obelisk(d, s.at(land.X + 34, land.Z + side * 26), lava)
	end
	for i, p in ipairs({ { -150, 90 }, { -170, 0 }, { 20, 290 }, { 60, -310 } }) do
		Props.lavaPool(d, s.at(p[1] * K, p[2] * K), 12 + i * 2)
		s.reserve(p[1] * K, p[2] * K, 24)
	end
	SeaProps.rockArch(d, CF(s.at(-20 * K, -335 * K)) * CFrame.Angles(0, 0.2, 0), 2, rock)
	s.scatter(48, 6, 0.3, 0.94, function(p) -- pilares de basalto
		for i = 0, 2 do
			local h = rng:NextNumber(5, 17)
			Kit.block(d, "BasaltColumn", V(3.4, h, 3.4), CF(p + V(math.cos(i * 2.1) * 2.4, h / 2 - 1, math.sin(i * 2.1) * 2.4)) * CFrame.Angles(0, i * 0.5, 0), Kit.shade(rock, i * 0.06 - 0.05), M.Basalt)
		end
	end)
	s.scatter(28, 5, 0.3, 0.92, function(p)
		Kit.crystal(d, p, rgb(255, 90, 50), rng:NextNumber(0.9, 2))
	end)
	s.scatter(26, 5, 0.4, 0.94, function(p)
		Kit.boulder(d, p, rng:NextNumber(1.2, 3), rock, nil)
	end)
	s.scatter(18, 7, 0.45, 0.88, function(p) -- árvores queimadas
		Kit.limb(d, "BurntTree", p, p + V(1, 13, 0), 1.6, rgb(44, 36, 38), M.Wood)
		Kit.limb(d, "BurntTree", p + V(0.6, 8, 0), p + V(6, 14, 2), 0.9, rgb(44, 36, 38), M.Wood)
		Kit.limb(d, "BurntTree", p + V(0.4, 6, 0), p + V(-4, 11, -2), 0.8, rgb(44, 36, 38), M.Wood)
	end)
end

--------------------------------------------------------------------------------
-- CAIS (com o barqueiro e quatro vagas para barcos)
--------------------------------------------------------------------------------
local PIER = 134 -- cabem quatro navios
local function dock(parent: Instance, id: string, name: string, start: Vector3, out: Vector3)
	local m = Instance.new("Model")
	m.Name = id
	local cf = CFrame.lookAt(start, start + out)
	SeaProps.pier(m, cf, PIER, WATER)
	-- barqueiro: placa com o botão de chamar o barco
	local post = Kit.block(m, "Boatman", V(1, 7, 1), cf * CF(5.6, 3.5, -PIER + 12), rgb(92, 62, 42), M.Wood)
	local board = Kit.block(m, "BoatBoard", V(6, 3.4, 0.5), cf * CF(5.6, 6.2, -PIER + 12), rgb(196, 150, 96), M.WoodPlanks)
	Kit.block(m, "BoardTrim", V(6.6, 0.5, 0.9), cf * CF(5.6, 8.1, -PIER + 12), rgb(190, 62, 52), M.Wood)
	SeaProps.sign(board, "Barcos", rgb(255, 226, 150), 3.6, 160)
	for i, boat in ipairs(BoatConfig.Boats) do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = boat.Id
		prompt.ActionText = "Chamar " .. boat.Name
		prompt.ObjectText = if boat.Length > 40 then "Navio pirata" else "Veleiro"
		prompt.KeyboardKeyCode = boat.Key
		prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton -- os dois botões aparecem juntos
		prompt.UIOffset = Vector2.new(0, (i - 1) * 84)
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.Parent = post
	end
	SeaProps.sign(Kit.ghost(Kit.block(m, "DockName", V(1, 1, 1), cf * CF(0, 12, -PIER), rgb(255, 255, 255), M.SmoothPlastic)), name, Color3.new(1, 1, 1), 0, 900)
	;(m:FindFirstChild("DockName") :: BasePart).Transparency = 1
	for i = 1, 4 do
		local side = if i % 2 == 0 then 1 else -1
		local berth = cf * CF(side * 17, 0, -PIER + (if i <= 2 then 14 else 66))
		m:SetAttribute("Berth" .. i, berth.Position * V(1, 0, 1) + V(0, WATER, 0))
	end
	m:SetAttribute("Out", out)
	m.Parent = parent
end

function SeaBuilder.docks(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Docks"
	for _, isle in ipairs(SeaConfig.Isles) do
		local a = math.rad(isle.Dock)
		local out = V(math.cos(a), 0, math.sin(a))
		dock(folder, isle.Id, isle.Name, V(isle.Center.X, WATER + 3.4, isle.Center.Z) + out * (SeaTerrain.shore(isle, a) - 34), out)
	end
	local islands = workspace:FindFirstChild("Islands")
	for _, spot in ipairs(SeaConfig.CliffDocks) do
		local info = GameConfig.getIsland(spot.Id)
		local island = islands and islands:FindFirstChild(spot.Id)
		local ground = island and island:FindFirstChild("Ground")
		if info and ground and ground:IsA("BasePart") then
			local a = math.rad(spot.Dock)
			local out = V(math.cos(a), 0, math.sin(a))
			local r = math.min(ground.Size.Y, ground.Size.Z) / 2
			local c = V(ground.Position.X, 0, ground.Position.Z)
			local edge = c + out * (r + 36) + V(0, 0.4, 0) -- a ponte passa por cima do penhasco
			local foot = c + out * (r + 88) + V(0, WATER + 3.4, 0)
			SeaProps.ramp(folder, c + out * (r - 8) + V(0, 0.4, 0), edge)
			SeaProps.ramp(folder, edge, foot)
			dock(folder, spot.Id, info.Name, foot - out, out)
		end
	end
	for _, spot in ipairs(TerraBuilder.Docks) do -- cais da terra grande: desce do alto da costa por uma rampa
		local out = V(spot.OutX, 0, spot.OutZ)
		local p = V(spot.X, 0, spot.Z)
		while Terras.inland(p.X, p.Z) > 36 do
			p += out * 2
		end
		local foot = p + out * 56 + V(0, WATER + 3.4, 0)
		SeaProps.ramp(folder, p - out * 6 + V(0, 0.2, 0), foot)
		dock(folder, spot.Id, Terras.place(spot.Id).Name, foot - out, out)
	end
	folder.Parent = parent
end

--------------------------------------------------------------------------------
-- UMA ILHA INTEIRA (menos o terreno)
--------------------------------------------------------------------------------
-- o que o mar deixa na areia, em volta da ilha toda (menos em frente ao cais)
local function beach(s: Site)
	local isle, d = s.isle, s.deco
	local count = math.min(76, math.floor(isle.Radius * 0.2))
	for i = 1, count do
		local a = (i + rng:NextNumber(-0.4, 0.4)) / count * math.pi * 2
		local off = a - math.rad(isle.Dock)
		if math.abs(math.atan2(math.sin(off), math.cos(off))) * isle.Radius > 26 then
			local kind = i % 7
			local reach = SeaTerrain.shore(isle, a) - (if kind == 3 then rng:NextNumber(26, 40) elseif kind == 6 then rng:NextNumber(15, 20) else rng:NextNumber(17, 34))
			local x, z = math.cos(a) * reach, math.sin(a) * reach
			local p = s.at(x, z)
			local ahead = s.at(x + 1, z) - s.at(x - 1, z)
			local side = s.at(x, z + 1) - s.at(x, z - 1)
			local cf = CFrame.fromMatrix(p, ahead.Unit, side:Cross(ahead).Unit) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) -- deitado na inclinação da areia
			if kind == 1 or kind == 5 then
				SeaProps.shell(d, cf, rng:NextNumber(0.9, 1.5))
			elseif kind == 2 then
				SeaProps.starfish(d, cf, rng:NextNumber(0.8, 1.3))
			elseif kind == 3 then
				SeaProps.driftwood(d, cf, rng:NextNumber(0.8, 1.5))
			elseif kind == 4 or kind == 0 then
				SeaProps.pebbles(d, cf, rgb(150, 140, 130))
			else
				SeaProps.weed(d, cf)
			end
		end
	end
end

function SeaBuilder.build(isle: Isle, parent: Instance)
	local model = Instance.new("Model")
	model.Name = isle.Id
	local deco = Instance.new("Folder")
	deco.Name = "Decoration"
	deco.Parent = model
	local site = siteOf(isle, deco)
	local land = site.land
	-- âncora do SceneryLod (peça invisível no centro)
	local ground = Kit.ghost(Kit.block(model, "Ground", V(1, 1, 1), CF(site.at(0, 0) - V(0, 6, 0)), rgb(255, 255, 255), M.SmoothPlastic))
	ground.Transparency = 1
	model:SetAttribute("LodRange", math.max(isle.Radius, if isle.Float then isle.Float.R else 0) + 190)
	-- chegada
	local spawnPart = Kit.ghost(Kit.block(model, "Spawn", V(8, 1, 8), CF(site.at(land.X, land.Z) + V(0, 0.5, 0)), rgb(255, 255, 255), M.SmoothPlastic))
	spawnPart.Transparency = 1
	site.reserve(land.X, land.Z, 40)
	if not isle.Float and isle.Style ~= "Wano" then
		Props.signpost(deco, site.face(land.X + 8, land.Z + 14, 0, 0))
		for i = 1, 5 do -- tochas do cais até a praça
			local a, d = math.rad(isle.Dock), SeaTerrain.shore(isle, math.rad(isle.Dock)) - 30 - i * 17
			for side = -1, 1, 2 do
				local x, z = math.cos(a) * d - math.sin(a) * side * 9, math.sin(a) * d + math.cos(a) * side * 9
				Kit.stoneLantern(deco, site.at(x, z), rgb(255, 196, 120), rgb(168, 160, 152))
				site.reserve(x, z, 8)
			end
		end
	end
	-- inimigos
	local spawns = Instance.new("Folder")
	spawns.Name = "EnemySpawns"
	spawns.Parent = model
	for _, camp in ipairs(isle.Camps) do
		site.reserve(camp.X, camp.Z, camp.R + 8)
		for i = 1, camp.Count do
			local a = i / camp.Count * math.pi * 2
			local r = if camp.Count == 1 then 0 else camp.R * 0.72
			local sp = Kit.ghost(Kit.block(spawns, camp.Enemy .. i, V(4, 1, 4), CF(site.at(camp.X + math.cos(a) * r, camp.Z + math.sin(a) * r) + V(0, 0.5, 0)), rgb(255, 255, 255), M.SmoothPlastic))
			sp.Transparency = 1
			sp.CastShadow = false
			sp:SetAttribute("EnemyId", camp.Enemy)
		end
	end
	for _, pad in ipairs(isle.Pads) do
		site.reserve(pad.X, pad.Z, pad.R)
	end
	STYLE[isle.Style](site)
	if isle.Style ~= "Neve" and isle.Style ~= "Magma" and isle.Style ~= "Wano" and not isle.Float then
		beach(site)
	end
	model.Parent = parent
end

return SeaBuilder
