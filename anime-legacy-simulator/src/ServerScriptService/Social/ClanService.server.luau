--!strict
-- ClanService (Script) — ServerScriptService > Social > ClanService
-- Clã: nome, sigla de 2 a 4 letras, líder, até 20 membros e pontos somados por todos. Fica guardado num DataStore próprio.
-- O cliente só pede: ClanRequest("Create", nome, sigla) | ("Invite" | "Accept" | "Decline" | "Kick", UserId) | ("Leave") | ("Info").
-- O nome passa pelo filtro de texto do Roblox; sem o filtro, o clã não é criado. Se o DataStore estiver desligado (jogo ainda não
-- publicado), o clã funciona só enquanto o servidor estiver aberto, e o jogador é avisado disso.
-- Na tela: atributos ClanId, ClanName, ClanTag e ClanRank do Player, e a sigla na frente do nome em cima da cabeça.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TextService = game:GetService("TextService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SocialConfig = require(Modules:WaitForChild("SocialConfig"))
local Config = SocialConfig.Clan
local Core = ServerScriptService:WaitForChild("Core")
local DataManager = require(Core:WaitForChild("DataManager"))
local RemoteGuard = require(Core:WaitForChild("RemoteGuard"))
local ClanRequest = DataManager.remote("ClanRequest", "RemoteEvent") :: RemoteEvent

type Clan = { Name: string, Tag: string, Leader: string, Members: { [string]: string }, Points: number } -- Members: UserId (texto) -> nome
local GOOD, BAD = Color3.fromRGB(140, 230, 160), Color3.fromRGB(255, 150, 120)

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore(Config.Store)
end)
local memory: { [string]: any } = {} -- usado só quando o DataStore não responde na abertura do servidor
local saving = false
do
	local ds = store
	if ds then
		saving = pcall(function()
			ds:GetAsync("teste")
		end)
	end
	if not saving then
		warn("[ClanService] DataStore indisponível: os clãs só valem enquanto este servidor estiver aberto.")
	end
end

-- lê e troca um registro de uma vez só. `change` devolve o valor novo, ou nil para não mexer. false = não deu para falar com o DataStore
local function update(key: string, change: (old: any) -> any): (boolean, any)
	local ds = store
	if not saving or not ds then
		local new = change(memory[key])
		if new ~= nil then
			memory[key] = new
		end
		return true, new
	end
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return ds:UpdateAsync(key, change)
		end)
		if ok then
			return true, result
		end
		if attempt < 3 then
			task.wait(attempt)
		end
	end
	return false, nil
end
local function read(key: string): (boolean, any)
	local ds = store
	if not saving or not ds then
		return true, memory[key]
	end
	return pcall(function()
		return ds:GetAsync(key)
	end)
end
local function clanKey(id: string): string
	return "clan_" .. id
end
local function count(clan: Clan): number
	local n = 0
	for _ in pairs(clan.Members) do
		n += 1
	end
	return n
end

local live: { [string]: Clan } = {} -- clãs com alguém neste servidor
local pending: { [string]: number } = {} -- pontos ainda não gravados
local invites: { [Player]: { [Player]: number } } = {}
local asked: { [Player]: { [Player]: number } } = {}
local busy: { [Player]: boolean } = {} -- um pedido de cada vez, porque gravar demora

local function clanOf(player: Player): (string?, Clan?)
	local id = player:GetAttribute("ClanId")
	if type(id) == "string" and live[id] then
		return id, live[id]
	end
	return nil, nil
end

