--!strict
-- FantasyUi (ModuleScript) — ReplicatedStorage > Modules > FantasyUi
-- O estilo de fantasia de TODA a interface: madeira escura, molduras de ouro, pedras preciosas, fitas e medalhões.
-- Só usa peças nativas (Frame, UIStroke, UIGradient), então não depende de nenhuma imagem. Para mudar as cores do jogo
-- inteiro, mexa em FantasyUi.C; para mudar a letra, em FONT e BODY.

local FantasyUi = {}
local rgb = Color3.fromRGB

FantasyUi.C = {
	panel = rgb(52, 34, 25), -- madeira
	deep = rgb(29, 19, 15), -- fundo de barra e de campo de texto
	card = rgb(74, 50, 35),
	stroke = rgb(20, 12, 8), -- tinta
	gold = rgb(222, 176, 84),
	text = rgb(255, 245, 218),
	muted = rgb(222, 198, 152),
	parchment = rgb(228, 206, 156),
	ki = rgb(84, 168, 236),
	yen = rgb(236, 182, 62),
	rebirth = rgb(150, 86, 200),
	green = rgb(58, 142, 80),
	orange = rgb(206, 110, 38),
	red = rgb(178, 44, 48),
	blue = rgb(48, 98, 176),
	gray = rgb(102, 84, 68),
}
local C = FantasyUi.C
FantasyUi.FONT = Enum.Font.Fondamento
FantasyUi.BODY = Enum.Font.Merriweather
local METAL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 236, 170)), ColorSequenceKeypoint.new(0.3, rgb(214, 160, 66)), ColorSequenceKeypoint.new(0.5, rgb(255, 224, 140)),
	ColorSequenceKeypoint.new(0.72, rgb(150, 98, 34)), ColorSequenceKeypoint.new(1, rgb(232, 186, 96)),
})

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

-- moldura: um filete de ouro com brilho de metal e, por fora, um traço de tinta
function FantasyUi.gild(parent: Instance, thickness: number)
	local s = Instance.new("UIStroke")
	s.Name = "Gold"
	s.Color = Color3.new(1, 1, 1)
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.Parent = parent
	local g = Instance.new("UIGradient")
	g.Color = METAL
	g.Rotation = 55
	g.Parent = s
	local ink = Instance.new("UIStroke")
	ink.Name = "Ink"
	ink.Color = C.stroke
	ink.Thickness = math.max(1.5, thickness * 0.7)
	ink.BorderOffset = UDim.new(0, thickness)
	ink.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ink.LineJoinMode = Enum.LineJoinMode.Miter
	ink.ZIndex = 0
	ink.Parent = parent
end

