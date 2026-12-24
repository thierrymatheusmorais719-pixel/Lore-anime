--!strict
-- MapKit (ModuleScript) — ServerScriptService > World > MapKit
-- Peças prontas do cenário: telhados japoneses, casas, pagode, castelo, árvores, pedras, lago, ponte, torii...
-- Tudo é montado com Parts, cunhas (WedgePart/CornerWedgePart) e materiais que já vêm no Roblox: nenhum asset externo.
-- Quem usa é o MapBuilder. Nas construções, a FRENTE é o lado -Z do CFrame recebido.

local SeaConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("SeaConfig"))
local Kit = {}

local rng = Random.new(2024)
Kit.rng = rng

local V = Vector3.new
local CF = CFrame.new
local M = Enum.Material
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local rgb = Color3.fromRGB

local WOOD, DARK_WOOD, STONE = rgb(134, 88, 54), rgb(74, 48, 36), rgb(150, 146, 140)
local PAPER = rgb(255, 214, 150)
local GOLD = rgb(236, 186, 70)

local function shade(c: Color3, k: number): Color3 -- k > 0 clareia, k < 0 escurece
	return if k >= 0 then c:Lerp(WHITE, k) else c:Lerp(BLACK, -k)
end
Kit.shade = shade

local function vary(c: Color3, k: number): Color3
	return shade(c, rng:NextNumber(-k, k))
end

--------------------------------------------------------------------------------
-- FORMAS BÁSICAS
--------------------------------------------------------------------------------
local function setup(p: any, parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): any
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = V(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.CastShadow = math.max(size.X, size.Y, size.Z) > 2.5 -- peça miúda sem sombra: pesa menos
	p.Parent = parent
	return p
end

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	return setup(Instance.new("Part"), parent, name, size, cf, color, mat)
end
Kit.block = block

local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): WedgePart
	return setup(Instance.new("WedgePart"), parent, name, size, cf, color, mat)
end

Kit.wedge = wedge

-- aumenta uma construção pronta em volta do pé dela (`cf`): tamanho, lugar, luzes e pontos de encaixe
Kit.HouseScale = 1.35 -- as casas são este tanto maiores que o desenho original
function Kit.enlarge(model: Instance, cf: CFrame, k: number)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local rel = cf:ToObjectSpace(d.CFrame)
			d.Size *= k
			d.CFrame = cf * CFrame.new(rel.Position * k) * rel.Rotation
		elseif d:IsA("Attachment") then
			d.Position *= k
		elseif d:IsA("PointLight") or d:IsA("SpotLight") then
			d.Range = math.min(60, d.Range * k)
		end
	end
end

-- só enfeite: não segura o jogador nem entra nas buscas de parede
local function ghost(p: any): any
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	return p
end
Kit.ghost = ghost

