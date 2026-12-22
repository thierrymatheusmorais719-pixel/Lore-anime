--!strict
-- ClientController (LocalScript) — StarterPlayer > StarterPlayerScripts > ClientController
-- Entrada do jogador (clique = golpe, E/F = Skill, R = Golpe Final, Q = Despertar, botões da HUD) e todo o
-- "juice" visual LOCAL: raio do golpe final, cut-in de anime, flash, tinta de tela no Despertar, combo, críticos,
-- números de dano flutuantes, tremor de câmera, sons, efeitos de Skill/aura, roleta do Gacha e avisos.
-- O cliente só PEDE ações ao servidor; Ki, Ienes, dano e sorteios são decididos lá.
--
-- HUD: usa a ScreenGui "MainHUD" do StarterGui. Cada elemento é procurado pelo NOME (veja o guia da Parte 4);
-- o que não existir é criado aqui com um visual padrão. Assim o jogo funciona mesmo antes de você montar a UI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local function remote(name: string): Instance
	return Remotes:WaitForChild(name)
end
local TrainRequest = remote("TrainRequest") :: RemoteEvent
local AttackRequest = remote("AttackRequest") :: RemoteEvent
local SkillRequest = remote("SkillRequest") :: RemoteEvent
local SetAutoTrain = remote("SetAutoTrain") :: RemoteEvent
local SetAutoFarm = remote("SetAutoFarm") :: RemoteEvent
local TeleportRequest = remote("TeleportRequest") :: RemoteEvent
local DamageIndicator = remote("DamageIndicator") :: RemoteEvent
local PowerEffect = remote("PowerEffect") :: RemoteEvent
local Notify = remote("Notify") :: RemoteEvent
local SpinGacha = remote("SpinGacha") :: RemoteFunction
local RequestRebirth = remote("RequestRebirth") :: RemoteFunction
local UnlockIsland = remote("UnlockIsland") :: RemoteFunction
local AwakenRequest = remote("AwakenRequest") :: RemoteEvent
local UltimateRequest = remote("UltimateRequest") :: RemoteEvent

--------------------------------------------------------------------------------
-- ESTILO
--------------------------------------------------------------------------------
local C = {
	panel = Color3.fromRGB(24, 22, 40),
	stroke = Color3.fromRGB(10, 8, 20),
	text = Color3.fromRGB(255, 255, 255),
	muted = Color3.fromRGB(190, 190, 220),
	ki = Color3.fromRGB(80, 190, 255),
	yen = Color3.fromRGB(255, 205, 60),
	rebirth = Color3.fromRGB(190, 110, 255),
	green = Color3.fromRGB(70, 210, 100),
	orange = Color3.fromRGB(255, 140, 40),
	red = Color3.fromRGB(240, 70, 80),
	blue = Color3.fromRGB(60, 140, 255),
	gray = Color3.fromRGB(90, 90, 110),
}
local FONT = Enum.Font.FredokaOne
local FONT_BODY = Enum.Font.GothamBold

