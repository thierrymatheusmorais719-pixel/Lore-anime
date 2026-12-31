--!strict
-- Catalogo (ModuleScript) — ServerScriptService > Social > Catalogo
-- Traz da loja do Roblox os cabelos, as roupas e os acessórios que a página APARÊNCIA oferece (AparenciaConfig, `Items`). O próprio Roblox monta o item num boneco-molde R6 e daqui
-- saem cópias: cada item é pedido uma vez só por servidor. O que não carregar pode ser pedido de novo depois de RETRY segundos.

local Players = game:GetService("Players")
local Catalogo = {}
local PATIENCE, RETRY = 12, 20 -- segundos
local FIELD: { [string]: string } = { Manga = "ShouldersAccessory", Cabelo = "HairAccessory", Camisa = "Shirt", Calca = "Pants", Costas = "BackAccessory", Mascara = "FaceAccessory", Cabeca = "HatAccessory", Frente = "FrontAccessory", Cintura = "WaistAccessory", Chapeu = "NeckAccessory" } -- onde cada tipo entra no HumanoidDescription
local CLOTH = { Shirt = true, Pants = true } -- o resto é acessório, e o corpo escolhe pelo tipo o que sai e o que some nos modos do Naruto
local TYPE: { [string]: Enum.AccessoryType } = { Manga = Enum.AccessoryType.Shoulder, Cabelo = Enum.AccessoryType.Hair, Costas = Enum.AccessoryType.Back, Mascara = Enum.AccessoryType.Face, Cabeca = Enum.AccessoryType.Hat, Frente = Enum.AccessoryType.Front, Cintura = Enum.AccessoryType.Waist, Chapeu = Enum.AccessoryType.Neck }
local molds: { [number]: Instance } = {}
local loading: { [number]: boolean } = {}
local failed: { [number]: number } = {}

function Catalogo.has(id: number): boolean
	return molds[id] ~= nil
end
function Catalogo.copy(id: number): Instance?
	local mold = molds[id]
	return if mold then mold:Clone() else nil
end

-- deixa o item inteiro de uma cor só: a imagem que vem por cima da malha sai e fica a forma do cabelo, com a luz do jogo
function Catalogo.paint(item: Instance, color: Color3)
	for _, d in ipairs(item:GetDescendants()) do
		if d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Color = color
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
		elseif d:IsA("SpecialMesh") then
			d.TextureId, d.VertexColor = "", Vector3.one
		end
	end
end

-- espera o item chegar; false = não veio. `slot` = o Id do tipo na página
function Catalogo.load(id: number, slot: string): boolean
	if molds[id] then
		return true
	elseif failed[id] and os.clock() - failed[id] < RETRY then
		return false
	end
	local limit = os.clock() + PATIENCE
	if not loading[id] then
		loading[id] = true
		task.spawn(function()
			local ok, result = pcall(function()
				local ask = Instance.new("HumanoidDescription")
				local field = FIELD[slot];
				(ask :: any)[field] = if CLOTH[field] then id else tostring(id)
				return Players:CreateHumanoidModelFromDescriptionAsync(ask, Enum.HumanoidRigType.R6)
			end)
			local item = ok and result:FindFirstChildOfClass(if CLOTH[FIELD[slot]] then FIELD[slot] else "Accessory")
			if item then
				for _, d in ipairs(item:GetDescendants()) do
					if d:IsA("Weld") or d:IsA("LuaSourceContainer") then
						d:Destroy() -- a solda do molde aponta para o boneco dele
					elseif d:IsA("BasePart") then
						d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, false, true
					end
				end
				item.Parent = nil
				if item:IsA("Accessory") then
					item.AccessoryType = TYPE[slot]
				end
				molds[id], failed[id] = item, nil
			else
				failed[id] = os.clock()
				warn(string.format("[Catalogo] %s %d não carregou: %s", slot, id, if ok then "item vazio" else tostring(result)))
			end
			if ok then
				result:Destroy()
			end
			loading[id] = nil
		end)
	end
	while loading[id] and os.clock() < limit do
		task.wait(0.05)
	end
	return molds[id] ~= nil
end

return Catalogo