-- disco/coluna em pé: `cf` é o centro da base
local function disc(parent: Instance, name: string, height: number, diameter: number, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = block(parent, name, V(height, diameter, diameter), cf * CF(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), color, mat)
	p.Shape = Enum.PartType.Cylinder
	return p
end
Kit.disc = disc

-- cilindro de um ponto a outro (galhos, vigas, cordas)
local function limb(parent: Instance, name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, mat: Enum.Material): Part
	local d = b - a
	local up = if math.abs(d.Unit.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
	local p = block(parent, name, V(d.Magnitude, diameter, diameter), CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0), color, mat)
	p.Shape = Enum.PartType.Cylinder
	return p
end
Kit.limb = limb

-- elipsoide (copas, moitas, flores)
local function blob(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = ghost(block(parent, name, size, cf, color, mat or M.LeafyGrass))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end
Kit.blob = blob

local function pointLight(host: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = host
end
Kit.pointLight = pointLight

-- Tronco de pirâmide: meia largura a (X) e b (Z) na base, `inset` a menos no topo. cf = centro da base
local function frustum(parent: Instance, name: string, cf: CFrame, a: number, b: number, h: number, inset: number, color: Color3, mat: Enum.Material)
	local ta, tb = a - inset, b - inset
	local up = cf * CF(0, h / 2, 0)
	if ta > 0.05 and tb > 0.05 then
		block(parent, name, V(ta * 2, h, tb * 2), up, color, mat)
	end
	for side = 0, 3 do
		local turn = up * CFrame.Angles(0, side * math.pi / 2, 0)
		local along, out = if side % 2 == 0 then ta else tb, if side % 2 == 0 then b else a
		if along > 0.05 then
			wedge(parent, name, V(along * 2, h, inset), turn * CF(0, 0, -(out - inset / 2)), color, mat)
		end
		-- quina: a ponta alta do CornerWedge fica em (+X, -Z), virada para dentro
		local x, z = if side % 2 == 0 then a else b, if side % 2 == 0 then b else a
		setup(Instance.new("CornerWedgePart"), parent, name, V(inset, h, inset), turn * CF(-(x - inset / 2), 0, z - inset / 2), color, mat)
	end
end
Kit.frustum = frustum

local function pyramid(parent: Instance, name: string, cf: CFrame, half: number, h: number, color: Color3, mat: Enum.Material)
	frustum(parent, name, cf, half, half, h, half, color, mat)
end
Kit.pyramid = pyramid

--------------------------------------------------------------------------------
-- TELHADOS
--------------------------------------------------------------------------------
-- Fileiras de telhas em relevo numa água do telhado. `turn` = centro da base, descida para -Z
local function tileRows(parent: Instance, turn: CFrame, halfTop: number, halfBase: number, out: number, inset: number, h: number, color: Color3)
	local n = math.floor(halfBase * 2 / 4.2)
	for i = 0, n do
		local x = -halfBase + halfBase * 2 * (i + 0.5) / (n + 1)
		-- nas pontas a fileira começa mais embaixo, acompanhando a quina
		local cut = math.clamp((math.abs(x) - halfTop) / math.max(halfBase - halfTop, 0.01), 0, 0.9)
		local top = turn:PointToWorldSpace(V(x, h * (1 - cut) + 0.05, -(out - inset) - inset * cut))
		local low = turn:PointToWorldSpace(V(x, 0.08, -out - 0.1))
		ghost(limb(parent, "TileRow", top, low, 0.55, color, M.ClayRoofTiles))
	end
end

-- Aba de telhado: beiral de madeira, telhas inclinadas e quinas que viram para cima
local function eaves(parent: Instance, cf: CFrame, a: number, b: number, h: number, inset: number, roof: Color3, trim: Color3)
	block(parent, "Eave", V(a * 2 - 0.6, 0.35, b * 2 - 0.6), cf * CF(0, -0.17, 0), DARK_WOOD, M.Wood)
	frustum(parent, "RoofTiles", cf, a, b, h, inset, roof, M.ClayRoofTiles)
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			local top = cf:PointToWorldSpace(V(sx * (a - inset), h + 0.1, sz * (b - inset)))
			local corner = cf:PointToWorldSpace(V(sx * a, 0.15, sz * b))
			local tip = cf:PointToWorldSpace(V(sx * (a + 1.1), 1.2, sz * (b + 1.1)))
			limb(parent, "HipRidge", top, corner, 0.55, trim, M.SmoothPlastic)
			limb(parent, "HipTip", corner, tip, 0.45, trim, M.SmoothPlastic)
		end
	end
	for side = 0, 3 do -- friso claro na borda
		local len, out = if side % 2 == 0 then a else b, if side % 2 == 0 then b else a
		local turn = cf * CFrame.Angles(0, side * math.pi / 2, 0)
		block(parent, "EaveTrim", V(len * 2, 0.3, 0.3), turn * CF(0, 0.02, -out), trim, M.SmoothPlastic)
		tileRows(parent, turn, len - inset, len, out, inset, h, shade(roof, 0.12))
	end
end

-- Telhado completo: aba suave embaixo e duas águas íngremes em cima, com cumeeira
local function roofTop(parent: Instance, cf: CFrame, a: number, b: number, height: number, roof: Color3, trim: Color3, plaster: Color3)
	local inset, low = b * 0.5, height * 0.36
	eaves(parent, cf, a, b, low, inset, roof, trim)
	local ta, tb, h = a - inset + 0.6, b - inset + 0.4, height - low
	for side = 0, 1 do
		local turn = cf * CF(0, low - 0.05, 0) * CFrame.Angles(0, side * math.pi, 0)
		wedge(parent, "RoofTiles", V(ta * 2, h, tb), turn * CF(0, h / 2, -tb / 2), roof, M.ClayRoofTiles)
		wedge(parent, "GableWall", V(ta * 2 + 0.3, h * 0.72, tb * 0.72), turn * CF(0, h * 0.36, -tb * 0.36), plaster, M.Plaster)
		tileRows(parent, turn, ta, ta, tb, tb, h, shade(roof, 0.12))
		for sx = -1, 1, 2 do -- tábuas do beiral lateral
			limb(parent, "Barge", turn:PointToWorldSpace(V(sx * (ta + 0.1), h + 0.1, 0)), turn:PointToWorldSpace(V(sx * (ta + 0.1), -0.1, -tb)), 0.6, trim, M.SmoothPlastic)
		end
	end
	local y = low + h + 0.25
	limb(parent, "Ridge", cf:PointToWorldSpace(V(-ta - 0.5, y, 0)), cf:PointToWorldSpace(V(ta + 0.5, y, 0)), 1, trim, M.SmoothPlastic)
	for sx = -1, 1, 2 do
		limb(parent, "RidgeHorn", cf:PointToWorldSpace(V(sx * (ta + 0.3), y, 0)), cf:PointToWorldSpace(V(sx * (ta + 1.6), y + 1.6, 0)), 0.7, trim, M.SmoothPlastic)
	end
end

--------------------------------------------------------------------------------
-- PAREDES E CASAS
--------------------------------------------------------------------------------
-- Janela de papel com treliça, encostada na face (cf = centro da janela, frente -Z)
local function window(parent: Instance, cf: CFrame, w: number, h: number, glow: Color3, frame: Color3)
	block(parent, "WindowFrame", V(w + 0.7, h + 0.7, 0.4), cf, frame, M.Wood)
	ghost(block(parent, "WindowPaper", V(w, h, 0.5), cf, glow, M.Neon)).Transparency = 0.15
	block(parent, "WindowBar", V(0.2, h, 0.65), cf, frame, M.Wood)
	block(parent, "WindowBar", V(w, 0.2, 0.62), cf, frame, M.Wood)
end

-- Andar: paredes, pilares nas faces, vigas e janelas. skipFront = sem janela na frente (porta)
local function storey(parent: Instance, cf: CFrame, a: number, b: number, h: number, wall: Color3, frame: Color3, glow: Color3, skipFront: boolean)
	block(parent, "Walls", V(a * 2, h, b * 2), cf * CF(0, h / 2, 0), wall, M.Plaster)
	block(parent, "Wainscot", V(a * 2 + 0.2, h * 0.28, b * 2 + 0.2), cf * CF(0, h * 0.14, 0), shade(frame, 0.1), M.WoodPlanks)
	for _, y in ipairs({ 0.2, h - 0.35 }) do
		block(parent, "Beam", V(a * 2 + 0.7, 0.6, b * 2 + 0.7), cf * CF(0, y, 0), frame, M.Wood)
	end
	for side = 0, 3 do
		local face = cf * CFrame.Angles(0, side * math.pi / 2, 0)
		local len, out = if side % 2 == 0 then a else b, if side % 2 == 0 then b else a
		local bays = math.max(1, math.floor(len * 2 / 6 + 0.5))
		for i = 0, bays - 1 do
			local x = -len + len * 2 * i / bays
			block(parent, "Post", V(0.8, h, 0.8), face * CF(x, h / 2, -out), frame, M.Wood)
			if not (skipFront and side == 0) then
				window(parent, face * CF(x + len / bays, h * 0.58, -out - 0.12), math.min(3.4, len * 2 / bays - 1.8), h * 0.38, glow, frame)
			end
		end
	end
end

Kit.storey = storey
Kit.eaves = eaves
Kit.roofTop = roofTop

local function paperLantern(parent: Instance, pos: Vector3, color: Color3, size: number)
	limb(parent, "LanternCord", pos + V(0, size * 1.3, 0), pos, 0.1, DARK_WOOD, M.Fabric)
	local lamp = blob(parent, "PaperLantern", V(size, size * 1.3, size), CF(pos), color, M.Neon)
	disc(parent, "LanternCap", 0.2, size * 0.55, CF(pos + V(0, size * 0.55, 0)), DARK_WOOD, M.Wood)
	disc(parent, "LanternCap", 0.2, size * 0.55, CF(pos - V(0, size * 0.72, 0)), DARK_WOOD, M.Wood)
	pointLight(lamp, color, 14, 1.2)
end
Kit.paperLantern = paperLantern

export type HouseStyle = { w: number, d: number, floors: number, wall: Color3, roof: Color3, trim: Color3, cloth: Color3 }

function Kit.house(parent: Instance, cf: CFrame, s: HouseStyle)
	local m = Instance.new("Model")
	m.Name = "House"
	local a, b = s.w / 2, s.d / 2
	-- fundação de pedra, varanda e degraus
	block(m, "Foundation", V(s.w + 1.6, 1.4, s.d + 1.6), cf * CF(0, 0.7, 0), STONE, M.Cobblestone)
	block(m, "Porch", V(s.w + 1.6, 0.4, 4.4), cf * CF(0, 1.2, -b - 2.6), WOOD, M.WoodPlanks)
	for i = 0, 2 do
		block(m, "Step", V(5, 0.45, 1.2), cf * CF(0, 0.25 + i * 0.42, -b - 6.6 + i * 0.9), STONE, M.Slate)
	end
	local floor = cf * CF(0, 1.4, 0)
	storey(m, floor, a, b, 8.6, s.wall, DARK_WOOD, PAPER, true)
	-- frente: porta de correr no meio, janelas largas dos lados, pano (noren) e lanternas
	for sx = -1, 1, 2 do
		window(m, floor * CF(sx * 1.35, 3.4, -b - 0.15), 2.5, 6, PAPER, DARK_WOOD)
		window(m, floor * CF(sx * (a * 0.62 + 0.6), 4.8, -b - 0.15), a * 0.5, 3.4, PAPER, DARK_WOOD)
		ghost(block(m, "Noren", V(2.4, 2, 0.12), floor * CF(sx * 1.35, 6.3, -b - 0.7) * CFrame.Angles(math.rad(-6), 0, 0), s.cloth, M.Fabric))
		for i = 0, 1 do -- pilares e guarda-corpo da varanda
			block(m, "PorchPost", V(0.6, 7.4, 0.6), cf * CF(sx * (3.2 + i * (a - 2.8)), 4.9, -b - 4.4), DARK_WOOD, M.Wood)
		end
		block(m, "Rail", V(a - 2.8, 0.3, 0.3), cf * CF(sx * (a / 2 + 1.8), 3.1, -b - 4.4), DARK_WOOD, M.Wood)
		block(m, "Rail", V(a - 2.8, 0.25, 0.2), cf * CF(sx * (a / 2 + 1.8), 2.2, -b - 4.4), DARK_WOOD, M.Wood)
		paperLantern(m, (cf * CF(sx * 3.2, 6.6, -b - 5.2)).Position, rgb(255, 120, 80), 1.3)
	end
	-- telhadinho da varanda
	wedge(m, "PorchRoof", V(s.w + 3, 1.9, 5.4), cf * CF(0, 9.4, -b - 2.9), s.roof, M.ClayRoofTiles)
	tileRows(m, cf * CF(0, 8.45, 0), a + 1.5, a + 1.5, b + 5.6, 5.4, 1.9, shade(s.roof, 0.12))
	block(m, "EaveTrim", V(s.w + 3, 0.35, 0.35), cf * CF(0, 8.5, -b - 5.6), s.trim, M.SmoothPlastic)
	local top = floor * CF(0, 8.6, 0)
	if s.floors >= 2 then
		eaves(m, top, a + 2.2, b + 2.2, 2, 4, s.roof, s.trim)
		a, b = a - 2.2, b - 2.2
		storey(m, top * CF(0, 1.6, 0), a, b, 6.6, s.wall, DARK_WOOD, PAPER, false)
		top *= CF(0, 8.2, 0)
	end
	roofTop(m, top, a + 2.6, b + 2.6, 7, s.roof, s.trim, s.wall)
	Kit.enlarge(m, cf, Kit.HouseScale)
	m.Parent = parent
end

-- Pagode: andares que diminuem, cada um com aba de telhado, e um pináculo dourado
function Kit.pagoda(parent: Instance, cf: CFrame, floors: number, half: number, wall: Color3, frame: Color3, roof: Color3, trim: Color3, glow: Color3)
	local m = Instance.new("Model")
	m.Name = "Pagoda"
	frustum(m, "StoneBase", cf, half + 7, half + 7, 3, 1.6, STONE, M.Limestone)
	for i = 1, 4 do
		block(m, "Step", V(9, 0.8, 1.4), cf * CF(0, 0.4 + (i - 1) * 0.72, -half - 11.4 + i * 1.3), shade(STONE, 0.12), M.Limestone)
	end
	local y = 3
	for i = 1, floors do
		local a = half - (i - 1) * (half * 0.5 / floors)
		storey(m, cf * CF(0, y, 0), a, a, 8, wall, frame, glow, i == 1)
		if i == 1 then
			for sx = -1, 1, 2 do
				block(m, "GreatDoor", V(3, 6.4, 0.5), cf * CF(sx * 1.6, y + 3.4, -a - 0.25), shade(frame, -0.25), M.WoodPlanks)
				ghost(blob(m, "Knob", V(0.7, 0.7, 0.4), cf * CF(sx * 0.6, y + 3.4, -a - 0.6), GOLD, M.Metal))
				paperLantern(m, (cf * CF(sx * 5, y + 5.4, -a - 2.4)).Position, glow, 1.5)
			end
		else
			for side = 0, 3 do -- guarda-corpo do balcão
				local face = cf * CF(0, y, 0) * CFrame.Angles(0, side * math.pi / 2, 0)
				block(m, "Balustrade", V(a * 2 + 2.6, 0.3, 0.3), face * CF(0, 2.1, -a - 1.3), frame, M.Wood)
			end
		end
		y += 8
		if i < floors then
			eaves(m, cf * CF(0, y, 0), a + 4.6, a + 4.6, 2.8, 5.4, roof, trim)
			y += 2.4
		else
			eaves(m, cf * CF(0, y, 0), a + 4.6, a + 4.6, 2.4, 4.6, roof, trim)
			pyramid(m, "RoofTiles", cf * CF(0, y + 2.35, 0), a + 0.2, 6.4, roof, M.ClayRoofTiles)
			local tip = cf * CF(0, y + 8, 0)
			disc(m, "Spire", 11, 0.6, tip, GOLD, M.Metal)
			for k = 0, 4 do
				disc(m, "SpireRing", 0.35, 3 - k * 0.45, tip * CF(0, 1.8 + k * 1.3, 0), GOLD, M.Metal)
			end
			blob(m, "SpireJewel", V(1.5, 1.9, 1.5), tip * CF(0, 11.4, 0), glow, M.Neon)
		end
	end
	m.Parent = parent
end

-- Castelo: muralha inclinada, escadaria, 4 andares com empenas e ouro
function Kit.castle(parent: Instance, cf: CFrame, wall: Color3, roof: Color3, glow: Color3)
	local m = Instance.new("Model")
	m.Name = "Castle"
	local frame = rgb(38, 24, 44)
	frustum(m, "Rampart", cf, 36, 24, 10, 5, rgb(86, 78, 96), M.Cobblestone)
	block(m, "RampartTop", V(63, 0.8, 39), cf * CF(0, 10.2, 0), rgb(60, 50, 70), M.Slate)
	for i = 0, 11 do
		block(m, "Step", V(16, 0.95, 1.6), cf * CF(0, 0.45 + i * 0.88, -33.5 + i * 1.3), rgb(120, 108, 130), M.Slate)
	end
	for sx = -1, 1, 2 do -- rampas da escadaria com pilares dourados
		wedge(m, "StairSide", V(1.6, 11.4, 16.4), cf * CF(sx * 8.8, 5.7, -26), rgb(70, 60, 82), M.Slate)
		block(m, "StairPillar", V(2.6, 5, 2.6), cf * CF(sx * 8.8, 2.5, -35.4), frame, M.Slate)
		pyramid(m, "PillarTop", cf * CF(sx * 8.8, 5, -35.4), 1.7, 1.8, GOLD, M.Metal)
	end
	local y = 10.6
	for i = 1, 4 do
		local a, b, h = 27 - (i - 1) * 5.6, 16 - (i - 1) * 3, 9 - i * 0.4
		local base = cf * CF(0, y, 0)
		storey(m, base, a, b, h, wall, frame, glow, i == 1)
		block(m, "GoldBand", V(a * 2 + 0.9, 0.35, b * 2 + 0.9), base * CF(0, h - 0.95, 0), GOLD, M.Metal)
		if i == 1 then
			for sx = -1, 1, 2 do
				block(m, "Gate", V(4, 7, 0.6), base * CF(sx * 2.05, 3.5, -b - 0.3), rgb(120, 24, 36), M.WoodPlanks)
				for k = 0, 2 do
					block(m, "GateBand", V(4, 0.4, 0.8), base * CF(sx * 2.05, 1.2 + k * 2.3, -b - 0.3), GOLD, M.Metal)
				end
				for k = 0, 1 do
					window(m, base * CF(sx * (9.5 + k * 9.5), h * 0.55, -b - 0.15), 5, 4, glow, frame)
				end
				-- estandarte no paredão
				ghost(block(m, "Banner", V(4.6, 9, 0.2), cf * CF(sx * 21, 6.6, -22.6) * CFrame.Angles(math.rad(-26), 0, 0), rgb(170, 22, 40), M.Fabric))
				ghost(block(m, "BannerTrim", V(4.8, 0.5, 0.3), cf * CF(sx * 21, 2.4, -24.9) * CFrame.Angles(math.rad(-26), 0, 0), GOLD, M.Metal))
			end
		end
		y += h
		if i < 4 then
			eaves(m, cf * CF(0, y, 0), a + 4, b + 4, 3.4, 7, roof, GOLD)
			-- empena triangular na frente e atrás
			for side = 0, 1 do
				local face = cf * CFrame.Angles(0, side * math.pi, 0) * CF(0, y + 0.3, -b - 1.4)
				for sx = -1, 1, 2 do
					local turn = face * CFrame.Angles(0, sx * math.pi / 2, 0)
					local half = 8.4 - i * 1.4
					wedge(m, "Gable", V(5, half * 0.72, half), turn * CF(0, half * 0.36, -half / 2), roof, M.ClayRoofTiles)
					wedge(m, "GableWall", V(5.3, half * 0.5, half * 0.7), turn * CF(0, half * 0.25, -half * 0.35), wall, M.Plaster)
				end
				blob(m, "Crest", V(1.8, 1.8, 0.5), face * CF(0, (8.4 - i * 1.4) * 0.3, -2.8), GOLD, M.Metal)
			end
			y += 2.8
		else
			roofTop(m, cf * CF(0, y, 0), a + 4, b + 4, 9, roof, GOLD, wall)
		end
	end
	m.Parent = parent
end

-- Muro com telhadinho, de a até b
function Kit.wall(parent: Instance, a: Vector3, b: Vector3, height: number, wall: Color3, roof: Color3)
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	block(parent, "WallBase", V(len, 1.4, 2.6), cf * CF(0, 0.7, 0), STONE, M.Cobblestone)
	block(parent, "Wall", V(len, height, 1.8), cf * CF(0, height / 2, 0), wall, M.Plaster)
	for side = 0, 1 do
		wedge(parent, "WallRoof", V(len + 0.4, 1.4, 1.9), cf * CF(0, height + 0.7, 0) * CFrame.Angles(0, side * math.pi, 0) * CF(0, 0, -0.95), roof, M.ClayRoofTiles)
	end
	block(parent, "WallPost", V(1.4, height + 0.6, 2.4), cf * CF(-len / 2, height / 2, 0), DARK_WOOD, M.Wood)
end

--------------------------------------------------------------------------------
-- TORII, LANTERNA DE PEDRA, COLUNA, PORTAL
--------------------------------------------------------------------------------
function Kit.torii(parent: Instance, cf: CFrame, color: Color3)
	local m = Instance.new("Model")
	m.Name = "Torii"
	local cap = rgb(40, 34, 44)
	local function w(x: number, y: number, z: number): Vector3
		return cf:PointToWorldSpace(V(x, y, z))
	end
	for sx = -1, 1, 2 do
		disc(m, "ToriiFoot", 1.6, 4, cf * CF(sx * 9.4, 0, 0), STONE, M.Slate)
		limb(m, "ToriiPost", w(sx * 9.4, 0.5, 0), w(sx * 8.4, 18.5, 0), 2.1, color, M.SmoothPlastic)
		disc(m, "ToriiBand", 1.6, 2.6, cf * CF(sx * 9.33, 1.6, 0), cap, M.SmoothPlastic)
		-- viga de cima: o meio reto e as pontas curvando para o alto
		for k, seg in ipairs({ { 0, 6.5, 19.2, 19.5 }, { 6.5, 11, 19.5, 20.3 }, { 11, 14.2, 20.3, 21.8 } }) do
			local a, b = V(sx * seg[1], seg[3], 0), V(sx * seg[2], seg[4], 0)
			local mid, d = (a + b) / 2, b - a
			local turn = cf * CF(mid) * CFrame.Angles(0, 0, math.atan2(d.Y * sx, math.abs(d.X)))
			block(m, "ToriiTop", V(d.Magnitude + 0.3, 1.5, 2.4 + k * 0.02), turn, color, M.SmoothPlastic)
			block(m, "ToriiCap", V(d.Magnitude + 0.4, 0.7, 3.4 + k * 0.02), turn * CF(0, 1.05, 0), cap, M.SmoothPlastic)
		end
	end
	block(m, "ToriiBar", V(22, 1.3, 1.4), cf * CF(0, 14.6, 0), color, M.SmoothPlastic)
	block(m, "ToriiTablet", V(2.6, 3.4, 1.7), cf * CF(0, 16.9, 0), GOLD, M.Metal)
	block(m, "ToriiTablet", V(1.8, 2.5, 1.9), cf * CF(0, 16.9, 0), cap, M.SmoothPlastic)
	-- corda sagrada com papéis
	local last = w(-8.2, 13.4, 0)
	for i = 1, 6 do
		local x = -8.2 + 16.4 * i / 6
		local p = w(x, 13.4 - 1.5 * (1 - (x / 8.2) ^ 2), 0)
		ghost(limb(m, "Rope", last, p, 0.6, rgb(226, 204, 150), M.Fabric))
		if i < 6 then
			for k = 0, 1 do
				ghost(block(m, "Shide", V(0.7, 1, 0.08), CF(p) * cf.Rotation * CF(k * 0.35 - 0.15, -0.8 - k * 0.8, 0), rgb(250, 250, 245), M.SmoothPlastic))
			end
		end
		last = p
	end
	m.Parent = parent
end

function Kit.stoneLantern(parent: Instance, pos: Vector3, glow: Color3, stone: Color3)
	local m = Instance.new("Model")
	m.Name = "Lantern"
	local cf = CF(pos) * CFrame.Angles(0, rng:NextNumber(-0.1, 0.1), 0)
	disc(m, "Foot", 0.6, 3.2, cf, shade(stone, -0.12), M.Slate)
	disc(m, "Foot", 0.5, 2.3, cf * CF(0, 0.6, 0), stone, M.Slate)
	disc(m, "Post", 3, 1.1, cf * CF(0, 1, 0), stone, M.Slate)
	block(m, "Shelf", V(2.5, 0.5, 2.5), cf * CF(0, 4.2, 0), stone, M.Slate)
	local lamp = block(m, "Lamp", V(1.4, 1.5, 1.4), cf * CF(0, 5.2, 0), glow, M.Neon)
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			block(m, "LampPost", V(0.4, 1.5, 0.4), cf * CF(sx * 0.8, 5.2, sz * 0.8), stone, M.Slate)
		end
	end
	pyramid(m, "Roof", cf * CF(0, 5.95, 0), 1.9, 1.3, shade(stone, -0.2), M.Slate)
	blob(m, "Finial", V(0.7, 0.9, 0.7), cf * CF(0, 7.4, 0), stone, M.Slate)
	pointLight(lamp, glow, 16, 1.6)
	m.Parent = parent
end

function Kit.column(parent: Instance, pos: Vector3, height: number, color: Color3, trim: Color3, broken: boolean)
	local cf = CF(pos)
	block(parent, "ColumnBase", V(6.4, 1, 6.4), cf * CF(0, 0.5, 0), shade(color, -0.12), M.Marble)
	disc(parent, "ColumnBase", 0.9, 5.4, cf * CF(0, 1, 0), trim, M.Marble)
	disc(parent, "Column", height - 1.9, 4, cf * CF(0, 1.9, 0), color, M.Marble)
	for i = 0, 7 do -- caneluras
		local a = i / 8 * math.pi * 2
		disc(parent, "Flute", height - 2.2, 0.7, cf * CF(math.cos(a) * 1.9, 2, math.sin(a) * 1.9), shade(color, 0.25), M.Marble)
	end
	if broken then
		block(parent, "ColumnBreak", V(3, 1.6, 3), cf * CF(0.3, height, 0) * CFrame.Angles(0.35, 0.5, 0.3), shade(color, -0.1), M.Marble)
		limb(parent, "FallenDrum", pos + V(5, 1.9, 3), pos + V(11, 1.9, 7), 3.8, color, M.Marble)
		return
	end
	disc(parent, "Capital", 0.8, 5, cf * CF(0, height, 0), trim, M.Marble)
	block(parent, "Capital", V(5.6, 0.7, 5.6), cf * CF(0, height + 1.1, 0), shade(color, -0.08), M.Marble)
	block(parent, "Capital", V(6.6, 0.6, 6.6), cf * CF(0, height + 1.7, 0), color, M.Marble)
end

-- Portal redondo de pedra com anel de luz. Devolve a peça "Portal" (a que o jogador toca).
function Kit.portal(parent: Instance, cf: CFrame, accent: Color3): Part
	local m = Instance.new("Model")
	m.Name = "PortalFrame"
	local stone, violet = rgb(92, 84, 110), rgb(150, 90, 255)
	block(m, "PortalStep", V(24, 0.7, 11), cf * CF(0, 0.35, 0), shade(stone, -0.1), M.Slate)
	block(m, "PortalStep", V(20, 0.7, 7), cf * CF(0, 1.05, 0), stone, M.Slate)
	local R, N = 8.6, 16
	for i = 0, N - 1 do
		local a = i / N * math.pi * 2
		local at = cf * CF(math.cos(a) * R, 10 + math.sin(a) * R, 0) * CFrame.Angles(0, 0, a)
		block(m, "PortalStone", V(2.8, R * 2 * math.pi / N + 0.5, 2.8 + (i % 2) * 0.5), at, vary(stone, 0.08), M.Slate)
		block(m, "PortalGlow", V(0.4, R * 2 * math.pi / N * 0.9, 1.6), at * CF(-1.5, 0, 0), accent, M.Neon)
		if i % 4 == 0 then
			block(m, "PortalGem", V(1.3, 1.3, 3.8), at * CFrame.Angles(0, 0, math.rad(45)), accent, M.Neon)
		end
	end
	for k, size in ipairs({ 14.2, 10.4, 6 }) do -- redemoinho: discos de luz, mais claros no centro
		local d = ghost(block(m, "PortalSwirl", V(0.2 + k * 0.12, size, size), cf * CF(0, 10, 0) * CFrame.Angles(0, math.rad(90), 0), shade(violet, (k - 1) * 0.28), M.Neon))
		d.Shape = Enum.PartType.Cylinder
		d.Transparency = 0.45
	end
	m.Parent = parent
	local touch = block(parent, "Portal", V(12, 14, 2), cf * CF(0, 9, 0), violet, M.SmoothPlastic)
	touch.Transparency = 1
	touch.CanCollide = false
	touch.CastShadow = false
	local e = Instance.new("ParticleEmitter")
	e.Name = "PortalSparks"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(shade(violet, 0.4))
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.8), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(1, 2)
	e.Rate = 14
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = touch
	pointLight(touch, violet, 26, 2)
	return touch
end

-- Plataforma redonda de chegada (o Spawn invisível fica em cima; altura 1)
function Kit.landing(parent: Instance, pos: Vector3, accent: Color3, stone: Color3)
	local cf = CF(pos)
	disc(parent, "LandingStep", 0.5, 25, cf, shade(stone, -0.15), M.Slate)
	disc(parent, "Landing", 1, 21, cf, stone, M.Slate)
	disc(parent, "LandingRing", 1.03, 18.6, cf, accent, M.Neon)
	disc(parent, "Landing", 1.06, 17.4, cf, shade(stone, 0.08), M.Limestone)
	for k = 0, 1 do -- estrela de luz no centro
		for i = 0, 2 do
			local a = i / 3 * math.pi * 2 + k * math.pi / 3
			block(parent, "LandingRune", V(12.6, 0.1, 0.35), cf * CFrame.Angles(0, a, 0) * CF(0, 1.06 + k * 0.01, 3.65), accent, M.Neon)
		end
	end
	disc(parent, "LandingCore", 1.1, 4, cf, accent, M.Neon)
end

--------------------------------------------------------------------------------
-- NATUREZA
--------------------------------------------------------------------------------
-- Copa em nuvem: camadas de elipsoides, escuras embaixo e claras em cima
local function canopy(parent: Instance, name: string, center: Vector3, r: number, dark: Color3, mid: Color3, lightTone: Color3)
	local turn = rng:NextNumber(0, 6)
	for i = 0, 3 do
		local a = turn + i / 4 * math.pi * 2
		blob(parent, name, V(r * 1.3, r * 0.74, r * 1.3) * rng:NextNumber(0.9, 1.15), CF(center + V(math.cos(a) * r * 0.62, rng:NextNumber(-0.12, 0.06) * r, math.sin(a) * r * 0.62)), dark)
	end
	for i = 0, 2 do
		local a = turn + 0.6 + i / 3 * math.pi * 2
		blob(parent, name, V(r * 1.2, r * 0.72, r * 1.2) * rng:NextNumber(0.9, 1.1), CF(center + V(math.cos(a) * r * 0.42, r * 0.3, math.sin(a) * r * 0.42)), mid)
	end
	blob(parent, name, V(r * 1.1, r * 0.7, r * 1.1), CF(center + V(0, r * 0.52, 0)), lightTone)
	blob(parent, name, V(r * 0.6, r * 0.42, r * 0.6), CF(center + V(r * 0.35, r * 0.62, -r * 0.25)), shade(lightTone, 0.12))
end

-- anota onde e de que tamanho é o tronco: na tela, o cliente troca os cilindros pelo tronco esculpido (Foliage)
local function rooted(m: Model, kind: string, pos: Vector3, wide: number, high: number, turn: number)
	m:SetAttribute("Trunk", kind)
	m:SetAttribute("Foot", pos)
	m:SetAttribute("Girth", V(wide, high, turn))
end
Kit.rooted = rooted

-- Árvore de copa redonda (também usada para cerejeira, bordo e árvore espiritual)
function Kit.tree(parent: Instance, pos: Vector3, scale: number, leaf: Color3, bark: Color3, petals: Color3?)
	local m = Instance.new("Model")
	m.Name = if petals then "CherryTree" else "Tree"
	local a = rng:NextNumber(0, math.pi * 2)
	local side = V(math.cos(a), 0, math.sin(a))
	local cross = V(-side.Z, 0, side.X)
	local p1 = pos + (side * 0.9 + V(0, 4.6, 0)) * scale
	local p2 = pos + (side * -0.3 + V(0, 8.8, 0)) * scale
	limb(m, "Trunk", pos - V(0, 0.5, 0), p1, 2 * scale, bark, M.Wood)
	limb(m, "Trunk", p1 - V(0, 0.3 * scale, 0), p2, 1.5 * scale, bark, M.Wood)
	for i = 0, if scale > 1.3 then 2 else -1 do -- raízes: só nas árvores grandes
		local r = a + 0.4 + i * math.pi * 2 / 3
		limb(m, "Root", pos + V(0, 1.1 * scale, 0), pos + V(math.cos(r) * 2.1, -0.3, math.sin(r) * 2.1) * scale, 0.75 * scale, shade(bark, -0.1), M.Wood)
	end
	rooted(m, "Tronco" .. rng:NextInteger(1, 3), pos, scale, scale, a)
	local ends = { p1 + (side * 4.6 + V(0, 3.6, 0)) * scale, p2 + (side * -4 + cross * 1.6 + V(0, 2, 0)) * scale, p2 + (cross * -4.2 + V(0, 2.4, 0)) * scale }
	for i, e in ipairs(ends) do
		limb(m, "Branch", if i == 1 then p1 else p2, e, 0.8 * scale, bark, M.Wood)
	end
	local dark, lightTone = shade(leaf, -0.22), shade(leaf, 0.22)
	local name = if petals then "Blossom" else "Leaves"
	canopy(m, name, p2 + V(0, 3.4 * scale, 0), 6 * scale, dark, leaf, lightTone)
	for _, e in ipairs(ends) do
		blob(m, name, V(5.6, 3.4, 5.6) * scale, CF(e + V(0, 0.6 * scale, 0)), leaf)
	end
	if petals then
		local area = ghost(block(m, "Petals", V(13, 1, 13) * scale, CF(p2 + V(0, 1, 0)), petals, M.SmoothPlastic))
		area.Transparency = 1
		area.CastShadow = false
		local e = Instance.new("ParticleEmitter")
		e.Name = "Petals"
		e.Color = ColorSequence.new(petals)
		e.LightInfluence = 0.6
		e.Size = NumberSequence.new(0.35)
		e.Lifetime = NumberRange.new(4, 6)
		e.Rate = 5
		e.Speed = NumberRange.new(1, 2)
		e.Acceleration = V(1.5, -2, 0.5)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-90, 90)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Parent = area
	end
	m.Parent = parent
end

-- Árvore da mata, leve para o servidor: poucas peças, porque a folha e a casca de verdade são postas na tela de cada um.
-- `wide` engorda, `high` estica. Muda (menos de 1.1) é só uma haste com um tufo; gigante (mais de 3.4) tem três copas e cipós
function Kit.wild(parent: Instance, pos: Vector3, wide: number, high: number, leaf: Color3, bark: Color3)
	local m = Instance.new("Model")
	m.Name = "WildTree"
	local a = rng:NextNumber(0, math.pi * 2)
	local side = V(math.cos(a), 0, math.sin(a))
	local top = pos + side * wide * 0.5 + V(0, 9 * high, 0)
	limb(m, "Trunk", pos - V(0, 0.6, 0), top, (if high < 1.1 then 0.8 else 1.9) * wide, bark, M.Wood)
	if high < 1.1 then
		blob(m, "Leaves", V(8.5 * wide, 7.5 * high, 8.5 * wide), CF(top + V(0, 0.6 * high, 0)), leaf)
	else
		rooted(m, "Tronco" .. rng:NextInteger(1, 3), pos, wide, high, a)
		local r = 14.5 * wide * rng:NextNumber(0.9, 1.15)
		blob(m, "Leaves", V(r, 8.4 * high * rng:NextNumber(0.85, 1.1), r), CF(top + V(0, 4 * high, 0)), leaf)
		if high > 1.9 then -- segundo andar de folhas, mais baixo e para o lado
			blob(m, "Leaves", V(r * 0.66, 5 * high, r * 0.66), CF(top + side * r * 0.42 + V(0, 0.4 * high, 0)), shade(leaf, -0.12))
		end
		if high > 3.4 then
			blob(m, "Leaves", V(r * 0.72, 5.4 * high, r * 0.72), CF(top - side * r * 0.44 + V(0, 1.6 * high, 0)), shade(leaf, 0.08))
			for i = 1, 3 do
				local b = a + i * 2.1
				local dir = V(math.cos(b), 0, math.sin(b))
				local long = rng:NextNumber(2.2, 3.6) * high
				local hook = top + dir * r * 0.3 + V(0, high, 0)
				ghost(block(m, "Vine", V(5, long, 0.3), CFrame.lookAt(hook - V(0, long / 2, 0), hook - V(0, long / 2, 0) + dir), shade(leaf, -0.1), M.LeafyGrass))
			end
		end
	end
	m.Parent = parent
end

-- Pinheiro: saias de pontas em estrela (duas pirâmides cruzadas por camada)
function Kit.pine(parent: Instance, pos: Vector3, scale: number, leaf: Color3)
	local m = Instance.new("Model")
	m.Name = "PineTree"
	limb(m, "Trunk", pos - V(0, 0.5, 0), pos + V(0, 9 * scale, 0), 1.7 * scale, rgb(92, 62, 44), M.Wood)
	rooted(m, "TroncoPinho", pos, scale, scale, rng:NextNumber(0, 6))
	local y, spin = 4 * scale, rng:NextNumber(0, 1.5)
	for i = 0, 2 do
		local half, h = (6.4 - i * 1.6) * scale, (8 - i * 0.9) * scale
		local tone = shade(leaf, -0.18 + i * 0.13)
		for k = 0, if i == 0 then 1 else 0 do
			local cf = CF(pos + V(0, y + k * 0.5 * scale, 0)) * CFrame.Angles(0, spin + i * 0.35 + k * math.pi / 4, 0)
			local before = #m:GetChildren()
			pyramid(m, "Leaves", cf, half * (1 - k * 0.08), h, if k == 0 then tone else shade(tone, 0.08), M.LeafyGrass)
			for j = before + 1, #m:GetChildren() do
				ghost(m:GetChildren()[j])
			end
		end
		y += h * 0.52
	end
	m.Parent = parent
end

function Kit.bush(parent: Instance, pos: Vector3, scale: number, leaf: Color3, flower: Color3?)
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2 + rng:NextNumber(0, 1)
		local s = rng:NextNumber(2.6, 3.8) * scale
		blob(parent, "Bush", V(s, s * 0.78, s), CF(pos + V(math.cos(a) * 1.2, 0.8, math.sin(a) * 1.2) * scale), shade(leaf, -0.15 + i * 0.09))
	end
	if flower then
		for _ = 1, 3 do
			local a = rng:NextNumber(0, 6.28)
			blob(parent, "Flower", V(0.8, 0.8, 0.8) * scale, CF(pos + V(math.cos(a) * 2, rng:NextNumber(1.4, 2), math.sin(a) * 2) * scale), flower, M.SmoothPlastic)
		end
	end
end

-- Tufo de capim: aqui só marca o lugar (peça invisível); na tela o cliente põe a moita de lâminas curvas
function Kit.tuft(parent: Instance, pos: Vector3, scale: number, color: Color3)
	local h = rng:NextNumber(1.5, 2.4) * scale
	local p = ghost(block(parent, "GrassBlade", V(2.6 * scale, h, 2.6 * scale), CF(pos + V(0, h / 2 - 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), vary(color, 0.12), M.Grass))
	p.Transparency = 1
	p.CastShadow = false
end

function Kit.flowers(parent: Instance, pos: Vector3, color: Color3)
	for _ = 1, 2 do
		local p, h = pos + V(rng:NextNumber(-1.3, 1.3), 0, rng:NextNumber(-1.3, 1.3)), rng:NextNumber(0.9, 1.5)
		h *= 0.5 -- baixinha, no meio do capim: não precisa de caule
		blob(parent, "Flower", V(0.95, 0.45, 0.95), CF(p + V(0, h, 0)), color, M.SmoothPlastic)
		blob(parent, "FlowerHeart", V(0.35, 0.4, 0.35), CF(p + V(0, h + 0.14, 0)), rgb(255, 215, 90), M.SmoothPlastic)
	end
end

-- Pedra facetada: blocos girados que se cruzam, com musgo opcional
function Kit.boulder(parent: Instance, pos: Vector3, s: number, color: Color3, moss: Color3?)
	for i = 1, 3 do
		local size = V(5, 4.2, 4.4) * s * (1.05 - i * 0.18)
		local off = if i == 1 then Vector3.zero else V(rng:NextNumber(-2.6, 2.6), -0.4 * i, rng:NextNumber(-2.6, 2.6)) * s
		block(parent, "Rock", size, CF(pos + off + V(0, 1.2 * s, 0)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)), vary(color, 0.1), M.Slate)
	end
	if moss then
		blob(parent, "Moss", V(4.6, 1.2, 4) * s, CF(pos + V(0, 3.2 * s, 0)), moss)
	end
end

function Kit.bamboo(parent: Instance, pos: Vector3)
	local green = rgb(120, 176, 72)
	for i = 1, 4 do
		local h = rng:NextNumber(16, 26)
		local base = pos + V(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
		local top = base + V(rng:NextNumber(-2, 2), h, rng:NextNumber(-2, 2))
		limb(parent, "Bamboo", base, top, 0.85, shade(green, -0.12 + i * 0.06), M.SmoothPlastic)
		for k = 1, 3, 2 do
			disc(parent, "BambooNode", 0.22, 1.05, CF(base:Lerp(top, k / 4)), shade(green, -0.3), M.SmoothPlastic)
		end
		for k = 1, 2 do -- folhas pontudas
			local a = rng:NextNumber(0, 6.28)
			ghost(wedge(parent, "BambooLeaf", V(0.12, 1.3, 5), CF(base:Lerp(top, 0.62 + k * 0.15)) * CFrame.Angles(0, a, 0) * CFrame.Angles(-0.45, 0, 0) * CF(0, 0, 2.2), shade(green, 0.12), M.LeafyGrass))
		end
	end
end

-- Cogumelo; `glow` = brilha
function Kit.mushroom(parent: Instance, pos: Vector3, s: number, cap: Color3, glow: boolean)
	limb(parent, "MushroomStem", pos - V(0, 0.3, 0), pos + V(0.3 * s, 2.6 * s, 0), 0.8 * s, rgb(238, 226, 205), M.SmoothPlastic)
	local top = pos + V(0.3 * s, 2.7 * s, 0)
	local c = blob(parent, "MushroomCap", V(3.4, 1.7, 3.4) * s, CF(top), cap, if glow then M.Neon else M.SmoothPlastic)
	for i = 1, 3 do
		local a = i * 2.1
		blob(parent, "MushroomSpot", V(0.6, 0.4, 0.6) * s, CF(top + V(math.cos(a) * 1.05, 0.62, math.sin(a) * 1.05) * s), rgb(255, 248, 230), M.SmoothPlastic)
	end
	if glow then
		pointLight(c, cap, 9 * s, 1.6)
	end
end

-- Cristal lapidado: prismas de ponta afiada saindo da mesma base
function Kit.crystal(parent: Instance, pos: Vector3, color: Color3, scale: number)
	for i = 0, 3 do
		local a = i * 1.57 + rng:NextNumber(0, 0.6)
		local h = (if i == 0 then 9 else rng:NextNumber(3.5, 6)) * scale
		local w = (if i == 0 then 2.4 else rng:NextNumber(1.1, 1.7)) * scale
		local lean = if i == 0 then 0.06 else rng:NextNumber(0.35, 0.65)
		local cf = CF(pos - V(0, 0.5, 0)) * CFrame.Angles(0, a, 0) * CFrame.Angles(lean, 0, 0)
		local tone = shade(color, i * 0.09)
		local body = block(parent, "Crystal", V(w, h, w), cf * CF(0, h / 2, 0), tone, M.Glass)
		body.Transparency = 0.2
		if i == 0 then
			block(parent, "CrystalHeart", V(w * 0.45, h * 0.92, w * 0.45), cf * CF(0, h / 2, 0), shade(color, 0.35), M.Neon)
			pyramid(parent, "CrystalTip", cf * CF(0, h, 0), w / 2, w * 1.5, tone, M.Glass)
		else -- lascas: ponta chanfrada
			wedge(parent, "CrystalTip", V(w, w * 1.4, w), cf * CF(0, h + w * 0.7, 0), tone, M.Glass)
		end
		if i == 0 then
			pointLight(body, color, 16 * scale, 2)
		end
	end
	for i = 1, 3 do
		local a = i * 2.1
		block(parent, "CrystalBed", V(2.6, 1.6, 2.2) * scale, CF(pos + V(math.cos(a) * 1.7, 0.2, math.sin(a) * 1.7) * scale) * CFrame.Angles(0.3, a, 0.2), rgb(104, 112, 134), M.Slate)
	end
end

-- Morro baixo de grama (parte de cima de uma esfera enterrada): dá para subir
function Kit.mound(parent: Instance, pos: Vector3, radius: number, height: number, color: Color3, mat: Enum.Material)
	local p = block(parent, "Mound", V(radius, radius, radius) * 2, CF(pos + V(0, height - radius, 0)), color, mat)
	p.Shape = Enum.PartType.Ball
end

-- Borda da ilha: contorno irregular de grama, paredão de pedra até o mar, espuma e rochas caídas
function Kit.cliffs(parent: Instance, center: Vector3, r: number, grass: Color3, grassMat: Enum.Material, rock: Color3, gap: number?)
	local n = math.max(18, math.floor(r * 0.16))
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local size, d = rng:NextNumber(17, 27), r - rng:NextNumber(4, 9)
		local dir = V(math.cos(a), 0, math.sin(a))
		if gap and math.abs(math.atan2(math.sin(a - gap), math.cos(a - gap))) < 24 / r then
			continue -- espaço da cachoeira
		end
		local drop = 0.05 + i * 0.012 -- cada disco numa altura, para não piscar
		disc(parent, "Shore", 3, size * 2, CF(center + dir * d - V(0, 3 + drop, 0)), vary(grass, 0.05), grassMat).CastShadow = false
		disc(parent, "ShoreSoil", 5, size * 2 - 2.5, CF(center + dir * (d - 0.5) - V(0, 8, 0)), rgb(126, 92, 62), M.Ground)
	end
	local columns = math.floor(r * 0.36)
	for i = 0, columns - 1 do
		local a = i / columns * math.pi * 2
		local dir = V(math.cos(a), 0, math.sin(a))
		local open = gap ~= nil and math.abs(math.atan2(math.sin(a - gap), math.cos(a - gap))) < 20 / r
		for layer = 0, if open then 0 else 1 do
			local h = if layer == 0 then rng:NextNumber(27, 33) else rng:NextNumber(12, 20)
			local w = rng:NextNumber(17, 24)
			local d = if open then r - 15 else r + (if layer == 0 then rng:NextNumber(-3, 4) else rng:NextNumber(7, 13))
			local top = if layer == 0 then -5 else -38 + h
			block(parent, "Cliff", V(w, h, w * 0.85), CF(center + dir * d + V(0, top - h / 2, 0)) * CFrame.Angles(0, -a + rng:NextNumber(-0.5, 0.5), 0) * CFrame.Angles(rng:NextNumber(-0.09, 0.09), 0, rng:NextNumber(0, 0.13)),
				vary(rock, 0.13), M.Rock)
			if layer == 1 then
				blob(parent, "LedgeMoss", V(w * 0.8, 2.4, w * 0.7), CF(center + dir * d + V(0, top + 0.2, 0)) * CFrame.Angles(0, -a, 0), vary(grass, 0.1))
			elseif i % 2 == 0 and not open then
				for k = -1, 1 do
					local side = V(-dir.Z, 0, dir.X) * k * 3
					ghost(limb(parent, "CliffVine", center + dir * (r + 13) + side - V(0, 2, 0), center + dir * (r + 14.5) + side - V(0, rng:NextNumber(10, 22), 0), 0.7, shade(grass, -0.25), M.LeafyGrass))
				end
			end
		end
		if i % 3 == 0 then
			Kit.boulder(parent, center + dir * (r + rng:NextNumber(18, 32)) - V(0, 35.5, 0), rng:NextNumber(1.1, 2.4), rock)
		end
	end
	-- a ilha continua por baixo da água até a areia, em degraus de pedra cada vez mais largos
	local steps, low = 4, SeaConfig.Bed - 2
	for i = 0, steps - 1 do
		local top = -37 - (i / steps) ^ 1.2 * (-37 - low)
		disc(parent, "IslandRoot", top - low, (r + 9 + i * 11) * 2, CF(center.X, low, center.Z), shade(rock, -0.08 * i), M.Rock).CastShadow = false
	end
	for i = 0, columns // 2 do
		local a = i / (columns // 2) * math.pi * 2 + rng:NextNumber(-0.05, 0.05)
		Kit.boulder(parent, V(center.X + math.cos(a) * (r + 42), low + rng:NextNumber(-2, 24), center.Z + math.sin(a) * (r + 42)), rng:NextNumber(2.4, 4.6), rock)
	end
	local foam = ghost(disc(parent, "Foam", 0.3, r * 2 + 52, CF(center - V(0, 34, 0)), rgb(214, 240, 245), M.SmoothPlastic))
	foam.Transparency = 0.6
	foam.CastShadow = false
end

-- Rochedo no mar com pinheirinhos
function Kit.seaStack(parent: Instance, pos: Vector3, s: number, rock: Color3, grass: Color3, leaf: Color3)
	local cf = CF(pos) * CFrame.Angles(0, rng:NextNumber(0, 3), 0)
	frustum(parent, "SeaRock", cf, 17 * s, 14 * s, 26 * s, 6 * s, rock, M.Rock)
	frustum(parent, "SeaRock", cf * CF(2 * s, 20 * s, 0) * CFrame.Angles(0, 0.6, 0), 11 * s, 9 * s, 22 * s, 3 * s, shade(rock, 0.06), M.Rock)
	local top = (cf * CF(2 * s, 42 * s, 0)).Position
	disc(parent, "SeaGrass", 1.6, 19 * s, CF(top - V(0, 0.8, 0)), grass, M.LeafyGrass)
	Kit.pine(parent, top + V(2 * s, 0.6, s), 0.9 * s, leaf)
	Kit.pine(parent, top + V(-4 * s, 0.6, -2 * s), 0.6 * s, leaf)
end

--------------------------------------------------------------------------------
-- VILA E FLORESTA: lago, ponte, barraca, boneco, torre, árvore anciã
--------------------------------------------------------------------------------
-- Lago de carpas com córrego que cai do penhasco. `out` = direção (unitária) da saída; `edge` = distância até a beira
-- `dry` = o córrego termina em outro lago, sem cachoeira
function Kit.pond(parent: Instance, pos: Vector3, radius: number, out: Vector3, edge: number, dry: boolean?)
	local water = SeaConfig.Pond
	disc(parent, "PondBed", 0.14, radius * 2 + 3, CF(pos), rgb(96, 92, 84), M.Pebble)
	local w = disc(parent, "PondWater", 0.24, radius * 2, CF(pos), water, M.SmoothPlastic)
	w.Reflectance = 0.25
	local inner = disc(parent, "PondDeep", 0.26, radius * 1.35, CF(pos), shade(water, -0.3), M.SmoothPlastic)
	inner.Reflectance = 0.25
	local side = V(-out.Z, 0, out.X)
	for i = 0, 25 do
		local a = i / 26 * math.pi * 2
		local dir = V(math.cos(a), 0, math.sin(a))
		if dir:Dot(out) < 0.93 then
			local s = rng:NextNumber(1.8, 3)
			block(parent, "PondStone", V(s, s * 0.7, s * 0.9), CF(pos + dir * (radius + 0.5) + V(0, 0.4, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), a, rng:NextNumber(-0.3, 0.3)), vary(STONE, 0.12), M.Slate)
		end
	end
	local from = pos + out * (radius - 1)
	local face = CFrame.lookAt(from, from + out)
	local stream = block(parent, "Stream", V(7, 0.2, edge - radius + 1), face * CF(0, 0.1, -(edge - radius + 1) / 2), water, M.SmoothPlastic)
	stream.Reflectance = 0.25
	for i = 0, math.floor((edge - radius) / 3.4) do
		for sx = -1, 1, 2 do
			local s = rng:NextNumber(1.3, 2.3)
			block(parent, "BankStone", V(s, s * 0.8, s), CF(from + out * i * 3.4 + side * sx * 4 + V(0, 0.3, 0)) * CFrame.Angles(0.2, i, 0.2 * sx), vary(STONE, 0.12), M.Slate)
		end
	end
	-- cachoeira
	local lip = pos + out * edge
	if not dry then
		for k = -1, 1 do
			local fall = ghost(block(parent, "Waterfall", V(2.6, 35, 0.5), CFrame.lookAt(lip, lip + out) * CF(k * 2.3, -17.3, -0.4 - math.abs(k) * 0.25), shade(water, 0.45 + (k + 1) * 0.12), M.SmoothPlastic))
			fall.Transparency = 0.2
		end
		local mist = ghost(block(parent, "Mist", V(12, 2, 12), CF(lip + out * 2 - V(0, 32, 0)), WHITE, M.SmoothPlastic))
		mist.Transparency = 1
		mist.CastShadow = false
		local e = Instance.new("ParticleEmitter")
		e.Name = "Mist"
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(rgb(235, 248, 255))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 11) })
		e.Lifetime = NumberRange.new(1.5, 2.8)
		e.Rate = 12
		e.Speed = NumberRange.new(2, 6)
		e.Parent = mist
	end
	-- ninfeias e carpas
	for i = 1, 6 do
		local a, d = i * 1.1, radius * rng:NextNumber(0.35, 0.8)
		local p = pos + V(math.cos(a) * d, 0.26, math.sin(a) * d)
		disc(parent, "LilyPad", 0.1, rng:NextNumber(1.8, 2.8), CF(p), rgb(78, 160, 84), M.SmoothPlastic)
		if i % 2 == 0 then
			blob(parent, "Lotus", V(1.3, 0.8, 1.3), CF(p + V(0, 0.4, 0)), rgb(255, 170, 205), M.SmoothPlastic)
			blob(parent, "Lotus", V(0.7, 0.8, 0.7), CF(p + V(0, 0.7, 0)), rgb(255, 225, 238), M.SmoothPlastic)
		end
		local k = pos + V(math.cos(a + 0.6) * d * 0.8, 0.24, math.sin(a + 0.6) * d * 0.8)
		local koi = if i % 3 == 0 then rgb(250, 250, 245) else rgb(255, 120, 50)
		blob(parent, "Koi", V(0.8, 0.3, 2.1), CF(k) * CFrame.Angles(0, a, 0), koi, M.SmoothPlastic)
		blob(parent, "KoiTail", V(0.9, 0.15, 0.8), CF(k) * CFrame.Angles(0, a, 0) * CF(0, 0, 1.2), koi, M.SmoothPlastic)
	end
