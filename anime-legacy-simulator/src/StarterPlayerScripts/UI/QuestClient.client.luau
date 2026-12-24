--!strict
-- QuestClient (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > QuestClient
-- Conversa com os NPCs de missão, o "!" em cima deles e o quadrinho da missão ativa (só aparece quando existe uma).
-- Aqui nada é decidido: o botão apenas pede ao servidor (QuestService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local QuestConfig = require(Modules:WaitForChild("QuestConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local QuestRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("QuestRequest") :: RemoteEvent
local C = Ui.C
local player = Players.LocalPlayer
local LEFT = Enum.TextXAlignment.Left

local gui = Instance.new("ScreenGui")
gui.Name = "QuestHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local function label(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, color: Color3, textSize: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position, t.Size = pos, size
	Ui.text(t, textSize)
	t.TextColor3 = color
	t.Text = text
	t.Parent = parent
	return t
end
local function button(parent: Instance, name: string, text: string, color: Color3, pos: UDim2, size: UDim2, textSize: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = text
	b.Position, b.Size = pos, size
	Ui.button(b, color, 7, textSize)
	b.Parent = parent
	return b
end

local function active(): (QuestConfig.Quest?, number)
	return QuestConfig.get(player:GetAttribute("QuestId")), tonumber(player:GetAttribute("QuestCount")) or 0
end
local function done(id: string): boolean
	local list = player:GetAttribute("QuestsDone")
	return type(list) == "string" and table.find(string.split(list, ","), id) ~= nil
end
local function enemyName(quest: QuestConfig.Quest): string
	local enemy = GameConfig.getEnemy(quest.Enemy)
	return if quest.Enemy == "BossKraken" then "Kraken" elseif enemy then enemy.Name else quest.Enemy
end

--------------------------------------------------------------------------------
-- JANELA DA CONVERSA
--------------------------------------------------------------------------------
local W, H = 560, 372
local panel = Instance.new("Frame")
panel.Name = "QuestPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(W, H)
panel.Visible = false
Ui.panel(panel, C.green)
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel
local title = label(panel, "Title", "", UDim2.new(), UDim2.new(), C.text, 30)
Ui.ribbon(title, 320)
local close = button(panel, "Close", "X", C.red, UDim2.new(1, -54, 0, 18), UDim2.fromOffset(36, 34), 22)
close.ZIndex = 6
local role = label(panel, "Role", "", UDim2.fromOffset(30, 30), UDim2.fromOffset(440, 22), Color3.fromRGB(255, 226, 140), 21)
role.TextXAlignment = LEFT
local talk = label(panel, "Talk", "", UDim2.fromOffset(30, 54), UDim2.new(1, -60, 0, 48), C.text, 20)
talk.TextXAlignment = LEFT
talk.TextWrapped = true

type Card = { frame: Frame, name: TextLabel, goal: TextLabel, prize: TextLabel, ask: TextButton, quest: QuestConfig.Quest? }
local cards: { Card } = {}
for i = 1, 2 do
	local f = Instance.new("Frame")
	f.Name = "Quest" .. i
	f.Position, f.Size = UDim2.fromOffset(28, 112 + (i - 1) * 120), UDim2.new(1, -56, 0, 108)
	f.BackgroundColor3 = C.card
	Ui.corner(f, 6)
	Ui.gild(f, 2)
	f.Parent = panel
	local name = label(f, "QuestName", "", UDim2.fromOffset(16, 8), UDim2.fromOffset(300, 28), Color3.fromRGB(255, 226, 140), 25)
	local goal = label(f, "Goal", "", UDim2.fromOffset(16, 38), UDim2.fromOffset(320, 24), C.text, 20)
	local prize = label(f, "Prize", "", UDim2.fromOffset(16, 68), UDim2.fromOffset(320, 24), C.muted, 19)
	name.TextXAlignment, goal.TextXAlignment, prize.TextXAlignment = LEFT, LEFT, LEFT
	local ask = button(f, "Ask", "Aceitar", C.green, UDim2.new(1, -150, 0.5, -24), UDim2.fromOffset(132, 48), 25)
	local card: Card = { frame = f, name = name, goal = goal, prize = prize, ask = ask, quest = nil }
	ask.Activated:Connect(function()
		local quest = card.quest
		local now = active()
		if quest and now and now.Id == quest.Id then
			QuestRequest:FireServer("Cancel")
		elseif quest and not now then
			QuestRequest:FireServer("Accept", quest.Id)
			HudWindows.close()
		end
	end)
	cards[i] = card
end

local talking: QuestConfig.Npc? = nil
local function paint()
	local npc = talking
	if not npc then
		return
	end
	title.Text, role.Text, talk.Text = npc.Name, npc.Role, npc.Talk
	local now, count = active()
	for i, card in ipairs(cards) do
		local quest = npc.Quests[i]
		card.quest = quest
		card.frame.Visible = quest ~= nil
		if quest then
			local first = not done(quest.Id)
			local yen, ki = QuestConfig.reward(quest, first)
			local rebirth = GameConfig.getRebirthMultiplier(tonumber(player:GetAttribute("Rebirths")) or 0)
			local mine = now ~= nil and now.Id == quest.Id
			card.name.Text = quest.Name .. (if first then "" else "  ✓")
			card.goal.Text = if mine then string.format("%s: %d de %d", enemyName(quest), count, quest.Count) else string.format("Derrotar %d × %s", quest.Count, enemyName(quest))
			card.prize.Text = string.format("¥ %s   ⚡ %s%s", NumberFormat.short(yen * rebirth), NumberFormat.short(ki * rebirth), if first then "   (1ª vez: em dobro)" else "")
			card.ask.Text = if mine then "Cancelar" elseif now then "Ocupado" else "Aceitar"
			card.ask.BackgroundColor3 = if mine then C.red elseif now then C.gray else C.green
		end
	end
end
HudWindows.register("Missoes", function(open: boolean)
	panel.Visible = open
	if open then
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(view.X / (W + 40), view.Y / (H + 80)), 0.45, 1)
		paint()
	else
		talking = nil
	end
end)
close.Activated:Connect(HudWindows.close)

--------------------------------------------------------------------------------
-- NPCS: abrir a conversa e o "!" que balança
--------------------------------------------------------------------------------
type Mark = { npc: QuestConfig.Npc, root: BasePart, gui: BillboardGui, text: TextLabel }
local marks: { [Instance]: Mark } = {}

local function free(npc: QuestConfig.Npc): boolean -- ainda tem missão nunca feita aqui?
	for _, quest in ipairs(npc.Quests) do
		if not done(quest.Id) then
			return true
		end
	end
	return false
end
local function repaint()
	local now = active()
	for _, mark in pairs(marks) do
		local owner = now and QuestConfig.ownerOf(now.Id)
		mark.text.Text = if owner == mark.npc then "…" else "!"
		mark.text.TextColor3 = if owner == mark.npc then Color3.fromRGB(120, 210, 255) elseif now or not free(mark.npc) then Color3.fromRGB(200, 196, 186) else Color3.fromRGB(255, 206, 52)
	end
end

local function greet(model: Instance)
	local npc = QuestConfig.npc(model:GetAttribute("NpcId"))
	local root = npc and model:WaitForChild("HumanoidRootPart", 20)
	local prompt = root and root:WaitForChild("Talk", 20)
	if not npc or not root or not root:IsA("BasePart") or not prompt or not prompt:IsA("ProximityPrompt") or marks[model] then
		return
	end
	prompt.Triggered:Connect(function()
		if talking ~= npc then
			HudWindows.close()
			talking = npc
			HudWindows.toggle("Missoes")
		end
	end)
	local bb = Instance.new("BillboardGui")
	bb.Name = "QuestMark"
	bb.Size = UDim2.fromScale(2, 2.6)
	bb.StudsOffset = Vector3.new(0, 6.2, 0)
	bb.MaxDistance = 260
	bb.LightInfluence = 0
	bb.Parent = root
	local t = Instance.new("TextLabel")
	t.Name = "Mark"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	Ui.text(t)
	t.Text = "!"
	t.Parent = bb
	marks[model] = { npc = npc, root = root, gui = bb, text = t }
	repaint()
end
local npcs = workspace:WaitForChild("QuestNpcs")
npcs.ChildAdded:Connect(function(model: Instance)
	task.spawn(greet, model)
end)
npcs.ChildRemoved:Connect(function(model: Instance)
	marks[model] = nil
end)
for _, model in ipairs(npcs:GetChildren()) do
	task.spawn(greet, model)
end

--------------------------------------------------------------------------------
-- MISSÃO ATIVA (canto direito, só enquanto existe uma)
--------------------------------------------------------------------------------
local tracker = Instance.new("Frame")
tracker.Name = "Tracker"
tracker.AnchorPoint = Vector2.new(1, 0)
tracker.Position = UDim2.new(1, -18, 0, 150)
tracker.Size = UDim2.fromOffset(232, 78)
tracker.BackgroundColor3 = C.panel
tracker.BackgroundTransparency = 0.18
tracker.Visible = false
Ui.corner(tracker, 6)
Ui.gild(tracker, 2)
tracker.Parent = gui
local trackName = label(tracker, "QuestName", "", UDim2.fromOffset(12, 6), UDim2.new(1, -24, 0, 22), Color3.fromRGB(255, 226, 140), 20)
local trackGoal = label(tracker, "Goal", "", UDim2.fromOffset(12, 28), UDim2.new(1, -24, 0, 18), C.text, 17)
trackName.TextXAlignment, trackGoal.TextXAlignment = LEFT, LEFT
local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.Position, bar.Size = UDim2.fromOffset(12, 54), UDim2.new(1, -24, 0, 12)
Ui.trough(bar, 4)
bar.Parent = tracker
local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = C.gold
Ui.corner(fill, 4)
fill.Parent = bar

local function placeName(id: string): string
	local island, isle = GameConfig.getIsland(id), SeaConfig.get(id)
	return if island then island.Name elseif isle then isle.Name else "mar aberto"
end
local where = ""
local function refresh()
	local quest, count = active()
	tracker.Visible = quest ~= nil
	if quest then
		trackName.Text = quest.Name
		trackGoal.Text = string.format("%s  %d/%d%s", enemyName(quest), count, quest.Count, where)
		fill.Size = UDim2.fromScale(count / quest.Count, 1)
	end
	repaint()
	if panel.Visible then
		paint()
	end
end
for _, name in ipairs({ "QuestId", "QuestCount", "QuestsDone" }) do
	player:GetAttributeChangedSignal(name):Connect(refresh)
end
refresh()

-- distância até o alvo mais perto, e fecha a conversa quando o jogador se afasta
while true do
	task.wait(0.4)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		for _, mark in pairs(marks) do
			if talking == mark.npc and (mark.root.Position - root.Position).Magnitude > QuestConfig.Distance then
				HudWindows.close()
			end
			mark.gui.StudsOffset = Vector3.new(0, 6.2 + 0.25 * math.sin(os.clock() * 3), 0)
		end
		local quest = active()
		if quest then
			local best: number? = nil
			local enemies = workspace:FindFirstChild("Enemies")
			for _, model in ipairs(if enemies then enemies:GetChildren() else {}) do
				local body = model:FindFirstChild("HumanoidRootPart")
				if model:GetAttribute("EnemyId") == quest.Enemy and model:GetAttribute("Alive") and body and body:IsA("BasePart") then
					local d = (body.Position - root.Position).Magnitude
					best = if best then math.min(best, d) else d
				end
			end
			local enemy = GameConfig.getEnemy(quest.Enemy)
			where = if best then string.format("  ·  %d m", best * 0.28) elseif enemy then "  ·  " .. placeName(enemy.IslandId) else ""
			refresh()
		end
	end
end
