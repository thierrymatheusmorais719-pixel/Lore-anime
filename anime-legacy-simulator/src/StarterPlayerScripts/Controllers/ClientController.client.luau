--!strict
-- ClientController (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > ClientController
-- Entrada do jogador (clique = golpe, Z/C = golpes de combate, E/F = Skill, R = Golpe Final, Q = Despertar, Shift = correr) e todo o
-- "juice" visual LOCAL: raio do golpe final, cut-in de anime, flash, tinta de tela no Despertar, combo, críticos,
-- números de dano flutuantes, tremor de câmera, sons, efeitos de Skill/aura, roleta do Gacha e avisos.
-- O cliente só PEDE ações ao servidor; Ki, Ienes, dano e sorteios são decididos lá.
--
-- HUD: usa a ScreenGui "MainHUD" do StarterGui. Cada elemento é procurado pelo NOME (veja o guia da Parte 4);
-- o que não existir é criado aqui com um visual padrão. Assim o jogo funciona mesmo antes de você montar a UI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local Vfx = require(Modules:WaitForChild("Vfx"))
local VfxInfinito = require(Modules:WaitForChild("VfxInfinito"))
local VfxCeifa = require(Modules:WaitForChild("VfxCeifa"))
local VfxGuerra = require(Modules:WaitForChild("VfxGuerra"))
local Colosso = require(Modules:WaitForChild("Colosso"))
local ArtesClient = require(Modules:WaitForChild("ArtesClient"))
local BarraDeArtes = require(Modules:WaitForChild("BarraDeArtes"))
local PowerConfig = require(Modules:WaitForChild("PowerConfig"))
local CrewConfig = require(Modules:WaitForChild("CrewConfig"))
local VfxSocos = require(Modules:WaitForChild("VfxSocos"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local HeroPose = require(Modules:WaitForChild("HeroPose"))
local ImpactFrames = require(Modules:WaitForChild("ImpactFrames"))
local HandSign = require(Modules:WaitForChild("HandSign"))
local VoidTravel = require(Modules:WaitForChild("VoidTravel"))
local StatusBars = require(Modules:WaitForChild("StatusBars"))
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
local TechniqueRequest = remote("TechniqueRequest") :: RemoteEvent
local CrewRequest = Remotes:WaitForChild("CrewRequest") :: RemoteEvent
local SprintRequest = remote("SprintRequest") :: RemoteEvent

--------------------------------------------------------------------------------
-- ESTILO
--------------------------------------------------------------------------------
local Ui = require(Modules:WaitForChild("FantasyUi")) -- madeira, ouro e pedras: o mesmo estilo em todas as janelas
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local C = Ui.C
local FONT, FONT_BODY = Ui.FONT, Ui.BODY

local function tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local corner = Ui.corner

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

-- botão de pedra com moldura de ouro; `icon` vira um medalhão em cima
local function button(name: string, text: string, color: Color3, size: UDim2, parent: Instance, icon: string?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = size
	b.Text = text
	Ui.button(b, color, 7, 25, icon)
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

-- barras de vida e fôlego (canto superior esquerdo); em tela baixa elas encolhem
local bars = StatusBars.mount(gui)
local barScale = math.clamp(camera.ViewportSize.Y / 850, 0.6, 1)
do
	local s = Instance.new("UIScale")
	s.Scale = barScale
	s.Parent = bars.frame
end
local under = math.ceil(StatusBars.Height * barScale) + 8 -- o que vem embaixo das barras

-- painel de status (Ki e Yen)
local function statRow(parent: Instance, name: string, icon: string, color: Color3, order: number): TextLabel
	local row = Instance.new("Frame")
	row.Name = name .. "Row"
	row.Size = UDim2.new(1, 0, 0, 40)
	row.BackgroundColor3 = C.panel
	row.BackgroundTransparency = 0.08
	row.LayoutOrder = order
	corner(row, 6)
	Ui.gradient(row, Color3.new(1, 1, 1), Color3.fromRGB(150, 134, 126))
	Ui.gild(row, 2.5)
	row.Parent = parent
	Ui.medal(row, "Badge", icon, 40, color)
	Ui.gem(row, UDim2.fromScale(1, 0.5), 12, color)
	local value = label({ Name = name, Position = UDim2.fromOffset(50, 6), Size = UDim2.new(1, -62, 1, -12), Text = "0",
		TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
	maxText(value, 24)
	return value
end

local statsFrame = find("StatsFrame") :: Frame?
if not statsFrame then
	local f = Instance.new("Frame")
	f.Name = "StatsFrame"
	f.Position = UDim2.fromOffset(16, under)
	f.Size = UDim2.fromOffset(176, 88)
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

-- botão Menu e a janela dele: tudo o que não é usado a todo momento fica aqui dentro
local MENU_W, MENU_H = 442, 458
local menuButton = find("MenuButton") :: TextButton?
if not menuButton then
	local b = button("MenuButton", "Menu", C.blue, UDim2.fromOffset(112, 42), gui)
	b.Position = UDim2.fromOffset(16, under + 100)
	local on = Ui.gem(b, UDim2.new(1, 8, 0, -5), 13, C.green) -- aceso quando algum automático está ligado
	on.Name = "AutoOn"
	on.Visible = false
	menuButton = b
end
local menuFrame = Instance.new("Frame")
menuFrame.Name = "MenuFrame"
menuFrame.Position = UDim2.fromOffset(212, 34)
menuFrame.Size = UDim2.fromOffset(MENU_W, MENU_H)
menuFrame.Visible = false
menuFrame.ZIndex = 8
Ui.panel(menuFrame, C.blue)
menuFrame.Parent = gui
local menuScale = Instance.new("UIScale") -- em tela pequena a janela encolhe inteira
menuScale.Parent = menuFrame
Ui.ribbon(label({ Name = "Title", Text = "Menu", Parent = menuFrame }), 200)
local menuClose = button("CloseMenu", "X", C.red, UDim2.fromOffset(34, 32), menuFrame)
menuClose.Position = UDim2.new(1, -42, 0, 10)
menuClose.ZIndex = 6
local function menuSlot(name: string, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position, f.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	f.BackgroundTransparency = 1
	f.Parent = menuFrame
	return f
end
local rebirthLabel = (find("RebirthLabel") or statRow(menuSlot("RebirthSlot", 24, 50, 190, 40), "RebirthLabel", "↻", C.rebirth, 3)) :: TextLabel
local powerLabel = (find("PowerLabel") or statRow(menuSlot("PowerSlot", 236, 50, 182, 40), "PowerLabel", "✦", C.orange, 4)) :: TextLabel

-- barra de progresso do Rebirth (dentro do Menu)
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
	Ui.trough(bar, 6)
	bar.Parent = menuSlot("ProgressSlot", 24, 102, 394, 22)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = C.rebirth
	corner(fill, 6)
	Ui.gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 150))
	fill.Parent = bar
	rebirthFill = fill
	rebirthBarText = label({ Name = "Text", Size = UDim2.new(1, 0, 1, -4), Position = UDim2.fromOffset(0, 2), Font = FONT_BODY, ZIndex = 2, Parent = bar })
	rebirthBar = bar
end

-- Treinar fica sozinho embaixo, no centro; os outros botões ficam na janela do Menu
local menuGrid = menuSlot("ButtonsFrame", 24, 160, 394, 280)
local menuLayout = Instance.new("UIGridLayout")
menuLayout.CellSize = UDim2.fromOffset(124, 50)
menuLayout.CellPadding = UDim2.fromOffset(11, 26)
menuLayout.SortOrder = Enum.SortOrder.LayoutOrder
menuLayout.Parent = menuGrid
local function ensureButton(name: string, text: string, color: Color3, order: number, icon: string): TextButton
	local b = find(name) :: TextButton?
	if b then
		return b
	end
	local nb = button(name, text, color, UDim2.fromOffset(124, 50), menuGrid, icon)
	nb.LayoutOrder = order
	return nb
end
local trainButton = find("TrainButton") :: TextButton
if not trainButton then
	trainButton = button("TrainButton", "Treinar", C.blue, UDim2.fromOffset(150, 54), gui, "⚔️")
	trainButton.AnchorPoint = Vector2.new(0.5, 1)
	trainButton.Position = UDim2.new(0.5, 0, 1, -18)
end
local spinButton = ensureButton("SpinButton", "Girar ¥" .. NumberFormat.short(GameConfig.Gacha.SpinCost), C.orange, 1, "🔮")
local rebirthButton = ensureButton("RebirthButton", "Rebirth", C.rebirth, 2, "👑")
local islandsButton = ensureButton("IslandsButton", "Ilhas", C.green, 3, "🗺️")
local autoTrainButton = ensureButton("AutoTrainButton", "Auto-Treino", C.gray, 4, "🔥")
local autoFarmButton = ensureButton("AutoFarmButton", "Auto-Farm", C.gray, 5, "🏹")
local mapButton = ensureButton("MapButton", "Mapa", C.blue, 6, "🧭")
local boatButton = ensureButton("BoatButton", "Barcos", C.blue, 7, "⛵")
local pvpButton = ensureButton("PvpButton", "PvP: Não", C.gray, 8, "🗡️")
local statsButton = ensureButton("StatsButton", "Atributos", C.orange, 9, "💪")
local graphicsButton = ensureButton("GraphicsButton", "Gráficos", C.blue, 10, "✨")
local adminButton = ensureButton("AdminButton", "ADM", C.red, 11, "🛡️") -- só aparece para administradores
adminButton.Visible = false

-- os botões de luta ficam juntos num canto; no celular o grupo vai para o lado do botão de pular
local combat = Instance.new("Frame")
combat.Name = "CombatFrame"
combat.AnchorPoint = Vector2.new(1, 1)
combat.Position = UDim2.fromScale(1, 1)
combat.Size = UDim2.fromOffset(350, 240)
combat.BackgroundTransparency = 1
combat.Parent = gui
do
	local view = camera.ViewportSize
	local small = math.min(view.X, view.Y) <= 500
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		combat.Position = UDim2.new(1, if small then -92 else -168, 1, 0)
	end
	if small then
		local scale = Instance.new("UIScale")
		scale.Scale = 0.8
		scale.Parent = combat
	end
end

-- celular: um botão de soco (segure para continuar a sequência). No computador é só clicar
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local punchButton = find("PunchButton") :: TextButton?
if touch and not punchButton then
	local n = button("PunchButton", "👊", C.orange, UDim2.fromOffset(76, 76), combat)
	n.AnchorPoint = Vector2.new(1, 1)
	n.Position = UDim2.new(1, -24, 1, -22)
	;(n:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0.5, 0)
	punchButton = n
end

-- barra de energia = botão do Despertar (Q)
local awakenButton = find("AwakenButton") :: TextButton?
if not awakenButton then
	local b = Instance.new("TextButton")
	b.Name = "AwakenButton"
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = UDim2.new(1, -24, 1, if touch then -190 else -112)
	b.Size = UDim2.fromOffset(314, 22)
	b.AutoButtonColor = false
	b.Text = ""
	Ui.trough(b, 6)
	Ui.gem(b, UDim2.fromScale(0, 0.5), 18, C.yen)
	Ui.gem(b, UDim2.fromScale(1, 0.5), 18, C.yen)
	b.Parent = combat
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
	corner(fill, 6)
	Ui.gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(170, 150, 130))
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
	f.Position = UDim2.new(1, -36, if touch then 0.24 else 0.42, 0) -- no toque sobe, para não cobrir as artes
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
for i, spec in ipairs({ { UDim2.new(1, 0, 0.16, 0), UDim2.fromScale(0, 0), 90 }, { UDim2.new(1, 0, 0.16, 0), UDim2.fromScale(0, 0.84), -90 },
	{ UDim2.new(0.1, 0, 1, 0), UDim2.fromScale(0, 0), 0 }, { UDim2.new(0.1, 0, 1, 0), UDim2.fromScale(0.9, 0), 180 } }) do
	local edge = Instance.new("Frame")
	edge.Name = "Edge" .. i
	edge.Size = spec[1]
	edge.Position = spec[2]
	edge.BorderSizePixel = 0
	edge.BackgroundColor3 = Color3.new(1, 1, 1)
	edge.ZIndex = 0
	local g = Instance.new("UIGradient")
	g.Rotation = spec[3]
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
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
	f.Visible = false
	f.ZIndex = 12
	Ui.panel(f)
	f.Parent = gui
	Ui.ribbon(label({ Name = "Title", Text = "Despertando poder...", Parent = f }), 330)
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
	f.Visible = false
	Ui.panel(f)
	f.Parent = gui
	Ui.ribbon(label({ Name = "Title", Text = "Ilhas", Parent = f }), 240)
	local list = Instance.new("Frame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(24, 44)
	list.Size = UDim2.new(1, -48, 1, -64)
	list.BackgroundTransparency = 1
	list.Parent = f
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local close = button("Close", "X", C.red, UDim2.fromOffset(38, 38), f)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -18, 0, 16)
	close.ZIndex = 6
	islandsFrame = f
end
local islandsPanel = islandsFrame :: Frame

-- barra de chefe (topo): aparece perto de qualquer boss vivo; o Kraken é visto de longe
local bossBar = Instance.new("Frame")
bossBar.Name = "BossBar"
bossBar.AnchorPoint = Vector2.new(0.5, 0)
bossBar.Position = UDim2.new(0.5, 0, 0, 96)
bossBar.Size = UDim2.fromOffset(600, 24)
bossBar.Visible = false
Ui.trough(bossBar, 5)
bossBar.Parent = gui
local bossFill = Instance.new("Frame")
bossFill.Name = "Fill"
bossFill.Size = UDim2.fromScale(1, 1)
bossFill.BackgroundColor3 = Color3.fromRGB(196, 40, 44)
corner(bossFill, 5)
Ui.gradient(bossFill, Color3.new(1, 1, 1), Color3.fromRGB(130, 110, 110))
bossFill.Parent = bossBar
local bossName = label({ Name = "BossName", Position = UDim2.fromOffset(40, -34), Size = UDim2.new(1, -80, 0, 30), TextColor3 = Color3.fromRGB(255, 222, 140), Parent = bossBar })
local bossLife = label({ Name = "BossLife", Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 1, -6), Font = FONT_BODY, ZIndex = 5, Parent = bossBar })
for x = 0, 1 do
	local skull = Ui.medal(bossBar, "Skull" .. x, "💀", 46, C.red)
	skull.AnchorPoint = Vector2.new(0.5, 0.5)
	skull.Position = UDim2.fromScale(x, 0.5)
end
task.spawn(function()
	local folder = workspace:WaitForChild("Enemies")
	while true do
		task.wait(0.15)
		local eye = camera.CFrame.Position
		local best, bestDist = nil, math.huge
		for _, m in ipairs(folder:GetChildren()) do
			local root = if m:GetAttribute("IsBoss") == true and m:GetAttribute("Alive") == true and m:IsA("Model") then m.PrimaryPart else nil
			if root and m:GetAttribute("Risen") ~= 0 then -- Kraken no fundo do mar não conta
				local d = (root.Position - eye).Magnitude
				if d < (if m:GetAttribute("Risen") then 750 else 150) and d < bestDist then
					best, bestDist = m, d
				end
			end
		end
		bossBar.Visible = best ~= nil
		local config = if best then GameConfig.getEnemy(best:GetAttribute("EnemyId") :: any) else nil
		if best and config then
			local life = (best:GetAttribute("Life") or 1) :: number
			bossName.Text = config.Name
			bossFill.Size = UDim2.fromScale(life, 1)
			bossLife.Text = NumberFormat.short(life * config.MaxHealth) .. " / " .. NumberFormat.short(config.MaxHealth)
		end
	end
end)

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
local Audio = require(Modules:WaitForChild("Audio"))
local function playSound(name: string, volume: number?, pitch: number?)
	Audio.play(name, volume, pitch)
end
-- som do golpe de OUTRO jogador ou inimigo: vem de onde ele está
local function soundAt(name: string, pos: Vector3, volume: number?, pitch: number?)
	Audio.play(name, volume, pitch, pos)
end

--------------------------------------------------------------------------------
-- TREMOR DE CÂMERA (Humanoid.CameraOffset: não briga com a câmera padrão)
--------------------------------------------------------------------------------
local impactBus: any = nil -- ImpactFx, criado mais abaixo
local shakeUntil, shakePower = 0, 0
local cameraLift, liftNow = 0, 0 -- a câmera sobe junto com quem está dentro do Colosso
local function shakeScale(): number -- janela Gráficos > Tremor
	local v = player:GetAttribute("Shake")
	return if v == "Zero" then 0 elseif v == "Metade" then 0.5 else 1
end
local function shake(power: number, duration: number)
	power = math.min(power, 0.69) * shakeScale()
	shakePower = math.max(shakePower, power)
	shakeUntil = math.max(shakeUntil, os.clock() + duration)
end
CameraCine.Tremble = shake
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	liftNow += (cameraLift - liftNow) * 0.12
	if math.abs(cameraLift - liftNow) < 0.02 then
		liftNow = cameraLift
	end
	local knock = if impactBus then impactBus:offset() * shakeScale() else Vector3.zero
	local high = Vector3.new(0, liftNow, 0) + knock
	if os.clock() < shakeUntil then
		local p = shakePower
		hum.CameraOffset = high + Vector3.new((math.random() - 0.5) * p, (math.random() - 0.5) * p, (math.random() - 0.5) * p * 0.5)
	else
		shakePower = 0
		hum.CameraOffset = high
	end
end)

--------------------------------------------------------------------------------
-- NÚMEROS DE DANO FLUTUANTES
--------------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "LocalFx"
fxFolder.Parent = workspace

local DamageNumbers = require(Modules:WaitForChild("DamageNumbers"))
DamageNumbers.start(fxFolder)
local ImpactFx = require(Modules:WaitForChild("ImpactFx"))
local kit = Vfx.kit
local lastDust = -1
impactBus = ImpactFx.new({
	folder = fxFolder,
	sound = soundAt,
	tween = kit.tween,
	cut = kit.cutLine,
	ring = kit.ring,
	low = function(): boolean
		return player:GetAttribute("FxLow") == true
	end,
	freeze = function(time: number)
		if player.Character then
			HeroMoves.freeze(player.Character, time)
		end
	end,
	ground = function(pos: Vector3, color: Color3, size: number)
		if os.clock() - lastDust < 0.18 then
			return
		end
		lastDust = os.clock()
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { fxFolder, player.Character :: any, workspace:FindFirstChild("Enemies") :: any }
		params.RespectCanCollide = true
		local floor = workspace:Raycast(pos, Vector3.new(0, -9, 0), params)
		if floor and floor.Material ~= Enum.Material.Water then
			kit.groundRing(floor.Position, color, size * 2, 0.36, 0.26)
			kit.dust(floor.Position, size * 1.3, color)
		end
	end,
})
-- golpes recebidos: defesa, aparo, guarda quebrada e ferida
local TAKEN: { [string]: string } = { BlockHit = "Block", Parry = "Block", GuardBreak = "Heavy", Ferida = "Medium" }
PowerEffect.OnClientEvent:Connect(function(who: any, _: any, kind: any, pos: any)
	if who == player and typeof(pos) == "Vector3" and TAKEN[kind] then
		impactBus:hit({ pos = pos, received = true, target = player.Character, profile = TAKEN[kind], color = Color3.fromRGB(255, 94, 70) })
	end
end)
-- golpes que você acertou: o número e o impacto usam a cor do elemento
local ELEMENTS: { [string]: string } = { Fogo = "Fire", Gelo = "Ice", Raio = "Storm", Trovao = "Storm", fogo = "Fire", gelo = "Ice", veneno = "Poison" }
local TINTS = { Fire = Color3.fromRGB(255, 158, 82), Ice = Color3.fromRGB(102, 237, 255), Storm = Color3.fromRGB(223, 157, 255) }
DamageIndicator.OnClientEvent:Connect(function(pos: any, amount: any, kind: any, crit: any, target: any, center: any, tag: any)
	if typeof(pos) ~= "Vector3" or type(amount) ~= "number" or amount <= 0 then
		return
	end
	if kind == true then
		kind = "skill"
	elseif type(kind) ~= "string" then
		kind = "hit"
	end
	local at = if typeof(center) == "Vector3" then center else pos
	local char = player.Character
	local power = GameConfig.getPower(player:GetAttribute("EquippedPower") :: any)
	local element = if tag == "Fire" or tag == "Ice" or tag == "Storm" then tag else ELEMENTS[kind]
	local set = power and PowerConfig.kit(power.Id)
	if set and not element and kind ~= "hit" then
		element = ELEMENTS[set.Element]
	end
	local profile = if tag == "Heavy" or tag == "Rush" then tag elseif kind == "ult" then "Area" elseif crit or kind ~= "hit" then "Medium" else "Light"
	local tone = if kind == "hit" or not power then Color3.fromRGB(255, 207, 113) else power.AuraColor
	DamageNumbers.show(pos, amount, kind, crit == true, if kind == "hit" then nil else TINTS[element] or tone)
	impactBus:hit({ pos = at, profile = profile, element = element, target = target, normal = if char then char:GetPivot().Position - at else Vector3.yAxis, crit = crit, color = tone })
end)

--------------------------------------------------------------------------------
-- EFEITOS (PowerEffect: Hit, Skill, EnemyDown, Spin, Rebirth)
--------------------------------------------------------------------------------
Vfx.start(fxFolder)

local function screenFlash(color: Color3, strength: number)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1 - strength
	tween(flash, 0.45, { BackgroundTransparency = 1 })
end

-- Soco de câmera: abre o campo de visão e volta (somado com a corrida e a esquiva no CameraFov)
local CameraFov = require(Modules:WaitForChild("CameraFov"))
local punchFov = CameraFov.punch

-- Quadro de impacto: a tela escurece e perde a cor por um instante, e o golpe salta aos olhos
local impactGrade = Instance.new("ColorCorrectionEffect")
impactGrade.Name = "ImpactFrame"
impactGrade.Parent = game:GetService("Lighting")
local function impactFrame(power: number)
	if shakeScale() == 0 then
		return -- quem desligou o tremor também não vê o clarão
	end
	impactGrade.Brightness = -0.18 * power
	impactGrade.Contrast = 0.45 * power
	impactGrade.Saturation = -0.5 * power
	task.delay(0.07, function()
		tween(impactGrade, 0.4, { Brightness = 0, Contrast = 0, Saturation = 0 })
	end)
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

-- tinta de tela local no Despertar (ColorCorrection na câmera só afeta este jogador)
local awakenGrade = Instance.new("ColorCorrectionEffect")
awakenGrade.Name = "AwakenGrade"
awakenGrade.Enabled = false
awakenGrade.Parent = camera

-- animação de golpe do seu avatar (o Roblox mostra para os outros jogadores)
local swingTracks: { AnimationTrack } = {}
local swingOwner: Humanoid? = nil
local swingIndex = 0
local function swing()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not hum or not animator then
		return
	end
	if swingOwner ~= hum then
		swingOwner = hum
		swingTracks = {}
		local ids = hum.RigType == Enum.HumanoidRigType.R15 and GameConfig.Animations.AttackR15 or GameConfig.Animations.AttackR6
		for _, id in ipairs(ids) do
			local animation = Instance.new("Animation")
			animation.AnimationId = "rbxassetid://" .. id
			local ok, track = pcall(function()
				return animator:LoadAnimation(animation)
			end)
			if ok then
				track.Priority = Enum.AnimationPriority.Action
				track.Looped = false
				table.insert(swingTracks, track)
			end
		end
	end
	if #swingTracks > 0 then
		swingIndex = swingIndex % #swingTracks + 1
		swingTracks[swingIndex]:Play(0.05)
	end
end

-- vira o seu personagem para a direção do golpe
local function faceTowards(dir: Vector3)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if root and flat.Magnitude > 0.05 then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
	end
end

-- golpes dos poderes especiais, cada um com o seu módulo de efeitos (os números vêm do GameConfig, iguais aos do servidor)
local VOID_STAGE = { sound = playSound, flash = screenFlash }
local function heroOf(who: any): Model?
	return if typeof(who) == "Instance" and who:IsA("Player") then who.Character else nil
end
-- posição atual de quem usou o golpe (nil se saiu ou morreu)
local function follow(who: any): () -> Vector3?
	return function()
		local model = heroOf(who)
		local root = model and model:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root.Position else nil
	end
end

local SPECIAL: { [string]: any } = { InfinitoCeleste = VfxInfinito, CeifaLunar = VfxCeifa, GuerraIndigo = VfxGuerra }
-- EXPANSÃO DE DOMÍNIO: sinal de mão de perto (com os dedos à mostra), a cúpula se fecha e, no Infinito Celeste, a viagem
-- até o vazio com o campo de visão esticando. Todos veem o sinal; a câmera de perto é só de quem usou.
local opening: { [any]: number } = {}
local openings = 0
task.delay(8, require(Modules:WaitForChild("OlhoEterno")).preload)
task.delay(6, HandSign.preload) -- deixa as mãos prontas antes do primeiro domínio
local function expand(who: any, mine: boolean, power: GameConfig.Power, tech: GameConfig.Technique, fx: any, pos: Vector3, dir: Vector3)
	openings += 1
	local serial = openings
	opening[who] = serial
	local kind: HandSign.Kind = if tech.Sign == "Selo" then "Selo" else "Cruzados"
	local model = heroOf(who)
	local charge = tech.Charge
	local restFov = CameraFov.rest()
	if Vfx.kit.visible(pos) then
		HeroMoves.play(model, function(t)
			return HeroPose.sign(kind, t, charge)
		end, charge + 0.8, true)
		task.spawn(HandSign.show, model, kind, charge + 0.95, tech.Color)
	end
	local flat = dir * Vector3.new(1, 0, 1)
	local face = CFrame.lookAt(pos, pos + (if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)))
	-- onde as mãos ficam: na frente do peito, um pouco abaixo do queixo
	local hands = face * (if kind == "Selo" then CFrame.new(0, 1.45, -1.1) else CFrame.new(0.72, 2.15, -1.1))
	if mine then
		faceTowards(dir)
		local function at(x: number, y: number, z: number): Vector3
			return face:PointToWorldSpace(Vector3.new(x, y, z))
		end
		CameraCine.play({
			{ At = 0, Eye = at(-3.4, 2.1, -6.4), Look = at(0.1, 1.2, 0), Fov = 50, Cut = true },
			{ At = 0.34, Eye = at(-1.4, 2.1, -6.6), Look = hands.Position, Fov = 44 },
			{ At = charge - 0.08, Eye = at(-0.9, 1.9, -5.4), Look = hands.Position, Fov = 38, Roll = 4 },
			{ At = charge, Eye = at(5, 4.5, 11), Look = at(0, 1.5, -6), Fov = 74, Cut = true },
			{ At = charge + 0.7, Eye = at(3, 4, 13), Look = at(0, 3, -10), Fov = 70 },
		}, charge + 0.7)
		playSound("Train", 0.6, 0.6)
	end
	task.delay(charge * 0.62, function() -- a energia acende entre os dedos
		if opening[who] == serial and Vfx.kit.visible(pos) then
			Vfx.kit.flash(hands.Position + Vector3.new(0, 0.5, 0), tech.Color, 0.55)
		end
	end)
	task.delay(charge, function()
		if opening[who] ~= serial then
			return
		end
		fx.domain(who, pos, dir, tech.Radius, tech.Duration)
		if mine then
			cutIn(tech.Name, power.Name, tech.Color)
			playSound("Awaken", 0.9)
			shake(1.6, 0.8)
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if fx ~= VfxInfinito or not root or not root:IsA("BasePart") or (root.Position - pos).Magnitude > tech.Radius then
			return -- a viagem é só para quem foi engolido pela cúpula
		end
		task.wait(0.7) -- a cúpula termina de fechar
		if opening[who] ~= serial then
			return
		end
		playSound("Ultimate", 0.5, 0.45)
		VoidTravel.play(restFov, function()
			return opening[who] == serial
		end, function()
			screenFlash(Color3.fromRGB(238, 240, 255), 0.95)
			shake(1.2, 0.5)
			playSound("Awaken", 0.7, 0.6)
		end)
	end)
end

-- COLOSSO: sinal de mão, o guerreiro cresce em volta e quem usou flutua no peito dele. No chão nada muda para o servidor:
-- só o desenho do avatar sobe (HeroMoves), então colisão, distância e golpes continuam certos.
local titanOf: { [any]: number } = {}
local zoomBefore: { number }? = nil
local function titanCamera(on: boolean)
	cameraLift = if on then 20 else 0
	if on and not zoomBefore then
		zoomBefore = { player.CameraMinZoomDistance, player.CameraMaxZoomDistance }
		player.CameraMaxZoomDistance = math.max(player.CameraMaxZoomDistance, 110)
		player.CameraMinZoomDistance = 66
	elseif not on and zoomBefore then
		local old = zoomBefore
		zoomBefore = nil
		player.CameraMinZoomDistance = old[1]
		player.CameraMaxZoomDistance = 18 -- traz a câmera de volta para perto
		task.delay(0.2, function()
			if not zoomBefore then
				player.CameraMaxZoomDistance = old[2]
			end
		end)
	end
end
local function endTitan(who: any)
	if not titanOf[who] then
		return
	end
	titanOf[who] = nil
	VfxGuerra.endTitan(who)
	local model = heroOf(who)
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local core = Colosso.core(who)
	if core and root and root:IsA("BasePart") then -- desce do peito até o chão
		local from = root.CFrame:PointToObjectSpace(core)
		HeroMoves.play(model, function(t)
			return HeroPose.hover(t, from * (1 - math.clamp(t / 0.45, 0, 1) ^ 2) / (root.Size.Y / 2))
		end, 0.45, true)
	elseif model then
		HeroMoves.stop(model)
	end
	if who == player then
		titanCamera(false)
	end
end
local function titan(who: any, mine: boolean, power: GameConfig.Power, tech: GameConfig.Technique, pos: Vector3, dir: Vector3)
	openings += 1
	local serial = openings
	titanOf[who] = serial
	task.spawn(Colosso.preload)
	local model = heroOf(who)
	local charge = tech.Charge
	local flat = dir * Vector3.new(1, 0, 1)
	local face = CFrame.lookAt(pos, pos + (if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)))
	if Vfx.kit.visible(pos) then
		HeroMoves.play(model, function(t)
			return HeroPose.sign("Selo", t, charge)
		end, charge + 0.1, true)
		task.spawn(HandSign.show, model, "Selo", charge, tech.Color)
		Vfx.kit.sigil(pos + Vfx.kit.GROUND, tech.Color, Color3.fromRGB(214, 240, 255), 12, charge + 0.4)
	end
	if mine then
		faceTowards(dir)
		local function at(x: number, y: number, z: number): Vector3
			return face:PointToWorldSpace(Vector3.new(x, y, z))
		end
		CameraCine.play({
			{ At = 0, Eye = at(-3.4, 2.1, -6.4), Look = at(0.1, 1.2, 0), Fov = 50, Cut = true },
			{ At = charge * 0.35, Eye = at(-1.4, 2.1, -6.4), Look = at(0, 1.45, -1.1), Fov = 44 },
			{ At = charge - 0.05, Eye = at(-0.7, 1.7, -5.4), Look = at(0, 1.5, -1), Fov = 36, Roll = 4 },
			-- de baixo para cima, para ver o tamanho dele
			{ At = charge, Eye = at(-22, 2, -46), Look = at(0, 14, 0), Fov = 66, Cut = true },
			{ At = charge + 1.1, Eye = at(-15, 1, -58), Look = at(0, 31, 0), Fov = 72 },
			{ At = charge + 1.75, Eye = at(-9, 34, -34), Look = at(0, 36, 0), Fov = 60 },
		}, charge + 1.75)
		playSound("Train", 0.6, 0.6)
	end
	task.delay(charge, function()
		if titanOf[who] ~= serial then
			return
		end
		VfxGuerra.titan(who, function()
			local body = heroOf(who)
			local root = body and body:FindFirstChild("HumanoidRootPart")
			return if titanOf[who] == serial and root and root:IsA("BasePart") then root.CFrame else nil
		end, pos, tech.Duration + 0.5, ArtesClient.step)
		HeroMoves.play(model, function(t)
			local body = heroOf(who)
			local root = body and body:FindFirstChild("HumanoidRootPart")
			local core = Colosso.core(who)
			local up = if core and root and root:IsA("BasePart") then root.CFrame:PointToObjectSpace(core) / (root.Size.Y / 2) else Vector3.zero
			local pose = HeroPose.hover(t, up)
			Colosso.mimic(who, pose) -- faz os gestos junto com o gigante
			return pose
		end, tech.Duration + 1, true)
		if mine then
			cutIn(tech.Name, power.Name .. "  ·  clique para cortar", tech.Color)
			playSound("Ultimate", 0.9, 0.55)
			playSound("Awaken", 0.8, 0.6)
			screenFlash(Color3.fromRGB(200, 220, 255), 0.6)
			shake(2.4, 1.2)
			titanCamera(true)
		end
	end)
