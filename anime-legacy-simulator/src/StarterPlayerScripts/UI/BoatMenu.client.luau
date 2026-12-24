--!strict
-- BoatMenu (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > BoatMenu
-- Menu Barcos (Menu > Barcos ou tecla B): escolhe o barco e a cor das velas e chama. O servidor (BoatService) decide se
-- pode e onde o barco aparece: no cais mais perto, ou direto na água.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BoatConfig = require(Modules:WaitForChild("BoatConfig"))
local CarMesh = require(Modules:WaitForChild("CarMesh"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local BoatRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BoatRequest") :: RemoteEvent
local C = Ui.C
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "BoatMenuHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local function button(parent: Instance, name: string, text: string, color: Color3, pos: UDim2, size: UDim2, textSize: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = text
	b.Position, b.Size = pos, size
	Ui.button(b, color, 7, textSize)
	b.Parent = parent
	return b
end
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

local W, H = 640, 446
local panel = Instance.new("Frame")
panel.Name = "BoatMenu"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.47)
panel.Size = UDim2.fromOffset(W, H)
panel.Visible = false
Ui.panel(panel, C.blue)
panel.Parent = gui
local scale = Instance.new("UIScale") -- em tela pequena a janela encolhe inteira
scale.Parent = panel
Ui.ribbon(label(panel, "Title", "Chamar barco", UDim2.new(), UDim2.new(), C.text, 30), 290)
local closeButton = button(panel, "Close", "X", C.red, UDim2.new(1, -54, 0, 18), UDim2.fromOffset(36, 34), 22)
closeButton.ZIndex = 6

-- cor escolhida: a mesma conta do servidor, para começar na cor que o jogador já usa
local chosen = player.UserId % #BoatConfig.Colors + 1
local shows: { Model } = {}
local swatches: { TextButton } = {}
local function paint()
	for i, b in ipairs(swatches) do
		local mark = b:FindFirstChild("Mark")
		if mark and mark:IsA("TextLabel") then
			mark.Visible = i == chosen
		end
	end
	for _, model in ipairs(shows) do
		for _, p in ipairs(model:GetChildren()) do
			if p.Name == "Paint" and p:IsA("BasePart") then
				p.Color = BoatConfig.Colors[chosen]
			end
		end
	end
end

local fastest, nimblest, biggest = 0, 0, 0
for _, cfg in ipairs(BoatConfig.Boats) do
	fastest, nimblest, biggest = math.max(fastest, cfg.TurboSpeed), math.max(nimblest, cfg.TurnRate), math.max(biggest, #cfg.Seats)
end

local callButtons: { TextButton } = {}
local loaders: { () -> () } = {} -- as miniaturas só são montadas na primeira vez que o menu abre
for i, cfg in ipairs(BoatConfig.Boats) do
	local card = Instance.new("Frame")
	card.Name = cfg.Id
	card.Position, card.Size = UDim2.fromOffset(26 + (i - 1) * 299, 58), UDim2.fromOffset(289, 298)
	card.BackgroundColor3 = C.card
	Ui.corner(card, 6)
	Ui.gild(card, 2)
	card.Parent = panel
	local view = Instance.new("ViewportFrame") -- o barco de verdade, em miniatura
	view.Name = "View"
	view.Position, view.Size = UDim2.fromOffset(10, 10), UDim2.new(1, -20, 0, 118)
	view.BackgroundColor3 = Color3.fromRGB(48, 106, 150)
	view.LightColor = Color3.new(1, 1, 1)
	view.Ambient = Color3.fromRGB(170, 176, 190)
	view:SetAttribute("Species", "barco_" .. cfg.Id) -- só a prévia fora do Studio usa
	Ui.corner(view, 5)
	view.Parent = card
	local eye = Instance.new("Camera")
	eye.FieldOfView = 32
	local size = cfg.Length
	eye.CFrame = CFrame.lookAt(Vector3.new(-size * 1.5, size * 0.75, -size * 1.45), Vector3.new(0, size * 0.42, 0))
	eye.Parent = view
	view.CurrentCamera = eye
	table.insert(loaders, function()
		local model = CarMesh.show(cfg.Id)
		if model then
			model.Parent = view
			table.insert(shows, model)
			paint()
		end
	end)
	label(card, "BoatName", cfg.Name, UDim2.fromOffset(12, 132), UDim2.new(1, -24, 0, 28), Color3.fromRGB(255, 226, 140), 27)
	local about = label(card, "About", cfg.About, UDim2.fromOffset(12, 160), UDim2.new(1, -24, 0, 18), C.muted, 17)
	about.TextStrokeTransparency = 1
	for k, stat in ipairs({ { "Velocidade", cfg.TurboSpeed / fastest }, { "Agilidade", cfg.TurnRate / nimblest }, { "Lugares", #cfg.Seats / biggest } }) do
		local y = 184 + (k - 1) * 20
		label(card, "Stat" .. k, stat[1] :: string, UDim2.fromOffset(14, y), UDim2.fromOffset(82, 16), C.text, 16).TextXAlignment = Enum.TextXAlignment.Left
		local bar = Instance.new("Frame")
		bar.Name = "Bar" .. k
		bar.Position, bar.Size = UDim2.fromOffset(104, y + 3), UDim2.fromOffset(170, 10)
		bar.BackgroundColor3 = C.deep
		Ui.corner(bar, 3)
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(stat[2] :: number, 1)
		fill.BackgroundColor3 = C.gold
		Ui.corner(fill, 3)
		fill.Parent = bar
		bar.Parent = card
	end
	local callButton = button(card, "Call", "Chamar", C.green, UDim2.fromOffset(44, 250), UDim2.new(1, -88, 0, 38), 25)
	callButton.Activated:Connect(function()
		BoatRequest:FireServer("Summon", cfg.Id, chosen)
		HudWindows.close()
	end)
	table.insert(callButtons, callButton)
end

label(panel, "ColorLabel", "Cor:", UDim2.fromOffset(32, 378), UDim2.fromOffset(50, 28), C.text, 24)
for i, color in ipairs(BoatConfig.Colors) do
	local b = button(panel, "Color" .. i, "", color, UDim2.fromOffset(92 + (i - 1) * 48, 374), UDim2.fromOffset(36, 36), 20)
	local mark = label(b, "Mark", "✓", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 24)
	mark.ZIndex = 5
	b.Activated:Connect(function()
		chosen = i
		paint()
	end)
	swatches[i] = b
end
paint()
button(panel, "Store", "Guardar barco", C.gray, UDim2.fromOffset(424, 372), UDim2.fromOffset(188, 40), 22).Activated:Connect(function()
	BoatRequest:FireServer("Store")
	HudWindows.close()
end)
local hint = label(panel, "Hint", "Perto de um cais ele encosta lá; na praia ou nadando, aparece na água ao seu lado.", UDim2.fromOffset(26, 418), UDim2.new(1, -52, 0, 18), C.muted, 16)
hint.TextStrokeTransparency = 1

HudWindows.register("Barcos", function(open: boolean)
	panel.Visible = open
	if not open then
		return
	end
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(view.X / (W + 40), view.Y / (H + 80)), 0.45, 1)
	for _, load in ipairs(loaders) do
		task.spawn(load)
	end
	table.clear(loaders)
end)
local function toggle()
	HudWindows.toggle("Barcos")
end
closeButton.Activated:Connect(toggle)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == BoatConfig.MenuKey then
		toggle()
	end
end)

-- recarga: mostra quantos segundos faltam (quem confere é o servidor)
while true do
	task.wait(0.25)
	local ready = player:GetAttribute("BoatReadyAt")
	local left = if type(ready) == "number" then ready - workspace:GetServerTimeNow() else 0
	for _, b in ipairs(callButtons) do
		b.Text = if left > 0 then string.format("Espere %d s", math.ceil(left)) else "Chamar"
	end
end
