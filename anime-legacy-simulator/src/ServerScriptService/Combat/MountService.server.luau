--!strict
-- MountService (Script) — ServerScriptService > Combat > MountService
-- Pedidos da janela Montarias para os bichos de terra e céu: comprar, montar e descer. Preço, posse e recarga são conferidos aqui.
-- (As montarias do mar são do BoatService.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local MountConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MountConfig"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
local Montaria = require(script.Parent:WaitForChild("Montaria"))

local MountRequest = DataManager.remote("MountRequest", "RemoteEvent") :: RemoteEvent
local RED, GOLD, BLUE = Color3.fromRGB(255, 120, 120), Color3.fromRGB(255, 215, 80), Color3.fromRGB(140, 220, 255)
local last: { [Player]: number } = {}

MountRequest.OnServerEvent:Connect(function(player: Player, action: any, id: any)
	if not RemoteGuard.allow(player, "MountRequest", action, id) or not DataManager.get(player) then
		return
	end
	if action == "Leave" then
		Montaria.leave(player)
		return
	end
	local mount = MountConfig.get(id)
	if not mount or mount.Kind == "Mar" then
		return
	end
	local owned = mount.Price == 0 or DataManager.hasMount(player, mount.Id)
	if action == "Buy" then
		if owned then
			return
		elseif DataManager.buyMount(player, mount.Id, mount.Price) then
			DataManager.notify(player, mount.Name .. " agora é sua montaria!", GOLD)
		else
			DataManager.notify(player, "Faltam Ienes: " .. mount.Name .. " custa " .. DataManager.format(mount.Price) .. ".", RED)
		end
	elseif action == "Ride" then
		local now = os.clock()
		if not owned or now - (last[player] or -60) < MountConfig.Cooldown then
			return
		end
		last[player] = now
		local problem = Montaria.ride(player, mount)
		if problem then
			DataManager.notify(player, problem, RED)
		else
			DataManager.notify(player, if mount.Kind == "Ceu" then "Pule para decolar. Espaço sobe, Ctrl desce, Shift acelera, H desmonta." else "Shift corre, H desmonta. Atacar também desmonta.", BLUE)
		end
	end
end)
Players.PlayerRemoving:Connect(function(player: Player)
	last[player] = nil
end)
