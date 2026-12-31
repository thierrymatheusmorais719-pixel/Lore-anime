--!strict
--!optimize 2
-- SeaMesh (ModuleScript) — ReplicatedStorage > Modules > SeaMesh
-- Lê as malhas pintadas de Modules.SeaMeshes e monta os bichos; cada espécie é montada uma vez e copiada.
-- O SERVIDOR monta tudo ao abrir (SeaService) e guarda em ReplicatedStorage.MareModelos; o CLIENTE copia de lá, então o jogador não
-- gasta o aparelho dele montando malha. Se a estante demorar, o cliente monta sozinho. Se o Roblox não liberar a criação de
-- malhas, cada peça vira uma forma arredondada da mesma cor e tamanho.

local AssetService = game:GetService("AssetService")
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))
local SkinTexture = require(script.Parent:WaitForChild("SkinTexture"))

local SeaMesh = {}
SeaMesh.Shelf = "MareModelos"
local SERVER = game:GetService("RunService"):IsServer()
local PATIENCE = 14 -- segundos que o cliente espera a estante por espécie, no total

-- joint: onde a peça gira (nas medidas do bicho parado); parent: a peça em que ela está presa; order: a presa vem sempre depois
-- turn: só nas pálpebras: o giro que fecha o olho (eixo vezes ângulo)
export type Piece = { part: BasePart, center: Vector3, size: Vector3, joint: Vector3, parent: string?, order: number, turn: Vector3? }
export type Pieces = { [string]: Piece }

-- imagem de superfície por cima da pintura: qual desenho e quanto do bicho (nas medidas da malha) cada repetição cobre. "" = as outras peças
type Skin = { look: SkinTexture.Look, tile: number, up: boolean?, front: number?, top: number? } -- up: os fios correm de cima para baixo (pernas)
-- front e top: dali para a frente (Z menor) ou para cima (Y maior), em medidas da peça, a pele é lisa. No Pelo e na Pele, o que é claro e cinza (garra) também
local ALL = 1e4
local SKINS: { [string]: { [string]: Skin } } = {
	Vigia = {
		Cabo = { look = "Aco", tile = 1 }, -- o corpo e as asas são lisos: as nuvens de cor dele já vêm pintadas na malha
	},
}
SKINS.QuatroCaudas = { [""] = { look = "Fera", tile = 1.5, up = true }, Mao = { look = "Fera", tile = 1.5 }, Pe = { look = "Fera", tile = 1.5 } } -- o pelo riscado da fera
for j = 1, 36 do
	SKINS.QuatroCaudas["Gomo" .. j] = { look = "Fera", tile = 2.4 }
end
local NEON: { [string]: boolean } = { Glow = true, Goela = true, Raio = true, Nucleo = true } -- olhos acesos e lâminas de energia: brilham sozinhos
local ENERGY: { [string]: boolean } = { Vigia = true, Imperfeito = true, Desperto = true, Armadura = true, Colosso = true, GuardiaoKakashi = true, GuardiaoShisui = true, GuardiaoItuchi = true, Kurama = true, Rikudou = true } -- corpo inteiro de energia: tudo aceso; nos olhos, o preto não emite luz e só o ponto vermelho brilha
local CALM, SPARK = Color3.fromRGB(162, 162, 162), Color3.fromRGB(206, 206, 206) -- o Neon clareia conforme a cor: um cinza por cima baixa o brilho dos guardiões sem mudar o tom (branco = brilho total)
local CALMER = Color3.fromRGB(136, 136, 136) -- a pele acesa do Modo Rikudou já é clara: precisa de menos ainda para o desenho não estourar
local HONEY = Color3.fromRGB(152, 152, 152) -- a Kurama: um pouco mais acesa, para o amarelo sair claro e não puxar para o mostarda
function SeaMesh.skinOf(species: string, piece: string): Skin?
	if NEON[piece] or piece == "Olhos" or piece == "Dentes" or piece == "Presas" then
		return nil -- lisos
	end
	local set = SKINS[species]
	return if set then set[piece] or set[string.sub(piece, 2)] or set[string.sub(piece, 1, -2)] or set[""] else nil -- EMao e DMao usam a mesma
