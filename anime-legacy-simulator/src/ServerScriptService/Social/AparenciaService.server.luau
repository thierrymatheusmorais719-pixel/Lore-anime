--!strict
-- AparenciaService (Script) — ServerScriptService > Social > AparenciaService
-- Atende a página APARÊNCIA: confere se a escolha existe, guarda junto com o resto do progresso (DataManager) e veste o personagem. Também veste de
-- novo a cada vez que o personagem nasce.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local AparenciaConfig = require(Modules:WaitForChild("AparenciaConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Core = ServerScriptService:WaitForChild("Core")
local DataManager = require(Core:WaitForChild("DataManager"))
local RemoteGuard = require(Core:WaitForChild("RemoteGuard"))
local Aparencia = require(script.Parent:WaitForChild("Aparencia"))
local AparenciaRequest = DataManager.remote("AparenciaRequest", "RemoteEvent") :: RemoteEvent
local PATIENCE = 10 -- segundos esperando o avatar do Roblox terminar de carregar

local function wear(player: Player, char: Model, born: boolean?)
	local value = player:GetAttribute("Aparencia")
	local look = AparenciaConfig.decode(value)
	if not Aparencia.ready(look) then -- cabelo da loja que este servidor ainda não tem
		if born then
			Aparencia.apply(char, look) -- quem acabou de nascer já veste o resto
		end
		if not Aparencia.load(look) then
			DataManager.notify(player, "Este cabelo não carregou do Roblox. Escolha de novo daqui a pouco.", Color3.fromRGB(255, 206, 118))
		end
		if player:GetAttribute("Aparencia") ~= value then
			return -- escolheu outra coisa enquanto a loja respondia
		end
	end
	if player.Character ~= char or not char.Parent then
		return
	end
	if Aparencia.apply(char, look) then
		player:SetAttribute("AparenciaVez", ((player:GetAttribute("AparenciaVez") or 0) :: number) + 1) -- avisa as telas que o corpo mudou
	end
end
local ready: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function born(player: Player, char: Model)
	local limit = os.clock() + PATIENCE
	while char.Parent and player.Character == char and not player:HasAppearanceLoaded() and os.clock() < limit do
		task.wait(0.1)
	end
	ready[char] = true
	if player:GetAttribute("Aparencia") then
		wear(player, char, true)
	end
end

AparenciaRequest.OnServerEvent:Connect(function(player: Player, id: any, index: any)
	if not RemoteGuard.allow(player, "AparenciaRequest", id, index) or not DataManager.get(player) then
		return
	end
	if GameConfig.modeOf(player) then
		DataManager.notify(player, "Espere o modo acabar para mudar a aparência.", Color3.fromRGB(255, 206, 118))
		return
	end
	local look = AparenciaConfig.decode(player:GetAttribute("Aparencia"))
	if id == "Limpar" then
		look = {}
	elseif AparenciaConfig.valid(id, index) then
		AparenciaConfig.choose(look, id, index)
	else
		return
	end
	DataManager.setLook(player, look)
end)

local function watch(player: Player)
	player:GetAttributeChangedSignal("Aparencia"):Connect(function() -- escolha nova, ou o progresso salvo que acabou de chegar
		local char = player.Character
		if char and ready[char] then
			wear(player, char)
		end
	end)
	player.CharacterAdded:Connect(function(char: Model)
		born(player, char)
	end)
	if player.Character then
		task.spawn(born, player, player.Character)
	end
end
Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do
	watch(player)
end
