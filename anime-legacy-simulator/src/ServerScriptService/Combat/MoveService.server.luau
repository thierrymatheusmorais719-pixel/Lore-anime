--!strict
-- MoveService (Script) — ServerScriptService > Combat > MoveService
-- Pedidos de movimento e defesa: esquiva, pulo no ar e bloqueio. O personagem é movido pelo próprio cliente (dono da física, como em
-- todo jogo do Roblox), mas quem decide se a esquiva protege, quanto fôlego custa e se a guarda está erguida é o SERVIDOR.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local MoveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MoveConfig"))
local MovimentoV2 = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MovimentoV2"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
local Guarda = require(script.Parent:WaitForChild("Guarda"))
local Stamina = require(script.Parent:WaitForChild("Stamina"))

local DashRequest = DataManager.remote("DashRequest", "RemoteEvent") :: RemoteEvent
local AirJumpRequest = DataManager.remote("AirJumpRequest", "RemoteEvent") :: RemoteEvent
local ManobraRequest = DataManager.remote("ManobraRequest", "RemoteEvent") :: RemoteEvent
local BlockRequest = DataManager.remote("BlockRequest", "RemoteEvent") :: RemoteEvent
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent
local Dash, AirJump = MoveConfig.Dash, MoveConfig.AirJump

local dashAt: { [Player]: number } = {}
local safeAt: { [Player]: number } = {} -- dá para emendar um dash no outro, mas a proteção não emenda
local jumps: { [Player]: { count: number, at: number } } = {}

local function body(player: Player): (BasePart?, Humanoid?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if DataManager.get(player) and hum and hum.Health > 0 and not hum.SeatPart and not player:GetAttribute("Mount") and root and root:IsA("BasePart") and not root.Anchored then
		return root, hum
	end
	return nil, nil
end

DashRequest.OnServerEvent:Connect(function(player: Player, direction: any)
	if not RemoteGuard.allow(player, "DashRequest", direction) or typeof(direction) ~= "Vector3" then
		return
	end
	local root = body(player)
	local flat = direction * Vector3.new(1, 0, 1)
	local now = os.clock()
	if not root or flat.Magnitude < 0.1 or Guarda.stunned(player) or now - (dashAt[player] or -9) < Dash.Cooldown * 0.8 then -- folga para a oscilação da internet
		return
	end
	if not Stamina.spend(player, Dash.Cost) then
		return
	end
	dashAt[player] = now
	Guarda.lower(player)
	if now - (safeAt[player] or -9) >= Dash.SafeEvery then
		safeAt[player] = now
		Guarda.evade(player, Dash.Safe)
	end
	player:SetAttribute("DashReadyAt", workspace:GetServerTimeNow() + Dash.Cooldown)
	PowerEffect:FireAllClients(player, "", "Dash", root.Position, flat.Unit)
end)

AirJumpRequest.OnServerEvent:Connect(function(player: Player)
	if not RemoteGuard.allow(player, "AirJumpRequest") then
		return
	end
	local root, hum = body(player)
	if not root or not hum or Guarda.stunned(player) then
		return
	end
	local now = os.clock()
	local j = jumps[player]
	if not j then
		j = { count = 0, at = -9 }
		jumps[player] = j
	end
	if hum.FloorMaterial ~= Enum.Material.Air then
		j.count = 0 -- estava no chão: começa a contar de novo
	end
	if j.count >= AirJump.Max or now - j.at < AirJump.Gap or not Stamina.spend(player, AirJump.Cost) then
		return
	end
	j.count += 1
	j.at = now
	PowerEffect:FireAllClients(player, "", "AirJump", root.Position, nil, j.count)
end)

-- MOVIMENTO V2 (deslizar, parede, mureta, beirada, pulo longo, rolamento): o corpo já se moveu na máquina do jogador; aqui se cobra o fôlego e se avisa os outros.
-- Nenhum destes protege de golpe nem dá dano
local movedAt: { [Player]: number } = {}
ManobraRequest.OnServerEvent:Connect(function(player: Player, kind: any)
	if not RemoteGuard.allow(player, "ManobraRequest", kind) or type(kind) ~= "string" or not MovimentoV2.Ativo or not MovimentoV2.Mostra[kind] then
		return
	end
	local root = body(player)
	if not root then
		return
	end
	if kind ~= "Fim" then
		local now = os.clock()
		if Guarda.stunned(player) or now - (movedAt[player] or -9) < 0.08 then
			return
		end
		local cost = MovimentoV2.Custa[kind]
		if cost and not Stamina.spend(player, cost) then
			return
		end
		movedAt[player] = now
	end
	PowerEffect:FireAllClients(player, "", "Manobra", root.Position, nil, kind)
end)

-- GESTO: escreva /apontar no chat e o personagem aponta para a frente, na tela de todo mundo (animação do pacote R6)
local pointAt: { [Player]: number } = {}
local command = Instance.new("TextChatCommand")
command.Name, command.PrimaryAlias, command.SecondaryAlias = "Apontar", "/apontar", "/point"
command.Triggered:Connect(function(source: TextSource)
	local player = Players:GetPlayerByUserId(source.UserId)
	local root = player and body(player)
	if player and root and not Guarda.stunned(player) and os.clock() - (pointAt[player] or -9) > 2 then
		pointAt[player] = os.clock()
		PowerEffect:FireAllClients(player, "", "Gesto", root.Position)
	end
end)
command.Parent = game:GetService("TextChatService")

BlockRequest.OnServerEvent:Connect(function(player: Player, on: any)
	if not RemoteGuard.allow(player, "BlockRequest", on) or type(on) ~= "boolean" then
		return
	end
	if on then
		if body(player) then
			Guarda.lift(player)
		end
	else
		Guarda.lower(player)
	end
end)

-- quem pisou no chão recupera os pulos
task.spawn(function()
	while true do
		task.wait(0.15)
		for player, j in pairs(jumps) do
			local _, hum = body(player)
			if j.count > 0 and hum and hum.FloorMaterial ~= Enum.Material.Air and os.clock() - j.at > 0.2 then
				j.count = 0
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	dashAt[player], safeAt[player], jumps[player], pointAt[player], movedAt[player] = nil, nil, nil, nil, nil
end)
