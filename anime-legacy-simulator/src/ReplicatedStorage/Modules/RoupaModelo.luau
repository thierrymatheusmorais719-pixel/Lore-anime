--!strict
-- RoupaModelo (ModuleScript) — ReplicatedStorage > Modules > RoupaModelo
-- Veste um personagem R6 com um modelo do dono do jogo (ReplicatedStorage > Modelos), separado em pastas com o nome de cada membro.
-- Enquanto a roupa está no corpo, o que é do avatar some (camisa, calça, cabelo, chapéus e os braços, que o modelo traz) e a pele fica no tom do
-- modelo. O valor de antes fica guardado em atributos na própria peça: `strip` devolve tudo, até numa cópia do corpo (janelas). Só no CLIENTE.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))

local RoupaModelo = {}

type Suit = { Skin: Color3, Hide: { string } }
local SUITS: { [string]: Suit } = {
	Goku = { Skin = Color3.fromRGB(222, 174, 152), Hide = { "Right Arm", "Left Arm" } },
}
local LIMBS = { "Head", "Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
local TONES = { "HeadColor3", "TorsoColor3", "RightArmColor3", "LeftArmColor3", "RightLegColor3", "LeftLegColor3" }
local MADE = "RoupaCriada"
local OLD, PUT, WORN = "Antes_", "Posto_", "RoupaModelo" -- valor de antes e valor que a roupa pôs, em cada peça

local function set(item: Instance, name: string, value: any)
	local any: any = item
	item:SetAttribute(PUT .. name, value)
	if item:GetAttribute(OLD .. name) == nil then
		item:SetAttribute(OLD .. name, any[name])
	end
	any[name] = value
end

-- põe as peças em `suit` (a pasta "Traje" do personagem), soldadas em cada membro. false = o modelo não chegou ou o corpo não é R6
function RoupaModelo.wear(char: Model, name: string, suit: Instance): boolean
	local look, kit = SUITS[name], Modelos.find(name, 5)
	if not look or not kit or not char:FindFirstChild("Torso") then
		return false
	end
	char:SetAttribute(WORN, true)
	for _, group in ipairs(kit:GetChildren()) do
		local host = char:FindFirstChild(group.Name)
		if host and host:IsA("BasePart") then
			for _, piece in ipairs(group:GetChildren()) do
				if piece:IsA("BasePart") then
					local part = piece:Clone()
					part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
					part.CFrame = host.CFrame * piece.CFrame
					local weld = Instance.new("Weld")
					weld.Part0, weld.Part1, weld.C0 = host, part, piece.CFrame
					weld.Parent = part
					part.Parent = suit
				end
			end
		end
	end
	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Shirt") then
			set(item, "ShirtTemplate", "")
		elseif item:IsA("Pants") then
			set(item, "PantsTemplate", "")
		elseif item:IsA("ShirtGraphic") then
			set(item, "Graphic", "")
		elseif item:IsA("BodyColors") then
			for _, tone in ipairs(TONES) do
				set(item, tone, look.Skin)
			end
		elseif item:IsA("Accessory") then
			for _, d in ipairs(item:GetDescendants()) do
				if d:IsA("BasePart") then
					set(d, "Transparency", 1)
				end
			end
		elseif item:IsA("Folder") and item.Name == "Aparencia" then -- camisa e calça da página APARÊNCIA
			for _, d in ipairs(item:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") then
					set(d, "Transparency", 1)
				end
			end
		end
	end
	for _, limb in ipairs(LIMBS) do
		local part = char:FindFirstChild(limb)
		if part and part:IsA("BasePart") then
			set(part, "Color", look.Skin)
			if table.find(look.Hide, limb) then
				set(part, "Transparency", 1)
			end
			local face = part:FindFirstChild("AparenciaRosto") -- a cabeça clássica que segura o rosto escolhido
			if face and face:IsA("BasePart") then
				set(face, "Color", look.Skin)
			end
		end
	end
	return true
end

-- roupa que veio da loja do Roblox (ReplicatedStorage > RoupaLoja > lutador, posta lá pelo servidor). `own` = membros que o jogador vestiu na página
-- APARÊNCIA: esses ficam como estão. false = nada chegou ainda
local PLACE: { [string]: { any } } = { -- ponto de encaixe do acessório -> membro do R6 e lugar padrão, para corpo sem o ponto
	BodyBackAttachment = { "Torso", CFrame.new(0, 0, 0.5) }, BodyFrontAttachment = { "Torso", CFrame.new(0, 0, -0.5) }, NeckAttachment = { "Torso", CFrame.new(0, 1, 0) },
	WaistCenterAttachment = { "Torso", CFrame.new(0, -1, 0) }, WaistFrontAttachment = { "Torso", CFrame.new(0, -1, -0.5) }, WaistBackAttachment = { "Torso", CFrame.new(0, -1, 0.5) },
	LeftCollarAttachment = { "Torso", CFrame.new(-1, 1, 0) }, RightCollarAttachment = { "Torso", CFrame.new(1, 1, 0) },
	HairAttachment = { "Head", CFrame.new(0, 0.6, 0) }, HatAttachment = { "Head", CFrame.new(0, 0.6, 0) },
	FaceFrontAttachment = { "Head", CFrame.new(0, 0, -0.6) }, FaceCenterAttachment = { "Head", CFrame.new(0, 0, 0) },
	LeftShoulderAttachment = { "Left Arm", CFrame.new(0, 1, 0) }, RightShoulderAttachment = { "Right Arm", CFrame.new(0, 1, 0) },
}
local COVERS: { [Enum.AccessoryType]: boolean } = { [Enum.AccessoryType.Back] = true, [Enum.AccessoryType.Shoulder] = true, [Enum.AccessoryType.Neck] = true, [Enum.AccessoryType.Front] = true, [Enum.AccessoryType.Waist] = true }
local HAIR: { [Enum.AccessoryType]: boolean } = { [Enum.AccessoryType.Hair] = true, [Enum.AccessoryType.Hat] = true }
local FACE: { [Enum.AccessoryType]: boolean } = { [Enum.AccessoryType.Face] = true }
RoupaModelo.Form = "RoupaDesperta" -- atributo do corpo: true = veste as peças de Forma "Desperto"
-- a pele da forma desperta (cabeça, tronco e braços) na cor das peças dela (GameConfig.PeleDesperta), e sem a camisa do avatar, que apareceria nas frestas
local SKINS: { { string } } = { { "Head", "HeadColor3", "Head" }, { "Torso", "TorsoColor3", "Torso" }, { "Right Arm", "RightArmColor3", "Torso" }, { "Left Arm", "LeftArmColor3", "Torso" } }
local function tint(char: Model, own: { [string]: boolean }, robe: boolean, skin: Color3)
	local tones = char:FindFirstChildOfClass("BodyColors")
	for _, s in ipairs(SKINS) do
		local part = char:FindFirstChild(s[1])
		if part and part:IsA("BasePart") and not own[s[3]] then
			if tones then
				set(tones, s[2], skin)
			end
			set(part, "Color", skin)
		end
	end
	if robe and not own.Torso then
		for _, kind in ipairs({ "Shirt", "ShirtGraphic" }) do
			local cloth = char:FindFirstChildOfClass(kind)
			if cloth then
				set(cloth, if kind == "Shirt" then "ShirtTemplate" else "Graphic", "")
			end
		end
	end
end
function RoupaModelo.shop(char: Model, id: string, suit: Instance, own: { [string]: boolean }): boolean
	local depot = game:GetService("ReplicatedStorage"):FindFirstChild("RoupaLoja")
	local shelf = depot and depot:FindFirstChild(id)
	if not shelf or #shelf:GetChildren() == 0 or not char:FindFirstChild("Torso") then
		return false
	end
	char:SetAttribute(WORN, true)
	local robe, wig, mask, lenses = false, false, false, false
	local form = if char:GetAttribute(RoupaModelo.Form) then "Desperto" else "Normal"
	for _, piece in ipairs(shelf:GetChildren()) do
		local only = piece:GetAttribute("Forma")
		if only and only ~= form then
			continue
		end
		local cloth = piece:IsA("Shirt") or piece:IsA("Pants")
		if cloth and not own[if piece:IsA("Shirt") then "Torso" else "RightLeg"] then
			local key = piece.ClassName .. "Template"
			local there = char:FindFirstChildOfClass(piece.ClassName)
			if not there then
				there = Instance.new(piece.ClassName :: any) :: any
				there:SetAttribute(MADE, true)
				there.Name = piece.ClassName
				there.Parent = char
			end
			set(there :: Instance, key, (piece :: any)[key])
			if piece:IsA("Shirt") then
				local print = char:FindFirstChildOfClass("ShirtGraphic")
				if print then
					set(print, "Graphic", "")
				end
			end
		elseif piece:IsA("Accessory") and not own[if HAIR[piece.AccessoryType] then "Head" else "Torso"] then
			local handle = piece:FindFirstChild("Handle")
			local hook, place = nil, nil
			for _, d in ipairs(if handle then handle:GetChildren() else {}) do
				if d:IsA("Attachment") and PLACE[d.Name] then
					hook, place = d, PLACE[d.Name]
				end
			end
			local host = place and char:FindFirstChild(place[1])
			if handle and handle:IsA("BasePart") and hook and place and host and host:IsA("BasePart") then
				local point = host:FindFirstChild(hook.Name)
				local at = (if point and point:IsA("Attachment") then point.CFrame else place[2]) * hook.CFrame:Inverse()
				local part = handle:Clone()
				part.Name = piece.Name
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
				part.CFrame = host.CFrame * at
				local weld = Instance.new("Weld")
				weld.Part0, weld.Part1, weld.C0 = host, part, at
				weld.Parent = part
				part.Parent = suit
				mask = mask or piece:GetAttribute("Rosto") == true -- a cabeça inteira da loja já traz o rosto
				if FACE[piece.AccessoryType] then
					mask, lenses = true, lenses or piece.Name == "Oculos"
				elseif HAIR[piece.AccessoryType] then
					wig = true
				else
					robe = true
				end
			end
		end
	end
	if mask and not lenses then -- (óculos deixam o rosto à mostra) o rosto inteiro é da loja: o desenho do avatar e os óculos dele ficariam por cima
		local head = char:FindFirstChild("Head")
		for _, d in ipairs(if head then head:GetDescendants() else {}) do
			if d:IsA("Decal") then
				set(d, "Transparency", 1)
			end
		end
	end
	local skin = GameConfig.PeleDesperta[id]
	if form == "Desperto" and skin then
		tint(char, own, robe, skin)
	end
	if robe or wig or mask then -- capa, ombreira ou cinto do avatar atravessaria a roupa; o cabelo e o chapéu dele, o cabelo do lutador
		for _, item in ipairs(char:GetChildren()) do
			if item:IsA("Accessory") and (robe and COVERS[item.AccessoryType] or mask and FACE[item.AccessoryType] or wig and HAIR[item.AccessoryType]) and not item:GetAttribute("Aparencia") then
				for _, d in ipairs(item:GetDescendants()) do
					if d:IsA("BasePart") then
						set(d, "Transparency", 1)
					end
				end
			end
		end
	end
	return true
end

function RoupaModelo.strip(char: Model)
	if not char:GetAttribute(WORN) then
		return
	end
	char:SetAttribute(WORN, nil)
	for _, item in ipairs(char:GetChildren()) do
		if item:GetAttribute(MADE) then
			item:Destroy() -- camisa ou calça que o jogador não tinha
		end
	end
	for _, d in ipairs(char:GetDescendants()) do
		for name, value in pairs(d:GetAttributes()) do
			if string.sub(name, 1, #OLD) == OLD then
				local key = string.sub(name, #OLD + 1)
				local put, now = d:GetAttribute(PUT .. key), (d :: any)[key]
				if put == now or (type(now) == "number" and type(put) == "number" and math.abs(now - put) < 0.01) or (typeof(now) == "Color3" and typeof(put) == "Color3" and now:ToHex() == put:ToHex()) then
					(d :: any)[key] = value -- se o servidor já trocou (cor da pele nova), fica o dele
				end
				d:SetAttribute(name, nil)
				d:SetAttribute(PUT .. key, nil)
			end
		end
	end
end

return RoupaModelo
