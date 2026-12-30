--!strict
-- BarraDeArtes (ModuleScript) — ReplicatedStorage > Modules > BarraDeArtes
-- Fileira de golpes em círculos: moldura de ferro, desenho do golpe, tecla embaixo, recarga que gira como um relógio, onda de luz quando
-- o golpe volta e um anel aceso no último que foi usado. Serve aos golpes do poder (Z X C V F J U), às artes (1 a 8 e Y) e ao arsenal do
-- Colosso. Funciona com teclas, mouse e toque. Roda só no CLIENTE; os desenhos vêm do HudArte.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HudArte = require(script.Parent:WaitForChild("HudArte"))
local Ui = require(script.Parent:WaitForChild("FantasyUi"))

local BarraDeArtes = {}
export type Item = { Id: string, Label: string, Key: Enum.KeyCode, Color: Color3, Cooldown: number, Art: string?, Cor: string?, Locked: boolean? } -- Art/Cor = sinal branco / desenho colorido (HudArte). Locked = ainda não pode ser usado: desenho apagado
-- a mesma fileira serve às artes (sem estilo) e aos golpes do poder
export type Style = { Name: string, Size: number, Gap: number, Position: UDim2, Anchor: Vector2, Align: Enum.HorizontalAlignment, Slots: { string } }
type Slot = {
	button: TextButton, ring: GuiObject, icon: ImageLabel, glow: ImageLabel, key: TextLabel, name: TextLabel, clock: TextLabel, scale: UIScale,
	dial: Frame, right: UIGradient, left: UIGradient, chosen: Frame, chosenLine: UIStroke, pulse: Frame, pulseLine: UIStroke, item: Item?, ready: boolean,
}

local SIZE, GAP = 48, 12
local MAX = 9
local WHITE = Color3.new(1, 1, 1)
local KEYS: { [Enum.KeyCode]: string } = { [Enum.KeyCode.One] = "1", [Enum.KeyCode.Two] = "2", [Enum.KeyCode.Three] = "3", [Enum.KeyCode.Four] = "4", [Enum.KeyCode.Five] = "5", [Enum.KeyCode.Six] = "6", [Enum.KeyCode.Seven] = "7", [Enum.KeyCode.Eight] = "8" }
local CUT = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.499, 0), NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1) })

export type Bar = {
	show: (items: { Item }) -> (), -- troca os golpes mostrados (lista vazia esconde a barra)
	update: (left: (item: Item) -> number) -> (), -- `left` = segundos que faltam
	pop: (id: string, ready: boolean) -> (), -- alguém tentou usar: acende o anel e mexe o círculo
	frame: Frame,
}

local function circle(name: string, size: UDim2, parent: Instance, z: number): (Frame, UIStroke)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint, f.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	f.Size = size
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	Ui.corner(f, UDim.new(0.5, 0))
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.Color = WHITE
	line.Thickness = 2
	line.Parent = f
	f.Parent = parent
	return f, line
end

-- moldura redonda em volta de `b`, pintada com `color`. Também usada pelos botões de luta do celular
function BarraDeArtes.ring(b: GuiObject, color: Color3): GuiObject
	local image = HudArte.ring()
	if image then
		local l = Instance.new("ImageLabel")
		l.Name = "Aro"
		l.AnchorPoint, l.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		l.Size = UDim2.fromScale(1.12, 1.12)
		l.BackgroundTransparency = 1
		l.ImageContent = image
		l.ImageColor3 = color
		l.Parent = b
		return l
	end
	local f, line = circle("Aro", UDim2.fromScale(1, 1), b, 1)
	f.BackgroundTransparency, f.BackgroundColor3 = 0.2, Ui.C.deep
	line.Color, line.Thickness = color, 3
	return f
end

