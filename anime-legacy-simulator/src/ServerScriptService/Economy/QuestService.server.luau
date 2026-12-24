--!strict
-- QuestService (Script) — ServerScriptService > Economy > QuestService
-- Coloca um NPC de missão em cada ilha (Workspace.QuestNpcs) e cuida das missões. O cliente só pede "Accept" ou "Cancel":
-- aqui o servidor confere distância, ilha liberada, intervalo entre pedidos e se já existe missão ativa; conta as derrotas
-- (DataManager.onKill) e paga o prêmio. A missão ativa e as já completadas são salvas no DataManager.

local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local QuestConfig = require(Modules:WaitForChild("QuestConfig"))
local LevelConfig = require(Modules:WaitForChild("LevelConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
local EnemySkin = require(ServerScriptService:WaitForChild("Combat"):WaitForChild("EnemySkin"))
local Kit = require(ServerScriptService:WaitForChild("World"):WaitForChild("MapKit"))

local QuestRequest = DataManager.remote("QuestRequest", "RemoteEvent") :: RemoteEvent
local V, M, rgb = Vector3.new, Enum.Material, Color3.fromRGB
local GOLD, RED = rgb(255, 215, 80), rgb(255, 110, 90)

local folder = Instance.new("Folder")
folder.Name = "QuestNpcs"
folder.Parent = workspace

--------------------------------------------------------------------------------
-- ONDE CADA UM FICA: ao lado do ponto de chegada, olhando para quem chega
--------------------------------------------------------------------------------
local function placeOf(id: string): CFrame?
	local isle = SeaConfig.get(id)
	if isle then
		local land = SeaTerrain.landing(isle)
		local back = land.Unit
		local x, z = land.X - back.X * 6 - back.Z * 11, land.Z - back.Z * 6 + back.X * 11
		local here = V(isle.Center.X + x, SeaTerrain.ground(isle, x, z), isle.Center.Z + z)
		return CFrame.lookAt(here, V(isle.Center.X + land.X + back.X * 14, here.Y, isle.Center.Z + land.Z + back.Z * 14))
	end
	local islands, maps = workspace:WaitForChild("Islands", 60), nil
	local home = islands and islands:FindFirstChild(id)
	if not home then
		maps = workspace:WaitForChild("Maps", 60)
		local map = maps and maps:FindFirstChild(id)
		home = map and map:FindFirstChild("Spawns")
	end
	local spawnPart = home and home:FindFirstChild("Spawn")
	if not spawnPart or not spawnPart:IsA("BasePart") then
		return nil
	end
	-- nas ilhas altas existe uma plataforma redonda de 1 stud em volta da chegada
	local floor = spawnPart.Position.Y - 0.5 + (if maps then -0.2 else 1)
	local here = V(spawnPart.Position.X + 3.5, floor, spawnPart.Position.Z + 8.2)
	return CFrame.lookAt(here, V(spawnPart.Position.X + 3.5, floor, spawnPart.Position.Z - 10))
end

-- mural de madeira com as missões pregadas
local function board(parent: Instance, cf: CFrame)
	local wood, dark = rgb(150, 104, 66), rgb(92, 60, 38)
	for side = -1, 1, 2 do
		Kit.block(parent, "BoardPost", V(0.5, 7, 0.5), cf * CFrame.new(side * 2.7, 3.5, 0), dark, M.Wood)
	end
	Kit.block(parent, "Board", V(5.4, 3.6, 0.3), cf * CFrame.new(0, 4.6, 0), wood, M.WoodPlanks)
	Kit.block(parent, "BoardRoof", V(7, 0.35, 1.7), cf * CFrame.new(0, 7.2, -0.45) * CFrame.Angles(math.rad(-14), 0, 0), rgb(172, 52, 48), M.WoodPlanks)
	for i, spot in ipairs({ { -1.6, 5.3, 4 }, { 0.1, 4.9, -5 }, { 1.7, 5.4, 3 }, { -0.9, 3.7, -3 }, { 1.1, 3.6, 6 } }) do
		local paper = Kit.ghost(Kit.block(parent, "Paper", V(1.1, 1.4, 0.06), cf * CFrame.new(spot[1], spot[2], -0.2) * CFrame.Angles(0, 0, math.rad(spot[3])), rgb(240, 226 - i * 4, 190), M.SmoothPlastic))
		paper.CastShadow = false
		Kit.ghost(Kit.block(parent, "Seal", V(0.26, 0.26, 0.05), paper.CFrame * CFrame.new(0, -0.45, -0.05), rgb(186, 40, 44), M.SmoothPlastic)).CastShadow = false
	end
end

local function tag(root: BasePart, npc: QuestConfig.Npc)
	local bb = Instance.new("BillboardGui")
	bb.Name = "NpcTag"
	bb.Size = UDim2.fromOffset(220, 46)
	bb.StudsOffset = V(0, 3.7, 0)
	bb.MaxDistance = 90
	bb.Parent = root
	for i, line in ipairs({ { npc.Name, GOLD, 0, 26 }, { npc.Role, rgb(255, 245, 218), 26, 18 } }) do
		local t = Instance.new("TextLabel")
		t.Name = if i == 1 then "NpcName" else "NpcRole"
		t.BackgroundTransparency = 1
		t.Position, t.Size = UDim2.fromOffset(0, line[3] :: number), UDim2.new(1, 0, 0, line[4] :: number)
		t.Font = Enum.Font.Fondamento
		t.TextScaled = true
		t.TextColor3 = line[2] :: Color3
		t.TextStrokeTransparency = 0
		t.Text = line[1] :: string
		t.Parent = bb
	end
end

-- o chão de verdade embaixo do ponto: o mais alto em volta dos pés, para ninguém ficar enterrado. nil = ainda não existe
local AROUND = { V(0, 0, 0), V(0.9, 0, 0), V(-0.9, 0, 0), V(0, 0, 0.9), V(0, 0, -0.9) }
local function floorUnder(at: Vector3): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local skip: { Instance } = { folder }
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		table.insert(skip, enemies)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local best: number? = nil
	for _, step in ipairs(AROUND) do
		local hit = workspace:Raycast(at + step + V(0, 5, 0), V(0, -10, 0), params)
		if hit and (not best or hit.Position.Y > best) then
			best = hit.Position.Y
		end
	end
	return best
end

-- altura da sola do pé, medida no próprio avatar: cada um tem uma altura diferente
local function soleOf(model: Model, root: BasePart, hip: number): number
	local low: number? = nil
	for _, name in ipairs({ "LeftFoot", "RightFoot" }) do
		local foot = model:FindFirstChild(name)
		if foot and foot:IsA("BasePart") then
			local cf, half = foot.CFrame, foot.Size / 2
			local bottom = cf.Position.Y - math.abs(cf.RightVector.Y) * half.X - math.abs(cf.UpVector.Y) * half.Y - math.abs(cf.LookVector.Y) * half.Z
			low = math.min(low or bottom, bottom)
		end
	end
	return low or root.Position.Y - root.Size.Y / 2 - hip
end

local spots: { [string]: Vector3 } = {}
local function settle(npc: QuestConfig.Npc)
	local cf = placeOf(npc.Place)
	if not cf then
		warn("[QuestService] sem lugar para " .. npc.Id .. " em " .. npc.Place)
		return
	end
	spots[npc.Id] = cf.Position + V(0, 3, 0)
	local stand = Instance.new("Model")
	stand.Name = npc.Id .. "Mural"
	board(stand, cf * CFrame.new(5.4, 0, 1.4) * CFrame.Angles(0, math.rad(-20), 0))
	stand.Parent = folder
	-- o avatar R15 vem do próprio Roblox, como o dos inimigos (espera a resposta do catálogo)
	local model = EnemySkin.wear("Npc" .. npc.Id, npc.Skin, 1):Clone()
	model.Name = npc.Id
	model:SetAttribute("NpcId", npc.Id)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local hip = if humanoid.HipHeight and humanoid.HipHeight > 0 then humanoid.HipHeight else 2
	model:PivotTo(cf * CFrame.new(0, hip + root.Size.Y / 2, 0) * root.CFrame:ToObjectSpace(model:GetPivot())) -- pelo tronco, não importa qual é a peça principal
	model:PivotTo(model:GetPivot() + V(0, cf.Position.Y - soleOf(model, root, hip), 0)) -- sola do pé no chão
	root.Anchored = true -- ninguém empurra; as animações continuam funcionando
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Talk"
	prompt.ActionText = "Ver missões"
	prompt.ObjectText = npc.Name
	prompt.KeyboardKeyCode = QuestConfig.Key
	prompt.MaxActivationDistance = QuestConfig.Distance - 4
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	tag(root, npc)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- a seta da missão precisa achar o personagem de longe
	model.Parent = folder
	local greet = EnemySkin.idle(model, npc.Skin)
	prompt.Triggered:Connect(greet)
	-- o terreno e as construções podem ficar prontos depois do personagem: confere o chão durante o primeiro minuto
	task.spawn(function()
		local floor = cf.Position.Y
		for _ = 1, 30 do
			local real = floorUnder(V(cf.Position.X, floor, cf.Position.Z))
			if real and math.abs(real - floor) > 0.02 then
				local move = V(0, real - floor, 0)
				floor = real
				model:PivotTo(model:GetPivot() + move)
				stand:PivotTo(stand:GetPivot() + move)
				spots[npc.Id] += move
			end
			task.wait(2)
		end
	end)
	-- cumprimenta quem chega perto (uma vez por visita)
	task.spawn(function()
		local near = false
		while model.Parent do
			local close = false
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				local body = character and character:FindFirstChild("HumanoidRootPart")
				if body and body:IsA("BasePart") and (body.Position - root.Position).Magnitude < QuestConfig.Greet then
					close = true
				end
			end
			if close and not near then
				greet()
			end
			near = close
			task.wait(0.5)
		end
	end)
end
for _, npc in ipairs(QuestConfig.Npcs) do
	task.spawn(settle, npc)
end

--------------------------------------------------------------------------------
-- PEDIDOS DO JOGADOR
--------------------------------------------------------------------------------
local lastAsk: { [Player]: number } = {}

local function accept(player: Player, id: any)
	local quest, npc = QuestConfig.get(id), QuestConfig.ownerOf(id)
	local data = DataManager.get(player)
	if not quest or not npc or not data then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local spot = spots[npc.Id]
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") or not spot or (root.Position - spot).Magnitude > QuestConfig.Distance then
		return
	end
	if GameConfig.getIsland(npc.Place) and not DataManager.hasIsland(player, npc.Place) then
		DataManager.notify(player, "Libere esta ilha antes de pegar missões aqui.", RED)
		return
	end
	if data.QuestId ~= "" then
		DataManager.notify(player, "Você já tem uma missão. Termine ou cancele a atual.", RED)
		return
	end
	DataManager.setQuest(player, quest.Id, 0)
	DataManager.notify(player, "Missão aceita: " .. quest.Name, GOLD)
end

QuestRequest.OnServerEvent:Connect(function(player: Player, action: any, id: any)
	if not RemoteGuard.allow(player, "QuestRequest", action, id) then
		return
	end
	local now = os.clock()
	if now - (lastAsk[player] or -10) < QuestConfig.Cooldown then
		return
	end
	lastAsk[player] = now
	if action == "Accept" and type(id) == "string" then
		accept(player, id)
	elseif action == "Cancel" then
		local data = DataManager.get(player)
		if data and data.QuestId ~= "" then
			DataManager.setQuest(player, "", 0)
			DataManager.notify(player, "Missão cancelada.", RED)
		end
	end
end)
Players.PlayerRemoving:Connect(function(player: Player)
	lastAsk[player] = nil
end)

--------------------------------------------------------------------------------
-- CONTAGEM E PRÊMIO
--------------------------------------------------------------------------------
DataManager.onKill(function(player: Player, enemyId: string)
	local data = DataManager.get(player)
	local quest = data and QuestConfig.get(data.QuestId)
	if not data or not quest or quest.Enemy ~= enemyId then
		return
	end
	local count = data.QuestCount + 1
	if count < quest.Count then
		DataManager.setQuest(player, quest.Id, count)
		return
	end
	local yen, ki = QuestConfig.reward(quest, not data.QuestsDone[quest.Id])
	local _, rebirth = DataManager.multipliers(player)
	DataManager.finishQuest(player, quest.Id)
	DataManager.addYen(player, yen * rebirth)
	DataManager.addKi(player, ki * rebirth)
	local foe = GameConfig.getEnemy(quest.Enemy)
	DataManager.addXp(player, if foe then LevelConfig.reward(foe) * quest.Count else 100)
	DataManager.notify(player, string.format("Missão completa: %s!  +%s Ienes  ·  +%s Ki", quest.Name, DataManager.format(yen * rebirth), DataManager.format(ki * rebirth)), GOLD)
end)
