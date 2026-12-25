--!strict
-- FantasyUi (ModuleScript) — ReplicatedStorage > Modules > FantasyUi
-- O estilo de TODA a interface: tinta escura translúcida, fio de luz na borda, sombra macia, letra estreita e desenhos brancos.
-- Também cuida do movimento: botão que reage ao mouse e ao toque, janela que abre e fecha, barra que corre.
-- Para mudar as cores do jogo inteiro, mexa em FantasyUi.C; para mudar a letra, em FONT e BODY.
-- (O nome vem do estilo antigo, de madeira e ouro; ficou para não mexer em quem já usa.)

local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local HudArte = require(script.Parent:WaitForChild("HudArte"))

local FantasyUi = {}
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)

FantasyUi.C = {
	panel = rgb(20, 22, 30),
	deep = rgb(9, 10, 15), -- fundo de barra e de campo de texto
	card = rgb(33, 36, 48),
	stroke = rgb(4, 5, 8), -- contorno das letras
	gold = rgb(255, 196, 84),
	text = rgb(246, 247, 252),
	muted = rgb(172, 178, 196),
	parchment = rgb(214, 218, 230),
	accent = rgb(255, 122, 48), -- laranja da marca: faixas dos títulos e o que está escolhido
	ki = rgb(92, 190, 255),
	yen = rgb(255, 204, 92),
	rebirth = rgb(142, 92, 236),
	green = rgb(46, 158, 92),
	orange = rgb(222, 112, 40),
	red = rgb(206, 48, 60),
	blue = rgb(52, 112, 206),
	gray = rgb(62, 67, 86),
}
local C = FantasyUi.C
FantasyUi.FONT = Enum.Font.Oswald
FantasyUi.BODY = Enum.Font.GothamMedium

--------------------------------------------------------------------------------
-- MOVIMENTO
--------------------------------------------------------------------------------
function FantasyUi.tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(if GuiService.ReducedMotionEnabled then 0 else time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end
local tween = FantasyUi.tween

local function scaleOf(b: Instance): UIScale
	local s = b:FindFirstChild("PopScale")
	if s and s:IsA("UIScale") then
		return s
	end
	local n = Instance.new("UIScale")
	n.Name = "PopScale"
	n.Scale = 1
	n.Parent = b
	return n
end

-- pulo curto de uma peça (negativo = afunda)
function FantasyUi.pop(obj: Instance, amount: number?)
	local s = scaleOf(obj)
	s.Scale = 1 + (amount or 0.15)
	tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- botão vivo: cresce com o mouse em cima, afunda ao apertar e solta uma onda de luz no clique
function FantasyUi.alive(b: GuiButton, line: UIStroke?, grow: number?)
	local s = scaleOf(b)
	local up = grow or 1.045
	local over = false
	local rest = if line then line.Transparency else 1
	local function settle(scale: number, light: number)
		tween(s, 0.14, { Scale = scale })
		if line then
			tween(line, 0.14, { Transparency = light })
		end
	end
	b.MouseEnter:Connect(function()
		over = true
		settle(up, math.max(0, rest - 0.5))
	end)
	b.MouseLeave:Connect(function()
		over = false
		settle(1, rest)
	end)
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			settle(0.94, 0)
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			settle(if over then up else 1, if over then math.max(0, rest - 0.5) else rest)
		end
	end)
	b.Activated:Connect(function()
		local wave = Instance.new("Frame")
		wave.Name = "Wave"
		wave.AnchorPoint, wave.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		wave.Size = UDim2.fromScale(1, 1)
		wave.BackgroundColor3, wave.BackgroundTransparency = WHITE, 0.65
		wave.BorderSizePixel = 0
		wave.ZIndex = 9
		local round = b:FindFirstChildOfClass("UICorner")
		if round then
			round:Clone().Parent = wave
		end
		wave.Parent = b
		tween(wave, 0.3, { BackgroundTransparency = 1 })
		task.delay(0.32, function()
			wave:Destroy()
		end)
	end)
end

