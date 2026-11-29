-- SEQUÊNCIA DE ABATES (Frenesi) no cliente: contador grande "x23" à direita que pula a cada abate, barra da janela
-- drenando (pisca no fim), chamada no centro da tela a cada patamar (EMBALADO, FRENESI, IMPARÁVEL, LENDÁRIO,
-- MÍTICO) com pulso de cor e anel de energia no chão em volta do jogador, brilho nas bordas da tela que cresce
-- com o patamar e o resumo quando a sequência acaba ("+1.234 moedas", "NOVO RECORDE!").
-- Só mostra o que o servidor manda (Push "Streak"/"StreakEnd"); os bônus são calculados lá.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Streak = require(Shared.Config.Streak)
local UIKit = require(script.Parent.UIKit)
local State = require(script.Parent.State)

local StreakHUD = {}
local T = UIKit.Theme
local new = UIKit.new

local gui: ScreenGui
local box, countLabel, tierLabel, nextLabel, barFill, boxScale
local edges = {}
local current = { count = 0, tier = 0, window = Streak.window, last = 0, active = false }

local BASE = Color3.fromRGB(255, 255, 255)

local function tween(inst: Instance, time: number, goal, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

local function lowVfx(): boolean
	return State.profile and State.profile.settings and State.profile.settings.vfx == "Low"
end

local function tierColor(idx: number): Color3
	local t = Streak.Tiers[idx]
	return t and t.color or BASE
end

local function build()
	gui = UIKit.screen("StreakHUD", 6)
	local mobile = UIKit.isMobile()
	-- brilho nas bordas (4 faixas com gradiente de transparência)
	for i, spec in ipairs({
		{ UDim2.new(1, 0, 0, 90), UDim2.new(0, 0, 0, 0), 90 },
		{ UDim2.new(1, 0, 0, 90), UDim2.new(0, 0, 1, -90), -90 },
		{ UDim2.new(0, 120, 1, 0), UDim2.new(0, 0, 0, 0), 0 },
		{ UDim2.new(0, 120, 1, 0), UDim2.new(1, -120, 0, 0), 180 },
	}) do
		local f = new("Frame", { Name = "Edge" .. i, Size = spec[1], Position = spec[2], BackgroundColor3 = BASE, BackgroundTransparency = 1,
			BorderSizePixel = 0, ZIndex = 1, Parent = gui })
		new("UIGradient", { Rotation = spec[3], Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }), Parent = f })
		table.insert(edges, f)
	end
	box = new("Frame", { Name = "Counter", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, mobile and 0.34 or 0.42, 0),
		Size = UDim2.fromOffset(210, 128), BackgroundTransparency = 1, Visible = false, ZIndex = 5, Parent = gui })
	boxScale = new("UIScale", { Parent = box })
	countLabel = new("TextLabel", { Name = "Count", Size = UDim2.new(1, 0, 0, 74), BackgroundTransparency = 1, Text = "x0", Font = T.title,
		TextSize = 70, TextColor3 = BASE, TextStrokeColor3 = T.stroke, TextStrokeTransparency = 0, TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6, Parent = box })
	new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 200, 220)), Rotation = 90, Parent = countLabel })
	tierLabel = new("TextLabel", { Name = "Tier", Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1,
		Text = "ABATES", Font = T.bold, TextSize = 20, TextColor3 = BASE, TextStrokeColor3 = T.stroke, TextStrokeTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6, Parent = box })
	local bar = new("Frame", { Name = "Window", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 98), Size = UDim2.fromOffset(170, 9),
		BackgroundColor3 = T.scrim, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 6, Parent = box })
	UIKit.corner(bar, 5)
	UIKit.stroke(bar, T.stroke, 2)
	barFill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BASE, BorderSizePixel = 0, ZIndex = 7, Parent = bar })
	UIKit.corner(barFill, 5)
	nextLabel = new("TextLabel", { Name = "Next", Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1,
		Text = "", Font = T.body, TextSize = 13, TextColor3 = T.muted, TextStrokeColor3 = T.stroke, TextStrokeTransparency = 0.2,
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6, Parent = box })
end

