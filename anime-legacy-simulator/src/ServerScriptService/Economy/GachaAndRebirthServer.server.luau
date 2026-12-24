--!strict
-- GachaAndRebirthServer (Script) — ServerScriptService > Economy > GachaAndRebirthServer
-- * Roleta de poderes (SpinGacha): cobra os Ienes, sorteia por peso (chance %) com o Random do SERVIDOR, guarda o
--   poder e equipa automaticamente se for mais forte que o atual.
-- * Aura no personagem: ParticleEmitter + Highlight + PointLight na cor do poder equipado (vista por todos).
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
	return GameConfig.Powers[#GameConfig.Powers] -- (só por arredondamento)
end

--------------------------------------------------------------------------------
-- AURA NO PERSONAGEM
--------------------------------------------------------------------------------
local AURA_NAME = "PowerAura"

local function applyAura(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local data = DataManager.get(player)
	if not char or not root or not data then
		return
	end
	local power = GameConfig.getPower(data.EquippedPower)
	if not power then
		return
	end
	-- a aura fica no HumanoidRootPart: remove TODAS as anteriores (senão acumulam a cada troca)
	for _, old in ipairs(root:GetChildren()) do
		if old.Name == AURA_NAME then
			old:Destroy()
		end
	end
	local oldHighlight = char:FindFirstChild(AURA_NAME .. "Highlight")
	if oldHighlight then
		oldHighlight:Destroy()
	end
	local rarity = GameConfig.Rarities[power.Rarity]
	local awakened = player:GetAttribute("Awakened") == true
	-- raridades altas têm aura mais forte; o Despertar soma +3 níveis
	local strength = (rarity and rarity.Order or 1) + (awakened and 3 or 0)

	local attachment = Instance.new("Attachment")
	attachment.Name = AURA_NAME
	attachment.Position = Vector3.new(0, -1, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Aura"
	emitter.Texture = "rbxasset://textures/particles/fire_main.dds" -- textura que já vem no Roblox
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-120, 120)
	emitter.Brightness = 5
	emitter.LockedToPart = true
	emitter.Color = ColorSequence.new(power.AuraColor, power.AuraColor:Lerp(Color3.new(1, 1, 1), 0.6))
	emitter.LightEmission = 1 -- a textura de fogo é escura: precisa somar luz
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.2 + strength * 0.25),
		NumberSequenceKeypoint.new(0.4, 3 + strength * 0.35),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.5, 0.9)
	emitter.Rate = 10 + strength * 8
	emitter.Speed = NumberRange.new(4, 6 + strength)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = Vector3.new(0, 4, 0)
	emitter.Parent = attachment
	local light = Instance.new("PointLight")
	light.Color = power.AuraColor
	light.Brightness = 0.5 + strength * 0.3
	light.Range = 6 + strength * 2
	light.Parent = attachment
	-- faíscas na cor secundária (raridade Épico+ ou desperto)
	if strength >= 3 then
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "Sparks"
		sparks.Color = ColorSequence.new(power.SecondaryColor)
		sparks.LightEmission = 1
		sparks.LightInfluence = 0
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
		sparks.Lifetime = NumberRange.new(0.2, 0.45)
		sparks.Rate = 6 * strength
		sparks.Speed = NumberRange.new(8, 14)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Drag = 4
		sparks.Parent = attachment
	end
	-- desperto: anel de energia no chão e coluna de luz
	if awakened then
		local ring = Instance.new("ParticleEmitter")
		ring.Name = "AwakenWave"
		ring.Texture = "rbxasset://textures/particles/explosion01_implosion_main.dds"
		ring.Color = ColorSequence.new(power.AuraColor, power.SecondaryColor)
		ring.LightEmission = 1
		ring.LightInfluence = 0
		ring.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.5) })
		ring.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		ring.Lifetime = NumberRange.new(0.6)
		ring.Rate = 25
		ring.Speed = NumberRange.new(12)
		ring.SpreadAngle = Vector2.new(0, 180)
		ring.EmissionDirection = Enum.NormalId.Front
		ring.Parent = attachment
		light.Range = 24
		light.Brightness = 4
	end
	attachment.Parent = root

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

	local highlight = Instance.new("Highlight")
	highlight.Name = AURA_NAME .. "Highlight"
	highlight.FillTransparency = 1
	highlight.OutlineColor = power.AuraColor
	highlight.OutlineTransparency = strength >= 3 and 0 or 0.4
	if awakened then
		highlight.FillColor = power.AuraColor
		highlight.FillTransparency = 0.7
	end
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = char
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
		applyAura(player)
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
		applyAura(player)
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
-- PERSONAGEM: aura e ilha atual ao nascer
--------------------------------------------------------------------------------
DataManager.onLoaded(function(player: Player)
	if RunService:IsStudio() and DataManager.givePower(player, GameConfig.StudioTestPower) then
		DataManager.equipPower(player, GameConfig.StudioTestPower)
	end
	local function onCharacter(char: Model)
		char:WaitForChild("HumanoidRootPart", 10)
		player:SetAttribute("CurrentIsland", GameConfig.Islands[1].Id)
		applyAura(player)
	end
	player.CharacterAdded:Connect(onCharacter)
	player:GetAttributeChangedSignal("Awakened"):Connect(function()
		applyAura(player)
	end)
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