-- a sigla na frente do nome, em cima da cabeça
local function nameplate(player: Player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		local tag = player:GetAttribute("ClanTag")
		hum.DisplayName = if type(tag) == "string" then "[" .. tag .. "] " .. player.DisplayName else player.DisplayName
	end
end
local function publish(player: Player, id: string?, clan: Clan?)
	local old = player:GetAttribute("ClanId")
	player:SetAttribute("ClanId", id)
	player:SetAttribute("ClanName", clan and clan.Name)
	player:SetAttribute("ClanTag", clan and clan.Tag)
	player:SetAttribute("ClanRank", if clan then (if clan.Leader == tostring(player.UserId) then "Líder" else "Membro") else nil)
	if old ~= id or clan then
		nameplate(player)
	end
end
-- lista de membros para a janela
local function info(player: Player)
	local id, clan = clanOf(player)
	if not id or not clan then
		ClanRequest:FireClient(player, "Info", nil)
		return
	end
	local members = {}
	for userId, name in pairs(clan.Members) do
		table.insert(members, { Id = tonumber(userId) or 0, Name = name, Leader = userId == clan.Leader, Online = Players:GetPlayerByUserId(tonumber(userId) or 0) ~= nil })
	end
	table.sort(members, function(a, b)
		if a.Leader ~= b.Leader then
			return a.Leader
		end
		return a.Name < b.Name
	end)
	ClanRequest:FireClient(player, "Info", { Name = clan.Name, Tag = clan.Tag, Points = clan.Points + (pending[id] or 0), Members = members, Saved = saving })
end
-- põe a versão nova do clã em quem está neste servidor e tira quem saiu dele
local function refresh(id: string, clan: Clan)
	live[id] = clan
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("ClanId") == id then
			if clan.Members[tostring(player.UserId)] then
				publish(player, id, clan)
			else
				DataManager.setClan(player, "")
				publish(player, nil, nil)
			end
			info(player)
		end
	end
end
local function say(player: Player, text: string, color: Color3)
	DataManager.notify(player, text, color)
end

local function create(player: Player, rawName: any, rawTag: any)
	local name, tag = SocialConfig.cleanName(rawName), SocialConfig.cleanTag(rawTag)
	if player:GetAttribute("ClanId") then
		return say(player, "Você já tem um clã", BAD)
	elseif not name then
		return say(player, string.format("O nome precisa ter de %d a %d letras", Config.NameMin, Config.NameMax), BAD)
	elseif not tag then
		return say(player, string.format("A sigla precisa ter de %d a %d letras ou números, sem acento", Config.TagMin, Config.TagMax), BAD)
	end
	local data = DataManager.get(player)
	if not data or data.Yen < Config.Cost then
		return say(player, "Faltam Ienes para fundar o clã", BAD)
	end
	local both = name .. " " .. tag
	local ok, clean = pcall(function()
		return (TextService:FilterStringAsync(both, player.UserId) :: any):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return say(player, "O filtro de texto do Roblox não respondeu. Tente de novo", BAD)
	elseif clean ~= both then
		return say(player, "Esse nome não pode ser usado", BAD)
	end
	local id = HttpService:GenerateGUID(false)
	local nameKey = "name_" .. name:lower()
	local mine = false
	local spoke = update(nameKey, function(old: any): any
		mine = old == nil or old == ""
		return if mine then id else nil
	end)
	if not spoke then
		return say(player, "Não deu para falar com o servidor de dados. Tente de novo", BAD)
	elseif not mine then
		return say(player, "Já existe um clã com esse nome", BAD)
	end
	local function free()
		update(nameKey, function(): any
			return ""
		end)
	end
	if not player.Parent or not DataManager.spendYen(player, Config.Cost) then
		return free()
	end
	local clan: Clan = { Name = name, Tag = tag, Leader = tostring(player.UserId), Members = { [tostring(player.UserId)] = player.DisplayName }, Points = 0 }
	if not update(clanKey(id), function(): any
		return clan
	end) then
		DataManager.addYen(player, Config.Cost)
		free()
		return say(player, "Não deu para gravar o clã. Seus Ienes voltaram", BAD)
	end
	live[id] = clan
	DataManager.setClan(player, id)
	publish(player, id, clan)
	info(player)
	return say(player, if saving then "Clã " .. name .. " fundado!" else "Clã fundado, mas só vale enquanto este servidor estiver aberto", GOOD)
end

local function invite(player: Player, target: Player)
	local id, clan = clanOf(player)
	if not id or not clan or clan.Leader ~= tostring(player.UserId) then
		return say(player, "Só o líder do clã convida", BAD)
	elseif target:GetAttribute("ClanId") then
		return say(player, target.DisplayName .. " já tem um clã", BAD)
	elseif count(clan) >= Config.Max then
		return say(player, "O clã está cheio", BAD)
	end
	local now = os.clock()
	local mine = asked[player] or {}
	asked[player] = mine
	if now - (mine[target] or -100) < Config.InviteEvery then
		return say(player, "Espere um pouco para convidar de novo", BAD)
	end
	mine[target] = now
	local list = invites[target] or {}
	invites[target] = list
	list[player] = now + Config.InviteTime
	ClanRequest:FireClient(target, "Invite", player.UserId, player.DisplayName, clan.Name, Config.InviteTime)
	return say(player, "Convite enviado para " .. target.DisplayName, GOOD)
end

local function accept(player: Player, from: Player)
	local list = invites[player]
	local untilTime = list and list[from]
	if list then
		list[from] = nil
	end
	local id = clanOf(from)
	if not untilTime or os.clock() > untilTime or not id then
		return say(player, "Esse convite já venceu", BAD)
	elseif player:GetAttribute("ClanId") then
		return say(player, "Saia do seu clã antes", BAD)
	end
	local me, why = tostring(player.UserId), "O clã está cheio"
	local ok, new = update(clanKey(id), function(old: any): any
		if type(old) ~= "table" or old.Leader ~= tostring(from.UserId) then
			why = "Esse convite já venceu"
			return nil
		elseif count(old) >= Config.Max then
			return nil
		end
		old.Members[me] = player.DisplayName
		return old
	end)
	if not ok or not new then
		return say(player, if ok then why else "Não deu para falar com o servidor de dados. Tente de novo", BAD)
	end
	if not player.Parent then
		return
	end
	DataManager.setClan(player, id)
	player:SetAttribute("ClanId", id)
	refresh(id, new)
	return say(player, "Bem-vindo ao clã " .. new.Name .. "!", GOOD)
end

-- tira `who` do clã (saiu ou foi tirado). O líder que sai passa o lugar; o último que sai fecha o clã
local function drop(player: Player, id: string, who: string, kick: boolean)
	local closed: string? = nil
	local ok, new = update(clanKey(id), function(old: any): any
		closed = nil
		if type(old) ~= "table" or not old.Members[who] or (kick and (old.Leader ~= tostring(player.UserId) or who == old.Leader)) then
			return nil
		end
		old.Members[who] = nil
		if old.Leader == who then
			local heirs = {}
			for userId in pairs(old.Members) do
				table.insert(heirs, userId)
			end
			table.sort(heirs)
			old.Leader = heirs[1] or ""
		end
		if old.Leader == "" then
			closed = old.Name
		end
		return old
	end)
	if not ok then
		return say(player, "Não deu para falar com o servidor de dados. Tente de novo", BAD)
	elseif not new then
		return
	end
	refresh(id, new)
	if closed then
		live[id] = nil
		update("name_" .. (closed :: string):lower(), function(): any
			return ""
		end)
	end
	return say(player, if kick then "Membro tirado do clã" else "Você saiu do clã", BAD)
end

ClanRequest.OnServerEvent:Connect(function(player: Player, action: any, a: any, b: any)
	if not RemoteGuard.allow(player, "ClanRequest", action, a, b) or not DataManager.get(player) or busy[player] then
		return
	end
	busy[player] = true
	local ok, err = pcall(function()
		local id = clanOf(player)
		if action == "Info" then
			info(player)
		elseif action == "Create" then
			create(player, a, b)
		elseif action == "Leave" and id then
			drop(player, id, tostring(player.UserId), false)
		elseif action == "Kick" and id and type(a) == "number" and a ~= player.UserId then
			drop(player, id, string.format("%d", a), true)
		elseif type(a) == "number" then
			local other = Players:GetPlayerByUserId(a)
			if other and other ~= player then
				if action == "Invite" then
					invite(player, other)
				elseif action == "Accept" then
					accept(player, other)
				elseif action == "Decline" and invites[player] then
					invites[player][other] = nil
				end
			end
		end
	end)
	busy[player] = nil
	if not ok then
		warn("[ClanService] " .. tostring(err))
	end
end)

-- entrou no jogo: ainda é membro? (pode ter sido tirado enquanto estava fora)
DataManager.onLoaded(function(player: Player, data: DataManager.PlayerData)
	player.CharacterAdded:Connect(function(char: Model)
		char:WaitForChild("Humanoid", 10)
		nameplate(player)
	end)
	local id = data.Clan
	if id == "" then
		return
	end
	local ok, clan = read(clanKey(id))
	if not ok or not player.Parent then
		return -- sem resposta: não mexe em nada, tenta na próxima entrada
	end
	if type(clan) == "table" and clan.Members and clan.Members[tostring(player.UserId)] then
		live[id] = clan
		publish(player, id, clan)
	elseif saving then
		DataManager.setClan(player, "")
	end
end)

-- pontos: juntam aqui e são gravados de tempos em tempos
DataManager.onKill(function(player: Player, enemyId: string)
	local id = clanOf(player)
	local config = GameConfig.getEnemy(enemyId)
	if id and config then
		pending[id] = (pending[id] or 0) + (if config.IsBoss then Config.BossPoints else Config.KillPoints)
	end
end)
local function flush()
	for id, points in pairs(table.clone(pending)) do
		pending[id] = nil
		local ok, new = update(clanKey(id), function(old: any): any
			if type(old) ~= "table" then
				return nil
			end
			old.Points = (old.Points or 0) + points
			return old
		end)
		if ok and new and live[id] then
			refresh(id, new)
		elseif not ok then
			pending[id] = (pending[id] or 0) + points
		end
	end
end
task.spawn(function()
	while true do
		task.wait(Config.SaveEvery)
		flush()
	end
end)
game:BindToClose(flush)

Players.PlayerRemoving:Connect(function(player: Player)
	local id = clanOf(player)
	invites[player], asked[player], busy[player] = nil, nil, nil
	for _, list in pairs(invites) do
		list[player] = nil
	end
	for _, list in pairs(asked) do
		list[player] = nil
	end
	if id then
		local others = false
		for _, p in ipairs(Players:GetPlayers()) do
			others = others or (p ~= player and p:GetAttribute("ClanId") == id)
		end
		if not others then
			flush()
			live[id] = nil
		end
	end
end)
