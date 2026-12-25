--!strict
-- LevelClient (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > LevelClient
-- Nível e barra de XP no canto do jogador, janela Atributos, janela Gráficos e o brilho de subir de nível.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local LevelConfig = require(Modules:WaitForChild("LevelConfig"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local Audio = require(Modules:WaitForChild("Audio"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local StatusBars = require(Modules:WaitForChild("StatusBars"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local Vfx = require(Modules:WaitForChild("Vfx"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local AssignStat = Remotes:WaitForChild("AssignStat") :: RemoteEvent
local SetOption = Remotes:WaitForChild("SetOption") :: RemoteEvent
local PowerEffect = Remotes:WaitForChild("PowerEffect") :: RemoteEvent

local player = Players.LocalPlayer
Graphics.start()
local gui = player:WaitForChild("PlayerGui"):WaitForChild("MainHUD") :: ScreenGui
local corner = gui:WaitForChild("CantoDoJogador"):WaitForChild("StatusBars") :: Frame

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
-- NÍVEL: em cima da barra de vida
--------------------------------------------------------------------------------
local chip = Instance.new("TextButton")
chip.Name = "LevelButton"
chip.Position, chip.Size = StatusBars.LevelAt, UDim2.fromOffset(94, 24)
chip.BackgroundTransparency = 1
chip.AutoButtonColor = false
chip.Text = "Nível 1"
chip.TextXAlignment = Enum.TextXAlignment.Left
Ui.text(chip, 21)
chip.TextStrokeTransparency = 0.3
Ui.alive(chip, nil, 1.06)
chip.Parent = corner
local trough = Instance.new("Frame")
trough.Name = "XpBar"
trough.Position, trough.Size = StatusBars.LevelAt + UDim2.fromOffset(98, 5), UDim2.fromOffset(StatusBars.BarWidth - 98, 15)
Ui.trough(trough, 5)
trough.Parent = corner
local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = Color3.fromRGB(255, 196, 58)
fill.BorderSizePixel = 0
Ui.corner(fill, 5)
Ui.gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(196, 150, 120))
fill.Parent = trough
local xpText = text(trough, "Value", "", UDim2.fromOffset(8, 0), UDim2.new(1, -16, 1, 0), 12, Enum.TextXAlignment.Right)
xpText.ZIndex = 3
xpText.TextStrokeTransparency = 0.3

--------------------------------------------------------------------------------
-- JANELAS
--------------------------------------------------------------------------------
local function window(name: string, title: string, w: number, h: number, color: Color3): Frame
	local f, x = Ui.window(gui, name, title, w, h, color)
	x.Activated:Connect(HudWindows.close)
	HudWindows.register(title, function(open: boolean)
		Ui.show(f, open, Ui.fit(w, h))
	end)
	return f
end

local stats = window("StatsWindow", "Atributos", 460, 340, Ui.C.orange)
local head = text(stats, "Points", "", UDim2.fromOffset(20, 20), UDim2.new(1, -40, 0, 26), 19)
local rows: { [string]: { value: TextLabel, bonus: TextLabel, plus: { TextButton } } } = {}
for i, stat in ipairs(LevelConfig.Stats) do
	local y = 58 + (i - 1) * 66
	local row = Instance.new("Frame")
	row.Name = stat.Id
	row.Position, row.Size = UDim2.fromOffset(22, y), UDim2.new(1, -44, 0, 56)
	row.BackgroundColor3, row.BackgroundTransparency = Ui.C.card, 0.25
	row.BorderSizePixel = 0
	Ui.corner(row, 10)
	Ui.gild(row, 2)
	row.Parent = stats
	Ui.medal(row, "Badge", stat.Icon, 42, stat.Color).Position = UDim2.fromOffset(9, 7)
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

local quality = window("GraphicsWindow", "Gráficos", 380, 464, Ui.C.blue)
local choices: { [string]: TextButton } = {}
local TIPS = { Auto = "ajusta sozinho pelo desempenho", Baixo = "mais leve, sem sombras", Medio = "equilibrado", Alto = "tudo ligado", Ultra = "mais longe e mais partículas; para PC forte" }
for i, option in ipairs(Graphics.Options) do
	local b = button(quality, option.Id, option.Name, Ui.C.gray, UDim2.fromOffset(24, 24 + (i - 1) * 60), UDim2.fromOffset(140, 46), 20)
	text(quality, option.Id .. "Tip", TIPS[option.Id], UDim2.fromOffset(176, 24 + (i - 1) * 60), UDim2.fromOffset(186, 46), 14, Enum.TextXAlignment.Left)
	b.Activated:Connect(function()
		SetOption:FireServer("Graphics", option.Id)
	end)
	choices[option.Id] = b
end

-- música e tremor: cada toque passa para a próxima opção
local cycles: { [string]: { button: TextButton, label: string } } = {}
for i, item in ipairs({ { "Music", "Música" }, { "Shake", "Tremor" } }) do
	local key, name = item[1], item[2]
	local b = button(quality, key, name, Ui.C.orange, UDim2.fromOffset(24, 270 + (i - 1) * 60), UDim2.fromOffset(332, 46), 19)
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
	chip.Text = "Nível " .. level
	local need = LevelConfig.need(level)
	TweenService:Create(fill, TweenInfo.new(0.3), { Size = UDim2.fromScale(if level >= LevelConfig.MaxLevel then 1 else math.clamp(xp / need, 0, 1), 1) }):Play()
	xpText.Text = if level >= LevelConfig.MaxLevel then "MÁXIMO" else string.format("%d / %d XP", xp, need)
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
	HudWindows.toggle("Habilidades")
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
