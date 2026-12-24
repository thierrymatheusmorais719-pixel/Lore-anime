--!strict
-- Festa (ModuleScript) — ReplicatedStorage > Modules > Janelas > Festa
-- Janela da Festa: quem está com você, quem dá para convidar e os convites que chegaram. Também desenha, na tela, a vida dos companheiros.
-- Os pedidos vão por PartyRequest; quem decide é o PartyService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Modules = script.Parent.Parent
local HudArte = require(Modules:WaitForChild("HudArte"))
local SocialConfig = require(Modules:WaitForChild("SocialConfig"))
local Ui = require(Modules:WaitForChild("FantasyUi"))

local Festa = {}
Festa.Name, Festa.Width, Festa.Height = "Festa", 640, 380

-- lista que rola, usada também pelo Clã
function Festa.list(parent: Instance, at: UDim2, size: UDim2): ScrollingFrame
	local l = Instance.new("ScrollingFrame")
	l.Name = "List"
	l.Position, l.Size = at, size
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.ScrollBarThickness = 4
	l.ScrollBarImageColor3 = Ui.C.muted
	l.CanvasSize = UDim2.new()
	l.AutomaticCanvasSize = Enum.AutomaticSize.Y
	l.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = l
	return l
end
function Festa.clear(list: Instance)
	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end
-- linha com nome, texto pequeno e até dois botões
function Festa.row(list: Instance, name: string, title: string, note: string, buttons: { { any } }): Frame
	local f = Ui.card(list, name, UDim2.new(), UDim2.new(1, -8, 0, 44))
	f.LayoutOrder = #list:GetChildren()
	local x = 8
	for i = #buttons, 1, -1 do
		local item = buttons[i]
		local b = Ui.make(f, item[1], item[2], item[3], UDim2.new(1, -x - item[4], 0.5, -14), UDim2.fromOffset(item[4], 28), 15)
		b.Activated:Connect(item[5])
		x += item[4] + 6
	end
	local t = Ui.label(f, "Title", title, UDim2.fromOffset(12, 3), UDim2.new(1, -18 - x, 0, 22), 17)
	t.TextTruncate = Enum.TextTruncate.AtEnd
	local n = Ui.label(f, "Note", note, UDim2.fromOffset(12, 24), UDim2.new(1, -18 - x, 0, 16), 13)
	n.TextColor3 = Ui.C.muted
	return f
end