end
-- monta a malha antes da primeira invocação, assim que alguém do servidor estiver com o poder
local function warmTitan(who: Player)
	local function check()
		if who:GetAttribute("EquippedPower") == "GuerraIndigo" then
			task.delay(4, Colosso.preload)
			task.delay(7, ArtesClient.preload)
		end
	end
	check()
	who:GetAttributeChangedSignal("EquippedPower"):Connect(check)
end
for _, other in ipairs(Players:GetPlayers()) do
	warmTitan(other)
end
Players.PlayerAdded:Connect(warmTitan)
Players.PlayerRemoving:Connect(function(who)
	titanOf[who] = nil
end)

-- habilidades por tecla (PowerConfig): efeito, pose e câmera
local elementEffect: (who: any, mine: boolean, power: GameConfig.Power, ability: PowerConfig.Ability, pos: Vector3, dir: Vector3, more: any, time: any) -> ()
do
	local MovePose = require(Modules:WaitForChild("MovePose"))
	local VfxElementos = require(Modules:WaitForChild("VfxElementos"))
	local POSE: { [string]: (number, number) -> any } = { Bolt = MovePose.palm, Chain = MovePose.palm, Lane = MovePose.palm, Burst = MovePose.raise, Strikes = MovePose.raise, Orb = MovePose.hurl, Cone = MovePose.roar,
		Shield = MovePose.roar, Counter = MovePose.roar, Fly = MovePose.roar }
	local lens = { shake = shake, punch = punchFov, impact = impactFrame, flash = screenFlash }
	-- golpe grande de outra pessoa: treme mais perto, nada longe
	local function tremor(pos: Vector3, power: number, time: number)
		local d = (camera.CFrame.Position - pos).Magnitude
		if d < 140 then
			shake(power * (1 - d / 140), time)
		end
	end
	function elementEffect(who, mine, power, ability, pos, dir, more, time)
		local model = heroOf(who)
		local kit = PowerConfig.kit(power.Id)
		VfxElementos.play({ element = if kit then kit.Element else "Energia", ability = ability, c = power.AuraColor, hot = power.SecondaryColor, model = model, pos = pos, dir = dir, more = more, time = time, mine = if mine then lens else nil })
		if type(more) == "string" then
			if ability.Slot == "V" and not mine then
				tremor(pos, 1.2, 0.4)
			end
			return -- continuação de um golpe que já começou
		end
		soundAt(if power.Id == "BestaInterior" then "Besta" elseif kit then kit.Element else "Energia", pos, if mine then 0.7 else 0.5)
		local cast = ability.CastTime
		local pose = if ability.Slot == "V" and ability.Shape == "Lane" then MovePose.raise else POSE[ability.Shape]
		if pose then
			HeroMoves.play(model, function(t)
				return pose(t, cast)
			end, cast + 0.75, ability.Shape ~= "Fly")
		else -- avanço e teleporte
			local length = if type(time) == "number" then time + 0.12 else 0.3
			HeroMoves.play(model, function(t)
				return MovePose.dash(t / length, 0, false)
			end, length, true)
		end
		if mine then
			faceTowards(dir)
			if ability.Slot == "V" then
				cutIn(ability.Name, power.Name, power.AuraColor)
				playSound("Ultimate", 0.9)
			else
				playSound("Skill", 0.7)
				notify(ability.Name .. "!", power.AuraColor)
			end
		end
	end
