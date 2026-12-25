--!strict
-- GachaAndRebirthServer (Script) — ServerScriptService > Economy > GachaAndRebirthServer
-- * Roleta de poderes (SpinGacha): cobra os Ienes, sorteia por peso (chance %) com o Random do SERVIDOR, guarda o
--   poder e equipa automaticamente se for mais forte que o atual.
-- * Poder no corpo: o Véu Infinito. A aura só aparece no Despertar e é desenhada em cada jogador (AuraClient).
-- * Rebirth (RequestRebirth): custo progressivo em Ki, zera Ki e Ienes, soma o multiplicador.
-- * Ilhas: compra (UnlockIsland), viagem (TeleportRequest) e Portais (Part "Portal" com atributo IslandId).

local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
local Travel = require(ServerScriptService:WaitForChild("Core"):WaitForChild("Travel"))

local SpinGacha = DataManager.remote("SpinGacha", "RemoteFunction") :: RemoteFunction
local RequestRebirth = DataManager.remote("RequestRebirth", "RemoteFunction") :: RemoteFunction
local UnlockIsland = DataManager.remote("UnlockIsland", "RemoteFunction") :: RemoteFunction
local TeleportRequest = DataManager.remote("TeleportRequest", "RemoteEvent") :: RemoteEvent
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent

local rng = Random.new()

--------------------------------------------------------------------------------
-- SORTEIO POR PESO
--------------------------------------------------------------------------------
-- Sorteia um poder: um número em [0, soma das chances) cai na faixa de um poder.
local function rollPower(): GameConfig.Power
	local total = 0
	for _, p in ipairs(GameConfig.Powers) do
		total += p.Chance
	end
	local roll = rng:NextNumber(0, total)
	local acc = 0
	for _, p in ipairs(GameConfig.Powers) do
		acc += p.Chance
		if roll < acc then
			return p
		end
	end
	return GameConfig.Powers[1] -- (só por arredondamento)
end

--------------------------------------------------------------------------------
-- PODER NO CORPO: só o que muda o jogo. A aura é desenho e existe apenas no Despertar (AuraClient, em cada jogador)
--------------------------------------------------------------------------------
local function applyPower(player: Player)
	local char = player.Character
	local data = DataManager.get(player)
	local power = data and GameConfig.getPower(data.EquippedPower)
	if not char or not power then
		return
	end
	-- Véu Infinito: ForceField invisível, que bloqueia todo Humanoid:TakeDamage
	local oldVeil = char:FindFirstChild("InfinityVeil")
	if power.InfinityRadius and not oldVeil then
		local veil = Instance.new("ForceField")
		veil.Name = "InfinityVeil"
		veil.Visible = false
		veil.Parent = char
	elseif oldVeil and not power.InfinityRadius then
		oldVeil:Destroy()
	end
end

--------------------------------------------------------------------------------
-- GACHA
--------------------------------------------------------------------------------
local lastSpin: { [Player]: number } = {}

SpinGacha.OnServerInvoke = function(player: Player)
	if not RemoteGuard.allow(player, "SpinGacha") then
		return { ok = false, message = "Calma, um pedido de cada vez" }
	end
	local data = DataManager.get(player)
	if not data then
		return { ok = false, message = "Dados ainda carregando" }
	end
	local now = os.clock()
	if now - (lastSpin[player] or 0) < GameConfig.Gacha.SpinCooldown then
		return { ok = false, message = "Aguarde para girar de novo" }
	end
	lastSpin[player] = now
	local cost = GameConfig.Gacha.SpinCost
	if not DataManager.spendYen(player, cost) then
		return { ok = false, message = "Precisa de " .. DataManager.format(cost) .. " Ienes" }
	end
	local power = rollPower()
	local isNew = DataManager.givePower(player, power.Id)
	-- equipa se for mais forte que o equipado
	local current = GameConfig.getPower(data.EquippedPower)
	local equipped = false
	if not current or power.KiMultiplier > current.KiMultiplier then
		DataManager.equipPower(player, power.Id)
		equipped = true
		applyPower(player)
	end
	-- anúncio para o servidor inteiro nas raridades altas
	local rarity = GameConfig.Rarities[power.Rarity]
	local announce = GameConfig.Rarities[GameConfig.Gacha.AnnounceFromRarity]
	if rarity and announce and rarity.Order >= announce.Order then
		DataManager.notifyAll(string.format("%s despertou %s (%s)!", player.DisplayName, power.Name, power.Rarity), rarity.Color)
	end
	PowerEffect:FireAllClients(player, power.Id, "Spin", nil)
	return {
		ok = true,
		powerId = power.Id,
		name = power.Name,
		rarity = power.Rarity,
		isNew = isNew,
		equipped = equipped,
		message = equipped and ("Equipado: " .. power.Name) or (power.Name .. " (o seu atual é mais forte)"),
	}
