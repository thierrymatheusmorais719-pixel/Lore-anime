--!strict
-- MountMenu (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > MountMenu
-- Janela Montarias (Menu > Montarias ou tecla H): uma ficha para cada bicho de MountConfig, com a miniatura viva dele.
-- O cliente só pede; o servidor decide se pode e onde a montaria aparece.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local MountConfig = require(Modules:WaitForChild("MountConfig"))
local SeaPose = require(Modules:WaitForChild("SeaPose"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local LandPose = require(Modules:WaitForChild("LandPose"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local BoatRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BoatRequest") :: RemoteEvent
local MountRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MountRequest") :: RemoteEvent
local C = Ui.C
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "MountMenuHUD"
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

local CARD, GAP = 226, 12
local W, H = math.max(2, #MountConfig.Mounts) * (CARD + GAP) - GAP + 52, 392
local panel = Instance.new("Frame")
panel.Name = "MountMenu"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.47)
panel.Size = UDim2.fromOffset(W, H)
panel.Visible = false
Ui.panel(panel, C.green)
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel
Ui.ribbon(label(panel, "Title", "Montarias", UDim2.new(), UDim2.new(), C.text, 30), 260)
local closeButton = button(panel, "Close", "X", C.red, UDim2.new(1, -54, 0, 18), UDim2.fromOffset(36, 34), 22)
closeButton.ZIndex = 6

local callButtons: { [TextButton]: MountConfig.Mount } = {}
local rigs: { [SeaPose.Rig]: MountConfig.Mount } = {}
local function owned(mount: MountConfig.Mount): boolean
	local list = player:GetAttribute("OwnedMounts")
	return mount.Price == 0 or (type(list) == "string" and table.find(string.split(list, ","), mount.Id) ~= nil)
end
local loaders: { () -> () } = {} -- as miniaturas só são montadas na primeira vez que a janela abre
local first = (W - (#MountConfig.Mounts * (CARD + GAP) - GAP)) / 2
for i, mount in ipairs(MountConfig.Mounts) do
	local card = Instance.new("Frame")
	card.Name = mount.Id
	card.Position, card.Size = UDim2.fromOffset(first + (i - 1) * (CARD + GAP), 58), UDim2.fromOffset(CARD, 272)
	card.BackgroundColor3 = C.card
	Ui.corner(card, 6)
	Ui.gild(card, 2)
	card.Parent = panel
	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.Position, view.Size = UDim2.fromOffset(10, 10), UDim2.new(1, -20, 0, 126)
	view.BackgroundColor3 = if mount.Kind == "Mar" then Color3.fromRGB(48, 106, 150) elseif mount.Kind == "Ceu" then Color3.fromRGB(116, 168, 214) else Color3.fromRGB(86, 124, 74)
	view.LightColor = Color3.new(1, 1, 1)
	view.Ambient = Color3.fromRGB(170, 176, 190)
	view:SetAttribute("Species", "montaria_" .. mount.Species) -- só a prévia fora do Studio usa
	Ui.corner(view, 5)
	view.Parent = card
	local eye = Instance.new("Camera")
	eye.FieldOfView = 40
	eye.CFrame = CFrame.lookAt(mount.Eye, mount.Focus or Vector3.zero)
	eye.Parent = view
	view.CurrentCamera = eye
	table.insert(loaders, function()
		rigs[SeaPose.mount(mount, 1, view)] = mount
	end)
	label(card, "MountName", mount.Name, UDim2.fromOffset(12, 140), UDim2.new(1, -24, 0, 28), Color3.fromRGB(255, 226, 140), 25)
	label(card, "Where", "Onde: " .. mount.Where, UDim2.fromOffset(12, 168), UDim2.new(1, -24, 0, 18), C.text, 17)
	local about = label(card, "About", mount.About, UDim2.fromOffset(12, 188), UDim2.new(1, -24, 0, 34), C.muted, 16)
	about.TextWrapped = true
	about.TextStrokeTransparency = 1
	local callButton = button(card, "Call", "Chamar", C.green, UDim2.fromOffset(38, 226), UDim2.new(1, -76, 0, 36), 24)
	callButton.Activated:Connect(function()
		if mount.Kind == "Mar" then
			BoatRequest:FireServer("Summon", mount.Id)
		elseif not owned(mount) then
			MountRequest:FireServer("Buy", mount.Id)
			return -- continua aberta para montar em seguida
		else
			MountRequest:FireServer("Ride", mount.Id)
		end
		HudWindows.close()
	end)
	callButtons[callButton] = mount
end
button(panel, "Store", "Guardar montaria", C.gray, UDim2.new(0.5, -100, 0, 340), UDim2.fromOffset(200, 36), 21).Activated:Connect(function()
	BoatRequest:FireServer("Store")
	MountRequest:FireServer("Leave")
	HudWindows.close()
end)

HudWindows.register("Montarias", function(open: boolean)
	panel.Visible = open
	if not open then
		return
	end
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(size.X / (W + 40), size.Y / (H + 80)), 0.45, 1)
	for _, load in ipairs(loaders) do
		task.spawn(load)
	end
	table.clear(loaders)
end)
local function toggle()
	if player:GetAttribute("Mount") and not panel.Visible then
		MountRequest:FireServer("Leave") -- montado: a tecla desce
		return
	end
	HudWindows.toggle("Montarias")
end
closeButton.Activated:Connect(toggle)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == MountConfig.MenuKey then
		toggle()
	end
end)

-- os bichos se mexem nas miniaturas só com a janela aberta
RunService.Heartbeat:Connect(function(dt: number)
	if panel.Visible then
		for rig, mount in pairs(rigs) do
			if mount.Kind == "Mar" then
				SeaPose.swim(rig, CFrame.identity, dt, 0.4)
			elseif mount.Kind == "Ceu" then
				LandPose.step(rig, CFrame.identity, dt, 30, { fly = 1, climb = 0.1 })
			else
				LandPose.step(rig, CFrame.identity, dt, 6)
			end
		end
		SeaPose.settle()
	end
end)

while true do -- recarga (quem confere é o servidor)
	task.wait(0.25)
	local ready = player:GetAttribute("BoatReadyAt")
	local left = if type(ready) == "number" then ready - workspace:GetServerTimeNow() else 0
	for b, mount in pairs(callButtons) do
		if mount.Kind == "Mar" then
			b.Text = if left > 0 then string.format("Espere %d s", math.ceil(left)) else "Chamar"
		else
			b.Text = if owned(mount) then "Montar" else "Comprar " .. NumberFormat.short(mount.Price)
			b.BackgroundColor3 = if owned(mount) then C.green else C.gold
		end
	end
end
