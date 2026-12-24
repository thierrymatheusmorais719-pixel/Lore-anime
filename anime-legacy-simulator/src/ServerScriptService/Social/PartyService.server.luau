--!strict
-- PartyService (Script) — ServerScriptService > Social > PartyService
-- Festa: até 4 jogadores do mesmo servidor. Companheiros não se machucam no PvP (Duelo) e dividem XP quando estão perto.
-- O cliente só pede: PartyRequest("Invite" | "Accept" | "Decline" | "Kick", UserId) e PartyRequest("Leave"). Convites, vagas e liderança
-- são decididos aqui. Quem está em qual festa fica nos atributos do Player: Party (número da festa) e PartyLeader.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local LevelConfig = require(Modules:WaitForChild("LevelConfig"))
local Config = require(Modules:WaitForChild("SocialConfig")).Party
local Core = ServerScriptService:WaitForChild("Core")
local DataManager = require(Core:WaitForChild("DataManager"))
local RemoteGuard = require(Core:WaitForChild("RemoteGuard"))
local PartyRequest = DataManager.remote("PartyRequest", "RemoteEvent") :: RemoteEvent

type Party = { id: number, members: { Player } } -- o primeiro da lista é o líder
local partyOf: { [Player]: Party } = {}
local invites: { [Player]: { [Player]: number } } = {} -- convidado -> quem convidou -> até quando vale
local asked: { [Player]: { [Player]: number } } = {} -- quem convidou -> convidado -> quando
local serial = 0
local GOOD, BAD = Color3.fromRGB(140, 230, 160), Color3.fromRGB(255, 150, 120)

local function tell(party: Party, text: string, color: Color3, except: Player?)
	for _, member in ipairs(party.members) do
		if member ~= except then
			DataManager.notify(member, text, color)
		end
	end
end
local function publish(party: Party)
	for i, member in ipairs(party.members) do
		member:SetAttribute("Party", party.id)
		member:SetAttribute("PartyLeader", i == 1)
	end
end
local function remove(player: Player, text: string)
	local party = partyOf[player]
	if not party then
		return
	end
	partyOf[player] = nil
	player:SetAttribute("Party", nil)
	player:SetAttribute("PartyLeader", nil)
	local at = table.find(party.members, player)
	if at then
		table.remove(party.members, at)
	end
	tell(party, text, BAD)
	if #party.members == 1 then -- sozinho não é festa
		local last = party.members[1]
		partyOf[last] = nil
		table.clear(party.members)
		last:SetAttribute("Party", nil)
		last:SetAttribute("PartyLeader", nil)
	else
		publish(party)
	end
end

local function invite(player: Player, target: Player)
	local party = partyOf[player]
	if party and party.members[1] ~= player then
		DataManager.notify(player, "Só o líder da festa convida", BAD)
		return
	end
	if party and #party.members >= Config.Max then
		DataManager.notify(player, "A festa está cheia", BAD)
		return
	end
	if partyOf[target] then
		DataManager.notify(player, target.DisplayName .. " já está numa festa", BAD)
		return
	end
	local now = os.clock()
	local mine = asked[player] or {}
	asked[player] = mine
	if now - (mine[target] or -100) < Config.InviteEvery then
		DataManager.notify(player, "Espere um pouco para convidar de novo", BAD)
		return
	end
	mine[target] = now
	local list = invites[target] or {}
	invites[target] = list
	list[player] = now + Config.InviteTime
	PartyRequest:FireClient(target, "Invite", player.UserId, player.DisplayName, Config.InviteTime)
	DataManager.notify(player, "Convite enviado para " .. target.DisplayName, GOOD)
end

local function accept(player: Player, from: Player)
	local list = invites[player]
	local untilTime = list and list[from]
	if list then
		list[from] = nil
	end
	if not untilTime or os.clock() > untilTime then
		DataManager.notify(player, "Esse convite já venceu", BAD)
		return
	end
	if partyOf[player] then
		DataManager.notify(player, "Saia da sua festa antes", BAD)
		return
	end
	local party = partyOf[from]
	if party and (party.members[1] ~= from or #party.members >= Config.Max) then
		DataManager.notify(player, "A festa está cheia", BAD)
		return
	end
	if not party then
		serial += 1
		party = { id = serial, members = { from } }
		partyOf[from] = party
	end
	local group = party :: Party
	table.insert(group.members, player)
	partyOf[player] = group
	publish(group)
	tell(group, player.DisplayName .. " entrou na festa", GOOD)
end

PartyRequest.OnServerEvent:Connect(function(player: Player, action: any, userId: any)
	if not RemoteGuard.allow(player, "PartyRequest", action, userId) or not DataManager.get(player) then
		return
	end
	if action == "Leave" then
		if partyOf[player] then
			remove(player, player.DisplayName .. " saiu da festa")
			DataManager.notify(player, "Você saiu da festa", BAD)
		end
		return
	end
	local other = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	if not other or other == player then
		return
	end
	if action == "Invite" then
		invite(player, other)
	elseif action == "Accept" then
		accept(player, other)
	elseif action == "Decline" then
		local list = invites[player]
		if list and list[other] then
			list[other] = nil
			DataManager.notify(other, player.DisplayName .. " recusou o convite", BAD)
		end
	elseif action == "Kick" then
		local party = partyOf[player]
		if party and party.members[1] == player and partyOf[other] == party then
			remove(other, other.DisplayName .. " foi tirado da festa")
			DataManager.notify(other, "Você foi tirado da festa", BAD)
		end
	end
end)

-- XP dividido: quem derrotou recebe o dele inteiro (LevelService); os companheiros por perto ganham uma parte a mais
local function place(player: Player): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end
DataManager.onKill(function(player: Player, enemyId: string)
	local party, config = partyOf[player], GameConfig.getEnemy(enemyId)
	local at = place(player)
	if not party or not config or not at then
		return
	end
	local xp = math.max(1, math.floor(LevelConfig.reward(config) * Config.XpShare))
	for _, member in ipairs(party.members) do
		local there = if member ~= player then place(member) else nil
		if there and (there - at).Magnitude <= Config.XpRange then
			DataManager.addXp(member, xp)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	remove(player, player.DisplayName .. " saiu do jogo")
	invites[player], asked[player] = nil, nil
	for _, list in pairs(invites) do
		list[player] = nil
	end
	for _, list in pairs(asked) do
		list[player] = nil
	end
end)
