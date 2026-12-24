--!strict
-- LevelClient (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > LevelClient
-- Plaquinha do nível com a barra fina de XP, janela Atributos (tecla K), janela Gráficos e o brilho de subir de nível.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local LevelConfig = require(Modules:WaitForChild("LevelConfig"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local Audio = require(Modules:WaitForChild("Audio"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local Vfx = require(Modules:WaitForChild("Vfx"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local AssignStat = Remotes:WaitForChild("AssignStat") :: RemoteEvent
local SetOption = Remotes:WaitForChild("SetOption") :: RemoteEvent
local PowerEffect = Remotes:WaitForChild("PowerEffect") :: RemoteEvent

local player = Players.LocalPlayer
Graphics.start()
local gui = player:WaitForChild("PlayerGui"):WaitForChild("MainHUD") :: ScreenGui
local menu = gui:WaitForChild("MenuButton") :: TextButton

local function number(name: string, default: number): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else default
end
local function text(parent: Instance, name: string, value: string, at: UDim2, size: UDim2, height: number, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position, t.Size = at, size
	t.Text = value
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	Ui.text(t, height)
	t.Parent = parent
	return t
end
local function button(parent: Instance, name: string, label: string, color: Color3, at: UDim2, size: UDim2, height: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position, b.Size = at, size
	b.Text = label
	Ui.button(b, color, 6, height)
	b.Parent = parent
	return b
end

--------------------------------------------------------------------------------
-- NÍVEL: ao lado do botão Menu
--------------------------------------------------------------------------------
local chip = button(gui, "LevelButton", "Nv 1", Ui.C.orange, menu.Position + UDim2.fromOffset(menu.Size.X.Offset + 8, 0), UDim2.fromOffset(74, 42), 20)
local trough = Instance.new("Frame")
trough.Name = "XpBar"
trough.Position, trough.Size = menu.Position + UDim2.fromOffset(0, 48), UDim2.fromOffset(menu.Size.X.Offset + 82, 8)
Ui.trough(trough, 4)
trough.Parent = gui
local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = Color3.fromRGB(255, 206, 84)
Ui.corner(fill, 4)
fill.Parent = trough
local dot = Ui.gem(chip, UDim2.new(1, -4, 0, 2), 12, Ui.C.green) -- aceso quando há pontos para gastar

--------------------------------------------------------------------------------
-- JANELAS
--------------------------------------------------------------------------------
local function window(name: string, title: string, w: number, h: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint, f.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.48)
	f.Size = UDim2.fromOffset(w, h)
	f.Visible = false
	f.ZIndex = 8
	Ui.panel(f, color)
	f.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = f
	local head = Instance.new("TextLabel")
	head.Name = "Title"
	head.Text = title
	Ui.text(head, 26)
	head.Parent = f
	Ui.ribbon(head, 220)
	local x = button(f, "Close", "X", Ui.C.red, UDim2.new(1, -42, 0, 10), UDim2.fromOffset(34, 32), 18)
	x.ZIndex = 6
	x.Activated:Connect(HudWindows.close)
	HudWindows.register(title, function(open: boolean)
		local camera = workspace.CurrentCamera
		if camera then
			scale.Scale = math.clamp(math.min((camera.ViewportSize.X - 40) / w, (camera.ViewportSize.Y - 60) / h), 0.45, 1)
		end
		f.Visible = open
	end)
	return f
end

local stats = window("StatsWindow", "Atributos", 460, 366, Ui.C.orange)
local head = text(stats, "Points", "", UDim2.fromOffset(20, 48), UDim2.new(1, -40, 0, 26), 19)
local rows: { [string]: { value: TextLabel, bonus: TextLabel, plus: { TextButton } } } = {}
for i, stat in ipairs(LevelConfig.Stats) do
	local y = 84 + (i - 1) * 66
	local row = Instance.new("Frame")
	row.Name = stat.Id
	row.Position, row.Size = UDim2.fromOffset(22, y), UDim2.new(1, -44, 0, 56)
	row.BackgroundColor3, row.BackgroundTransparency = Ui.C.panel, 0.1
	Ui.corner(row, 6)
	Ui.gild(row, 2)
	row.Parent = stats
	Ui.medal(row, "Badge", stat.Icon, 44, stat.Color)
	text(row, "Name", stat.Name, UDim2.fromOffset(60, 6), UDim2.fromOffset(150, 24), 19, Enum.TextXAlignment.Left)
	local bonus = text(row, "Bonus", "", UDim2.fromOffset(60, 30), UDim2.fromOffset(170, 18), 14, Enum.TextXAlignment.Left)
	local value = text(row, "Value", "0", UDim2.fromOffset(232, 12), UDim2.fromOffset(58, 32), 24)
	local plus = {}
	for k, amount in ipairs({ 1, 10 }) do
		local b = button(row, "Plus" .. amount, "+" .. amount, Ui.C.green, UDim2.fromOffset(296 + (k - 1) * 58, 10), UDim2.fromOffset(52, 36), 18)
		b.Activated:Connect(function()
			local left = number("StatPoints", 0)
			if left > 0 then
				AssignStat:FireServer(stat.Id, math.min(amount, left))
			end
		end)
		plus[k] = b
	end
	rows[stat.Id] = { value = value, bonus = bonus, plus = plus }
end

local quality = window("GraphicsWindow", "Gráficos", 380, 432, Ui.C.blue)
local choices: { [string]: TextButton } = {}
local TIPS = { Auto = "ajusta sozinho pelo desempenho", Baixo = "mais leve, sem sombras", Medio = "equilibrado", Alto = "tudo ligado" }
for i, option in ipairs(Graphics.Options) do
	local b = button(quality, option.Id, option.Name, Ui.C.gray, UDim2.fromOffset(24, 54 + (i - 1) * 60), UDim2.fromOffset(140, 46), 20)
	text(quality, option.Id .. "Tip", TIPS[option.Id], UDim2.fromOffset(176, 54 + (i - 1) * 60), UDim2.fromOffset(186, 46), 14, Enum.TextXAlignment.Left)
	b.Activated:Connect(function()
		SetOption:FireServer("Graphics", option.Id)
	end)
	choices[option.Id] = b
end

-- música e tremor: cada toque passa para a próxima opção
local cycles: { [string]: { button: TextButton, label: string } } = {}
for i, item in ipairs({ { "Music", "Música" }, { "Shake", "Tremor" } }) do
	local key, name = item[1], item[2]
	local b = button(quality, key, name, Ui.C.orange, UDim2.fromOffset(24, 300 + (i - 1) * 60), UDim2.fromOffset(332, 46), 19)
	b.Activated:Connect(function()
		local list = LevelConfig.Options[key]
		local at = table.find(list, (player:GetAttribute(key) or list[1]) :: string) or 1
		SetOption:FireServer(key, list[at % #list + 1])
	end)
	cycles[key] = { button = b, label = name }
end

local function refresh()
	for key, c in pairs(cycles) do
		c.button.Text = c.label .. ":  " .. tostring(player:GetAttribute(key) or LevelConfig.Options[key][1])
	end
	local level, xp, points = number("Level", 1), number("XP", 0), number("StatPoints", 0)
	chip.Text = "Nv " .. level
	dot.Visible = points > 0
	local need = LevelConfig.need(level)
	TweenService:Create(fill, TweenInfo.new(0.3), { Size = UDim2.fromScale(if level >= LevelConfig.MaxLevel then 1 else math.clamp(xp / need, 0, 1), 1) }):Play()
	head.Text = string.format("Nível %d   ·   %d / %d XP   ·   %d pontos", level, xp, need, points)
	for _, stat in ipairs(LevelConfig.Stats) do
		local amount = number("Stat" .. stat.Id, 0)
		local row = rows[stat.Id]
		row.value.Text = tostring(amount)
		row.bonus.Text = LevelConfig.bonus(stat, amount)
		for _, b in ipairs(row.plus) do
			b.BackgroundColor3 = if points > 0 then Ui.C.green else Ui.C.gray
		end
	end
	local chosen = player:GetAttribute("Graphics") or "Auto"
	for id, b in pairs(choices) do
		b.BackgroundColor3 = if id == chosen then Ui.C.green else Ui.C.gray
	end
end
for _, name in ipairs({ "Level", "XP", "StatPoints", "Graphics", "Music", "Shake", "StatForca", "StatEspirito", "StatVitalidade", "StatFolego" }) do
	player:GetAttributeChangedSignal(name):Connect(refresh)
end
refresh()
chip.Activated:Connect(function()
	HudWindows.toggle("Atributos")
end)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == LevelConfig.Key then
		HudWindows.toggle("Atributos")
	end
end)

--------------------------------------------------------------------------------
-- SUBIU DE NÍVEL: coluna de luz dourada
--------------------------------------------------------------------------------
PowerEffect.OnClientEvent:Connect(function(who: any, _power: any, kind: any, pos: any)
	if kind == "LevelUp" and typeof(pos) == "Vector3" and Vfx.kit.visible(pos) then
		Audio.play("LevelUp", if who == player then 0.8 else 0.4, 1, if who == player then nil else pos)
		local gold, ground = Color3.fromRGB(255, 206, 84), pos - Vector3.new(0, 2.9, 0)
		Vfx.kit.pillar(ground, gold, Color3.fromRGB(255, 244, 200), 5, 26)
		Vfx.kit.groundRing(ground, gold, 12, 0.6, 0.8)
		Vfx.kit.embers(pos, gold, 30, 18, 14)
	end
end)