-- pedra lapidada (losango) presa na moldura
function FantasyUi.gem(parent: Instance, at: UDim2, size: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = "Gem"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = at
	f.Size = UDim2.fromOffset(size, size)
	f.Rotation = 45
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = 4
	FantasyUi.gradient(f, Color3.new(1, 1, 1), rgb(120, 120, 120))
	FantasyUi.gild(f, math.max(1.5, size * 0.16))
	f.Parent = parent
	return f
end

function FantasyUi.text(t: any, size: number?)
	t.Font = FantasyUi.FONT
	t.TextScaled = true
	t.TextColor3 = C.text
	t.TextStrokeColor3 = C.stroke
	t.TextStrokeTransparency = 0
	if size then
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = size
		limit.MinTextSize = 8
		limit.Parent = t
	end
end

-- janela de madeira com moldura dupla e pedras nos cantos
function FantasyUi.panel(frame: GuiObject, gemColor: Color3?)
	frame.BackgroundColor3 = C.panel
	frame.BackgroundTransparency = 0.03
	FantasyUi.corner(frame, 8)
	FantasyUi.gradient(frame, rgb(255, 246, 236), rgb(150, 132, 122))
	FantasyUi.gild(frame, 4)
	local inlay = Instance.new("Frame")
	inlay.Name = "Inlay"
	inlay.BackgroundTransparency = 1
	inlay.Position, inlay.Size = UDim2.fromOffset(9, 9), UDim2.new(1, -18, 1, -18)
	FantasyUi.corner(inlay, 5)
	local s = Instance.new("UIStroke")
	s.Color = C.gold
	s.Transparency = 0.45
	s.Thickness = 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inlay
	inlay.ZIndex = 0
	inlay.Parent = frame
	for x = 0, 1 do
		for y = 0, 1 do
			FantasyUi.gem(frame, UDim2.fromScale(x, y), 17, gemColor or C.red)
		end
	end
end

-- botão: pedra colorida com moldura. `icon` vira um medalhão em cima
function FantasyUi.button(b: TextButton, color: Color3, radius: number, textSize: number, icon: string?)
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	FantasyUi.text(b, textSize)
	FantasyUi.corner(b, radius)
	FantasyUi.gradient(b, Color3.new(1, 1, 1), rgb(152, 142, 138))
	FantasyUi.gild(b, 2.5)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, if icon then 17 else 5), UDim.new(0, if icon then 4 else 5)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = b
	if icon then
		local m = FantasyUi.medal(b, "Icon", icon, 38, C.panel)
		m.AnchorPoint = Vector2.new(0.5, 0.5)
		m.Position = UDim2.new(0.5, 0, 0, -18) -- a margem do botão desloca os filhos
	end
end

-- medalhão redondo com um símbolo
function FantasyUi.medal(parent: Instance, name: string, icon: string, size: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	f.ZIndex = 3
	FantasyUi.corner(f, UDim.new(0.5, 0))
	FantasyUi.gradient(f, Color3.new(1, 1, 1), rgb(130, 120, 118))
	FantasyUi.gild(f, 2.5)
	local t = Instance.new("TextLabel")
	t.Name = "Symbol"
	t.BackgroundTransparency = 1
	t.Position, t.Size = UDim2.fromScale(0.14, 0.14), UDim2.fromScale(0.72, 0.72)
	FantasyUi.text(t)
	t.Text = icon
	t.ZIndex = 4
	t.Parent = f
	f.Parent = parent
	return f
end

-- quatro pedrinhas em volta de um botão redondo
function FantasyUi.compass(b: Instance, size: number, color: Color3, padX: number, padY: number)
	for i, at in ipairs({ UDim2.new(0.5, 0, 0, -padY), UDim2.new(1, padX, 0.5, 0), UDim2.new(0.5, 0, 1, padY), UDim2.new(0, -padX, 0.5, 0) }) do
		FantasyUi.gem(b, at, if i % 2 == 1 then size else size * 0.8, color)
	end
end

-- fita vermelha atrás do título, na borda de cima da janela
function FantasyUi.ribbon(title: TextLabel, width: number)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.new(0.5, 0, 0, 2)
	title.Size = UDim2.fromOffset(width - 40, 32)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextColor3 = rgb(255, 236, 178)
	title.ZIndex = 6
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
	ribbon.Position = UDim2.new(0.5, 0, 0, 0)
	ribbon.Size = UDim2.fromOffset(width, 40)
	ribbon.BackgroundColor3 = rgb(150, 34, 40)
	ribbon.ZIndex = 5
	FantasyUi.corner(ribbon, 4)
	FantasyUi.gradient(ribbon, Color3.new(1, 1, 1), rgb(140, 130, 130))
	FantasyUi.gild(ribbon, 3)
	FantasyUi.gem(ribbon, UDim2.fromScale(0, 0.5), 22, rgb(60, 150, 200))
	FantasyUi.gem(ribbon, UDim2.fromScale(1, 0.5), 22, rgb(60, 150, 200))
	ribbon.Parent = title.Parent
end

-- calha de barra (vida, energia, rebirth)
function FantasyUi.trough(bar: GuiObject, radius: number)
	bar.BackgroundColor3 = C.deep
	FantasyUi.corner(bar, radius)
	FantasyUi.gild(bar, 2.5)
end

return FantasyUi
