--!strict
-- MapService (Script) — ServerScriptService > World > Maps > MapService
-- Monta os mapas do MapConfig em Workspace.Maps (se ainda não existirem) e cuida dos portões de viagem.
-- O destino vem do atributo TravelTo da porta e é decidido no servidor: o cliente não escolhe para onde vai.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MapConfig"))
local CityBuilder = require(script.Parent:WaitForChild("CityBuilder"))
local CityProps = require(script.Parent:WaitForChild("CityProps"))
local ArvoresLoja = require(script.Parent.Parent:WaitForChild("ArvoresLoja"))
local Sombra = require(script.Parent.Parent:WaitForChild("Sombra"))

local islands = workspace:WaitForChild("Islands", 30)

local maps = workspace:FindFirstChild("Maps")
if not maps then
	local f = Instance.new("Folder")
	f.Name = "Maps"
	for _, map in ipairs(MapConfig.Maps) do
		local root = CityBuilder.build(map, f)
		local island = islands and islands:FindFirstChild(map.GateIsland)
		local ground = island and island:FindFirstChild("Ground")
		if ground and ground:IsA("BasePart") then
			local base = Vector3.new(ground.Position.X, 0, ground.Position.Z)
			local spot = base + map.GateOffset
			local spawn = (island :: Instance):FindFirstChild("Spawn")
			local target = spawn and spawn:IsA("BasePart") and spawn.Position or base
			CityProps.gate(root:FindFirstChild("Spawns") :: Instance, CFrame.lookAt(spot, Vector3.new(target.X, spot.Y, target.Z)), map.Id, map.Name)
		end
	end
	Sombra.trim(f)
	ArvoresLoja.vestir(f)
	f.Parent = workspace
	maps = f
end

local function arrival(id: string): BasePart?
	local map = (maps :: Instance):FindFirstChild(id)
	local spawns = map and map:FindFirstChild("Spawns")
	local island = islands and islands:FindFirstChild(id)
	local spot = (spawns and spawns:FindFirstChild("Spawn")) or (island and island:FindFirstChild("Spawn"))
	return if spot and spot:IsA("BasePart") then spot else nil
end

local lastTravel: { [Player]: number } = {}
for _, door in ipairs((maps :: Instance):GetDescendants()) do
	local id = door:GetAttribute("TravelTo")
	if type(id) == "string" and door:IsA("BasePart") then
		door.Touched:Connect(function(hit)
			local char = hit.Parent
			local player = char and Players:GetPlayerFromCharacter(char)
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if not player or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
				return -- só a pé: o carro não atravessa o portão
			end
			local now = os.clock()
			local spot = arrival(id)
			if not spot or now - (lastTravel[player] or -10) < 3 then
				return
			end
			lastTravel[player] = now
			;(char :: Model):PivotTo(spot.CFrame * CFrame.new(0, 4, 0))
			player:SetAttribute("CurrentIsland", id)
		end)
	end
end

Players.PlayerRemoving:Connect(function(player)
	lastTravel[player] = nil
end)
