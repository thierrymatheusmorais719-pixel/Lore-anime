--!strict
-- JornadaService (Script) — ServerScriptService > Economy > JornadaService
-- Presente diário, desafios do dia, conquistas e títulos. O cliente só diz o que quer receber: o dia vem do relógio do servidor, as
-- contas vêm do DataManager e cada prêmio é marcado como recebido ANTES de pagar, então pedir duas vezes não paga duas vezes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("JornadaConfig"))
local Core = ServerScriptService:WaitForChild("Core")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local DataManager = require(Core:WaitForChild("DataManager"))
local RemoteGuard = require(Core:WaitForChild("RemoteGuard"))

local JourneyRequest = DataManager.remote("JourneyRequest", "RemoteEvent") :: RemoteEvent
local GOLD = Color3.fromRGB(255, 215, 80)

local function count(t: { [any]: any }): number
	local n = 0
	for _ in pairs(t) do
		n += 1
	end
	return n
end

-- quanto o jogador já fez de `key` na vida toda
local function total(player: Player, key: string): number
	local d = DataManager.get(player)
	if not d then
		return 0
	elseif key == "Level" then
		return d.Level
	elseif key == "Rebirths" then
		return d.Rebirths
	elseif key == "Powers" then
		return count(d.OwnedPowers) - count(GameConfig.freePowers()) + 1 -- os lutadores livres não contam como conquista
	elseif key == "Islands" then
		return #d.UnlockedIslands
	end
	return d.Journey.Records[key] or 0
end
local function giftReady(player: Player, day: number): boolean
	local d = DataManager.get(player)
	return d ~= nil and d.Journey.GiftDay < day
end
-- o que vale hoje, mesmo que a pessoa ainda não tenha feito nada desde a virada do dia
local function todayOf(player: Player, day: number): ({ [string]: number }, { [string]: boolean })
	local d = DataManager.get(player)
	if d and d.Journey.Day == day then
		return d.Journey.Today, d.Journey.Done
	end
	return {}, {}
end

local told: { [Player]: { [string]: boolean } } = {} -- conquistas já avisadas nesta visita
local queued: { [Player]: boolean } = {}
local watching: { [Player]: number } = {} -- até quando a janela conta como aberta

local function refresh(player: Player, quiet: boolean?) -- quiet = ao entrar: o número no botão basta, sem um aviso para cada
	local d = DataManager.get(player)
	if not d then
		return
	end
	local day = Config.day(os.time())
	local ready = if giftReady(player, day) then 1 else 0
	local today, done = todayOf(player, day)
	local challenges, feats, records = {}, {}, {}
	for _, c in ipairs(Config.today(day)) do
		local n = math.min(today[c.Key] or 0, c.Goal)
		if n >= c.Goal and not done[c.Id] then
			ready += 1
		end
		table.insert(challenges, { Id = c.Id, Count = n, Done = done[c.Id] == true })
	end
	local seen = told[player] or {}
	told[player] = seen
	for _, f in ipairs(Config.Feats) do
		local n = math.min(total(player, f.Key), f.Goal)
		local got = d.Journey.Feats[f.Id] == true
		if n >= f.Goal and not got then
			ready += 1
			if not seen[f.Id] then
				seen[f.Id] = true
				if not quiet then
					DataManager.notify(player, "Conquista: " .. f.Name .. "! Pegue o prêmio na Jornada.", GOLD)
				end
			end
		end
		table.insert(feats, { Id = f.Id, Count = n, Done = got })
	end
	player:SetAttribute("JourneyReady", ready)
	player:SetAttribute("Title", d.Journey.Title)
	if (watching[player] or 0) > os.clock() then
		for _, item in ipairs(Config.Records) do
			records[item.Key] = d.Journey.Records[item.Key] or 0
		end
		local alive = d.Journey.GiftDay >= day - 1 -- ontem ou hoje: a sequência continua
		JourneyRequest:FireClient(player, {
			Gift = giftReady(player, day), Streak = if alive then d.Journey.Streak else 0, Level = d.Level,
			Challenges = challenges, Feats = feats, Records = records, Title = d.Journey.Title,
			Left = (day + 1) * Config.DaySeconds - os.time(),
		})
	end
