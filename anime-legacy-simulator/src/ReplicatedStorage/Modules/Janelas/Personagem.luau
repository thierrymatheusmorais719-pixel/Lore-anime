--!strict
-- Personagem (ModuleScript) — ReplicatedStorage > Modules > Janelas > Personagem
-- Janela do Personagem (tecla L): o boneco do jogador, nível, vida, multiplicadores, clã, e os poderes que ele já ganhou. Tocar em Equipar
-- pede a troca ao servidor (EquipPower), que só aceita poder que o jogador tem.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = script.Parent.Parent
local CrewConfig = require(Modules:WaitForChild("CrewConfig"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local PowerConfig = require(Modules:WaitForChild("PowerConfig"))
local HudArte = require(Modules:WaitForChild("HudArte"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local LevelConfig = require(Modules:WaitForChild("LevelConfig"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local Retrato = require(script.Parent:WaitForChild("Retrato"))
local Ui = require(Modules:WaitForChild("FantasyUi"))

local Personagem = {}
Personagem.Name, Personagem.Width, Personagem.Height = "Personagem", 760, 430

function Personagem.create(gui: Instance): (Frame, () -> ())
	local C = Ui.C
	local player = Players.LocalPlayer
	local EquipPower = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("EquipPower") :: RemoteEvent
	local frame = Ui.window(gui, "PersonagemFrame", "Personagem", Personagem.Width, Personagem.Height, C.blue)

	-- o boneco
	local stage = Ui.card(frame, "Stage", UDim2.fromOffset(20, 20), UDim2.fromOffset(212, Personagem.Height - 40))
	local view = Retrato.view(stage, UDim2.fromOffset(6, 6), UDim2.new(1, -12, 1, -92), C.deep)
	Ui.corner(view, 8)
	local name = Ui.label(stage, "PlayerName", player.DisplayName, UDim2.new(0, 10, 1, -82), UDim2.new(1, -20, 0, 28), 23, Enum.TextXAlignment.Center)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local clan = Ui.label(stage, "Clan", "", UDim2.new(0, 10, 1, -54), UDim2.new(1, -20, 0, 20), 15, Enum.TextXAlignment.Center)
	clan.TextColor3 = C.gold
	local hero = Ui.label(stage, "Hero", "", UDim2.new(0, 10, 1, -32), UDim2.new(1, -20, 0, 20), 15, Enum.TextXAlignment.Center)
	hero.TextColor3 = C.muted

	-- números
	local sheet = Ui.card(frame, "Sheet", UDim2.fromOffset(242, 20), UDim2.fromOffset(226, Personagem.Height - 40))
	local lines: { [string]: TextLabel } = {}
	for i, item in ipairs({
		{ "Level", "missao", "Nível", C.gold }, { "Life", "vida", "Vida", C.red }, { "Forca", "treino", "Força", C.orange }, { "Espirito", "espirito", "Espírito", C.rebirth },
		{ "Folego", "correr", "Energia", C.green }, { "Ki", "ki", "Ki", C.ki }, { "Rebirth", "rebirth", "Rebirths", C.rebirth },
	}) do
		local id, icon, text, color = item[1] :: string, item[2] :: string, item[3] :: string, item[4] :: Color3
		local y = 12 + (i - 1) * 40
		Ui.medal(sheet, id .. "Icon", icon, 30, color).Position = UDim2.fromOffset(12, y)
		local label = Ui.label(sheet, id .. "Label", text, UDim2.fromOffset(50, y + 4), UDim2.fromOffset(70, 22), 16)
		label.TextColor3 = C.muted
		lines[id] = Ui.label(sheet, id, "", UDim2.fromOffset(112, y + 3), UDim2.new(1, -124, 0, 24), 18, Enum.TextXAlignment.Right)
	end
	local tree = Ui.make(sheet, "OpenTree", "Habilidades", C.accent, UDim2.new(0, 12, 1, -88), UDim2.new(1, -24, 0, 34), 18)
	local stats = Ui.make(sheet, "OpenStats", "Atributos", C.gray, UDim2.new(0, 12, 1, -46), UDim2.new(1, -24, 0, 34), 18)
	tree.Activated:Connect(function()
		HudWindows.toggle("Habilidades")
	end)
	stats.Activated:Connect(function()
		HudWindows.toggle("Atributos")
	end)

	-- poderes
	local powers = Ui.card(frame, "Powers", UDim2.fromOffset(478, 20), UDim2.fromOffset(262, Personagem.Height - 40))
	local head = Ui.label(powers, "Title", "Poderes", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 26), 20)
	local all = Ui.make(powers, "OpenPowers", "Ver golpes", C.accent, UDim2.new(1, -106, 0, 7), UDim2.fromOffset(98, 27), 14)
	all.Activated:Connect(function()
		HudWindows.toggle("Poderes")
	end)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position, list.Size = UDim2.fromOffset(8, 40), UDim2.new(1, -14, 1, -48)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = C.muted
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = powers
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local rows: { [string]: { frame: Frame, button: TextButton } } = {}
	for i, power in ipairs(GameConfig.Powers) do
		local rarity = GameConfig.Rarities[power.Rarity]
		local row = Ui.card(list, power.Id, UDim2.new(), UDim2.new(1, -8, 0, 58))
		row.LayoutOrder = -i -- os mais raros em cima
		row.Visible = false
		local medal = Ui.medal(row, "Icon", HudArte.power(power.Id), 40, power.AuraColor)
		medal.Position = UDim2.fromOffset(8, 9)
		local label = Ui.label(row, "PowerName", power.Name, UDim2.fromOffset(56, 6), UDim2.new(1, -62, 0, 21), 16)
		label.TextTruncate = Enum.TextTruncate.AtEnd
		local kind = Ui.label(row, "Rarity", string.format("%s  ·  x%s", power.Rarity, tostring(power.KiMultiplier)), UDim2.fromOffset(56, 29), UDim2.fromOffset(92, 18), 13)
		kind.TextColor3 = if rarity then rarity.Color:Lerp(Color3.new(1, 1, 1), 0.25) else C.muted
		local b = Ui.make(row, "Equip", "Equipar", C.gray, UDim2.new(1, -86, 0, 28), UDim2.fromOffset(78, 24), 14)
		b.Activated:Connect(function()
			if player:GetAttribute("EquippedPower") ~= power.Id then
				EquipPower:FireServer(power.Id)
			end
		end)
		rows[power.Id] = { frame = row, button = b }
	end

	local function number(key: string, default: number): number
		local v = player:GetAttribute(key)
		return if type(v) == "number" then v else default
	end
	local function refresh()
		local owned = string.split(tostring(player:GetAttribute("OwnedPowers") or ""), ",")
		local equipped = player:GetAttribute("EquippedPower")
		local n = 0
		for id, row in pairs(rows) do
			local has = table.find(owned, id) ~= nil
			local power = GameConfig.getPower(id)
			n += if has and not (power and power.Free) then 1 else 0
			row.frame.Visible = has
			row.button.Text = if id == equipped then "Em uso" else "Equipar"
			row.button.BackgroundColor3 = if id == equipped then C.green else C.gray
		end
		head.Text = string.format("Poderes  %d de %d", n, #GameConfig.Powers - #PowerConfig.Fighters)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local rebirths = number("Rebirths", 0)
		lines.Level.Text = tostring(number("Level", 1))
		lines.Life.Text = if hum then string.format("%d/%d", math.ceil(hum.Health), hum.MaxHealth) else "0"
		for _, id in ipairs({ "Forca", "Espirito" }) do
			lines[id].Text = string.format("+%d%%", math.floor(LevelConfig.value(LevelConfig.stat(id) :: LevelConfig.Stat, number("Stat" .. id, 0)) * 100 + 0.5))
		end
		lines.Folego.Text = tostring(number("StaminaMax", GameConfig.Stamina.Max))
		lines.Ki.Text = NumberFormat.short(number("Ki", 0))
		lines.Rebirth.Text = string.format("%s  (x%s)", NumberFormat.short(rebirths), tostring(GameConfig.getRebirthMultiplier(rebirths)))
		hero.Text = "Artes de " .. CrewConfig.hero(player:GetAttribute("Hero")).Name
		local tag = player:GetAttribute("ClanTag")
		clan.Text = if type(tag) == "string" then string.format("[%s] %s", tag, tostring(player:GetAttribute("ClanName"))) else "Sem clã"
	end
	for _, key in ipairs({ "OwnedPowers", "EquippedPower", "Level", "Rebirths", "ClanTag", "StatForca", "StatEspirito", "StaminaMax" }) do
		player:GetAttributeChangedSignal(key):Connect(function()
			if frame.Visible then
				refresh()
			end
		end)
	end
	return frame, function()
		refresh()
		pcall(Retrato.fill, view)
	end
end

return Personagem