-- meia-lua escura da recarga: o corte do degradê gira e descobre o desenho
local function half(parent: Instance, right: boolean): UIGradient
	local clip = Instance.new("Frame")
	clip.Name = if right then "Direita" else "Esquerda"
	clip.Position, clip.Size = UDim2.fromScale(if right then 0.5 else 0, 0), UDim2.fromScale(0.5, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = 4
	clip.Parent = parent
	local disc = Instance.new("Frame")
	disc.Name = "Disco"
	disc.Position, disc.Size = UDim2.fromScale(if right then -1 else 0, 0), UDim2.fromScale(2, 1)
	disc.BackgroundColor3, disc.BackgroundTransparency = Color3.fromRGB(4, 5, 10), 0.22
	disc.BorderSizePixel = 0
	disc.ZIndex = 4
	Ui.corner(disc, UDim.new(0.5, 0))
	local g = Instance.new("UIGradient")
	g.Transparency = CUT
	g.Parent = disc
	disc.Parent = clip
	return g
end

-- `use(id)` é chamado no clique ou toque. `hold(id, true)` avisa que apertou e, se devolver true, o golpe é de segurar: quem dispara é
-- `hold(id, false)`, quando o dedo ou o mouse solta (mesmo fora do botão)
function BarraDeArtes.create(parent: GuiObject | ScreenGui, touch: boolean, use: (id: string) -> (), style: Style?, hold: ((id: string, down: boolean) -> boolean)?): Bar
	local SIZE, GAP, MAX = if style then style.Size else SIZE, if style then style.Gap else GAP, if style then #style.Slots else MAX
	local frame = Instance.new("Frame")
	frame.Name = if style then style.Name else "BarraDeArtes"
	frame.AnchorPoint = if style then style.Anchor else Vector2.new(if touch then 1 else 0.5, 1)
	frame.Position = if style then style.Position elseif touch then UDim2.new(1, -24, 1, -212) else UDim2.new(0.5, 0, 1, -106)
	frame.Size = UDim2.fromOffset(MAX * (SIZE + GAP) - GAP, SIZE)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = if style then style.Align elseif touch then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, GAP)
	layout.Parent = frame

	local function text(name: string, size: UDim2, at: UDim2, height: number, parent: Instance, z: number): TextLabel
		local l = Ui.label(parent, name, "", at, size, height, Enum.TextXAlignment.Center)
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.TextStrokeTransparency = 0.2
		l.ZIndex = z
		return l
	end
	local slots: { Slot } = {}
	local last: Slot? = nil -- o último golpe usado fica aceso
	for i = 1, MAX do
		local b = Instance.new("TextButton")
		b.Name = if style then "Slot" .. style.Slots[i] else "Arte" .. i
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(SIZE, SIZE)
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundTransparency = 1
		b.BorderSizePixel = 0
		Ui.corner(b, UDim.new(0.5, 0))
		b.Parent = frame
		local pulse, pulseLine = circle("Pulso", UDim2.fromScale(1, 1), b, 1)
		pulse.Visible = false
		local chosen, chosenLine = circle("Escolhido", UDim2.fromScale(1.2, 1.2), b, 1)
		chosen.Visible = false
		chosenLine.Thickness = 3
		local ring = BarraDeArtes.ring(b, WHITE)
		ring.ZIndex = 2
		local glow = HudArte.put(b, "aura", 0.66, nil, true)
		glow.Name = "Brilho"
		local icon = HudArte.put(b, "aura", 0.66)
		icon.Name = "Icone"
		local dial = circle("Recarga", UDim2.fromScale(0.9, 0.9), b, 4)
		;(dial:FindFirstChildOfClass("UIStroke") :: UIStroke).Enabled = false
		dial.Visible = false
		local slot: Slot
		local clock = text("Tempo", UDim2.fromScale(0.8, 0.5), UDim2.fromScale(0.5, 0.5), math.floor(SIZE * 0.42), b, 6)
		local key = text("Tecla", UDim2.fromOffset(20, 17), UDim2.new(0.5, 0, 1, 5), 14, b, 7)
		key.BackgroundTransparency, key.BackgroundColor3 = 0.05, Ui.C.deep
		key.Visible = not touch
		Ui.corner(key, 5)
		Ui.gild(key, 2)
		local name = text("Nome", UDim2.fromOffset(SIZE + 30, 17), UDim2.new(0.5, 0, 0, -13), 14, b, 7)
		name.Visible = false -- aparece com o mouse em cima ou no golpe escolhido
		slot = { button = b, ring = ring, icon = icon, glow = glow, key = key, name = name, clock = clock, scale = nil :: any, dial = dial, right = half(dial, true),
			left = half(dial, false), chosen = chosen, chosenLine = chosenLine, pulse = pulse, pulseLine = pulseLine, item = nil, ready = true }
		Ui.alive(b, nil, 1.1)
		slot.scale = b:FindFirstChild("PopScale") :: UIScale
		b.MouseEnter:Connect(function()
			name.Visible = true
		end)
		b.MouseLeave:Connect(function()
			name.Visible = last == slot and not touch
		end)
		local taken = false -- este toque já foi tratado pelo `hold`
		if hold then
			b.InputBegan:Connect(function(input: InputObject)
				if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and slot.item then
					local id = slot.item.Id
					taken = hold(id, true)
					if taken then
						local ended: RBXScriptConnection
						ended = UserInputService.InputEnded:Connect(function(other: InputObject)
							if other == input or (other.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == other.UserInputType) then
								ended:Disconnect()
								hold(id, false)
							end
						end)
					end
				end
			end)
		end
		b.Activated:Connect(function()
			if taken then
				taken = false
			elseif slot.item then
				use(slot.item.Id)
			end
		end)
		slots[i] = slot
	end

	local function choose(s: Slot?)
		if last and last ~= s then
			last.chosen.Visible, last.name.Visible = false, false
		end
		last = s
		if s and s.item then
			s.chosenLine.Color = s.item.Color:Lerp(WHITE, 0.25)
			s.name.Visible = true
			if touch then s.name.TextScaled = true end
			s.chosen.Visible = true
			s.chosen.Size = UDim2.fromScale(1.5, 1.5)
			s.chosenLine.Transparency = 1
			TweenService:Create(s.chosen, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Size = UDim2.fromScale(1.2, 1.2) }):Play()
			TweenService:Create(s.chosenLine, TweenInfo.new(0.18), { Transparency = 0 }):Play()
		end
	end
	-- onda de luz que sai do círculo
	local function wave(s: Slot, color: Color3, size: number)
		s.pulse.Visible = true
		s.pulse.Size = UDim2.fromScale(1, 1)
		s.pulseLine.Color, s.pulseLine.Transparency, s.pulseLine.Thickness = color, 0.1, 4
		TweenService:Create(s.pulse, TweenInfo.new(0.5), { Size = UDim2.fromScale(size, size) }):Play()
		TweenService:Create(s.pulseLine, TweenInfo.new(0.5), { Transparency = 1, Thickness = 1 }):Play()
	end

	local shown: { Item }? = nil
	return {
		frame = frame,
		show = function(items: { Item })
			if shown == items then
				return
			end
			shown = items
			frame.Visible = #items > 0
			choose(nil)
			for i, s in ipairs(slots) do
				local item = items[i]
				s.item = item
				s.button.Visible = item ~= nil
				if item then
					local art = item.Art or HudArte.skill(item.Id)
					local color = item.Cor or HudArte.color(item.Id)
					local full = color ~= nil and HudArte.paint(s.icon, color) -- desenho colorido, ocupando o círculo todo
					s.icon.Size = if full then UDim2.fromScale(0.86, 0.86) else UDim2.fromScale(0.66, 0.66)
					s.icon.ImageColor3 = if full then WHITE else WHITE:Lerp(item.Color, 0.14)
					s.glow.Visible = not full
					if not full then
						HudArte.set(s.icon, art)
						HudArte.set(s.glow, art, true)
					end
					s.glow.ImageColor3 = item.Color
					if s.ring:IsA("ImageLabel") then
						(s.ring :: ImageLabel).ImageColor3 = Color3.fromRGB(226, 230, 244):Lerp(item.Color, 0.3)
					end
					s.icon.ImageTransparency = if item.Locked then 0.62 else 0
					s.key.Text = KEYS[item.Key] or item.Key.Name
					s.name.Text = item.Label
					s.ready = true
				end
			end
		end,
		update = function(left: (item: Item) -> number)
			local beat = 0.5 + 0.5 * math.sin(os.clock() * 3)
			for i, s in ipairs(slots) do
				local item = s.item
				if item then
					local wait = left(item)
					local cooling = wait > 0
					if item.Locked and not cooling then
						s.glow.ImageTransparency = 0.94
					elseif cooling then
						local gone = (1 - math.clamp(wait / item.Cooldown, 0, 1)) * 360
						s.right.Rotation = 180 + math.min(gone, 180)
						s.left.Rotation = math.max(gone, 180) - 180
						s.clock.Text = if wait < 3 then string.format("%.1f", wait) else tostring(math.ceil(wait))
						s.glow.ImageTransparency = 0.85
					else
						s.glow.ImageTransparency = 0.12 + 0.3 * beat -- respira enquanto está pronto
					end
					if cooling == s.ready then
						s.ready = not cooling
						s.dial.Visible = cooling
						s.icon.ImageTransparency = if item.Locked then 0.62 elseif cooling then 0.35 else 0
						if not cooling then
							s.clock.Text = ""
							wave(s, item.Color:Lerp(WHITE, 0.35), 1.75)
							Ui.pop(s.button, 0.16)
						end
					end
				end
			end
		end,
		pop = function(id: string, ready: boolean)
			for _, s in ipairs(slots) do
				if s.item and s.item.Id == id then
					if ready then
						choose(s)
						wave(s, WHITE, 1.45)
					end
					Ui.pop(s.button, if ready then -0.18 else -0.08)
				end
			end
		end,
	}
end

return BarraDeArtes
