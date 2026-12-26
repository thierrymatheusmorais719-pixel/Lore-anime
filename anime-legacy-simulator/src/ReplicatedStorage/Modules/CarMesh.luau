--!strict
--!optimize 2
-- CarMesh (ModuleScript) — ReplicatedStorage > Modules > CarMesh
-- Lê as malhas de Modules.CarMeshes e veste os carros com elas. Roda no CLIENTE: cada modelo é montado uma vez e
-- copiado para os outros carros iguais. Se o Roblox não liberar a criação de malhas, o carro simples de peças continua.

local AssetService = game:GetService("AssetService")

local CarMesh = {}

type Look = { Color: Color3, Transparency: number?, Reflectance: number?, Material: Enum.Material? }
type Piece = { name: string, part: MeshPart, center: Vector3 }
export type Live = { name: string, part: MeshPart, mesh: any, center: Vector3, pointIds: { number }, normalIds: { number }, points: { Vector3 }, normals: { Vector3 } }

local rgb = Color3.fromRGB
local LOOKS: { [string]: Look } = {
	Paint = { Color = rgb(255, 255, 255), Reflectance = 0.14 }, -- a cor vem do atributo Paint do carro
	Trim = { Color = rgb(30, 31, 36) },
	Glass = { Color = rgb(56, 72, 88), Transparency = 0.45, Reflectance = 0.2, Material = Enum.Material.Glass },
	Interior = { Color = rgb(44, 42, 46) },
	Accent = { Color = rgb(134, 52, 44) },
	Metal = { Color = rgb(206, 210, 216), Reflectance = 0.3 },
	HeadLight = { Color = rgb(255, 246, 224), Material = Enum.Material.Neon },
	TailLight = { Color = rgb(224, 30, 34), Material = Enum.Material.Neon },
	Plate = { Color = rgb(236, 234, 224) },
	Tire = { Color = rgb(24, 24, 27) },
	Wood = { Color = rgb(150, 100, 62), Material = Enum.Material.Wood }, -- barco
	Sail = { Color = rgb(244, 236, 214), Material = Enum.Material.Fabric },
	Hull = { Color = rgb(112, 72, 48), Material = Enum.Material.WoodPlanks }, -- navio pirata
	Timber = { Color = rgb(74, 48, 34), Material = Enum.Material.Wood },
	Deck = { Color = rgb(158, 118, 88), Material = Enum.Material.WoodPlanks },
	Iron = { Color = rgb(74, 79, 88), Material = Enum.Material.Metal },
	Rope = { Color = rgb(140, 116, 82), Material = Enum.Material.Fabric },
	Linen = { Color = rgb(214, 202, 174), Material = Enum.Material.Fabric },
	Seam = { Color = rgb(140, 116, 82), Material = Enum.Material.Fabric }, -- costura da vela: mexe junto com o pano
	Rim = { Color = rgb(190, 194, 202), Reflectance = 0.25 },
}
local ON_WHEEL = { Rim = true, Tire = true }