local function setEdges(idx: number, flash: boolean?)
	local col = tierColor(idx)
	-- patamar 1 quase nada; o Mítico pulsa forte
	local base = idx <= 1 and 1 or (1 - 0.1 * (idx - 1))
	for _, f in ipairs(edges) do
		f.BackgroundColor3 = col
		if flash and not lowVfx() then
			f.BackgroundTransparency = 0.35
			tween(f, 0.6, { BackgroundTransparency = base })
		else
			f.BackgroundTransparency = base
		end
	end
end

-- anel de energia no chão em volta do personagem (efeito local)
local function groundRing(color: Color3, size: number)
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = workspace.CurrentCamera
	if not root or not cam or lowVfx() then
		return
	end
	local folder = cam:FindFirstChild("LocalFx") or new("Folder", { Name = "LocalFx", Parent = cam })
	for k = 0, 1 do
		local ring = new("Part", { Name = "StreakRing", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.15,
			Size = Vector3.new(0.3, 2, 2), CFrame = CFrame.new(root.Position - Vector3.new(0, 2.8, 0)) * CFrame.Angles(0, 0, math.pi / 2), Parent = folder })
		local grow = size * (k == 0 and 1 or 0.6)
		task.delay(k * 0.12, function()
			tween(ring, 0.55, { Size = Vector3.new(0.15, grow, grow), Transparency = 1 })
		end)
		task.delay(0.8 + k * 0.12, function()
			ring:Destroy()
		end)
	end
end

