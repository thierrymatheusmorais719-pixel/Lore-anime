--!strict
-- SeaClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > SeaClient
-- Mapa do mar (tecla M ou Menu > Mapa), nome da ilha ao chegar e o clima (luz e névoa) das ilhas do SeaConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local Scenery = require(Modules:WaitForChild("Scenery"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))
local Terras = require(Modules:WaitForChild("Terras"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))

local player = Players.LocalPlayer
local rgb = Color3.fromRGB
local INK = Ui.C.stroke
local TONE = { Wano = rgb(244, 150, 184), Toca = rgb(214, 112, 48), Praia = rgb(238, 210, 146), Selva = rgb(72, 150, 70), Bosque = rgb(98, 142, 62), Arena = rgb(206, 176, 110), Dunas = rgb(232, 180, 96), Neve = rgb(232, 242, 255), Forte = rgb(120, 146, 206), Ceu = rgb(255, 186, 220), Magma = rgb(226, 84, 48), Folhas = rgb(98, 172, 82) }

-- Ki recomendado de cada lugar: o do inimigo comum que vive lá
local advice: { [string]: number } = {}
for _, enemy in ipairs(GameConfig.Enemies) do
	if not enemy.IsBoss or not advice[enemy.IslandId] then
		advice[enemy.IslandId] = enemy.RecommendedKi
	end
end

local gui = Instance.new("ScreenGui")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Name = "SeaHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, r: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = r
	c.Parent = parent
end
local function outline(parent: Instance, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end
local function label(parent: Instance, name: string, text: string, pos: UDim2, size: UDim2, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position, t.Size = pos, size
	t.Font = Ui.FONT
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeColor3 = INK
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = parent
	return t
end

--------------------------------------------------------------------------------
-- MAPA
--------------------------------------------------------------------------------
local map, closeButton = Ui.window(gui, "SeaMap", "Mapa do " .. SeaConfig.Name, 560, 560, Ui.C.blue)
map.BackgroundColor3, map.BackgroundTransparency = rgb(17, 40, 62), 0.04
for i = 1, 5 do -- linhas de navegação 
	for _, across in ipairs({ true, false }) do
		local line = Instance.new("Frame")
		line.Name = "Rhumb"
		line.BorderSizePixel = 0
		line.BackgroundColor3 = rgb(150, 200, 235)
		line.BackgroundTransparency = 0.88
		line.Size = if across then UDim2.new(1, -26, 0, 1) else UDim2.new(0, 1, 1, -26)
		line.Position = if across then UDim2.new(0, 13, i / 6, 0) else UDim2.new(i / 6, 0, 0, 13)
		line.Parent = map
	end
end
local north = label(map, "North", "N\n▲", UDim2.new(0.5, -20, 0, 8), UDim2.fromOffset(40, 40), Ui.C.accent)
north.ZIndex = 4

local function onMap(pos: Vector3): UDim2
	return UDim2.fromScale(0.5 + pos.X / SeaConfig.Half * 0.47, 0.5 + pos.Z / SeaConfig.Half * 0.47)
end
local ASIDE = { Bosque = -1, Naufragio = -1 } -- ilhas com outra logo embaixo: o nome vai para o lado
for _, zone in ipairs(SeaTerrain.Zones) do
	local isle = SeaConfig.get(zone.Id)
	local dot = Instance.new("Frame")
	dot.Name = zone.Id
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = onMap(zone.Center)
	local size = math.max(zone.Radius / SeaConfig.Half * 0.94, 0.045)
	dot.Size = UDim2.fromScale(size, size)
	dot.BackgroundColor3 = if isle then TONE[isle.Style] elseif zone.Kind == "City" then rgb(150, 150, 170) else rgb(116, 200, 96)
	corner(dot, UDim.new(if zone.Half then 0.17 else 0.5, 0)) -- a ilha inicial é quase quadrada
	dot.ZIndex = if zone.Half then 1 else 2
	outline(dot, 2)
	dot.Parent = map
	local ki = advice[zone.Id]
	local caption = zone.Name .. (if ki and ki > 0 then '\n<font color="rgb(255,160,130)">Ki ' .. NumberFormat.short(ki) .. "</font>" else "")
	local tip = label(map, zone.Id .. "Name", caption, onMap(zone.Center) + UDim2.new(-0.09, 0, size / 2, 2), UDim2.new(0.18, 0, 0, 42), if zone.Kind == "Main" then rgb(170, 236, 170) else rgb(232, 236, 245))
	tip.TextStrokeTransparency = 0.4
	local aside = ASIDE[zone.Id]
	if aside then
		tip.Position = onMap(zone.Center) + UDim2.new(if aside > 0 then size / 2 + 0.01 else -size / 2 - 0.19, 0, 0, -20)
		tip.TextXAlignment = if aside > 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	end
	tip.ZIndex = 2 -- o nome fica por cima da ilha vizinha
	tip.TextScaled = false
	tip.TextSize = 15
	tip.RichText = true
	tip.TextWrapped = true -- nome comprido quebra em duas linhas e não encosta no vizinho
	tip.TextYAlignment = Enum.TextYAlignment.Top
	tip.ZIndex = 3
end
do -- dentro da ilha inicial: o canal dos barcos, as estradas e o nome das regiões
	local dot = map:FindFirstChild(Terras.Home) :: Frame
	local name = map:FindFirstChild(Terras.Home .. "Name") :: TextLabel
	name.Position, name.AnchorPoint, name.TextXAlignment = onMap(Vector3.new(0, 0, -170)), Vector2.new(0.5, 1), Enum.TextXAlignment.Center
	name.ZIndex = 4
	local w = Terras.Half * 2
	local function line(x1: number, z1: number, x2: number, z2: number, wide: number, color: Color3)
		local f = Instance.new("Frame")
		f.Name, f.BorderSizePixel, f.BackgroundColor3, f.AnchorPoint = "Traco", 0, color, Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5 + (x1 + x2) / 2 / w, 0.5 + (z1 + z2) / 2 / w)
		f.Size = UDim2.new(math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2) / w, 1, 0, wide)
		f.Rotation = math.deg(math.atan2(z2 - z1, x2 - x1))
		f.Parent = dot
	end
	line(-10, 420, -10, Terras.Half, 16, map.BackgroundColor3)
	for _, road in ipairs(Terras.Roads) do
		for i = 2, #road.Points do
			local a, b = road.Points[i - 1], road.Points[i]
			line(a[1], a[2], b[1], b[2], 2, rgb(214, 194, 150))
		end
	end
	for _, place in ipairs(Terras.Places) do
		if place.Id == "Colinas" then
			continue -- fica em cima do nome do Porto Aurora
		end
		local at = onMap(Vector3.new(place.X, 0, place.Z))
		local tip = label(map, "Regiao" .. place.Id, place.Name, at, UDim2.fromScale(0.105, 0.045), rgb(255, 246, 214))
		tip.AnchorPoint, tip.TextScaled, tip.TextSize, tip.TextWrapped = Vector2.new(0.5, 0.5), false, 9, true
		tip.TextStrokeTransparency, tip.ZIndex = 0.35, 4
	end