local function tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function gradient(parent: Instance, top: Color3, bottom: Color3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90
	g.Parent = parent
end

local function maxText(obj: Instance, size: number)
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.MinTextSize = 8
	c.Parent = obj
end

local function label(props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = C.text
	l.TextStrokeColor3 = C.stroke
	l.TextStrokeTransparency = 0
	l.TextScaled = true
	for k, v in pairs(props) do
		(l :: any)[k] = v
	end
	return l
end

-- botão "doce": cor viva com degradê, borda escura e texto com contorno
local function button(name: string, text: string, color: Color3, size: UDim2, parent: Instance): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	b.Font = FONT
	b.Text = text
	b.TextScaled = true
	b.TextColor3 = C.text
	b.TextStrokeColor3 = C.stroke
	b.TextStrokeTransparency = 0
	corner(b, 12)
	stroke(b, C.stroke, 3)
	gradient(b, Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = b
	maxText(b, 28)
	b.Parent = parent
	return b
end

local function pop(obj: GuiObject, amount: number?)
	local sc = obj:FindFirstChild("PopScale") :: UIScale?
	if not sc then
		local n = Instance.new("UIScale")
		n.Name = "PopScale"
		n.Parent = obj
		sc = n
	end
	local s = sc :: UIScale
	s.Scale = 1 + (amount or 0.15)
	tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end

--------------------------------------------------------------------------------
-- HUD (procura pelo nome; cria o que faltar)
--------------------------------------------------------------------------------
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:FindFirstChild("MainHUD") :: ScreenGui?
if not hud then
	local g = Instance.new("ScreenGui")
	g.Name = "MainHUD"
	g.ResetOnSpawn = false
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = playerGui
	hud = g
end
local gui = hud :: ScreenGui
gui.ResetOnSpawn = false

local function find(name: string): Instance?
	return gui:FindFirstChild(name, true)
end

-- painel de status (canto superior esquerdo)
local function statRow(parent: Instance, name: string, icon: string, color: Color3, order: number): TextLabel
	local row = Instance.new("Frame")
	row.Name = name .. "Row"
	row.Size = UDim2.new(1, 0, 0, 40)
	row.BackgroundColor3 = C.panel
	row.BackgroundTransparency = 0.15
	row.LayoutOrder = order
	corner(row, 20)
	stroke(row, C.stroke, 3)
	row.Parent = parent
	local badge = Instance.new("Frame")
	badge.Size = UDim2.fromOffset(40, 40)
	badge.BackgroundColor3 = color
	corner(badge, 20)
	stroke(badge, C.stroke, 3)
	badge.Parent = row
	label({ Size = UDim2.fromScale(1, 1), Text = icon, Parent = badge })
	local value = label({ Name = name, Position = UDim2.fromOffset(50, 6), Size = UDim2.new(1, -62, 1, -12), Text = "0",
		TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
	maxText(value, 24)
	return value
end

local statsFrame = find("StatsFrame") :: Frame?
if not statsFrame then
	local f = Instance.new("Frame")
	f.Name = "StatsFrame"
	f.Position = UDim2.fromOffset(16, 16)
	f.Size = UDim2.fromOffset(250, 220)
	f.BackgroundTransparency = 1
	f.Parent = gui
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = f
	statsFrame = f
end
local stats = statsFrame :: Frame
local kiLabel = (find("KiLabel") or statRow(stats, "KiLabel", "⚡", C.ki, 1)) :: TextLabel
local yenLabel = (find("YenLabel") or statRow(stats, "YenLabel", "¥", C.yen, 2)) :: TextLabel
local rebirthLabel = (find("RebirthLabel") or statRow(stats, "RebirthLabel", "↻", C.rebirth, 3)) :: TextLabel
local powerLabel = (find("PowerLabel") or statRow(stats, "PowerLabel", "✦", C.orange, 4)) :: TextLabel

-- barra de progresso do Rebirth (embaixo dos status)
local rebirthBar = find("RebirthBar") :: Frame?
local rebirthFill: Frame
local rebirthBarText: TextLabel
if rebirthBar then
	rebirthFill = (rebirthBar:FindFirstChild("Fill") or Instance.new("Frame", rebirthBar)) :: Frame
	rebirthBarText = (rebirthBar:FindFirstChild("Text") or label({ Name = "Text", Size = UDim2.fromScale(1, 1), Parent = rebirthBar })) :: TextLabel
else
	local bar = Instance.new("Frame")
	bar.Name = "RebirthBar"
	bar.Size = UDim2.new(1, 0, 0, 22)
	bar.BackgroundColor3 = C.panel
	bar.LayoutOrder = 5
	corner(bar, 11)
	stroke(bar, C.stroke, 3)
	bar.Parent = stats
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = C.rebirth
	corner(fill, 11)
	fill.Parent = bar
	rebirthFill = fill
	rebirthBarText = label({ Name = "Text", Size = UDim2.new(1, 0, 1, -4), Position = UDim2.fromOffset(0, 2), Font = FONT_BODY, ZIndex = 2, Parent = bar })
	rebirthBar = bar
end

-- botões (embaixo, no centro)
local buttonsFrame = find("ButtonsFrame") :: Frame?
if not buttonsFrame then
	local f = Instance.new("Frame")
	f.Name = "ButtonsFrame"
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.new(0.5, 0, 1, -16)
	f.Size = UDim2.fromOffset(830, 64)
	f.BackgroundTransparency = 1
	f.Parent = gui
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = f
	buttonsFrame = f
end
local buttons = buttonsFrame :: Frame
local function ensureButton(name: string, text: string, color: Color3, order: number): TextButton
	local b = find(name) :: TextButton?
	if b then
		return b
	end
	local nb = button(name, text, color, UDim2.fromOffset(128, 60), buttons)
	nb.LayoutOrder = order
	return nb
end
local trainButton = ensureButton("TrainButton", "Treinar", C.blue, 1)
local spinButton = ensureButton("SpinButton", "Girar ¥" .. NumberFormat.short(GameConfig.Gacha.SpinCost), C.orange, 2)
local autoTrainButton = ensureButton("AutoTrainButton", "Auto-Treino", C.gray, 3)
local autoFarmButton = ensureButton("AutoFarmButton", "Auto-Farm", C.gray, 4)
local rebirthButton = ensureButton("RebirthButton", "Rebirth", C.rebirth, 5)
local islandsButton = ensureButton("IslandsButton", "Ilhas", C.green, 6)

-- botão da Skill (canto inferior direito) com recarga
local skillButton = find("SkillButton") :: TextButton?
if not skillButton then
	local b = button("SkillButton", "E", C.red, UDim2.fromOffset(96, 96), gui)
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = UDim2.new(1, -24, 1, -24)
	;(b:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0.5, 0)
	;(b:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint).MaxTextSize = 40
	skillButton = b
end
local skill = skillButton :: TextButton
local skillShade = skill:FindFirstChild("Cooldown") :: Frame?
if not skillShade then
	local f = Instance.new("Frame")
	f.Name = "Cooldown"
	f.AnchorPoint = Vector2.new(0, 1)
	f.Position = UDim2.fromScale(0, 1)
	f.Size = UDim2.fromScale(1, 0)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 0.45
	f.ZIndex = 3
	corner(f, 44)
	f.Parent = skill
	skillShade = f
end
local skillName = find("SkillName") :: TextLabel?
if not skillName then
	-- nome da Skill acima do botão, alinhado à direita (não sai da tela)
	skillName = label({ Name = "SkillName", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -126), Size = UDim2.fromOffset(200, 22),
		Font = FONT, Text = "", TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = gui })
end

if skillName then
	skillName.Size = UDim2.fromOffset(380, 22)
	skillName.Position = UDim2.new(1, -24, 1, -128)
end

-- botão do Golpe Final (R), à esquerda da Skill
local ultButton = find("UltimateButton") :: TextButton?
if not ultButton then
	local b = button("UltimateButton", "R", C.orange, UDim2.fromOffset(84, 84), gui)
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = UDim2.new(1, -132, 1, -30)
	;(b:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0.5, 0)
	;(b:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint).MaxTextSize = 36
	local f = Instance.new("Frame")
	f.Name = "Cooldown"
	f.AnchorPoint = Vector2.new(0, 1)
	f.Position = UDim2.fromScale(0, 1)
	f.Size = UDim2.fromScale(1, 0)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 0.45
	f.ZIndex = 3
	corner(f, 38)
	f.Parent = b
	ultButton = b
end
local ult = ultButton :: TextButton
local ultShade = ult:FindFirstChild("Cooldown") :: Frame?

-- barra de energia = botão do Despertar (Q)
local awakenButton = find("AwakenButton") :: TextButton?
if not awakenButton then
	local b = Instance.new("TextButton")
	b.Name = "AwakenButton"
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = UDim2.new(1, -24, 1, -158)
	b.Size = UDim2.fromOffset(260, 26)
	b.BackgroundColor3 = C.panel
	b.AutoButtonColor = false
	b.Text = ""
	corner(b, 13)
	stroke(b, C.stroke, 3)
	b.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
	corner(fill, 13)
	gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	fill.Parent = b
	local t = label({ Name = "Text", Size = UDim2.new(1, 0, 1, -6), Position = UDim2.fromOffset(0, 3), Text = "ENERGIA", Font = FONT, ZIndex = 3, Parent = b })
	maxText(t, 18)
	awakenButton = b
end
local awaken = awakenButton :: TextButton
local energyFill = awaken:FindFirstChild("Fill") :: Frame
local energyText = awaken:FindFirstChild("Text") :: TextLabel

-- contador de combo (direita, meio da tela)
local comboLabel = find("ComboLabel") :: TextLabel?
local comboSub: TextLabel
if not comboLabel then
	local f = Instance.new("Frame")
	f.Name = "ComboFrame"
	f.AnchorPoint = Vector2.new(1, 0.5)
	f.Position = UDim2.new(1, -36, 0.42, 0)
	f.Size = UDim2.fromOffset(240, 120)
	f.BackgroundTransparency = 1
	f.Rotation = -6
	f.Parent = gui
	comboLabel = label({ Name = "ComboLabel", Size = UDim2.new(1, 0, 0, 78), Text = "", TextXAlignment = Enum.TextXAlignment.Right, Parent = f })
	comboSub = label({ Name = "ComboSub", Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 0, 30), Text = "", TextXAlignment = Enum.TextXAlignment.Right, Parent = f })
	local st = Instance.new("UIStroke")
	st.Thickness = 4
	st.Color = C.stroke
	st.Parent = comboLabel
else
	comboSub = (comboLabel.Parent and comboLabel.Parent:FindFirstChild("ComboSub") or label({ Name = "ComboSub", Text = "", Parent = comboLabel })) :: TextLabel
end
local combo = comboLabel :: TextLabel

-- flash de tela e borda colorida do Despertar
local flash = Instance.new("Frame")
flash.Name = "Flash"
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.ZIndex = 50
flash.Parent = gui
local vignette = Instance.new("Frame")
vignette.Name = "AwakenVignette"
vignette.Size = UDim2.fromScale(1, 1)
vignette.BackgroundTransparency = 1
vignette.Visible = false
vignette.ZIndex = 0
vignette.Parent = gui
for i, spec in ipairs({ { UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0), 90 }, { UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0.78), -90 },
	{ UDim2.new(0.14, 0, 1, 0), UDim2.fromScale(0, 0), 0 }, { UDim2.new(0.14, 0, 1, 0), UDim2.fromScale(0.86, 0), 180 } }) do
	local edge = Instance.new("Frame")
	edge.Name = "Edge" .. i
	edge.Size = spec[1]
	edge.Position = spec[2]
	edge.BorderSizePixel = 0
	edge.BackgroundColor3 = Color3.new(1, 1, 1)
	edge.ZIndex = 0
	local g = Instance.new("UIGradient")
	g.Rotation = spec[3]
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = edge
	edge.Parent = vignette
end

-- aviso no topo
local notifyLabel = find("NotifyLabel") :: TextLabel?
if not notifyLabel then
	notifyLabel = label({ Name = "NotifyLabel", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 18), Size = UDim2.fromOffset(620, 34),
		Text = "", TextTransparency = 1, TextStrokeTransparency = 1, Parent = gui })
