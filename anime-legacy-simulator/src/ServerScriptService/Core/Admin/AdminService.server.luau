--!strict
-- AdminService (Script) — ServerScriptService > Core > Admin > AdminService
-- Menu ADM no lado do servidor. TODO pedido confere aqui se quem pediu é administrador e se os valores fazem sentido;
-- esconder o botão no cliente é só enfeite. As mudanças em Ki, Ienes, Rebirths, poderes e ilhas ficam SALVAS.

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TextService = game:GetService("TextService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
local Travel = require(ServerScriptService:WaitForChild("Core"):WaitForChild("Travel"))
local WeatherControl = require(ServerScriptService:WaitForChild("World"):WaitForChild("Weather"):WaitForChild("WeatherControl"))
local DayCycle = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("DayCycle"))
local Stamina = require(ServerScriptService:WaitForChild("Combat"):WaitForChild("Stamina"))
local AdminConfig = require(script.Parent:WaitForChild("AdminConfig"))

local AdminRequest = DataManager.remote("AdminRequest", "RemoteFunction") :: RemoteFunction
local GOLD = Color3.fromRGB(255, 215, 80)
local MAX_GIVE = 1e15

-- o CombatAndTrainServer escuta este evento para derrotar todos os inimigos
local clearEnemies = Instance.new("BindableEvent")
clearEnemies.Name = "AdminClearEnemies"
clearEnemies.Parent = ServerScriptService
-- e este para trazer o Kraken de volta na hora, se ele estiver derrotado
local callKraken = Instance.new("BindableEvent")
callKraken.Name = "AdminCallKraken"
callKraken.Parent = ServerScriptService

-- e este para encher a barra do Despertar de um jogador
local fillEnergy = Instance.new("BindableEvent")
fillEnergy.Name = "AdminFillEnergy"
fillEnergy.Parent = ServerScriptService

--------------------------------------------------------------------------------
-- QUEM É ADMINISTRADOR
--------------------------------------------------------------------------------
local admins: { [Player]: boolean } = {}

local function decide(player: Player): boolean
	if AdminConfig.EveryoneInStudio and RunService:IsStudio() then
		return true
	elseif table.find(AdminConfig.Admins, player.UserId) then
		return true
	elseif game.CreatorType == Enum.CreatorType.User then
		return game.CreatorId > 0 and player.UserId == game.CreatorId
	end
	local ok, rank = pcall(function(): number
		for _, group in ipairs(GroupService:GetGroupsAsync(player.UserId)) do
			if group.Id == game.CreatorId then
				return group.Rank
			end
		end
		return 0
	end)
	return ok and rank >= AdminConfig.GroupRank
end

local function onPlayer(player: Player)
	if decide(player) then
		admins[player] = true
		player:SetAttribute("IsAdmin", true) -- só faz o botão aparecer
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayer, player)
end

--------------------------------------------------------------------------------
-- AÇÕES: cada uma devolve a mensagem de sucesso, ou nil + motivo
--------------------------------------------------------------------------------
type Action = (admin: Player, target: Player, value: any) -> (string?, string?)
local actions: { [string]: Action } = {}

local function number(value: any, low: number, high: number): number?
	if type(value) ~= "number" or value ~= value or value < low or value > high then
		return nil
	end
	return value
end

local function humanoidOf(player: Player): Humanoid?
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function actions.Ki(_, target, value)
	local n = number(value, 1, MAX_GIVE)
	if not n then
		return nil, "Quantidade inválida"
	end
	DataManager.addKi(target, n)
	return "+" .. DataManager.format(n) .. " de Ki para " .. target.DisplayName, nil
end

function actions.Yen(_, target, value)
	local n = number(value, 1, MAX_GIVE)
	if not n then
		return nil, "Quantidade inválida"
	end
	DataManager.addYen(target, n)
	return "+" .. DataManager.format(n) .. " Ienes para " .. target.DisplayName, nil
end

