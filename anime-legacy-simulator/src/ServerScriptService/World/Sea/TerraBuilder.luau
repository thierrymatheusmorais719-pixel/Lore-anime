--!strict
-- TerraBuilder (ModuleScript) — ServerScriptService > World > Sea > TerraBuilder
-- Constrói a terra grande da ilha inicial. A planta (onde fica cada região, as estradas e o relevo) está em Modules.Terras; aqui fica
-- o que cada região tem. As medidas de cada região são contadas do meio dela: x para leste, z para sul.
-- Cada região e cada quadra de mata é um modelo separado, para a tela (SceneryLod) só desenhar o que está em volta de você.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local World = ServerScriptService:WaitForChild("World")
local Terras = require(Modules:WaitForChild("Terras"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local Kit = require(World:WaitForChild("MapKit"))
local Props = require(World:WaitForChild("MapProps"))
local Village = require(World:WaitForChild("MapVillage"))
local Wonders = require(World:WaitForChild("MapWonders"))
local Districts = require(World:WaitForChild("MapDistricts"))
local SeaProps = require(script.Parent:WaitForChild("SeaProps"))
local Pecas = require(script.Parent:WaitForChild("TerraPecas"))

local TerraBuilder = {}
local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local rng, pi = Kit.rng, math.pi
local WATER = SeaConfig.Water

local CREAM, RED, BLUE, GREEN, GOLD = rgb(246, 234, 210), rgb(176, 66, 58), rgb(66, 92, 140), rgb(70, 120, 104), rgb(222, 180, 84)
local TRIM, VERMILION, STONE = rgb(236, 226, 206), rgb(206, 58, 46), rgb(158, 152, 144)
local LAMP = rgb(255, 190, 110)
local PINKS = { rgb(244, 164, 190), rgb(248, 188, 208), rgb(232, 142, 174) }
local PETAL = rgb(255, 190, 215)
local LEAF, BARK = rgb(94, 156, 72), rgb(106, 74, 50)
local ROOFS = { RED, BLUE, GREEN }

type Spot = { x: number, z: number, r: number }
export type Site = {
	d: Instance, -- pasta dos enfeites
	model: Model,
	place: Terras.Place,
	at: (x: number, z: number) -> Vector3,
	face: (x: number, z: number, tx: number, tz: number) -> CFrame, -- no chão, olhando para outro ponto
	land: any, -- o mesmo pacote de ferramentas que o MapDistricts usa
	enemy: (x: number, z: number, id: string) -> (),
}

local taken: { Spot } = {} -- tudo que já tem dono, em medidas da ilha: a mata sorteada desvia

local function newModel(parent: Instance, name: string, x: number, z: number): (Model, Folder)
	local model = Instance.new("Model")
	model.Name = name
	local deco = Instance.new("Folder")
	deco.Name = "Decoration"
	deco.Parent = model
	-- âncora do SceneryLod (peça invisível no meio)
	local ground = Kit.ghost(Kit.block(model, "Ground", V(1, 1, 1), CF(x, Terras.ground(x, z) - 6, z), Color3.new(1, 1, 1), M.SmoothPlastic))
	ground.Transparency = 1
	model.Parent = parent
	return model, deco
end

local function siteOf(place: Terras.Place, parent: Instance): Site
	local model, deco = newModel(parent, "Terra" .. place.Id, place.X, place.Z)
	local function at(x: number, z: number): Vector3
		return V(place.X + x, Terras.ground(place.X + x, place.Z + z), place.Z + z)
	end
	local function face(x: number, z: number, tx: number, tz: number): CFrame
		local p = at(x, z)
		return CFrame.lookAt(p, V(place.X + tx, p.Y, place.Z + tz))
	end
	local function enemy(x: number, z: number, id: string)
		local spawns = model:FindFirstChild("EnemySpawns")
		if not spawns then
			spawns = Instance.new("Folder")
			spawns.Name = "EnemySpawns"
			spawns.Parent = model
		end
		local sp = Kit.ghost(Kit.block(spawns, id .. #spawns:GetChildren(), V(4, 1, 4), CF(at(x, z) + V(0, 0.5, 0)), Color3.new(1, 1, 1), M.SmoothPlastic))
		sp.Transparency = 1
		sp.CastShadow = false
		sp:SetAttribute("EnemyId", id)
	end
	local land = {
		deco = deco, center = V(place.X, 0, place.Z), core = 0, big = place.R, ground = rgb(104, 146, 76), groundMat = M.Grass, path = rgb(206, 182, 142), pathMat = M.Cobblestone,
		rock = rgb(142, 126, 112), lamp = LAMP, hills = {}, dock = 0,
		reserve = function(x: number, z: number, r: number)
			table.insert(taken, { x = place.X + x, z = place.Z + z, r = r })
		end,
		enemy = function(x: number, z: number)
			enemy(x, z, "Bandido")
		end,
	}
	return { d = deco, model = model, place = place, at = at, face = face, land = land, enemy = enemy }
end

--------------------------------------------------------------------------------
-- FERRAMENTAS
--------------------------------------------------------------------------------
local function house(s: Site, x: number, z: number, tx: number, tz: number, w: number, depth: number, floors: number, tone: Color3)
	Kit.house(s.d, s.face(x, z, tx, tz), { w = w, d = depth, floors = floors, wall = CREAM, roof = tone, trim = TRIM, cloth = tone })
end
local function cottage(s: Site, x: number, z: number, tx: number, tz: number, tone: Color3)
	Village.cottage(s.d, s.face(x, z, tx, tz), 18, 13, Kit.shade(CREAM, -0.06), tone)
end
local function sakura(s: Site, x: number, z: number, scale: number, tone: number)
	Kit.tree(s.d, s.at(x, z) - V(0, 0.3, 0), scale, PINKS[tone % 3 + 1], rgb(98, 66, 58), PETAL)
	Props.litter(s.d, s.at(x, z), PINKS[tone % 3 + 1], 14)
end
local function lantern(s: Site, x: number, z: number)
	Kit.stoneLantern(s.d, s.at(x, z), LAMP, STONE)
end
local function ring(count: number, r: number, turn: number, build: (x: number, z: number, i: number) -> ())
	for i = 0, count - 1 do
		local a = turn + i / count * pi * 2
		build(math.cos(a) * r, math.sin(a) * r, i)
	end
end
-- rua do ponto a até b com construções dos dois lados, alternando casa e casinha
local function street(s: Site, ax: number, az: number, bx: number, bz: number, off: number, count: number, build: (x: number, z: number, tx: number, tz: number, i: number) -> ())
	local dx, dz = bx - ax, bz - az
	local len = math.sqrt(dx * dx + dz * dz)
	dx, dz = dx / len, dz / len
	for i = 0, count - 1 do
		local t = if count == 1 then len / 2 else i / (count - 1) * len
		for side = -1, 1, 2 do
			local x, z = ax + dx * t, az + dz * t
			build(x - dz * side * off, z + dx * side * off, x, z, i * 2 + (if side > 0 then 1 else 0))
		end
	end
end
local function fenceLoop(s: Site, points: { { number } }, open: number?)
	for i = 1, #points do
		if i ~= open then
			local a, b = points[i], points[i % #points + 1]
			Props.fence(s.d, s.at(a[1], a[2]), s.at(b[1], b[2]))
		end
	end
end
local function strings(s: Site, ax: number, az: number, bx: number, bz: number, high: number)
	Props.lanternString(s.d, s.at(ax, az), s.at(bx, bz), high, { rgb(255, 160, 88), rgb(255, 206, 132), rgb(255, 184, 108) })
end

--------------------------------------------------------------------------------
-- O QUE CADA REGIÃO TEM
--------------------------------------------------------------------------------
local BUILD: { [string]: (Site) -> () } = {}

-- encontro das estradas do norte: fonte grande no meio, uma casa e uma cerejeira em cada canto
BUILD.PracaNorte = function(s)
	Kit.disc(s.d, "Plaza", 0.3, 96, CF(s.at(0, 0) - V(0, 0.1, 0)), rgb(172, 158, 132), M.Cobblestone)
	Pecas.big(s.d, "Fonte", CF(s.at(0, 0)), 1.9, function(p, cf)
		Village.fountain(p, cf.Position, 1)
	end)
	for i, q in ipairs({ { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } }) do
		if i % 2 == 1 then
			house(s, q[1] * 72, q[2] * 72, 0, 0, 20, 15, 2, ROOFS[i % 3 + 1])
		else
			Village.ramen(s.d, s.face(q[1] * 66, q[2] * 66, 0, 0), ROOFS[i % 3 + 1], function(part)
				SeaProps.sign(part, "Lamen", rgb(255, 226, 150), 3, 120)
			end)
		end
		sakura(s, q[1] * 38, q[2] * 38, 2, i)
		Props.bench(s.d, s.face(q[1] * 27, q[2] * 27, 0, 0))
		lantern(s, q[1] * 15, q[2] * 52)
		lantern(s, q[1] * 52, q[2] * 15)
	end
	Pecas.big(s.d, "PortalDoNorte", s.face(0, -86, 0, 0), 1.7, function(p, cf)
		Kit.torii(p, cf, VERMILION)
	end)
end

-- no alto da serra: avenida de torii, escadaria, pagode gigante e os salões em volta do pátio
BUILD.Santuario = function(s)
	local Z = s.place.Z
	for i = 0, 5 do
		Pecas.big(s.d, "PortalDoSantuario", CF(s.at(0, -1440 - i * 34 - Z)), 1.55, function(p, cf)
			Kit.torii(p, cf, if i % 2 == 0 then VERMILION else rgb(188, 48, 40))
		end)
	end
	Pecas.stairs(s.d, V(0, 0, -1642), V(0, 58, -1802), 26, rgb(166, 160, 154))
	for i = 0, 3 do
		for side = -1, 1, 2 do
			lantern(s, side * 19, -1652 - i * 44 - Z)
		end
	end
	Kit.disc(s.d, "Patio", 0.3, 210, CF(s.at(0, 20) - V(0, 0.05, 0)), rgb(190, 182, 168), M.Cobblestone)
	Pecas.big(s.d, "PagodeGrande", s.face(0, -40, 0, 100), 1.6, function(p, cf)
		Kit.pagoda(p, cf, 5, 13, CREAM, VERMILION, rgb(52, 66, 86), GOLD, rgb(255, 214, 140))
	end)
	for side = -1, 1, 2 do
		house(s, side * 100, 0, 0, 0, 30, 18, 2, rgb(52, 66, 86))
		house(s, side * 92, 74, 0, 74, 24, 16, 1, rgb(52, 66, 86))
		Wonders.foxGuardian(s.d, s.face(side * 26, 128, side * 26, 200), 2, rgb(255, 190, 120))
		Pecas.pavilion(s.d, s.face(side * 78, -84, 0, -30), 10, VERMILION)
		sakura(s, side * 58, 108, 2.2, side + 1)
		sakura(s, side * 126, -48, 2, side)
		sakura(s, side * 52, -112, 2.2, side + 2)
		for i = 0, 3 do
			lantern(s, side * 16, 24 + i * 26)
		end
	end
	Props.bellTower(s.d, s.face(-44, 64, 0, 40), rgb(52, 66, 86), rgb(150, 56, 48))
	Props.incense(s.d, s.face(0, 40, 0, 100))
	Props.wishRack(s.d, s.face(46, 62, 0, 40), VERMILION)
	Props.zenGarden(s.d, s.face(0, -122, 0, 0), LEAF)
	Village.fallingLeaves(s.d, s.at(0, 30) + V(0, 50, 0), V(200, 2, 200), PETAL, 8)
	Kit.motes(s.d, s.at(0, 0) + V(0, 14, 0), V(180, 20, 180), rgb(255, 220, 150), 8, 0.3)
end

-- castelo na ilhota do meio, ponte grande no sul e torres na margem
BUILD.Castelo = function(s)
	local cz = -25 -- meio do lago
	Pecas.big(s.d, "CasteloDoLago", s.face(0, cz - 10, 0, 100), 1.45, function(p, cf)
		Kit.castle(p, cf, rgb(244, 240, 232), rgb(48, 74, 112), rgb(255, 214, 140))
	end)
	ring(6, 82, pi / 6, function(x, z, i)
		if i ~= 1 then
			sakura(s, x, cz + z, 1.7, i)
		end
	end)
	for side = -1, 1, 2 do
		lantern(s, side * 15, cz + 78)
		Kit.banner(s.d, s.face(side * 24, cz + 66, 0, 200), BLUE, GOLD)
		-- barcos de passeio
		Props.boat(s.d, CF(s.place.X + side * 150, -2, s.place.Z + 70) * CFrame.Angles(0, side * 0.7, 0), if side > 0 then RED else BLUE)
	end
	Pecas.arch(s.d, s.at(0, cz + 90) + V(0, 0.4, 0), V(s.place.X, 0.4, s.place.Z + cz + 236), 17, 9, VERMILION, -6)
	Village.gate(s.d, CF(s.at(0, 240)) , rgb(48, 74, 112), GOLD)
	for i, deg in ipairs({ 40, 140, 215, 325 }) do
		local a = math.rad(deg)
		Props.guardTower(s.d, s.face(math.cos(a) * 246, cz + math.sin(a) * 246, 0, cz), CREAM, rgb(48, 74, 112), rgb(255, 214, 140))
	end
	for i = 0, 15 do -- cerejeiras na beira do lago
		local a = i / 16 * pi * 2 + 0.2
		if math.abs(math.cos(a)) > 0.22 or math.sin(a) < 0 then
			sakura(s, math.cos(a) * 234, cz + math.sin(a) * 234, 1.6 + i % 3 * 0.25, i)
		end
	end
end

-- arrozais dos dois lados da rua, com fazendas, celeiros e moinhos no meio
BUILD.Arrozais = function(s)
	for col = 0, 3 do
		for row = 0, 4 do
			for side = -1, 1, 2 do
				for up = -1, 1, 2 do
					local x, z = side * (40 + col * 52), up * (44 + row * 38)
					if x * x + z * z < 222 ^ 2 and not (row == 0 and col % 2 == 1) then
						Districts.paddy(s.land, x, z, 44, 30)
					end
				end
			end
		end
	end
	for side = -1, 1, 2 do
		house(s, side * 92, 32, side * 92, 0, 22, 15, 1, rgb(126, 98, 62))
		Pecas.barn(s.d, s.face(side * 196, 40, side * 196, 0), rgb(164, 64, 52))
		Pecas.windmill(s.d, s.face(side * 196, -38, side * 160, 0), if side > 0 then BLUE else RED)
		Props.garden(s.d, s.face(side * 92, -34, side * 92, 0))
		Props.cart(s.d, s.face(side * 40, 13, 0, 13))
		for i = 0, 2 do
			Pecas.hay(s.d, CF(s.at(side * (150 + i * 7), 16)) * CFrame.Angles(0, i * 0.7, 0), 1)
		end
	end
	Props.well(s.d, s.face(17, 16, 0, 0), rgb(120, 78, 60))
	Pecas.pavilion(s.d, s.face(-22, -20, 0, 0), 7, GREEN)
end

-- haras: dois celeiros, currais, moinho e a casa do dono
BUILD.Haras = function(s)
	Kit.disc(s.d, "Patio", 0.3, 84, CF(s.at(0, 0) - V(0, 0.05, 0)), rgb(172, 142, 104), M.Ground)
	house(s, 0, -92, 0, 0, 28, 17, 2, rgb(126, 74, 52))
	Pecas.barn(s.d, s.face(-76, -58, 0, 0), rgb(164, 64, 52))
	Pecas.barn(s.d, s.face(76, -58, 0, 0), rgb(120, 84, 58))
	Pecas.windmill(s.d, s.face(-60, -140, 0, 0), RED)
	for side = -1, 1, 2 do -- currais
		local x0, x1 = side * 60, side * 190
		fenceLoop(s, { { x0, 10 }, { x1, 10 }, { x1, 110 }, { x0, 110 } })
		for i = 0, 3 do
			Pecas.hay(s.d, CF(s.at(side * (90 + i * 24), 30 + i % 2 * 50)) * CFrame.Angles(0, i, 0), 1.1)
		end
		Kit.block(s.d, "Trough", V(12, 2.2, 3.4), CF(s.at(side * 120, 96) + V(0, 1.1, 0)), rgb(120, 86, 58), M.WoodPlanks)
		Kit.ghost(Kit.block(s.d, "TroughWater", V(11, 0.3, 2.6), CF(s.at(side * 120, 96) + V(0, 2.2, 0)), SeaConfig.Pond, M.SmoothPlastic))
		cottage(s, side * 150, -30, 0, -30, rgb(150, 112, 70))
		Props.cart(s.d, s.face(side * 40, 24, 0, 0))
		Kit.tree(s.d, s.at(side * 130, -100), 2.6, LEAF, BARK)
		Kit.tree(s.d, s.at(side * 46, 150), 2.4, LEAF, BARK)
		Props.fence(s.d, s.at(side * 14, 128), s.at(side * 14, 200))
	end
	Props.well(s.d, s.face(26, -18, 0, 0), rgb(120, 78, 60))
end

-- academia: muro em quadra, dojo grande no fundo, tablados e bonecos em fileiras
BUILD.Academia = function(s)
	local W = 150
	for side = -1, 1, 2 do
		Kit.wall(s.d, s.at(side * W, -110), s.at(side * W, 150), 13, CREAM, rgb(58, 62, 84))
		Kit.wall(s.d, s.at(side * 30, -110), s.at(side * W, -110), 13, CREAM, rgb(58, 62, 84))
		Kit.wall(s.d, s.at(0, 150), s.at(side * W, 150), 13, CREAM, rgb(58, 62, 84))
		Props.guardTower(s.d, s.face(side * W, -110, side * W, -200), CREAM, rgb(58, 62, 84), rgb(255, 214, 140))
		Pecas.ring(s.d, CF(s.at(side * 62, 20)), 26, if side > 0 then BLUE else RED)
		house(s, side * 112, 104, 0, 104, 24, 15, 1, rgb(58, 62, 84))
		for row = 0, 1 do -- bonecos de treino
			for col = 0, 3 do
				Kit.dummy(s.d, s.face(side * (62 + col * 18), -48 - row * 18, side * (62 + col * 18), 0))
			end
		end
		Props.weaponRack(s.d, s.face(side * 26, 60, 0, 60))
		Props.taiko(s.d, s.face(side * 34, 86, 0, 40))
		for i = 0, 3 do
			Kit.banner(s.d, s.face(side * 17, -90 + i * 30, 0, -90 + i * 30), if i % 2 == 0 then rgb(176, 44, 46) else rgb(58, 62, 84), GOLD)
		end
		for i = 0, 2 do
			Props.target(s.d, s.face(side * 138, -20 + i * 22, 0, -20 + i * 22))
		end
		sakura(s, side * 134, 60, 1.9, side + 1)
		sakura(s, side * 40, 136, 1.7, side)
	end
	Village.gate(s.d, CF(s.at(0, -110)), rgb(58, 62, 84), GOLD)
	Kit.house(s.d, s.face(0, 112, 0, 0), { w = 42, d = 24, floors = 2, wall = rgb(250, 240, 220), roof = rgb(58, 62, 84), trim = GOLD, cloth = rgb(150, 40, 44) })
	Pecas.big(s.d, "EspadaDosMestres", CF(s.at(0, 34)), 1.5, function(p, cf)
		Props.swordMonument(p, cf, rgb(120, 200, 255))
	end)
end

-- floresta de árvores gigantes com casas nos galhos e a árvore anciã na clareira
BUILD.Gigantes = function(s)
	local moss = rgb(78, 134, 66)
	Pecas.big(s.d, "ArvoreMae", CF(s.at(0, 60)), 1.9, function(p, cf)
		Kit.ancientTree(p, cf.Position, moss)
	end)
	s.land.reserve(0, 60, 60)
	ring(9, 168, 0.2, function(x, z, i)
		Village.giantTree(s.d, s.at(x, z), 1.35 + i % 3 * 0.25, Kit.shade(moss, i % 3 * 0.06 - 0.06))
		s.land.reserve(x, z, 34)
	end)
	ring(12, 292, 0.05, function(x, z, i)
		Village.giantTree(s.d, s.at(x, z), 1.5 + i % 4 * 0.2, Kit.shade(moss, i % 3 * 0.05 - 0.08))
		s.land.reserve(x, z, 36)
	end)
	for i, q in ipairs({ { 96, -20 }, { -100, 30 }, { -60, 160 }, { 84, 150 } }) do
		Pecas.big(s.d, "CasaNaArvore", s.face(q[1], q[2], 0, 60), 1.5, function(p, cf)
			Props.treehouse(p, cf, moss, ROOFS[i % 3 + 1])
		end)
		s.land.reserve(q[1], q[2], 26)
	end
	for side = -1, 1, 2 do
		Wonders.foxGuardian(s.d, s.face(side * 22 + 44, 6, side * 22 + 120, -60), 1.8, rgb(150, 255, 170))
		s.land.reserve(side * 22 + 44, 6, 14)
	end
	for i = 0, 5 do
		Props.jizo(s.d, s.face(-40 + i * 5, 10 - i, 0, -60), 1.2)
	end
	Props.miniShrine(s.d, s.face(0, 128, 0, 60), VERMILION)
	for i = 0, 44 do -- cogumelos que brilham
		local a, r = i * 2.4, 40 + i * 5.4
		local x, z = math.cos(a) * r, 60 + math.sin(a) * r
		Kit.mushroom(s.d, s.at(x, z), rng:NextNumber(0.8, 2.2), if i % 3 == 0 then rgb(214, 66, 56) else rgb(90, 220, 235), i % 3 ~= 0)
	end
	Kit.motes(s.d, s.at(0, 60) + V(0, 14, 0), V(300, 24, 300), rgb(190, 255, 150), 14, 0.2)
end

-- termas: poços de água quente cercados de casas de banho
BUILD.Termas = function(s)
	Kit.disc(s.d, "Patio", 0.3, 150, CF(s.at(0, 0) - V(0, 0.05, 0)), rgb(176, 166, 150), M.Cobblestone)
	Pecas.onsen(s.d, s.at(0, 0), 25)
	ring(5, 62, 0.62, function(x, z, i)
		Pecas.onsen(s.d, s.at(x, z), 12 + i % 2 * 3)
	end)
	for i, deg in ipairs({ 36, 72, 108, 144, 216, 252, 288, 324 }) do
		local a = math.rad(deg)
		local x, z = math.cos(a) * 126, math.sin(a) * 126
		if i % 2 == 1 then
			house(s, x, z, 0, 0, 24, 16, 2, ROOFS[i % 3 + 1])
		else
			cottage(s, x, z, 0, 0, rgb(120, 84, 62))
		end
	end
	Kit.pagoda(s.d, s.face(-140, 0, 0, 0), 3, 11, CREAM, RED, GREEN, GOLD, rgb(255, 214, 140))
	Kit.torii(s.d, s.face(112, 0, 0, 0), VERMILION)
	ring(10, 88, 0.31, function(x, z, i)
		if i % 2 == 0 then
			lantern(s, x, z)
		else
			Kit.bamboo(s.d, s.at(x, z))
		end
	end)
	ring(12, 184, 0.26, function(x, z, i)
		if math.abs(z) > 30 or x < 0 then
			Kit.tree(s.d, s.at(x, z), 2 + i % 3 * 0.3, if i % 2 == 0 then rgb(206, 96, 54) else rgb(226, 150, 70), BARK)
		end
	end)
	strings(s, 92, -22, 92, 22, 15)
	Pecas.pavilion(s.d, s.face(36, -36, 0, 0), 7, RED)
end

-- fim da estrada do oeste: praça na beira do mar, com o torii gigante na água
BUILD.Poente = function(s)
	Kit.disc(s.d, "Patio", 0.3, 110, CF(s.at(0, 0) - V(0, 0.05, 0)), rgb(182, 170, 148), M.Cobblestone)
	Pecas.big(s.d, "PortalDoPoente", CF(s.at(40, 0)) * CFrame.Angles(0, pi / 2, 0), 1.6, function(p, cf)
		Kit.torii(p, cf, VERMILION)
	end)
	Wonders.seaTorii(s.d, CF(-2650, WATER - 2, 0) * CFrame.Angles(0, pi / 2, 0), 4.2)
	for side = -1, 1, 2 do
		Pecas.pavilion(s.d, s.face(-30, side * 46, -100, side * 46), 9, if side > 0 then BLUE else RED)
		Wonders.foxGuardian(s.d, s.face(34, side * 32, 120, side * 32), 1.7, rgb(255, 190, 120))
		sakura(s, 0, side * 70, 2.2, side + 1)
		sakura(s, 60, side * 62, 2, side + 2)
		cottage(s, 64, side * 34 + side * 6, 64, 0, ROOFS[side + 2])
		for i = 0, 2 do
			Props.bench(s.d, s.face(-44, side * (8 + i * 9), -140, side * (8 + i * 9)))
		end
		lantern(s, 14, side * 16)
		lantern(s, -20, side * 16)
	end
	Village.fountain(s.d, s.at(-6, 0), 1)
end

-- bambuzal com pagode, jardins de pedra e casas de chá
BUILD.Bambuzal = function(s)
	Kit.disc(s.d, "Patio", 0.3, 100, CF(s.at(0, 0) - V(0, 0.05, 0)), rgb(182, 176, 160), M.Cobblestone)
	Pecas.big(s.d, "PagodeDoBambuzal", s.face(-18, 0, 100, 0), 1.35, function(p, cf)
		Kit.pagoda(p, cf, 4, 12, CREAM, rgb(74, 104, 70), rgb(58, 84, 70), GOLD, rgb(255, 214, 140))
	end)
	for side = -1, 1, 2 do
		Props.zenGarden(s.d, s.face(36, side * 66, 36, 0), LEAF)
		house(s, 116, side * 46, 116, 0, 22, 15, 1, rgb(74, 104, 70))
		Pecas.pavilion(s.d, s.face(-60, side * 86, 0, 0), 9, rgb(74, 104, 70))
		cottage(s, 176, side * 38, 176, 0, rgb(96, 118, 74))
		Wonders.foxGuardian(s.d, s.face(52, side * 20, 160, side * 20), 1.5, rgb(170, 255, 150))
		for i = 0, 4 do
			lantern(s, 76 + i * 34, side * 14)
		end
	end
	for i = 0, 2 do
		Kit.torii(s.d, CF(s.at(150 + i * 28, 0)) * CFrame.Angles(0, pi / 2, 0), VERMILION)
	end
	for i = 0, 5 do
		Props.jizo(s.d, s.face(-60, -20 + i * 8, 0, 0), 1.3)
	end
	-- bambus em volta de tudo, deixando a rua do leste livre
	for i = 0, 84 do
		local a, r = i * 2.4, 112 + (i % 17) * 7.4
		local x, z = math.cos(a) * r, math.sin(a) * r
		if not (x > 60 and math.abs(z) < 66) and not (math.abs(x + 60) < 26 and math.abs(math.abs(z) - 86) < 26) then
			Kit.bamboo(s.d, s.at(x, z))
		end
	end
	Kit.motes(s.d, s.at(0, 0) + V(0, 14, 0), V(300, 20, 300), rgb(210, 255, 150), 10, 0.2)
end

-- quatro canteiros gigantes, um moinho em cada canto e a casa do florista no meio
BUILD.Flores = function(s)
	local tones = {
		{ rgb(232, 74, 84), rgb(255, 214, 90), rgb(255, 250, 244) }, { rgb(150, 110, 220), rgb(190, 150, 240), rgb(110, 90, 200) },
		{ rgb(255, 150, 190), rgb(255, 250, 244), rgb(244, 110, 160) }, { rgb(255, 170, 70), rgb(255, 214, 90), rgb(236, 96, 60) },
	}
	for i, q in ipairs({ { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } }) do
		Pecas.flowerBed(s.d, CF(s.at(q[1] * 92, q[2] * 62)), 118, 74, tones[i])
		Pecas.windmill(s.d, s.face(q[1] * 178, q[2] * 66, 0, 0), ROOFS[i % 3 + 1])
		cottage(s, q[1] * 60, q[2] * 128, q[1] * 60, 0, ROOFS[(i + 1) % 3 + 1])
		sakura(s, q[1] * 112, q[2] * 124, 2, i)
		Props.bench(s.d, s.face(q[1] * 24, q[2] * 17, q[1] * 24, 0))
		lantern(s, q[1] * 34, q[2] * 14)
	end
	Kit.disc(s.d, "Patio", 0.3, 46, CF(s.at(0, 0) - V(0, 0.05, 0)), rgb(188, 176, 150), M.Cobblestone)
	Pecas.pavilion(s.d, CF(s.at(-6, 0)) * CFrame.Angles(0, pi / 2, 0), 9, PINKS[3])
	house(s, 0, -160, 0, 0, 26, 16, 2, PINKS[3])
	Kit.motes(s.d, s.at(0, 0) + V(0, 8, 0), V(240, 10, 200), rgb(255, 226, 150), 12, 0.3)
end

-- casas de pescador em duas ruas, varais de peixe, barcos na areia
BUILD.Pescadores = function(s)
	Kit.disc(s.d, "Patio", 0.3, 88, CF(s.at(0, 0) - V(0, 0.05, 0)), rgb(188, 172, 142), M.Cobblestone)
	Props.well(s.d, s.face(0, 0, 0, 40), rgb(60, 104, 130))
	for i, deg in ipairs({ 0, 45, 135, 180, 225, 270 }) do
		local a = math.rad(deg)
		if i % 2 == 0 then
			cottage(s, math.cos(a) * 84, math.sin(a) * 84, 0, 0, rgb(60, 104, 130))
		else
			house(s, math.cos(a) * 88, math.sin(a) * 88, 0, 0, 20, 14, 1 + i % 4 // 3, if i % 4 == 1 then rgb(60, 104, 130) else rgb(176, 92, 56))
		end
	end
	street(s, 0, 100, 0, 190, 34, 3, function(x, z, tx, tz, i)
		if i % 2 == 0 then
			cottage(s, x, z, tx, tz, rgb(176, 92, 56))
		else
			Pecas.fishRack(s.d, s.face(x - math.sign(x) * 8, z, tx, tz))
			Pecas.fishRack(s.d, s.face(x + math.sign(x) * 8, z + 6, tx, tz))
		end
	end)
	for i = 0, 3 do
		Kit.stall(s.d, s.face(-36 + i * 24, 34 + (if i == 0 or i == 3 then -10 else 0), 0, 0), ROOFS[i % 3 + 1])
	end
	for i = 0, 6 do
		local a = 0.5 + i * 0.24
		SeaProps.palm(s.d, s.at(math.cos(a) * 160, math.sin(a) * 160), 1.7)
		SeaProps.palm(s.d, s.at(-math.cos(a) * 176, math.sin(a) * 176), 1.6)
	end
	for i = 0, 5 do
		Props.barrel(s.d, CF(s.at(18 + i % 3 * 3.4, 206 + i // 3 * 3.4)), 1.1)
		Props.crate(s.d, CF(s.at(-18 - i % 3 * 4, 206 + i // 3 * 4)) * CFrame.Angles(0, i, 0), 1.3)
	end
	SeaProps.lighthouse(s.d, s.at(-2230 - s.place.X, 2230 - s.place.Z))
end

-- vale das cerejeiras: alameda, praça do festival e o lago pequeno
BUILD.Cerejeiras = function(s)
	for i = 0, 10 do -- alameda da estrada do norte
		for side = -1, 1, 2 do
			sakura(s, side * 24, -240 + i * 20 - (if i > 8 then 0 else 0), 1.9 + i % 2 * 0.3, i + side)
		end
	end
	Kit.disc(s.d, "Patio", 0.3, 130, CF(s.at(0, 40) - V(0, 0.05, 0)), rgb(196, 180, 160), M.Cobblestone)
	Pecas.big(s.d, "PalcoDoFestival", s.face(0, 40, 0, -60), 1.5, function(p, cf)
		Pecas.pavilion(p, cf, 9, VERMILION)
	end)
	ring(10, 54, 0.31, function(x, z, i)
		if not (math.abs(x) < 24 and z < 0) then
			Kit.stall(s.d, s.face(x, 40 + z, 0, 40), ROOFS[i % 3 + 1])
		end
	end)
	for side = -1, 1, 2 do
		strings(s, side * 14, 20, side * 60, 0, 16)
		strings(s, side * 14, 60, side * 60, 80, 16)
		Props.taiko(s.d, s.face(side * 24, 52, 0, 0))
		house(s, side * 98, 40, 0, 40, 24, 16, 2, if side > 0 then PINKS[3] else BLUE)
	end
	Props.carpFlags(s.d, CF(s.at(-40, -14)))
	-- a cerejeira gigante no fundo do vale, com bosque em volta
	Wonders.greatSakura(s.d, s.at(0, 176) + V(0, 1.4, 0), 3.6, rgb(104, 146, 76), STONE, PINKS[1])
	for i = 0, 46 do
		local a, r = i * 2.4, 128 + (i % 11) * 13
		local x, z = math.cos(a) * r, math.sin(a) * r + 20
		local lake = (x - 180) ^ 2 + (z - 40) ^ 2 < 90 ^ 2
		if not lake and math.abs(x) > 40 and not (math.abs(math.abs(x) - 98) < 30 and math.abs(z - 40) < 32) and (x * x + (z - 176) ^ 2) > 66 ^ 2 then
			sakura(s, x, z, 1.7 + i % 4 * 0.25, i)
		end
	end
	Kit.bridge(s.d, CF(s.place.X + 180, 0, s.place.Z + 40), 120, 9, VERMILION)
	Village.fallingLeaves(s.d, s.at(0, 40) + V(0, 46, 0), V(260, 2, 260), PETAL, 12)
end

-- cidade do mercado: quatro ruas cheias, portão em cada entrada e a feira redonda no cruzamento
BUILD.Mercado = function(s)
	Kit.disc(s.d, "Plaza", 0.3, 128, CF(s.at(0, 0) - V(0, 0.1, 0)), rgb(182, 164, 134), M.Cobblestone)
	Village.fountain(s.d, s.at(0, 0), 1.4)
	for k = 0, 3 do
		local a = k * pi / 2
		local dx, dz = math.round(math.cos(a)), math.round(math.sin(a))
		street(s, dx * 98, dz * 98, dx * 206, dz * 206, 38, 3, function(x, z, tx, tz, i)
			if (i + k) % 3 == 0 then
				house(s, x, z, tx, tz, 20, 15, 2, ROOFS[(i + k) % 2 + 1])
			elseif (i + k) % 3 == 1 then
				cottage(s, x, z, tx, tz, ROOFS[(i + k) % 3 + 1])
			else
				house(s, x, z, tx, tz, 20, 14, 1, ROOFS[(i + k) % 3 + 1])
			end
		end)
		for side = -1, 1, 2 do
			strings(s, dx * (118 + side * 34) - dz * 17, dz * (118 + side * 34) + dx * 17, dx * (118 + side * 34) + dz * 17, dz * (118 + side * 34) - dx * 17, 16)
			Village.ramen(s.d, s.face(dx * 62 - dz * side * 32, dz * 62 + dx * side * 32, dx * 40, dz * 40), ROOFS[k % 3 + 1], function(part)
				SeaProps.sign(part, if side > 0 then "Lamen" else "Doces", rgb(255, 226, 150), 3, 120)
			end)
		end
		Pecas.big(s.d, "EntradaDoMercado", CF(s.at(dx * 240, dz * 240)) * CFrame.Angles(0, if dx ~= 0 then pi / 2 else 0, 0), 1.6, function(p, cf)
			Kit.torii(p, cf, if k % 2 == 0 then VERMILION else BLUE)
		end)
		-- um canto da praça: barracas e uma árvore
		local c = a + pi / 4
		for i = -1, 1 do
			local b = c + i * 0.27
			Kit.stall(s.d, s.face(math.cos(b) * 50, math.sin(b) * 50, 0, 0), ROOFS[(i + k) % 3 + 1])
		end
		sakura(s, math.cos(c) * 92, math.sin(c) * 92, 2.3, k)
		if k == 0 then
			Village.council(s.d, s.face(math.cos(c) * 150, math.sin(c) * 150, 0, 0), CREAM, RED)
		elseif k == 1 then
			Props.bellTower(s.d, s.face(math.cos(c) * 140, math.sin(c) * 140, 0, 0), BLUE, RED)
		else
			Props.garden(s.d, s.face(math.cos(c) * 140, math.sin(c) * 140, 0, 0))
			Props.well(s.d, s.face(math.cos(c) * 120, math.sin(c) * 120, 0, 0), RED)
		end
	end
end

-- lago espelho: casa de chá na ilhota, pontes vermelhas e bosque na margem
BUILD.Espelho = function(s)
	local cx = -20
	house(s, cx, 0, cx + 60, 0, 22, 15, 2, GREEN)
	Pecas.arch(s.d, s.at(cx + 36, 0) + V(0, 0.3, 0), V(s.place.X + 166, 0.3, s.place.Z), 13, 8, VERMILION, -6)
	Pecas.arch(s.d, s.at(cx - 26, -24) + V(0, 0.3, 0), s.at(-91, -69) + V(0, 0.3, 0), 8, 4, VERMILION, -6)
	Pecas.arch(s.d, s.at(cx - 16, 30) + V(0, 0.3, 0), s.at(-62, 88) + V(0, 0.3, 0), 8, 4, VERMILION, -6)
	Props.miniShrine(s.d, s.face(-105, -80, cx, 0), VERMILION)
	Pecas.pavilion(s.d, s.face(-70, 100, cx, 0), 8, BLUE)
	Kit.torii(s.d, CF(s.at(178, 0)) * CFrame.Angles(0, pi / 2, 0), VERMILION)
	Props.boat(s.d, CF(s.place.X + 60, -2, s.place.Z + 90) * CFrame.Angles(0, 0.8, 0), RED)
	ring(18, 190, 0.17, function(x, z, i)
		if not (x > 120 and math.abs(z) < 40) then
			if i % 3 == 0 then
				Kit.tree(s.d, s.at(cx + x, z), 2.2, rgb(214, 104, 60), BARK)
			else
				sakura(s, cx + x, z, 1.8 + i % 2 * 0.4, i)
			end
			if i % 2 == 0 then
				Props.bench(s.d, s.face(cx + x * 0.93, z * 0.93 + 8, cx, 0))
			end
		end
	end)
	for i = 0, 7 do -- lanternas que flutuam na água
		local a = i * 0.785 + 0.3
		Props.floatingLantern(s.d, V(s.place.X + cx + math.cos(a) * 92, -2, s.place.Z + math.sin(a) * 92))
	end
	cottage(s, 200, -46, 200, 0, GREEN)
	cottage(s, 200, 46, 200, 0, BLUE)
end

-- colina onde os mestres deixaram as espadas
BUILD.Espadas = function(s)
	Pecas.stairs(s.d, V(s.place.X, 0, -642), V(s.place.X, 22, -712), 16, rgb(150, 146, 150))
	Kit.disc(s.d, "Patio", 0.3, 76, CF(s.at(0, 0) - V(0, 0.05, 0)), rgb(164, 158, 156), M.Slate)
	Pecas.big(s.d, "EspadaLendaria", CF(s.at(0, 0)), 3.4, function(p, cf)
		Props.swordMonument(p, cf, rgb(150, 190, 255))
	end)
	ring(6, 46, pi / 2 + pi / 6, function(x, z, i)
		Kit.obelisk(s.d, s.at(x, z), rgb(150, 190, 255))
	end)
	for i = 0, 3 do
		Kit.torii(s.d, CF(s.at(0, 56 + i * 24)), if i % 2 == 0 then VERMILION else rgb(60, 60, 76))
	end
	for i = 0, 69 do
		local a, r = i * 2.4, 72 + i * 1.35
		local x, z = math.cos(a) * r, math.sin(a) * r
		if math.abs(x) > 26 and Terras.road(s.place.X + x, s.place.Z + z) > 8 then
			Pecas.blade(s.d, s.at(x, z), rng:NextNumber(0.9, 1.6), if i % 3 == 0 then rgb(120, 30, 40) elseif i % 3 == 1 then rgb(40, 60, 110) else rgb(50, 46, 52))
		end
	end
	Kit.motes(s.d, s.at(0, 0) + V(0, 14, 0), V(140, 20, 140), rgb(170, 200, 255), 8, 0.4)
end

-- ruínas: pirâmide de degraus, avenida de colunas e cristais
BUILD.Ruinas = function(s)
	local sand, glow = rgb(196, 184, 156), rgb(120, 230, 220)
	Kit.disc(s.d, "Patio", 0.3, 150, CF(s.at(0, 0) - V(0, 0.05, 0)), rgb(176, 166, 142), M.Cobblestone)
	SeaProps.stepPyramid(s.d, s.face(0, -130, 0, -240) * CFrame.Angles(0, pi, 0), 52, 7, 56, sand, M.Limestone, glow)
	for i = 0, 5 do
		for side = -1, 1, 2 do
			Kit.column(s.d, s.at(side * 26, -56 + i * 24), 24 - (i * 7 + side * 3) % 13, sand, Kit.shade(sand, 0.15), (i + side) % 3 ~= 0)
		end
	end
	ring(12, 122, 0.26, function(x, z, i)
		if z > -60 then
			Kit.column(s.d, s.at(x, z), 15 + i % 4 * 5, Kit.shade(sand, -0.06), sand, i % 3 ~= 0)
		end
	end)
	for i, q in ipairs({ { -80, -90 }, { 80, -90 }, { -70, 70 }, { 70, 70 } }) do
		Kit.obelisk(s.d, s.at(q[1], q[2]), glow)
		Kit.crystal(s.d, s.at(q[1] * 1.6, q[2] * 1.2), glow, 2.2 + i % 2 * 0.8)
		Kit.crystal(s.d, s.at(q[1] * 2, q[2] * 0.4), rgb(160, 150, 255), 1.8)
	end
	for i = 0, 25 do
		local a, r = i * 2.4, 90 + i * 5.6
		local x, z = math.cos(a) * r, math.sin(a) * r
		if z > -70 and Terras.road(s.place.X + x, s.place.Z + z) > 12 then
			Village.brokenStone(s.d, s.face(x, z, 0, 0), rng:NextNumber(1, 2))
		end
	end
	SeaProps.rockArch(s.d, CF(s.at(-190, -60)) * CFrame.Angles(0, 0.8, 0), 2, sand)
	SeaProps.rockArch(s.d, CF(s.at(196, -90)) * CFrame.Angles(0, -0.5, 0), 1.7, sand)
	Props.treasure(s.d, s.face(0, -58, 0, 0))
	Kit.motes(s.d, s.at(0, -20) + V(0, 14, 0), V(240, 22, 240), glow, 12, 0.3)
end

-- forte: muralha com três portões (um em cada estrada) e quatro torres; por dentro moram os bandidos
BUILD.Fortaleza = function(s)
	local W, stone, roof = 120, rgb(134, 126, 122), rgb(120, 34, 34)
	local function rampart(ax: number, az: number, bx: number, bz: number)
		Kit.wall(s.d, s.at(ax, az), s.at(bx, bz), 20, stone, roof)
	end
	for side = -1, 1, 2 do
		rampart(side * 22, -W, side * W, -W)
		rampart(side * 22, W, side * W, W)
		rampart(-W, side * 20, -W, side * W)
		for z = -1, 1, 2 do
			Pecas.big(s.d, "TorreDoForte", s.face(side * W, z * W, side * W * 2, z * W), 1.25, function(p, cf)
				Props.guardTower(p, cf, stone, roof, rgb(255, 170, 90))
			end)
			Kit.brazier(s.d, s.at(side * 26, z * (W + 8)))
			SeaProps.cannon(s.d, s.face(side * 60, z * (W - 14), side * 60, z * 300))
		end
	end
	rampart(W, -W, W, W)
	for z = -1, 1, 2 do
		house(s, 78, z * 62, 0, z * 62, 26, 16, 2, roof)
		house(s, -78, z * 74, 0, z * 74, 24, 15, 1, roof)
		Props.camp(s.d, s.face(-40, z * 46, 0, z * 46), roof)
		Props.weaponRack(s.d, s.face(34, z * 60, 0, z * 60))
		Kit.banner(s.d, s.face(16, z * 100, 0, z * 100), roof, rgb(30, 26, 28))
		Kit.banner(s.d, s.face(-16, z * 100, 0, z * 100), roof, rgb(30, 26, 28))
	end
	Kit.watchtower(s.d, s.face(94, 0, 0, 0), roof)
	for i = 0, 3 do
		Props.crate(s.d, CF(s.at(60 + i % 2 * 5, -14 + i // 2 * 5)) * CFrame.Angles(0, i, 0), 1.3)
	end
	for i = 0, 7 do
		local a = i / 8 * pi * 2 + 0.3
		s.enemy(math.cos(a) * 24, math.sin(a) * 26, "Bandido")
	end
end

-- cidade do porto: armazéns, conselho e feira na rua que desce até o cais
BUILD.PortoSol = function(s)
	local roof = rgb(226, 128, 64)
	Kit.disc(s.d, "Plaza", 0.3, 120, CF(s.at(0, 0) - V(0, 0.1, 0)), rgb(196, 178, 146), M.Cobblestone)
	Village.fountain(s.d, s.at(0, 0), 1.3)
	Village.council(s.d, s.face(104, -70, 0, 0), CREAM, roof)
	for i, q in ipairs({ { -56, -56 }, { -96, 62 }, { 96, 62 }, { -100, -72 } }) do
		house(s, q[1], q[2], 0, q[2], 22, 15, if i % 2 == 0 then 2 else 1, if i % 2 == 0 then roof else BLUE)
	end
	ring(8, 48, 0.39, function(x, z, i)
		if math.abs(x) > 14 and math.abs(z) > 14 then
			Kit.stall(s.d, s.face(x, z, 0, 0), if i % 2 == 0 then roof else BLUE)
		end
	end)
	street(s, 0, 100, 0, 200, 40, 3, function(x, z, tx, tz, i)
		if i == 2 or i == 3 then
			Pecas.barn(s.d, s.face(x, z, tx, tz), if i == 2 then rgb(92, 116, 132) else rgb(164, 96, 60))
		else
			house(s, x, z, tx, tz, 20, 14, 1, if i % 2 == 0 then roof else BLUE)
		end
	end)
	strings(s, -20, 88, 20, 88, 17)
	strings(s, -20, 176, 20, 176, 17)
	Pecas.big(s.d, "Guindaste", s.face(32, 226, 32, 300), 2.4, function(p, cf)
		Kit.limb(p, "CraneMast", cf.Position, (cf * CF(0, 13, 0)).Position, 1, rgb(96, 68, 48), M.Wood)
		Kit.limb(p, "CraneArm", (cf * CF(0, 12, 0)).Position, (cf * CF(0, 16, -10)).Position, 0.7, rgb(96, 68, 48), M.Wood)
		Kit.limb(p, "CraneRope", (cf * CF(0, 16, -10)).Position, (cf * CF(0, 6, -10)).Position, 0.2, rgb(220, 200, 150), M.Fabric)
		Props.crate(p, cf * CF(0, 4, -10), 1)
	end)
	for i = 0, 9 do
		Props.barrel(s.d, CF(s.at(-28 - i % 3 * 3.6, 222 + i // 3 * 3.6)), 1.2)
	end
	for i = 0, 7 do
		local a = 0.35 + i * 0.35
		SeaProps.palm(s.d, s.at(math.cos(a) * 176, math.sin(a) * 176), 1.8)
	end
	Pecas.big(s.d, "FarolDoSol", CF(s.at(2230 - s.place.X, 2230 - s.place.Z)), 1.5, function(p, cf)
		SeaProps.lighthouse(p, cf.Position)
	end)
end

-- colinas do sul: mirante no alto, moinho e acampamento de viajantes
BUILD.Colinas = function(s)
	Pecas.windmill(s.d, s.face(74, 96, 0, 0), GREEN)
	Pecas.pavilion(s.d, s.face(0, 40, 0, 200), 12, BLUE)
	Props.camp(s.d, s.face(-60, -16, 0, 0), rgb(92, 84, 130))
	Props.camp(s.d, s.face(-86, 40, 0, 40), rgb(176, 92, 56))
	Kit.watchtower(s.d, s.face(-40, 110, 0, 200), BLUE)
	for i, q in ipairs({ { 74, 96, 22 }, { 0, 40, 18 }, { -60, -16, 20 }, { -86, 40, 20 }, { -40, 110, 14 }, { 60, 0, 20 } }) do
		s.land.reserve(q[1], q[2], q[3])
	end
	cottage(s, 60, -4, 0, 0, RED)
	for i = 0, 5 do
		sakura(s, math.cos(i * 1.05) * 120, 30 + math.sin(i * 1.05) * 110, 2, i)
	end
end

--------------------------------------------------------------------------------
-- PELO CAMINHO: lanternas nas estradas, placas nos cruzamentos, sítios, torres da costa e a ponte grande
--------------------------------------------------------------------------------
local function wayside(sea: Instance)
	local models: { [string]: Instance } = {}
	-- cada quadra de 500 studs tem o seu modelo, para sumir sozinha quando fica longe
	local function home(x: number, z: number): Instance
		local ix, iz = math.floor(x / 500), math.floor(z / 500)
		local key = ix .. "_" .. iz
		if not models[key] then
			local _, deco = newModel(sea, "TerraMata" .. key, (ix + 0.5) * 500, (iz + 0.5) * 500)
			models[key] = deco
		end
		return models[key]
	end
	local function at(x: number, z: number): Vector3
		return V(x, Terras.ground(x, z), z)
	end
	local function face(x: number, z: number, tx: number, tz: number): CFrame
		local p = at(x, z)
		return CFrame.lookAt(p, V(tx, p.Y, tz))
	end
	local function free(x: number, z: number, r: number): boolean
		if Terras.road(x, z) < r + 3 or Terras.inland(x, z) < 30 or Terras.lake(x, z) or x * x + z * z < (Terras.Village + 14 + r) ^ 2 then
			return false
		end
		local p = Terras.placeAt(x, z)
		if p and p.Id ~= "Gigantes" and p.Id ~= "Colinas" then
			return false
		end
		for _, t in ipairs(taken) do
			if (x - t.x) ^ 2 + (z - t.z) ^ 2 < (t.r + r) ^ 2 then
				return false
			end
		end
		return Terras.ground(x, z) > WATER + 9
	end

	for n, l in ipairs(Terras.Lines) do
		local dx, dz = l.x2 - l.x1, l.z2 - l.z1
		local len = math.sqrt(dx * dx + dz * dz)
		dx, dz = dx / len, dz / len
		local count = math.floor(len / 95)
		for i = 1, count do
			local t, side = i / (count + 1) * len, if (i + n) % 2 == 0 then 1 else -1
			local x, z = l.x1 + dx * t - dz * side * (l.half + 5), l.z1 + dz * t + dx * side * (l.half + 5)
			if not Terras.placeAt(x, z) and Terras.road(x, z) > 2 and x * x + z * z > 380 ^ 2 then
				Kit.stoneLantern(home(x, z), at(x, z), LAMP, STONE)
			end
		end
	end
	-- placa com o nome na entrada de cada região, do lado direito da estrada
	for _, p in ipairs(Terras.Places) do
		local best, spot, look = math.huge, nil :: Vector3?, V(0, 0, 0)
		for _, l in ipairs(Terras.Lines) do
			local dx, dz = l.x2 - l.x1, l.z2 - l.z1
			local len = math.sqrt(dx * dx + dz * dz)
			for t = 0, len, 6 do
				local x, z = l.x1 + dx * t / len, l.z1 + dz * t / len
				local away = math.abs(math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2) - p.R - 10)
				-- entre duas entradas iguais, a do lado do meio da ilha
				away += math.sqrt(x * x + z * z) * 0.02
				if away < best then
					local out = if (x - p.X) * dx + (z - p.Z) * dz > 0 then 1 else -1
					best, look = away, V(dx * out / len, 0, dz * out / len)
					spot = V(x, 0, z) + V(-look.Z, 0, look.X) * -(l.half + 11)
				end
			end
		end
		if spot and best < 70 then
			local ground = at(spot.X, spot.Z)
			Pecas.nameplate(home(spot.X, spot.Z), CFrame.lookAt(ground, ground + look), p.Name)
			table.insert(taken, { x = spot.X, z = spot.Z, r = 12 })
		end
	end
	-- sítios de beira de estrada: casa, horta, cerca e árvore, sempre virados para a rua
	local roofs = { RED, GREEN, BLUE, rgb(150, 112, 70) }
	for i, q in ipairs({ { 330, -700, 1 }, { 1020, -700, -1 }, { -300, -1250, -1 }, { 330, -1250, -1 }, { 960, -1250, -1 }, { -1000, -1250, -1 }, { 0, -940, 1 }, { -340, -700, 1 },
		{ -1250, -930, 1 }, { -1250, -280, -1 }, { -1250, 330, 1 }, { -1250, 1080, -1 }, { -930, 1350, -1 }, { -380, 1350, 1 }, { 380, 1350, 1 }, { 1250, 280, 1 }, { 1250, -980, 1 },
		{ 1580, -60, 1 }, { 1940, 160, 1 }, { 1920, 860, -1 }, { 1620, 1350, 1 }, { 1920, 1560, 1 }, { 1880, -400, -1 }, { 1850, -1350, 1 }, { -1500, 0, 1 }, { -1900, 0, -1 }, { 1500, 1990, 1 }, { -1470, 1520, 1 }, { 1440, -1440, 1 } }) do
		local x, z = q[1], q[2]
		local along: Vector3?, half = nil, 12
		for _, l in ipairs(Terras.Lines) do
			if (Terras.segment(x, z, l.x1, l.z1, l.x2, l.z2)) < 14 and not along then
				along, half = V(l.x2 - l.x1, 0, l.z2 - l.z1).Unit, l.half
			end
		end
		if along then
			local out = V(-along.Z, 0, along.X) * q[3]
			local h = V(x, 0, z) + out * (half + 32)
			if free(h.X, h.Z, 24) then
				local d = home(h.X, h.Z)
				if i % 3 == 0 then
					Kit.house(d, face(h.X, h.Z, x, z), { w = 20, d = 14, floors = 1, wall = CREAM, roof = roofs[i % 4 + 1], trim = TRIM, cloth = roofs[i % 4 + 1] })
				else
					Village.cottage(d, face(h.X, h.Z, x, z), 18, 13, CREAM, roofs[i % 4 + 1])
				end
				table.insert(taken, { x = h.X, z = h.Z, r = 26 })
				local g = h + along * 34
				if free(g.X, g.Z, 11) then
					if i % 2 == 0 then
						Props.garden(d, face(g.X, g.Z, x + along.X * 34, z + along.Z * 34))
					else
						Props.well(d, face(g.X, g.Z, x, z), roofs[i % 4 + 1])
						Props.cart(d, face(g.X + along.X * 12, g.Z + along.Z * 12, x, z))
					end
					table.insert(taken, { x = g.X, z = g.Z, r = 18 })
				end
			end
		end
	end
	-- torres de vigia em volta da costa
	for i, q in ipairs({ { -2330, -1700 }, { -2330, -650 }, { -2330, 900 }, { -1300, 2330 }, { 1500, 2330 }, { 2330, 1200 }, { 2330, -500 }, { 2330, -1750 }, { 1300, -2330 }, { -1400, -2330 } }) do
		if free(q[1], q[2], 14) then
			Kit.watchtower(home(q[1], q[2]), face(q[1], q[2], q[1] * 2, q[2] * 2), ROOFS[i % 3 + 1])
			table.insert(taken, { x = q[1], z = q[2], r = 20 })
		end
	end
	-- a ponte grande do canal, alta para os navios passarem por baixo
	local b = Terras.Bridge
	local _, bridge = newModel(sea, "TerraPonte", (b.X1 + b.X2) / 2, b.Z)
	Pecas.arch(bridge, V(b.X1, 0.2, b.Z), V(b.X2, 0.2, b.Z), b.Width, b.Rise, VERMILION, nil)
	for side = -1, 1, 2 do
		local x = (b.X1 + b.X2) / 2 + side * 62
		local t = (x - b.X1) / (b.X2 - b.X1)
		local deck = 0.2 + b.Rise * 4 * t * (1 - t)
		for z = -1, 1, 2 do -- torres que descem até o fundo do canal
			Kit.block(bridge, "BridgeTower", V(8, deck + 128 + 30, 8), CF(x, (deck + 30 - 128) / 2, b.Z + z * (b.Width / 2 + 5)), rgb(150, 56, 48), M.Wood)
			Kit.block(bridge, "TowerFoot", V(18, 96, 18), CF(x, -78, b.Z + z * (b.Width / 2 + 5)), STONE, M.Rock)
			Kit.pyramid(bridge, "TowerCap", CF(x, deck + 30, b.Z + z * (b.Width / 2 + 5)), 7, 7, rgb(52, 66, 86), M.Slate)
		end
		Kit.block(bridge, "TowerBeam", V(5, 4, b.Width + 12), CF(x, deck + 24, b.Z), VERMILION, M.Wood)
		Kit.block(bridge, "TowerBeam", V(6, 1.4, b.Width + 20), CF(x, deck + 27.4, b.Z), rgb(52, 66, 86), M.Slate)
		for z = -1, 1, 2 do
			Kit.stoneLantern(bridge, at(if side < 0 then b.X1 - 8 else b.X2 + 8, b.Z + z * (b.Width / 2 + 5)), LAMP, STONE)
		end
	end

	----------------------------------------------------------------------------
	-- MATA: uma árvore por quadra sorteada; em cada canto da ilha, a espécie daquele canto. Onde o sorteio é baixo fica campina
	----------------------------------------------------------------------------
	local GREENS = { rgb(98, 164, 74), rgb(84, 146, 66), rgb(116, 176, 84) }
	local AUTUMN = { rgb(222, 122, 58), rgb(234, 164, 72), rgb(196, 78, 52), rgb(150, 150, 70) }
	local DEEP = { rgb(62, 118, 58), rgb(72, 130, 64), rgb(54, 104, 58) }
	local PINE = { rgb(52, 112, 74), rgb(62, 126, 82), rgb(44, 98, 70) }
	local STEP = 66
	local trees = 0
	for gx = -Terras.Half, Terras.Half, STEP do
		for gz = -Terras.Half, Terras.Half, STEP do
			local x, z = gx + rng:NextNumber(0, STEP * 0.85), gz + rng:NextNumber(0, STEP * 0.85)
			local dense = math.noise(x / 270, z / 270, 31.7) + rng:NextNumber(-0.22, 0.22)
			local pick = rng:NextInteger(1, 12)
			if not free(x, z, 9) then
				continue
			end
			local p = at(x, z)
			local steep = math.max(math.abs(Terras.ground(x + 6, z) - p.Y), math.abs(Terras.ground(x, z + 6) - p.Y)) / 6
			if steep > 0.8 or p.Y > 150 then
				continue
			end
			local d, kind = home(x, z), Terras.forest(x, z)
			p -= V(0, 0.4 + steep * 2, 0)
			if dense > -0.12 or kind == "Gigante" then
				local s = rng:NextNumber(2.3, 3.3)
				if kind == "Pinheiro" then
					Kit.pine(d, p, s * 0.95, PINE[pick % 3 + 1])
				elseif kind == "Outono" then
					Kit.wild(d, p, s * rng:NextNumber(0.9, 1.1), s, AUTUMN[pick % 4 + 1], BARK)
				elseif kind == "Gigante" then
					Kit.wild(d, p, s * 1.15, s * 1.35, DEEP[pick % 3 + 1], BARK)
				elseif kind == "Rosa" and pick <= 7 then
					Kit.wild(d, p, s, s * 0.85, PINKS[pick % 3 + 1], rgb(98, 66, 58))
				elseif kind == "Litoral" and Terras.inland(x, z) < 190 then
					if pick <= 5 then
						SeaProps.palm(d, p, rng:NextNumber(1.4, 1.9))
					end
				else
					Kit.wild(d, p, s * rng:NextNumber(0.9, 1.15), s, GREENS[pick % 3 + 1], BARK)
				end
				trees += 1
			elseif pick <= 3 then -- campina: moitas, pedras e flores
				Kit.bush(d, p + V(0, 0.4, 0), rng:NextNumber(1.4, 2.4), GREENS[pick], PINKS[pick])
			elseif pick == 4 then
				Kit.boulder(d, p, rng:NextNumber(1.6, 3.4), rgb(134, 126, 118), rgb(96, 146, 78))
			elseif pick <= 7 then
				for _ = 1, 3 do
					local q = at(x + rng:NextNumber(-8, 8), z + rng:NextNumber(-8, 8))
					Kit.flowers(d, q, if pick == 5 then rgb(255, 210, 90) elseif pick == 6 then rgb(255, 150, 190) else rgb(170, 150, 255))
				end
			elseif pick == 8 then
				Wonders.tallGrass(d, p, 1.6, rgb(112, 170, 78))
			end
		end
	end
	TerraBuilder.Trees = trees
end

TerraBuilder.Trees = 0
-- cais da terra grande: lugar em que a costa fica na linha reta que sai da região. Out = para onde ele aponta
TerraBuilder.Docks = {
	{ Id = "Pescadores", X = -1960, Z = 2150, OutX = 0, OutZ = 1 },
	{ Id = "PortoSol", X = 1920, Z = 2150, OutX = 0, OutZ = 1 },
	{ Id = "Poente", X = -2280, Z = 0, OutX = -1, OutZ = 0 },
}

function TerraBuilder.build(sea: Instance)
	table.clear(taken)
	for _, place in ipairs(Terras.Places) do
		local s = siteOf(place, sea)
		BUILD[place.Id](s)
		task.wait()
	end
	wayside(sea)
end

return TerraBuilder