-- chamada grande no centro da tela
local function callout(text: string, sub: string?, color: Color3, big: boolean)
	local holder = new("Frame", { Name = "Callout", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(700, 130),
		BackgroundTransparency = 1, ZIndex = 20, Parent = gui })
	local sc = new("UIScale", { Scale = big and 3 or 1.8, Parent = holder })
	-- faixas de velocidade atrás do texto
	for i = 1, (big and not lowVfx()) and 6 or 0 do
		local y = (i - 0.5) / 6
		local line = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.3, 0.2 + y * 0.6),
			Size = UDim2.new(0, 0, 0, math.random(3, 7)), BackgroundColor3 = color, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 20, Parent = holder })
		tween(line, 0.35, { Size = UDim2.new(1.4, 0, 0, line.Size.Y.Offset), BackgroundTransparency = 1 })
	end
	local label = new("TextLabel", { Size = UDim2.new(1, 0, 0, 92), BackgroundTransparency = 1, Text = text, Font = T.title, TextSize = big and 86 or 54,
		TextColor3 = BASE, TextStrokeColor3 = T.stroke, TextStrokeTransparency = 0, TextTransparency = 1, Rotation = big and -4 or 0, ZIndex = 22, Parent = holder })
	new("UIGradient", { Color = ColorSequence.new(UIKit.lighten(color, 0.55), color), Rotation = 90, Parent = label })
	new("UIStroke", { Color = UIKit.darken(color, 0.6), Thickness = 4, Parent = label })
	local subLabel
	if sub then
		subLabel = new("TextLabel", { Position = UDim2.fromOffset(0, 90), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = sub, Font = T.bold,
			TextSize = 24, TextColor3 = BASE, TextStrokeColor3 = T.stroke, TextStrokeTransparency = 0, TextTransparency = 1, ZIndex = 22, Parent = holder })
	end
	tween(sc, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(label, 0.12, { TextTransparency = 0 })
	if subLabel then
		task.delay(0.12, function()
			tween(subLabel, 0.2, { TextTransparency = 0 })
		end)
	end
	task.delay(big and 1.1 or 1.5, function()
		tween(holder, 0.35, { Position = UDim2.fromScale(0.5, 0.33) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween(label, 0.35, { TextTransparency = 1, TextStrokeTransparency = 1 })
		if subLabel then
			tween(subLabel, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
	task.delay(big and 1.6 or 2, function()
		holder:Destroy()
	end)
	return holder
end

local function onStreak(p)
	if not gui then
		return
	end
	current.count, current.tier, current.window, current.last, current.active = p.count, p.tier or 0, p.window or Streak.window, os.clock(), true
	local col = tierColor(current.tier)
	box.Visible = true
	countLabel.Text = "x" .. tostring(p.count)
	countLabel.TextColor3 = col
	tierLabel.Text = p.label or "ABATES"
	tierLabel.TextColor3 = col
	barFill.BackgroundColor3 = col
	if p.nextAt then
		local nt = Streak.Tiers[current.tier + 1]
		nextLabel.Text = string.format("%s em %d", nt and nt.label or "", p.nextAt - p.count)
	else
		nextLabel.Text = "patamar máximo"
	end
	if p.coins and p.coins > 1 then
		nextLabel.Text ..= string.format("  ·  moedas +%d%%", math.floor((p.coins - 1) * 100 + 0.5))
	end
	-- pulo do contador: maior a cada patamar, com uma torcida que volta
	boxScale.Scale = 1.25 + 0.06 * current.tier
	tween(boxScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	countLabel.Rotation = (math.random() < 0.5 and -1 or 1) * (4 + current.tier * 2)
	tween(countLabel, 0.25, { Rotation = 0 }, Enum.EasingStyle.Back)
	if p.up and current.tier > 0 then
		callout(p.label or "", string.format("%d ABATES SEGUIDOS", p.count), col, true)
		setEdges(current.tier, true)
		groundRing(col, 18 + current.tier * 6)
		if not lowVfx() and require(script.Parent.Fx)._screenPulse then
			require(script.Parent.Fx)._screenPulse(col)
		end
		UIKit.burst(countLabel, col, 10 + current.tier * 4)
	else
		setEdges(current.tier)
	end
end

local function onStreakEnd(p)
	if not gui then
		return
	end
	current.active = false
	tween(boxScale, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(0.26, function()
		if not current.active then
			box.Visible = false
			boxScale.Scale = 1
		end
	end)
	setEdges(0)
	if p.count >= Streak.Tiers[1].at then
		local sub = p.bonusCoins and p.bonusCoins > 0 and string.format("+%s moedas de bônus", UIKit.fmt(p.bonusCoins)) or nil
		if p.record then
			sub = (sub and sub .. "  ·  " or "") .. "NOVO RECORDE!"
		end
		local info = nil
		for _, t in ipairs(Streak.Tiers) do
			if p.count >= t.at then
				info = t
			end
		end
		callout(string.format("SEQUÊNCIA x%d", p.count), sub, info and info.color or T.gold, false)
	end
end

function StreakHUD.init()
	build()
	State.on("Streak", onStreak)
	State.on("StreakEnd", onStreakEnd)
	RunService.RenderStepped:Connect(function()
		if not current.active then
			return
		end
		local left = math.clamp(1 - (os.clock() - current.last) / current.window, 0, 1)
		barFill.Size = UDim2.fromScale(left, 1)
		-- últimos 30%: a barra pisca em vermelho
		if left < 0.3 then
			local blink = (math.sin(os.clock() * 18) + 1) / 2
			barFill.BackgroundColor3 = tierColor(current.tier):Lerp(T.bad, blink)
		end
		-- bordas respirando nos patamares altos
		if current.tier >= 3 and not lowVfx() then
			local base = 1 - 0.1 * (current.tier - 1)
			local breathe = (math.sin(os.clock() * (2 + current.tier)) + 1) / 2 * 0.08
			for _, f in ipairs(edges) do
				f.BackgroundTransparency = math.min(1, base + breathe)
			end
		end
	end)
end

StreakHUD._state = current -- (testes)
return StreakHUD
