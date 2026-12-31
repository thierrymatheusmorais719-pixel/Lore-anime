--!strict
-- RoupaLoja (ModuleScript) — ServerScriptService > Social > RoupaLoja
-- Traz da loja do Roblox a roupa dos lutadores que vestem itens de lá (GameConfig.RoupaLutadores) e deixa uma cópia de cada peça em
-- ReplicatedStorage > RoupaLoja > (lutador). Quem veste é o cliente (RoupaModelo.shop), no corpo e nas janelas.
-- Peça que não carregar é pedida de novo algumas vezes; as outras já ficam valendo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local Catalogo = require(script.Parent:WaitForChild("Catalogo"))

local RoupaLoja = {}
local TRIES, PAUSE = 10, 25 -- pedidos por peça e segundos entre eles (o Catalogo só aceita repetir depois de 20)
local GAP = 0.05 -- segundos entre o primeiro pedido de uma peça e o da seguinte: a loja recusa muitos pedidos de uma vez

function RoupaLoja.start()
	local depot = Instance.new("Folder")
	depot.Name = "RoupaLoja"
	local turn = 0
	for fighter, list in pairs(GameConfig.RoupaLutadores) do
		local shelf = Instance.new("Folder")
		shelf.Name = fighter
		shelf.Parent = depot
		for _, item in ipairs(list) do
			turn += 1
			task.delay(turn * GAP, function()
				for _ = 1, TRIES do
					if Catalogo.load(item.Id, item.Slot) then
						local piece = Catalogo.copy(item.Id) :: Instance
						piece.Name = item.Name
						piece:SetAttribute("Slot", item.Slot)
						piece:SetAttribute("Forma", item.Forma)
						piece:SetAttribute("Rosto", item.Rosto)
						piece.Parent = shelf
						return
					end
					task.wait(PAUSE)
				end
			end)
		end
	end
	depot.Parent = ReplicatedStorage
end

return RoupaLoja
