--!strict
-- SeaService (Script) — ServerScriptService > World > Sea > SeaService
-- Ergue o Mar 1: terreno das ilhas, construções e cais, em Workspace.Sea. Depois acompanha em que ilha cada
-- jogador está (atributo CurrentIsland) e cuida dos elevadores de luz.
-- Se Workspace já tiver o atributo SeaTerrainBuilt = true (terreno salvo por você no Studio), o relevo não é refeito.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local Travel = require(ServerScriptService:WaitForChild("Core"):WaitForChild("Travel"))
local SeaBuilder = require(script.Parent:WaitForChild("SeaBuilder"))
local TerraBuilder = require(script.Parent:WaitForChild("TerraBuilder"))
local Terras = require(Modules:WaitForChild("Terras"))
local SeaFloor = require(script.Parent:WaitForChild("SeaFloor"))
local ArvoresLoja = require(script.Parent.Parent:WaitForChild("ArvoresLoja"))
local Sombra = require(script.Parent.Parent:WaitForChild("Sombra"))
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))

task.spawn(SeaMesh.stock) -- as malhas dos bichos, corais e folhas ficam prontas no servidor; os clientes só copiam

if not workspace:FindFirstChild("Sea") then
	workspace:WaitForChild("Islands", 30) -- os cais das ilhas principais encostam nelas
	if workspace:GetAttribute("SeaTerrainBuilt") ~= true then
		local limit = os.clock() + 60
		while workspace:GetAttribute("OceanReady") ~= true and os.clock() < limit do
			task.wait(0.1) -- a água precisa vir antes: ela cobriria o terreno
		end
		for material, color in pairs(SeaTerrain.Colors) do
			workspace.Terrain:SetMaterialColor(material, color)
		end
		Terras.write() -- a ilha inicial vem primeiro: é onde todo mundo nasce
		for _, isle in ipairs(SeaConfig.Isles) do
			SeaTerrain.write(isle)
		end
		SeaFloor.rock()
		workspace:SetAttribute("SeaTerrainBuilt", true)
	end
	local sea = Instance.new("Folder")
	sea.Name = "Sea"
	for _, isle in ipairs(SeaConfig.Isles) do
		SeaBuilder.build(isle, sea)
		task.wait()
	end
	SeaBuilder.docks(sea)
	TerraBuilder.build(sea)
	SeaFloor.build(workspace)
	Sombra.trim(sea)
	ArvoresLoja.vestir(sea)
	sea.Parent = workspace
	print("[SeaService] " .. SeaConfig.Name .. " pronto: " .. #SeaConfig.Isles .. " ilhas novas")
end

--------------------------------------------------------------------------------
-- ELEVADORES DE LUZ
--------------------------------------------------------------------------------
local lastLift: { [Player]: number } = {}
for _, pad in ipairs((workspace:FindFirstChild("Sea") :: Instance):GetDescendants()) do
	local target = pad:GetAttribute("LiftTo")
	if typeof(target) == "Vector3" and pad:IsA("BasePart") then
		pad.Touched:Connect(function(hit)
			local char = hit.Parent
			local player = char and Players:GetPlayerFromCharacter(char)
			local now = os.clock()
			if player and now - (lastLift[player] or -10) > 2 then
				lastLift[player] = now
				Travel.move(player.Character, CFrame.new(target))
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- ILHA ATUAL: decide o bônus de treino. Numa ilha principal ainda bloqueada conta como mar aberto.
--------------------------------------------------------------------------------
local function locate(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or not DataManager.get(player) then
		return
	end
	local zone = SeaTerrain.zoneAt(root.Position)
	local id = if zone then zone.Id else "Mar"
	if zone and zone.Kind == "Main" and not DataManager.hasIsland(player, zone.Id) then
		id = "Mar"
	end
	if player:GetAttribute("CurrentIsland") ~= id then
		player:SetAttribute("CurrentIsland", id)
	end
end

Players.PlayerRemoving:Connect(function(player)
	lastLift[player] = nil
end)

while true do
	task.wait(1)
	for _, player in ipairs(Players:GetPlayers()) do
		locate(player)
	end
end