end

-- Ponte em arco: cf = centro no chão, atravessa no eixo Z
function Kit.bridge(parent: Instance, cf: CFrame, length: number, width: number, color: Color3)
	local n, rise = 14, length * 0.17
	local function point(i: number, x: number, y: number): Vector3
		local t = i / n * 2 - 1
		return cf:PointToWorldSpace(V(x, 0.2 + rise * (1 - t * t) + y, t * length / 2))
	end
	for i = 0, n - 1 do
		local a, b = point(i, 0, 0), point(i + 1, 0, 0)
		block(parent, "BridgePlank", V(width, 0.5, (b - a).Magnitude + 0.15), CFrame.lookAt((a + b) / 2, b), vary(WOOD, 0.1), M.WoodPlanks)
		for sx = -1, 1, 2 do
			limb(parent, "BridgeRail", point(i, sx * width / 2, 2.9), point(i + 1, sx * width / 2, 2.9), 0.5, color, M.SmoothPlastic)
			if i % 2 == 0 then
				limb(parent, "BridgePost", point(i, sx * width / 2, -0.2), point(i, sx * width / 2, 3.4), 0.6, color, M.SmoothPlastic)
				blob(parent, "BridgeCap", V(0.9, 0.9, 0.9), CF(point(i, sx * width / 2, 3.6)), GOLD, M.Metal)
			end
		end
	end
