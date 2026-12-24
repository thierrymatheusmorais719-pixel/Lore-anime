--!strict
-- BarraDeArtes (ModuleScript) — ReplicatedStorage > Modules > BarraDeArtes
-- Fileira de ícones redondos no pé da tela, com tecla, nome e recarga de cada golpe. Só aparece com um poder que tem artes; com o
-- Colosso em campo, mostra os golpes dele. Funciona com teclas (1 a 7 e Y), mouse e toque. Roda só no CLIENTE.
-- Os desenhos são originais (BarArt.IconesArtes, feitos por tools/barras/icones.py) e montados com EditableImage; se o Roblox não liberar,
-- fica o número da tecla dentro do disco colorido.

local AssetService = game:GetService("AssetService")
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))
local Ui = require(script.Parent:WaitForChild("FantasyUi"))

local BarraDeArtes = {}
export type Item = { Id: string, Label: string, Key: Enum.KeyCode, Color: Color3, Cooldown: number, Icon: string? }
-- aparência: a mesma fileira serve às artes (1 a 7 e Y) e aos golpes do poder (Z X C V F)
export type Style = { Name: string, Size: number, Gap: number, Position: UDim2, Anchor: Vector2, Align: Enum.HorizontalAlignment, Slots: { string } }
type Slot = { button: TextButton, icon: ImageLabel, key: TextLabel, name: TextLabel, emoji: TextLabel, shade: Frame, clock: TextLabel, scale: UIScale, item: Item?, ready: boolean }

local SIZE, GAP = 50, 10
local MAX = 8
local KEYS: { [Enum.KeyCode]: string } = { [Enum.KeyCode.One] = "1", [Enum.KeyCode.Two] = "2", [Enum.KeyCode.Three] = "3", [Enum.KeyCode.Four] = "4", [Enum.KeyCode.Five] = "5", [Enum.KeyCode.Six] = "6", [Enum.KeyCode.Seven] = "7" }

-- separa a folha de ícones em uma imagem por golpe
local images: { [string]: Content } = {}
local function loadIcons()
	local art = (require :: any)(script.Parent:WaitForChild("BarArt"):WaitForChild("IconesArtes"))
	local data = CarMesh.decode(art.Data)
	local side: number = art.Size
	local start = 6 + buffer.readu16(data, 4) * 4
	for n, name in ipairs(art.Names) do
		local pixels = buffer.create(side * side * 4)
		local from = start + (n - 1) * side * side
		for i = 0, side * side - 1 do
			buffer.writeu32(pixels, i * 4, buffer.readu32(data, 6 + buffer.readu8(data, from + i) * 4))
		end
		local size = Vector2.new(side, side)
		local image = AssetService:CreateEditableImage({ Size = size })
		if not image then
			return
		end
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		images[name] = Content.fromObject(image)
	end
end

export type Bar = {
	show: (items: { Item }) -> (), -- troca os golpes mostrados (lista vazia esconde a barra)
	update: (left: (item: Item) -> number) -> (), -- `left` = segundos que faltam
	pop: (id: string, ready: boolean) -> (),
	frame: Frame,
}

