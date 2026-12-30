--!strict
-- Catalogo (ModuleScript) — ServerScriptService > Social > Catalogo
-- Traz os cabelos da loja do Roblox que a página APARÊNCIA oferece (AparenciaConfig, `Items`). O próprio Roblox monta o item num boneco-molde R6 e daqui
-- saem cópias: cada cabelo é pedido uma vez só por servidor. O que não carregar pode ser pedido de novo depois de RETRY segundos.

local Players = game:GetService("Players")
local Catalogo = {}
local PATIENCE, RETRY = 12, 20 -- segundos
local molds: { [number]: Accessory } = {}
local loading: { [number]: boolean } = {}
local failed: { [number]: number } = {}

function Catalogo.has(id: number): boolean
	return molds[id] ~= nil
end
function Catalogo.copy(id: number): Accessory?
	local mold = molds[id]
	return if mold then mold:Clone() else nil
end

-- deixa o item inteiro de uma cor só: a imagem que vem por cima da malha sai e fica a forma do cabelo, com a luz do jogo
function Catalogo.paint(item: Accessory, color: Color3)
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

-- espera o item chegar; false = não veio
function Catalogo.load(id: number): boolean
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
				ask.HairAccessory = tostring(id)
				return Players:CreateHumanoidModelFromDescriptionAsync(ask, Enum.HumanoidRigType.R6)
			end)
			local item = ok and result:FindFirstChildOfClass("Accessory")
			if item then
				for _, d in ipairs(item:GetDescendants()) do
					if d:IsA("Weld") or d:IsA("LuaSourceContainer") then
						d:Destroy() -- a solda do molde aponta para o boneco dele
					elseif d:IsA("BasePart") then
						d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, false, true
					end
				end
				item.Parent = nil
				item.AccessoryType = Enum.AccessoryType.Hair
				molds[id], failed[id] = item, nil
			else
				failed[id] = os.clock()
				warn(string.format("[Catalogo] o cabelo %d não carregou: %s", id, if ok then "item vazio" else tostring(result)))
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