end

local function specialEffect(who: any, mine: boolean, power: GameConfig.Power, kind: string, pos: Vector3, extra: any, more: any, time: any)
	local ability = PowerConfig.ability(power.Id, kind)
	if ability and typeof(extra) == "Vector3" then
		elementEffect(who, mine, power, ability, pos, extra, more, time)
		return
	end
	if ArtesClient.play(who, mine, power, kind, pos, extra, more, time) then
		return
	end
	local fx = SPECIAL[power.Id] or VfxInfinito
	if kind == "Infinity" and typeof(extra) == "Vector3" then
		VfxInfinito.barrier(pos, extra, power.InfinityRadius or 8, false)
	elseif kind == "Pull" and power.Pull then
		VfxInfinito.pull(pos, power.SkillRadius, power.Pull.Time)
		if mine then
			swing()
			playSound("Skill", 0.7)
			notify(power.SkillName .. "!", power.AuraColor)
			task.delay(power.Pull.Time, function()
				shake(1.1, 0.35)
				punchFov(-6, 0.4)
			end)
		end
	elseif kind == "Merge" and power.Projectile and typeof(extra) == "Vector3" then
		if fx == VfxInfinito then -- Vazio Roxo: a cena, a câmera e o som ficam no módulo VfxVazio
			local charge = power.Projectile.Charge
			HeroMoves.play(heroOf(who), function(t)
				return HeroPose.void(if t < charge then t / charge else 1 + (t - charge))
			end, charge + 1, true)
			if mine then
				faceTowards(extra)
				notify(power.UltimateName .. "!", power.SecondaryColor :: any)
			end
			fx.merge(pos, extra, power.UltimateLength, power.UltimateWidth, charge, power.Projectile.Speed, if mine then VOID_STAGE else nil)
			return
		end
		fx.merge(pos, extra, power.UltimateLength, power.UltimateWidth, power.Projectile.Charge, power.Projectile.Speed, who)
		if mine then
			faceTowards(extra)
			cutIn(power.UltimateName, power.Name, power.SecondaryColor)
			playSound("Ultimate", 0.9)
			task.delay(power.Projectile.Charge, function()
				swing()
				impactFrame(1)
				screenFlash(power.SecondaryColor, 0.3)
				punchFov(16, 0.9)
				shake(1.8, 0.9)
			end)
		end
	elseif kind == "TitanEnd" then
		endTitan(who)
	elseif kind == "DomainEnd" then
		opening[who] = nil
		fx.endDomain(who)
	else
		for _, tech in ipairs(power.Techniques or {}) do
			if tech.Id == kind and typeof(extra) == "Vector3" then
				if tech.Kind == "Domain" then
					expand(who, mine, power, tech, fx, pos, extra)
				elseif tech.Kind == "Titan" then
					titan(who, mine, power, tech, pos, extra)
				else
					fx.repel(pos, extra, tech.Radius, tech.Charge, tech.Speed)
					if mine then
						faceTowards(extra)
						swing()
						playSound("Skill", 0.8)
						notify(tech.Name .. "!", tech.Color)
						task.delay(tech.Charge + extra.Magnitude / tech.Speed, function()
							shake(1.4, 0.4)
							punchFov(8, 0.4)
						end)
					end
				end
			end
		end
	end