end

-- resultado do Gacha (centro)
local gachaFrame = find("GachaFrame") :: Frame?
if not gachaFrame then
	local f = Instance.new("Frame")
	f.Name = "GachaFrame"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.42)
	f.Size = UDim2.fromOffset(420, 170)
	f.BackgroundColor3 = C.panel
	f.Visible = false
	corner(f, 18)
	stroke(f, C.stroke, 4)
	f.Parent = gui
	label({ Name = "Title", Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 26), Font = FONT_BODY, TextColor3 = C.muted, Text = "DESPERTANDO PODER...", Parent = f })
	label({ Name = "ResultLabel", Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 0, 62), Text = "", Parent = f })
	label({ Name = "RarityLabel", Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 0, 26), Text = "", Parent = f })
	label({ Name = "InfoLabel", Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 20), Font = FONT_BODY, TextColor3 = C.muted, Text = "", Parent = f })
	gachaFrame = f
end
local gacha = gachaFrame :: Frame

-- painel de ilhas (centro)
local islandsFrame = find("IslandsFrame") :: Frame?
if not islandsFrame then
	local f = Instance.new("Frame")
	f.Name = "IslandsFrame"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.45)
	f.Size = UDim2.fromOffset(460, 330)
	f.BackgroundColor3 = C.panel
	f.Visible = false
	corner(f, 18)
	stroke(f, C.stroke, 4)
	f.Parent = gui
	label({ Name = "Title", Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 34), Text = "ILHAS", Parent = f })
	local list = Instance.new("Frame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(16, 54)
	list.Size = UDim2.new(1, -32, 1, -70)
	list.BackgroundTransparency = 1
	list.Parent = f
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local close = button("Close", "X", C.red, UDim2.fromOffset(40, 40), f)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, 10, 0, -10)
	islandsFrame = f
end
local islandsPanel = islandsFrame :: Frame

