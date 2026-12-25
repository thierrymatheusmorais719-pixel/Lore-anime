--!strict
-- Montaria (ModuleScript) — ServerScriptService > Combat > Montaria
-- Montarias de terra e céu. O personagem continua sendo ele mesmo, só que mais alto e mais rápido; o bicho é desenhado embaixo
-- dele na tela de cada jogador (RideClient lê o atributo "Mount"). O servidor decide quem pode montar e quando desce.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local MountConfig = require(Modules:WaitForChild("MountConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local Guarda = require(script.Parent:WaitForChild("Guarda"))
local Speeds = require(script.Parent:WaitForChild("Speeds"))

local Montaria = {}
local RED, BLUE = Color3.fromRGB(255, 120, 120), Color3.fromRGB(140, 220, 255)
local GROUND_GAP = 7 -- até esta altura das patas ao chão ainda conta como "no chão"

type Ride = { mount: MountConfig.Mount, humanoid: Humanoid, root: BasePart, hip: number, legs: number, noted: number, out: number }
local rides: { [Player]: Ride } = {}

local function bodyOf(player: Player): (Humanoid?, BasePart?)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

function Montaria.of(player: Player): MountConfig.Mount?
	local ride = rides[player]
	return ride and ride.mount
end

function Montaria.leave(player: Player)
	local ride = rides[player]
	rides[player] = nil
	player:SetAttribute("Mount", nil)
	if ride and ride.humanoid.Parent then
		ride.humanoid.HipHeight = ride.hip
		Speeds.set(ride.humanoid, "Mount", 1)
	end
end

-- devolve nil se deu certo, ou o motivo para mostrar ao jogador
function Montaria.ride(player: Player, mount: MountConfig.Mount): string?
	local humanoid, root = bodyOf(player)
	if not humanoid or not root then
		return "Espere renascer."
	elseif humanoid.SeatPart then
		return "Saia do veículo primeiro."
	elseif root.Anchored or Guarda.stunned(player) then
		return "Agora não dá para montar."
	elseif root.Position.Y < SeaConfig.Water + 2 then
		return "Saia da água primeiro."
	end
	Montaria.leave(player)
	Guarda.lower(player)
	rides[player] = { mount = mount, humanoid = humanoid, root = root, hip = humanoid.HipHeight, legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then root.Size.Y else 0, noted = 0, out = 0 }
	humanoid.HipHeight = math.max(0, MountConfig.hip(mount) - (rides[player] :: Ride).legs) -- no R6 as pernas já contam na altura
	Speeds.set(humanoid, "Mount", mount.Speed or 1)
	player:SetAttribute("Mount", mount.Id)
	return nil
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local function high(ride: Ride): boolean
	params.FilterDescendantsInstances = { ride.root.Parent :: Instance }
	return workspace:Raycast(ride.root.Position, Vector3.new(0, -(ride.humanoid.HipHeight + ride.legs + 1 + GROUND_GAP), 0), params) == nil
end

-- pode lutar agora? No chão ele desce da montaria sozinho; voando, não luta
function Montaria.ready(player: Player): boolean
	local ride = rides[player]
	if not ride then
		return true
	end
	if ride.mount.Kind == "Ceu" and high(ride) then
		if os.clock() - ride.noted > 4 then
			ride.noted = os.clock()
			DataManager.notify(player, "Pouse para lutar.", RED)
		end
		return false
	end
	Montaria.leave(player)
	return true
end

-- quem morreu, sentou, caiu na água ou saiu do mapa desce
local function watch(player: Player, ride: Ride)
	local humanoid, root = bodyOf(player)
	if humanoid ~= ride.humanoid or not root or humanoid.SeatPart then
		Montaria.leave(player)
		return
	end
	local p = root.Position
	if p.Y - MountConfig.hip(ride.mount) - 1 < SeaConfig.Water - 3.4 then
		Montaria.leave(player)
		DataManager.notify(player, "Esta montaria não nada. No mar, chame a baleia.", BLUE)
		return
	end
	local limit = SeaConfig.Half + 80
	local far = math.abs(p.X) > limit or math.abs(p.Z) > limit or p.Y > SeaConfig.Water + MountConfig.Ceiling + 120
	ride.out = if far then ride.out + 1 else 0
	if ride.out >= 8 then -- o cliente já segura o voo dentro do mapa: passar disso é trapaça
		Montaria.leave(player)
	end
end
task.spawn(function()
	while true do
		task.wait(0.3)
		for player, ride in pairs(rides) do
			watch(player, ride)
		end
	end
end)
Players.PlayerRemoving:Connect(function(player: Player)
	rides[player] = nil
end)

return Montaria
