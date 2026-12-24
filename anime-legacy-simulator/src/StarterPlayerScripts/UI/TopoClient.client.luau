--!strict
-- TopoClient (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > TopoClient
-- Faixa de cima, na altura dos botões do Roblox: atalhos redondos, nome do lugar, bússola no meio e quantos jogadores estão no servidor.
-- Na bússola aparecem o alvo da missão ativa (com a distância) e os companheiros de festa. O norte é o lado -Z, igual ao Mapa.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local HudArte = require(Modules:WaitForChild("HudArte"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local QuestConfig = require(Modules:WaitForChild("QuestConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local C = Ui.C
local player = Players.LocalPlayer
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local WHITE = Color3.new(1, 1, 1)

local gui = Instance.new("ScreenGui")
gui.Name = "TopoHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = -1 -- atrás das janelas
gui.Parent = player:WaitForChild("PlayerGui")

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
local shortcuts: { TextButton } = {}
for _, item in ipairs({ { "Ilhas", "ilha" }, { "Mapa", "mapa" }, { "Barcos", "barco" }, { "Montarias", "montaria" } }) do
	local name, icon = item[1], item[2]
	local b = Instance.new("TextButton")
	b.Name = "Atalho" .. name
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundColor3, b.BackgroundTransparency = C.panel, 0.35
	b.BorderSizePixel = 0
	Ui.corner(b, UDim.new(0.5, 0))
	HudArte.put(b, icon, 0.62)
	Ui.alive(b, Ui.gild(b, 3), 1.1)
	b.Parent = gui
	local tip = Ui.label(b, "Tip", name, UDim2.new(0.5, -45, 1, 4), UDim2.fromOffset(90, 18), 14, Enum.TextXAlignment.Center)
	tip.ZIndex = 9
	tip.Visible = false
	b.MouseEnter:Connect(function()
		tip.Visible = true
	end)
	b.MouseLeave:Connect(function()
		tip.Visible = false
	end)
	b.Activated:Connect(function()
		HudWindows.toggle(name)
	end)
	table.insert(shortcuts, b)
end
local function pill(name: string, width: number): (Frame, TextLabel)
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = UDim2.fromOffset(width, 26)
	f.BackgroundColor3, f.BackgroundTransparency = C.panel, 0.35
	f.BorderSizePixel = 0
	Ui.corner(f, 13)
	Ui.gild(f, 2)
	f.Parent = gui
	local t = Ui.label(f, "Text", "", UDim2.fromOffset(12, 2), UDim2.new(1, -24, 1, -4), 15, Enum.TextXAlignment.Center)
	return f, t
end
local place, placeText = pill("Lugar", 150)
placeText.TextTruncate = Enum.TextTruncate.AtEnd
local online, onlineText = pill("Online", 96)
onlineText.Position, onlineText.Size = UDim2.fromOffset(26, 2), UDim2.new(1, -36, 1, -4)
local lamp = Instance.new("Frame")
lamp.Name = "Lamp"
lamp.AnchorPoint, lamp.Position, lamp.Size = Vector2.new(0.5, 0.5), UDim2.new(0, 17, 0.5, 0), UDim2.fromOffset(9, 9)
lamp.BackgroundColor3 = Color3.fromRGB(80, 226, 130)
lamp.BorderSizePixel = 0
Ui.corner(lamp, UDim.new(0.5, 0))
lamp.Parent = online

-- bússola
local strip = Instance.new("Frame")
strip.Name = "Bussola"
strip.AnchorPoint = Vector2.new(0.5, 0)
strip.Position = UDim2.new(0.5, 0, 0, 6)
strip.BackgroundColor3 = C.deep
strip.BorderSizePixel = 0
strip.ClipsDescendants = true
Ui.corner(strip, 8)
do
	local g = Instance.new("UIGradient") -- some nas pontas
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.5), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(0.75, 0.5), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = strip
end
strip.Parent = gui
local SPAN = 150 -- graus à vista
local NAMES = { [0] = "N", [45] = "NE", [90] = "L", [135] = "SE", [180] = "S", [225] = "SO", [270] = "O", [315] = "NO" }
type Tick = { deg: number, line: Frame, text: TextLabel?, rest: number }
local ticks: { Tick } = {}
for deg = 0, 345, 15 do
	local name = NAMES[deg]
	local line = Instance.new("Frame")
	line.Name = "Tick" .. deg
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Size = UDim2.fromOffset(if name then 2 else 1, if name then 8 else 6)
	line.BackgroundColor3 = WHITE
	line.BorderSizePixel = 0
	line.Parent = strip
	local text = Ui.label(strip, "Mark" .. deg, name or tostring(deg), UDim2.new(), UDim2.fromOffset(34, if name then 20 else 13), if name then 18 else 11, Enum.TextXAlignment.Center)
	text.AnchorPoint = Vector2.new(0.5, 0)
	if deg == 0 then
		text.TextColor3 = C.accent
	elseif not name then
		text.TextColor3 = C.muted
	end
	table.insert(ticks, { deg = deg, line = line, text = text, rest = if name then 0 else 0.35 })
end
local needle = Instance.new("Frame") -- losango do meio: para onde você olha
needle.Name = "Needle"
needle.AnchorPoint = Vector2.new(0.5, 0.5)
needle.Size = UDim2.fromOffset(9, 9)
needle.Rotation = 45
needle.BackgroundColor3 = C.accent
needle.BorderSizePixel = 0
needle.ZIndex = 3
needle.Parent = gui
local angle = Ui.label(gui, "Angle", "0°", UDim2.new(), UDim2.fromOffset(44, 16), 13, Enum.TextXAlignment.Center)
angle.AnchorPoint = Vector2.new(0.5, 0)
angle.TextColor3 = C.muted

-- marcadores: 1 = missão; os outros são companheiros de festa
type Marker = { frame: Frame, note: TextLabel }
local markers: { Marker } = {}
for i = 1, 4 do
	local f = Ui.medal(gui, if i == 1 then "Alvo" else "Amigo" .. (i - 1), if i == 1 then "missao" else "personagem", 22, if i == 1 then C.orange else C.blue)
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.ZIndex = 5
	f.Visible = false
	local note = Ui.label(f, "Note", "", UDim2.new(0.5, -40, 1, 0), UDim2.fromOffset(80, 14), 12, Enum.TextXAlignment.Center)
	note.TextStrokeTransparency = 0.2
	note.ZIndex = 6
	markers[i] = { frame = f, note = note }
end

--------------------------------------------------------------------------------
-- LUGAR DE CADA PEÇA: ao lado dos botões do Roblox, sem encostar neles nem na bússola
--------------------------------------------------------------------------------
local camera = workspace.CurrentCamera
local WIDTH, MID = 420, 0
local function arrange()
	local view = camera.ViewportSize
	if view.X < 50 then
		return
	end
	local inset = GuiService.TopbarInset
	local left = (if inset then inset.Min.X else 0) + 10
	local right = if inset and inset.Max.X > 0 then inset.Max.X else view.X
	local tall = math.max(36, if inset then inset.Height else 36)
	local size = if touch then 34 else 30
	WIDTH = math.clamp(view.X * 0.32, 190, 460)
	MID = view.X / 2
	local limit = MID - WIDTH / 2 - 8
	local y = math.floor((tall - size) / 2)
	strip.Size = UDim2.fromOffset(WIDTH, 34)
	strip.Position = UDim2.new(0.5, 0, 0, 3)
	needle.Position = UDim2.new(0.5, 0, 0, 37)
	angle.Position = UDim2.new(0.5, 0, 0, 43)
	local x = left
	for _, b in ipairs(shortcuts) do
		b.Visible = x + size <= limit
		b.Position, b.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(size, size)
		x += size + 6
	end
	local room = limit - x - 4
	place.Visible = room >= 110
	place.Position, place.Size = UDim2.fromOffset(x + 4, math.floor((tall - 26) / 2)), UDim2.fromOffset(math.min(170, room), 26)
	online.Position = UDim2.fromOffset(right - 96 - 12, math.floor((tall - 26) / 2))
	online.Visible = right - 108 >= MID + WIDTH / 2 + 8
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(arrange)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(arrange)
arrange()

--------------------------------------------------------------------------------
-- CONTAS
--------------------------------------------------------------------------------
local function turn(from: Vector3, to: Vector3): number -- graus a partir do norte, no sentido do relógio
	return math.deg(math.atan2(to.X - from.X, -(to.Z - from.Z))) % 360
end
local function offset(deg: number, heading: number): number -- -180 a 180: quanto está para a direita de quem olha
	return (deg - heading + 540) % 360 - 180
end

-- alvo da missão: o inimigo vivo mais perto; se nenhum está carregado, o meio da ilha dele
local target: Vector3? = nil
local function findTarget(from: Vector3)
	local quest = QuestConfig.get(player:GetAttribute("QuestId"))
	target = nil
	if not quest then
		return
	end
	local best = math.huge
	local folder = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(if folder then folder:GetChildren() else {}) do
		local root = if m:IsA("Model") and m:GetAttribute("EnemyId") == quest.Enemy and m:GetAttribute("Alive") ~= false then m.PrimaryPart else nil
		local d = if root then (root.Position - from).Magnitude else math.huge
		if root and d < best then
			best, target = d, root.Position
		end
	end
	if not target then
		local enemy = GameConfig.getEnemy(quest.Enemy)
		for _, zone in ipairs(SeaTerrain.Zones) do
			if enemy and zone.Id == enemy.IslandId then
				target = zone.Center
			end
		end
	end
end

local function put(marker: Marker, from: Vector3, to: Vector3, heading: number)
	local delta = math.clamp(offset(turn(from, to), heading), -SPAN / 2, SPAN / 2) -- fora da vista ele fica na ponta
	marker.frame.Visible = true
	marker.frame.Position = UDim2.fromOffset(MID + delta / SPAN * (WIDTH - 24), 40)
	marker.note.Text = string.format("%dm", ((to - from) * Vector3.new(1, 0, 1)).Magnitude / 3.57) -- 1 metro = 3,57 studs
end

local shown = -1000
local slow = 0
RunService.RenderStepped:Connect(function(dt: number)
	local look = camera.CFrame.LookVector
	local heading = math.deg(math.atan2(look.X, -look.Z)) % 360
	if math.abs(offset(heading, shown)) > 0.15 or shown < 0 then
		shown = heading
		for _, t in ipairs(ticks) do
			local delta = offset(t.deg, heading)
			local inside = math.abs(delta) < SPAN / 2
			t.line.Visible = inside
			if t.text then
				t.text.Visible = inside
			end
			if inside then
				local x = WIDTH / 2 + delta / SPAN * WIDTH
				local fade = math.clamp((math.abs(delta) / (SPAN / 2) - 0.6) / 0.4, 0, 1)
				local clear = t.rest + (1 - t.rest) * fade
				t.line.Position = UDim2.fromOffset(x, 33)
				t.line.BackgroundTransparency = clear
				if t.text then
					t.text.Position = UDim2.fromOffset(x, if NAMES[t.deg] then 3 else 9)
					t.text.TextTransparency = clear
					t.text.TextStrokeTransparency = 0.6 + 0.4 * fade
				end
			end
		end
		angle.Text = string.format("%d°", heading)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local from = if root and root:IsA("BasePart") then root.Position else camera.CFrame.Position
	slow -= dt
	if slow <= 0 then
		slow = 0.4
		findTarget(from)
		local zone = SeaTerrain.zoneAt(from)
		placeText.Text = string.upper(if zone then zone.Name else "Mar aberto")
		onlineText.Text = #Players:GetPlayers() .. " ONLINE"
	end
	local goal = target
	if goal then
		put(markers[1], from, goal, heading)
	else
		markers[1].frame.Visible = false
	end
	local party = player:GetAttribute("Party")
	local i = 1
	if party then
		for _, p in ipairs(Players:GetPlayers()) do
			local there = p ~= player and p:GetAttribute("Party") == party and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if there and there:IsA("BasePart") and markers[i + 1] then
				i += 1
				put(markers[i], from, there.Position, heading)
			end
		end
	end
	for k = i + 1, #markers do
		markers[k].frame.Visible = false
	end
	angle.Visible = not markers[1].frame.Visible or math.abs(markers[1].frame.Position.X.Offset - MID) > 46
end)
