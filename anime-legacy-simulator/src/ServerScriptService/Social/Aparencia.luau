--!strict
-- Aparencia (ModuleScript) — ServerScriptService > Social > Aparencia
-- Põe no corpo R6 as escolhas da página APARÊNCIA (AparenciaConfig). Roda no servidor, então todos veem. O que é do avatar e sai do corpo fica
-- guardado e volta igual quando o jogador escolhe "Meu" de novo. Cabelo, barba, capa, gola e raça entram como acessórios; camisa e calça são
-- peças em volta de cada membro, na pasta "Aparencia" do personagem. O que é da loja do Roblox vem de Catalogo, já na cor escolhida. Olhos, sobrancelha e boca desenhados
-- são malhas do próprio jogo (SeaMesh) presas na cabeça, e todo rosto escolhido ganha pálpebras.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local AparenciaConfig = require(Modules:WaitForChild("AparenciaConfig"))
local Catalogo = require(script.Parent:WaitForChild("Catalogo"))
local Modelos = require(Modules:WaitForChild("Modelos"))
local Palpebra = require(Modules:WaitForChild("Palpebra"))
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))

local Aparencia = {}
local TAG = "Aparencia" -- atributo do que este módulo pôs no corpo (o valor é o tipo da peça)
local LIMBS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local TONES = { "HeadColor3", "TorsoColor3", "LeftArmColor3", "RightArmColor3", "LeftLegColor3", "RightLegColor3" }
local REPLACES: { [string]: Enum.AccessoryType } = { Cabelo = Enum.AccessoryType.Hair, Costas = Enum.AccessoryType.Back, Mascara = Enum.AccessoryType.Face, Cabeca = Enum.AccessoryType.Hat, Chapeu = Enum.AccessoryType.Neck } -- o que sai do avatar para a peça entrar
local HOOKS = { Head = { "HatAttachment", "HairAttachment", "FaceCenterAttachment" }, Torso = { "BodyBackAttachment", "NeckAttachment", "BodyFrontAttachment" } }

type Worn = { added: { Instance }, stored: { Instance }, values: { { any } } }
local worn: { [Model]: Worn } = setmetatable({}, { __mode = "k" }) :: any

local function free(part: BasePart)
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
end
local function fasten(host: BasePart, part: BasePart, at: CFrame)
	part.CFrame = host.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = host, part, at
	weld.Parent = part
end

-- acessório de uma ou mais malhas no mesmo membro. O encaixe do Roblox e a solda daqui dão exatamente no mesmo lugar
local function accessory(host: BasePart, id: string, source: Instance, tint: Color3?): Accessory?
	local item = Instance.new("Accessory")
	item.Name = "Aparencia" .. id
	item.AccessoryType = REPLACES[id] or Enum.AccessoryType.Unknown
	item:SetAttribute(TAG, id)
	local handle: BasePart? = nil
	for _, piece in ipairs(source:GetChildren()) do
		if piece:IsA("BasePart") then
			local at = piece.CFrame
			local part = piece:Clone()
			free(part)
			if tint then
				part.Color = tint
			end
			fasten(host, part, at)
			if not handle then
				handle = part
				part.Name = "Handle"
				for _, name in ipairs(HOOKS[host.Name] or {}) do
					local hook = host:FindFirstChild(name)
					if hook and hook:IsA("Attachment") then
						local mine = Instance.new("Attachment")
						mine.Name, mine.CFrame = name, at:Inverse() * hook.CFrame
						mine.Parent = part
						break
					end
				end
				part.Parent = item
			else
				part.Name = "Peca"
				part.Parent = handle
			end
		end
	end
	if not handle then
		item:Destroy()
		return nil
	end
	return item
end

-- os itens da loja que esta aparência usa
local function items(look: AparenciaConfig.Look): { { id: number, slot: string } }
	local list = {}
	for _, slot in ipairs(AparenciaConfig.Slots) do
		local id = AparenciaConfig.item(slot, look[slot.Id] or 0)
		if id then
			table.insert(list, { id = id, slot = slot.Id })
		end
	end
	return list
end
-- os desenhos do rosto (malhas lisas); são montados uma vez, e até lá o rosto espera
local carved: SeaMesh.Pieces? = nil
local function relief(look: AparenciaConfig.Look): boolean -- esta aparência usa algum?
	for _, id in ipairs(AparenciaConfig.Face) do
		if (look[id] or 0) > 0 then
			return true -- mesmo com imagens, a piscada é uma folha destas, e os olhos ou a sobrancelha podem ser os de reserva
		end
	end
	return false
end
function Aparencia.ready(look: AparenciaConfig.Look): boolean
	if not carved and relief(look) then
		return false
	end
	for _, item in ipairs(items(look)) do
		if not Catalogo.has(item.id) then
			return false
		end
	end
	return true
