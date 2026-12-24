--!strict
-- MenuLateral (ModuleScript) — ReplicatedStorage > Modules > MenuLateral
-- Coluna de botões do canto esquerdo: Festa, Clã, Árvore, Personagem e, embaixo, Menu e Loja lado a lado. Cada um tem desenho, texto,
-- tecla e um selo que só aparece quando há algo de verdade para ver. No toque a coluna vira uma gaveta que abre num botão.
-- Aqui só se desenha: quem diz o que cada botão abre é o ClientController.

local HudArte = require(script.Parent:WaitForChild("HudArte"))
local Ui = require(script.Parent:WaitForChild("FantasyUi"))

local MenuLateral = {}
export type Entry = { Name: string, Text: string, Icon: string, Key: string?, Color: Color3?, Half: boolean? } -- Half = divide a linha com o vizinho
export type Menu = { frame: Frame, buttons: { [string]: TextButton }, badge: (name: string, text: string?) -> (), drawer: (open: boolean) -> (), opened: () -> boolean }

local ROW, GAP, WIDTH, HALF = 38, 7, 226, 118
MenuLateral.Row = ROW + GAP

function MenuLateral.create(parent: Instance, entries: { Entry }, touch: boolean): Menu
	local rows = 0
	for i, e in ipairs(entries) do
		if not e.Half or not (entries[i - 1] and entries[i - 1].Half) then
			rows += 1
		end
	end
	local frame = Instance.new("Frame")
	frame.Name = "MenuLateral"
	frame.Size = UDim2.fromOffset(HALF * 2 + GAP, rows * (ROW + GAP) - GAP)
	frame.BackgroundTransparency = 1
	frame.Visible = not touch
	frame.Parent = parent

	local buttons: { [string]: TextButton } = {}
	local badges: { [string]: TextLabel } = {}
	local homes: { { b: TextButton, at: UDim2 } } = {}
	local row, side = 0, 0
	for _, e in ipairs(entries) do
		local width = if e.Half then HALF else WIDTH - 40
		local at = UDim2.fromOffset(if e.Half then side * (HALF + GAP) else 0, row * (ROW + GAP))
		if e.Half then
			side += 1
		end
		if not e.Half or side == 2 then
			row += 1
			side = 0
		end
		local b = Instance.new("TextButton")
		b.Name = e.Name
		b.Text = ""
		b.AutoButtonColor = false
		b.Position, b.Size = at, UDim2.fromOffset(width, ROW)
		b.BackgroundColor3, b.BackgroundTransparency = e.Color or Ui.C.panel, if e.Color then 0.06 else 0.28
		b.BorderSizePixel = 0
		Ui.corner(b, 10)
		local shade = Instance.new("UIGradient") -- some para a direita, como uma faixa de tinta
		shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(178, 180, 196))
		shade.Transparency = if e.Color then NumberSequence.new(0) else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.1), NumberSequenceKeypoint.new(1, 0.7) })
		shade.Parent = b
		local line = Ui.gild(b, 2)
		local mark = Instance.new("Frame") -- risco laranja que cresce com o mouse
		mark.Name = "Mark"
		mark.AnchorPoint, mark.Position = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.5, 0)
		mark.Size = UDim2.new(0, 3, 0, 0)
		mark.BackgroundColor3 = Ui.C.accent
		mark.BorderSizePixel = 0
		mark.ZIndex = 4
		Ui.corner(mark, 2)
		mark.Parent = b
		local icon = HudArte.put(b, e.Icon, 1)
		icon.Size = UDim2.fromOffset(28, 28)
		icon.Position = UDim2.new(0, 23, 0.5, 0)
		local text = Ui.label(b, "Label", e.Text, UDim2.fromOffset(44, 0), UDim2.new(1, if e.Key then -74 else -50, 1, 0), 18)
		text.ZIndex = 3
		if e.Key then
			local key = Ui.label(b, "Key", e.Key, UDim2.new(1, -28, 0.5, -10), UDim2.fromOffset(20, 20), 14, Enum.TextXAlignment.Center)
			key.BackgroundColor3, key.BackgroundTransparency = Ui.C.deep, 0.35
			key.TextColor3 = Ui.C.muted
			key.ZIndex = 3
			key.Visible = not touch
			Ui.corner(key, 5)
		end
		local badge = Ui.label(b, "Badge", "", UDim2.new(1, -8, 0, -8), UDim2.fromOffset(0, 18), 13, Enum.TextXAlignment.Center)
		badge.AnchorPoint = Vector2.new(0.5, 0)
		badge.BackgroundColor3, badge.BackgroundTransparency = Ui.C.red, 0
		badge.ZIndex = 8
		badge.Visible = false
		Ui.corner(badge, 6)
		Ui.alive(b, line, 1.04)
		b.MouseEnter:Connect(function()
			Ui.tween(mark, 0.16, { Size = UDim2.new(0, 3, 0.62, 0) })
			Ui.tween(icon, 0.16, { Position = UDim2.new(0, 27, 0.5, 0) })
			Ui.tween(text, 0.16, { Position = UDim2.fromOffset(50, 0) })
		end)
		b.MouseLeave:Connect(function()
			Ui.tween(mark, 0.16, { Size = UDim2.new(0, 3, 0, 0) })
			Ui.tween(icon, 0.16, { Position = UDim2.new(0, 23, 0.5, 0) })
			Ui.tween(text, 0.16, { Position = UDim2.fromOffset(44, 0) })
		end)
		b.Parent = frame
		buttons[e.Name], badges[e.Name] = b, badge
		table.insert(homes, { b = b, at = at })
	end

	local open = not touch
	-- os botões entram um depois do outro, vindo da esquerda
	local function slide(show: boolean)
		for i, h in ipairs(homes) do
			local away = h.at - UDim2.fromOffset(300, 0)
			if show then
				h.b.Position = away
				task.delay((i - 1) * 0.035, function()
					if open then
						Ui.tween(h.b, 0.28, { Position = h.at }, Enum.EasingStyle.Back)
					end
				end)
			else
				Ui.tween(h.b, 0.16, { Position = away }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end
	end
	if open then
		slide(true)
	end
	return {
		frame = frame,
		buttons = buttons,
		badge = function(name: string, text: string?)
			local badge = badges[name]
			if not badge then
				return
			end
			if text and badge.Text ~= text then
				badge.Text = text
				badge.Size = UDim2.fromOffset(14 + #text * 7, 18)
				Ui.pop(badge, 0.35)
			end
			badge.Visible = text ~= nil
		end,
		drawer = function(show: boolean)
			if not touch or show == open then
				return
			end
			open = show
			if show then
				frame.Visible = true
			end
			slide(show)
			if not show then
				task.delay(0.18, function()
					frame.Visible = open
				end)
			end
		end,
		opened = function(): boolean
			return open
		end,
	}
end

return MenuLateral
