--!strict
-- Duelo (ModuleScript) — ServerScriptService > Combat > Duelo
-- PvP opcional: só há dano entre dois jogadores que LIGARAM o PvP (botão no Menu, atributo "PvP"). Tudo é decidido no SERVIDOR.
-- O dano é uma fração da vida de quem apanha (GameConfig.Pvp), para o Ki de um veterano não derrotar um novato com um tapa.

local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local MoveConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MoveConfig"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
local Guarda = require(script.Parent:WaitForChild("Guarda"))
local Reacoes = require(script.Parent:WaitForChild("Reacoes"))
local Pvp = GameConfig.Pvp
local PowerEffect = DataManager.remote("PowerEffect", "RemoteEvent") :: RemoteEvent
local DamageIndicator = DataManager.remote("DamageIndicator", "RemoteEvent") :: RemoteEvent
local SetPvP = DataManager.remote("SetPvP", "RemoteEvent") :: RemoteEvent

local Linha = require(script.Parent:WaitForChild("Linha"))
local Duelo = {}
local foughtAt: { [Player]: number } = {}
local askedAt: { [Player]: number } = {}
local recent: { [Player]: { at: number, lost: number } } = {}

SetPvP.OnServerEvent:Connect(function(player: Player, on: any)
	if not RemoteGuard.allow(player, "SetPvP", on) then
		return
	end
	local now = os.clock()
	if type(on) ~= "boolean" or not DataManager.get(player) or now - (askedAt[player] or -10) < 1 then
		return
	end
	askedAt[player] = now
	if not on and now - (foughtAt[player] or -100) < Pvp.LeaveTime then
		DataManager.notify(player, "Você está em combate: espere para desligar o PvP", Color3.fromRGB(255, 150, 120))
		return
	end
	player:SetAttribute("PvP", on)
	DataManager.notify(player, if on then "PvP LIGADO: cuidado com quem também ligou" else "PvP desligado", if on then Color3.fromRGB(255, 110, 90) else Color3.fromRGB(150, 230, 160))
end)

local function body(player: Player): (BasePart?, Humanoid?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and hum and hum.Health > 0 then
		return root, hum
	end
	return nil, nil
end

-- companheiros de festa não se machucam (PartyService)
local function allies(a: Player, b: Player): boolean
	local party = a:GetAttribute("Party")
	return party ~= nil and party == b:GetAttribute("Party")
end
-- adversários válidos de `player` que passam no teste (`rel` = posição deles a partir de `from`)
function Duelo.each(player: Player, from: Vector3, test: (rel: Vector3, pad: number) -> boolean): { Player }
	local list = {}
	if player:GetAttribute("PvP") == true then
		for _, other in ipairs(Players:GetPlayers()) do
			local root = other ~= player and other:GetAttribute("PvP") == true and not allies(player, other) and body(other)
			if root and test(root.Position - from, 1) then
				table.insert(list, other)
			end
		end
	end
	return list
end

-- empurrão: quem aplica é o cliente do atingido, dono da física do próprio personagem
function Duelo.shove(victim: Player, from: Vector3, force: number)
	local root = body(victim)
	local away = root and (root.Position - from) * Vector3.new(1, 0, 1)
	if away and force > 0 then
		PowerEffect:FireClient(victim, nil, "", "Shove", from, (if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)) * math.min(force * 4, 90) + Vector3.new(0, 26, 0))
	end
end

-- `multiplier` é o mesmo do golpe no GameConfig. Devolve true se acertou
function Duelo.hit(player: Player, victim: Player, multiplier: number, kind: string, breaks: boolean?): boolean
	local root, hum = body(victim)
	if not root or not hum or player:GetAttribute("PvP") ~= true or victim:GetAttribute("PvP") ~= true or allies(player, victim) then
		return false
	end
	local now = os.clock()
	foughtAt[player], foughtAt[victim] = now, now
	local mine = body(player)
	local pass = Guarda.resolve(victim, { from = if mine then mine.Position else nil, heavy = multiplier >= 12, breaks = breaks, parried = function()
		Guarda.stun(player, MoveConfig.Block.ParryStun)
	end })
	if pass <= 0 then
		return false
	end
	local veil = root.Parent and root.Parent:FindFirstChild("InfinityVeil")
	for _, shield in ipairs(root.Parent and root.Parent:GetChildren() or {}) do
		if shield:IsA("ForceField") and shield ~= veil then
			return false -- acabou de nascer
		end
	end
	local share = math.clamp(multiplier * Pvp.Share, Pvp.MinShare, Pvp.MaxShare)
	if ((victim:GetAttribute("TitanUntil") or 0) :: number) > workspace:GetServerTimeNow() then
		share *= 0.4 -- a armadura do Colosso
	elseif ((victim:GetAttribute("ImperfeitoUntil") or 0) :: number) > workspace:GetServerTimeNow() then
		share *= GameConfig.imperfeitoGuard(victim) -- as costelas ou a armadura do guardião
	elseif ((victim:GetAttribute("GuardiaoUntil") or 0) :: number) > workspace:GetServerTimeNow() then
		share *= GameConfig.guardianGuard(victim) -- o guardião do Despertar
	end
	if veil then
		share *= 0.5 -- o Véu Infinito segura metade (contra inimigos comuns ele segura tudo)
	end
	share *= pass -- de guarda erguida entra só uma parte
	-- ninguém perde mais que BurstShare da vida em BurstTime segundos, mesmo com vários golpes juntos
	local old = recent[victim]
	local burst = if old and now - old.at <= Pvp.BurstTime then old else { at = now, lost = 0 }
	recent[victim] = burst
	share = math.min(share, Pvp.BurstShare - burst.lost)
	if share <= 0 then
		return true
	end
	burst.lost += share
	local amount = math.max(1, math.floor(hum.MaxHealth * share))
	hum.Health -= amount
	DamageIndicator:FireClient(player, root.Position + Vector3.new(0, 2, 0), amount, kind, false)
	if hum.Health <= 0 then
		DataManager.notify(player, "Você venceu " .. victim.DisplayName .. "!", Color3.fromRGB(255, 220, 90))
		DataManager.notify(victim, player.DisplayName .. " venceu o duelo", Color3.fromRGB(255, 120, 120))
	end
	return true
end

-- lança o adversário para cima (com descanso: ninguém fica preso no ar)
function Duelo.launch(victim: Player): boolean
	local root = body(victim)
	local char = victim.Character
	if not root or not char or not Reacoes.ready(char) then
		return false
	end
	Reacoes.rest(char, GameConfig.Aereo.Rest)
	Reacoes.set(char, "Lancado", 0.8)
	Guarda.stun(victim, GameConfig.Aereo.RivalStun)
	PowerEffect:FireClient(victim, nil, "", "Shove", root.Position, Vector3.new(0, GameConfig.Aereo.RivalLift, 0))
	return true
end

-- atalho: acerta todos os adversários que passam no teste e devolve quantos
function Duelo.strike(player: Player, from: Vector3, multiplier: number, force: number, kind: string, test: (rel: Vector3, pad: number) -> boolean, lift: boolean?): number
	local hits = 0
	for _, other in ipairs(Duelo.each(player, from, test)) do
		local there = body(other)
		if there and Linha.clear(from, there.Position) and Duelo.hit(player, other, multiplier, kind) then
			if not (lift and Duelo.launch(other)) then
				Duelo.shove(other, from, force)
			end
			hits += 1
		end
	end
	return hits
end

Players.PlayerRemoving:Connect(function(player)
	foughtAt[player], askedAt[player], recent[player] = nil, nil, nil
end)

return Duelo