end
local function soon(player: Player) -- vários acontecimentos juntos viram uma conta só
	if not queued[player] then
		queued[player] = true
		task.delay(0.5, function()
			queued[player] = nil
			if player.Parent then
				refresh(player)
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- TÍTULO EM CIMA DA CABEÇA
--------------------------------------------------------------------------------
local function wear(player: Player)
	local d = DataManager.get(player)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if not d or not head or not head:IsA("BasePart") then
		return
	end
	local old = head:FindFirstChild("TituloTag")
	if old then
		old:Destroy()
	end
	if d.Journey.Title == "" then
		return
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "TituloTag"
	tag.Size = UDim2.fromOffset(180, 20)
	tag.StudsOffset = Vector3.new(0, 2.9, 0)
	tag.MaxDistance = Config.TitleDistance
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.Fondamento
	t.TextSize = 17
	t.TextColor3 = GOLD
	t.TextStrokeTransparency = 0.2
	t.Text = d.Journey.Title
	t.Parent = tag
	tag.Parent = head
end

--------------------------------------------------------------------------------
-- PEDIDOS
--------------------------------------------------------------------------------
local function pay(player: Player, base: number, why: string)
	local d = DataManager.get(player)
	if d then
		local yen = Config.yen(base, d.Level)
		DataManager.addYen(player, yen)
		DataManager.notify(player, string.format("%s  +%s Ienes", why, DataManager.format(yen)), GOLD)
	end
end

local ACTIONS: { [string]: (Player, any) -> () } = {
	Open = function(player)
		watching[player] = os.clock() + 120
	end,
	Close = function(player)
		watching[player] = nil
	end,
	Gift = function(player)
		local day = Config.day(os.time())
		if not giftReady(player, day) then
			return
		end
		local place = 1
		DataManager.editJourney(player, function(j)
			if j.GiftDay < day - 1 then
				j.Streak = 0 -- faltou um dia
			end
			place = Config.giftOf(j.Streak)
			j.Streak += 1
			j.GiftDay = day
		end)
		pay(player, Config.Gifts[place], string.format("Presente do dia %d!", place))
	end,
	Challenge = function(player, id)
		local day = Config.day(os.time())
		local today, done = todayOf(player, day)
		for _, c in ipairs(Config.today(day)) do
			if c.Id == id and not done[c.Id] and (today[c.Key] or 0) >= c.Goal then
				DataManager.editJourney(player, function(j)
					j.Done[c.Id] = true
				end)
				pay(player, c.Yen, "Desafio completo!")
				return
			end
		end
	end,
	Feat = function(player, id)
		local feat, d = Config.feat(id), DataManager.get(player)
		if not feat or not d or d.Journey.Feats[feat.Id] or total(player, feat.Key) < feat.Goal then
			return
		end
		DataManager.editJourney(player, function(j)
			j.Feats[feat.Id] = true
		end)
		pay(player, feat.Yen, feat.Name .. (if feat.Title then "! Título novo: " .. feat.Title .. "." else "!"))
	end,
	-- usar o título de uma conquista já recebida; o mesmo de novo tira
	Title = function(player, id)
		local feat, d = Config.feat(id), DataManager.get(player)
		local title = feat and feat.Title
		if not feat or not d or not title or not d.Journey.Feats[feat.Id] then
			return
		end
		DataManager.editJourney(player, function(j)
			j.Title = if j.Title == title then "" else title
		end)
		wear(player)
	end,
}
JourneyRequest.OnServerEvent:Connect(function(player: Player, action: any, id: any)
	if not RemoteGuard.allow(player, "JourneyRequest", action, id) or not DataManager.get(player) then
		return
	end
	local fn = if type(action) == "string" then ACTIONS[action] else nil
	if fn then
		fn(player, id)
		refresh(player)
	end
end)

DataManager.onRecord(soon)
DataManager.onLevelUp(soon)
DataManager.onLoaded(function(player: Player)
	refresh(player, true)
	player:GetAttributeChangedSignal("Rebirths"):Connect(function()
		soon(player)
	end)
	player:GetAttributeChangedSignal("OwnedPowers"):Connect(function()
		soon(player)
	end)
	player:GetAttributeChangedSignal("UnlockedIslands"):Connect(function()
		soon(player)
	end)
	player.CharacterAdded:Connect(function(character: Model)
		character:WaitForChild("Head", 10)
		wear(player)
	end)
	wear(player)
end)
Players.PlayerRemoving:Connect(function(player: Player)
	told[player], queued[player], watching[player] = nil, nil, nil
end)

-- tempo de jogo, e a virada do dia para quem está dentro
while true do
	task.wait(60)
	for _, player in ipairs(Players:GetPlayers()) do
		if DataManager.get(player) and not player:GetAttribute("NoMenu") then
			DataManager.record(player, "Minutes", 1)
		end
		soon(player)
	end
end