end

--------------------------------------------------------------------------------
-- TROCAR DE PODER (janela Personagem): só entre os que o jogador já ganhou, e nunca no meio de um Despertar, do Colosso ou de um golpe
--------------------------------------------------------------------------------
local EquipPower = DataManager.remote("EquipPower", "RemoteEvent") :: RemoteEvent
local EQUIP_WAIT = 4
local equippedAt: { [Player]: number } = {}
EquipPower.OnServerEvent:Connect(function(player: Player, powerId: any)
	local data = DataManager.get(player)
	if not RemoteGuard.allow(player, "EquipPower", powerId) or not data or type(powerId) ~= "string" or powerId == data.EquippedPower or not data.OwnedPowers[powerId] then
		return
	end
	local now = os.clock()
	if player:GetAttribute("Awakened") == true or ((player:GetAttribute("TitanUntil") or 0) :: number) > workspace:GetServerTimeNow() then
		DataManager.notify(player, "Espere o Despertar acabar para trocar de poder", Color3.fromRGB(255, 150, 120))
		return
	elseif now - (equippedAt[player] or -EQUIP_WAIT) < EQUIP_WAIT then
		DataManager.notify(player, "Espere um instante para trocar de novo", Color3.fromRGB(255, 150, 120))
		return
	end
	equippedAt[player] = now
	if DataManager.equipPower(player, powerId) then
		applyPower(player)
		local power = GameConfig.getPower(powerId)
		DataManager.notify(player, "Equipado: " .. (if power then power.Name else powerId), if power then power.AuraColor else nil)
	end
end)
Players.PlayerRemoving:Connect(function(player: Player)
	equippedAt[player] = nil
end)

--------------------------------------------------------------------------------
-- REBIRTH
--------------------------------------------------------------------------------
local lastRebirth: { [Player]: number } = {}

RequestRebirth.OnServerInvoke = function(player: Player)
	if not RemoteGuard.allow(player, "RequestRebirth") then
		return { ok = false, message = "Calma, um pedido de cada vez" }
	end
	local data = DataManager.get(player)
	if not data then
		return { ok = false, message = "Dados ainda carregando" }
	end
	local now = os.clock()
	if now - (lastRebirth[player] or 0) < GameConfig.Rebirth.Cooldown then
		return { ok = false, message = "Aguarde um pouco" }
	end
	lastRebirth[player] = now
	local cost = GameConfig.getRebirthCost(data.Rebirths)
	if data.Ki < cost then
		return { ok = false, message = "Precisa de " .. DataManager.format(cost) .. " de Ki" }
	end
	DataManager.applyRebirth(player)
	DataManager.save(player)
	local mult = GameConfig.getRebirthMultiplier(data.Rebirths)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	PowerEffect:FireAllClients(player, data.EquippedPower, "Rebirth", root and root.Position or nil)
	return { ok = true, message = string.format("Rebirth %d! Multiplicador x%s", data.Rebirths, tostring(mult)) }
end

--------------------------------------------------------------------------------
-- ILHAS: compra, viagem e portais
--------------------------------------------------------------------------------
local islandsFolder = workspace:WaitForChild("Islands", 30)
if not islandsFolder then
	warn("[GachaAndRebirthServer] Workspace.Islands não encontrado: viagens e portais desligados.")
end

local function islandSpawn(islandId: string): BasePart?
	local island = islandsFolder and islandsFolder:FindFirstChild(islandId)
	local spawn = island and island:FindFirstChild("Spawn")
	return spawn and spawn:IsA("BasePart") and spawn or nil