--------------------------------------------------------------------------------
-- AVISOS
--------------------------------------------------------------------------------
local notifySerial = 0
local function notify(text: string, color: Color3?)
	notifySerial += 1
	local serial = notifySerial
	local l = notifyLabel :: TextLabel
	l.Text = text
	l.TextColor3 = color or C.text
	l.TextTransparency = 0
	l.TextStrokeTransparency = 0
	pop(l, 0.2)
	task.delay(2.6, function()
		if serial == notifySerial then
			tween(l, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
end
Notify.OnClientEvent:Connect(function(text: any, color: any)
	if type(text) == "string" then
		notify(text, typeof(color) == "Color3" and color or nil)
	end
end)

--------------------------------------------------------------------------------
-- SONS (locais)
--------------------------------------------------------------------------------
local soundCache: { [string]: Sound } = {}
local function playSound(name: string, volume: number?)
	local id = (GameConfig.Sounds :: any)[name]
	if type(id) ~= "string" then
		return
	end
	local s = soundCache[name]
	if not s then
		local n = Instance.new("Sound")
		n.Name = "Sfx_" .. name
		n.SoundId = id
		n.Parent = SoundService
		soundCache[name] = n
		s = n
	end
	s.Volume = volume or 0.5
	SoundService:PlayLocalSound(s)
end

--------------------------------------------------------------------------------
-- TREMOR DE CÂMERA (Humanoid.CameraOffset: não briga com a câmera padrão)
--------------------------------------------------------------------------------
local shakeUntil, shakePower = 0, 0
local function shake(power: number, duration: number)
	shakePower = math.max(shakePower, power)
	shakeUntil = math.max(shakeUntil, os.clock() + duration)
end
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if os.clock() < shakeUntil then
		local p = shakePower
		hum.CameraOffset = Vector3.new((math.random() - 0.5) * p, (math.random() - 0.5) * p, (math.random() - 0.5) * p * 0.5)
	elseif shakePower > 0 then
		shakePower = 0
		hum.CameraOffset = Vector3.zero
	end
end)

--------------------------------------------------------------------------------
-- NÚMEROS DE DANO FLUTUANTES
--------------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "LocalFx"
fxFolder.Parent = workspace

local function anchorPart(pos: Vector3, life: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	p.Parent = fxFolder
	Debris:AddItem(p, life)
	return p
end

-- kind: "hit" | "skill" | "ult" (ou true/false da versão antiga); crit: golpe crítico sorteado pelo servidor
local DMG_STYLE = {
	hit = { prefix = "", color = Color3.fromRGB(255, 255, 255), w = 110, h = 40 },
	skill = { prefix = "✦ ", color = Color3.fromRGB(255, 220, 80), w = 170, h = 60 },
	ult = { prefix = "☄ ", color = Color3.fromRGB(120, 240, 255), w = 230, h = 78 },
}
DamageIndicator.OnClientEvent:Connect(function(pos: any, amount: any, kind: any, crit: any)
	if typeof(pos) ~= "Vector3" or type(amount) ~= "number" then
		return
	end
	if kind == true then
		kind = "skill"
	end
	local style = DMG_STYLE[kind :: any] or DMG_STYLE.hit
	local isCrit = crit == true
	local big = style ~= DMG_STYLE.hit or isCrit
	local anchor = anchorPart(pos + Vector3.new((math.random() - 0.5) * 3, math.random() * 1.5, (math.random() - 0.5) * 3), 1.2)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(style.w * (isCrit and 1.25 or 1), style.h * (isCrit and 1.35 or 1))
	bb.AlwaysOnTop = true
	bb.Adornee = anchor
	bb.Parent = anchor
	local t = label({ Size = UDim2.fromScale(1, isCrit and 0.72 or 1), Position = UDim2.fromScale(0, isCrit and 0.28 or 0),
		Text = style.prefix .. NumberFormat.short(amount) .. (isCrit and "!" or ""),
		TextColor3 = isCrit and Color3.fromRGB(255, 70, 50) or style.color, Parent = bb })
	if isCrit then
		local tag = label({ Size = UDim2.fromScale(1, 0.32), Text = "CRÍTICO", TextColor3 = Color3.fromRGB(255, 220, 80), Parent = bb })
		task.delay(0.55, function()
			tween(tag, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end)
		playSound("Crit", 0.5)
		shake(0.45, 0.1)
	end
	local sc = Instance.new("UIScale")
	sc.Scale = big and 1.9 or 1.4
	sc.Parent = t
	tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(bb, 0.9, { StudsOffset = Vector3.new(0, 3, 0) })
	task.delay(0.55, function()
		tween(t, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
end)

--------------------------------------------------------------------------------
-- EFEITOS (PowerEffect: Hit, Skill, EnemyDown, Spin, Rebirth)
--------------------------------------------------------------------------------
local function burst(pos: Vector3, color: Color3, count: number, speed: number)
	local p = anchorPart(pos, 2)
	local att = Instance.new("Attachment")
	att.Parent = p
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.3, 0.6)
	e.Speed = NumberRange.new(speed * 0.6, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = att
	e:Emit(count)
end

local function shockwave(pos: Vector3, color: Color3, radius: number, time: number)
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.CFrame = CFrame.new(pos - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = fxFolder
	tween(ring, time, { Size = Vector3.new(0.2, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(ring, time + 0.1)
	local sphere = Instance.new("Part")
	sphere.Anchored = true
	sphere.CanCollide = false
	sphere.CanQuery = false
	sphere.CanTouch = false
	sphere.Shape = Enum.PartType.Ball
	sphere.Material = Enum.Material.ForceField
	sphere.Color = color
	sphere.Transparency = 0
	sphere.Size = Vector3.new(2, 2, 2)
	sphere.CFrame = CFrame.new(pos)
	sphere.Parent = fxFolder
	tween(sphere, time * 0.8, { Size = Vector3.new(radius * 2, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(sphere, time)
end

local function pillar(pos: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.1
	p.Size = Vector3.new(80, 1, 1)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 38, 0)) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = fxFolder
	tween(p, 0.25, { Size = Vector3.new(80, 10, 10) }, Enum.EasingStyle.Back)
	task.delay(0.5, function()
		tween(p, 0.6, { Size = Vector3.new(80, 0.2, 0.2), Transparency = 1 })
	end)
	Debris:AddItem(p, 1.4)
end

local function fxPart(shape: Enum.PartType, material: Enum.Material, color: Color3, size: Vector3, cf: CFrame, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = shape
	p.Material = material
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Transparency = transparency
	p.Parent = fxFolder
	return p
end

local function screenFlash(color: Color3, strength: number)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1 - strength
	tween(flash, 0.45, { BackgroundTransparency = 1 })
end

-- Cut-in de anime: faixa inclinada atravessando a tela com o nome do golpe e linhas de velocidade
local function cutIn(title: string, subtitle: string, color: Color3)
	local band = Instance.new("Frame")
	band.Name = "CutIn"
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(-0.6, 0.5)
	band.Size = UDim2.new(1.4, 0, 0, 150)
	band.Rotation = -5
	band.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.55)
	band.BorderSizePixel = 0
	band.ZIndex = 40
	band.ClipsDescendants = true
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(color:Lerp(Color3.new(0, 0, 0), 0.7), color)
	g.Rotation = 0
	g.Parent = band
	for i = 1, 16 do
		local line = Instance.new("Frame")
		line.Name = "SpeedLine"
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BackgroundTransparency = 0.25 + math.random() * 0.5
		line.BorderSizePixel = 0
		line.Size = UDim2.new(0.12 + math.random() * 0.25, 0, 0, math.random(2, 5))
		line.Position = UDim2.fromScale(math.random(), (i - 0.5) / 16)
		line.ZIndex = 41
		line.Parent = band
		tween(line, 0.9, { Position = UDim2.fromScale(-0.5, line.Position.Y.Scale) }, Enum.EasingStyle.Linear)
	end
	local edgeTop = Instance.new("Frame")
	edgeTop.Size = UDim2.new(1, 0, 0, 6)
	edgeTop.BackgroundColor3 = Color3.new(1, 1, 1)
	edgeTop.BorderSizePixel = 0
	edgeTop.ZIndex = 42
	edgeTop.Parent = band
	local edgeBottom = edgeTop:Clone()
	edgeBottom.Position = UDim2.new(0, 0, 1, -6)
	edgeBottom.Parent = band
	local t = label({ Name = "Title", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.new(0.55, 0, 0, 84),
		Text = title, TextColor3 = Color3.new(1, 1, 1), ZIndex = 43, Parent = band })
	local ts = Instance.new("UIStroke")
	ts.Thickness = 5
	ts.Color = color:Lerp(Color3.new(0, 0, 0), 0.6)
	ts.Parent = t
	label({ Name = "Subtitle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.82), Size = UDim2.new(0.5, 0, 0, 30),
		Text = subtitle, TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.6), Font = FONT_BODY, ZIndex = 43, Parent = band })
	band.Parent = gui
	tween(band, 0.18, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Quart)
	task.delay(0.95, function()
		tween(band, 0.22, { Position = UDim2.fromScale(1.6, 0.5) }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	end)
	Debris:AddItem(band, 1.3)
end

-- Golpe final: esfera carregando, raio (núcleo + casca), anéis ao longo do raio e explosão na ponta
local function ultimateBeam(origin: Vector3, dir: Vector3, power: GameConfig.Power)
	local start = origin + dir * 3 + Vector3.new(0, 0.5, 0)
	local orb = fxPart(Enum.PartType.Ball, Enum.Material.Neon, power.SecondaryColor, Vector3.new(0.5, 0.5, 0.5), CFrame.new(start), 0)
	tween(orb, 0.25, { Size = Vector3.new(5, 5, 5) }, Enum.EasingStyle.Back)
	Debris:AddItem(orb, 1.2)
	task.delay(0.25, function()
		local L, W = power.UltimateLength, power.UltimateWidth
		local mid = start + dir * (L / 2)
		local axis = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0) -- eixo X do cilindro na direção do raio
		local core = fxPart(Enum.PartType.Cylinder, Enum.Material.Neon, power.SecondaryColor, Vector3.new(L, W * 0.2, W * 0.2), axis, 0)
		local shell = fxPart(Enum.PartType.Cylinder, Enum.Material.ForceField, power.AuraColor, Vector3.new(L, W * 0.3, W * 0.3), axis, 0)
		local glow = fxPart(Enum.PartType.Cylinder, Enum.Material.Neon, power.AuraColor, Vector3.new(L, W * 0.55, W * 0.55), axis, 0.6)
		tween(core, 0.12, { Size = Vector3.new(L, W * 0.45, W * 0.45) }, Enum.EasingStyle.Back)
		tween(shell, 0.12, { Size = Vector3.new(L, W, W) }, Enum.EasingStyle.Back)
		for i = 1, math.floor(L / 12) do
			local ringCf = CFrame.lookAt(start + dir * (i * 12), start + dir * (i * 12 + 1)) * CFrame.Angles(0, math.rad(90), 0)
			local ring = fxPart(Enum.PartType.Cylinder, Enum.Material.Neon, power.AuraColor, Vector3.new(0.4, W * 0.6, W * 0.6), ringCf, 0.2)
			tween(ring, 0.5, { Size = Vector3.new(0.2, W * 1.8, W * 1.8), Transparency = 1 })
			Debris:AddItem(ring, 0.55)
		end
		local tip = start + dir * L
		shockwave(tip, power.AuraColor, W * 1.6, 0.6)
		burst(tip, power.SecondaryColor, 50, 50)
		burst(start, power.AuraColor, 30, 35)
		tween(orb, 0.5, { Size = Vector3.new(9, 9, 9), Transparency = 1 })
		task.delay(0.45, function()
			for _, p in ipairs({ core, shell, glow }) do
				tween(p, 0.35, { Size = Vector3.new(L, 0.1, 0.1), Transparency = 1 })
			end
		end)
		for _, p in ipairs({ core, shell, glow }) do
			Debris:AddItem(p, 0.9)
		end
	end)
end

-- tinta de tela local no Despertar (ColorCorrection na câmera só afeta este jogador)
local awakenGrade = Instance.new("ColorCorrectionEffect")
awakenGrade.Name = "AwakenGrade"
awakenGrade.Enabled = false
awakenGrade.Parent = camera

PowerEffect.OnClientEvent:Connect(function(who: any, powerId: any, kind: any, pos: any, extra: any)
	local mine = who == player
	local power = type(powerId) == "string" and GameConfig.getPower(powerId) or nil
	local color = power and power.AuraColor or Color3.fromRGB(255, 255, 255)
	if kind == "Hit" and typeof(pos) == "Vector3" then
		burst(pos, Color3.fromRGB(255, 240, 200), 8, 18)
		if mine then
			playSound("Hit", 0.4)
			shake(0.25, 0.08)
		end
	elseif kind == "Skill" and typeof(pos) == "Vector3" and power then
		shockwave(pos, color, power.SkillRadius, 0.55)
		burst(pos, color, 40, 40)
		if mine then
			playSound("Skill", 0.7)
			shake(0.9, 0.3)
			notify(power.SkillName .. "!", color)
		end
	elseif kind == "EnemyDown" and typeof(pos) == "Vector3" then
		burst(pos, Color3.fromRGB(255, 210, 80), 30, 30)
	elseif kind == "Rebirth" and typeof(pos) == "Vector3" then
		pillar(pos, C.rebirth)
		if mine then
			playSound("Rebirth", 0.8)
			shake(1.2, 0.5)
		end
	elseif kind == "Spin" and mine then
		playSound("Spin", 0.6)
	elseif kind == "Ultimate" and typeof(pos) == "Vector3" and typeof(extra) == "Vector3" and power then
		ultimateBeam(pos, extra, power)
		if mine then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + extra)
			end
			cutIn(power.UltimateName, power.Name, color)
			playSound("Ultimate", 0.9)
			task.delay(0.25, function()
				screenFlash(power.SecondaryColor, 0.55)
				shake(1.6, 0.55)
			end)
		end
	elseif kind == "Awaken" and typeof(pos) == "Vector3" and power then
		pillar(pos, color)
		shockwave(pos, color, 30, 0.8)
		burst(pos, power.SecondaryColor, 60, 45)
		if mine then
			cutIn("DESPERTAR!", power.Name .. "  ·  dano x" .. GameConfig.Awakening.DamageMultiplier, color)
			screenFlash(Color3.new(1, 1, 1), 0.8)
			playSound("Awaken", 0.9)
			shake(1.4, 0.6)
		end
	elseif kind == "BossSlam" and typeof(pos) == "Vector3" and typeof(extra) == "Vector3" then
		local radius, force = extra.X, extra.Y
		shockwave(pos + Vector3.new(0, 2.5, 0), Color3.fromRGB(255, 60, 40), radius, 0.5)
		burst(pos + Vector3.new(0, 1, 0), Color3.fromRGB(255, 120, 60), 60, 60)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local away = root.Position - pos
			local flat = Vector3.new(away.X, 0, away.Z)
			if flat.Magnitude <= radius then
				-- o empurrão é aplicado aqui: o cliente é dono da física do próprio personagem
				local d = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(1, 0, 0)
				root.AssemblyLinearVelocity = d * force + Vector3.new(0, 45, 0)
				shake(1.5, 0.4)
				screenFlash(Color3.fromRGB(255, 60, 40), 0.35)
			elseif flat.Magnitude <= radius * 2.5 then
				shake(0.6, 0.25)
			end
		end
	elseif kind == "BossRage" and typeof(pos) == "Vector3" then
		pillar(pos, Color3.fromRGB(255, 40, 30))
		shockwave(pos, Color3.fromRGB(255, 40, 30), 40, 0.9)
		shake(1, 0.5)
	end
end)

--------------------------------------------------------------------------------
-- ATUALIZAÇÃO DA HUD (lê os Attributes do Player, que o servidor mantém)
--------------------------------------------------------------------------------
local function attr(name: string, default: any): any
	local v = player:GetAttribute(name)
	if v == nil then
		return default
	end
	return v
end

local function unlocked(islandId: string): boolean
	local list = string.split(attr("UnlockedIslands", "") :: string, ",")
	return table.find(list, islandId) ~= nil
end

local lastKi = 0
local function floatGain(target: GuiObject, text: string, color: Color3)
	local l = label({ AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(140, 26), Text = text, TextColor3 = color, ZIndex = 10,
		Position = UDim2.fromOffset(target.AbsolutePosition.X + target.AbsoluteSize.X - 20, target.AbsolutePosition.Y + 6), Parent = gui })
	tween(l, 0.8, { Position = l.Position - UDim2.fromOffset(0, 40), TextTransparency = 1, TextStrokeTransparency = 1 })
	Debris:AddItem(l, 0.9)
end

local islandRows: { [string]: TextButton } = {}

local function refreshIslands()
	local list = islandsPanel:FindFirstChild("List")
	if not list then
		return
	end
	local rebirths = attr("Rebirths", 0) :: number
	for _, island in ipairs(GameConfig.Islands) do
		local b = islandRows[island.Id]
		if not b then
			b = button("Island_" .. island.Id, "", C.gray, UDim2.new(1, 0, 0, 54), list)
			b.LayoutOrder = island.Order
			b.TextXAlignment = Enum.TextXAlignment.Left
			islandRows[island.Id] = b
			b.Activated:Connect(function()
				if unlocked(island.Id) then
					TeleportRequest:FireServer(island.Id)
					islandsPanel.Visible = false
				else
					local res = UnlockIsland:InvokeServer(island.Id)
					if type(res) == "table" then
						notify(tostring(res.message), res.ok and C.green or C.red)
					end
				end
			end)
		end
		local bb = b :: TextButton
		if unlocked(island.Id) then
			bb.Text = string.format("%s  ·  Viajar  (Ki x%s)", island.Name, tostring(island.KiMultiplier))
			bb.BackgroundColor3 = C.green
		elseif rebirths >= island.RebirthsRequired then
			bb.Text = string.format("%s  ·  Liberar por ¥%s", island.Name, NumberFormat.short(island.YenCost))
			bb.BackgroundColor3 = C.orange
		else
			bb.Text = string.format("%s  ·  🔒 %d Rebirth(s)", island.Name, island.RebirthsRequired)
			bb.BackgroundColor3 = C.gray
		end
	end
end

local lastCombo = 0
local function refreshCombo()
	local n = attr("Combo", 0) :: number
	if n >= 2 then
		local bonus = math.min(n * GameConfig.Combat.ComboBonusPerHit, GameConfig.Combat.ComboMaxBonus)
		combo.Text = tostring(n) .. " HITS"
		combo.TextColor3 = n >= 20 and Color3.fromRGB(255, 70, 200) or n >= 10 and Color3.fromRGB(255, 120, 40) or Color3.fromRGB(255, 230, 90)
		comboSub.Text = string.format("COMBO  +%d%% dano", math.floor(bonus * 100 + 0.5))
		combo.TextTransparency = 0
		comboSub.TextTransparency = 0
		if n > lastCombo then
			pop(combo, n % 10 == 0 and 0.6 or 0.25)
		end
	elseif lastCombo >= 2 then
		tween(combo, 0.3, { TextTransparency = 1 })
		tween(comboSub, 0.3, { TextTransparency = 1 })
	end
	lastCombo = n
end
player:GetAttributeChangedSignal("Combo"):Connect(refreshCombo)
combo.Text = ""
comboSub.Text = ""

local function refreshAwaken()
	local awakened = attr("Awakened", false) == true
	local power = GameConfig.getPower(attr("EquippedPower", GameConfig.DefaultPowerId) :: string)
	local color = power and power.AuraColor or C.orange
	vignette.Visible = awakened
	for _, edgeFrame in ipairs(vignette:GetChildren()) do
		if edgeFrame:IsA("Frame") then
			edgeFrame.BackgroundColor3 = color
		end
	end
	awakenGrade.Enabled = awakened
	awakenGrade.TintColor = Color3.new(1, 1, 1):Lerp(color, 0.25)
	awakenGrade.Saturation = 0.35
	awakenGrade.Contrast = 0.15
end
player:GetAttributeChangedSignal("Awakened"):Connect(refreshAwaken)

local function refresh()
	local ki = attr("Ki", 0) :: number
	local yen = attr("Yen", 0) :: number
	local rebirths = attr("Rebirths", 0) :: number
	local power = GameConfig.getPower(attr("EquippedPower", GameConfig.DefaultPowerId) :: string)
	kiLabel.Text = NumberFormat.short(ki) .. " Ki"
	yenLabel.Text = "¥ " .. NumberFormat.short(yen)
	rebirthLabel.Text = NumberFormat.short(rebirths) .. " Rebirth" .. (rebirths == 1 and "" or "s") .. "  ·  x" .. tostring(GameConfig.getRebirthMultiplier(rebirths))
	if power then
		powerLabel.Text = power.Name
		powerLabel.TextColor3 = power.AuraColor
		local rarity = GameConfig.Rarities[power.Rarity]
		local badge = powerLabel.Parent and powerLabel.Parent:FindFirstChildOfClass("Frame")
		if badge and rarity then
			badge.BackgroundColor3 = rarity.Color
		end
		;(skillName :: TextLabel).Text = "E  " .. power.SkillName .. "     R  " .. power.UltimateName
	end
	local cost = GameConfig.getRebirthCost(rebirths)
	local frac = math.clamp(ki / cost, 0, 1)
	rebirthFill.Size = UDim2.fromScale(frac, 1)
	rebirthBarText.Text = string.format("Rebirth: %s / %s Ki", NumberFormat.short(ki), NumberFormat.short(cost))
	rebirthButton.BackgroundColor3 = frac >= 1 and C.rebirth or C.gray
	autoTrainButton.BackgroundColor3 = attr("AutoTrain", false) and C.green or C.gray
	autoFarmButton.BackgroundColor3 = attr("AutoFarm", false) and C.green or C.gray
	if ki > lastKi and player:GetAttribute("DataLoaded") then
		floatGain(kiLabel, "+" .. NumberFormat.short(ki - lastKi), C.ki)
	end
	lastKi = ki
	refreshIslands()
end

for _, name in ipairs({ "Ki", "Yen", "Rebirths", "EquippedPower", "UnlockedIslands", "AutoTrain", "AutoFarm", "DataLoaded" }) do
	player:GetAttributeChangedSignal(name):Connect(refresh)
end
lastKi = attr("Ki", 0)
refresh()

--------------------------------------------------------------------------------
-- RECARGA DA SKILL
--------------------------------------------------------------------------------
RunService.RenderStepped:Connect(function()
	local readyAt = attr("SkillReadyAt", 0) :: number
	local power = GameConfig.getPower(attr("EquippedPower", GameConfig.DefaultPowerId) :: string)
	local left = readyAt - workspace:GetServerTimeNow()
	local total = power and power.SkillCooldown or 1
	local frac = math.clamp(left / total, 0, 1)
	;(skillShade :: Frame).Size = UDim2.fromScale(1, frac)
	skill.Text = left > 0 and string.format("%.1f", left) or "E"
	-- golpe final
	local now = workspace:GetServerTimeNow()
	local ultLeft = (attr("UltimateReadyAt", 0) :: number) - now
	local ultTotal = (power and power.UltimateCooldown or 1) * (attr("Awakened", false) and GameConfig.Awakening.UltimateCooldownMultiplier or 1)
	if ultShade then
		ultShade.Size = UDim2.fromScale(1, math.clamp(ultLeft / ultTotal, 0, 1))
	end
	ult.Text = ultLeft > 0 and string.format("%d", math.ceil(ultLeft)) or "R"
	-- energia / despertar
	local color = power and power.AuraColor or C.orange
	if attr("Awakened", false) == true then
		local remain = math.max(0, (attr("AwakenedUntil", 0) :: number) - now)
		energyFill.Size = UDim2.fromScale(math.clamp(remain / GameConfig.Awakening.Duration, 0, 1), 1)
		energyFill.BackgroundColor3 = color
		energyText.Text = string.format("DESPERTO  %ds", math.ceil(remain))
	else
		local e = attr("Energy", 0) :: number
		local full = e >= GameConfig.Awakening.MaxEnergy
		energyFill.Size = UDim2.fromScale(math.clamp(e / GameConfig.Awakening.MaxEnergy, 0, 1), 1)
		local pulse = full and (0.5 + 0.5 * math.sin(os.clock() * 8)) or 0
		energyFill.BackgroundColor3 = Color3.fromRGB(255, 200, 60):Lerp(Color3.new(1, 1, 1), pulse * 0.6)
		energyText.Text = full and "DESPERTAR!  [Q]" or string.format("ENERGIA  %d%%", math.floor(e / GameConfig.Awakening.MaxEnergy * 100))
	end
end)

--------------------------------------------------------------------------------
-- ENTRADA: clique = golpe, E/F = Skill
--------------------------------------------------------------------------------
local enemiesFolder = workspace:WaitForChild("Enemies", 10)

local function enemyFrom(inst: Instance?): Model?
	while inst and inst ~= workspace do
		if inst:IsA("Model") and inst.Parent == enemiesFolder then
			return inst
		end
		inst = inst.Parent
	end
	return nil
end

local function myRoot(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function nearestEnemy(range: number): Model?
	local root = myRoot()
	if not root or not enemiesFolder then
		return nil
	end
	local best, bestDist = nil, range
	for _, m in ipairs(enemiesFolder:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("Alive") ~= false and m.PrimaryPart then
			local d = (m.PrimaryPart.Position - root.Position).Magnitude
			if d < bestDist then
				best, bestDist = m, d
			end
		end
	end
	return best
end

local function attackAt(screenPos: Vector2)
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { fxFolder }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	local target = enemyFrom(hit and hit.Instance) or nearestEnemy(GameConfig.Combat.AttackRange + 4)
	if target then
		AttackRequest:FireServer(target)
	end
end

local function useUltimate()
	if workspace:GetServerTimeNow() < (attr("UltimateReadyAt", 0) :: number) then
		pop(ult, 0.08)
		return
	end
	local look = camera.CFrame.LookVector
	UltimateRequest:FireServer(Vector3.new(look.X, 0, look.Z))
	pop(ult, 0.3)
end

local function useAwaken()
	if attr("Awakened", false) == true or (attr("Energy", 0) :: number) < GameConfig.Awakening.MaxEnergy then
		pop(awaken, 0.05)
		return
	end
	AwakenRequest:FireServer()
	pop(awaken, 0.3)
end

local function useSkill()
	local readyAt = attr("SkillReadyAt", 0) :: number
	if workspace:GetServerTimeNow() < readyAt then
		pop(skill, 0.08)
		return
	end
	SkillRequest:FireServer()
	pop(skill, 0.25)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		attackAt(Vector2.new(input.Position.X, input.Position.Y))
	elseif input.KeyCode == GameConfig.Combat.SkillKey or input.KeyCode == GameConfig.Combat.SkillAltKey then
		useSkill()
	elseif input.KeyCode == GameConfig.Combat.UltimateKey then
		useUltimate()
	elseif input.KeyCode == GameConfig.Combat.AwakenKey then
		useAwaken()
	end
end)

--------------------------------------------------------------------------------
-- BOTÕES
--------------------------------------------------------------------------------
trainButton.Activated:Connect(function()
	TrainRequest:FireServer()
	pop(trainButton, 0.12)
	playSound("Train", 0.25)
end)

autoTrainButton.Activated:Connect(function()
	SetAutoTrain:FireServer(not attr("AutoTrain", false))
	pop(autoTrainButton)
end)

autoFarmButton.Activated:Connect(function()
	SetAutoFarm:FireServer(not attr("AutoFarm", false))
	pop(autoFarmButton)
end)

skill.Activated:Connect(useSkill)
ult.Activated:Connect(useUltimate)
awaken.Activated:Connect(useAwaken)

rebirthButton.Activated:Connect(function()
	local res = RequestRebirth:InvokeServer()
	if type(res) == "table" then
		notify(tostring(res.message), res.ok and C.rebirth or C.red)
	end
end)

islandsButton.Activated:Connect(function()
	islandsPanel.Visible = not islandsPanel.Visible
	if islandsPanel.Visible then
		refreshIslands()
		pop(islandsPanel, 0.08)
	end
end)
local closeIslands = islandsPanel:FindFirstChild("Close") :: TextButton?
if closeIslands then
	closeIslands.Activated:Connect(function()
		islandsPanel.Visible = false
	end)
end

-- Gacha: roleta passando pelos nomes e parando no resultado do servidor
local spinning = false
spinButton.Activated:Connect(function()
	if spinning then
		return
	end
	spinning = true
	local result: any = nil
	task.spawn(function()
		result = SpinGacha:InvokeServer()
	end)
	local resultLabel = gacha:FindFirstChild("ResultLabel") :: TextLabel
	local rarityLabel = gacha:FindFirstChild("RarityLabel") :: TextLabel
	local infoLabel = gacha:FindFirstChild("InfoLabel") :: TextLabel?
	gacha.Visible = true
	pop(gacha, 0.1)
	rarityLabel.Text = ""
	if infoLabel then
		infoLabel.Text = ""
	end
	-- roda os nomes por ~1,2 s (ou até o servidor responder, no máximo 5 s)
	local start = os.clock()
	local i = 0
	while os.clock() - start < 1.2 or (result == nil and os.clock() - start < 5) do
		i += 1
		local p = GameConfig.Powers[(i % #GameConfig.Powers) + 1]
		resultLabel.Text = p.Name
		resultLabel.TextColor3 = p.AuraColor
		task.wait(0.06 + (os.clock() - start) * 0.05)
	end
	if type(result) == "table" and result.ok then
		local power = GameConfig.getPower(result.powerId)
		local rarity = power and GameConfig.Rarities[power.Rarity]
		resultLabel.Text = tostring(result.name)
		resultLabel.TextColor3 = power and power.AuraColor or C.text
		rarityLabel.Text = string.upper(tostring(result.rarity)) .. (result.isNew and "  ·  NOVO!" or "")
		rarityLabel.TextColor3 = rarity and rarity.Color or C.text
		if infoLabel then
			infoLabel.Text = tostring(result.message)
		end
		pop(resultLabel, 0.35)
		if rarity and rarity.Order >= 3 then
			shake(0.6, 0.25)
		end
	else
		resultLabel.Text = "—"
		resultLabel.TextColor3 = C.muted
		rarityLabel.Text = type(result) == "table" and tostring(result.message) or "Sem resposta do servidor"
		rarityLabel.TextColor3 = C.red
	end
	task.wait(2.2)
	gacha.Visible = false
	spinning = false
end)

--------------------------------------------------------------------------------
-- AUTO-FARM: anda até o inimigo mais perto (o servidor é quem ataca quando está no alcance)
--------------------------------------------------------------------------------
local farmAcc = 0
RunService.Heartbeat:Connect(function(dt)
	farmAcc += dt
	if farmAcc < 0.3 then
		return
	end
	farmAcc = 0
	if attr("AutoFarm", false) ~= true then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = myRoot()
	local target = nearestEnemy(GameConfig.Combat.AutoFarmRange)
	if hum and root and target and target.PrimaryPart then
		local tpos = target.PrimaryPart.Position
		local away = root.Position - tpos
		local flat = Vector3.new(away.X, 0, away.Z)
		local stop = flat.Magnitude > 0.1 and flat.Unit * (GameConfig.Combat.AttackRange * 0.5) or Vector3.new(4, 0, 0)
		hum:MoveTo(tpos + stop)
	end
end)
