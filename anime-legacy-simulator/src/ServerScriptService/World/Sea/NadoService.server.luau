--!strict
-- NadoService (Script) — ServerScriptService > World > Sea > NadoService
-- O ar de quem mergulha. O servidor olha onde a cabeça de cada jogador está: embaixo d'água o ar acaba; sem ar, perde vida; na
-- superfície enche de novo. O cliente não manda nada: só lê o Attribute "Ar" (0 a 1) para desenhar a barra.
-- Quem nada também não esbarra em quem nada (grupo de colisão "Nadando").

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("NadoConfig"))
local Nado = require(Modules:WaitForChild("Nado"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))

local Breath = Config.Breath
local GROUP = "Nadando"
local STEPS = 50 -- o Attribute só muda quando o ar muda 2%: pouca rede

if not PhysicsService:IsCollisionGroupRegistered(GROUP) then
	PhysicsService:RegisterCollisionGroup(GROUP)
end
PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)

type Lungs = { air: number, body: Model?, wet: boolean }
local lungs: { [Player]: Lungs } = {}

local function publish(player: Player, air: number)
	local shown = math.ceil(air * STEPS - 1e-6) / STEPS
	if player:GetAttribute("Ar") ~= shown then
		player:SetAttribute("Ar", shown)
	end
end

local function regroup(char: Model, wet: boolean)
	local from, to = if wet then "Default" else GROUP, if wet then GROUP else "Default"
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.CollisionGroup == from then -- só troca o que é nosso
			part.CollisionGroup = to
		end
	end
end

local function step(player: Player, dt: number)
	local l = lungs[player]
	if not l then
		l = { air = 1, body = nil, wet = false }
		lungs[player] = l
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local head = char and char:FindFirstChild("Head")
	if l.body ~= char then -- nasceu de novo: pulmão cheio
		l.body, l.air, l.wet = char, 1, false
	end
	if not DataManager.get(player) or not char or not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		publish(player, l.air)
		return
	end
	local spot = if head and head:IsA("BasePart") then head.Position else root.Position + Vector3.new(0, 1.5, 0)
	local sea = Nado.surface(spot) ~= nil
	-- montado num bicho do mar ou sentado no barco, ninguém fica sem ar
	local under = sea and spot.Y < SeaConfig.Water - Breath.Under and hum.SeatPart == nil and not player:GetAttribute("Mount") and not root.Anchored
	local hurt
	l.air, hurt = Nado.breathe(l.air, under, dt)
	publish(player, l.air)
	if hurt > 0 then
		hum:TakeDamage(hum.MaxHealth * hurt)
	end
	local wet = sea and root.Position.Y < SeaConfig.Water - 0.2 and hum.SeatPart == nil
	if wet ~= l.wet then
		l.wet = wet
		regroup(char, wet)
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	lungs[player] = nil
end)

local last = os.clock()
while true do
	task.wait(Breath.Tick)
	local now = os.clock()
	local dt = math.min(now - last, 0.5) -- servidor engasgado não afoga ninguém de uma vez
	last = now
	for _, player in ipairs(Players:GetPlayers()) do
		step(player, dt)
	end
end