end

-- LUTA: pose, efeitos e som de um golpe da sequência, nos mesmos tempos do servidor
local lastSent, nextSwing = 0, 0 -- ritmo dos seus golpes (ver "segurar o clique")
local function fight(who: any, mine: boolean, pos: Vector3, step: number, landed: boolean, color: Color3)
	local move = GameConfig.Chain[step]
	local where = follow(who)
	local from = where()
	if not from then
		return
	end
	local final = move.Radius > 0
	if mine then
		impactBus:wind(from, final)
	end
	local model = heroOf(who)
	local hum = model and model:FindFirstChildOfClass("Humanoid")
	local seated = hum ~= nil and hum.SeatPart ~= nil
	local pose, time = step, HeroPose.golpeTime(move)
	local posed = HeroMoves.play(model, function(t)
		if seated and final then
			return HeroPose.combo(4, t / HeroPose.ComboTime) -- no barco não dá para saltar
		end
		return HeroPose.golpe(move, pose, t)
	end, if seated and final then HeroPose.ComboTime else time, final)
	VfxSocos.golpe(where, pos, step, color, false, function(center)
		if mine then
			ImpactFrames.play(center, ImpactFrames.Light)
			screenFlash(Color3.new(1, 1, 1), 0.45)
			punchFov(5, 0.32)
			playSound("Ultimate", 0.8, 0.7)
		end
	end)
	if not mine then
		return
	end
	nextSwing = math.max(os.clock(), lastSent + move.Time + 0.02)
	if not posed then
		swing() -- avatar R6: animação pronta do Roblox
	end
	if landed then
		faceTowards(pos - from)
	end
	if step == 5 then
		punchFov(3, 0.23)
	end