--------------------------------------------------------------------------------
-- LEITURA: base64 -> vértices (posição em 16 bits, normal em 8) e triângulos
--------------------------------------------------------------------------------
-- duas letras de cada vez: a tabela já guarda os bits no lugar em que ficam nos três bytes de saída
local HIGH, LOW = buffer.create(65536 * 4), buffer.create(65536 * 4)
do
	local letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/="
	for i = 1, #letters do
		for k = 1, #letters do
			local n = (if i > 64 then 0 else i - 1) * 64 + (if k > 64 then 0 else k - 1)
			local at = (string.byte(letters, i) + string.byte(letters, k) * 256) * 4
			buffer.writeu32(HIGH, at, n // 16 + n % 16 * 4096) -- byte 1 e metade de cima do byte 2
			buffer.writeu32(LOW, at, n // 256 * 256 + n % 256 * 65536) -- metade de baixo do byte 2 e byte 3
		end
	end
end

function CarMesh.decode(text: string): buffer
	local source, groups = buffer.fromstring(text), #text // 4
	local out = buffer.create(groups * 3)
	for i = 0, groups - 1 do
		local three = buffer.readu32(HIGH, buffer.readu16(source, i * 4) * 4) + buffer.readu32(LOW, buffer.readu16(source, i * 4 + 2) * 4)
		if i < groups - 1 then
			buffer.writeu32(out, i * 3, three)
		else -- o último não pode passar do fim
			buffer.writeu16(out, i * 3, three % 65536)
			buffer.writeu8(out, i * 3 + 2, three // 65536)
		end
	end
	return out
end

local function buildMesh(entry: any, live: Live?): MeshPart
	local data = CarMesh.decode(entry.Data)
	local count, faces = buffer.readu16(data, 0), buffer.readu16(data, 2)
	local size: Vector3 = entry.Max - entry.Min
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		error("o Roblox não liberou a criação de malhas")
	end
	local points, normals = table.create(count), table.create(count)
	local at = 4
	for i = 1, count do
		local x, y, z = buffer.readu16(data, at), buffer.readu16(data, at + 2), buffer.readu16(data, at + 4)
		local p = Vector3.new((x / 65535 - 0.5) * size.X, (y / 65535 - 0.5) * size.Y, (z / 65535 - 0.5) * size.Z)
		local n = Vector3.new(buffer.readi8(data, at + 6), buffer.readi8(data, at + 7), buffer.readi8(data, at + 8)).Unit
		points[i], normals[i] = mesh:AddVertex(p), mesh:AddNormal(n)
		if live then
			live.points[i], live.normals[i] = p, n
		end
		at += 9
	end
	for i = 1, faces do
		local a, b, c = buffer.readu16(data, at) + 1, buffer.readu16(data, at + 2) + 1, buffer.readu16(data, at + 4) + 1
		mesh:SetFaceNormals(mesh:AddTriangle(points[a], points[b], points[c]), { normals[a], normals[b], normals[c] })
		at += 6
		if i % 1500 == 0 then
			task.wait() -- divide o trabalho em vários quadros
		end
	end
	-- "congela" a malha pronta: gasta bem menos memória do que a editável
	local content = Content.fromObject(mesh)
	local ok, result, frozen = false, nil :: any, nil :: any
	if live then -- esta continua editável: a vela mexe quadro a quadro
		live.mesh, live.pointIds, live.normalIds = mesh, points, normals
	else
		ok, result, frozen = pcall(function(): (any, any)
			return AssetService:CreateDataModelContentAsync(content)
		end)
	end
	local isFrozen = ok and result == Enum.CreateContentResult.Success
	local part = AssetService:CreateMeshPartAsync(if isFrozen then frozen else content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not part then
		error("o Roblox não criou a MeshPart")
	end
	if isFrozen then
		mesh:Destroy()
	end
	part.Size = size
	return part
end

local function finish(part: MeshPart, name: string)
	local look = LOOKS[name]
	part.Name = name
	part.Color = look.Color
	part.Material = look.Material or Enum.Material.SmoothPlastic
	part.Transparency = look.Transparency or 0
	part.Reflectance = look.Reflectance or 0
	part.Anchored, part.Massless = false, true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = name == "Paint" or name == "Sail" or name == "Wood" or name == "Hull" or name == "Linen" or name == "Tire"
end

-- As peças pedidas, montadas de novo com a malha editável (uma por barco). Pode falhar: chame com pcall
function CarMesh.live(id: string, names: { [string]: boolean }): { Live }
	local list: { Live } = {}
	for page = 1, 9 do
		local module = script.Parent:WaitForChild("CarMeshes"):FindFirstChild(id .. page)
		if not module then
			break
		end
		for _, entry in ipairs((require :: any)(module)) do
			if names[entry.Name] then
				local live: Live = { name = entry.Name, part = nil :: any, mesh = nil, center = (entry.Min + entry.Max) / 2, pointIds = {}, normalIds = {}, points = {}, normals = {} }
				live.part = buildMesh(entry, live)
				finish(live.part, entry.Name)
				table.insert(list, live)
			end
		end
	end
	return list
end

local cache: { [string]: { Piece } } = {}
local building: { [string]: boolean } = {}
local function piecesOf(id: string): { Piece }
	local limit = os.clock() + 20
	while building[id] and os.clock() < limit do
		task.wait() -- outro script já está montando este modelo
	end
	if cache[id] then
		return cache[id]
	end
	building[id] = true
	task.delay(20, function()
		building[id] = nil -- se a montagem falhou no meio, libera
	end)
	local list: { Piece } = {}
	for page = 1, 9 do
		local module = script.Parent:WaitForChild("CarMeshes"):FindFirstChild(id .. page)
		if not module then
			break
		end
		for _, entry in ipairs((require :: any)(module)) do
			local part = buildMesh(entry, nil)
			finish(part, entry.Name)
			table.insert(list, { name = entry.Name, part = part, center = (entry.Min + entry.Max) / 2 })
		end
	end
	if #list == 0 then
		error("sem malha para o carro " .. id)
	end
	cache[id] = list
	building[id] = nil
	return list
end

-- Veste o carro. height = altura do centro do chassi acima do chão (as malhas têm o chão em Y = 0)
function CarMesh.dress(car: Model, height: number)
	local chassis = car:FindFirstChild("Chassis") :: BasePart
	local pieces = piecesOf(car:GetAttribute("VehicleId") :: string)
	local skin = Instance.new("Folder")
	skin.Name = "Skin"
	local function put(piece: Piece, to: BasePart, offset: CFrame)
		local p = piece.part:Clone()
		if piece.name == "Paint" then
			p.Color = car:GetAttribute("Paint") :: Color3
		end
		p.CFrame = to.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = to, p, offset
		weld.Parent = p
		p.Parent = skin
	end
	for _, piece in ipairs(pieces) do
		if ON_WHEEL[piece.name] then
			for i = 1, 4 do -- a malha é a da esquerda; na direita vira o lado de fora para fora
				put(piece, car:FindFirstChild("Wheel" .. i) :: BasePart, CFrame.Angles(0, if i % 2 == 0 then math.pi else 0, 0) * CFrame.new(piece.center))
			end
		else
			put(piece, chassis, CFrame.new(piece.center - Vector3.new(0, height, 0)))
		end
	end
	for _, d in ipairs(car:GetDescendants()) do -- esconde (só nesta tela) o carro simples
		if d:IsA("BasePart") then
			d.Transparency = 1
			d.CastShadow = false
		end
	end
	skin.Parent = car
end

-- o modelo parado, para mostrar numa janela (menu Barcos). Sem permissão de malhas devolve nil
function CarMesh.show(id: string): Model?
	local ok, pieces = pcall(piecesOf, id)
	if not ok then
		return nil
	end
	local model = Instance.new("Model")
	for _, piece in ipairs(pieces :: { Piece }) do
		if not ON_WHEEL[piece.name] then
			local p = piece.part:Clone()
			p.Anchored = true
			p.CFrame = CFrame.new(piece.center)
			p.Parent = model
		end
	end
	return model
end

return CarMesh
