--!strict
-- DataManager (ModuleScript) — ServerScriptService > Core > DataManager
-- Carrega, guarda e salva os dados de cada jogador (DataStoreService, com pcall, novas tentativas e UpdateAsync).
-- Espelha os valores em Attributes do Player (a HUD lê daqui) e no leaderstats (números formatados).
-- Só o SERVIDOR altera dados: os outros scripts chamam DataManager.addKi / addYen / set...
--
-- Salvamento: autosave a cada GameConfig.AutoSaveInterval, ao sair e ao fechar o servidor (BindToClose).
-- Se o carregamento falhar (DataStore fora do ar), o jogador joga com dados novos MARCADOS COMO NÃO SALVÁVEIS,
-- para nunca sobrescrever o progresso real com dados vazios; ele recebe um aviso.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local AparenciaConfig = require(Modules:WaitForChild("AparenciaConfig"))
local LevelConfig = require(Modules:WaitForChild("LevelConfig"))
local QuestConfig = require(Modules:WaitForChild("QuestConfig"))
local MountConfig = require(Modules:WaitForChild("MountConfig"))
local JornadaConfig = require(Modules:WaitForChild("JornadaConfig"))

-- Jornada: recordes da vida toda, contagem dos desafios de hoje, presente diário, conquistas recebidas e título em uso
export type Journey = { Records: { [string]: number }, Day: number, Today: { [string]: number }, Done: { [string]: boolean }, GiftDay: number, Streak: number, Feats: { [string]: boolean }, Title: string }

export type PlayerData = {
	Version: number,
	Ki: number,
	Yen: number,
	Rebirths: number,
	EquippedPower: string,
	OwnedPowers: { [string]: boolean },
	UnlockedIslands: { string },
	TotalKills: number,
	QuestId: string, -- missão ativa ("" = nenhuma)
	QuestCount: number, -- quantos já derrotou nela
	QuestsDone: { [string]: boolean }, -- missões completadas pelo menos uma vez
	Level: number,
	XP: number,
	Stats: { [string]: number }, -- pontos gastos em cada atributo (LevelConfig.Stats)
	Mounts: { [string]: boolean }, -- montarias compradas (MountConfig)
	Clan: string, -- Id do clã ("" = nenhum); quem confere se ainda é membro é o ClanService
	Options: { [string]: string }, -- escolhas da janela Gráficos (LevelConfig.Options)
	Aparencia: string, -- escolhas da página APARÊNCIA (AparenciaConfig.encode)
	Journey: Journey,
}

type Profile = {
	data: PlayerData,
	canSave: boolean, -- false quando o carregamento falhou (não sobrescreve o progresso real)
	dirty: boolean,
	saving: boolean,
}

local DataManager = {}

local DATA_VERSION = 1
local MAX_VALUE = 1e300 -- teto de segurança para Ki e Ienes
local RETRIES = 3

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[DataManager] DataStore indisponível (publique o jogo e ligue 'Enable Studio Access to API Services'):", result)
	end
end

local profiles: { [Player]: Profile } = {}
local loadedCallbacks: { (Player, PlayerData) -> () } = {}

--------------------------------------------------------------------------------
-- REMOTES (pasta ReplicatedStorage > Remotes; cria o que faltar e avisa)
--------------------------------------------------------------------------------
local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
	warn("[DataManager] Pasta ReplicatedStorage.Remotes não existia: criada automaticamente.")
end

-- Devolve o Remote pelo nome, criando se não existir. className: "RemoteEvent" ou "RemoteFunction".
function DataManager.remote(name: string, className: string): Instance
	local folder = remotesFolder :: Instance
	local existing = folder:FindFirstChild(name)
	if existing then
		if existing.ClassName ~= className then
			warn(string.format("[DataManager] Remote %s é %s, mas deveria ser %s", name, existing.ClassName, className))
		end
		return existing
	end
	local r = Instance.new(className)
	r.Name = name
	r.Parent = folder
	warn("[DataManager] Remote " .. name .. " não existia: criado automaticamente.")
	return r
end

local NotifyRemote = DataManager.remote("Notify", "RemoteEvent") :: RemoteEvent

function DataManager.notify(player: Player, text: string, color: Color3?)
	NotifyRemote:FireClient(player, text, color)