end

ArtesClient.start({
	notify = notify, cutIn = cutIn, sound = playSound, flash = screenFlash, shake = shake, punch = punchFov, face = faceTowards, hero = heroOf,
	giant = function(who: any): boolean
		return titanOf[who] ~= nil and Colosso.active(who)
	end,
	rest = function(time: number)
		nextSwing = math.max(nextSwing, os.clock() + time)
	end,
})

PowerEffect.OnClientEvent:Connect(function(who: any, powerId: any, kind: any, pos: any, extra: any, landed: any, time: any)
	local mine = who == player
	local power = type(powerId) == "string" and GameConfig.getPower(powerId) or nil
	local color = power and power.AuraColor or Color3.fromRGB(255, 255, 255)
	if kind == "Hit" and typeof(pos) == "Vector3" then
		local attacker = typeof(who) == "Instance" and who:IsA("Player") and GameConfig.getPower(who:GetAttribute("EquippedPower")) or nil
		local step = if type(extra) == "number" then math.clamp(math.floor(extra), 1, #GameConfig.Chain) else 1
		fight(who, mine, pos, step, landed == true, attacker and attacker.AuraColor or Color3.fromRGB(255, 240, 200))
	elseif kind == "TitanSlash" and typeof(pos) == "Vector3" and typeof(extra) == "Vector3" and power then
		local tech: GameConfig.Technique? = nil
		for _, t in ipairs(power.Techniques or {}) do
			if t.Kind == "Titan" then
				tech = t
			end
		end
		if tech and titanOf[who] then
			VfxGuerra.slash(who, pos, extra, if type(landed) == "number" then landed else 1, tech.Radius, tech.TickInterval)
			if mine then
				nextSwing = lastSent + tech.Speed + 0.02
				faceTowards(extra)
				playSound("Hit", 0.5, 0.45)
				task.delay(tech.TickInterval, function()
					playSound("Skill", 0.6, 0.6)
					shake(1.5, 0.3)
					punchFov(5, 0.3)
				end)
			end
		end
	elseif kind == "Skill" and typeof(pos) == "Vector3" and power then
		local special = SPECIAL[power.Id]
		if power.SkillWindup then
			ArtesClient.skill(who, mine, power, pos)
			return
		elseif special and special.skill then
			special.skill(pos, power.SkillRadius)
		else
			Vfx.skill(power, pos)
		end
		if mine then
			swing()
			playSound("Skill", 0.7)
			shake(0.9, 0.3)
			punchFov(6, 0.35)
			impactFrame(0.45)
			notify(power.SkillName .. "!", color)
		end
	elseif kind == "EnemyDown" and typeof(pos) == "Vector3" then
		Vfx.enemyDown(pos)
	elseif kind == "Rebirth" and typeof(pos) == "Vector3" then
		Vfx.rebirth(pos, C.rebirth)
		if mine then
			playSound("Rebirth", 0.8)
			shake(1.2, 0.5)
		end
	elseif kind == "Spin" and mine then
		playSound("Spin", 0.6)
	elseif kind == "Ultimate" and typeof(pos) == "Vector3" and typeof(extra) == "Vector3" and power then
		Vfx.ultimate(power, pos, extra)
		if not mine then
			soundAt("Ultimate", pos, 0.6)
		end
		if mine then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + extra)
			end
			swing()
			cutIn(power.UltimateName, power.Name, color)
			playSound("Ultimate", 0.9)
			task.delay(0.25, function()
				impactFrame(1)
				screenFlash(power.SecondaryColor, 0.25)
				punchFov(14, 0.6)
				shake(1.6, 0.55)
			end)
		end
	elseif kind == "Awaken" and typeof(pos) == "Vector3" and power then
		Vfx.awaken(power, pos)
		if mine then
			cutIn("DESPERTAR!", power.Name .. "  ·  dano x" .. GameConfig.Awakening.DamageMultiplier, color)
			screenFlash(Color3.new(1, 1, 1), 0.8)
			playSound("Awaken", 0.9)
			shake(1.4, 0.6)
		end
	elseif kind == "BossSlam" and typeof(pos) == "Vector3" and typeof(extra) == "Vector3" then
		local radius, force = extra.X, extra.Y
		Vfx.bossSlam(pos, radius)
		soundAt("Slam", pos, 0.9)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local away = root.Position - pos
			local flat = Vector3.new(away.X, 0, away.Z)
			local mineNow = GameConfig.getPower(player:GetAttribute("EquippedPower") :: any)
			if flat.Magnitude <= radius and ((player:GetAttribute("ShieldUntil") or 0) :: number) > workspace:GetServerTimeNow() then
				shake(0.5, 0.2) -- de guarda: a onda não empurra
			elseif flat.Magnitude <= radius and mineNow and mineNow.InfinityRadius then
				-- Véu Infinito: a onda para na barreira e não empurra
				VfxInfinito.barrier(root.Position, -flat, mineNow.InfinityRadius, true)
				shake(0.4, 0.2)
			elseif flat.Magnitude <= radius then
				-- o empurrão é aplicado aqui: o cliente é dono da física do próprio personagem
				local d = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(1, 0, 0)
				root.AssemblyLinearVelocity = d * force + Vector3.new(0, 45, 0)
				shake(1.5, 0.4)
				screenFlash(Color3.fromRGB(255, 60, 40), 0.35)
			elseif flat.Magnitude <= radius * 2.5 then
				shake(0.6, 0.25)
			end
		end
	elseif kind == "Shove" and typeof(extra) == "Vector3" then -- empurrão no PvP: o servidor manda só para quem foi atingido
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.AssemblyLinearVelocity = extra
			shake(1, 0.25)
			screenFlash(Color3.fromRGB(255, 60, 40), 0.25)
		end
	elseif kind == "BossRage" and typeof(pos) == "Vector3" then
		Vfx.bossRage(pos)
		soundAt("Roar", pos, 0.9)
		shake(1, 0.5)
	elseif kind == "KrakenSlam" or kind == "KrakenRoar" then -- o KrakenClient desenha; aqui só o tremor da tela
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and typeof(pos) == "Vector3" and typeof(extra) == "Vector3" and (root.Position - pos).Magnitude < 260 then
			task.delay(extra.Z, shake, 1.6, 0.5)
		end
	elseif (kind == "FoxRoar" or kind == "FoxLeap" or kind == "FoxClaw" or kind == "FoxBurst") and typeof(pos) == "Vector3" and typeof(extra) == "Vector3" then -- o FoxClient desenha
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude < 190 then
			task.delay(if kind == "FoxBurst" then 0 else extra.Z, shake, if kind == "FoxClaw" then 0.8 else 2, if kind == "FoxRoar" then 1 else 0.55)
		end
	elseif power and type(kind) == "string" and typeof(pos) == "Vector3" then
		specialEffect(who, mine, power, kind, pos, extra, landed, time)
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
					HudWindows.close()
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
	end
	local cost = GameConfig.getRebirthCost(rebirths)
	local frac = math.clamp(ki / cost, 0, 1)
	rebirthFill.Size = UDim2.fromScale(frac, 1)
	rebirthBarText.Text = string.format("Rebirth: %s / %s Ki", NumberFormat.short(ki), NumberFormat.short(cost))
	rebirthButton.BackgroundColor3 = frac >= 1 and C.rebirth or C.gray
	autoTrainButton.BackgroundColor3 = attr("AutoTrain", false) and C.green or C.gray
	autoFarmButton.BackgroundColor3 = attr("AutoFarm", false) and C.green or C.gray
	local autoOn = (menuButton :: TextButton):FindFirstChild("AutoOn") :: GuiObject?
	if autoOn then
		autoOn.Visible = attr("AutoTrain", false) == true or attr("AutoFarm", false) == true
	end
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
-- ARTES: barra de ícones no pé da tela. Com o Colosso em campo ela mostra o arsenal dele
--------------------------------------------------------------------------------
local arts = {} :: { bar: BarraDeArtes.Bar, now: () -> { any }, use: (id: string) -> () }
do
	local lists: { [string]: { any } } = {} -- as técnicas além das duas dos botões, por poder
	function arts.now(): { any }
		if titanOf[player] and (attr("TitanUntil", 0) :: number) > workspace:GetServerTimeNow() then
			return GameConfig.Arsenal
		end
		local id = attr("EquippedPower", GameConfig.DefaultPowerId) :: string
		if not lists[id] then
			local power = GameConfig.getPower(id)
			lists[id] = table.move(power and power.Techniques or {}, 3, 20, 1, {})
		end
		return lists[id]
	end
	function arts.use(id: string)
		for _, item in ipairs(arts.now()) do
			if item.Id == id then
				local ready = workspace:GetServerTimeNow() >= (attr(id .. "ReadyAt", 0) :: number)
				if ready then
					TechniqueRequest:FireServer(id, camera.CFrame.LookVector)
				end
				arts.bar.pop(id, ready)
			end
		end
	end
	arts.bar = BarraDeArtes.create(if touch then combat else gui, touch, arts.use)
end

--------------------------------------------------------------------------------
-- GOLPES DO PODER: Z rápida, X movimento, C área, V suprema, F utilitária (PowerConfig + o que o poder já tinha).
-- J e U são as duas artes do personagem escolhido na tela inicial (CrewConfig)
--------------------------------------------------------------------------------
local moves = {} :: { bar: BarraDeArtes.Bar, now: () -> { any }, use: (slot: string) -> () }
do
	local lists: { [string]: { any } } = {}
	local slots = table.clone(PowerConfig.Order) :: { string }
	function moves.now(): { any }
		local powerId = attr("EquippedPower", GameConfig.DefaultPowerId) :: string
		local hero, heroIndex = CrewConfig.hero(attr("Hero", 1))
		local id = powerId .. heroIndex
		if not lists[id] then
			local power = GameConfig.getPower(powerId) or GameConfig.getPower(GameConfig.DefaultPowerId) :: any
			local list = {}
			for i, slot in ipairs(PowerConfig.Order) do
				local a = PowerConfig.slot(powerId, slot)
				local tech = power.Techniques and ((slot == "X" and power.Techniques[1]) or (slot == "C" and power.Techniques[2]))
				local item: any = { Slot = slot, Key = PowerConfig.Keys[slot], Color = power.AuraColor }
				if a then
					item.Id, item.Label, item.Icon, item.Cooldown = a.Id, a.Label, a.Icon, a.Cooldown
				elseif tech then
					item.Id, item.Label, item.Icon, item.Cooldown, item.Color, item.Alt = tech.Id, tech.Label, if slot == "X" then "💫" else "👁️", tech.Cooldown, tech.Color, tech.Key
				elseif slot == "V" then
					item.Id, item.Label, item.Icon, item.Cooldown, item.Color = "Ultimate", string.split(power.UltimateName, " ")[1], "🌟", power.UltimateCooldown, power.SecondaryColor
				else
					item.Id, item.Label, item.Icon, item.Cooldown = "Skill", string.split(power.SkillName, " ")[1], "✴️", power.SkillCooldown
				end
				list[i] = item
			end
			for _, art in ipairs(CrewConfig.Arts) do
				local move = hero.Moves[art.Id]
				table.insert(list, { Slot = art.Slot, Key = art.Key, Id = art.Id, Label = move.Label, Icon = move.Icon, Cooldown = art.Cooldown, Color = hero.Color })
			end
			lists[id] = list
		end
		return lists[id]
	end
	function moves.use(which: string) -- tecla (Z, X...) ou Id do golpe
		for _, item in ipairs(moves.now()) do
			if item.Slot == which or item.Id == which then
				local ready = workspace:GetServerTimeNow() >= (attr(item.Id .. "ReadyAt", 0) :: number)
				if ready then
					local look = camera.CFrame.LookVector
					if item.Id == "Skill" then
						SkillRequest:FireServer()
					elseif item.Id == "Ultimate" then
						UltimateRequest:FireServer(Vector3.new(look.X, 0, look.Z))
					elseif CrewConfig.art(item.Id) then
						CrewRequest:FireServer(item.Id, look)
					else
						TechniqueRequest:FireServer(item.Id, look)
					end
				end
				moves.bar.pop(item.Id, ready)
			end
		end
	end
	for _, art in ipairs(CrewConfig.Arts) do
		table.insert(slots, art.Slot)
	end
	moves.bar = BarraDeArtes.create(combat, touch, moves.use, {
		Name = "BarraDePoder", Size = 54, Gap = 11, Anchor = Vector2.new(1, 1), Align = Enum.HorizontalAlignment.Right,
		Position = UDim2.new(1, -24, 1, if touch then -112 else -28), Slots = slots,
	})
end

RunService.RenderStepped:Connect(function()
	local power = GameConfig.getPower(attr("EquippedPower", GameConfig.DefaultPowerId) :: string)
	local now = workspace:GetServerTimeNow()
	local function left(item: any): number
		return (attr(item.Id .. "ReadyAt", 0) :: number) - now
	end
	moves.bar.show(moves.now())
	moves.bar.update(left)
	arts.bar.show(arts.now())
	arts.bar.update(left)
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
	local best, bestDist = nil, math.huge
	for _, m in ipairs(enemiesFolder:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("Alive") ~= false and m.PrimaryPart then
			local d = (m.PrimaryPart.Position - root.Position).Magnitude
			local config = GameConfig.getEnemy(m:GetAttribute("EnemyId") :: any)
			local pad = if config and config.Reach then config.Reach else 0
			if d <= range + pad and d < bestDist then
				best, bestDist = m, d
			end
		end
	end
	return best
end

local function attackAt(screenPos: Vector2)
	if player:GetAttribute("MenuLocal") then
		return -- tela inicial aberta
	end
	local ray = camera:ScreenPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { fxFolder }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	local reach = if titanOf[player] then 48 else GameConfig.Combat.AttackRange -- dentro do Colosso o corte vai longe
	local clicked = enemyFrom(hit and hit.Instance)
	local root = myRoot()
	if clicked and root and clicked.PrimaryPart then -- clicou num inimigo longe: bate em quem estiver perto, ou no ar
		local config = GameConfig.getEnemy(clicked:GetAttribute("EnemyId") :: any)
		if (clicked.PrimaryPart.Position - root.Position).Magnitude > reach + (if config then GameConfig.reachOf(config) else 0) then
			clicked = nil
		end
	end
	local target = clicked or nearestEnemy(reach + 4)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if target or (hum and hum.Health > 0 and not hum.SeatPart) then -- dirigindo ou navegando não soca o ar
		lastSent = os.clock()
		nextSwing = lastSent + 0.12 -- se o servidor recusar, tenta de novo logo; se aceitar, o tempo do golpe manda
		AttackRequest:FireServer(target)
	end
end

-- segurar o clique (ou o botão, no celular) continua a sequência; um clique adiantado espera a vez dele
local holding, wantUntil = false, 0
local aim: Vector2? = nil
local function attackNow(at: Vector2?)
	aim, wantUntil = at, os.clock() + 0.35
	if os.clock() >= nextSwing then
		wantUntil = 0
		attackAt(at or camera.ViewportSize / 2)
	end
end
local function release()
	holding = false
end
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if (holding or now < wantUntil) and now >= nextSwing then
		wantUntil = 0
		attackAt(if touch then (aim or camera.ViewportSize / 2) else UserInputService:GetMouseLocation() - (GuiService:GetGuiInset()))
	end
end)
if punchButton then
	punchButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			holding = true
			attackNow(nil)
		end
	end)
	punchButton.InputEnded:Connect(release)
end
UserInputService.TouchTap:Connect(function(points, processed)
	if not processed and points[1] then -- toque rápido; arrastar o dedo só gira a câmera
		attackNow(points[1])
	end
end)

local function useAwaken()
	if attr("Awakened", false) == true or (attr("Energy", 0) :: number) < GameConfig.Awakening.MaxEnergy then
		pop(awaken, 0.05)
		return
	end
	AwakenRequest:FireServer()
	pop(awaken, 0.3)
end

-- corrida: segure Shift, ou toque no brasão da bota para ligar e desligar
local sprintOn = false
local function sprint(on: boolean)
	if on ~= sprintOn then
		sprintOn = on
		SprintRequest:FireServer(on)
	end
end
bars.sprint.Activated:Connect(function()
	sprint(not sprintOn)
	pop(bars.sprint, 0.1)
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		release()
	end
	if input.KeyCode == GameConfig.Stamina.SprintKey then
		sprint(false)
	end
end)
UserInputService.WindowFocusReleased:Connect(function()
	release()
	sprint(false)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = true
		attackNow(Vector2.new(input.Position.X, input.Position.Y))
	elseif input.KeyCode == GameConfig.Combat.SkillKey then -- E e R continuam valendo
		moves.use("Z")
	elseif input.KeyCode == GameConfig.Combat.UltimateKey then
		moves.use("V")
	elseif input.KeyCode == GameConfig.Combat.AwakenKey then
		useAwaken()
	elseif input.KeyCode == GameConfig.Stamina.SprintKey then
		sprint(true)
	else
		for _, item in ipairs(arts.now()) do
			if input.KeyCode == item.Key then
				arts.use(item.Id)
			end
		end
		for _, item in ipairs(moves.now()) do
			if input.KeyCode == item.Key or input.KeyCode == item.Alt then
				moves.use(item.Slot)
				break
			end
		end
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

pvpButton.Activated:Connect(function()
	(Remotes:WaitForChild("SetPvP") :: RemoteEvent):FireServer(attr("PvP", false) ~= true)
	pop(pvpButton)
end)
player:GetAttributeChangedSignal("PvP"):Connect(function()
	local on = attr("PvP", false) == true
	pvpButton.Text = if on then "PvP: Sim" else "PvP: Não"
	pvpButton.BackgroundColor3 = if on then C.red else C.gray
end)
awaken.Activated:Connect(useAwaken)

rebirthButton.Activated:Connect(function()
	local res = RequestRebirth:InvokeServer()
	if type(res) == "table" then
		notify(tostring(res.message), res.ok and C.rebirth or C.red)
	end
end)

HudWindows.register("Menu", function(open: boolean)
	menuFrame.Visible = open
	if open then
		adminButton.Visible = HudWindows.has("ADM")
		menuScale.Scale = math.clamp(math.min((camera.ViewportSize.X - 230) / MENU_W, (camera.ViewportSize.Y - 60) / MENU_H), 0.45, 1)
	end
end)
HudWindows.register("Ilhas", function(open: boolean)
	islandsPanel.Visible = open
	if open then
		refreshIslands()
		pop(islandsPanel, 0.08)
	end
end)
local closeIslands = islandsPanel:FindFirstChild("Close") :: TextButton?
for b, name in pairs({ [menuButton :: TextButton] = "Menu", [menuClose] = "Menu", [islandsButton] = "Ilhas", [mapButton] = "Mapa", [boatButton] = "Barcos", [ensureButton("MountButton", "Montarias", C.green, 7, "🐋")] = "Montarias", [ensureButton("StartButton", "Início", C.gold, 12, "🏠")] = "Início", [statsButton] = "Atributos", [graphicsButton] = "Gráficos", [adminButton] = "ADM" }) do
	b.Activated:Connect(function()
		HudWindows.toggle(name)
	end)
end
if closeIslands then
	closeIslands.Activated:Connect(HudWindows.close)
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
