--!strict
-- Loja (ModuleScript) — ReplicatedStorage > Modules > Janelas > Loja
-- Janela da Loja (tecla N): girar um poder, com a chance de cada raridade à vista, e os atalhos para montarias, barcos e ilhas.
-- Só desenha: o giro é pedido pelo ClientController e sorteado no servidor.

local Modules = script.Parent.Parent
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local Ui = require(Modules:WaitForChild("FantasyUi"))

local Loja = {}
export type Tela = { frame: Frame, width: number, height: number, spin: TextButton, links: { [string]: TextButton }, refresh: (yen: number) -> () }

local W, H = 640, 372

function Loja.create(gui: Instance): Tela
	local C = Ui.C
	local frame = Ui.window(gui, "LojaFrame", "Loja", W, H, Color3.fromRGB(46, 196, 140))
	local purse = Ui.label(frame, "Purse", "", UDim2.new(1, -260, 0, -38), UDim2.fromOffset(204, 28), 22, Enum.TextXAlignment.Right)
	purse.TextColor3 = C.yen
	purse.ZIndex = 7

	-- girar poder
	local wheel = Ui.card(frame, "Girar", UDim2.fromOffset(20, 20), UDim2.fromOffset(330, H - 40))
	local orb = Ui.medal(wheel, "Orb", "girar", 104, C.rebirth)
	orb.Position = UDim2.fromOffset(18, 18)
	Ui.label(wheel, "Title", "Girar poder", UDim2.fromOffset(138, 18), UDim2.new(1, -152, 0, 34), 27)
	local about = Ui.label(wheel, "About", "Sorteia um poder novo. O mais forte já fica equipado.", UDim2.fromOffset(138, 54), UDim2.new(1, -152, 0, 60), 15)
	about.Font = Ui.BODY
	about.TextColor3, about.TextWrapped = C.muted, true
	about.TextYAlignment = Enum.TextYAlignment.Top
	local total, chances = 0, {} :: { [string]: number }
	for _, power in ipairs(GameConfig.Powers) do
		if power.Free then
			continue -- os lutadores livres não saem no gacha
		end
		total += power.Chance
		chances[power.Rarity] = (chances[power.Rarity] or 0) + power.Chance
	end
	local order = {}
	for name in pairs(chances) do
		table.insert(order, name)
	end
	table.sort(order, function(a, b)
		return GameConfig.Rarities[a].Order < GameConfig.Rarities[b].Order
	end)
	local step = 128 / #order
	for i, name in ipairs(order) do
		local color = GameConfig.Rarities[name].Color
		local y = 136 + (i - 1) * step
		local share = chances[name] / total
		local tag = Ui.label(wheel, "Rarity" .. i, name, UDim2.fromOffset(18, y), UDim2.fromOffset(92, step - 4), 16)
		tag.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.25)
		local bar = Instance.new("Frame")
		bar.Name = "Bar" .. i
		bar.Position, bar.Size = UDim2.fromOffset(112, y + step / 2 - 6), UDim2.fromOffset(136, 8)
		Ui.trough(bar, 4)
		bar.Parent = wheel
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(math.max(0.03, math.sqrt(share)), 1) -- raiz: as raras ainda aparecem
		fill.BackgroundColor3 = color
		fill.BorderSizePixel = 0
		Ui.corner(fill, 4)
		fill.Parent = bar
		Ui.label(wheel, "Chance" .. i, string.format(if share < 0.01 then "%.2f%%" else "%.1f%%", share * 100), UDim2.new(1, -76, 0, y), UDim2.fromOffset(60, step - 4), 15, Enum.TextXAlignment.Right)
	end
	local spin = Ui.make(wheel, "SpinButton", "Girar  ¥" .. NumberFormat.short(GameConfig.Gacha.SpinCost), C.orange, UDim2.new(0, 18, 1, -58), UDim2.new(1, -36, 0, 42), 22)

	-- atalhos
	local links: { [string]: TextButton } = {}
	for i, item in ipairs({
		{ "Montarias", "montaria", "Animais e criaturas para montar", C.green },
		{ "Barcos", "barco", "Escolha o barco e a cor das velas", C.blue },
		{ "Ilhas", "ilha", "Libere ilhas novas e viaje", C.accent },
	}) do
		local name, icon, text, color = item[1] :: string, item[2] :: string, item[3] :: string, item[4] :: Color3
		local card = Ui.card(frame, name, UDim2.fromOffset(364, 20 + (i - 1) * 113), UDim2.fromOffset(W - 384, 105))
		Ui.medal(card, "Icon", icon, 52, color).Position = UDim2.fromOffset(12, 10)
		Ui.label(card, "Title", name, UDim2.fromOffset(74, 8), UDim2.new(1, -84, 0, 26), 22)
		local line = Ui.label(card, "About", text, UDim2.fromOffset(74, 34), UDim2.new(1, -84, 0, 28), 13)
		line.Font = Ui.BODY
		line.TextColor3, line.TextWrapped = C.muted, true
		links[name] = Ui.make(card, "Open", "Abrir", C.gray, UDim2.new(0, 12, 1, -36), UDim2.new(1, -24, 0, 28), 17)
	end
	return {
		frame = frame, width = W, height = H, spin = spin, links = links,
		refresh = function(yen: number)
			purse.Text = "¥ " .. NumberFormat.short(yen)
			spin.BackgroundColor3 = if yen >= GameConfig.Gacha.SpinCost then C.orange else C.gray
		end,
	}
end

return Loja