-- `use(id)` é chamado no clique ou toque
-- `parent`: no toque é o grupo dos botões de luta (a barra fica logo acima dele e acompanha a escala); no computador, a tela
function BarraDeArtes.create(parent: GuiObject | ScreenGui, touch: boolean, use: (id: string) -> (), style: Style?): Bar
	if not next(images) then
		pcall(loadIcons)
	end
	local SIZE, GAP, MAX = if style then style.Size else SIZE, if style then style.Gap else GAP, if style then #style.Slots else MAX
	local frame = Instance.new("Frame")
	frame.Name = if style then style.Name else "BarraDeArtes"
	frame.AnchorPoint = if style then style.Anchor else Vector2.new(if touch then 1 else 0.5, 1)
	frame.Position = if style then style.Position elseif touch then UDim2.new(1, -24, 1, -222) else UDim2.new(0.5, 0, 1, -98)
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

	local function text(name: string, size: UDim2, at: UDim2, height: number, parent: Instance): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.Size, l.Position, l.AnchorPoint = size, at, Vector2.new(0.5, 0.5)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBold
		l.TextSize = height
		l.TextColor3 = Color3.fromRGB(255, 244, 214)
		l.TextStrokeTransparency = 0.2
		l.Text = ""
		l.Parent = parent
		return l
	end
	local slots: { Slot } = {}
	for i = 1, MAX do
		local b = Instance.new("TextButton")
		b.Name = if style then "Slot" .. style.Slots[i] else "Arte" .. i
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(SIZE, SIZE)
		b.Text = ""
		b.AutoButtonColor = true
		b.BorderSizePixel = 0
		Ui.corner(b, UDim.new(0.5, 0))
		b.Parent = frame
		local icon = Instance.new("ImageLabel")
		icon.Name = "Icone"
		icon.Size = UDim2.new(1, 4, 1, 4)
		icon.Position, icon.AnchorPoint = UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5)
		icon.BackgroundTransparency = 1
		icon.Parent = b
		-- recarga: sombra que desce, recortada no disco
		local clip = Instance.new("CanvasGroup")
		clip.Name = "Recorte"
		clip.Size = UDim2.fromScale(1, 1)
		clip.BackgroundTransparency = 1
		clip.ZIndex = 2
		Ui.corner(clip, UDim.new(0.5, 0))
		clip.Parent = b
		local shade = Instance.new("Frame")
		shade.Name = "Recarga"
		shade.AnchorPoint, shade.Position = Vector2.new(0, 1), UDim2.fromScale(0, 1)
		shade.Size = UDim2.fromScale(1, 0)
		shade.BackgroundColor3, shade.BackgroundTransparency = Color3.fromRGB(8, 8, 20), 0.3
		shade.BorderSizePixel = 0
		shade.Parent = clip
		local emoji = text("Emoji", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), math.floor(SIZE * 0.46), b)
		local clock = text("Tempo", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), 19, b)
		clock.ZIndex = 4
		local key = text("Tecla", UDim2.fromOffset(18, 18), UDim2.fromOffset(6, 6), 12, b)
		key.BackgroundTransparency, key.BackgroundColor3 = 0.1, Color3.fromRGB(24, 20, 34)
		key.ZIndex = 5
		key.Visible = not touch
		Ui.corner(key, UDim.new(0.5, 0))
		local name = text("Nome", UDim2.fromOffset(SIZE + 14, 12), UDim2.new(0.5, 0, 0, -9), 10, b)
		name.ZIndex = 5
		local scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = b
		local slot: Slot = { button = b, icon = icon, key = key, name = name, emoji = emoji, shade = shade, clock = clock, scale = scale, item = nil, ready = true }
		b.Activated:Connect(function()
			if slot.item then
				use(slot.item.Id)
			end
		end)
		slots[i] = slot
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
			for i, s in ipairs(slots) do
				local item = items[i]
				s.item = item
				s.button.Visible = item ~= nil
				if item then
					s.button.BackgroundColor3 = item.Color:Lerp(Color3.fromRGB(16, 14, 30), 0.55)
					local image = images[item.Id]
					s.icon.Visible = image ~= nil
					s.emoji.Text = if image == nil and item.Icon then item.Icon else ""
					if image then
						s.icon.ImageContent = image
					end
					s.key.Text = KEYS[item.Key] or item.Key.Name
					s.name.Text = item.Label
				end
			end
		end,
		update = function(left: (item: Item) -> number)
			for _, s in ipairs(slots) do
				local item = s.item
				if item then
					local wait = left(item)
					s.shade.Size = UDim2.fromScale(1, math.clamp(wait / item.Cooldown, 0, 1))
					s.clock.Text = if wait > 0 then (if wait < 3 then string.format("%.1f", wait) else tostring(math.ceil(wait))) elseif images[item.Id] or item.Icon then "" else s.key.Text
					s.icon.ImageTransparency = if wait > 0 then 0.35 else 0
					s.emoji.TextTransparency = if wait > 0 then 0.65 else 0
					if wait <= 0 and not s.ready then
						s.scale.Scale = 1.18 -- pisca de leve quando volta
					end
					s.ready = wait <= 0
					s.scale.Scale += (1 - s.scale.Scale) * 0.14
				end
			end
		end,
		pop = function(id: string, ready: boolean)
			for _, s in ipairs(slots) do
				if s.item and s.item.Id == id then
					s.scale.Scale = if ready then 1.25 else 0.9
				end
			end
		end,
	}
end

return BarraDeArtes
