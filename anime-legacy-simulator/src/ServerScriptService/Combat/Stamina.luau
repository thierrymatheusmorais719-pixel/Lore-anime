--!strict
-- Stamina (ModuleScript) — ServerScriptService > Combat > Stamina
-- Fôlego do jogador: gasta ao correr (Shift) e nos golpes de combate, e volta sozinho. Tudo decidido no SERVIDOR; a barra verde
-- da tela só lê os Attributes "Stamina" e "Sprinting" do Player. Os números ficam em GameConfig.Stamina.

local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
local Speeds = require(script.Parent:WaitForChild("Speeds"))

local Stamina = {}
local Config = GameConfig.Stamina
local SprintRequest = DataManager.remote("SprintRequest", "RemoteEvent") :: RemoteEvent

type Lungs = { value: number, wants: boolean, restAt: number, humanoid: Humanoid?, asked: number }
local lungs: { [Player]: Lungs } = {}

-- o atributo Fôlego aumenta o máximo
local function top(player: Player): number
	local v = player:GetAttribute("StaminaMax")
	return if type(v) == "number" then v else Config.Max
end

local function of(player: Player): Lungs
	local l = lungs[player]
	if not l then
		l = { value = Config.Max, wants = false, restAt = 0, humanoid = nil, asked = 0 }
		lungs[player] = l
		player:SetAttribute("Stamina", Config.Max)
		player:SetAttribute("Sprinting", false)
	end
	return l
end

local function publish(player: Player, l: Lungs)
	local shown = math.floor(l.value + 0.5)
	if player:GetAttribute("Stamina") ~= shown then
		player:SetAttribute("Stamina", shown)
	end
end

-- para de correr
local function walk(player: Player, l: Lungs)
	local hum = l.humanoid
	if hum then
		Speeds.set(hum, "Sprint", 1)
		l.humanoid = nil
		l.restAt = os.clock() + Config.RestDelay
		player:SetAttribute("Sprinting", false)
	end
end

function Stamina.has(player: Player, amount: number): boolean
	return of(player).value >= amount
end

-- tenta gastar; devolve false (sem gastar nada) se não houver fôlego
function Stamina.spend(player: Player, amount: number): boolean
	local l = of(player)
	if l.value < amount then
		return false
	end
	l.value -= amount
	l.restAt = os.clock() + Config.RestDelay
	publish(player, l)
	return true
end

-- enche de uma vez (menu ADM)
function Stamina.fill(player: Player)
	local l = of(player)
	l.value = top(player)
	publish(player, l)
end

SprintRequest.OnServerEvent:Connect(function(player: Player, on: any)
	if not RemoteGuard.allow(player, "SprintRequest", on) then
		return
	end
	local l = of(player)
	local now = os.clock()
	if type(on) ~= "boolean" or (on and now - l.asked < 0.15) then
		return
	end
	if on then
		l.asked = now
	end
	l.wants = on
end)

local STEP = 0.1
task.spawn(function()
	while true do
		local dt = task.wait(STEP)
		local now = os.clock()
		for _, player in ipairs(Players:GetPlayers()) do
			local l = of(player)
			local character = player.Character
			local hum = character and character:FindFirstChildOfClass("Humanoid")
			local running = l.wants and hum ~= nil and hum.Health > 0 and hum.SeatPart == nil and player:GetAttribute("Blocking") ~= true and hum.MoveDirection.Magnitude > 0.1
			if running and hum and l.value > (if l.humanoid then 0 else Config.SprintMin) then
				if l.humanoid ~= hum then
					walk(player, l)
					l.humanoid = hum
					Speeds.set(hum, "Sprint", Config.SprintSpeed)
					player:SetAttribute("Sprinting", true)
				end
				l.value = math.max(0, l.value - Config.SprintCost * dt)
			else
				walk(player, l)
				if now >= l.restAt then
					l.value = math.min(top(player), l.value + Config.Regen * dt)
				end
			end
			publish(player, l)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lungs[player] = nil
end)

return Stamina