end
do -- toca do Kraken
	local lair = SeaLifeConfig.Kraken.Lair
	local mark = Ui.medal(map, "Kraken", "fera", 34, Ui.C.red)
	mark.Position = onMap(lair)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.ZIndex = 3
	local tip = label(map, "KrakenName", "Toca do Kraken", onMap(lair) + UDim2.fromOffset(20, -10), UDim2.fromOffset(110, 18), rgb(255, 150, 130))
	tip.TextXAlignment = Enum.TextXAlignment.Left
	tip.TextStrokeTransparency = 1
	tip.ZIndex = 3
end
local me = label(map, "Me", "▲", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(28, 28), rgb(222, 44, 36))
me.AnchorPoint = Vector2.new(0.5, 0.5)
me.ZIndex = 5

HudWindows.register("Mapa", function(open: boolean)
	Ui.show(map, open, Ui.fit(560, 560))
end)
local function toggle()
	HudWindows.toggle("Mapa")
end
closeButton.Activated:Connect(toggle)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.M then
		toggle()
	end
end)

--------------------------------------------------------------------------------
-- CHEGADA NUMA ILHA
--------------------------------------------------------------------------------
local title = label(gui, "IsleTitle", "", UDim2.new(0.5, -300, 0, 134), UDim2.fromOffset(600, 58), rgb(255, 232, 170))
local subtitle = label(gui, "IsleSubtitle", "", UDim2.new(0.5, -300, 0, 194), UDim2.fromOffset(600, 26), Ui.C.muted)
title.TextTransparency, subtitle.TextTransparency = 1, 1
title.TextStrokeTransparency, subtitle.TextStrokeTransparency = 1, 1
local serial = 0
local function announce(zone: any) -- uma ilha ou uma região da ilha inicial
	serial += 1
	local mine = serial
	title.Text = zone.Name
	local ki = advice[zone.Id]
	local place: any = GameConfig.getIsland(zone.Id) or SeaConfig.get(zone.Id)
	local parts = {}
	if ki and ki > 0 then
		table.insert(parts, "Ki recomendado: " .. NumberFormat.short(ki))
	end
	if place and place.KiMultiplier > 1 then
		table.insert(parts, "Treino x" .. tostring(place.KiMultiplier))
	end
	subtitle.Text = table.concat(parts, "   ·   ")
	local function fade(to: number)
		for _, t in ipairs({ title, subtitle }) do
			TweenService:Create(t, TweenInfo.new(0.6), { TextTransparency = to, TextStrokeTransparency = to }):Play()
		end
	end
	fade(0)
	task.delay(3.2, function()
		if serial == mine then
			fade(1)
		end
	end)
end

--------------------------------------------------------------------------------
-- LAÇO: seta do mapa, nome da ilha e clima
--------------------------------------------------------------------------------
local lastPlace: Terras.Place? = nil
local lastZone, mood = "Vila", ""
while true do
	task.wait(0.2)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local zone = SeaTerrain.zoneAt(root.Position)
		if map.Visible then
			local look = root.CFrame.LookVector
			me.Position = onMap(root.Position)
			me.Rotation = math.deg(math.atan2(look.X, -look.Z))
		end
		if zone and zone.Id ~= lastZone then
			announce(zone)
		end
		lastZone = if zone then zone.Id else ""
		local place = if zone and zone.Id == Terras.Home then Terras.placeAt(root.Position.X, root.Position.Z) else nil
		if place and place ~= lastPlace then
			announce(place)
		end
		lastPlace = place or lastPlace
		local isle = if zone then SeaConfig.get(zone.Id) else nil
		local wanted = if isle then isle.Style elseif zone then zone.Id else "Mar"
		if wanted ~= mood then
			mood = wanted
			Scenery.applyMood(wanted)
		end
	end
end
