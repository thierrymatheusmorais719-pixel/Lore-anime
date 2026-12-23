--!strict
-- ImpactFrames (ModuleScript) — ReplicatedStorage > Modules > ImpactFrames
-- Quadros de impacto de anime: por um instante a tela vira um desenho de fundo chapado com riscos saindo do ponto do golpe.
-- Roda só no CLIENTE. São poucos quadros e nunca repetidos em sequência longa, por causa de quem é sensível a luz piscando.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local ImpactFrames = {}
export type Panel = { Back: Color3, Ink: Color3, Time: number }

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
ImpactFrames.Strong = { { Back = BLACK, Ink = WHITE, Time = 0.07 }, { Back = Color3.fromRGB(236, 214, 255), Ink = Color3.fromRGB(40, 0, 70), Time = 0.05 } } :: { Panel }
ImpactFrames.Light = { { Back = BLACK, Ink = WHITE, Time = 0.05 } } :: { Panel }

local gui: ScreenGui?
local last = -9

local function draw(parent: ScreenGui, panel: Panel, center: Vector2, screen: Vector2): Frame
	local back = Instance.new("Frame")
	back.Name = "ImpactPanel"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = panel.Back
	back.BackgroundTransparency = 0.12 -- deixa a silhueta da cena aparecer de leve
	back.BorderSizePixel = 0
	local reach = screen.Magnitude
	for i = 1, 34 do
		local a = (i + math.random() * 0.8) / 34 * math.pi * 2
		local from, long = screen.Y * (0.1 + math.random() * 0.22), reach * (0.35 + math.random() * 0.6)
		local mid = center + Vector2.new(math.cos(a), math.sin(a)) * (from + long / 2)
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromOffset(mid.X, mid.Y)
		line.Size = UDim2.fromOffset(long, 2 + math.random() ^ 2 * screen.Y * 0.03)
		line.Rotation = math.deg(a)
		line.BackgroundColor3 = panel.Ink
		line.BorderSizePixel = 0
		local g = Instance.new("UIGradient") -- perto do golpe o risco some em ponta
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 0) })
		g.Parent = line
		line.Parent = back
	end
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromOffset(center.X, center.Y)
	glow.Size = UDim2.fromOffset(screen.Y * 0.24, screen.Y * 0.24)
	glow.BackgroundColor3 = panel.Ink
	glow.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = glow
	glow.Parent = back
	back.Parent = parent
	return back
end

-- espera os quadros passarem; use task.spawn se não quiser esperar
function ImpactFrames.play(point: Vector3, panels: { Panel })
	local camera = workspace.CurrentCamera
	if not camera or GuiService.ReducedMotionEnabled or os.clock() - last < 0.6 then
		return
	end
	last = os.clock()
	local screenGui = gui
	if not screenGui or not screenGui.Parent then
		local g = Instance.new("ScreenGui")
		g.Name = "ImpactFrames"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 60
		g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		gui, screenGui = g, g
	end
	local screen = camera.ViewportSize
	local spot, seen = camera:WorldToViewportPoint(point)
	local center = if seen then Vector2.new(spot.X, spot.Y) else screen / 2
	for _, panel in ipairs(panels) do
		local frame = draw(screenGui :: ScreenGui, panel, center, screen)
		task.wait(panel.Time)
		frame:Destroy()
	end
end

return ImpactFrames
