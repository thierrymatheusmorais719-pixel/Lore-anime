--!strict
-- LevelService (Script) — ServerScriptService > Economy > LevelService
-- XP por derrota e por missão, pontos de atributo e a vida máxima que vem da Vitalidade. O cliente só pede "ponha N pontos aqui".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Queda = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Queda"))
local LevelConfig = require(Modules:WaitForChild("LevelConfig"))
local Core = ServerScriptService:WaitForChild("Core")
local DataManager = require(Core:WaitForChild("DataManager"))
local RemoteGuard = require(Core:WaitForChild("RemoteGuard"))

local AssignStat = DataManager.remote("AssignStat", "RemoteEvent") :: RemoteEvent
local SetOption = DataManager.remote("SetOption", "RemoteEvent") :: RemoteEvent
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent
local BASE_HEALTH = 100

local function refreshHealth(player: Player)
	local data = DataManager.get(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not data or not hum or hum.Health <= 0 then
		return
	end
	local stat = LevelConfig.stat("Vitalidade") :: LevelConfig.Stat
	local top = BASE_HEALTH + LevelConfig.value(stat, data.Stats.Vitalidade or 0)
	if hum.MaxHealth ~= top then
		local gain = top - hum.MaxHealth
		hum.MaxHealth = top
		hum.Health = math.clamp(hum.Health + math.max(0, gain), 1, top)
	end
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(char: Model)
		local hum = char:WaitForChild("Humanoid", 10)
		if hum and hum:IsA("Humanoid") then
			hum.BreakJointsOnDeath = false -- derrotado, o corpo cai inteiro em vez de se desmontar (ver QuedaClient)
			hum.Died:Once(function()
				Queda.settle(char)
			end)
		end
		refreshHealth(player)
	end)
	refreshHealth(player)
end
Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do
	watch(player)
end
DataManager.onLoaded(function(player: Player)
	refreshHealth(player)
end)

DataManager.onKill(function(player: Player, enemyId: string)
	local config = GameConfig.getEnemy(enemyId)
	if config then
		DataManager.addXp(player, LevelConfig.reward(config))
	end
end)
DataManager.onLevelUp(function(player: Player, level: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		PowerEffect:FireAllClients(player, "", "LevelUp", root.Position, level)
	end
	DataManager.notify(player, string.format("Nível %d!  +%d pontos de atributo", level, LevelConfig.PointsPerLevel), Color3.fromRGB(255, 220, 90))
end)

AssignStat.OnServerEvent:Connect(function(player: Player, statId: any, amount: any)
	if not RemoteGuard.allow(player, "AssignStat", statId, amount) then
		return
	end
	if not LevelConfig.stat(statId) or type(amount) ~= "number" or amount < 1 or amount > 100 or amount % 1 ~= 0 then
		return
	end
	if DataManager.assignStat(player, statId, amount) and statId == "Vitalidade" then
		refreshHealth(player)
	end
end)

-- janela Gráficos: só guarda a escolha (quem aplica é a tela de cada um)
SetOption.OnServerEvent:Connect(function(player: Player, key: any, value: any)
	if RemoteGuard.allow(player, "SetOption", key, value) and type(key) == "string" and type(value) == "string" then
		DataManager.setOption(player, key, value)
	end
end)
