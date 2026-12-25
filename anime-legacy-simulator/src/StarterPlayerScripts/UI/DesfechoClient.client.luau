--!strict
-- DesfechoClient (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > DesfechoClient
-- O fim das lutas. Vitória: quem derrotou um chefe ergue o punho e vê o que ganhou. Derrota: o corpo desaba inteiro, a cor do mundo some
-- e a tela conta quanto falta para voltar. Só mostra: o prêmio já foi pago e a vida é do servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Audio = require(Modules:WaitForChild("Audio"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local HeroPose = require(Modules:WaitForChild("HeroPose"))
local HudArte = require(Modules:WaitForChild("HudArte"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local PowerEffect = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PowerEffect") :: RemoteEvent
local C = Ui.C
local player = Players.LocalPlayer
local CENTER = Enum.TextXAlignment.Center

local gui = Instance.new("ScreenGui")
gui.Name = "DesfechoHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 9
gui.Parent = player:WaitForChild("PlayerGui")

-- faixa de lado a lado que some nas pontas, com um título grande e uma linha embaixo
local function band(name: string, title: string, color: Color3): (CanvasGroup, TextLabel)
	local g = Instance.new("CanvasGroup")
	g.Name = name
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position, g.Size = UDim2.fromScale(0.5, 0.34), UDim2.new(1, 0, 0, 128)
	g.BackgroundColor3, g.BackgroundTransparency = C.deep, 0.25
	g.BorderSizePixel = 0
	g.GroupTransparency = 1
	g.Visible = false
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) })
	fade.Parent = g
	g.Parent = gui
	for i, y in ipairs({ 0, 1 }) do
		local line = Instance.new("Frame")
		line.Name = "Line" .. i
		line.AnchorPoint = Vector2.new(0.5, y)
		line.Position, line.Size = UDim2.fromScale(0.5, y), UDim2.new(0.5, 0, 0, 2)
		line.BackgroundColor3 = color
		line.BorderSizePixel = 0
		line.Parent = g
	end
	local head = Ui.label(g, "Title", title, UDim2.new(0, 0, 0, 12), UDim2.new(1, 0, 0, 60), 52, CENTER)
	head.TextColor3 = color
	local note = Ui.label(g, "Note", "", UDim2.new(0, 0, 0, 72), UDim2.new(1, 0, 0, 24), 20, CENTER)
	return g, note
end

local turns: { [CanvasGroup]: number } = {}
local function reveal(g: CanvasGroup, open: boolean)
	local turn = (turns[g] or 0) + 1
	turns[g] = turn
	if open then
		g.Visible = true
		g.Position = UDim2.fromScale(0.5, 0.37)
		Ui.tween(g, 0.35, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, 0.34) }, Enum.EasingStyle.Quart)
	elseif g.Visible then
		Ui.tween(g, 0.3, { GroupTransparency = 1 })
		task.delay(0.32, function()
			if turns[g] == turn then
				g.Visible = false
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- VITÓRIA
--------------------------------------------------------------------------------
local won, wonNote = band("Vitoria", "VITÓRIA", C.gold)
local prizes = Instance.new("Frame")
prizes.Name = "Prizes"
prizes.AnchorPoint = Vector2.new(0.5, 0)
prizes.Position, prizes.Size = UDim2.new(0.5, 0, 0, 98), UDim2.fromOffset(280, 24)
prizes.BackgroundTransparency = 1
prizes.Parent = won
local function prize(name: string, icon: string, x: number, color: Color3): TextLabel
	local art = HudArte.put(prizes, icon, 1)
	art.Position, art.Size = UDim2.fromOffset(x + 12, 12), UDim2.fromOffset(22, 22)
	local t = Ui.label(prizes, name, "", UDim2.fromOffset(x + 28, 0), UDim2.fromOffset(110, 24), 20)
	t.TextColor3 = color
	return t
end
local yen, ki = prize("Yen", "yen", 0, C.yen), prize("Ki", "ki", 146, C.ki)
local serial = 0
local function victory(info: any)
	serial += 1
	local mine = serial
	wonNote.Text = tostring(info.Name) .. " derrotado"
	yen.Text, ki.Text = "+0", "+0"
	reveal(won, true)
	Audio.play("LevelUp", 0.9, 0.8)
	Audio.play("Awaken", 0.5, 1.2)
	task.spawn(function() -- os números sobem até o total
		for i = 1, 24 do
			task.wait(0.03)
			if serial ~= mine then
				return
			end
			local k = 1 - (1 - i / 24) ^ 3
			yen.Text = "+" .. NumberFormat.short(math.floor(info.Yen * k))
			ki.Text = "+" .. NumberFormat.short(math.floor(info.Ki * k))
		end
		task.wait(3.2)
		if serial == mine then
			reveal(won, false)
		end
	end)
end

PowerEffect.OnClientEvent:Connect(function(who: any, _powerId: any, kind: any, _pos: any, info: any)
	if kind ~= "Victory" or typeof(who) ~= "Instance" or not who:IsA("Player") or type(info) ~= "table" then
		return
	end
	task.wait(0.75) -- o último golpe termina antes da comemoração
	local char = who.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if char and hum and hum.Health > 0 and not hum.SeatPart then
		HeroMoves.play(char, HeroPose.victory, HeroPose.VictoryTime, false)
	end
	if who == player and hum and hum.Health > 0 then
		victory(info)
	end
end)

--------------------------------------------------------------------------------
-- DERROTA
--------------------------------------------------------------------------------
local lost, lostNote = band("Derrota", "DERROTADO", C.red)
local tone = Instance.new("ColorCorrectionEffect")
tone.Name = "DerrotaTom"
tone.Enabled = false
tone.Parent = workspace.CurrentCamera
local life = 0 -- muda a cada corpo novo
local function defeat()
	life += 1
	local mine = life
	serial += 1
	reveal(won, false)
	HudWindows.close()
	tone.Enabled = true
	tone.Saturation, tone.Brightness, tone.Contrast = 0, 0, 0
	Ui.tween(tone, 0.9, { Saturation = -0.85, Brightness = -0.08, Contrast = 0.12 })
	Audio.play("Break", 0.5, 0.5)
	Audio.play("Slam", 0.5, 0.7)
	local back = os.clock() + Players.RespawnTime
	lostNote.Text = ""
	task.wait(0.5)
	if life ~= mine then
		return
	end
	reveal(lost, true)
	while life == mine do
		lostNote.Text = string.format("Você volta em %d", math.max(0, math.ceil(back - os.clock())))
		task.wait(0.2)
	end
end
local function alive()
	life += 1
	reveal(lost, false)
	if tone.Enabled then
		local mine = life
		Ui.tween(tone, 0.5, { Saturation = 0, Brightness = 0, Contrast = 0 })
		task.delay(0.55, function()
			if life == mine then
				tone.Enabled = false
			end
		end)
	end
end

-- o corpo de qualquer jogador fica mole ao cair; a física do Roblox faz a queda
local function watch(who: Player)
	local function body(char: Model)
		if who == player then
			alive()
		end
		local hum = char:WaitForChild("Humanoid", 10)
		if hum and hum:IsA("Humanoid") then
			hum.Died:Once(function()
				HeroMoves.play(char, HeroPose.defeat, 12, true)
				if who == player then
					defeat()
				end
			end)
		end
	end
	who.CharacterAdded:Connect(body)
	if who.Character then
		task.spawn(body, who.Character)
	end
end
Players.PlayerAdded:Connect(watch)
for _, who in ipairs(Players:GetPlayers()) do
	watch(who)
end
