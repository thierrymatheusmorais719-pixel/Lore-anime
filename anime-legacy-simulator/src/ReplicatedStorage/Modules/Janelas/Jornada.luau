--!strict
-- Jornada (ModuleScript) — ReplicatedStorage > Modules > Janelas > Jornada
-- Janela da Jornada (tecla O): presente diário, desafios do dia, recordes, conquistas e títulos. Aqui só se mostra e se pede;
-- quem confere e paga é o JornadaService, que manda a tabela pronta por JourneyRequest.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = script.Parent.Parent
local Config = require(Modules:WaitForChild("JornadaConfig"))
local HudArte = require(Modules:WaitForChild("HudArte"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local Festa = require(script.Parent:WaitForChild("Festa"))

local Jornada = {}
Jornada.Name, Jornada.Width, Jornada.Height = "Jornada", 800, 430

type Row = { frame: Frame, fill: Frame, count: TextLabel, button: TextButton }

function Jornada.create(gui: Instance): (Frame, () -> ())
	local C = Ui.C
	local request = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("JourneyRequest") :: RemoteEvent
	local frame = Ui.window(gui, "JornadaFrame", "Jornada", Jornada.Width, Jornada.Height, C.gold)
	local tall = Jornada.Height - 40

	-- barra de progresso com o botão de receber ao lado
	local function progress(parent: GuiObject, y: number, width: number, action: string, id: string): Row
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.Position, bar.Size = UDim2.fromOffset(12, y), UDim2.new(1, -width - 30, 0, 14)
		Ui.trough(bar, 5)
		bar.Parent = parent
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = C.gold
		fill.BorderSizePixel = 0
		Ui.corner(fill, 5)
		fill.Parent = bar
		local count = Ui.label(bar, "Count", "", UDim2.new(), UDim2.fromScale(1, 1), 12, Enum.TextXAlignment.Center)
		count.ZIndex = 3
		local b = Ui.make(parent :: Instance, "Claim", "", C.green, UDim2.new(1, -width - 10, 0, y - 7), UDim2.fromOffset(width, 26), 14)
		b.Activated:Connect(function()
			request:FireServer(b:GetAttribute("Action") or action, id)
		end)
		return { frame = parent :: Frame, fill = fill, count = count, button = b }
	end
	local function paint(row: Row, n: number, goal: number, done: boolean)
		row.fill.Size = UDim2.fromScale(math.clamp(n / goal, 0, 1), 1)
		row.count.Text = string.format("%s / %s", NumberFormat.short(n), NumberFormat.short(goal))
		local ready = n >= goal and not done
		row.button.Text = if done then "Recebido" elseif ready then "Receber" else "Em curso"
		row.button.BackgroundColor3 = if ready then C.green else C.gray
		row.button.Active = ready
	end

	-- PRESENTE DIÁRIO
	local gift = Ui.card(frame, "Gift", UDim2.fromOffset(20, 20), UDim2.fromOffset(226, tall))
	Ui.label(gift, "Title", "Presente diário", UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 26), 20)
	local days: { { frame: Frame, value: TextLabel, mark: ImageLabel } } = {}
	for i in ipairs(Config.Gifts) do
		local big = i == #Config.Gifts
		local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
		local f = Ui.card(gift, "Day" .. i, UDim2.fromOffset(12 + col * 102, 42 + row * 62), UDim2.fromOffset(if big then 202 else 98, 56))
		local name = Ui.label(f, "Day", "Dia " .. i, UDim2.fromOffset(8, 4), UDim2.new(1, -34, 0, 18), 14)
		name.TextColor3 = C.muted
		local mark = HudArte.put(f, "certo", 1, C.green)
		mark.Position, mark.Size = UDim2.new(1, -15, 0, 14), UDim2.fromOffset(18, 18)
		local coin = HudArte.put(f, "yen", 1)
		coin.Position, coin.Size = UDim2.fromOffset(18, 38), UDim2.fromOffset(20, 20)
		days[i] = { frame = f, value = Ui.label(f, "Value", "", UDim2.fromOffset(32, 27), UDim2.new(1, -36, 0, 22), 17), mark = mark }
	end
	local take = Ui.make(gift, "Take", "", C.green, UDim2.new(0, 12, 1, -72), UDim2.new(1, -24, 0, 36), 18)
	take.Activated:Connect(function()
		request:FireServer("Gift")
	end)
	local left = Ui.label(gift, "Left", "", UDim2.new(0, 12, 1, -30), UDim2.new(1, -24, 0, 20), 14, Enum.TextXAlignment.Center)
	left.TextColor3 = C.muted

	-- DESAFIOS DE HOJE e RECORDES
	local middle = Ui.card(frame, "Today", UDim2.fromOffset(256, 20), UDim2.fromOffset(252, tall))
	Ui.label(middle, "Title", "Desafios de hoje", UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 26), 20)
	local slots: { Frame } = {}
	for i = 1, Config.PerDay do
		slots[i] = Ui.card(middle, "Slot" .. i, UDim2.fromOffset(10, 40 + (i - 1) * 60), UDim2.new(1, -20, 0, 54))
	end
	local challengeRows: { [string]: Row } = {}
	local at = 40 + Config.PerDay * 60
	Ui.label(middle, "RecordsTitle", "Recordes", UDim2.fromOffset(14, at + 2), UDim2.new(1, -28, 0, 24), 18)
	local records: { [string]: TextLabel } = {}
	for i, item in ipairs(Config.Records) do
		local y = at + 28 + (i - 1) * 17
		local name = Ui.label(middle, item.Key .. "Name", item.Name, UDim2.fromOffset(14, y), UDim2.new(1, -80, 0, 16), 13)
		name.TextColor3 = C.muted
		records[item.Key] = Ui.label(middle, item.Key, "0", UDim2.new(1, -76, 0, y), UDim2.fromOffset(62, 16), 14, Enum.TextXAlignment.Right)
	end

	-- CONQUISTAS
	local right = Ui.card(frame, "Feats", UDim2.fromOffset(518, 20), UDim2.fromOffset(262, tall))
	local head = Ui.label(right, "Title", "Conquistas", UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 26), 20)
	local list = Festa.list(right, UDim2.fromOffset(8, 40), UDim2.new(1, -14, 1, -48))
	local feats: { [string]: Row } = {}
	for i, f in ipairs(Config.Feats) do
		local row = Ui.card(list, f.Id, UDim2.new(), UDim2.new(1, -8, 0, 72))
		row.LayoutOrder = i
		Ui.label(row, "FeatName", f.Name, UDim2.fromOffset(12, 4), UDim2.new(1, -24, 0, 20), 16)
		local note = Ui.label(row, "Note", f.Text .. (if f.Title then "  ·  título " .. f.Title else ""), UDim2.fromOffset(12, 24), UDim2.new(1, -24, 0, 16), 13)
		note.TextColor3, note.TextTruncate = C.muted, Enum.TextTruncate.AtEnd
		feats[f.Id] = progress(row, 48, 78, "Feat", f.Id)
	end

	request.OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" then
			return
		end
		local place = Config.giftOf(state.Streak)
		local taken = place - 1 -- quantos desta volta já foram recebidos
		if not state.Gift and taken == 0 and state.Streak > 0 then
			taken = #Config.Gifts -- acabou de fechar os sete dias
		end
		for i, day in ipairs(days) do
			day.value.Text = NumberFormat.short(Config.yen(Config.Gifts[i], state.Level))
			day.mark.Visible = i <= taken
			day.frame.BackgroundColor3 = if state.Gift and i == place then C.accent:Lerp(C.panel, 0.45) else C.card
		end
		take.Text = if state.Gift then "Receber o dia " .. place else "Volte amanhã"
		take.BackgroundColor3, take.Active = if state.Gift then C.green else C.gray, state.Gift == true
		left.Text = string.format("Novo dia em %d h %02d min", math.floor(state.Left / 3600), math.floor(state.Left / 60) % 60)
		for i, item in ipairs(state.Challenges) do
			for _, c in ipairs(Config.Challenges) do
				if c.Id == item.Id and slots[i] then
					local row = challengeRows[c.Id]
					if not row then -- virou o dia ou é a primeira vez: monta o cartão deste desafio
						for id, old in pairs(challengeRows) do
							if old.frame == slots[i] then
								challengeRows[id] = nil
							end
						end
						Festa.clear(slots[i])
						Ui.label(slots[i], "ChallengeName", c.Name, UDim2.fromOffset(12, 3), UDim2.new(1, -20, 0, 20), 15)
						row = progress(slots[i], 32, 74, "Challenge", c.Id)
						challengeRows[c.Id] = row
					end
					paint(row, item.Count, c.Goal, item.Done)
				end
			end
		end
		for key, label in pairs(records) do
			label.Text = NumberFormat.short(state.Records[key] or 0)
		end
		local got = 0
		for i, item in ipairs(state.Feats) do
			local row, f = feats[item.Id], Config.feat(item.Id)
			if row and f then
				paint(row, item.Count, f.Goal, item.Done)
				local ready = item.Count >= f.Goal and not item.Done
				got += if item.Done then 1 else 0
				row.frame.LayoutOrder = if ready then i elseif item.Done then 200 + i else 100 + i -- o que dá para receber fica em cima
				row.button:SetAttribute("Action", if item.Done and f.Title then "Title" else "Feat")
				if item.Done and f.Title then
					local mine = state.Title == f.Title
					row.button.Text, row.button.Active = if mine then "Em uso" else "Usar", true
					row.button.BackgroundColor3 = if mine then C.blue else C.gray
				end
			end
		end
		head.Text = string.format("Conquistas  %d de %d", got, #Config.Feats)
	end)

	-- aberta, renova o pedido de vez em quando; fechada, o servidor para de mandar
	local asking = false
	return frame, function()
		request:FireServer("Open")
		if asking then
			return
		end
		asking = true
		task.spawn(function()
			local at = os.clock()
			task.wait(1) -- a janela só fica visível depois desta função
			while frame.Visible do
				if os.clock() - at > 30 then
					at = os.clock()
					request:FireServer("Open")
				end
				task.wait(1)
			end
			asking = false
			request:FireServer("Close")
		end)
	end
end

return Jornada