end

-- lugar da imagem em cada ponto: projetada de lado, de cima ou de frente, conforme para onde a face olha. V corre ao longo dos fios
local function project(p: Vector3, axis: number, tile: number, up: boolean?): Vector2
	return if axis == 1 then (if up then Vector2.new(p.Z, p.Y) else Vector2.new(p.Y, p.Z)) / tile elseif axis == 2 then Vector2.new(p.X, p.Z) / tile else Vector2.new(p.X, p.Y) / tile
end

-- a pele deste triângulo é lisa?
local function plain(skin: Skin, center: Vector3, color: Color3): boolean
	if skin.look ~= "Pelo" and skin.look ~= "Pele" then
		return false
	end
	local grey = math.max(color.R, color.G, color.B) - math.min(color.R, color.G, color.B) < 0.15
	return (grey and color.R > 0.4) or center.Z < (skin.front or -ALL) or center.Y > (skin.top or ALL)
end

local pace = 1000 -- triângulos montados por quadro em cada tarefa
local function build(entry: any, skin: Skin?): BasePart
	local data = CarMesh.decode(entry.Data)
	local count, faces = buffer.readu16(data, 0), buffer.readu16(data, 2)
	local size: Vector3 = entry.Max - entry.Min
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		error("o Roblox não liberou a criação de malhas")
	end
	local points, normals, colors = table.create(count), table.create(count), table.create(count)
	local places, ways: { Vector3 }, uvs: { [number]: number } = table.create(count), table.create(count), {}
	local palette: { [number]: number } = {}
	local paints: { Color3 } = table.create(count)
	local calm: number? = nil
	local at = 4
	for i = 1, count do
		places[i] = Vector3.new((buffer.readu16(data, at) / 65535 - 0.5) * size.X, (buffer.readu16(data, at + 2) / 65535 - 0.5) * size.Y, (buffer.readu16(data, at + 4) / 65535 - 0.5) * size.Z)
		ways[i] = Vector3.new(buffer.readi8(data, at + 6), buffer.readi8(data, at + 7), buffer.readi8(data, at + 8)).Unit
		points[i], normals[i] = mesh:AddVertex(places[i]), mesh:AddNormal(ways[i])
		local r, g, b = buffer.readu8(data, at + 9), buffer.readu8(data, at + 10), buffer.readu8(data, at + 11)
		local key = r * 65536 + g * 256 + b
		paints[i] = Color3.fromRGB(r, g, b)
		palette[key] = palette[key] or mesh:AddColor(paints[i], 1)
		colors[i] = palette[key]
		at += 12
		if i % pace == 0 then
			task.wait()
		end
	end
	for i = 1, faces do
		local a, b, c = buffer.readu16(data, at) + 1, buffer.readu16(data, at + 2) + 1, buffer.readu16(data, at + 4) + 1
		local face = mesh:AddTriangle(points[a], points[b], points[c])
		mesh:SetFaceNormals(face, { normals[a], normals[b], normals[c] })
		mesh:SetFaceColors(face, { colors[a], colors[b], colors[c] })
		if skin and plain(skin, (places[a] + places[b] + places[c]) / 3, paints[a]) then
			local id: number = calm or mesh:AddUV(SkinTexture.Calm)
			calm = id
			mesh:SetFaceUVs(face, { id, id, id })
		elseif skin then
			local way = ways[a] + ways[b] + ways[c]
			local x, y, z = math.abs(way.X), math.abs(way.Y), math.abs(way.Z)
			local axis = if x > y and x > z then 1 elseif y > z then 2 else 3
			local ids = {}
			for k, v in ipairs({ a, b, c }) do
				local key = v * 4 + axis
				uvs[key] = uvs[key] or mesh:AddUV(project(places[v], axis, skin.tile, skin.up))
				ids[k] = uvs[key]
			end
			mesh:SetFaceUVs(face, ids)
		end
		if entry.Image then -- lugar de cada vértice na imagem: vem depois das faces
			local ids = {}
			for k, v in ipairs({ a, b, c }) do
				local spot = 4 + count * 12 + faces * 6 + (v - 1) * 4
				uvs[v] = uvs[v] or mesh:AddUV(Vector2.new(buffer.readu16(data, spot) / 65535, buffer.readu16(data, spot + 2) / 65535))
				ids[k] = uvs[v]
			end
			mesh:SetFaceUVs(face, ids)
		end
		at += 6
		if i % pace == 0 then
			task.wait() -- divide o trabalho em vários quadros
		end
	end
	local content = Content.fromObject(mesh)
	local ok, result, frozen = pcall(function(): (any, any)
		return AssetService:CreateDataModelContentAsync(content)
	end)
	local isFrozen = ok and result == Enum.CreateContentResult.Success
	if SERVER and not isFrozen then
		mesh:Destroy() -- malha não congelada não chega aos clientes
		error(tostring(result))
	end
	local part = AssetService:CreateMeshPartAsync(if isFrozen then frozen else content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not part then
		error("o Roblox não criou a MeshPart")
	end
	if isFrozen then
		mesh:Destroy()
	end
	part.Color = Color3.new(1, 1, 1) -- a cor vem dos vértices
	return part
end

-- a peça pronta da estante do servidor, ou nil
local function fromShelf(shelf: Instance?, name: string, limit: number): BasePart?
	if not shelf then
		return nil
	end
	local left = limit - os.clock()
	local base = shelf:FindFirstChild(name) or (left > 0 and shelf:WaitForChild(name, left) or nil)
	return if base and base:IsA("MeshPart") then base:Clone() else nil
end

local function simple(entry: any): BasePart
	local part = Instance.new("Part")
	part.Color = entry.Color
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Sphere
	round.Parent = part
	return part
end

-- pele molhada: um pouco de reflexo do céu
local WET: { [string]: boolean } = { Palhaco = true, Cirurgiao = true, Tartaruga = true, Polvo = true, Orca = true, ArraiaManta = true, Baleia = true, Tubarao = true, TubaraoBranco = true, Kraken = true, TubaraoMartelo = true, Golfinho = true, PeixeEspada = true, AguaViva = true }

local cache: { [string]: Pieces } = {}
local loading: { [string]: boolean } = {}
function SeaMesh.loaded(species: string): boolean -- já dá para usar sem esperar?
	return cache[species] ~= nil
end
function SeaMesh.pieces(species: string): Pieces
	while loading[species] do
		task.wait() -- outro script já está montando esta espécie
	end
	if cache[species] then
		return cache[species]
	end
	loading[species] = true
	local list: Pieces = {}
	local limit = os.clock() + PATIENCE
	local depot = if SERVER then nil else game:GetService("ReplicatedStorage"):WaitForChild(SeaMesh.Shelf, 6)
	local shelf = depot and depot:FindFirstChild(species)
	local order = 0
	for page = 1, 80 do
		local module = script.Parent:WaitForChild("SeaMeshes"):FindFirstChild(species .. page)
		if not module then
			break
		end
		for _, entry in ipairs((require :: any)(module)) do
			local ok, part = true, fromShelf(shelf, entry.Name, limit) :: any
			if not part then
				ok, part = pcall(build, entry, SeaMesh.skinOf(species, entry.Name))
			end
			if not ok then
				if SERVER then
					warn("[SeaMesh]", species, entry.Name, part)
				end
				part = simple(entry)
			end
			local p = part :: BasePart
			local size = entry.Max - entry.Min
			p.Name = entry.Name
			p.Size = size
			p.Material = if NEON[entry.Name] or ENERGY[species] then Enum.Material.Neon else Enum.Material.SmoothPlastic
			if ENERGY[species] then
				p.Color = if NEON[entry.Name] or entry.Name == "Olhos" then SPARK elseif species == "Kurama" then HONEY elseif species == "Rikudou" then CALMER else CALM
			end
			p.Reflectance = if WET[species] and entry.Name ~= "Glow" then 0.07 else 0
			local skin = if SERVER then nil else SeaMesh.skinOf(species, entry.Name)
			if skin and p:IsA("MeshPart") then
				local image = SkinTexture.get(skin.look)
				if image then
					p.TextureContent = image
				end
			end
			if entry.Image and not SERVER and p:IsA("MeshPart") then
				local image = SkinTexture.get("Wano")
				if image then
					p.TextureContent = image
				end
			end
			p.Anchored = true
			p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
			order += 1
			list[entry.Name] = { part = p, center = (entry.Min + entry.Max) / 2, size = size, joint = entry.Joint or Vector3.zero, parent = entry.Parent, order = order, turn = entry.Turn }
		end
	end
	cache[species] = list
	loading[species] = nil
	return list
end

-- uma cópia de uma peça, `scale` vezes maior. Devolve a peça e a distância do centro dela até a junta
function SeaMesh.clone(piece: Piece, scale: number, parent: Instance): (BasePart, CFrame)
	local p = piece.part:Clone()
	p.Size = piece.size * scale
	p.Parent = parent
	return p, CFrame.new(piece.center * scale)
end

-- SERVIDOR: monta todas as espécies na estante. Quatro por vez, começando pelo que se vê primeiro
function SeaMesh.stock()
	local depot = Instance.new("Folder")
	depot.Name = SeaMesh.Shelf
	local names: { string }, shelves: { [string]: Folder } = {}, {}
	local function add(species: string)
		if not shelves[species] and script.Parent:WaitForChild("SeaMeshes"):FindFirstChild(species .. 1) then
			local shelf = Instance.new("Folder")
			shelf.Name = species
			shelf.Parent = depot
			shelves[species] = shelf
			table.insert(names, species)
		end
	end
	for _, species in ipairs({ "Lobby", "Rosto", "Corais", "Folhagem", "Mata", "Longe", "Palhaco", "Cirurgiao", "Golfinho", "AguaViva", "PeixeEspada", "TubaraoBranco", "Baleia", "Guardioes" }) do
		add(species)
	end
	local first = #names -- até aqui é o que se vê ao entrar
	for _, species in ipairs({ "Imperfeito", "Desperto", "Armadura", "Vigia", "GuardiaoKakashi", "GuardiaoShisui", "GuardiaoItuchi", "Gamabunta", "Kurama", "Raposa", "Wano", "Templo" }) do
		add(species)
	end
	local rest = {}
	for _, module in ipairs(script.Parent:WaitForChild("SeaMeshes"):GetChildren()) do
		table.insert(rest, (string.gsub(module.Name, "%d+$", "")))
	end
	table.sort(rest)
	for _, species in ipairs(rest) do
		add(species)
	end
	depot.Parent = game:GetService("ReplicatedStorage")
	local at = 0
	for worker = 1, 4 do
		task.spawn(function()
			while at < #names do
				if at >= first then -- o resto é montado em pedaços pequenos: o começo da partida não trava
					if worker > 3 then
						return
					end
					pace = 400
				end
				at += 1
				local species = names[at]
				for _, piece in pairs(SeaMesh.pieces(species)) do
					if piece.part:IsA("MeshPart") then -- forma de reserva não vai para a estante: o cliente tenta montar a dele
						piece.part.Parent = shelves[species]
					end
				end
				task.wait()
			end
		end)
	end
end

return SeaMesh
