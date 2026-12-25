--!strict
-- ImpactFrames (ModuleScript) — ReplicatedStorage > Modules > ImpactFrames
-- Quadros de impacto de anime: por um instante o cenário vira um desenho chapado, com riscos saindo do ponto do golpe e os
-- personagens em silhueta. O fundo é uma folha 3D colada na câmera; as silhuetas são contornos (Highlight) que aparecem por cima dela.
-- Roda só no CLIENTE. Cada sequência é uma única troca escuro > claro > escuro e há um descanso entre elas, por causa de quem é
-- sensível a luz piscando. Quem desliga o tremor da tela (janela Gráficos) ou pede menos movimento no aparelho não vê nada disso.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Ajustes = require(script.Parent:WaitForChild("Ajustes"))
local ImpactFrames = {}
export type Panel = { Back: Color3, Ink: Color3, Time: number }

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
ImpactFrames.Strong = { { Back = BLACK, Ink = WHITE, Time = 0.07 }, { Back = Color3.fromRGB(236, 214, 255), Ink = Color3.fromRGB(40, 0, 70), Time = 0.05 } } :: { Panel }
ImpactFrames.Light = { { Back = BLACK, Ink = WHITE, Time = 0.05 } } :: { Panel }
ImpactFrames.Rest = 0.9 -- segundos entre uma sequência e outra
ImpactFrames.Bodies = 8 -- silhuetas ao mesmo tempo
ImpactFrames.Count = 0 -- quantas já passaram nesta tela

local DEPTH = 0.7 -- distância da folha até a câmera
local MARGIN = 1.12 -- a folha passa um pouco da tela, para o tremor não mostrar a beirada
local last = -9
local sheet: { part: Part, gui: SurfaceGui, marks: { Highlight } }?

-- sequência na cor do golpe. force 1 = acerto forte, 2 = habilidade, 3 = golpe final
function ImpactFrames.panels(color: Color3, force: number): { Panel }
	local h, s, _ = color:ToHSV()
	local deep = Color3.fromHSV(h, math.min(1, s * 1.1), 0.16)
	local pale = Color3.fromHSV(h, s * 0.16, 1)
	local hot = Color3.fromHSV(h, s * 0.55, 1)
	if force <= 1 then
		return { { Back = deep, Ink = WHITE, Time = 0.05 } }
	elseif force == 2 then
		return { { Back = BLACK, Ink = WHITE, Time = 0.06 }, { Back = pale, Ink = deep, Time = 0.05 } }
	end
	return { { Back = BLACK, Ink = WHITE, Time = 0.07 }, { Back = pale, Ink = BLACK, Time = 0.06 }, { Back = deep, Ink = hot, Time = 0.06 } }
end

local function setup()
	local part = Instance.new("Part")
	part.Name = "FolhaDeImpacto"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ImpactFrames"
	gui.Face = Enum.NormalId.Back -- o lado virado para a câmera
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Adornee = part
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local made = { part = part, gui = gui, marks = {} :: { Highlight } }
	sheet = made
	return made
end

local function draw(parent: Instance, panel: Panel, center: Vector2, screen: Vector2): Frame
	local back = Instance.new("Frame")
	back.Name = "ImpactPanel"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = panel.Back
	back.BorderSizePixel = 0
	back.ClipsDescendants = true
	local reach = screen.Magnitude
	for i = 1, 40 do
		local a = (i + math.random() * 0.8) / 40 * math.pi * 2
		local from, long = screen.Y * (0.12 + math.random() * 0.26), reach * (0.35 + math.random() * 0.6)
		local mid = center + Vector2.new(math.cos(a), math.sin(a)) * (from + long / 2)
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromOffset(mid.X, mid.Y)
		line.Size = UDim2.fromOffset(long, 2 + math.random() ^ 2 * screen.Y * 0.035)
		line.Rotation = math.deg(a)
		line.BackgroundColor3 = panel.Ink
		line.BorderSizePixel = 0
		local g = Instance.new("UIGradient") -- perto do golpe o risco some em ponta
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 0) })
		g.Parent = line
		line.Parent = back
	end
	back.Parent = parent
	return back
end

-- os corpos mais perto do golpe viram silhueta
local function bodies(point: Vector3): { Model }
	local found: { { model: Model, gap: number } } = {}
	local function add(m: Instance?)
		local root = m and m:IsA("Model") and m.PrimaryPart
		if root then
			local gap = (root.Position - point).Magnitude
			if gap < 120 then
				table.insert(found, { model = m :: Model, gap = gap })
			end
		end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		add(player.Character)
	end
	local enemies = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(if enemies then enemies:GetChildren() else {}) do
		add(m)
	end
	table.sort(found, function(a, b)
		return a.gap < b.gap
	end)
	local list = {}
	for i = 1, math.min(#found, ImpactFrames.Bodies) do
		list[i] = found[i].model
	end
	return list
end

function ImpactFrames.allowed(): boolean
	local me = Players.LocalPlayer
	return not Ajustes.calm() and Ajustes.flash() >= 1 and me:GetAttribute("Shake") ~= "Zero" and os.clock() - last >= ImpactFrames.Rest
end

-- espera os quadros passarem; use task.spawn se não quiser esperar. Devolve falso se não mostrou
function ImpactFrames.play(point: Vector3, panels: { Panel }): boolean
	local camera = workspace.CurrentCamera
	if not camera or not ImpactFrames.allowed() then
		return false
	end
	last = os.clock()
	ImpactFrames.Count += 1
	local s = sheet or setup()
	local screen = camera.ViewportSize * MARGIN
	s.gui.CanvasSize = screen
	local function fit()
		local tall = 2 * DEPTH * math.tan(math.rad(camera.FieldOfView) / 2) * MARGIN
		s.part.Size = Vector3.new(tall * screen.X / screen.Y, tall, 0.02)
		s.part.CFrame = camera.CFrame * CFrame.new(0, 0, -DEPTH)
	end
	fit()
	s.part.Color = panels[1].Back
	s.part.Parent = workspace
	s.gui.Enabled = true
	local follow = RunService.RenderStepped:Connect(fit)
	local shown = bodies(point)
	for i, model in ipairs(shown) do
		local mark = s.marks[i]
		if not mark then
			mark = Instance.new("Highlight")
			mark.Name = "Silhueta"
			mark.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			mark.FillTransparency, mark.OutlineTransparency = 0, 0
			mark.Parent = s.gui
			s.marks[i] = mark
		end
		mark.Adornee = model
		mark.Enabled = true
	end
	local spot, seen = camera:WorldToViewportPoint(point)
	local center = if seen then Vector2.new(spot.X, spot.Y) + camera.ViewportSize * (MARGIN - 1) / 2 else screen / 2
	for _, panel in ipairs(panels) do
		s.part.Color = panel.Back
		for i = 1, #shown do
			s.marks[i].FillColor, s.marks[i].OutlineColor = panel.Ink, panel.Back
		end
		local frame = draw(s.gui, panel, center, screen)
		task.wait(panel.Time)
		frame:Destroy()
	end
	follow:Disconnect()
	for _, mark in ipairs(s.marks) do
		mark.Enabled = false
		mark.Adornee = nil
	end
	s.gui.Enabled = false
	s.part.Parent = nil
	return true
end

-- o jeito normal de pedir: na cor do golpe, sem esperar
function ImpactFrames.strike(point: Vector3, color: Color3, force: number)
	task.spawn(ImpactFrames.play, point, ImpactFrames.panels(color, force))
end

return ImpactFrames
