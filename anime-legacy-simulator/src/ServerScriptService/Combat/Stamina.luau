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

local Stamina = {}
local Config = GameConfig.Stamina
local SprintRequest = DataManager.remote("SprintRequest", "RemoteEvent") :: RemoteEvent

type Lungs = { value: number, wants: boolean, restAt: number, humanoid: Humanoid?, base: number, fast: number, asked: number }
local lungs: { [Player]: Lungs } = {}

local function of(player: Player): Lungs
	local l = lungs[player]
	if not l then
		l = { value = Config.Max, wants = false, restAt = 0, humanoid = nil, base = 16, fast = 0, asked = 0 }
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

-- devolve a velocidade de antes (a não ser que outra coisa, como o ADM, tenha mudado no meio)
local function walk(player: Player, l: Lungs)
	local hum = l.humanoid
	if hum then
		if math.abs(hum.WalkSpeed - l.fast) < 0.01 then
			hum.WalkSpeed = l.base
		end
		l.humanoid = nil
		l.restAt = os.clock() + Config.RestDelay
		player:SetAttribute("Sprinting", false)
	end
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
			local running = l.wants and hum ~= nil and hum.Health > 0 and hum.SeatPart == nil and hum.MoveDirection.Magnitude > 0.1
			if running and hum and l.value > (if l.humanoid then 0 else Config.SprintMin) then
				if l.humanoid ~= hum then
					walk(player, l)
					l.humanoid, l.base = hum, hum.WalkSpeed
					l.fast = l.base * Config.SprintSpeed
					hum.WalkSpeed = l.fast
					player:SetAttribute("Sprinting", true)
				end
				l.value = math.max(0, l.value - Config.SprintCost * dt)
			else
				walk(player, l)
				if now >= l.restAt then
					l.value = math.min(Config.Max, l.value + Config.Regen * dt)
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
