--!strict
-- Cla (ModuleScript) — ReplicatedStorage > Modules > Janelas > Cla
-- Janela do Clã. Sem clã: fundar um (nome, sigla e o preço) ou aceitar um convite. Com clã: membros, pontos, convidar, tirar e sair.
-- Os pedidos vão por ClanRequest; nome, preço, vagas e liderança são conferidos no ClanService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = script.Parent.Parent
local Festa = require(script.Parent:WaitForChild("Festa"))
local NumberFormat = require(Modules:WaitForChild("NumberFormat"))
local SocialConfig = require(Modules:WaitForChild("SocialConfig"))
local Ui = require(Modules:WaitForChild("FantasyUi"))

local Cla = {}
Cla.Name, Cla.Width, Cla.Height = "Clã", 660, 390
type Member = { Id: number, Name: string, Leader: boolean, Online: boolean }
type Info = { Name: string, Tag: string, Points: number, Members: { Member }, Saved: boolean }

function Cla.create(gui: Instance): (Frame, () -> ())
	local C = Ui.C
	local player = Players.LocalPlayer
	local ClanRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ClanRequest") :: RemoteEvent
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("MainHUD")
	local frame = Ui.window(gui, "ClaFrame", "Clã", Cla.Width, Cla.Height, C.gold)
	local TALL = Cla.Height - 40

	-- sem clã
	local found = Ui.card(frame, "Found", UDim2.fromOffset(20, 20), UDim2.fromOffset(305, TALL))
	Ui.medal(found, "Badge", "cla", 56, C.orange).Position = UDim2.fromOffset(14, 14)
	Ui.label(found, "Title", "Fundar um clã", UDim2.fromOffset(82, 16), UDim2.new(1, -94, 0, 28), 23)
	local about = Ui.label(found, "About", string.format("Até %d membros. A sigla aparece na frente do seu nome.", SocialConfig.Clan.Max), UDim2.fromOffset(82, 44), UDim2.new(1, -94, 0, 34), 13)
	about.Font = Ui.BODY
	about.TextColor3, about.TextWrapped = C.muted, true
	local function field(name: string, title: string, hint: string, y: number): TextBox
		Ui.label(found, name .. "Label", title, UDim2.fromOffset(16, y), UDim2.new(1, -32, 0, 20), 16).TextColor3 = C.muted
		local t = Instance.new("TextBox")
		t.Name = name
		t.Position, t.Size = UDim2.fromOffset(14, y + 22), UDim2.new(1, -28, 0, 38)
		t.BackgroundColor3, t.BackgroundTransparency = C.deep, 0.2
		t.BorderSizePixel = 0
		t.Text = ""
		t.PlaceholderText = hint
		t.PlaceholderColor3 = Color3.fromRGB(120, 126, 146)
		t.ClearTextOnFocus = false
		Ui.text(t, 19)
		Ui.corner(t, 8)
		Ui.gild(t, 2)
		t.Parent = found
		return t
	end
	local nameBox = field("ClanName", "Nome", string.format("de %d a %d letras", SocialConfig.Clan.NameMin, SocialConfig.Clan.NameMax), 96)
	local tagBox = field("ClanTag", "Sigla", "2 a 4 letras, como LUA", 168)
	local create = Ui.make(found, "Create", "Fundar  ¥" .. NumberFormat.short(SocialConfig.Clan.Cost), C.orange, UDim2.new(0, 14, 1, -56), UDim2.new(1, -28, 0, 42), 21)
	local calls = Ui.card(frame, "Calls", UDim2.fromOffset(335, 20), UDim2.fromOffset(305, TALL))
	Ui.label(calls, "Title", "Convites", UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 26), 20)
	local callList = Festa.list(calls, UDim2.fromOffset(10, 40), UDim2.new(1, -16, 1, -50))

	-- com clã
	local home = Ui.card(frame, "Home", UDim2.fromOffset(20, 20), UDim2.fromOffset(345, TALL))
	Ui.medal(home, "Badge", "cla", 50, C.orange).Position = UDim2.fromOffset(12, 12)
	local title = Ui.label(home, "Title", "", UDim2.fromOffset(72, 10), UDim2.new(1, -84, 0, 30), 24)
	local score = Ui.label(home, "Score", "", UDim2.fromOffset(72, 40), UDim2.new(1, -84, 0, 20), 15)
	score.TextColor3 = C.gold
	local memberList = Festa.list(home, UDim2.fromOffset(10, 74), UDim2.new(1, -16, 1, -122))
	local leave = Ui.make(home, "Leave", "Sair do clã", C.red, UDim2.new(0, 12, 1, -42), UDim2.new(1, -24, 0, 32), 17)
	local near = Ui.card(frame, "Near", UDim2.fromOffset(375, 20), UDim2.fromOffset(265, TALL))
	Ui.label(near, "Title", "Jogadores aqui", UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 26), 20)
	local nearList = Festa.list(near, UDim2.fromOffset(10, 40), UDim2.new(1, -16, 1, -50))

	create.Activated:Connect(function()
		ClanRequest:FireServer("Create", nameBox.Text:sub(1, 60), tagBox.Text:sub(1, 8))
	end)
	local sure = 0
	leave.Activated:Connect(function() -- pede um segundo toque: sair não tem volta
		if os.clock() - sure < 3 then
			sure = 0
			ClanRequest:FireServer("Leave")
		else
			sure = os.clock()
			leave.Text = "Toque de novo para sair"
			task.delay(3, function()
				leave.Text = "Sair do clã"
			end)
		end
	end)

	local data: Info? = nil
	local invites: { [number]: { name: string, clan: string, untilTime: number } } = {}
	local function waiting()
		local n = 0
		for id, item in pairs(invites) do
			if os.clock() > item.untilTime or not Players:GetPlayerByUserId(id) then
				invites[id] = nil
			else
				n += 1
			end
		end
		hud:SetAttribute("ConvitesCla", if player:GetAttribute("ClanId") then 0 else n)
	end
	local function paint()
		waiting()
		local inside = player:GetAttribute("ClanId") ~= nil
		found.Visible, calls.Visible, home.Visible, near.Visible = not inside, not inside, inside, inside
		if not inside then
			local yen = player:GetAttribute("Yen")
			create.BackgroundColor3 = if type(yen) == "number" and yen >= SocialConfig.Clan.Cost then C.orange else C.gray
			Festa.clear(callList)
			local any = false
			for id, item in pairs(invites) do
				any = true
				Festa.row(callList, "Invite" .. id, item.clan, "de " .. item.name, {
					{ "Accept", "Entrar", C.green, 62, function()
						invites[id] = nil
						ClanRequest:FireServer("Accept", id)
						paint()
					end },
					{ "Decline", "Não", C.gray, 44, function()
						invites[id] = nil
						ClanRequest:FireServer("Decline", id)
						paint()
					end },
				})
			end
			if not any then
				Festa.row(callList, "Nobody", "Nenhum convite", "o líder de um clã pode chamar você", {})
			end
			return
		end
		local leader = player:GetAttribute("ClanRank") == "Líder"
		title.Text = string.format("[%s] %s", tostring(player:GetAttribute("ClanTag")), tostring(player:GetAttribute("ClanName")))
		Festa.clear(memberList)
		Festa.clear(nearList)
		local info = data
		if info then
			score.Text = string.format("%s pontos  ·  %d de %d membros%s", NumberFormat.short(info.Points), #info.Members, SocialConfig.Clan.Max, if info.Saved then "" else "  ·  só nesta sessão")
			for _, m in ipairs(info.Members) do
				local buttons = {}
				if leader and m.Id ~= player.UserId then
					table.insert(buttons, { "Kick", "Tirar", C.gray, 58, function()
						ClanRequest:FireServer("Kick", m.Id)
					end })
				end
				Festa.row(memberList, "Member" .. m.Id, m.Name, (if m.Leader then "Líder  ·  " else "") .. (if m.Online then "neste servidor" else "fora daqui"), buttons)
			end
		else
			score.Text = "Carregando..."
		end
		local any = false
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and p:GetAttribute("ClanId") ~= player:GetAttribute("ClanId") then
				any = true
				local tag = p:GetAttribute("ClanTag")
				local buttons = {}
				if leader and not tag then
					table.insert(buttons, { "Invite", "Convidar", C.blue, 80, function()
						ClanRequest:FireServer("Invite", p.UserId)
					end })
				end
				Festa.row(nearList, p.Name, p.DisplayName, if tag then "clã " .. tostring(tag) else "sem clã", buttons)
			end
		end
		if not any then
			Festa.row(nearList, "Nobody", "Ninguém para convidar", "quando alguém entrar, aparece", {})
		end
	end
	ClanRequest.OnClientEvent:Connect(function(action: any, a: any, name: any, clan: any, time: any)
		if action == "Info" then
			data = if type(a) == "table" then a else nil
			if frame.Visible then
				paint()
			end
		elseif action == "Invite" and type(a) == "number" and type(name) == "string" and type(clan) == "string" and type(time) == "number" then
			invites[a] = { name = name, clan = clan, untilTime = os.clock() + time }
			local function again()
				if frame.Visible then
					paint()
				else
					waiting()
				end
			end
			again()
			task.delay(time + 0.2, again)
		end
	end)
	for _, key in ipairs({ "ClanId", "ClanRank" }) do
		player:GetAttributeChangedSignal(key):Connect(function()
			if frame.Visible then
				paint()
			else
				waiting()
			end
		end)
	end
	return frame, function()
		paint()
		if player:GetAttribute("ClanId") then
			ClanRequest:FireServer("Info")
		end
	end
end

return Cla