end

function DataManager.notifyAll(text: string, color: Color3?)
	NotifyRemote:FireAllClients(text, color)
end

--------------------------------------------------------------------------------
-- DADOS PADRÃO E RECONCILIAÇÃO
--------------------------------------------------------------------------------
local function defaultData(): PlayerData
	return {
		Version = DATA_VERSION,
		Ki = 0,
		Yen = 0,
		Rebirths = 0,
		EquippedPower = GameConfig.DefaultPowerId,
		OwnedPowers = GameConfig.freePowers(), -- o poder inicial e os lutadores livres
		UnlockedIslands = { GameConfig.Islands[1].Id },
		TotalKills = 0,
		QuestId = "",
		QuestCount = 0,
		QuestsDone = {},
		Level = 1,
		XP = 0,
		Stats = {},
		Mounts = {},
		Clan = "",
		Options = {},
		Aparencia = "",
		Journey = { Records = {}, Day = 0, Today = {}, Done = {}, GiftDay = 0, Streak = 0, Feats = {}, Title = "" },
	}
end

local function safeNumber(v: any, default: number): number
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return default
	end
	return math.clamp(v, 0, MAX_VALUE)
end

-- Completa campos que faltam e descarta valores inválidos (dados antigos ou corrompidos).
local function reconcile(raw: any): PlayerData
	local d = defaultData()
	if type(raw) ~= "table" then
		return d
	end
	d.Ki = safeNumber(raw.Ki, 0)
	d.Yen = safeNumber(raw.Yen, 0)
	d.Rebirths = math.floor(safeNumber(raw.Rebirths, 0))
	d.TotalKills = math.floor(safeNumber(raw.TotalKills, 0))
	if type(raw.OwnedPowers) == "table" then
		for id, owned in pairs(raw.OwnedPowers) do
			if owned == true and type(id) == "string" and GameConfig.getPower(id) then
				d.OwnedPowers[id] = true
			end
		end
	end
	if type(raw.EquippedPower) == "string" and d.OwnedPowers[raw.EquippedPower] then
		d.EquippedPower = raw.EquippedPower
	end
	local quest = QuestConfig.get(raw.QuestId)
	if quest then
		d.QuestId = quest.Id
		d.QuestCount = math.min(math.floor(safeNumber(raw.QuestCount, 0)), quest.Count - 1)
	end
	if type(raw.QuestsDone) == "table" then
		for id, finished in pairs(raw.QuestsDone) do
			if finished == true and QuestConfig.get(id) then
				d.QuestsDone[id] = true
			end
		end
	end
	d.Level = math.clamp(math.floor(safeNumber(raw.Level, 1)), 1, LevelConfig.MaxLevel)
	d.XP = math.min(math.floor(safeNumber(raw.XP, 0)), LevelConfig.need(d.Level) - 1)
	if type(raw.Stats) == "table" then
		local left = LevelConfig.points(d.Level) -- nunca mais pontos do que o nível dá
		for _, stat in ipairs(LevelConfig.Stats) do
			local amount = math.min(math.floor(safeNumber(raw.Stats[stat.Id], 0)), LevelConfig.MaxPerStat, left)
			d.Stats[stat.Id] = amount
			left -= amount
		end
	end
	if type(raw.Mounts) == "table" then
		for id, owned in pairs(raw.Mounts) do
			if owned == true and MountConfig.get(id) then
				d.Mounts[id] = true
			end
		end
	end
	if type(raw.Clan) == "string" and #raw.Clan <= 40 then
		d.Clan = raw.Clan
	end
	for key, list in pairs(LevelConfig.Options) do
		local v = if type(raw.Options) == "table" then raw.Options[key] else nil
		d.Options[key] = if table.find(list, v) then v else list[1]
	end
	d.Aparencia = AparenciaConfig.encode(AparenciaConfig.decode(raw.Aparencia)) -- opção que não existe mais é ignorada
	local old, j = raw.Journey, d.Journey
	if type(old) == "table" then
		for _, item in ipairs(JornadaConfig.Records) do
			for _, field in ipairs({ "Records", "Today" }) do
				local from = if type(old[field]) == "table" then old[field][item.Key] else nil
				if from ~= nil then
					(j :: any)[field][item.Key] = math.floor(safeNumber(from, 0))
				end
			end
		end
		j.Day, j.GiftDay, j.Streak = math.floor(safeNumber(old.Day, 0)), math.floor(safeNumber(old.GiftDay, 0)), math.floor(safeNumber(old.Streak, 0))
		for _, c in ipairs(JornadaConfig.Challenges) do
			j.Done[c.Id] = if type(old.Done) == "table" and old.Done[c.Id] == true then true else nil :: any
		end
		for _, f in ipairs(JornadaConfig.Feats) do
			if type(old.Feats) == "table" and old.Feats[f.Id] == true then
				j.Feats[f.Id] = true
				if f.Title and f.Title == old.Title then
					j.Title = f.Title
				end
			end
		end
	end
	j.Records.Kills = math.max(j.Records.Kills or 0, d.TotalKills) -- quem já jogava não perde o que derrotou
	if type(raw.UnlockedIslands) == "table" then
		for _, id in ipairs(raw.UnlockedIslands) do
			if type(id) == "string" and GameConfig.getIsland(id) and not table.find(d.UnlockedIslands, id) then
				table.insert(d.UnlockedIslands, id)
			end
		end
	end
	return d