function actions.Rebirths(_, target, value)
	local n = number(value, 0, 1000)
	if not n then
		return nil, "Use um número de 0 a 1000"
	end
	DataManager.setRebirths(target, n)
	return target.DisplayName .. " agora tem " .. math.floor(n) .. " Rebirth(s)", nil
end

function actions.Power(_, target, value)
	local power = type(value) == "string" and GameConfig.getPower(value) or nil
	if not power then
		return nil, "Poder inválido"
	end
	DataManager.givePower(target, power.Id)
	DataManager.equipPower(target, power.Id)
	return target.DisplayName .. " recebeu " .. power.Name, nil
end

function actions.AllPowers(_, target)
	for _, power in ipairs(GameConfig.Powers) do
		DataManager.givePower(target, power.Id)
	end
	return target.DisplayName .. " recebeu todos os poderes", nil
end

function actions.AllIslands(_, target)
	for _, island in ipairs(GameConfig.Islands) do
		DataManager.unlockIsland(target, island.Id)
	end
	return "Ilhas liberadas para " .. target.DisplayName, nil
end

function actions.Heal(_, target)
	local humanoid = humanoidOf(target)
	if not humanoid then
		return nil, "Personagem fora do jogo agora"
	end
	humanoid.Health = humanoid.MaxHealth
	return target.DisplayName .. " curado", nil
end

function actions.Speed(_, target, value)
	local n, humanoid = number(value, 16, 200), humanoidOf(target)
	if not n or not humanoid then
		return nil, "Use de 16 a 200"
	end
	humanoid.WalkSpeed = n
	return "Velocidade de " .. target.DisplayName .. ": " .. math.floor(n), nil
end

function actions.Jump(_, target, value)
	local n, humanoid = number(value, 50, 300), humanoidOf(target)
	if not n or not humanoid then
		return nil, "Use de 50 a 300"
	end
	humanoid.UseJumpPower = true
	humanoid.JumpPower = n
	return "Pulo de " .. target.DisplayName .. ": " .. math.floor(n), nil
end

-- lugar de chegada de qualquer ilha ou mapa
local function arrival(id: string): BasePart?
	for _, name in ipairs({ "Islands", "Sea", "Maps" }) do
		local folder = workspace:FindFirstChild(name)
		local place = folder and folder:FindFirstChild(id)
		if place then
			local spawns = place:FindFirstChild("Spawns")
			local spot = place:FindFirstChild("Spawn") or (spawns and spawns:FindFirstChild("Spawn"))
			if spot and spot:IsA("BasePart") then
				return spot
			end
		end
	end
	return nil
end

function actions.Travel(_, target, value)
	local place: SeaTerrain.Zone? = nil
	for _, zone in ipairs(SeaTerrain.Zones) do
		if zone.Id == value then
			place = zone
		end
	end
	local spot = place and arrival(place.Id)
	if not place or not spot then
		return nil, "Lugar ainda não carregado"
	end
	if not Travel.move(target.Character, spot.CFrame * CFrame.new(0, 4, 18)) then
		return nil, "Personagem fora do jogo agora"
	end
	return target.DisplayName .. " foi para " .. place.Name, nil
end

function actions.GoTo(admin, target)
	local root = rootOf(target)
	if admin == target or not root or not Travel.move(admin.Character, root.CFrame * CFrame.new(0, 0, 5)) then
		return nil, "Escolha outro jogador"
	end
	return "Você foi até " .. target.DisplayName, nil
end

function actions.Bring(admin, target)
	local root = rootOf(admin)
	if admin == target or not root or not Travel.move(target.Character, root.CFrame * CFrame.new(0, 0, -5)) then
		return nil, "Escolha outro jogador"
	end
	return target.DisplayName .. " veio até você", nil
end

function actions.ClearEnemies(admin)
	clearEnemies:Fire(admin)
	return "Inimigos derrotados (eles renascem sozinhos)", nil
end

