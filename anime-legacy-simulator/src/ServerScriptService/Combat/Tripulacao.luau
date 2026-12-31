--!strict
-- Tripulacao (ModuleScript) — ServerScriptService > Combat > Tripulacao
-- Personagem e cor da faixa escolhidos na tela inicial (CrewConfig). Também guarda quem ainda está na tela inicial (atributo NoMenu): essa pessoa não é
-- atacada e também não ataca. A proteção só existe uma vez por entrada no jogo, então reabrir o menu no meio da luta não protege.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CrewConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("CrewConfig"))
local Core = ServerScriptService:WaitForChild("Core")
local DataManager = require(Core:WaitForChild("DataManager"))
local RemoteGuard = require(Core:WaitForChild("RemoteGuard"))
local CrewRequest = DataManager.remote("CrewRequest", "RemoteEvent") :: RemoteEvent

local Tripulacao = {}

local welcomed: { [Player]: boolean } = {}

function Tripulacao.start()
	CrewRequest.OnServerEvent:Connect(function(player: Player, action: any, value: any)
		if not RemoteGuard.allow(player, "CrewRequest", action, value) then
			return
		end
		if action == "Hero" and type(value) == "number" and CrewConfig.Heroes[value] then
			player:SetAttribute("Hero", value)
		elseif action == "Cor" and type(value) == "number" and CrewConfig.Colors[value] then
			player:SetAttribute("Cor", value)
		elseif action == "Menu" and not welcomed[player] then
			welcomed[player] = true
			player:SetAttribute("NoMenu", true)
		elseif action == "Play" then
			welcomed[player] = true
			player:SetAttribute("NoMenu", nil)
		end
	end)
	local function setup(player: Player)
		player:SetAttribute("Hero", player:GetAttribute("Hero") or 1)
		player:SetAttribute("Cor", player:GetAttribute("Cor") or 1)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in ipairs(Players:GetPlayers()) do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		welcomed[player] = nil
	end)
end

return Tripulacao