end

function Kit.stall(parent: Instance, cf: CFrame, cloth: Color3)
	local m = Instance.new("Model")
	m.Name = "Stall"
	block(m, "Counter", V(10, 3, 2.6), cf * CF(0, 1.5, -2.4), WOOD, M.WoodPlanks)
	block(m, "CounterTop", V(10.8, 0.4, 3.4), cf * CF(0, 3.2, -2.4), shade(WOOD, 0.2), M.Wood)
	for sx = -1, 1, 2 do
		block(m, "StallPost", V(0.5, 8.4, 0.5), cf * CF(sx * 5, 4.2, -3.4), DARK_WOOD, M.Wood)
		block(m, "StallPost", V(0.5, 9.8, 0.5), cf * CF(sx * 5, 4.9, 3), DARK_WOOD, M.Wood)
		paperLantern(m, (cf * CF(sx * 4.2, 6.8, -4.6)).Position, rgb(255, 130, 80), 1.1)
	end
	for i = 0, 7 do -- toldo listrado com barrado
		local x, c = -5.25 + i * 1.5, if i % 2 == 0 then cloth else rgb(250, 244, 232)
		block(m, "Awning", V(1.5, 0.25, 9.2), cf * CF(x, 9.1, -0.6) * CFrame.Angles(math.rad(12), 0, 0), c, M.Fabric)
		ghost(block(m, "AwningEdge", V(1.5, 1.2, 0.2), cf * CF(x, 7.7, -5.1), c, M.Fabric))
	end
	local fruits = { rgb(235, 70, 60), rgb(255, 170, 50), rgb(130, 200, 80) }
	for i = 1, 3 do
		local x = -5.3 + i * 2.65
		block(m, "Crate", V(2.2, 0.8, 2), cf * CF(x, 3.7, -2.4), DARK_WOOD, M.WoodPlanks)
		for k = 0, 4 do
			blob(m, "Fruit", V(0.8, 0.75, 0.8), cf * CF(x - 0.6 + (k % 3) * 0.6, 4.2 + (k // 3) * 0.4, -2.8 + (k % 2) * 0.7), fruits[i], M.SmoothPlastic)
		end
	end
	m.Parent = parent
end

-- Boneco de treino de palha
function Kit.dummy(parent: Instance, cf: CFrame): Part
	local straw, rope = rgb(222, 186, 110), rgb(150, 50, 45)
	disc(parent, "DummyBase", 0.5, 4, cf, DARK_WOOD, M.Wood)
	local post = disc(parent, "TrainingPost", 8, 0.8, cf, WOOD, M.Wood)
	disc(parent, "DummyBody", 3.4, 2.6, cf * CF(0, 2.6, 0), straw, M.Fabric)
	for _, y in ipairs({ 3, 5.3 }) do
		disc(parent, "DummyRope", 0.4, 2.8, cf * CF(0, y, 0), rope, M.Fabric)
	end
	limb(parent, "DummyArms", cf:PointToWorldSpace(V(-3, 5, 0)), cf:PointToWorldSpace(V(3, 5, 0)), 0.9, straw, M.Fabric)
	blob(parent, "DummyHead", V(2.1, 2.2, 2.1), cf * CF(0, 7.4, 0), straw, M.Fabric)
	disc(parent, "DummyBand", 0.45, 2.15, cf * CF(0, 7.5, 0), rope, M.Fabric)
	return post
end

function Kit.watchtower(parent: Instance, cf: CFrame, cloth: Color3)
	local m = Instance.new("Model")
	m.Name = "Watchtower"
	local function w(x: number, y: number, z: number): Vector3
		return cf:PointToWorldSpace(V(x, y, z))
	end
	for side = 0, 3 do
		local c, s = math.cos(side * math.pi / 2), math.sin(side * math.pi / 2)
		local function r(x: number, y: number, z: number): Vector3
			return w(x * c - z * s, y, x * s + z * c)
		end
		limb(m, "TowerLeg", r(-6, 0, -6), r(-4.4, 21, -4.4), 1, WOOD, M.Wood)
		limb(m, "TowerBrace", r(-5.8, 2, -5.8), r(4.8, 15, -4.8), 0.5, DARK_WOOD, M.Wood)
		limb(m, "TowerBrace", r(5.8, 2, -5.8), r(-4.8, 15, -4.8), 0.5, DARK_WOOD, M.Wood)
		limb(m, "TowerRail", r(-6, 24.5, -6), r(6, 24.5, -6), 0.4, DARK_WOOD, M.Wood)
		limb(m, "TowerPost", r(-5.6, 21, -5.6), r(-5.6, 29.5, -5.6), 0.7, WOOD, M.Wood)
	end
	block(m, "TowerDeck", V(13, 0.8, 13), cf * CF(0, 21.4, 0), WOOD, M.WoodPlanks)
	eaves(m, cf * CF(0, 29.5, 0), 8, 8, 2.4, 3.6, rgb(70, 76, 104), rgb(150, 156, 190))
	pyramid(m, "RoofTiles", cf * CF(0, 31.8, 0), 4.6, 4, rgb(70, 76, 104), M.ClayRoofTiles)
	for i = 0, 8 do
		block(m, "LadderRung", V(2.2, 0.25, 0.3), cf * CF(0, 1.6 + i * 2.3, -6.4 + i * 0.12), DARK_WOOD, M.Wood)
	end
	for sx = -1, 1, 2 do
		limb(m, "LadderSide", w(sx * 1.1, 0, -6.6), w(sx * 1.1, 21.6, -5.3), 0.35, WOOD, M.Wood)
	end
	ghost(block(m, "Banner", V(3.4, 9, 0.15), cf * CF(3.6, 17, -6.5), cloth, M.Fabric))
	paperLantern(m, w(0, 26, 0), rgb(255, 160, 80), 1.6)
	m.Parent = parent
end

-- Árvore anciã: tronco retorcido, raízes, copa enorme, corda sagrada e lanternas
function Kit.ancientTree(parent: Instance, pos: Vector3, leaf: Color3)
	local m = Instance.new("Model")
	m.Name = "AncientTree"
	local bark = rgb(98, 70, 52)
	rooted(m, "TroncoAnciao", pos, 1, 1, 0)
	local p = { pos - V(0, 1, 0), pos + V(2.5, 13, 1), pos + V(-1, 25, -1.5), pos + V(1, 34, 0) }
	limb(m, "AncientTrunk", p[1], p[2], 11, bark, M.Wood)
	limb(m, "AncientTrunk", p[2] - V(0, 1.5, 0), p[3], 8.6, shade(bark, 0.04), M.Wood)
	limb(m, "AncientTrunk", p[3] - V(0, 1.2, 0), p[4], 6, bark, M.Wood)
	for i = 0, 8 do
		local a = i / 9 * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local dir = V(math.cos(a), 0, math.sin(a))
		local knee, len = pos + dir * 6.5 + V(0, 3, 0), rng:NextNumber(12, 17)
		limb(m, "AncientRoot", pos + dir * 2.5 + V(0, 8, 0), knee, 3.4, shade(bark, -0.08), M.Wood)
		limb(m, "AncientRoot", knee, pos + dir * len - V(0, 1, 0), 2.4, shade(bark, -0.08), M.Wood)
	end
	local dark, lightTone = shade(leaf, -0.25), shade(leaf, 0.18)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + 0.3
		local dir = V(math.cos(a), 0, math.sin(a))
		local tip = p[3] + dir * 17 + V(0, 8 + (i % 2) * 5, 0)
		limb(m, "AncientBranch", p[3] - V(0, 3, 0), tip, 2.6, bark, M.Wood)
		canopy(m, "AncientCanopy", tip + V(0, 2, 0), 10.5, dark, leaf, lightTone)
		local hook = p[3] + dir * 13 + V(0, 3, 0)
		ghost(limb(m, "Vine", hook + V(0, 3, 0), hook - V(0, 6 + (i % 3) * 3, 0), 0.25, rgb(70, 130, 60), M.LeafyGrass))
		paperLantern(m, hook - V(0, 7.4 + (i % 3) * 3, 0), rgb(255, 196, 96), 1.8)
	end
	canopy(m, "AncientCanopy", p[4] + V(0, 9, 0), 15, dark, leaf, lightTone)
	for i = 0, 11 do -- corda em volta do tronco
		local a, b = i / 12 * math.pi * 2, (i + 1) / 12 * math.pi * 2
		local c = pos + V(1.3, 9.5, 0.5)
		ghost(limb(m, "Rope", c + V(math.cos(a) * 6, 0, math.sin(a) * 6), c + V(math.cos(b) * 6, 0, math.sin(b) * 6), 1, rgb(226, 204, 150), M.Fabric))
		if i % 2 == 0 then
			ghost(block(m, "Shide", V(1, 2.2, 0.1), CFrame.lookAt(c + V(math.cos(a) * 6.4, -1.4, math.sin(a) * 6.4), c + V(0, -1.4, 0)), rgb(250, 250, 245), M.SmoothPlastic))
		end
	end
	m.Parent = parent
end

function Kit.brazier(parent: Instance, pos: Vector3)
	local cf, iron = CF(pos), rgb(56, 46, 52)
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		local dir = V(math.cos(a), 0, math.sin(a))
		limb(parent, "BrazierLeg", pos + dir * 2.2, pos + dir * 0.7 + V(0, 5, 0), 0.6, iron, M.Metal)
	end
	disc(parent, "BrazierRing", 0.4, 2.8, cf * CF(0, 2.6, 0), GOLD, M.Metal)
	local bowl = disc(parent, "BrazierBowl", 1.3, 4.2, cf * CF(0, 4.8, 0), iron, M.Metal)
	disc(parent, "BrazierRim", 0.4, 5, cf * CF(0, 6, 0), GOLD, M.Metal)
	disc(parent, "BrazierCoal", 0.5, 4.2, cf * CF(0, 6, 0), rgb(255, 110, 30), M.Neon)
	local fire = Instance.new("Fire")
	fire.Size = 7
	fire.Heat = 14
	fire.Color = rgb(255, 110, 30)
	fire.SecondaryColor = rgb(255, 220, 80)
	fire.Parent = bowl
	pointLight(bowl, rgb(255, 150, 60), 22, 2.5)
end

function Kit.obelisk(parent: Instance, pos: Vector3, rune: Color3)
	local cf, stone = CF(pos), rgb(48, 38, 60)
	frustum(parent, "Obelisk", cf, 4.6, 4.6, 2.4, 1.4, shade(stone, 0.1), M.Basalt)
	frustum(parent, "Obelisk", cf * CF(0, 2.4, 0), 2.8, 2.8, 24, 0.9, stone, M.Basalt)
	pyramid(parent, "ObeliskTip", cf * CF(0, 26.4, 0), 1.9, 4, GOLD, M.Metal)
	for side = 0, 3 do
		local face = cf * CFrame.Angles(0, side * math.pi / 2, 0)
		for k = 0, 2 do
			block(parent, "ObeliskRune", V(1.4 - k * 0.2, 2.6, 0.3), face * CF(0, 7 + k * 6, -2.75 + k * 0.23) * CFrame.Angles(0, 0, math.rad(45)), rune, M.Neon)
		end
	end
end

-- Bandeira vertical (nobori)
function Kit.banner(parent: Instance, cf: CFrame, cloth: Color3, trim: Color3)
	disc(parent, "BannerFoot", 0.7, 2.4, cf, STONE, M.Slate)
	disc(parent, "BannerPole", 17, 0.45, cf, DARK_WOOD, M.Wood)
	block(parent, "BannerArm", V(4, 0.3, 0.3), cf * CF(1.8, 16.2, 0), DARK_WOOD, M.Wood)
	ghost(block(parent, "Banner", V(3.2, 11, 0.12), cf * CF(2, 10.5, 0), cloth, M.Fabric))
	ghost(block(parent, "BannerTrim", V(3.3, 0.5, 0.2), cf * CF(2, 5.2, 0), trim, M.SmoothPlastic))
	ghost(blob(parent, "BannerCrest", V(2, 2, 0.3), cf * CF(2, 12.5, 0), trim, M.SmoothPlastic))
end

-- Vaga-lumes / brasas / poeira de luz: área invisível com ParticleEmitter
function Kit.motes(parent: Instance, pos: Vector3, size: Vector3, color: Color3, rate: number, rise: number)
	local area = ghost(block(parent, "Motes", size, CF(pos), color, M.SmoothPlastic))
	area.Transparency = 1
	area.CastShadow = false
	local e = Instance.new("ParticleEmitter")
	e.Name = "Motes"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(3, 6)
	e.Rate = rate
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = V(0, rise, 0)
	e.Parent = area
end

return Kit
