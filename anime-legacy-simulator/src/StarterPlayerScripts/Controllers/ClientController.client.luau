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
local VigiaCliente = require(Modules:WaitForChild("VigiaCliente"))
local ArtesClient = require(Modules:WaitForChild("ArtesClient"))
local RegenteClient = require(Modules:WaitForChild("RegenteClient"))
local BarraDeArtes = require(Modules:WaitForChild("BarraDeArtes"))
local PowerConfig = require(Modules:WaitForChild("PowerConfig"))
local VfxSocos = require(Modules:WaitForChild("VfxSocos"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local PosePoderes = require(Modules:WaitForChild("PosePoderes"))
local HeroPose = require(Modules:WaitForChild("HeroPose"))
-- o que dá peso ao golpe (numa tabela só: um script do Roblox aceita no máximo 200 variáveis locais)
local Peso = { Pecas = require(Modules:WaitForChild("VfxPecas")), Santuario = require(Modules:WaitForChild("QuadrosDominio")), Sukuna = require(Modules:WaitForChild("VfxSukuna")), Saber = require(Modules:WaitForChild("VfxSaber")), Guts = require(Modules:WaitForChild("VfxGuts")), Cenas = { Umbral = require(Modules:WaitForChild("CenaBankai")), Berserque = require(Modules:WaitForChild("CenaGuts")), Hipnose = require(Modules:WaitForChild("CenaAizen")), Estuario = require(Modules:WaitForChild("CenaTanjiro")) } :: { [string]: any }, Bansho = require(Modules:WaitForChild("CenaBansho")), Carga = require(Modules:WaitForChild("CargaClient")), Tamanho = require(Modules:WaitForChild("CargaConfig")), Quadros = require(Modules:WaitForChild("ImpactFrames")), Pausa = require(Modules:WaitForChild("HitStop")), Rastro = require(Modules:WaitForChild("RastroMaos")), Solo = require(Modules:WaitForChild("ImpactoSolo")), Espada = require(Modules:WaitForChild("Espada")), Cine = require(Modules:WaitForChild("CameraCine")), Lutas = require(Modules:WaitForChild("Lutas")), Caudas = require(Modules:WaitForChild("QuatroCaudas")), Fera = require(Modules:WaitForChild("VfxFera")), Ajustes = require(Modules:WaitForChild("Ajustes")) }
local HandSign = require(Modules:WaitForChild("HandSign"))
local VoidTravel = require(Modules:WaitForChild("VoidTravel"))
local StatusBars = require(Modules:WaitForChild("StatusBars"))
local HudArte = require(Modules:WaitForChild("HudArte"))
local MenuLateral = require(Modules:WaitForChild("MenuLateral"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local function remote(name: string): Instance
	return Remotes:WaitForChild(name)
end
local Net = { -- numa tabela só: um script do Roblox aceita no máximo 200 variáveis locais
	TrainRequest = remote("TrainRequest") :: RemoteEvent,
	AttackRequest = remote("AttackRequest") :: RemoteEvent,
	SkillRequest = remote("SkillRequest") :: RemoteEvent,
	SetAutoTrain = remote("SetAutoTrain") :: RemoteEvent,
	SetAutoFarm = remote("SetAutoFarm") :: RemoteEvent,
	TeleportRequest = remote("TeleportRequest") :: RemoteEvent,
	DamageIndicator = remote("DamageIndicator") :: RemoteEvent,
	PowerEffect = remote("PowerEffect") :: RemoteEvent,
	Notify = remote("Notify") :: RemoteEvent,
	SpinGacha = remote("SpinGacha") :: RemoteFunction,
	RequestRebirth = remote("RequestRebirth") :: RemoteFunction,
	UnlockIsland = remote("UnlockIsland") :: RemoteFunction,
	AwakenRequest = remote("AwakenRequest") :: RemoteEvent,
	UltimateRequest = remote("UltimateRequest") :: RemoteEvent,
	TechniqueRequest = remote("TechniqueRequest") :: RemoteEvent,
	SprintRequest = remote("SprintRequest") :: RemoteEvent,
}

--------------------------------------------------------------------------------
-- ESTILO
--------------------------------------------------------------------------------
local Ui = require(Modules:WaitForChild("FantasyUi")) -- o mesmo estilo em todas as janelas
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local C = Ui.C
local FONT, FONT_BODY = Ui.FONT, Ui.BODY

local function tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local corner = Ui.corner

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

-- botão; `icon` = nome de um desenho do HudArte (vira azulejo)
local function button(name: string, text: string, color: Color3, size: UDim2, parent: Instance, icon: string?): TextButton
	return Ui.make(parent, name, text, color, UDim2.new(), size, 20, icon)
end

local pop = Ui.pop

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

-- celular ou tablet sem teclado: os botões de luta ficam à direita e o resto vai para cima, longe do polegar
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- caixas que encolhem com a tela: canto do jogador, barra de golpes e botões de luta (ver "TAMANHO DA TELA")
local function box(name: string, anchor: Vector2, at: UDim2, size: UDim2): (Frame, UIScale)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint, f.Position, f.Size = anchor, at, size
	f.BackgroundTransparency = 1
	local s = Instance.new("UIScale")
	s.Scale = 1
	s.Parent = f
	f.Parent = gui
	return f, s
end

-- menu lateral (cada botão abre uma janela de verdade; ver "BOTÕES")
local SIDE: { MenuLateral.Entry } = {
	{ Name = "FestaButton", Text = "Festa", Icon = "festa" },
	{ Name = "ClaButton", Text = "Clã", Icon = "cla" },
	{ Name = "ArvoreButton", Text = "Habilidades", Icon = "arvore", Key = "K" },
	{ Name = "PersonagemButton", Text = "Personagem", Icon = "personagem", Key = "L" },
	{ Name = "JornadaButton", Text = "Jornada", Icon = "missao", Key = "O" },
	{ Name = "MenuButton", Text = "MENU", Icon = "menu", Color = Color3.fromRGB(196, 92, 34), Half = true },
	{ Name = "LojaButton", Text = "LOJA", Icon = "loja", Color = Color3.fromRGB(30, 142, 104), Half = true },
}
local MENU_TALL = 6 * MenuLateral.Row
local corners, cornersScale = box("CantoDoJogador", Vector2.new(0, if touch then 0 else 1), if touch then UDim2.fromOffset(10, 6) else UDim2.new(0, 22, 1, -20),
	UDim2.fromOffset(StatusBars.Width, MENU_TALL + 8 + StatusBars.Height))
local side = MenuLateral.create(corners, SIDE, touch)
side.frame.Position = UDim2.fromOffset(0, if touch then StatusBars.Height + 12 else 0)
local bars = StatusBars.mount(corners, touch)
bars.frame.Position = UDim2.fromOffset(0, if touch then 0 else MENU_TALL + 8)
local drawerButton: TextButton? = nil
if touch then -- a gaveta do menu
	local b = button("GavetaButton", "", C.panel, UDim2.fromOffset(44, 44), gui)
	HudArte.put(b, "menu", 0.8)
	b.Activated:Connect(function()
		side.drawer(not side.opened())
	end)
	drawerButton = b
end

-- linha com desenho e valor (Ki, Ienes, Rebirths, poder)
local function statRow(parent: Instance, name: string, icon: string, color: Color3, order: number, tall: number): TextLabel
	local row = Instance.new("Frame")
	row.Name = name .. "Row"
	row.Size = UDim2.new(1, 0, 0, tall)
	row.BackgroundColor3, row.BackgroundTransparency = C.panel, 0.3
	row.BorderSizePixel = 0
	row.LayoutOrder = order
	corner(row, 7)
	Ui.gild(row, 2)
	row.Parent = parent
	local badge = Ui.medal(row, "Badge", icon, tall - 4, color)
	badge.Position = UDim2.fromOffset(3, 2)
	return Ui.label(row, name, "0", UDim2.fromOffset(tall + 5, 2), UDim2.new(1, -tall - 12, 1, -4), tall * 0.62)
end

local statsFrame = find("StatsFrame") :: Frame?
if not statsFrame then
	local f = Instance.new("Frame")
	f.Name = "StatsFrame"
	f.Position = StatusBars.MoneyAt
	f.Size = UDim2.fromOffset(StatusBars.BarWidth, 25)
	f.BackgroundTransparency = 1
	f.Parent = bars.frame
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding = UDim2.new(0.5, -4, 1, 0), UDim2.fromOffset(8, 0)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = f
	statsFrame = f
end
local stats = statsFrame :: Frame
local kiLabel = (find("KiLabel") or statRow(stats, "KiLabel", "ki", C.ki, 1, 25)) :: TextLabel
local yenLabel = (find("YenLabel") or statRow(stats, "YenLabel", "yen", C.yen, 2, 25)) :: TextLabel

-- a janela Menu: tudo o que não é usado a todo momento
local menuFrame = Ui.window(gui, "MenuFrame", "Menu", 562, 404, C.accent)
local function menuSlot(name: string, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position, f.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	f.BackgroundTransparency = 1
	f.Parent = menuFrame
	return f
end
local rebirthLabel = (find("RebirthLabel") or statRow(menuSlot("RebirthSlot", 26, 24, 250, 34), "RebirthLabel", "rebirth", C.rebirth, 3, 34)) :: TextLabel
local powerLabel = (find("PowerLabel") or statRow(menuSlot("PowerSlot", 286, 24, 250, 34), "PowerLabel", "despertar", C.orange, 4, 34)) :: TextLabel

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
	bar.Size = UDim2.new(1, 0, 0, 20)
	Ui.trough(bar, 6)
	bar.Parent = menuSlot("ProgressSlot", 26, 68, 510, 20)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = C.rebirth
	fill.BorderSizePixel = 0
	corner(fill, 6)
	Ui.gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 170))
	fill.Parent = bar
	rebirthFill = fill
	rebirthBarText = Ui.label(bar, "Text", "", UDim2.fromOffset(0, 1), UDim2.new(1, 0, 1, -2), 14, Enum.TextXAlignment.Center)
	rebirthBarText.ZIndex = 2
	rebirthBar = bar
end

local menuGrid = menuSlot("ButtonsFrame", 26, 104, 510, 280)
local menuLayout = Instance.new("UIGridLayout")
menuLayout.CellSize = UDim2.fromOffset(120, 84)
menuLayout.CellPadding = UDim2.fromOffset(10, 10)
menuLayout.SortOrder = Enum.SortOrder.LayoutOrder
menuLayout.Parent = menuGrid
local function ensureButton(name: string, text: string, color: Color3, order: number, icon: string): TextButton
	local b = find(name) :: TextButton?
	if b then
		return b
	end
	local nb = button(name, text, color, UDim2.fromOffset(120, 84), menuGrid, icon)
	nb.LayoutOrder = order
	return nb
end
local rebirthButton = ensureButton("RebirthButton", "Rebirth", C.gray, 1, "rebirth")
local islandsButton = ensureButton("IslandsButton", "Ilhas", C.card, 2, "ilha")
local mapButton = ensureButton("MapButton", "Mapa", C.card, 3, "mapa")
local boatButton = ensureButton("BoatButton", "Barcos", C.card, 4, "barco")
local autoTrainButton = ensureButton("AutoTrainButton", "Auto-Treino", C.gray, 6, "autoTreino")
local autoFarmButton = ensureButton("AutoFarmButton", "Auto-Farm", C.gray, 7, "autoFarm")
local pvpButton = ensureButton("PvpButton", "PvP: Não", C.gray, 8, "pvp")
local statsButton = ensureButton("StatsButton", "Atributos", C.card, 9, "treino")
local graphicsButton = ensureButton("GraphicsButton", "Ajustes", C.card, 10, "graficos")
local adminButton = ensureButton("AdminButton", "ADM", C.red, 12, "adm") -- só aparece para administradores
adminButton.Visible = false

-- a Loja: girar poder, e atalhos para montarias, barcos e ilhas
local loja = require(Modules:WaitForChild("Janelas"):WaitForChild("Loja")).create(gui)
local spinButton = (find("SpinButton") or loja.spin) :: TextButton

-- barra de golpes no pé da tela (no toque ela mora junto dos botões de luta)
local hotbar, hotbarScale = box("Hotbar", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -28), UDim2.fromOffset(560, 160))
local trainButton = find("TrainButton") :: TextButton
if not trainButton then
	local b = Instance.new("TextButton")
	b.Name = "TrainButton"
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position, b.Size = UDim2.new(0.5, if touch then 0 else -242, 1, 0), UDim2.fromOffset(56, 56)
	corner(b, UDim.new(0.5, 0))
	BarraDeArtes.ring(b, Color3.fromRGB(255, 214, 150)).ZIndex = 2
	HudArte.put(b, "treino", 0.6)
	local caption = Ui.label(b, "Caption", "Treinar", UDim2.new(0.5, -28, 1, -4), UDim2.fromOffset(56, 17), 14, Enum.TextXAlignment.Center)
	caption.BackgroundColor3, caption.BackgroundTransparency = C.deep, 0.05
	caption.ZIndex = 7
	corner(caption, 5)
	Ui.gild(caption, 2)
	Ui.alive(b, nil, 1.1)
	b.Parent = hotbar
	trainButton = b
end

-- os botões de luta ficam juntos num canto; no celular o grupo vai para o lado do botão de pular
local combat, combatScale = box("CombatFrame", Vector2.new(1, 1), UDim2.fromScale(1, 1), UDim2.fromOffset(350, 240))
local punchButton = find("PunchButton") :: TextButton?
if touch and not punchButton then -- um botão de soco (segure para continuar a sequência). No computador é só clicar
	local n = Instance.new("TextButton")
	n.Name = "PunchButton"
	n.Text = ""
	n.AutoButtonColor = false
	n.BackgroundTransparency = 1
	n.AnchorPoint = Vector2.new(1, 1)
	n.Position, n.Size = UDim2.new(1, -24, 1, -22), UDim2.fromOffset(76, 76)
	corner(n, UDim.new(0.5, 0))
	BarraDeArtes.ring(n, Color3.fromRGB(255, 196, 140)).ZIndex = 2
	HudArte.put(n, "treino", 0.62)
	Ui.alive(n, nil, 1.05)
	n.Parent = combat
	punchButton = n
end
if touch then -- a bota da corrida desce para perto do soco
	bars.sprint.AnchorPoint = Vector2.new(1, 1)
	bars.sprint.Position, bars.sprint.Size = UDim2.new(1, -254, 1, -26), UDim2.fromOffset(58, 58)
	bars.sprint.Parent = combat
end

-- medidor do Despertar (Ctrl): em pé ao lado das barras; no toque, deitado em cima dos golpes
local awakenButton = find("AwakenButton") :: TextButton?
if not awakenButton then
	local b = Instance.new("TextButton")
	b.Name = "AwakenButton"
	b.AnchorPoint = if touch then Vector2.new(1, 1) else Vector2.zero
	b.Position = if touch then UDim2.new(1, -24, 1, -186) else UDim2.fromOffset(StatusBars.BarWidth + 9, 0)
	b.Size = if touch then UDim2.fromOffset(314, 20) else UDim2.fromOffset(25, 77)
	b.AutoButtonColor = false
	b.Text = ""
	Ui.trough(b, 7)
	b.Parent = if touch then combat else bars.frame
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint, fill.Position = Vector2.new(0, 1), UDim2.fromScale(0, 1)
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 170, 60)
	fill.BorderSizePixel = 0
	corner(fill, 7)
	Ui.gradient(fill, Color3.new(1, 1, 1), Color3.fromRGB(190, 120, 110))
	fill.Parent = b
	local eye = HudArte.put(b, "despertar", 1)
	eye.Size = UDim2.fromOffset(23, 23)
	eye.Position = if touch then UDim2.new(0, 16, 0.5, 0) else UDim2.new(0.5, 0, 0, 16)
	local t = Ui.label(b, "Text", "", if touch then UDim2.fromOffset(30, 1) else UDim2.new(0, 0, 1, -21), if touch then UDim2.new(1, -40, 1, -2) else UDim2.new(1, 0, 0, 17), if touch then 15 else 13, Enum.TextXAlignment.Center)
	t.TextStrokeTransparency = 0.2
	t.ZIndex = 4
	Ui.alive(b, b:FindFirstChild("Gold") :: UIStroke, 1.06)
	awakenButton = b
end
local awaken = awakenButton :: TextButton
local energyFill = awaken:FindFirstChild("Fill") :: Frame
local energyText = awaken:FindFirstChild("Text") :: TextLabel
require(Modules:WaitForChild("PlacaLutador")).mount(if touch then awaken else hotbar, if touch then UDim2.new(1, -4, 0, -3) else UDim2.new(0.5, 38, 1, -80),
	Vector2.new(if touch then 1 else 0.5, 1), if touch then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center)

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
	st.Thickness = 2.5
	st.Color = C.stroke
	st.Transparency = 0.2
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
-- aviso no topo
local notifyLabel = find("NotifyLabel") :: TextLabel?
if not notifyLabel then
	notifyLabel = label({ Name = "NotifyLabel", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), Size = UDim2.new(0.6, 0, 0, 28),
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
	f.BackgroundTransparency = 0
	f.Parent = gui
	Ui.ribbon(label({ Name = "Title", Text = "Despertando poder...", Parent = f }), 0)
	label({ Name = "ResultLabel", Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 0, 62), Text = "", Parent = f })
	label({ Name = "RarityLabel", Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 0, 26), Text = "", Parent = f })
	label({ Name = "InfoLabel", Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 20), Font = FONT_BODY, TextColor3 = C.muted, Text = "", Parent = f })
	gachaFrame = f