-- abre ou fecha uma janela com movimento. `fit` = tamanho para caber na tela (1 = inteiro)
local turns: { [GuiObject]: number } = {}
function FantasyUi.show(frame: GuiObject, open: boolean, fit: number?)
	local s = frame:FindFirstChildOfClass("UIScale") or scaleOf(frame)
	local size = fit or (frame:GetAttribute("Fit") :: number?) or 1
	frame:SetAttribute("Fit", size)
	local turn = (turns[frame] or 0) + 1
	turns[frame] = turn
	if open then
		frame.Visible = true
		s.Scale = size * 0.9
		tween(s, 0.24, { Scale = size }, Enum.EasingStyle.Back)
	elseif frame.Visible then
		if GuiService.ReducedMotionEnabled then
			frame.Visible = false
			return
		end
		tween(s, 0.1, { Scale = size * 0.92 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.1, function()
			if turns[frame] == turn then
				frame.Visible = false
			end
		end)
	end
end

-- quanto a janela de `w` x `h` precisa encolher para caber
-- no celular o canto do jogador fica em cima: começa logo abaixo dos atalhos redondos, que dividem a faixa com os botões do Roblox
function FantasyUi.under(): number
	local bar = GuiService.TopbarInset
	return math.max(6, (if bar then bar.Height else 36) - GuiService:GetGuiInset().Y + 4)
end
function FantasyUi.fit(w: number, h: number): number
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return math.clamp(math.min((view.X - 24) / w, (view.Y - 112) / h), 0.4, 1)
end

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
function FantasyUi.corner(parent: Instance, radius: number | UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = if type(radius) == "number" then UDim.new(0, radius) else radius
	c.Parent = parent
end

function FantasyUi.gradient(parent: Instance, top: Color3, bottom: Color3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90
	g.Parent = parent
end

-- fio de luz na borda: claro em cima, quase some embaixo
function FantasyUi.gild(parent: Instance, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Name = "Gold"
	s.Color = WHITE
	s.Transparency = 0.72
	s.Thickness = math.clamp(thickness * 0.5, 1, 1.5)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new(0, 0.65)
	g.Parent = s
	return s
end

-- sombra macia em volta da peça; onde o Roblox ainda não tem UIShadow, dois contornos escuros quase transparentes
function FantasyUi.shadow(parent: GuiObject, blur: number, strength: number?)
	local dark = strength or 0.45
	local ok = pcall(function()
		local s = (Instance.new :: any)("UIShadow")
		s.Color = Color3.new(0, 0, 0)
		s.Transparency = 1 - dark
		s.BlurRadius = UDim.new(0, blur)
		s.Offset = UDim2.fromOffset(0, math.ceil(blur * 0.25))
		s.Parent = parent
	end)
	if not ok then
		for i = 1, 2 do
			local s = Instance.new("UIStroke")
			s.Name = "Shadow" .. i
			s.Color = Color3.new(0, 0, 0)
			s.Transparency = if i == 1 then 0.72 else 0.88
			s.Thickness = 2
			s.BorderOffset = UDim.new(0, i * 2 - 1)
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Parent = parent
		end
	end
end

-- ponto de luz redondo (avisos pequenos)
function FantasyUi.gem(parent: Instance, at: UDim2, size: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = "Gem"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = at
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = 6
	FantasyUi.corner(f, UDim.new(0.5, 0))
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness = C.deep, 2
	s.Parent = f
	f.Parent = parent
	return f
end

function FantasyUi.text(t: any, size: number?)
	t.Font = FantasyUi.FONT
	pcall(function() -- a mesma letra, mais encorpada
		t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.SemiBold)
	end)
	t.TextScaled = true
	t.TextColor3 = C.text
	t.TextStrokeColor3 = C.stroke
	t.TextStrokeTransparency = 0.6
	if size then
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = size
		limit.MinTextSize = 8
		limit.Parent = t
	end
end

-- texto pronto: nome, valor, lugar, tamanho, altura máxima da letra
function FantasyUi.label(parent: Instance, name: string, value: string, at: UDim2, size: UDim2, height: number, align: Enum.TextXAlignment?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position, t.Size = at, size
	t.Text = value
	t.TextXAlignment = align or Enum.TextXAlignment.Left
	FantasyUi.text(t, height)
	t.Parent = parent
	return t
end

-- janela: tinta escura, fio de luz e uma faixa fina da cor do assunto em cima
function FantasyUi.panel(frame: GuiObject, color: Color3?)
	frame.BackgroundColor3 = C.panel
	frame.BackgroundTransparency = 0.08
	frame.BorderSizePixel = 0
	FantasyUi.corner(frame, 14)
	FantasyUi.gradient(frame, WHITE, rgb(170, 172, 190))
	FantasyUi.gild(frame, 3)
	FantasyUi.shadow(frame, 28)
	local line = Instance.new("Frame")
	line.Name = "Accent"
	line.Position, line.Size = UDim2.fromOffset(18, 0), UDim2.new(1, -36, 0, 2)
	line.BackgroundColor3 = color or C.accent
	line.BorderSizePixel = 0
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.2), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = line
	line.Parent = frame
end

-- cartão dentro de uma janela
function FantasyUi.card(parent: Instance, name: string, at: UDim2, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position, f.Size = at, size
	f.BackgroundColor3, f.BackgroundTransparency = C.card, 0.25
	f.BorderSizePixel = 0
	FantasyUi.corner(f, 10)
	FantasyUi.gild(f, 2)
	f.Parent = parent
	return f
end

-- botão. Com `icon` (nome de um desenho do HudArte) vira um azulejo: desenho em cima, texto embaixo
function FantasyUi.button(b: TextButton, color: Color3, radius: number, textSize: number, icon: string?)
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.08
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	FantasyUi.text(b, textSize)
	FantasyUi.corner(b, radius)
	FantasyUi.gradient(b, WHITE, rgb(176, 176, 190))
	local line = FantasyUi.gild(b, 2)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(if icon then 0.58 else 0, if icon then 0 else 4), UDim.new(if icon then 0.08 else 0, if icon then 0 else 4)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = b
	if icon then
		local m = HudArte.put(b, icon, 1)
		m.Position, m.Size = UDim2.fromScale(0.5, -0.78), UDim2.fromScale(1, 1.32) -- a margem do botão desloca os filhos
		local square = Instance.new("UIAspectRatioConstraint")
		square.Parent = m
	end
	FantasyUi.alive(b, line)
end

-- botão pronto
function FantasyUi.make(parent: Instance, name: string, text: string, color: Color3, at: UDim2, size: UDim2, height: number, icon: string?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position, b.Size = at, size
	b.Text = text
	FantasyUi.button(b, color, 8, height, icon)
	b.Parent = parent
	return b
end

-- medalhão redondo com um desenho
function FantasyUi.medal(parent: Instance, name: string, icon: string, size: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color:Lerp(C.deep, 0.35)
	f.BorderSizePixel = 0
	f.ZIndex = 3
	FantasyUi.corner(f, UDim.new(0.5, 0))
	FantasyUi.gradient(f, WHITE, rgb(150, 150, 166))
	FantasyUi.gild(f, 2)
	HudArte.put(f, icon, 0.72).Name = "Symbol"
	f.Parent = parent
	return f
end

-- título da janela: letras grandes por cima da borda de cima, com um traço da cor da marca
function FantasyUi.ribbon(title: TextLabel, _width: number)
	local plate = Instance.new("Frame") -- faixa escura atrás do título: ele fica legível sobre qualquer paisagem
	plate.Name = "Header"
	plate.Position, plate.Size = UDim2.fromOffset(0, -50), UDim2.new(1, 0, 0, 44)
	plate.BackgroundColor3, plate.BackgroundTransparency = C.panel, 0.12
	plate.BorderSizePixel = 0
	FantasyUi.corner(plate, 10)
	FantasyUi.gild(plate, 2)
	plate.Parent = title.Parent
	title.AnchorPoint = Vector2.new(0, 1)
	title.Position = UDim2.fromOffset(24, -10)
	title.Size = UDim2.new(1, -30, 0, 36)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = C.text
	title.ZIndex = 6
	local limit = title:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = 27
	end
	local slash = Instance.new("Frame")
	slash.Name = "Ribbon"
	slash.AnchorPoint = Vector2.new(0, 1)
	slash.Position, slash.Size = UDim2.fromOffset(11, -16), UDim2.fromOffset(4, 24)
	slash.BackgroundColor3 = C.accent
	slash.BorderSizePixel = 0
	slash.ZIndex = 6
	FantasyUi.corner(slash, 3)
	slash.Parent = title.Parent
end

-- janela inteira pronta, no meio da tela, com título e o X de fechar
function FantasyUi.window(gui: Instance, name: string, title: string, w: number, h: number, color: Color3?): (Frame, TextButton)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint, f.Position = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 6)
	f.Size = UDim2.fromOffset(w, h)
	f.Visible = false
	f.ZIndex = 8
	FantasyUi.panel(f, color)
	-- tela criada por script nasce em Global: o fundo (ZIndex 8) seria pintado POR CIMA dos botões (ZIndex 1) e viraria um retângulo preto
	if gui:IsA("LayerCollector") then
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	end
	f.Parent = gui
	local s = Instance.new("UIScale")
	s.Scale = 1
	s.Parent = f
	FantasyUi.ribbon(FantasyUi.label(f, "Title", title, UDim2.new(), UDim2.new(), 32), 0)
	local x = FantasyUi.make(f, "Close", "", C.red, UDim2.new(1, -40, 0, -45), UDim2.fromOffset(35, 34), 18)
	HudArte.put(x, "fechar", 0.9)
	x.ZIndex = 7
	return f, x
end

-- calha de barra (vida, energia, rebirth)
function FantasyUi.trough(bar: GuiObject, radius: number)
	bar.BackgroundColor3 = C.deep
	bar.BackgroundTransparency = 0.25
	bar.BorderSizePixel = 0
	FantasyUi.corner(bar, radius)
	FantasyUi.gild(bar, 2)
end

return FantasyUi
