--!strict
-- RoupaModelo (ModuleScript) — ReplicatedStorage > Modules > RoupaModelo
-- Veste um personagem R6 com um modelo do dono do jogo (ReplicatedStorage > Modelos), separado em pastas com o nome de cada membro.
-- Enquanto a roupa está no corpo, o que é do avatar some (camisa, calça, cabelo, chapéus e os braços, que o modelo traz) e a pele fica no tom do
-- modelo. O valor de antes fica guardado em atributos na própria peça: `strip` devolve tudo, até numa cópia do corpo (janelas). Só no CLIENTE.

local Modelos = require(script.Parent:WaitForChild("Modelos"))

local RoupaModelo = {}

type Suit = { Skin: Color3, Hide: { string } }
local SUITS: { [string]: Suit } = {
	Goku = { Skin = Color3.fromRGB(222, 174, 152), Hide = { "Right Arm", "Left Arm" } },
}
local LIMBS = { "Head", "Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
local TONES = { "HeadColor3", "TorsoColor3", "RightArmColor3", "LeftArmColor3", "RightLegColor3", "LeftLegColor3" }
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

function RoupaModelo.strip(char: Model)
	if not char:GetAttribute(WORN) then
		return
	end
	char:SetAttribute(WORN, nil)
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