function Festa.create(gui: Instance): (Frame, () -> ())
	local C = Ui.C
	local player = Players.LocalPlayer
	local PartyRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("PartyRequest") :: RemoteEvent
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("MainHUD")
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local frame = Ui.window(gui, "FestaFrame", "Festa", Festa.Width, Festa.Height, C.ki)
	local mine = Ui.card(frame, "Mine", UDim2.fromOffset(20, 20), UDim2.fromOffset(295, Festa.Height - 40))
	local mineTitle = Ui.label(mine, "Title", "", UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 26), 20)
	local members = Festa.list(mine, UDim2.fromOffset(10, 40), UDim2.new(1, -16, 1, -128))
	local about = Ui.label(mine, "About", string.format("Companheiros não se machucam e ganham %d%% do XP um do outro quando estão perto.", SocialConfig.Party.XpShare * 100),
		UDim2.new(0, 14, 1, -84), UDim2.new(1, -28, 0, 34), 13)
	about.Font = Ui.BODY
	about.TextColor3, about.TextWrapped = C.muted, true
	local leave = Ui.make(mine, "Leave", "Sair da festa", C.red, UDim2.new(0, 12, 1, -44), UDim2.new(1, -24, 0, 34), 17)
	leave.Activated:Connect(function()
		PartyRequest:FireServer("Leave")
	end)
	local others = Ui.card(frame, "Others", UDim2.fromOffset(325, 20), UDim2.fromOffset(295, Festa.Height - 40))
	Ui.label(others, "Title", "Jogadores aqui", UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 26), 20)
	local people = Festa.list(others, UDim2.fromOffset(10, 40), UDim2.new(1, -16, 1, -50))

	local invites: { [number]: { name: string, untilTime: number } } = {}
	local function together(p: Player): boolean
		local id = player:GetAttribute("Party")
		return id ~= nil and p:GetAttribute("Party") == id
	end
	local function party(): { Player }
		local list = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if together(p) then
				table.insert(list, p)
			end
		end
		table.sort(list, function(a, b)
			local la, lb = a:GetAttribute("PartyLeader") == true, b:GetAttribute("PartyLeader") == true
			if la ~= lb then
				return la
			end
			return a.UserId < b.UserId
		end)
		return list
	end

	-- vida dos companheiros, na tela
	local tray = Instance.new("Frame")
	tray.Name = "FestaHud"
	tray.Position = if touch then UDim2.fromOffset(10, Ui.under() + 94) else UDim2.fromOffset(22, 14)
	tray.Size = UDim2.fromOffset(180, 120)
	tray.BackgroundTransparency = 1
	tray.Parent = hud
	local trayScale = Instance.new("UIScale")
	trayScale.Scale = if touch then 0.72 else 1
	trayScale.Parent = tray
	local cards: { { frame: Frame, name: TextLabel, fill: Frame, crown: GuiObject } } = {}
	for i = 1, SocialConfig.Party.Max - 1 do
		local f = Ui.card(tray, "Member" .. i, UDim2.fromOffset(0, (i - 1) * 40), UDim2.fromOffset(176, 34))
		f.BackgroundColor3 = C.panel
		f.Visible = false
		local name = Ui.label(f, "Title", "", UDim2.fromOffset(10, 2), UDim2.new(1, -36, 0, 18), 15)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local crown = HudArte.put(f, "rebirth", 1, C.gold)
		crown.Position, crown.Size = UDim2.new(1, -16, 0, 11), UDim2.fromOffset(18, 18)
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.Position, bar.Size = UDim2.new(0, 10, 1, -11), UDim2.new(1, -20, 0, 6)
		Ui.trough(bar, 3)
		bar.Parent = f
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = C.red
		fill.BorderSizePixel = 0
		Ui.corner(fill, 3)
		fill.Parent = bar
		cards[i] = { frame = f, name = name, fill = fill, crown = crown }
	end
	local function paintTray()
		local i = 0
		for _, p in ipairs(party()) do
			if p ~= player and cards[i + 1] then
				i += 1
				local card = cards[i]
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				card.frame.Visible = true
				card.name.Text = p.DisplayName .. (if hum then "" else "  (longe)")
				card.crown.Visible = p:GetAttribute("PartyLeader") == true
				card.fill.Size = UDim2.fromScale(if hum then math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1) else 1, 1)
				card.fill.BackgroundColor3 = if hum then C.red else C.gray
			end
		end
		for k = i + 1, #cards do
			cards[k].frame.Visible = false
		end
	end

	local function waiting(): number
		local n = 0
		for id, item in pairs(invites) do
			if os.clock() > item.untilTime or not Players:GetPlayerByUserId(id) then
				invites[id] = nil
			else
				n += 1
			end
		end
		hud:SetAttribute("ConvitesFesta", n)
		return n
	end
	local function refresh()
		waiting()
		Festa.clear(members)
		Festa.clear(people)
		local group = party()
		local leader = player:GetAttribute("PartyLeader") == true
		mineTitle.Text = if #group > 0 then string.format("Sua festa  %d de %d", #group, SocialConfig.Party.Max) else "Você está sem festa"
		leave.Visible = #group > 0
		for id, item in pairs(invites) do
			Festa.row(members, "Invite" .. id, item.name, "chamou você", {
				{ "Accept", "Entrar", C.green, 62, function()
					invites[id] = nil
					PartyRequest:FireServer("Accept", id)
					refresh()
				end },
				{ "Decline", "Não", C.gray, 44, function()
					invites[id] = nil
					PartyRequest:FireServer("Decline", id)
					refresh()
				end },
			})
		end
		for _, p in ipairs(group) do
			local buttons = {}
			if leader and p ~= player then
				table.insert(buttons, { "Kick", "Tirar", C.gray, 58, function()
					PartyRequest:FireServer("Kick", p.UserId)
				end })
			end
			Festa.row(members, p.Name, p.DisplayName, (if p:GetAttribute("PartyLeader") == true then "Líder  ·  " else "") .. "Nível " .. tostring(p:GetAttribute("Level") or 1), buttons)
		end
		local free = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and not together(p) then
				free += 1
				local buttons = {}
				if (#group == 0 or leader) and #group < SocialConfig.Party.Max and p:GetAttribute("Party") == nil then
					table.insert(buttons, { "Invite", "Convidar", C.blue, 80, function()
						PartyRequest:FireServer("Invite", p.UserId)
					end })
				end
				Festa.row(people, p.Name, p.DisplayName, "Nível " .. tostring(p:GetAttribute("Level") or 1) .. (if p:GetAttribute("Party") then "  ·  em outra festa" else ""), buttons)
			end
		end
		if free == 0 then
			Festa.row(people, "Nobody", "Ninguém para convidar", "quando alguém entrar, aparece aqui", {})
		end
		paintTray()
	end
	local queued = false
	local function soon() -- várias mudanças juntas viram uma só
		if not queued then
			queued = true
			task.delay(0.1, function()
				queued = false
				if frame.Visible then
					refresh()
				else
					waiting()
				end
				paintTray()
			end)
		end
	end
	PartyRequest.OnClientEvent:Connect(function(action: any, id: any, name: any, time: any)
		if action == "Invite" and type(id) == "number" and type(name) == "string" and type(time) == "number" then
			invites[id] = { name = name, untilTime = os.clock() + time }
			soon()
			task.delay(time + 0.2, soon)
		end
	end)
	local function watch(p: Player)
		for _, key in ipairs({ "Party", "PartyLeader", "Level" }) do
			p:GetAttributeChangedSignal(key):Connect(soon)
		end
		soon()
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(soon)
	for _, p in ipairs(Players:GetPlayers()) do
		watch(p)
	end
	task.spawn(function()
		while true do
			task.wait(0.25)
			if player:GetAttribute("Party") then
				paintTray()
			end
		end
	end)
	return frame, refresh
end

return Festa
