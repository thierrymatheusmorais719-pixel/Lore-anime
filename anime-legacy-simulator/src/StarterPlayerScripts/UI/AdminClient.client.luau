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
-- JANELA
--------------------------------------------------------------------------------
local W, H = 640, 432
local panel = Instance.new("Frame")
panel.Name = "AdminPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.47)
panel.Size = UDim2.fromOffset(W, H)
panel.Visible = false
Ui.panel(panel)
panel.Parent = gui
-- em tela pequena (celular) a janela encolhe inteira
local scale = Instance.new("UIScale")
scale.Parent = panel
local function fit()
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(view.X / (W + 40), view.Y / (H + 70)), 0.45, 1)
end

label(panel, "Title", "Menu ADM", 24, 14, 160, 32, 30, rgb(255, 226, 140))
local closeButton = button(panel, "Close", "X", RED, W - 60, 14, 36, 34)
local status = label(panel, "Status", "As mudanças ficam salvas no jogador.", 20, H - 38, W - 40, 24, 17, MUTED)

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
button(panel, "Previous", "<", GRAY, 208, 12, 34, 34).Activated:Connect(function()
	step(-1)
end)
targetText = label(panel, "Target", "", 250, 14, 270, 30, 20, rgb(255, 226, 120))
targetText.TextXAlignment = Enum.TextXAlignment.Center
button(panel, "Next", ">", GRAY, 528, 12, 34, 34).Activated:Connect(function()
	step(1)
end)
showTarget()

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
	status.Text = if ok and type(res) == "table" then tostring(res.message) else "O servidor não respondeu"
	status.TextColor3 = if good then rgb(130, 240, 150) else rgb(255, 130, 130)
	busy = false
end

-- "1500", "10k", "2,5M", "1B", "1T"
local function parse(text: string): number?
	local digits, suffix = string.match(string.gsub(string.lower(text), ",", "."), "^%s*([%d%.]+)%s*([kmbt]?)%s*$")
	local n = digits and tonumber(digits)
	local times = { k = 1e3, m = 1e6, b = 1e9, t = 1e12 }
	return if n then n * (times[suffix :: string] or 1) else nil
end

local pages: { [string]: Frame } = {}
local tabs: { [string]: TextButton } = {}
local function show(name: string)
	for id, page in pairs(pages) do
		page.Visible = id == name
		tabs[id].BackgroundColor3 = if id == name then BLUE else GRAY
	end
end
for i, name in ipairs({ "Jogador", "Poderes", "Viajar", "Servidor" }) do
	local tab = button(panel, "Tab" .. name, name, GRAY, 20, 62 + (i - 1) * 50, 122, 42)
	tabs[name] = tab
	local page = Instance.new("Frame")
	page.Name = name
	page.Position, page.Size = UDim2.fromOffset(156, 62), UDim2.fromOffset(W - 176, H - 108)
	page.BackgroundColor3 = CARD
	dress(page, 6, 1.5)
	page.Parent = panel
	pages[name] = page
	tab.Activated:Connect(function()
		show(name)
	end)
end
show("Jogador")