end

local function teleport(player: Player, islandId: string): boolean
	if not DataManager.hasIsland(player, islandId) then
		return false
	end
	local char = player.Character
	local spawn = islandSpawn(islandId)
	if not char or not spawn then
		return false
	end
	if not Travel.move(char, spawn.CFrame * CFrame.new(0, 4, 0)) then
		return false
	end
	player:SetAttribute("CurrentIsland", islandId)
	return true
end

UnlockIsland.OnServerInvoke = function(player: Player, islandId: any)
	if not RemoteGuard.allow(player, "UnlockIsland", islandId) then
		return { ok = false, message = "Calma, um pedido de cada vez" }
	end
	if type(islandId) ~= "string" then
		return { ok = false, message = "Ilha inválida" }
	end
	local island = GameConfig.getIsland(islandId)
	local data = DataManager.get(player)
	if not island or not data then
		return { ok = false, message = "Ilha inválida" }
	end
	if DataManager.hasIsland(player, islandId) then
		return { ok = true, message = "Ilha já liberada" }
	end
	if data.Rebirths < island.RebirthsRequired then
		return { ok = false, message = string.format("Precisa de %d Rebirth(s)", island.RebirthsRequired) }
	end
	if not DataManager.spendYen(player, island.YenCost) then
		return { ok = false, message = "Precisa de " .. DataManager.format(island.YenCost) .. " Ienes" }
	end
	DataManager.unlockIsland(player, islandId)
	DataManager.save(player)
	return { ok = true, message = island.Name .. " liberada!" }
end

local lastTeleport: { [Player]: number } = {}
TeleportRequest.OnServerEvent:Connect(function(player: Player, islandId: any)
	if not RemoteGuard.allow(player, "TeleportRequest", islandId) then
		return
	end
	if type(islandId) ~= "string" or not GameConfig.getIsland(islandId) then
		return
	end
	local now = os.clock()
	if now - (lastTeleport[player] or 0) < 2 then
		return
	end
	lastTeleport[player] = now
	if not teleport(player, islandId) then
		DataManager.notify(player, "Ilha bloqueada: libere no menu de Ilhas", Color3.fromRGB(255, 120, 120))
	end
end)

-- Portais: tocar no Portal leva à ilha do atributo IslandId (se liberada)
local portalDebounce: { [Player]: number } = {}
local function hookPortal(portal: BasePart)
	portal.Touched:Connect(function(hit)
		local char = hit.Parent
		local player = char and Players:GetPlayerFromCharacter(char)
		if not player then
			return
		end
		local now = os.clock()
		if now - (portalDebounce[player] or 0) < 2 then
			return
		end
		portalDebounce[player] = now
		local target = portal:GetAttribute("IslandId")
		local island = type(target) == "string" and GameConfig.getIsland(target) or nil
		if not island then
			warn("[GachaAndRebirthServer] Portal sem IslandId válido: " .. portal:GetFullName())
			return
		end
		if not teleport(player, island.Id) then
			DataManager.notify(player, string.format("%s bloqueada: %d Rebirth(s) e %s Ienes no menu de Ilhas", island.Name,
				island.RebirthsRequired, DataManager.format(island.YenCost)), Color3.fromRGB(255, 120, 120))
		end
	end)
end

if islandsFolder then
	for _, island in ipairs(islandsFolder:GetChildren()) do
		local portal = island:FindFirstChild("Portal")
		if portal and portal:IsA("BasePart") then
			hookPortal(portal)
		end
	end
end

--------------------------------------------------------------------------------
-- PERSONAGEM: poder e ilha atual ao nascer
--------------------------------------------------------------------------------
DataManager.onLoaded(function(player: Player)
	if RunService:IsStudio() and DataManager.givePower(player, GameConfig.StudioTestPower) then
		DataManager.equipPower(player, GameConfig.StudioTestPower)
	end
	local function onCharacter(char: Model)
		char:WaitForChild("HumanoidRootPart", 10)
		player:SetAttribute("CurrentIsland", GameConfig.Islands[1].Id)
		applyPower(player)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastSpin[player] = nil
	lastRebirth[player] = nil
	lastTeleport[player] = nil
	portalDebounce[player] = nil
end)
