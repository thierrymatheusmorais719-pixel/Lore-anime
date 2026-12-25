--!strict
-- AdminClient (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > AdminClient
-- Painel ADM (Menu > ADM ou tecla P). Só aparece para quem o servidor marcou como administrador, e mesmo assim cada
-- pedido é conferido de novo no AdminService. O voo mexe apenas no seu próprio personagem.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local WeatherConfig = require(Modules:WaitForChild("WeatherConfig"))
local DayCycle = require(Modules:WaitForChild("DayCycle"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local AdminRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AdminRequest") :: RemoteFunction

local player = Players.LocalPlayer
while player:GetAttribute("IsAdmin") ~= true do
	player:GetAttributeChangedSignal("IsAdmin"):Wait()
end

local rgb = Color3.fromRGB
local Ui = require(Modules:WaitForChild("FantasyUi"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local C = Ui.C
local INK, CARD, MUTED = C.stroke, C.card, C.muted
local RED, GREEN, BLUE, GOLD, PURPLE, GRAY = C.red, C.green, C.blue, rgb(196, 134, 36), C.rebirth, C.gray

local gui = Instance.new("ScreenGui")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Name = "AdminHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Parent = player:WaitForChild("PlayerGui")

local function dress(inst: GuiObject, radius: number, thickness: number)
	Ui.corner(inst, radius)
	Ui.gild(inst, thickness)
end
local function write(t: any, text: string, size: number)
	t.Font = Ui.FONT
	t.Text = text
	t.TextColor3 = C.text
	t.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = t
end
local function label(parent: Instance, name: string, text: string, x: number, y: number, w: number, h: number, size: number, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position, t.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	write(t, text, size)
	t.TextColor3 = color or C.text
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Parent = parent
	return t
end
local function button(parent: Instance, name: string, text: string, color: Color3, x: number, y: number, w: number, h: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position, b.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	b.Text = text
	Ui.button(b, color, 6, 21)
	b.Parent = parent
	return b
end
local function box(parent: Instance, name: string, hint: string, x: number, y: number, w: number, h: number): TextBox
	local t = Instance.new("TextBox")
	t.Name = name
	t.Position, t.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	t.BackgroundColor3 = C.deep
	write(t, "", 19)
	t.PlaceholderText = hint
	t.PlaceholderColor3 = MUTED
	t.ClearTextOnFocus = false
	dress(t, 5, 1.5)
	t.Parent = parent
	return t
end

--------------------------------------------------------------------------------
-- JANELA: colunas à esquerda, uma página com rolagem à direita. O jogo continua aparecendo em volta e por trás dela
--------------------------------------------------------------------------------
local W, H = 700, 440
local PAGE = W - 180 -- largura de uma página
local panel, closeButton = Ui.window(gui, "AdminPanel", "ADM", W, H, PURPLE)
panel.BackgroundTransparency = 0.22
local status = label(panel, "Status", "As mudanças ficam salvas no jogador.", 20, H - 36, W - 40, 24, 17, MUTED)

local targetId = player.UserId
local targetText: TextLabel
local function target(): Player
	return Players:GetPlayerByUserId(targetId) or player
end
local function showTarget()
	local who = target()
	targetId = who.UserId
	targetText.Text = if who == player then who.DisplayName .. " (você)" else who.DisplayName
end
local function step(by: number)
	local list = Players:GetPlayers()
	local at = table.find(list, target()) or 1
	targetId = list[(at - 1 + by) % #list + 1].UserId
	showTarget()
end
button(panel, "Previous", "<", GRAY, 162, 12, 38, 36).Activated:Connect(function()
	step(-1)
end)
targetText = label(panel, "Target", "", 208, 14, W - 272, 32, 20, rgb(255, 226, 120))
targetText.TextXAlignment = Enum.TextXAlignment.Center
targetText.TextTruncate = Enum.TextTruncate.AtEnd
button(panel, "Next", ">", GRAY, W - 56, 12, 38, 36).Activated:Connect(function()
	step(1)
end)
showTarget()

local function say(text: string, good: boolean)
	status.Text = text
	status.TextColor3 = if good then rgb(130, 240, 150) else rgb(255, 130, 130)
end
local busy = false
local function ask(action: string, value: any?)
	if busy then
		return
	end
	busy = true
	local ok, res = pcall(function(): any
		return AdminRequest:InvokeServer(action, target().UserId, value)
	end)
	local good = ok and type(res) == "table" and res.ok == true
	say(if ok and type(res) == "table" then tostring(res.message) else "O servidor não respondeu", good)
	busy = false
end

-- "1500", "10k", "2,5M", "1B", "1T"
local function parse(text: string): number?
	local digits, suffix = string.match(string.gsub(string.lower(text), ",", "."), "^%s*([%d%.]+)%s*([kmbt]?)%s*$")
	local n = digits and tonumber(digits)
	local times = { k = 1e3, m = 1e6, b = 1e9, t = 1e12 }
	return if n then n * (times[suffix :: string] or 1) else nil
end

local TABS = { "Jogador", "Poderes", "Combate", "Viajar", "Mundo", "Moderacao", "Ajustes" }
local TITLES: { [string]: string } = { Moderacao = "Moderação" }
local pages: { [string]: ScrollingFrame } = {}
local tabs: { [string]: TextButton } = {}
local function show(name: string)
	for id, page in pairs(pages) do
		page.Visible = id == name
		tabs[id].BackgroundColor3 = if id == name then PURPLE else GRAY
	end
end
for i, name in ipairs(TABS) do
	local tab = button(panel, "Tab" .. name, TITLES[name] or name, GRAY, 18, 14 + (i - 1) * 54, 128, 46)
	tabs[name] = tab
	local page = Instance.new("ScrollingFrame")
	page.Name = name
	page.Position, page.Size = UDim2.fromOffset(162, 58), UDim2.fromOffset(PAGE, H - 102)
	page.BackgroundColor3, page.BackgroundTransparency, page.BorderSizePixel = CARD, 0.35, 0
	page.ScrollBarThickness, page.ScrollBarImageColor3 = 5, MUTED
	page.CanvasSize, page.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	page.ScrollingDirection = Enum.ScrollingDirection.Y
	dress(page, 10, 1.5)
	page.Parent = panel
	pages[name] = page
	tab.Activated:Connect(function()
		show(name)
	end)
end
show("Jogador")

-- monta uma página de cima para baixo: cada linha é repartida por igual e nada sai do lugar quando entra um botão novo
type Item = { any } -- { nome, texto, cor, função }
type Flow = { page: ScrollingFrame, y: number }
local GAP, EDGE, ROW = 8, 14, 42
local function flow(name: string): Flow
	return { page = pages[name], y = 10 }
end
local function title(f: Flow, name: string, text: string)
	label(f.page, name, text, EDGE, f.y, PAGE - EDGE * 2 - 8, 22, 17, MUTED)
	f.y += 26
end
local function grid(f: Flow, columns: number, items: { Item }): { TextButton }
	local wide = (PAGE - EDGE * 2 - 8 - GAP * (columns - 1)) / columns
	local made = {}
	for i, item in ipairs(items) do
		local b = button(f.page, item[1], item[2], item[3], EDGE + ((i - 1) % columns) * (wide + GAP), f.y + (i - 1) // columns * (ROW + GAP), wide, ROW)
		b.Activated:Connect(item[4])
		made[i] = b
	end
	f.y += math.ceil(#items / columns) * (ROW + GAP) + 6
	return made
end
local function finish(f: Flow) -- respiro no fim da rolagem
	label(f.page, "Fim", "", EDGE, f.y, 10, 4, 8)
end
local function act(action: string, value: any?): () -> ()
	return function()
		ask(action, value)
	end
end

--------------------------------------------------------------------------------
-- JOGADOR
--------------------------------------------------------------------------------
do
	local f = flow("Jogador")
	title(f, "AmountLabel", "Quantidade (aceita 10k, 2M, 1B)")
	local amount = box(f.page, "Amount", "Ex.: 100k", EDGE, f.y, PAGE - EDGE * 2 - 8, 40)
	f.y += 48
	local function give(action: string): () -> ()
		return function()
			local n = parse(amount.Text)
			if n then
				ask(action, n)
			else
				say("Escreva um número primeiro", false)
			end
		end
	end
	grid(f, 3, { { "Ki", "Dar Ki", BLUE, give("Ki") }, { "Yen", "Dar Ienes", GOLD, give("Yen") }, { "Rebirths", "Definir Rebirths", PURPLE, give("Rebirths") } })
	grid(f, 2, { { "Speed", "Velocidade (16-200)", GREEN, give("Speed") }, { "Jump", "Pulo (50-300)", GREEN, give("Jump") } })
	title(f, "QuickLabel", "Ações rápidas")
	grid(f, 2, { { "Heal", "Curar", GREEN, act("Heal") }, { "AllIslands", "Liberar ilhas", GREEN, act("AllIslands") } })
	finish(f)
end

--------------------------------------------------------------------------------
-- PODERES, COMBATE E VIAGENS (as listas saem da configuração)
--------------------------------------------------------------------------------
do
	local f = flow("Poderes")
	grid(f, 1, { { "AllPowers", "Dar todos os poderes", GOLD, act("AllPowers") } })
	title(f, "PowersLabel", "Dar e equipar")
	local items: { Item } = {}
	for _, power in ipairs(GameConfig.Powers) do
		table.insert(items, { power.Id, power.Name, power.AuraColor:Lerp(INK, 0.5), act("Power", power.Id) })
	end
	grid(f, 2, items)
	finish(f)
end
do
	local f = flow("Combate")
	title(f, "FightLabel", "No jogador escolhido")
	grid(f, 2, { { "FillEnergy", "Encher o Despertar", PURPLE, act("FillEnergy") }, { "Breath", "Encher o fôlego", GREEN, act("Breath") } })
	title(f, "FoesLabel", "Inimigos")
	grid(f, 2, { { "ClearEnemies", "Derrotar inimigos", RED, act("ClearEnemies") }, { "Kraken", "Chamar o Kraken", PURPLE, act("Kraken") } })
	finish(f)
end
do
	local f = flow("Viajar")
	local items: { Item } = {}
	for _, zone in ipairs(SeaTerrain.Zones) do
		table.insert(items, { zone.Id, zone.Name, if zone.Kind == "Isle" then BLUE elseif zone.Kind == "City" then PURPLE else GREEN, act("Travel", zone.Id) })
	end
	grid(f, 2, items)
	finish(f)
end

--------------------------------------------------------------------------------
-- MUNDO, MODERAÇÃO E AJUSTES
--------------------------------------------------------------------------------
do
	local f = flow("Mundo")
	title(f, "AnnounceLabel", "Aviso para todo mundo")
	local message = box(f.page, "Message", "Escreva o aviso", EDGE, f.y, PAGE - EDGE * 2 - 126, ROW)
	button(f.page, "Announce", "Enviar", GOLD, PAGE - EDGE - 118, f.y, 110, ROW).Activated:Connect(function()
		ask("Announce", message.Text)
	end)
	f.y += ROW + 14
	title(f, "WeatherLabel", "Tempo (vale para o servidor todo)")
	local skies: { Item } = {}
	for _, w in ipairs(WeatherConfig.List) do
		table.insert(skies, { w.Id, w.Name, if w.Rain > 0 then BLUE else GRAY, act("Weather", w.Id) })
	end
	grid(f, 3, skies)
	title(f, "HourLabel", "Hora do mundo")
	local hours: { Item } = {}
	for i, preset in ipairs(DayCycle.Presets) do
		table.insert(hours, { "Hora" .. preset.Id, ({ "Amanhecer", "Meio-dia", "Pôr do sol", "Noite" })[i], GOLD, act("Hour", preset.Id) })
	end
	grid(f, 4, hours)
	finish(f)
end
do
	local f = flow("Moderacao")
	title(f, "MoveLabel", "Mover")
	grid(f, 2, { { "GoTo", "Ir até", BLUE, act("GoTo") }, { "Bring", "Trazer", BLUE, act("Bring") } })
	title(f, "HoldLabel", "Prender no lugar (sai ao renascer)")
	grid(f, 2, { { "Freeze", "Prender", RED, act("Freeze", true) }, { "Unfreeze", "Soltar", GREEN, act("Freeze", false) } })
	title(f, "KickLabel", "Expulsar pede dois toques")
	-- expulsar pede dois toques, para não acontecer sem querer
	local armed, armedFor = 0, 0
	local kick: TextButton
	kick = grid(f, 1, { { "Kick", "Expulsar do servidor", RED, function()
		if os.clock() - armed < 3 and armedFor == target().UserId then
			armed = 0
			kick.Text = "Expulsar do servidor"
			ask("Kick")
			showTarget()
		else
			armed, armedFor = os.clock(), target().UserId
			kick.Text = "Tocar de novo expulsa " .. target().DisplayName
			task.delay(3, function()
				kick.Text = "Expulsar do servidor"
			end)
		end
	end } })[1]
	finish(f)
end
local flyButton: TextButton
do
	local f = flow("Ajustes")
	title(f, "FlyLabel", "Voo (só no seu personagem)")
	flyButton = button(f.page, "Fly", "Voar: desligado", GRAY, EDGE, f.y, PAGE - EDGE * 2 - 8, ROW)
	f.y += ROW + 6
	label(f.page, "FlyHint", "Ande para onde a câmera aponta. Espaço sobe, Ctrl desce, Shift acelera.", EDGE, f.y, PAGE - EDGE * 2 - 8, 40, 16, MUTED).TextWrapped = true
	f.y += 50
	title(f, "GlassLabel", "Quanto do jogo aparece atrás do painel")
	local function glass(amount: number): () -> ()
		return function()
			Ui.tween(panel, 0.2, { BackgroundTransparency = amount })
			say("Transparência do painel: " .. math.floor(amount * 100 + 0.5) .. "%", true)
		end
	end
	grid(f, 3, { { "GlassLow", "Pouco", GRAY, glass(0.08) }, { "GlassMid", "Médio", GRAY, glass(0.22) }, { "GlassHigh", "Muito", GRAY, glass(0.5) } })
	finish(f)
end

local flight: { root: BasePart, humanoid: Humanoid, push: LinearVelocity, hold: Attachment }? = nil
local function land()
	local f = flight
	flight = nil
	if f then
		f.push:Destroy()
		f.hold:Destroy()
		f.humanoid.PlatformStand = false
	end
	flyButton.Text, flyButton.BackgroundColor3 = "Voar: desligado", GRAY
end
local function takeOff()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or not root or not root:IsA("BasePart") then
		return
	end
	local hold = Instance.new("Attachment")
	hold.Name = "AdminFly"
	hold.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = hold
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.MaxForce = 1e6
	push.VectorVelocity = Vector3.zero
	push.Parent = root
	flight = { root = root, humanoid = humanoid, push = push, hold = hold }
	flyButton.Text, flyButton.BackgroundColor3 = "Voar: ligado", GREEN
end
flyButton.Activated:Connect(function()
	if flight then
		land()
	else
		takeOff()
	end
end)
RunService.RenderStepped:Connect(function()
	local f = flight
	local camera = workspace.CurrentCamera
	if not f or not camera then
		return
	end
	if not f.root.Parent or f.humanoid.Health <= 0 or f.humanoid.SeatPart then
		land()
		return
	end
	-- MoveDirection vale para teclado, controle e celular; a câmera decide a subida
	local look, right = camera.CFrame.LookVector, camera.CFrame.RightVector
	local flat = look * Vector3.new(1, 0, 1)
	local forward = if flat.Magnitude > 0.01 then f.humanoid.MoveDirection:Dot(flat.Unit) else 0
	local velocity = look * forward + right * f.humanoid.MoveDirection:Dot(right)
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
		velocity += Vector3.new(0, 1, 0)
	elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		velocity -= Vector3.new(0, 1, 0)
	end
	f.push.VectorVelocity = velocity * (if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then 260 else 90)
end)

HudWindows.register("ADM", function(open: boolean)
	if open then
		showTarget()
	end
	Ui.show(panel, open, Ui.fit(W, H))
end)
local function toggle()
	HudWindows.toggle("ADM")
end
closeButton.Activated:Connect(toggle)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.P then
		toggle()
	end
end)