--------------------------------------------------------------------------------
-- JOGADOR
--------------------------------------------------------------------------------
do
	local page = pages.Jogador
	label(page, "AmountLabel", "Quantidade (aceita 10k, 2M, 1B)", 14, 8, 430, 22, 17, MUTED)
	local amount = box(page, "Amount", "Ex.: 100k", 14, 34, 200, 38)
	local function give(action: string)
		local n = parse(amount.Text)
		if n then
			ask(action, n)
		else
			status.Text, status.TextColor3 = "Escreva um número primeiro", rgb(255, 130, 130)
		end
	end
	for i, item in ipairs({ { "Dar Ki", "Ki", BLUE }, { "Dar Ienes", "Yen", GOLD } }) do
		button(page, item[2] :: string, item[1] :: string, item[3] :: Color3, 224 + (i - 1) * 114, 34, 106, 38).Activated:Connect(function()
			give(item[2] :: string)
		end)
	end
	for i, item in ipairs({ { "Definir Rebirths", "Rebirths", PURPLE }, { "Velocidade (16-200)", "Speed", GREEN }, { "Pulo (50-300)", "Jump", GREEN } }) do
		button(page, item[2] :: string, item[1] :: string, item[3] :: Color3, 14 + (i - 1) * 146, 82, 138, 38).Activated:Connect(function()
			give(item[2] :: string)
		end)
	end
	for i, item in ipairs({ { "Curar", "Heal", GREEN }, { "Liberar ilhas", "AllIslands", GREEN }, { "Ir até", "GoTo", BLUE }, { "Trazer", "Bring", BLUE } }) do
		button(page, item[2] :: string, item[1] :: string, item[3] :: Color3, 14 + ((i - 1) % 2) * 219, 136 + ((i - 1) // 2) * 48, 211, 40).Activated:Connect(function()
			ask(item[2] :: string)
		end)
	end
	-- expulsar pede dois toques, para não acontecer sem querer
	local kick = button(page, "Kick", "Expulsar do servidor", RED, 14, 236, 430, 40)
	local armed = 0
	kick.Activated:Connect(function()
		if os.clock() - armed < 3 then
			armed = 0
			kick.Text = "Expulsar do servidor"
			ask("Kick")
			showTarget()
		else
			armed = os.clock()
			kick.Text = "Tocar de novo expulsa " .. target().DisplayName
			task.delay(3, function()
				kick.Text = "Expulsar do servidor"
			end)
		end
	end)
end

--------------------------------------------------------------------------------
-- PODERES E VIAGENS (grades montadas pela configuração)
--------------------------------------------------------------------------------
do
	local page = pages.Poderes
	for i, power in ipairs(GameConfig.Powers) do
		button(page, power.Id, power.Name, GameConfig.Rarities[power.Rarity].Color:Lerp(INK, 0.4), 14 + ((i - 1) % 2) * 219, 14 + ((i - 1) // 2) * 48, 211, 40).Activated:Connect(function()
			ask("Power", power.Id)
		end)
	end
	button(page, "AllPowers", "Dar todos os poderes", GOLD, 14, 262, 430, 44).Activated:Connect(function()
		ask("AllPowers")
	end)
end
for i, zone in ipairs(SeaTerrain.Zones) do
	button(pages.Viajar, zone.Id, zone.Name, if zone.Kind == "Isle" then BLUE elseif zone.Kind == "City" then PURPLE else GREEN,
		14 + ((i - 1) % 2) * 219, 12 + ((i - 1) // 2) * 43, 211, 36).Activated:Connect(function()
		ask("Travel", zone.Id)
	end)
end

--------------------------------------------------------------------------------
-- SERVIDOR E VOO
--------------------------------------------------------------------------------
local flyButton: TextButton
do
	local page = pages.Servidor
	label(page, "AnnounceLabel", "Aviso para todo mundo", 14, 8, 430, 22, 17, MUTED)
	local message = box(page, "Message", "Escreva o aviso", 14, 34, 310, 42)
	button(page, "Announce", "Enviar", GOLD, 334, 34, 110, 42).Activated:Connect(function()
		ask("Announce", message.Text)
	end)
	button(page, "Kraken", "Chamar o Kraken", PURPLE, 234, 92, 210, 42).Activated:Connect(function()
		ask("Kraken")
	end)
	button(page, "ClearEnemies", "Derrotar inimigos", RED, 14, 92, 210, 42).Activated:Connect(function()
		ask("ClearEnemies")
	end)
	flyButton = button(page, "Fly", "Voar: desligado", GRAY, 14, 146, 430, 42)
	label(page, "FlyHint", "Voo: ande para onde a câmera aponta. Espaço sobe, Ctrl desce, Shift acelera.", 14, 194, 430, 40, 16, MUTED).TextWrapped = true
	label(page, "WeatherLabel", "Tempo (vale para o servidor todo)", 14, 236, 430, 22, 17, MUTED)
	for i, w in ipairs(WeatherConfig.List) do
		button(page, w.Id, w.Name, if w.Rain > 0 then BLUE else GRAY, 14 + (i - 1) * 87, 262, 82, 40).Activated:Connect(function()
			ask("Weather", w.Id)
		end)
	end
	for i, preset in ipairs(DayCycle.Presets) do
		button(page, "Hora" .. preset.Id, ({ "Amanhecer", "Meio-dia", "Pôr do sol", "Noite" })[i], GOLD, 14 + (i - 1) * 109, 308, 103, 36).Activated:Connect(function()
			ask("Hour", preset.Id)
		end)
	end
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
		fit()
		showTarget()
	end
	panel.Visible = open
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