end

--------------------------------------------------------------------------------
-- ATRIBUTOS E LEADERSTATS (o que o cliente enxerga)
--------------------------------------------------------------------------------
local function setStat(player: Player, name: string, text: string)
	local ls = player:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(name)
	if v and v:IsA("StringValue") then
		v.Value = text
	end
end

local function sync(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local d = profile.data
	player:SetAttribute("Ki", d.Ki)
	player:SetAttribute("Yen", d.Yen)
	player:SetAttribute("Rebirths", d.Rebirths)
	player:SetAttribute("EquippedPower", d.EquippedPower)
	player:SetAttribute("UnlockedIslands", table.concat(d.UnlockedIslands, ","))
	local owned = {}
	for id in pairs(d.OwnedPowers) do
		table.insert(owned, id)
	end
	table.sort(owned)
	player:SetAttribute("OwnedPowers", table.concat(owned, ","))
	local mounts = {}
	for id in pairs(d.Mounts) do
		table.insert(mounts, id)
	end
	table.sort(mounts)
	player:SetAttribute("OwnedMounts", table.concat(mounts, ","))
	player:SetAttribute("Level", d.Level)
	player:SetAttribute("XP", d.XP)
	for key, list in pairs(LevelConfig.Options) do
		player:SetAttribute(key, d.Options[key] or list[1])
	end
	player:SetAttribute("Aparencia", d.Aparencia)
	local spent = 0
	for _, stat in ipairs(LevelConfig.Stats) do
		local amount = d.Stats[stat.Id] or 0
		spent += amount
		player:SetAttribute("Stat" .. stat.Id, amount)
	end
	player:SetAttribute("StatPoints", LevelConfig.points(d.Level) - spent)
	player:SetAttribute("StaminaMax", GameConfig.Stamina.Max + LevelConfig.value(LevelConfig.stat("Folego") :: LevelConfig.Stat, d.Stats.Folego or 0))
	player:SetAttribute("QuestCount", d.QuestCount)
	player:SetAttribute("QuestId", d.QuestId)
	local finished = {}
	for id in pairs(d.QuestsDone) do
		table.insert(finished, id)
	end
	table.sort(finished)
	player:SetAttribute("QuestsDone", table.concat(finished, ","))
	setStat(player, "Ki", NumberFormat.short(d.Ki))
	setStat(player, "Ienes", NumberFormat.short(d.Yen))
	setStat(player, "Rebirths", NumberFormat.short(d.Rebirths))
end

local function makeLeaderstats(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in ipairs({ "Ki", "Ienes", "Rebirths" }) do
		local v = Instance.new("StringValue")
		v.Name = name
		v.Value = "0"
		v.Parent = ls
	end
	ls.Parent = player
end

--------------------------------------------------------------------------------
-- CARREGAR / SALVAR
--------------------------------------------------------------------------------
local function key(player: Player): string
	return "Player_" .. player.UserId
end

local function withRetries<T>(label: string, fn: () -> T): (boolean, T?)
	local lastErr
	for attempt = 1, RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		warn(string.format("[DataManager] %s falhou (tentativa %d/%d): %s", label, attempt, RETRIES, tostring(result)))
		if attempt < RETRIES then
			task.wait(attempt * 2) -- espera 2 s, depois 4 s
		end
	end
	warn("[DataManager] " .. label .. " desistiu: " .. tostring(lastErr))
	return false, nil
end

local function load(player: Player)
	local profile: Profile = { data = defaultData(), canSave = false, dirty = false, saving = false }
	local ds = store
	if ds then
		local ok, raw = withRetries("GetAsync " .. player.Name, function()
			return ds:GetAsync(key(player))
		end)
		if ok then
			profile.data = reconcile(raw)
			profile.canSave = true
		end
	end
	if not player.Parent then
		return -- saiu durante o carregamento
	end
	profiles[player] = profile
	makeLeaderstats(player)
	sync(player)
	player:SetAttribute("DataLoaded", true)
	if not profile.canSave then
		DataManager.notify(player, "Não foi possível carregar seus dados: o progresso desta sessão NÃO será salvo.", Color3.fromRGB(255, 90, 90))
	end
	for _, cb in ipairs(loadedCallbacks) do
		task.spawn(cb, player, profile.data)
	end
end

function DataManager.save(player: Player): boolean
	local profile = profiles[player]
	local ds = store
	if not profile or not profile.canSave or not ds or profile.saving then
		return false
	end
	profile.saving = true
	local snapshot = table.clone(profile.data)
	snapshot.OwnedPowers = table.clone(profile.data.OwnedPowers)
	snapshot.UnlockedIslands = table.clone(profile.data.UnlockedIslands)
	snapshot.QuestsDone = table.clone(profile.data.QuestsDone)
	snapshot.Mounts = table.clone(profile.data.Mounts)
	local j = table.clone(profile.data.Journey)
	j.Records, j.Today, j.Done, j.Feats = table.clone(j.Records), table.clone(j.Today), table.clone(j.Done), table.clone(j.Feats)
	snapshot.Journey = j
	snapshot.Version = DATA_VERSION
	local ok = withRetries("UpdateAsync " .. player.Name, function()
		return ds:UpdateAsync(key(player), function(_old)
			return snapshot
		end)
	end)
	profile.saving = false
	if ok then
		profile.dirty = false
	end
	return ok
end

--------------------------------------------------------------------------------
-- API PARA OS OUTROS SCRIPTS DO SERVIDOR
--------------------------------------------------------------------------------
-- Dados do jogador (nil enquanto carrega). NÃO altere a tabela direto: use as funções abaixo.
function DataManager.get(player: Player): PlayerData?
	local p = profiles[player]
	return p and p.data
end

-- Chama fn(player, data) quando os dados de cada jogador terminam de carregar (inclusive os que já carregaram).
function DataManager.onLoaded(fn: (Player, PlayerData) -> ())
	table.insert(loadedCallbacks, fn)
	for player, profile in pairs(profiles) do
		task.spawn(fn, player, profile.data)
	end
end

local function changed(player: Player)
	local p = profiles[player]
	if p then
		p.dirty = true
	end
	sync(player)
end

function DataManager.addKi(player: Player, amount: number)
	local d = DataManager.get(player)
	if d and amount == amount and amount > 0 then
		d.Ki = math.min(d.Ki + amount, MAX_VALUE)
		changed(player)
	end
end

function DataManager.addYen(player: Player, amount: number)
	local d = DataManager.get(player)
	if d and amount == amount and amount > 0 then
		d.Yen = math.min(d.Yen + amount, MAX_VALUE)
		changed(player)
	end
end

-- Gasta Ienes; devolve false se não tiver o suficiente.
function DataManager.spendYen(player: Player, amount: number): boolean
	local d = DataManager.get(player)
	if not d or amount ~= amount or amount < 0 or d.Yen < amount then
		return false
	end
	d.Yen -= amount
	changed(player)
	return true
end

local killCallbacks: { (Player, string) -> () } = {}

-- Chama fn(player, enemyId) a cada derrota que vale recompensa (usado pelas missões).
function DataManager.onKill(fn: (Player, string) -> ())
	table.insert(killCallbacks, fn)
end

function DataManager.addKill(player: Player, enemyId: string)
	local d = DataManager.get(player)
	if d then
		d.TotalKills += 1
		changed(player)
		DataManager.record(player, "Kills", 1)
		local foe = GameConfig.getEnemy(enemyId)
		if foe and foe.IsBoss then
			DataManager.record(player, "Bosses", 1)
		end
		for _, fn in ipairs(killCallbacks) do
			task.spawn(fn, player, enemyId)
		end
	end
end

-- JORNADA: outros scripts só dizem o que aconteceu; o JornadaService escuta, confere e paga
local recordCallbacks: { (Player, string) -> () } = {}
function DataManager.onRecord(fn: (Player, string) -> ())
	table.insert(recordCallbacks, fn)
end
function DataManager.record(player: Player, key: string, amount: number)
	local p = profiles[player]
	if not p then
		return
	end
	local j, day = p.data.Journey, JornadaConfig.day(os.time())
	if j.Day ~= day then -- virou o dia: os desafios recomeçam
		j.Day, j.Today, j.Done = day, {}, {}
	end
	for _, list in ipairs({ j.Records, j.Today }) do
		local now = list[key] or 0
		list[key] = if JornadaConfig.Best[key] then math.max(now, amount) else now + amount
	end
	p.dirty = true
	for _, fn in ipairs(recordCallbacks) do
		fn(player, key)
	end
end
-- muda a parte da Jornada e marca para salvar (só o JornadaService usa)
function DataManager.editJourney(player: Player, fn: (Journey) -> ())
	local p = profiles[player]
	if p then
		fn(p.data.Journey)
		p.dirty = true
	end
end

local levelCallbacks: { (Player, number) -> () } = {}
function DataManager.onLevelUp(fn: (Player, number) -> ())
	table.insert(levelCallbacks, fn)
end

function DataManager.addXp(player: Player, amount: number)
	local d = DataManager.get(player)
	if not d or amount ~= amount or amount <= 0 or d.Level >= LevelConfig.MaxLevel then
		return
	end
	d.XP += math.floor(amount)
	local before = d.Level
	while d.Level < LevelConfig.MaxLevel and d.XP >= LevelConfig.need(d.Level) do
		d.XP -= LevelConfig.need(d.Level)
		d.Level += 1
	end
	if d.Level >= LevelConfig.MaxLevel then
		d.XP = 0
	end
	changed(player)
	if d.Level > before then
		for _, fn in ipairs(levelCallbacks) do
			task.spawn(fn, player, d.Level)
		end
	end
end

-- gasta pontos num atributo; devolve false se não houver pontos ou se o atributo estiver cheio
function DataManager.assignStat(player: Player, statId: string, amount: number): boolean
	local d = DataManager.get(player)
	if not d or not LevelConfig.stat(statId) or amount < 1 then
		return false
	end
	local spent = 0
	for _, n in pairs(d.Stats) do
		spent += n
	end
	local now = d.Stats[statId] or 0
	if spent + amount > LevelConfig.points(d.Level) or now + amount > LevelConfig.MaxPerStat then
		return false
	end
	d.Stats[statId] = now + amount
	changed(player)
	return true
end

-- multiplicador de dano do nível e do atributo: physical = socos (Força); o resto é poder (Espírito)
function DataManager.statDamage(player: Player, physical: boolean): number
	local d = DataManager.get(player)
	if not d then
		return 1
	end
	local stat = LevelConfig.stat(if physical then "Forca" else "Espirito") :: LevelConfig.Stat
	return (1 + (d.Level - 1) * LevelConfig.DamagePerLevel) * (1 + LevelConfig.value(stat, d.Stats[stat.Id] or 0))
end

function DataManager.setOption(player: Player, key: string, value: string)
	local d = DataManager.get(player)
	local list = LevelConfig.Options[key]
	if d and list and table.find(list, value) and d.Options[key] ~= value then
		d.Options[key] = value
		changed(player)
	end
end

function DataManager.setLook(player: Player, look: AparenciaConfig.Look)
	local d = DataManager.get(player)
	local text = AparenciaConfig.encode(look)
	if d and d.Aparencia ~= text then
		d.Aparencia = text
		changed(player)
	end
end

function DataManager.setQuest(player: Player, questId: string, count: number)
	local d = DataManager.get(player)
	if d then
		d.QuestId, d.QuestCount = questId, count
		changed(player)
	end
end

function DataManager.finishQuest(player: Player, questId: string)
	local d = DataManager.get(player)
	if d then
		d.QuestId, d.QuestCount = "", 0
		d.QuestsDone[questId] = true
		changed(player)
		DataManager.record(player, "Quests", 1)
	end
end

-- Dá um poder ao jogador; devolve true se era novo.
function DataManager.givePower(player: Player, powerId: string): boolean
	local d = DataManager.get(player)
	if not d or not GameConfig.getPower(powerId) then
		return false
	end
	local isNew = not d.OwnedPowers[powerId]
	d.OwnedPowers[powerId] = true
	changed(player)
	return isNew
end

function DataManager.hasMount(player: Player, id: string): boolean
	local d = DataManager.get(player)
	return d ~= nil and d.Mounts[id] == true
end

-- paga e entrega de uma vez só; false = já tem ou falta dinheiro
function DataManager.buyMount(player: Player, id: string, price: number): boolean
	local d = DataManager.get(player)
	if not d or d.Mounts[id] or not DataManager.spendYen(player, price) then
		return false
	end
	d.Mounts[id] = true
	changed(player)
	return true
end

function DataManager.setClan(player: Player, clanId: string)
	local d = DataManager.get(player)
	if d and d.Clan ~= clanId then
		d.Clan = clanId
		changed(player)
	end
end

function DataManager.equipPower(player: Player, powerId: string): boolean
	local d = DataManager.get(player)
	if not d or not d.OwnedPowers[powerId] then
		return false
	end
	d.EquippedPower = powerId
	changed(player)
	return true
end

function DataManager.unlockIsland(player: Player, islandId: string)
	local d = DataManager.get(player)
	if d and GameConfig.getIsland(islandId) and not table.find(d.UnlockedIslands, islandId) then
		table.insert(d.UnlockedIslands, islandId)
		changed(player)
	end
end

function DataManager.hasIsland(player: Player, islandId: string): boolean
	local d = DataManager.get(player)
	return d ~= nil and table.find(d.UnlockedIslands, islandId) ~= nil
end

-- Rebirth: zera Ki e Ienes e soma 1 Rebirth (quem chama confere o custo antes).
function DataManager.applyRebirth(player: Player)
	local d = DataManager.get(player)
	if d then
		d.Ki = 0
		d.Yen = 0
		d.Rebirths += 1
		changed(player)
	end
end

-- Só para o menu de administrador.
function DataManager.setRebirths(player: Player, count: number)
	local d = DataManager.get(player)
	if d and count == count and count >= 0 then
		d.Rebirths = math.floor(math.min(count, 100_000))
		changed(player)
	end
end

-- Multiplicadores do jogador (poder equipado x rebirths).
function DataManager.multipliers(player: Player): (number, number)
	local d = DataManager.get(player)
	if not d then
		return 1, 1
	end
	local power = GameConfig.getPower(d.EquippedPower)
	return power and power.KiMultiplier or 1, GameConfig.getRebirthMultiplier(d.Rebirths)
end

DataManager.format = NumberFormat.short

--------------------------------------------------------------------------------
-- CICLO DE VIDA
--------------------------------------------------------------------------------
Players.PlayerAdded:Connect(load)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(load, p)
end

Players.PlayerRemoving:Connect(function(player)
	if profiles[player] then
		DataManager.save(player)
	end
	profiles[player] = nil
end)

-- autosave
task.spawn(function()
	while true do
		task.wait(GameConfig.AutoSaveInterval)
		for player, profile in pairs(profiles) do
			if profile.dirty then
				task.spawn(DataManager.save, player)
			end
		end
	end
end)

-- servidor fechando: salva todo mundo em paralelo (o Roblox dá até 30 s)
game:BindToClose(function()
	if RunService:IsStudio() and not store then
		return
	end
	local pending = 0
	for player in pairs(profiles) do
		pending += 1
		task.spawn(function()
			DataManager.save(player)
			pending -= 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.2)
	end
end)

-- confere a configuração ao iniciar
do
	local problems = GameConfig.validate()
	for _, msg in ipairs(problems) do
		warn("[GameConfig] " .. msg)
	end
end

return DataManager