end
function Aparencia.load(look: AparenciaConfig.Look): boolean -- espera a loja; false = algum item não veio
	local fine = true
	if not carved and relief(look) then
		carved = SeaMesh.pieces(AparenciaConfig.Relief)
	end
	for _, item in ipairs(items(look)) do -- todos de uma vez
		task.spawn(Catalogo.load, item.id, item.slot)
	end
	for _, item in ipairs(items(look)) do
		fine = Catalogo.load(item.id, item.slot) and fine
	end
	return fine
end

function Aparencia.strip(char: Model): boolean -- havia alguma coisa para tirar?
	local w = worn[char]
	if not w then
		return false
	end
	worn[char] = nil
	for _, thing in ipairs(w.added) do
		thing:Destroy()
	end
	for _, one in ipairs(w.values) do
		one[1][one[2]] = one[3]
	end
	for _, thing in ipairs(w.stored) do
		thing.Parent = if thing:IsA("Decal") then char:FindFirstChild("Head") else char
	end
	for _, slot in ipairs(AparenciaConfig.Slots) do
		char:SetAttribute(TAG .. slot.Id, nil)
	end
	return true
end

function Aparencia.apply(char: Model, look: AparenciaConfig.Look): boolean -- o corpo mudou?
	local had = Aparencia.strip(char)
	local head, torso = char:FindFirstChild("Head"), char:FindFirstChild("Torso")
	if AparenciaConfig.encode(look) == "" or not head or not head:IsA("BasePart") or not torso or not torso:IsA("BasePart") then
		return had
	end
	local w: Worn = { added = {}, stored = {}, values = {} }
	worn[char] = w
	local function store(thing: Instance)
		thing.Parent = nil
		table.insert(w.stored, thing)
	end
	local function set(thing: any, key: string, value: any)
		table.insert(w.values, 1, { thing, key, thing[key] }) -- a volta é na ordem contrária
		thing[key] = value
	end
	local function add(thing: Instance, parent: Instance)
		thing.Parent = parent
		table.insert(w.added, thing)
	end
	local function color(id: string): Color3?
		local slot = AparenciaConfig.slot(id) :: AparenciaConfig.Slot
		return (slot.Colors :: { Color3 })[look[id] or AparenciaConfig.default(id)]
	end

	local skin = color("Pele")
	if skin then
		local tones = char:FindFirstChildOfClass("BodyColors")
		if tones then
			for _, tone in ipairs(TONES) do
				set(tones, tone, skin)
			end
		end
		for _, name in ipairs(LIMBS) do
			local part = char:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				set(part, "Color", skin)
			end
		end
	end

	local hair = color("CorCabelo")
	-- rosto: cada parte é uma imagem ou um desenho em malha lisa na mesma face da cabeça. Escolheu uma, as outras também são as da lista
	local face = false
	for _, id in ipairs(AparenciaConfig.Face) do
		face = face or (look[id] or 0) > 0
	end
	if face then
		for _, d in ipairs(head:GetChildren()) do
			if d:IsA("Decal") then
				store(d)
			end
		end
		local host: BasePart = head
		local shape = head:FindFirstChildOfClass("SpecialMesh")
		if head:IsA("MeshPart") or not shape or shape.MeshType ~= Enum.MeshType.Head then -- cabeça com desenho próprio: entra uma cabeça clássica no lugar
			local shell = Instance.new("Part")
			shell.Name = "AparenciaRosto"
			shell.Size = Vector3.new(2, 1, 1)
			shell.Color, shell.Material = head.Color, Enum.Material.SmoothPlastic
			shell.TopSurface, shell.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			free(shell)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType, mesh.Scale = Enum.MeshType.Head, Vector3.one * 1.25
			mesh.Parent = shell
			fasten(head, shell, CFrame.identity)
			set(head, "Transparency", 1)
			add(shell, head)
			host = shell
		end
		-- um desenho na cabeça; nil = o Roblox não liberou malhas (a forma de reserva não serve de rosto)
		local k = host.Size.X / 2
		local function carve(name: string, tint: Color3?): (BasePart?, CFrame)
			local piece = carved and carved[name]
			if not piece or not piece.part:IsA("MeshPart") then
				return nil, CFrame.identity
			end
			local part = piece.part:Clone()
			part.Size = piece.size * k
			free(part)
			part.CastShadow = false
			if tint then
				part.Color = tint
			end
			return part, CFrame.new(piece.center * k)
		end
		local function stick(id: string, name: string, tint: Color3?): boolean
			local part, at = carve(name, tint)
			if not part then
				return false
			end
			part.Name = "Aparencia" .. id
			Palpebra.mark(part, at)
			part:SetAttribute("Relevo", id) -- o olhar que acende esconde os olhos e deixa o resto (OlharTempestade)
			fasten(host, part, at)
			add(part, host)
			return true
		end
		local auto = (look.Olhos or 0) == 0 -- sem olhos, o rosto ficaria vazio
		for _, id in ipairs(AparenciaConfig.Face) do
			local slot = AparenciaConfig.slot(id) :: AparenciaConfig.Slot
			local index = look[id] or 0
			if auto and index == 0 then
				index = if id == "Olhos" then slot.New :: number elseif id == "Sobrancelha" then 1 else 0
			end
			local mesh = AparenciaConfig.mesh(slot, index)
			if mesh then
				local tint = if id == "Sobrancelha" then hair or AparenciaConfig.Dark else nil
				local done = stick(id, mesh, tint)
				if done and id == "Olhos" then
					if carved and carved[mesh .. "Iris"] then
						stick("OlhosIris", mesh .. "Iris", AparenciaConfig.iris(look, slot, index))
					end
					local part, at = carve(mesh .. "Palpebra")
					if part then
						local lids = Palpebra.carved(host, part, at)
						add(lids, host)
						CollectionService:AddTag(lids, Palpebra.Tag)
					end
				end
				index = if not done and id == "Olhos" then 1 else 0 -- sem malha, os olhos são uma imagem
			end
			if index > 0 then
				local d = Instance.new("Decal")
				d.Name, d.Face, d.Texture = "Aparencia" .. id, Enum.NormalId.Front, AparenciaConfig.icon(slot, index)
				add(d, host)
				if slot.Lids then
					local left, at = carve("PalpebraLisa")
					local right = carve("PalpebraLisa")
					local lids = if left and right then Palpebra.flat(host, { left, right }, at, slot.Lids[index]) else Palpebra.create(host, slot.Lids[index])
					add(lids, host)
					CollectionService:AddTag(lids, Palpebra.Tag)
				end
			end
		end
	end

	local shelf = Modelos.find("Aparencia", 5)
	local clothes: Folder? = nil
	for _, slot in ipairs(AparenciaConfig.Slots) do
		local index = look[slot.Id] or 0
		local shop = AparenciaConfig.item(slot, index)
		local box = shelf and slot.Models and index > 0 and shelf:FindFirstChild(slot.Id)
		local source = box and not shop and box:FindFirstChild((slot.Models :: { string })[index])
		local bought = shop and Catalogo.copy(shop) -- se a loja não respondeu, fica o do avatar
		if source or bought then
			if bought and not bought:IsA("Accessory") then -- camisa ou calça da loja: é a roupa comum do Roblox, uma só por corpo
				for _, item in ipairs(char:GetChildren()) do
					if item.ClassName == bought.ClassName or (slot.Id == "Camisa" and item:IsA("ShirtGraphic")) then
						store(item)
					end
				end
				bought.Name = TAG .. slot.Id
				bought:SetAttribute(TAG, slot.Id)
				add(bought, char)
			elseif source and (slot.Id == "Camisa" or slot.Id == "Calca") then
				local folder = clothes or Instance.new("Folder")
				clothes = folder
				folder.Name = TAG
				for _, piece in ipairs(source:GetChildren()) do
					local host = char:FindFirstChild(piece.Name)
					if piece:IsA("BasePart") and host and host:IsA("BasePart") then
						local part = piece:Clone()
						free(part)
						part:SetAttribute(TAG, slot.Id)
						fasten(host, part, piece.CFrame)
						part.Parent = folder
					end
				end
			else
				local kind = REPLACES[slot.Id]
				if kind then
					for _, item in ipairs(char:GetChildren()) do
						if item:IsA("Accessory") and item.AccessoryType == kind and not item:GetAttribute(TAG) and not item:GetAttribute("RoupaSabio") then
							store(item)
						end
					end
				end
				local human = char:FindFirstChildOfClass("Humanoid")
				if bought and human and bought:IsA("Accessory") then
					bought.Name = TAG .. slot.Id
					bought:SetAttribute(TAG, slot.Id)
					if hair and slot.Id == "Cabelo" then
						Catalogo.paint(bought, hair)
					end
					table.insert(w.added, bought)
					human:AddAccessory(bought) -- o Roblox prende pelo ponto certo da cabeça
				end
				local item = source and accessory(if slot.Id == "Costas" then torso else head, slot.Id, source, if slot.Id == "Cabelo" or slot.Id == "Barba" then hair or AparenciaConfig.Dark else nil)
				if item then
					add(item, char)
				end
			end
			char:SetAttribute(TAG .. slot.Id, true) -- a roupa do lutador deixa este lugar livre (Lutas.dress)
		end
	end
	if clothes then
		add(clothes, char)
	end
	return true
end

return Aparencia