end
local gacha = gachaFrame :: Frame

-- painel de ilhas (centro)
local islandsFrame = find("IslandsFrame") :: Frame?
if not islandsFrame then
	local f = Ui.window(gui, "IslandsFrame", "Ilhas", 480, 286, C.green)
	local list = Instance.new("Frame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(24, 24)
	list.Size = UDim2.new(1, -48, 1, -44)
	list.BackgroundTransparency = 1
	list.Parent = f
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	islandsFrame = f
end
local islandsPanel = islandsFrame :: Frame

-- barra de chefe (topo): aparece perto de qualquer boss vivo; o Kraken é visto de longe
local bossBar = Instance.new("Frame")
bossBar.Name = "BossBar"
bossBar.AnchorPoint = Vector2.new(0.5, 0)
bossBar.Position = UDim2.new(0.5, if touch then 40 else 0, 0, 40)
bossBar.Size = UDim2.fromOffset(600, 22)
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
local bossName = label({ Name = "BossName", Position = UDim2.fromOffset(40, -33), Size = UDim2.new(1, -80, 0, 29), TextColor3 = Color3.fromRGB(255, 226, 170), Parent = bossBar })
local bossLife = label({ Name = "BossLife", Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 1, -6), ZIndex = 5, Parent = bossBar })
for x = 0, 1 do
	local skull = Ui.medal(bossBar, "Skull" .. x, "mascara", 40, C.red)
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
Net.Notify.OnClientEvent:Connect(function(text: any, color: any)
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
local function shakeScale(): number -- janela Ajustes > Tremor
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
	local lift = cameraLift + VigiaCliente.Imperfeito.Lift + VigiaCliente.Guardiao.Lift -- com a armadura, a câmera olha por cima dos ombros dela
	liftNow += (lift - liftNow) * 0.12
	if math.abs(lift - liftNow) < 0.02 then
		liftNow = lift
	end
	local knock = if impactBus then impactBus:offset() * shakeScale() else Vector3.zero
	local high = Vector3.new(0, liftNow, 0) + knock + CameraCine.rumble() * shakeScale()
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
	pop = kit.pop,
	freeze = function(time: number, target: any)
		Peso.Pausa.clash(player.Character, if typeof(target) == "Instance" and target:IsA("Model") then target else nil, time)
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
Net.PowerEffect.OnClientEvent:Connect(function(who: any, _: any, kind: any, pos: any)
	if who == player and typeof(pos) == "Vector3" and TAKEN[kind] then
		impactBus:hit({ pos = pos, received = true, target = player.Character, profile = TAKEN[kind], color = Color3.fromRGB(255, 94, 70) })
	end
end)
-- golpes que você acertou: o número e o impacto usam a cor do elemento
local ELEMENTS: { [string]: string } = { Fogo = "Fire", Gelo = "Ice", Raio = "Storm", Trovao = "Storm", fogo = "Fire", gelo = "Ice", veneno = "Poison" }
local TINTS = { Fire = Color3.fromRGB(255, 158, 82), Ice = Color3.fromRGB(102, 237, 255), Storm = Color3.fromRGB(223, 157, 255) }
Net.DamageIndicator.OnClientEvent:Connect(function(pos: any, amount: any, kind: any, crit: any, target: any, center: any, tag: any)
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
-- EFEITOS (Net.PowerEffect: Hit, Skill, EnemyDown, Spin, Rebirth)
--------------------------------------------------------------------------------
Vfx.start(fxFolder)
Peso.Espada.start()
Peso.Lutas.start()

local function screenFlash(color: Color3, strength: number)
	flash.BackgroundColor3 = color
	flash.BackgroundTransparency = 1 - strength * Peso.Ajustes.flash() -- janela Ajustes > Clarões
	tween(flash, 0.45, { BackgroundTransparency = 1 })
end

-- Soco de câmera: abre o campo de visão e volta (somado com a corrida e a esquiva no CameraFov)
local CameraFov = require(Modules:WaitForChild("CameraFov"))
local punchFov = CameraFov.punch

-- Quadro de impacto: a tela escurece e perde a cor por um instante, e o golpe salta aos olhos
local impactGrade = Instance.new("ColorCorrectionEffect")
impactGrade.Name = "ImpactFrame"
impactGrade.Parent = game:GetService("Lighting")
-- com `point` e `color` a tela vira o desenho de impacto na cor do golpe, e o corpo de quem bateu segura a pose
local function impactFrame(power: number, point: Vector3?, color: Color3?)
	if shakeScale() == 0 then
		return -- quem desligou o tremor também não vê o clarão
	end
	if point and color then
		Peso.Quadros.strike(point, color, if power >= 1 then 3 elseif power >= 0.6 then 2 else 1)
		Peso.Pausa.clash(player.Character, nil, 0.05 + 0.08 * power)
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
	if fx == VfxCeifa then -- os quadros de impacto do santuário: para quem abriu e para quem vai ficar dentro
		task.delay(math.max(0, charge - Peso.Santuario.Lead), function()
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if opening[who] == serial and (mine or root and root:IsA("BasePart") and (root.Position - pos).Magnitude <= tech.Radius) then
				Peso.Santuario.play(function()
					return opening[who] == serial
				end)
			end
		end)
	end
	task.delay(charge, function()
		if opening[who] ~= serial then
			return
		end
		fx.domain(who, pos, dir, tech.Radius, tech.Duration)
		if fx == VfxCeifa then
			task.spawn(Peso.Santuario.song, pos, tech.Radius, tech.Duration, function(): boolean
				return opening[who] == serial
			end)
		end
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

-- COLOSSO: sinal de mão, o guerreiro cresce em volta e quem usou fica na testa dele. No chão nada muda para o servidor:
-- só o desenho do avatar sobe (HeroMoves), então colisão, distância e golpes continuam certos.
local titanOf: { [any]: number } = {}
local zoomBefore: { number }? = nil
local function titanCamera(on: boolean)
	cameraLift = if on then Colosso.Height * 0.68 else 0
	if on and not zoomBefore then
		zoomBefore = { player.CameraMinZoomDistance, player.CameraMaxZoomDistance }
		player.CameraMaxZoomDistance = 540
		player.CameraMinZoomDistance = 225 -- leva a câmera para longe e depois solta a roda do mouse
		task.delay(0.3, function()
			if zoomBefore then
				player.CameraMinZoomDistance = 26
			end
		end)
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
	if core and root and root:IsA("BasePart") then -- desce da testa até o chão
		local from = root.CFrame:PointToObjectSpace(core)
		HeroMoves.play(model, function(t)
			return HeroPose.hover(t, from * (1 - math.clamp(t / 0.4, 0, 1) ^ 2) / (root.Size.Y / 2))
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
			{ At = charge, Eye = at(-22 * Colosso.Grow, 2 * Colosso.Grow, -46 * Colosso.Grow), Look = at(0, 14 * Colosso.Grow, 0), Fov = 66, Cut = true },
			{ At = charge + 1.1, Eye = at(-15 * Colosso.Grow, 1 * Colosso.Grow, -58 * Colosso.Grow), Look = at(0, 31 * Colosso.Grow, 0), Fov = 72 },
			{ At = charge + 1.75, Eye = at(-9 * Colosso.Grow, 34 * Colosso.Grow, -34 * Colosso.Grow), Look = at(0, 36 * Colosso.Grow, 0), Fov = 60 },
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
		end, pos, tech.Duration + 0.5, ArtesClient.tread(mine))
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
			task.delay(4, ArtesClient.preload, who == player)
		elseif who:GetAttribute("EquippedPower") == "ArcoVoltaico" then
			task.delay(3, VigiaCliente.preload, who == player)
		elseif who:GetAttribute("EquippedPower") == "Cavaleira" then
			task.delay(2, Peso.Saber.preload)
		elseif who:GetAttribute("EquippedPower") == "Berserque" then
			task.delay(2, Peso.Guts.preload)
		elseif who:GetAttribute("EquippedPower") == "Hipnose" then
			task.delay(2, Peso.Pecas.preload, "Aizen")
		elseif who:GetAttribute("EquippedPower") == "Estuario" then
			task.delay(2, Peso.Pecas.preload, "Tanjiro")
		elseif who:GetAttribute("EquippedPower") == "Ruptura" or who:GetAttribute("EquippedPower") == "CeifaLunar" then -- quem está por perto também vê os quadros do domínio
			task.delay(2, Peso.Santuario.preload)
			task.delay(2.5, Peso.Sukuna.preload)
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
		if ability.Dominio then -- expansão de domínio: a mesma cena de sinal, câmera e cúpula do VfxInfinito (Gojo) ou do VfxCeifa (Sukuna)
			local shrine = power.Id == "Ruptura"
			local fx: any = if shrine then VfxCeifa else VfxInfinito
			if more == "fim" then
				opening[who] = nil
				fx.endDomain(who)
			elseif type(more) ~= "string" then
				expand(who, mine, power, { Name = ability.Name, Sign = if shrine then "Selo" else "Cruzados", Color = if shrine then Color3.fromRGB(130, 10, 22) else Color3.fromRGB(110, 50, 200), Charge = if type(time) == "number" then time else ability.CastTime,
					Radius = if type(more) == "number" then more else ability.Size, Duration = ability.Duration } :: any, fx, pos, dir)
			end
			return
		end
		local model = heroOf(who)
		local kit = PowerConfig.kit(power.Id)
		VfxElementos.play({ element = if kit then kit.Element else "Energia", ability = ability, c = power.AuraColor, hot = power.SecondaryColor, model = model, pos = pos, dir = dir, more = more, time = time, mine = if mine then lens else nil })
		if type(more) == "string" then
			if ability.Slot == "V" and not mine then
				tremor(pos, 1.2, 0.4)
			end
			return -- continuação de um golpe que já começou
		end
		Audio.say(ability.Id, if mine then nil else pos) -- a fala do personagem, quando este golpe tem uma
		if ability.Shape ~= "Coreo" then -- o golpe coreografado tem os próprios sons, no tempo certo
			soundAt(Audio.of(ability.Id, if power.Id == "BestaInterior" then "Besta" elseif kit then (kit :: any).Sound or kit.Element else "Energia"), pos, if mine then 0.7 else 0.5)
			if ability.Id == "ChuteExplosivo" then
				soundAt("Chute", pos, 0.7)
			elseif power.Weapon then
				soundAt("Lamina", pos, 0.6)
			end
		end
		if power.Weapon then
			Peso.Espada.swing(model, ability.CastTime + ability.Hits * ability.Interval + 0.4)
		end
		if ability.Breaks then
			VfxElementos.warn(model, math.min(2, if type(time) == "number" then time else ability.CastTime))
		end
		local cast = ability.CastTime
		local pose = if ability.Slot == "V" and ability.Shape == "Lane" then MovePose.raise else POSE[ability.Shape]
		-- cada golpe tem a sua animação; as poses por formato são só para um golpe novo que ainda não tenha
		local still = ability.Shape == "Dash" and type(time) == "number"
		if ability.Corre then
			-- a pose da corrida é do ArcoArtes: dura até o golpe tocar em alguém
		elseif PosePoderes.play(model, power.Id, ability.Id, if still then time elseif ability.Shape == "Blink" then 0.16 else cast, { Hits = ability.Hits, Interval = ability.Interval }) then
			-- pronto
		elseif pose then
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
				if power.Free and not ability.Cena then -- a cena longa tem a própria câmera
					Peso.Cine.final(pos, dir, cast, VigiaCliente.Guardiao.giant(player))
				end
			else
				playSound("Skill", 0.7)
				notify(ability.Name .. "!", power.AuraColor)
			end
		end
	end
end

-- `charge` = carga de 0 a 1 (segurar o golpe): só aumenta o desenho; o tamanho e o dano de verdade já saíram do servidor
local function specialEffect(who: any, mine: boolean, power: GameConfig.Power, kind: string, pos: Vector3, extra: any, more: any, time: any, charge: number)
	local grow = Peso.Tamanho.size(charge)
	if RegenteClient.play(who, mine, power, kind, pos, extra) then
		return
	end
	local ability = PowerConfig.ability(power.Id, kind)
	if ability and typeof(extra) == "Vector3" then
		elementEffect(who, mine, power, Peso.Tamanho.grown(ability, charge), pos, extra, more, time)
		return
	end
	if ArtesClient.play(who, mine, power, kind, pos, extra, more, time) then
		return
	end
	local fx = SPECIAL[power.Id] or VfxInfinito
	if kind == "Infinity" and typeof(extra) == "Vector3" then
		VfxInfinito.barrier(pos, extra, power.InfinityRadius or 8, false)
	elseif kind == "Pull" and power.Pull then
		VfxInfinito.pull(pos, power.SkillRadius * grow, power.Pull.Time)
		local posed = PosePoderes.play(heroOf(who), power.Id, "Skill", power.Pull.Time)
		if mine then
			if not posed then
				swing()
			end
			playSound("Skill", 0.7)
			notify(power.SkillName .. "!", power.AuraColor)
			task.delay(power.Pull.Time, function()
				impactFrame(0.7, pos, power.AuraColor)
				shake(1.1, 0.35)
				punchFov(-6, 0.4)
			end)
		end
	elseif kind == "Merge" and power.Projectile and typeof(extra) == "Vector3" then
		if fx == VfxInfinito then -- Vazio Roxo: a cena, a câmera e o som ficam no módulo VfxVazio
			local wait = power.Projectile.Charge
			HeroMoves.play(heroOf(who), function(t)
				return HeroPose.void(if t < wait then t / wait else 1 + (t - wait))
			end, wait + 1, true)
			if mine then
				faceTowards(extra)
				notify(power.UltimateName .. "!", power.SecondaryColor :: any)
			end
			fx.merge(pos, extra, power.UltimateLength, power.UltimateWidth * grow, wait, power.Projectile.Speed, if mine then VOID_STAGE else nil)
			return
		end
		fx.merge(pos, extra, power.UltimateLength, power.UltimateWidth * grow, power.Projectile.Charge, power.Projectile.Speed, who)
		local posed = PosePoderes.play(heroOf(who), power.Id, "Merge", power.Projectile.Charge)
		if mine then
			faceTowards(extra)
			cutIn(power.UltimateName, power.Name, power.SecondaryColor)
			playSound("Ultimate", 0.9)
			task.delay(power.Projectile.Charge, function()
				if not posed then
					swing()
				end
				impactFrame(1, pos + extra * 12, power.SecondaryColor)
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
					fx.repel(pos, extra, tech.Radius * grow, tech.Charge, tech.Speed)
					local posed = PosePoderes.play(heroOf(who), power.Id, tech.Id, tech.Charge)
					if mine then
						faceTowards(extra)
						if not posed then
							swing()
						end
						playSound("Skill", 0.8)
						notify(tech.Name .. "!", tech.Color)
						task.delay(tech.Charge + extra.Magnitude / tech.Speed, function()
							impactFrame(0.7, pos + extra, tech.Color) -- Vermelho e Fuga: a explosão no fim do caminho
							shake(1.4, 0.4)
							punchFov(8, 0.4)
						end)
					end
				end
			end
		end
	end
end

Peso.Socos = { [1] = "Punch1", [2] = "Punch2", [3] = "Punch3", [5] = "Punch4" } -- no R6, os golpes desenhados no Blender
Peso.Lado = setmetatable({}, { __mode = "k" }) :: any -- uma sequência começa pela esquerda e a seguinte pela direita, no espelho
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
	local luta = Peso.Lutas.of(who) -- lutador com jeito próprio de lutar
	local blade = if (luta or Peso.Espada.has(model)) and not (seated and final) then Peso.Espada.golpe(move, step, luta) else nil -- quem usa espada corta em vez de socar
	if model and step == 1 then
		Peso.Lado[model] = not Peso.Lado[model]
	end
	local other = model ~= nil and Peso.Lado[model] == true and not blade and HeroMoves.r6(model)
	local left = step % 2 == 0
	if not blade and HeroMoves.r6(model) then -- no R6 o primeiro soco é de esquerda; no espelho, de direita
		left = (step % 2 == 1) ~= other
	end
	local cuts = if blade and (Peso.Espada.has(model) or luta and luta.Livre) then (luta and luta.Clips or Peso.Espada.Clips) else nil -- espada na mão, no R6: a animação do arquivo do dono
	local posed = cuts ~= nil and not seated and HeroMoves.clip(model, cuts[step], nil, true) or not blade and not seated and Peso.Socos[step] ~= nil and HeroMoves.clip(model, Peso.Socos[step] .. (if other then "B" else ""), time, final) or HeroMoves.play(model, function(t)
		if seated and final then
			return HeroPose.combo(4, t / HeroPose.ComboTime) -- no barco não dá para saltar
		end
		return if blade then blade(t) else HeroPose.golpe(move, pose, t)
	end, if seated and final then HeroPose.ComboTime else time, final)
	local beast = model ~= nil and Peso.Caudas.worn(model) -- a forma de quatro caudas luta com as garras dela
	if posed and model and not cuts and not beast then -- a mão ou o pé deste golpe risca o ar
		Peso.Rastro.play(model, color, math.min(time, 0.45), if luta then luta.Limbs[step] elseif step == 3 and not blade and HeroMoves.r6(model) then { if other then "RightFoot" else "LeftFoot" } elseif step == 3 or final then nil else { if left then "LeftHand" else "RightHand" })
	end
	if blade then
		Peso.Espada.swing(model, if final then move.Delay + 0.12 elseif move.Hits > 1 then move.Hits * move.Interval else 0.24)
		soundAt(if luta then luta.Sound else "Lamina", from, if mine then 0.6 else 0.35, 1.12 - step * 0.04)
	end
	if beast then
		soundAt("FeraGarra", from, if mine then 0.7 else 0.4, 1.08 - step * 0.04)
	end
	;(if beast then Peso.Fera.luta(model) elseif blade then (if luta then luta.Draw else Peso.Espada.efeito) else VfxSocos.golpe)(where, pos, step, color, false, function(center)
		if mine then
			Peso.Quadros.strike(center, color, 2)
			screenFlash(Color3.new(1, 1, 1), 0.45)
			punchFov(5, 0.32)
			playSound("Ultimate", 0.8, 0.7)
		end
	end)
	if landed and not beast then
		Peso.Lutas.bate(who, from, pos, step, move.Delay + 0.1)
	end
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

-- QUEDA e FINALIZAÇÃO: dano, alcance e recarga são do servidor; aqui ficam a pose, a descida do próprio corpo e os efeitos
local closers = {}
local function bodyOf(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end
function closers.Aerial(who: any, mine: boolean, _pos: Vector3, color: Color3, spot: any, time: any)
	if typeof(spot) ~= "Vector3" or type(time) ~= "number" then
		return
	end
	HeroMoves.play(heroOf(who), function(t)
		return HeroPose.dive(if t < time then t / time else 1 + (t - time) / 0.5)
	end, time + 0.5, true)
	VfxSocos.queda(follow(who), spot, time, color, function(center)
		if mine then
			impactFrame(0.5, center, color)
			shake(1.1, 0.25)
			punchFov(5, 0.28)
			playSound("Slam", 0.75, 1.1)
		elseif Vfx.kit.visible(center) then
			playSound("Slam", 0.25, 1.1)
		end
	end)
	if mine then
		nextSwing = lastSent + GameConfig.Chain[#GameConfig.Chain].Time + 0.02
		playSound("Dash", 0.7, 0.8)
		local root = bodyOf()
		if root and not root.Anchored then
			root.AssemblyLinearVelocity = (spot + Vector3.new(0, 3, 0) - root.Position) / math.max(time, 0.08)
		end
	end
end
function closers.Finish(who: any, mine: boolean, pos: Vector3, color: Color3, foe: any)
	local delay = GameConfig.Finisher.Delay
	local model = heroOf(who)
	HeroMoves.play(model, function(t)
		return HeroPose.finish(if t < delay then t / delay else 1 + (t - delay) / 0.45)
	end, delay + 0.5, true)
	VfxSocos.finalizar(follow(who), pos, color, function(center)
		if typeof(foe) == "Instance" and foe:IsA("Model") and foe.Parent and Vfx.kit.visible(center) then -- a silhueta do alvo acende por um instante
			local flash = Instance.new("Highlight")
			flash.FillColor, flash.OutlineColor, flash.FillTransparency = Color3.new(1, 1, 1), color, 0.1
			flash.Adornee = foe
			flash.Parent = fxFolder
			Vfx.kit.tween(flash, 0.3, { FillTransparency = 1, OutlineTransparency = 1 })
			task.delay(0.32, flash.Destroy, flash)
		end
		if mine then
			Peso.Quadros.strike(center, color, 2)
			Peso.Pausa.clash(model, if typeof(foe) == "Instance" and foe:IsA("Model") then foe else nil, 0.13)
			shake(1.4, 0.3)
			punchFov(9, 0.4)
			playSound("Break", 0.6, 0.8)
			playSound("Crit", 0.9, 0.7)
		end
	end)
	if mine then
		nextSwing = lastSent + GameConfig.Chain[#GameConfig.Chain].Time + 0.02
		playSound("Skill", 0.4, 1.4)
		local root = bodyOf()
		if root then
			faceTowards(pos - root.Position)
		end
	end
end

local stageTools: ArtesClient.Stage = {
	notify = notify, cutIn = cutIn, sound = playSound, flash = screenFlash, shake = shake, punch = punchFov, face = faceTowards, hero = heroOf,
	giant = function(who: any): boolean
		return titanOf[who] ~= nil and Colosso.active(who)
	end,
	rest = function(time: number)
		nextSwing = math.max(nextSwing, os.clock() + time)
	end,
}
ArtesClient.start(stageTools)
RegenteClient.start(stageTools)
VigiaCliente.start({ lift = function(studs: number)
	cameraLift = studs
end, sound = playSound, rest = stageTools.rest, face = faceTowards, step = ArtesClient.step, notify = notify, cutIn = cutIn, flash = screenFlash })
VigiaCliente.Imperfeito.start({ rest = stageTools.rest, face = faceTowards })
VigiaCliente.Guardiao.start({ rest = stageTools.rest, face = faceTowards })

-- os dois Despertares do Shinra: a cena (corpo, efeitos e câmera) e o contorno na cor da forma, que sai quando ela acaba
function Peso.shinra(who: any, mine: boolean, second: boolean)
	local char: Model? = typeof(who) == "Instance" and who.Character or nil
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root or not root:IsA("BasePart") or not (mine or Vfx.kit.visible(root.Position)) then
		return
	end
	local scene = Peso.Bansho
	local lens = if mine then { shake = shake, flash = screenFlash, cine = player:GetAttribute("Shake") ~= "Zero" and not require(Modules:WaitForChild("Ajustes")).calm() } else nil
	local time = if second then scene.Time else scene.Azul
	if second then
		scene.play(who, char, lens)
	else
		scene.azul(who, char, lens)
	end
	if mine and player:GetAttribute("Shake") ~= "Zero" then
		local body = CFrame.lookAt(root.Position, root.Position + root.CFrame.LookVector * Vector3.new(1, 0, 1))
		Peso.Cine.play(if second then scene.shots(body, char) else scene.azulShots(body), time)
	end
	task.delay(time, function()
		local function on(): boolean
			return char.Parent ~= nil and who.Character == char and who:GetAttribute("Awakened") == true and (who:GetAttribute(GameConfig.Banshoman.Attribute) == true) == second
		end
		if not on() then
			return
		end
		local rim = Instance.new("Highlight")
		rim.Name, rim.DepthMode = "FormaDesperta", Enum.HighlightDepthMode.Occluded
		rim.OutlineColor = if second then Color3.fromRGB(255, 232, 170) else Color3.fromRGB(70, 170, 255)
		rim.FillColor, rim.FillTransparency, rim.OutlineTransparency = rim.OutlineColor, if second then 1 else 0.86, if second then 0.45 else 0.2
		rim.Parent = char
		while rim.Parent and on() and not (not second and char:GetAttribute("EmCena")) do
			task.wait(0.25)
		end
		rim:Destroy()
	end)
end

Net.PowerEffect.OnClientEvent:Connect(function(who: any, powerId: any, kind: any, pos: any, extra: any, landed: any, time: any, charge: any)
	local mine = who == player
	local power = type(powerId) == "string" and GameConfig.getPower(powerId) or nil
	charge = if type(charge) == "number" then math.clamp(charge, 0, 1) else 0
	local color = power and power.AuraColor or Color3.fromRGB(255, 255, 255)
	if kind == "Hit" and typeof(pos) == "Vector3" then
		local attacker = typeof(who) == "Instance" and who:IsA("Player") and GameConfig.getPower(who:GetAttribute("EquippedPower")) or nil
		local step = if type(extra) == "number" then math.clamp(math.floor(extra), 1, #GameConfig.Chain) else 1
		fight(who, mine, pos, step, landed == true, if attacker then (GameConfig.cores(attacker, who:GetAttribute("Awakened") == true)) else Color3.fromRGB(255, 240, 200))
	elseif type(kind) == "string" and closers[kind] and typeof(pos) == "Vector3" then
		local attacker = typeof(who) == "Instance" and who:IsA("Player") and GameConfig.getPower(who:GetAttribute("EquippedPower")) or nil
		closers[kind](who, mine, pos, if attacker then (GameConfig.cores(attacker, who:GetAttribute("Awakened") == true)) else Color3.fromRGB(255, 240, 200), extra, landed)
	elseif kind == "VigiaArte" then
		if typeof(pos) == "Vector3" and typeof(extra) == "Vector3" and typeof(who) == "Instance" and who:IsA("Player") then
			VigiaCliente.art(who, pos, extra, landed)
		end
	elseif kind == "ImperfeitoSoco" then
		if typeof(pos) == "Vector3" and typeof(extra) == "Vector3" and typeof(who) == "Instance" and who:IsA("Player") then
			VigiaCliente.Imperfeito.punch(who, pos, extra, if landed == 2 then 2 else 1)
		end
	elseif kind == "DonoSoco" then
		if typeof(pos) == "Vector3" and typeof(extra) == "Vector3" and typeof(who) == "Instance" and who:IsA("Player") then
			VigiaCliente.Guardiao.punch(who, pos, extra, if landed == 2 then 2 else 1)
		end
	elseif kind == "VigiaSlash" then
		if typeof(pos) == "Vector3" and typeof(extra) == "Vector3" and typeof(who) == "Instance" and who:IsA("Player") then
			VigiaCliente.slash(who, pos, extra, if type(landed) == "number" then landed else 1)
		end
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
			special.skill(pos, power.SkillRadius * Peso.Tamanho.size(charge))
		else
			local big = table.clone(power)
			big.SkillRadius *= Peso.Tamanho.size(charge)
			Vfx.skill(big, pos)
		end
		local posed = PosePoderes.play(heroOf(who), power.Id, "Skill", 0)
		if mine then
			if not posed then
				swing()
			end
			playSound("Skill", 0.7)
			shake(0.9, 0.3)
			punchFov(6, 0.35)
			impactFrame(0.45, pos, color)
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
		local big = table.clone(power)
		big.UltimateWidth *= Peso.Tamanho.size(charge)
		Vfx.ultimate(big, pos, extra)
		local posed = PosePoderes.play(heroOf(who), power.Id, "Ultimate", 0.25)
		if not mine then
			soundAt("Ultimate", pos, 0.6)
		end
		if mine then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + extra)
			end
			if not posed then
				swing()
			end
			cutIn(power.UltimateName, power.Name, color)
			playSound("Ultimate", 0.9)
			task.delay(0.25, function()
				impactFrame(1, pos + extra * 14, color)
				screenFlash(power.SecondaryColor, 0.25)
				punchFov(14, 0.6)
				shake(1.6, 0.55)
			end)
		end
	elseif (kind == "Awaken" or kind == "Awaken2") and power and power.Id == GameConfig.Banshoman.Power and not titanOf[who] then -- Shinra: as duas cenas são do CenaBansho, sem título
		Peso.shinra(who, mine, kind == "Awaken2")
	elseif kind == "Awaken" and typeof(pos) == "Vector3" and power then
		local gear = power.Id == "MolaRubra" and require(Modules:WaitForChild("CenaGear5")) or nil
		local bankai = typeof(who) == "Instance" and not titanOf[who] and Peso.Cenas[power.Id] or nil
		if bankai then -- a cena do arquivo do dono: nada do jogo por cima, nem título na tela
			if who.Character and (mine or Vfx.kit.visible(pos)) then
				bankai.play(who, who.Character, if mine then { shake = shake, flash = screenFlash } else nil)
			end
			local root = mine and player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and player:GetAttribute("Shake") ~= "Zero" then
				Peso.Cine.play(bankai.shots(CFrame.lookAt(root.Position, root.Position + root.CFrame.LookVector * Vector3.new(1, 0, 1))), bankai.Time)
			end
		elseif not gear then -- a cena do Gear 5 tem os próprios efeitos, todos claros
			Vfx.awaken(power, pos)
		end
		if gear and typeof(who) == "Instance" and who.Character and (mine or Vfx.kit.visible(pos)) then
			gear.play(who, who.Character, if mine then { shake = shake, flash = screenFlash } else nil)
		end
		local ficha=PowerConfig.Expansao[power.Id]
		if ficha and typeof(who)=="Instance" and who:IsA("Player") then
			local avatar=who.Character
			if avatar then
				local rim=Instance.new("Highlight")
				rim.Name="FormaDesperta"
				rim.Enabled=not bankai
				rim.DepthMode=Enum.HighlightDepthMode.Occluded
				rim.FillColor=if ficha.Index==3 then Color3.fromRGB(45,0,4) elseif ficha.Index==12 then Color3.fromRGB(19,6,34) else power.AuraColor
				rim.FillTransparency=if ficha.Index==5 then .97 elseif ficha.Index==3 then .38 else .76
				rim.OutlineColor=if ficha.Index==5 then Color3.fromRGB(255,236,177) else power.AuraColor
				rim.OutlineTransparency=.23
				rim.Parent=avatar
				game:GetService("Debris"):AddItem(rim, GameConfig.awakenTime(power.Id) * 2 + 5) -- quem apaga é o fim do Despertar, logo abaixo
				task.spawn(function()
					task.wait(if bankai then bankai.Time else .6)
					rim.Enabled=true
					while rim.Parent and who.Character==avatar and who:GetAttribute("Awakened") do task.wait(.25) end
					rim:Destroy()
				end)
			end
		end
		if not titanOf[who] and not bankai then -- dentro do gigante o corpo flutua: não larga essa pose
			PosePoderes.play(heroOf(who), power.Id, "Awaken", if gear then gear.Time else .28)
		end
		if mine and not bankai then
			if not gear then -- a cena do Gear 5 é limpa, sem título
				cutIn(if ficha then ficha.Despertar else "DESPERTAR!", power.Name .. "  ·  dano x" .. GameConfig.Awakening.DamageMultiplier, color)
				screenFlash(Color3.new(1, 1, 1), 0.8)
				playSound("Awaken", 0.9)
				shake(1.4, 0.6)
			end
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local body = root and root.CFrame
			if body and not titanOf[who] and player:GetAttribute("Shake") ~= "Zero" then -- câmera curta: o rosto de baixo e o recuo com a energia abrindo
				local function at(x: number, y: number, z: number): Vector3
					return body * Vector3.new(x, y, z)
				end
				if gear then
					Peso.Cine.play(gear.shots(body), gear.Time)
				else
					Peso.Cine.play({
					{ At = 0, Eye = at(-2.4, 0.2, -5), Look = at(0, 1.4, 0), Fov = 44, Roll = -5, Cut = true },
					{ At = 0.42, Eye = at(-1.6, 0, -5.6), Look = at(0, 1.6, 0), Fov = 40, Roll = -3 },
					{ At = 0.43, Eye = at(5, -1.4, -9), Look = at(0, 2, 0), Fov = 66, Roll = 4, Cut = true },
					{ At = 1.1, Eye = at(7, 0.6, -13), Look = at(0, 2.6, 0), Fov = 72 },
				}, 1.15)
				end
			end
		end
	elseif kind == "BossSlam" and typeof(pos) == "Vector3" and typeof(extra) == "Vector3" then
		local radius, force = extra.X, extra.Y
		Vfx.bossSlam(pos, radius)
		Peso.Solo.play({ Position = pos, Radius = radius * 0.62, Intensity = 1.4, Duration = 2.4, Glow = Color3.fromRGB(255, 120, 50) })
		soundAt("Slam", pos, 0.9)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local away = root.Position - pos
			local flat = Vector3.new(away.X, 0, away.Z)
			local mineNow = GameConfig.getPower(player:GetAttribute("EquippedPower") :: any)
			if flat.Magnitude <= radius and ((player:GetAttribute("ShieldUntil") or 0) :: number) > workspace:GetServerTimeNow() then
				shake(0.5, 0.2) -- de guarda: a onda não empurra
			elseif flat.Magnitude <= radius and root.Anchored then
				shake(0.4, 0.2) -- preso numa cena ou preparando um golpe: sem isto ele saía voando quando fosse solto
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
	elseif kind == "KrakenSlam" or kind == "KrakenRoar" or kind == "KrakenSweep" or kind == "KrakenGulp" then -- o KrakenClient desenha; aqui só o tremor da tela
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
		specialEffect(who, mine, power, kind, pos, extra, landed, time, charge)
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
			b = button("Island_" .. island.Id, "", C.gray, UDim2.new(1, 0, 0, 50), list)
			b.LayoutOrder = island.Order
			b.TextXAlignment = Enum.TextXAlignment.Left
			islandRows[island.Id] = b
			b.Activated:Connect(function()
				if unlocked(island.Id) then
					Net.TeleportRequest:FireServer(island.Id)
					HudWindows.close()
				else
					local res = Net.UnlockIsland:InvokeServer(island.Id)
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
			bb.Text = string.format("%s  ·  Precisa de %d Rebirth(s)", island.Name, island.RebirthsRequired)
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
	awakenGrade.Enabled = awakened
	awakenGrade.TintColor = Color3.new(1, 1, 1):Lerp(color, 0.05) -- quase neutro: a cor do poder não toma a tela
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
	Ui.tween(rebirthFill, 0.3, { Size = UDim2.fromScale(frac, 1) })
	bars.rebirth(frac, if frac >= 1 then "REBIRTH PRONTO" else string.format("REBIRTH %d%%", math.floor(frac * 100)))
	side.badge("MenuButton", if frac >= 1 then "REBIRTH" else nil)
	side.badge("LojaButton", if yen >= GameConfig.Gacha.SpinCost then "GIRAR" else nil)
	local points = attr("StatPoints", 0) :: number
	local prizes = attr("JourneyReady", 0) :: number
	side.badge("JornadaButton", if prizes > 0 then tostring(prizes) else nil)
	side.badge("ArvoreButton", if points > 0 then "+" .. points else nil)
	loja.refresh(yen)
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

for _, name in ipairs({ "Ki", "Yen", "Rebirths", "EquippedPower", "UnlockedIslands", "AutoTrain", "AutoFarm", "DataLoaded", "StatPoints" }) do
	player:GetAttributeChangedSignal(name):Connect(refresh)
end
lastKi = attr("Ki", 0)
refresh()

--------------------------------------------------------------------------------
-- ARTES: barra de ícones no pé da tela. Com um gigante em campo ela mostra os golpes dele
--------------------------------------------------------------------------------
local arts = {} :: { bar: BarraDeArtes.Bar, now: () -> { any }, use: (id: string) -> () }
do
	local lists: { [string]: { any } } = {} -- as técnicas além das duas dos botões, por poder
	function arts.now(): { any }
		if titanOf[player] and (attr("TitanUntil", 0) :: number) > workspace:GetServerTimeNow() then
			return GameConfig.Arsenal
		elseif VigiaCliente.riding(player) then
			return VigiaCliente.bar()
		end
		local id = attr("EquippedPower", GameConfig.DefaultPowerId) :: string
		if not lists[id] then
			local power = GameConfig.getPower(id)
			lists[id] = table.move(power and power.Techniques or {}, if PowerConfig.slot(id, "X", false) then 1 else 3, 20, 1, {}) -- com X e C próprios, todas ficam aqui
			for i, item in ipairs(lists[id]) do -- o desenho colorido de cada arte deste poder
				lists[id][i] = table.clone(item)
				lists[id][i].Cor = HudArte.color(item.Id, id)
			end
		end
		if attr("ImperfeitoFase", 0) == 2 then -- o guardião de ossos já virou armadura: o botão mostra a armadura
			local other = lists[id .. "+"]
			if not other then
				other = table.clone(lists[id])
				for i, item in ipairs(other) do
					if item.Id == "GuardiaoImperfeito" then
						other[i] = table.clone(item)
						other[i].Cor = "ArmaduraDesperta"
					end
				end
				lists[id .. "+"] = other
			end
			return other
		end
		if id == "Vendaval" then -- a tecla G é uma só: no Modo Rikudou ela mostra a Kurama; na forma de Quatro Caudas, ninguém; fora deles, o Gamabunta
			local alone = attr("QuatroCaudas", false) == true
			local hidden = if alone or attr("Rikudou", false) == true then "Gamabunta" else "Kurama"
			local key = id .. (if alone then "4" else hidden)
			local other = lists[key]
			if not other then
				other = {}
				for _, item in ipairs(lists[id]) do
					if item.Id ~= hidden and not (alone and item.Id == "Kurama") then
						table.insert(other, item)
					end
				end
				lists[key] = other
			end
			return other
		end
		return lists[id]
	end
	function arts.use(id: string)
		for _, item in ipairs(arts.now()) do
			if item.Id == id then
				local ready = workspace:GetServerTimeNow() >= (attr(id .. "ReadyAt", 0) :: number)
				if ready then
					Net.TechniqueRequest:FireServer(id, camera.CFrame.LookVector)
				end
				arts.bar.pop(id, ready)
			end
		end
	end
	arts.bar = BarraDeArtes.create(if touch then combat else hotbar, touch, arts.use)
end

--------------------------------------------------------------------------------
-- GOLPES DO PODER: Z rápida, X movimento, C área, V suprema, F utilitária (PowerConfig + o que o poder já tinha).
--------------------------------------------------------------------------------
local moves = {} :: { bar: BarraDeArtes.Bar, now: () -> { any }, use: (slot: string) -> (), press: (slot: string) -> boolean, key: Enum.KeyCode? }
do
	local lists: { [string]: { any } } = {}
	local slots = table.clone(PowerConfig.Order) :: { string }
	function moves.now(): { any }
		local powerId = attr("EquippedPower", GameConfig.DefaultPowerId) :: string
		local awake = attr("Awakened", false) == true
		local id, mode = powerId .. (if awake then "+" else ""), GameConfig.kitOf(player)
		id ..= mode or ""
		if not lists[id] then
			local power = GameConfig.getPower(powerId) or GameConfig.getPower(GameConfig.DefaultPowerId) :: any
			local list = {}
			for i, slot in ipairs(if power.SemGolpes then {} else PowerConfig.Order) do -- sem habilidades: nenhum botão
				local a = PowerConfig.slot(powerId, slot, awake, mode)
				local tech = power.Techniques and ((slot == "X" and power.Techniques[1]) or (slot == "C" and power.Techniques[2]))
				local item: any = { Slot = slot, Key = PowerConfig.Keys[slot], Color = (GameConfig.cores(power, awake)) }
				if a then
					item.Id, item.Label, item.Cooldown = a.Id, a.Label, a.Cooldown
				elseif tech then
					item.Id, item.Label, item.Cooldown, item.Color, item.Alt = tech.Id, tech.Label, tech.Cooldown, tech.Color, tech.Key
					item.Locked = tech.Awake and not awake -- só no Despertar: fica apagado na barra
				elseif slot == "V" then
					item.Id, item.Label, item.Cooldown, item.Color = "Ultimate", string.split(power.UltimateName, " ")[1], power.UltimateCooldown, power.SecondaryColor
				else
					item.Id, item.Label, item.Cooldown = "Skill", string.split(power.SkillName, " ")[1], power.SkillCooldown
				end
				item.Art, item.Cor = HudArte.skill(item.Id, powerId), HudArte.color(item.Id, powerId)
				list[i] = item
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
						Net.SkillRequest:FireServer()
					elseif item.Id == "Ultimate" then
						Net.UltimateRequest:FireServer(Vector3.new(look.X, 0, look.Z))
					else
						Net.TechniqueRequest:FireServer(item.Id, look)
					end
				end
				moves.bar.pop(item.Id, ready)
			end
		end
	end
	Peso.Carga.start({ gui = gui, touch = touch, hero = heroOf, use = moves.use, sound = playSound, shake = shake })
	-- apertou a tecla (Z, X...) ou o botão: golpe que carrega espera soltar; os outros saem na hora
	function moves.press(which: string): boolean
		for _, item in ipairs(moves.now()) do
			if item.Slot == which or item.Id == which then
				if titanOf[player] == nil and Peso.Carga.press(item.Id) then
					return true
				end
			end
		end
		return false
	end
	moves.bar = BarraDeArtes.create(if touch then combat else hotbar, touch, moves.use, {
		Name = "BarraDePoder", Size = 56, Gap = if touch then 9 else 12, Anchor = Vector2.new(if touch then 1 else 0.5, 1),
		Align = if touch then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Center,
		Position = if touch then UDim2.new(1, -24, 1, -112) else UDim2.new(0.5, 38, 1, 0), Slots = slots,
	}, function(id, down)
		if down then
			return moves.press(id)
		end
		Peso.Carga.release(id)
		return true
	end)
end

local function setEnergy(part: number, color: Color3, text: string)
	local k = math.clamp(part, 0, 1)
	energyFill.Size = if touch then UDim2.fromScale(k, 1) else UDim2.fromScale(1, k)
	energyFill.BackgroundColor3 = color
	energyText.Text = text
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
	awaken.Visible = not (power and power.SemGolpes)
	if attr("Awakened", false) == true then
		local remain = math.max(0, (attr("AwakenedUntil", 0) :: number) - now)
		local duration=attr("AwakenedDuration",GameConfig.Awakening.Duration) :: number
		local sec=math.ceil(remain)
		local title=if duration>120 then string.format("%d:%02d",math.floor(sec/60),sec%60) else string.format(if touch then "DESPERTO  %ds" else "%ds",sec)
		if power and power.Id == GameConfig.Banshoman.Power and attr(GameConfig.Banshoman.Attribute, false) ~= true then -- a barra enche de novo: cheia, o segundo Despertar
			local e = (attr("Energy", 0) :: number) / GameConfig.Awakening.MaxEnergy
			title = if e >= 1 then (if touch then "BANSHOMAN!" else "Ctrl  " .. sec .. "s") else string.format("%ds  %d%%", sec, math.floor(e * 100))
			setEnergy(math.clamp(e, 0, 1), if e >= 1 then Color3.fromRGB(255, 226, 150) else Color3.fromRGB(60, 160, 255), title)
		else
			setEnergy(math.clamp(remain/math.max(1,duration),0,1), color,title)
		end
	else
		local e = attr("Energy", 0) :: number
		local full = e >= GameConfig.Awakening.MaxEnergy
		local pulse = full and (0.5 + 0.5 * math.sin(os.clock() * 8)) or 0
		local percent = math.floor(e / GameConfig.Awakening.MaxEnergy * 100)
		setEnergy(e / GameConfig.Awakening.MaxEnergy, Color3.fromRGB(255, 170, 60):Lerp(Color3.new(1, 1, 1), pulse * 0.6),
			if touch then (if full then "DESPERTAR!" else "DESPERTAR  " .. percent .. "%") else (if full then "Ctrl" else percent .. "%"))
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
	local giant = VigiaCliente.riding(player)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * (if giant or titanOf[player] then 1500 else 300), params)
	local reach = if titanOf[player] then 145 elseif giant then GameConfig.Vigia.Reach elseif VigiaCliente.Imperfeito.riding(player) then VigiaCliente.Imperfeito.reach(player) elseif VigiaCliente.Guardiao.riding(player) then VigiaCliente.Guardiao.reach(player) else GameConfig.Combat.AttackRange -- dentro do Colosso o corte vai longe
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
		Net.AttackRequest:FireServer(target)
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
	local chosen = GameConfig.getPower(attr("EquippedPower", GameConfig.DefaultPowerId) :: string)
	if chosen and chosen.SemGolpes then
		return
	end
	local again = attr("EquippedPower", "") == GameConfig.Banshoman.Power and attr(GameConfig.Banshoman.Attribute, false) ~= true -- o Shinra tem um segundo Despertar
	if (attr("Awakened", false) == true and not again) or (attr("Energy", 0) :: number) < GameConfig.Awakening.MaxEnergy then
		pop(awaken, 0.05)
		return
	end
	Net.AwakenRequest:FireServer()
	pop(awaken, 0.3)
end

-- corrida: segure Shift, ou toque na bota para ligar e desligar
local sprintOn = false
local function sprint(on: boolean)
	if on ~= sprintOn then
		sprintOn = on
		bars.running(on)
		Net.SprintRequest:FireServer(on)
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
	if moves.key and input.KeyCode == moves.key then
		moves.key = nil
		local id = Peso.Carga.holding()
		if id then
			Peso.Carga.release(id)
		end
	end
end)
UserInputService.WindowFocusReleased:Connect(function()
	release()
	sprint(false)
	Peso.Carga.cancel()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = true
		attackNow(Vector2.new(input.Position.X, input.Position.Y))
	elseif input.KeyCode == GameConfig.Combat.AwakenKey then
		local char = player.Character
		local flying = char and char:FindFirstChild("AdminFly", true)
		if not player:GetAttribute("Mount") and not flying then -- na montaria e no voo do administrador, Ctrl é descer
			useAwaken()
		end
	elseif input.KeyCode == GameConfig.Stamina.SprintKey then
		sprint(true)
	else
		for _, item in ipairs(arts.now()) do
			if input.KeyCode == item.Key then
				arts.use(item.Id)
			end
		end
		local slot = if input.KeyCode == GameConfig.Combat.SkillKey then "Z" elseif input.KeyCode == GameConfig.Combat.UltimateKey then "V" else nil -- E e R continuam valendo
		for _, item in ipairs(moves.now()) do
			if input.KeyCode == item.Key or input.KeyCode == item.Alt or item.Slot == slot then
				if moves.press(item.Slot) then
					moves.key = input.KeyCode -- segurando: dispara ao soltar
				else
					moves.use(item.Slot)
				end
				break
			end
		end
	end
end)

--------------------------------------------------------------------------------
-- BOTÕES
--------------------------------------------------------------------------------
trainButton.Activated:Connect(function()
	Net.TrainRequest:FireServer()
	pop(trainButton, 0.12)
	playSound("Train", 0.25)
end)

autoTrainButton.Activated:Connect(function()
	Net.SetAutoTrain:FireServer(not attr("AutoTrain", false))
	pop(autoTrainButton)
end)

autoFarmButton.Activated:Connect(function()
	Net.SetAutoFarm:FireServer(not attr("AutoFarm", false))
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
	local res = Net.RequestRebirth:InvokeServer()
	if type(res) == "table" then
		notify(tostring(res.message), res.ok and C.rebirth or C.red)
	end
end)

HudWindows.register("Menu", function(open: boolean)
	if open then
		adminButton.Visible = HudWindows.has("ADM")
	end
	Ui.show(menuFrame, open, Ui.fit(562, 404))
end)
HudWindows.register("Ilhas", function(open: boolean)
	if open then
		refreshIslands()
	end
	Ui.show(islandsPanel, open, Ui.fit(480, 286))
end)
HudWindows.register("Loja", function(open: boolean)
	Ui.show(loja.frame, open, Ui.fit(loja.width, loja.height))
end)
do
	local opens: { [string]: { TextButton } } = {
		Menu = { side.buttons.MenuButton }, Loja = { side.buttons.LojaButton }, Festa = { side.buttons.FestaButton }, ["Clã"] = { side.buttons.ClaButton },
		Habilidades = { side.buttons.ArvoreButton }, Personagem = { side.buttons.PersonagemButton }, Jornada = { side.buttons.JornadaButton },
		Ilhas = { islandsButton, loja.links.Ilhas }, Mapa = { mapButton }, Barcos = { boatButton, loja.links.Barcos },
		Montarias = { ensureButton("MountButton", "Montarias", C.card, 5, "montaria"), loja.links.Montarias },
		["Início"] = { ensureButton("StartButton", "Início", C.card, 11, "inicio") }, Atributos = { statsButton }, Ajustes = { graphicsButton }, ADM = { adminButton },
	}
	for name, list in pairs(opens) do
		for _, b in ipairs(list) do
			b.Activated:Connect(function()
				side.drawer(false)
				HudWindows.toggle(name)
			end)
		end
	end
	for _, f in ipairs({ menuFrame, islandsPanel, loja.frame }) do
		local x = f:FindFirstChild("Close")
		if x and x:IsA("TextButton") then
			x.Activated:Connect(HudWindows.close)
		end
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.N then
			HudWindows.toggle("Loja")
		end
	end)
	-- convites de festa e de clã: quem conta são as janelas deles
	for name, key in pairs({ FestaButton = "ConvitesFesta", ClaButton = "ConvitesCla" }) do
		local function show()
			local n = gui:GetAttribute(key)
			side.badge(name, if type(n) == "number" and n > 0 then tostring(n) else nil)
		end
		gui:GetAttributeChangedSignal(key):Connect(show)
		show()
	end
end

--------------------------------------------------------------------------------
-- TAMANHO DA TELA: refaz a conta sempre que a janela muda ou o celular gira
--------------------------------------------------------------------------------
local function fitScreen()
	local view = camera.ViewportSize
	if view.X < 50 or view.Y < 50 then
		return -- ainda não abriu
	end
	local small = math.min(view.X, view.Y) <= 500
	local want = Peso.Ajustes.hud() -- janela Ajustes > Tamanho da interface
	if touch then
		local k = math.clamp(math.min(view.Y / 900, view.X / 1450), 0.58, 1) * math.min(want, 1.08) -- no celular não cabe muito mais
		cornersScale.Scale = k
		corners.Position = UDim2.fromOffset(10, Ui.under())
		combatScale.Scale = (if small then 0.8 else 1) * math.min(want, 1)
		combat.Position = UDim2.new(1, if small then -92 else -168, 1, 0)
		hotbarScale.Scale = (if small then 0.8 else 1) * math.min(want, 1)
		if drawerButton then
			drawerButton.Position = UDim2.fromOffset(10 + StatusBars.Width * k + 8, Ui.under() + 2)
		end
		bossBar.Size = UDim2.fromOffset(math.min(600, view.X * 0.42), 22)
	else
		local k = math.clamp(math.min(view.Y / 860, view.X / 1420), 0.55, 1.2) * want
		cornersScale.Scale, hotbarScale.Scale = k, k
		bossBar.Size = UDim2.fromOffset(math.min(600, view.X * 0.5), 22)
	end
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
player:GetAttributeChangedSignal("HudSize"):Connect(fitScreen)
fitScreen()

-- Gacha: roleta passando pelos nomes e parando no resultado do servidor
local spinning = false
spinButton.Activated:Connect(function()
	if spinning then
		return
	end
	spinning = true
	local result: any = nil
	task.spawn(function()
		result = Net.SpinGacha:InvokeServer()
	end)
	local resultLabel = gacha:FindFirstChild("ResultLabel") :: TextLabel
	local rarityLabel = gacha:FindFirstChild("RarityLabel") :: TextLabel
	local infoLabel = gacha:FindFirstChild("InfoLabel") :: TextLabel?
	Ui.show(gacha, true, Ui.fit(420, 170))
	rarityLabel.Text = ""
	if infoLabel then
		infoLabel.Text = ""
	end
	-- roda os nomes por ~1,2 s (ou até o servidor responder, no máximo 5 s)
	local start = os.clock()
	local i = 0
	while os.clock() - start < 1.2 or (result == nil and os.clock() - start < 5) do
		i += 1
		local p = GameConfig.Powers[(i % (#GameConfig.Powers - #PowerConfig.Fighters)) + 1] -- os lutadores livres ficam no fim da lista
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
		resultLabel.Text = "Ainda não"
		resultLabel.TextColor3 = C.muted
		rarityLabel.Text = type(result) == "table" and tostring(result.message) or "Sem resposta do servidor"
		rarityLabel.TextColor3 = C.red
	end
	task.wait(2.2)
	Ui.show(gacha, false)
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