function actions.Kraken(_, target)
	callKraken:Fire()
	if not Travel.move(target.Character, CFrame.lookAt(SeaLifeConfig.Kraken.Rock + Vector3.new(0, 30, 0), SeaLifeConfig.Kraken.Lair + Vector3.new(0, 30, 0))) then
		return nil, "Personagem fora do jogo agora"
	end
	return target.DisplayName .. " foi para o Rochedo do Kraken", nil
end

function actions.Weather(_, _, value)
	local weather = if type(value) == "string" then WeatherControl.set(value) else nil
	if not weather then
		return nil, "Tempo inválido"
	end
	return "Tempo: " .. weather.Name, nil
end

function actions.Hour(_, _, value)
	for _, preset in ipairs(DayCycle.Presets) do
		if preset.Id == value then
			DayCycle.set(preset.Hour)
			return string.format("Hora do mundo: %dh%02d", preset.Hour // 1, preset.Hour % 1 * 60), nil
		end
	end
	return nil, "Hora inválida"
end

function actions.Announce(admin, _, value)
	if type(value) ~= "string" or #value < 1 or #value > 200 then
		return nil, "Escreva de 1 a 200 letras"
	end
	local ok, text = pcall(function(): string -- o Roblox exige filtrar todo texto escrito por um jogador
		return TextService:FilterStringAsync(value, admin.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return nil, "O filtro de texto do Roblox não respondeu"
	end
	DataManager.notifyAll("[ADM] " .. text, GOLD)
	return "Aviso enviado", nil
end

function actions.FillEnergy(_, target)
	if not humanoidOf(target) then
		return nil, "Personagem fora do jogo agora"
	end
	fillEnergy:Fire(target)
	return "Despertar de " .. target.DisplayName .. " cheio", nil
end

function actions.Breath(_, target)
	Stamina.fill(target)
	return "Fôlego de " .. target.DisplayName .. " cheio", nil
end

-- prende ou solta: ancorar vale no servidor, então o jogador não consegue desfazer. Ao renascer o corpo é outro e nasce solto
function actions.Freeze(admin, target, value)
	local root = rootOf(target)
	if type(value) ~= "boolean" or not root then
		return nil, "Personagem fora do jogo agora"
	elseif value and (admin == target or admins[target]) then
		return nil, "Não dá para prender um administrador"
	end
	root.Anchored = value
	return target.DisplayName .. (if value then " está preso no lugar" else " está solto"), nil
end

function actions.Kick(admin, target)
	if admin == target or admins[target] then
		return nil, "Não dá para expulsar um administrador"
	end
	local name = target.DisplayName
	target:Kick("Você foi removido por um administrador.")
	return name .. " foi expulso", nil
end

--------------------------------------------------------------------------------
-- PEDIDOS
--------------------------------------------------------------------------------
local lastRequest: { [Player]: number } = {}
AdminRequest.OnServerInvoke = function(player: Player, name: any, targetId: any, value: any)
	if not RemoteGuard.allow(player, "AdminRequest", name, targetId, value) then
		return { ok = false, message = "Calma, um pedido de cada vez" }
	end
	if not admins[player] then
		return { ok = false, message = "Sem permissão" }
	end
	local now = os.clock()
	if now - (lastRequest[player] or -1) < 0.15 then
		return { ok = false, message = "Calma, um de cada vez" }
	end
	lastRequest[player] = now
	local action = type(name) == "string" and actions[name] or nil
	local target = type(targetId) == "number" and targetId == targetId and Players:GetPlayerByUserId(targetId) or nil
	if not action or not target or not DataManager.get(target) then
		return { ok = false, message = if action then "Jogador não encontrado" else "Ação inválida" }
	end
	local done, problem = action(player, target, value)
	if done then
		print(string.format("[ADM] %s (%d) usou %s em %s: %s", player.Name, player.UserId, name :: string, target.Name, done))
	end
	return { ok = done ~= nil, message = done or problem or "Não deu certo" }
end

Players.PlayerRemoving:Connect(function(player)
	admins[player] = nil
	lastRequest[player] = nil
end)
