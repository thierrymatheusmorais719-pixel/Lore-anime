-- Testes da interface nova: Festa, Clã, troca de poder, Árvore de Habilidades, bússola e TODOS os botões. Servidor e cliente REAIS no simulador.
SIM.tough = false
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then
		ok += 1
		print("  OK    " .. name)
	else
		bad += 1
		print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or ""))
	end
end
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local LevelConfig, GameConfig, HudArte = require(RS.Modules.LevelConfig), require(RS.Modules.GameConfig), require(RS.Modules.HudArte)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM, Duelo = require(SSS.Core.DataManager), require(SSS.Combat.Duelo)
local R = RS.Remotes
local function party(who, ...) R.PartyRequest.OnServerEvent:Fire(who, ...) end
local function clan(who, ...) R.ClanRequest.OnServerEvent:Fire(who, ...) SIM.run(0.2) end
local a, b, c, d, e = SIM.addPlayer("Ana", 1), SIM.addPlayer("Beto", 2), SIM.addPlayer("Caio", 3), SIM.addPlayer("Duda", 4), SIM.addPlayer("Eli", 5)
for _, p in ipairs({ a, b, c, d, e }) do p.DisplayName = p.Name end
SIM.run(2)
local function near()
	for i, p in ipairs({ a, b, c, d, e }) do SIM.teleport(p, Vector3.new(i * 4, 500, 9000)) end
	SIM.run(0.2)
end
near()
print("== festa")
party(b, "Accept", 1)
check(b:GetAttribute("Party") == nil, "não dá para entrar sem convite")
party(a, "Invite", 2) party(a, "Invite", 1) party(a, "Invite", 999) party(a, "Invite", "2") party(a, "Invite", 0 / 0)
check(#SIM.messages(b, "PartyRequest") == 1, "o convite chega uma vez", #SIM.messages(b, "PartyRequest"))
party(b, "Accept", 1)
check(a:GetAttribute("Party") ~= nil and a:GetAttribute("Party") == b:GetAttribute("Party") and a:GetAttribute("PartyLeader") == true and b:GetAttribute("PartyLeader") == false, "aceitar junta os dois, com líder")
party(b, "Invite", 3)
party(c, "Accept", 2)
check(c:GetAttribute("Party") == nil, "quem não é líder não convida")
SIM.run(1)
party(a, "Invite", 3) party(c, "Accept", 1) SIM.run(1)
party(a, "Invite", 4) party(d, "Accept", 1) SIM.run(1)
party(a, "Invite", 5) party(e, "Accept", 1)
check(d:GetAttribute("Party") ~= nil and e:GetAttribute("Party") == nil, "cabem só quatro")
for _, p in ipairs({ a, b, e }) do p:SetAttribute("PvP", true) end
local seen, at = {}, Vector3.new(8, 500, 9000)
for _, other in ipairs(Duelo.each(a, at, function() return true end)) do seen[other] = true end
check(seen[e] and not seen[b], "companheiro de festa não vira alvo do PvP")
local xpB, xpE = DM.get(b).XP, DM.get(e).XP
DM.addKill(a, "Bandido") SIM.run(0.2)
check(DM.get(b).XP > xpB and DM.get(e).XP == xpE, "o XP é dividido só com a festa", DM.get(b).XP - xpB)
SIM.teleport(b, Vector3.new(5000, 500, 0)) SIM.run(0.2)
xpB = DM.get(b).XP
DM.addKill(a, "Bandido") SIM.run(0.2)
check(DM.get(b).XP == xpB, "longe não ganha XP")
near()
party(b, "Kick", 3)
check(c:GetAttribute("Party") ~= nil, "só o líder tira alguém")
party(a, "Kick", 3)
check(c:GetAttribute("Party") == nil, "o líder tira")
party(a, "Leave")
check(a:GetAttribute("Party") == nil and b:GetAttribute("PartyLeader") == true, "o líder sai e o próximo assume")
party(b, "Leave")
check(d:GetAttribute("Party") == nil, "sozinho a festa acaba")
SIM.run(9)
party(a, "Invite", 2) SIM.run(31) party(b, "Accept", 1)
check(b:GetAttribute("Party") == nil, "convite velho não vale")
print("== clã")
local before = DM.get(a).Yen
clan(a, "Create", "Lua de Prata", "LUA")
check(a:GetAttribute("ClanId") == nil and DM.get(a).Yen == before, "sem Ienes não funda")
DM.addYen(a, 20000) DM.addYen(c, 20000)
before = DM.get(a).Yen
for _, junk in ipairs({ { "ab", "LUA" }, { "Lua <b>", "LUA" }, { "Lua de Prata", "L" }, { "Lua de Prata", "LÇA" }, { 5, 6 }, { "palavrao", "LUA" }, { string.rep("a", 500), "LUA" } }) do
	clan(a, "Create", junk[1], junk[2]) SIM.run(0.6)
end
check(a:GetAttribute("ClanId") == nil and DM.get(a).Yen == before, "nomes ruins são recusados sem cobrar")
clan(a, "Create", " Lua  de Prata ", "lua")
check(a:GetAttribute("ClanName") == "Lua de Prata" and a:GetAttribute("ClanTag") == "LUA" and a:GetAttribute("ClanRank") == "Líder" and DM.get(a).Yen == before - 5000, "funda, cobra uma vez e vira líder", DM.get(a).Yen - before)
check(a.Character:FindFirstChildOfClass("Humanoid").DisplayName == "[LUA] Ana", "a sigla aparece no nome", a.Character:FindFirstChildOfClass("Humanoid").DisplayName)
before = DM.get(c).Yen
clan(c, "Create", "lua de prata", "XYZ")
check(c:GetAttribute("ClanId") == nil and DM.get(c).Yen == before, "nome repetido não pode, nem trocando maiúsculas")
clan(b, "Accept", 1)
check(b:GetAttribute("ClanId") == nil, "não entra sem convite")
clan(a, "Invite", 2) clan(b, "Accept", 1)
check(b:GetAttribute("ClanTag") == "LUA" and b:GetAttribute("ClanRank") == "Membro", "convite aceito vira membro")
clan(b, "Kick", 1)
check(a:GetAttribute("ClanId") ~= nil, "membro não tira o líder")
DM.addKill(b, "Bandido")
SIM.run(61)
local id = a:GetAttribute("ClanId")
local saved = SIM.stores.AnimeLegacyClans_v1.data["clan_" .. id]
check(saved and saved.Points == 1 and saved.Members["2"] == "Beto", "pontos e membros ficam guardados", saved and saved.Points)
SIM.removePlayer(b) SIM.run(3)
clan(a, "Kick", 2) SIM.run(1)
b = SIM.addPlayer("Beto", 2) b.DisplayName = "Beto" SIM.run(3)
check(b:GetAttribute("ClanId") == nil and DM.get(b).Clan == "", "tirado enquanto estava fora: volta sem clã")
SIM.run(9)
clan(a, "Invite", 2) clan(b, "Accept", 1)
SIM.removePlayer(b) SIM.run(3)
b = SIM.addPlayer("Beto", 2) b.DisplayName = "Beto" SIM.run(3)
check(b:GetAttribute("ClanTag") == "LUA", "saiu e voltou: continua no clã")
clan(a, "Leave") SIM.run(0.5)
check(a:GetAttribute("ClanId") == nil and b:GetAttribute("ClanRank") == "Líder", "o líder sai e outro assume", b:GetAttribute("ClanRank"))
clan(b, "Leave") SIM.run(0.5)
clan(c, "Create", "Lua de Prata", "NOVA")
check(c:GetAttribute("ClanTag") == "NOVA", "clã vazio fecha e o nome fica livre")
print("== trocar de poder")
DM.givePower(a, "ChamaAzul")
local own = DM.get(a).EquippedPower
R.EquipPower.OnServerEvent:Fire(a, "VazioCeleste")
check(DM.get(a).EquippedPower == own, "poder que não é seu: recusado")
R.EquipPower.OnServerEvent:Fire(a, "ChamaAzul")
check(DM.get(a).EquippedPower == "ChamaAzul", "poder seu: equipa")
R.EquipPower.OnServerEvent:Fire(a, "AuraIniciante")
check(DM.get(a).EquippedPower == "ChamaAzul", "tem espera entre trocas")
SIM.run(5)
a:SetAttribute("Awakened", true)
R.EquipPower.OnServerEvent:Fire(a, "AuraIniciante")
check(DM.get(a).EquippedPower == "ChamaAzul", "não troca no meio do Despertar")
a:SetAttribute("Awakened", false)
print("== árvore")
for _, stat in ipairs(LevelConfig.Stats) do
	local good, last = true, 0
	for _, node in ipairs(LevelConfig.Tree[stat.Id]) do
		good = good and node.At > last and node.Bonus > 0
			and math.abs(LevelConfig.value(stat, node.At) - LevelConfig.value(stat, node.At - 1) - node.Bonus - stat.Per) < 1e-6
		last = node.At
	end
	check(good, "galho " .. stat.Name .. ": cada habilidade soma o bônus na hora certa")
end
print("== artes sem desenho repetido")
local PowerConfig = require(RS.Modules.PowerConfig)
local Art = {}
for _, m in ipairs(RS.Modules.HudArt:GetChildren()) do
	for _, k in ipairs(require(m).Names or {}) do Art[k] = true end
end
print("== tela")
DM.addKi(a, 5000)
local xp = 0
for l = 1, 12 do xp += LevelConfig.need(l) end
DM.addXp(a, xp)
a:SetAttribute("IsAdmin", true)
local pg = SIM.setupClient(a, 1600, 900)
for _, n in ipairs({ "MountRequest", "CrewRequest", "CrewEffect", "BoatRequest" }) do DM.remote(n, "RemoteEvent") end
local WANTED = { ClientController = true, LevelClient = true, JanelasClient = true, TopoClient = true, MoveClient = true, QuestClient = true, SeaClient = true, BoatMenu = true, MountMenu = true, AdminClient = true }
for _, s in ipairs(GAME.client) do
	if WANTED[s.Name] then SIM.runScript(s) end
end
SIM.frames(60)
local function find(name)
	for _, g in ipairs(pg:GetChildren()) do
		local x = g:FindFirstChild(name, true)
		if x then return x end
	end
	return nil
end
-- no Roblox uma tela criada por script nasce em ZIndexBehavior.Global: peça com ZIndex menor que o da janela some atrás dela (era o "ADM preto")
local function covered(folder)
	local list = {}
	for _, g in ipairs(folder:GetChildren()) do
		if g:IsA("ScreenGui") and g.ZIndexBehavior ~= Enum.ZIndexBehavior.Sibling then
			for _, x in ipairs(g:GetDescendants()) do
				local up = x.Parent
				while x:IsA("GuiObject") and up and up ~= g do
					if up:IsA("GuiObject") and (up.ZIndex or 1) > (x.ZIndex or 1) then
						list[g.Name] = (list[g.Name] or 0) + 1
						break
					end
					up = up.Parent
				end
			end
		end
	end
	local text = {}
	for name, n in pairs(list) do table.insert(text, name .. "=" .. n) end
	table.sort(text)
	return table.concat(text, " ")
end
check(covered(pg) == "", "nenhum fundo de janela fica na frente dos próprios botões", covered(pg))
local HudWindows = require(RS.Modules.HudWindows)
local WINDOWS = { FestaButton = "FestaFrame", ClaButton = "ClaFrame", ArvoreButton = "ArvoreFrame", PersonagemButton = "PersonagemFrame", JornadaButton = "JornadaFrame", MenuButton = "MenuFrame", LojaButton = "LojaFrame", LevelButton = "ArvoreFrame", AtalhoIlhas = "IslandsFrame", AtalhoMapa = "SeaMap", AtalhoBarcos = "BoatMenu", AtalhoMontarias = "MountMenu" }
for button, frame in pairs(WINDOWS) do
	local bt, fr = find(button), find(frame)
	if check(bt ~= nil and fr ~= nil, button .. " e " .. frame .. " existem") or (bt and fr) then
		bt.Activated:Fire() SIM.frames(20)
		local open = fr.Visible
		local close = fr:FindFirstChild("Close")
		if close then close.Activated:Fire() end
		SIM.frames(20)
		check(open and close ~= nil and not fr.Visible, button .. " abre e o X fecha " .. frame)
	end
end
for _, item in ipairs({ { "IslandsButton", "IslandsFrame" }, { "MapButton", "SeaMap" }, { "BoatButton", "BoatMenu" }, { "MountButton", "MountMenu" }, { "StatsButton", "StatsWindow" }, { "GraphicsButton", "GraphicsWindow" }, { "AdminButton", "AdminPanel" } }) do
	find("MenuButton").Activated:Fire() SIM.frames(12)
	local bt = find(item[1])
	bt.Activated:Fire() SIM.frames(20)
	check(find(item[2]).Visible and not find("MenuFrame").Visible, "Menu > " .. item[1] .. " abre " .. item[2] .. " e fecha o Menu")
	HudWindows.close() SIM.frames(12)
end
local Input = game:GetService("UserInputService")
for key, frame in pairs({ K = "ArvoreFrame", L = "PersonagemFrame", N = "LojaFrame", M = "SeaMap" }) do
	Input.InputBegan:Fire({ KeyCode = Enum.KeyCode[key], UserInputType = Enum.UserInputType.Keyboard }, false) SIM.frames(20)
	check(find(frame).Visible, "tecla " .. key .. " abre " .. frame)
	HudWindows.close() SIM.frames(12)
end
-- árvore pela tela
local points = a:GetAttribute("StatPoints")
find("ArvoreButton").Activated:Fire() SIM.frames(10)
find("ArvoreFrame").Vitalidade.Node1.Activated:Fire() SIM.frames(10)
check(a:GetAttribute("StatVitalidade") == 5 and a:GetAttribute("StatPoints") == points - 5, "tocar na habilidade gasta os pontos que faltam", a:GetAttribute("StatVitalidade"))
SIM.run(1)
check(a.Character:FindFirstChildOfClass("Humanoid").MaxHealth == 150, "e a vida sobe de verdade", a.Character:FindFirstChildOfClass("Humanoid").MaxHealth)
HudWindows.close() SIM.frames(12)
-- personagem pela tela
find("PersonagemButton").Activated:Fire() SIM.frames(10)
SIM.run(5)
local rows = find("PersonagemFrame").Powers.List
check(rows.ChamaAzul.Visible and not rows.VazioCeleste.Visible, "só mostra os poderes que você tem")
rows.AuraIniciante.Equip.Activated:Fire() SIM.frames(10)
check(DM.get(a).EquippedPower == "AuraIniciante" and rows.AuraIniciante.Equip.Text == "Em uso", "Equipar troca o poder")
find("PersonagemFrame").Powers.OpenPowers.Activated:Fire() SIM.frames(12)
local pf = find("PoderesFrame")
check(pf.Visible and not find("PersonagemFrame").Visible, "Ver golpes abre a escolha de personagem")
check(pf.Skills.List.Skill1.SkillName.Text ~= "" and pf.Skills.List.Skill1.Text.Text ~= "", "mostra nome e explicação das habilidades")
local before = pf.Skills.List.Skill1.SkillName.Text
pf.Skills.Awake.Activated:Fire() SIM.frames(4)
check(pf.Skills.List.Skill1.SkillName.Text ~= before, "a aba do Despertar mostra as especiais", pf.Skills.List.Skill1.SkillName.Text)
SIM.run(5)
pf.Lista.List.VazioCeleste.Activated:Fire() SIM.frames(4)
pf.Stage.Choose.Activated:Fire() SIM.frames(8)
check(DM.get(a).EquippedPower == "AuraIniciante", "não dá para escolher um poder que não é seu")
pf.Lista.List.ChamaAzul.Activated:Fire() SIM.frames(4)
pf.Stage.Choose.Activated:Fire() SIM.frames(8)
check(DM.get(a).EquippedPower == "ChamaAzul" and pf.Stage.Choose.Text == "Em uso", "Escolher troca o personagem de luta")
local thin = {}
for _, power in ipairs(GameConfig.Powers) do
	pf.Lista.List[power.Id].Activated:Fire() SIM.frames(1)
	local n = 0
	for i = 1, 8 do n += if pf.Skills.List["Skill" .. i].Visible then 1 else 0 end
	if n < 4 or pf.Stage.About.Text == "" then table.insert(thin, power.Id) end
end
check(#thin == 0, "todos os poderes têm quatro habilidades ou mais e descrição", table.concat(thin, " "))
R.EquipPower.OnServerEvent:Fire(a, "AuraIniciante")
HudWindows.close() SIM.frames(12)
-- festa e clã pela tela
local function rowsOf(list)
	local n = 0
	for _, x in ipairs(list:GetChildren()) do n += if x:IsA("Frame") then 1 else 0 end
	return n
end
find("FestaButton").Activated:Fire() SIM.frames(20)
local people = find("FestaFrame").Others.List
check(rowsOf(people) == 4, "a festa lista os outros quatro jogadores", rowsOf(people))
people.Duda.Invite.Activated:Fire()
party(d, "Accept", 1) SIM.frames(30)
check(a:GetAttribute("PartyLeader") == true and rowsOf(people) == 3, "Convidar funciona e a lista se atualiza", rowsOf(people))
check(find("FestaHud").Member1.Visible, "a vida do companheiro aparece na tela")
find("FestaFrame").Mine.Leave.Activated:Fire() SIM.frames(30)
check(a:GetAttribute("Party") == nil and not find("FestaHud").Member1.Visible, "Sair da festa funciona")
HudWindows.close() SIM.frames(12)
SIM.run(9)
party(d, "Invite", 1) SIM.frames(20)
local badge = find("FestaButton"):FindFirstChild("Badge", true)
check(badge and badge.Visible, "convite acende o aviso no botão Festa")
find("FestaButton").Activated:Fire() SIM.frames(20)
find("FestaFrame").Mine.List.Invite4.Accept.Activated:Fire() SIM.frames(20)
check(a:GetAttribute("Party") ~= nil, "Entrar aceita o convite")
HudWindows.close() SIM.frames(12)
find("ClaButton").Activated:Fire() SIM.frames(20)
local cf = find("ClaFrame")
cf.Found.ClanName.Text, cf.Found.ClanTag.Text = "Vento Norte", "vnt"
cf.Found.Create.Activated:Fire() SIM.frames(30)
check(a:GetAttribute("ClanTag") == "VNT" and cf.Home.Visible and not cf.Found.Visible, "Fundar pela tela funciona", a:GetAttribute("ClanTag"))
check(rowsOf(cf.Home.List) == 1, "a lista mostra os membros", rowsOf(cf.Home.List))
cf.Home.Leave.Activated:Fire() SIM.frames(10)
check(a:GetAttribute("ClanTag") == "VNT", "sair do clã pede um segundo toque")
cf.Home.Leave.Activated:Fire() SIM.frames(30)
check(a:GetAttribute("ClanTag") == nil, "e no segundo sai")
HudWindows.close() SIM.frames(12)
-- barra de artes: usar, recarga, escolhida
local bar = find("BarraDePoder")
check(bar.Visible, "a barra de artes aparece")
for _, power in ipairs(GameConfig.Powers) do
	DM.givePower(a, power.Id)
	DM.equipPower(a, power.Id) SIM.frames(6)
	local names, twice, missing = {}, nil, nil
	for _, s in ipairs(if power.SemGolpes then {} else PowerConfig.Order) do
		local item = PowerConfig.slot(power.Id, s)
		local tech = power.Techniques and ((s == "X" and power.Techniques[1]) or (s == "C" and power.Techniques[2]))
		local art = HudArte.skill(if item then item.Id elseif tech then tech.Id elseif s == "V" then "Ultimate" else "Skill", power.Id)
		if names[art] then twice = art end
		if not Art[string.split(art, "@")[1]] then missing = art end
		names[art] = true
	end
	check(not twice and not missing, power.Name .. ": cinco desenhos próprios", twice or missing)
end
DM.equipPower(a, "ChamaAzul") SIM.run(6) SIM.frames(10)
bar.SlotZ.Activated:Fire() SIM.frames(12)
check(bar.SlotZ.Recarga.Visible and bar.SlotZ.Tempo.Text ~= "" and bar.SlotZ.Escolhido.Visible, "usar a arte mostra a recarga e acende a escolhida", bar.SlotZ.Tempo.Text)
SIM.frames(60 * 20, 1 / 20)
check(not bar.SlotZ.Recarga.Visible, "a recarga termina")
-- barras
local hum = a.Character:FindFirstChildOfClass("Humanoid")
hum.Health = hum.MaxHealth / 2
SIM.frames(90)
local shown = find("VidaBar"):FindFirstChild("Fill", true)
check(shown and math.abs(shown.Size.X.Scale - 0.5) < 0.03, "a barra de vida acompanha a vida", shown and shown.Size.X.Scale)
-- bússola
local cam = workspace.CurrentCamera
local pos = a.Character.HumanoidRootPart.Position
local function face(dir) cam.CFrame = CFrame.lookAt(pos, pos + dir) SIM.frames(3) return find("Angle").Text end
check(face(Vector3.new(0, 0, -1)) == "0°" and face(Vector3.new(1, 0, 0)) == "90°" and face(Vector3.new(0, 0, 1)) == "180°" and face(Vector3.new(-1, 0, 0)) == "270°", "a bússola aponta certo")
face(Vector3.new(0, 0, -1))
check(math.abs(find("Mark0").Position.X.Offset - find("Bussola").Size.X.Offset / 2) < 1, "olhando para o norte, o N fica no meio")
a:SetAttribute("QuestId", require(RS.Modules.QuestConfig).Npcs[1].Quests[1].Id)
SIM.frames(60)
check(find("Alvo").Visible, "o alvo da missão aparece na bússola")
check(find("Online").Text.Text == "5 ONLINE", "mostra quantos estão online", find("Online").Text.Text)
-- nada encostado em nada, em quatro telas
local function rect(g, view, inset)
	local p, z, an = g.Position, g.Size, g.AnchorPoint or Vector2.new(0, 0)
	local sc = g:FindFirstChildOfClass("UIScale")
	local k = sc and sc.Scale or 1
	local w, h = (z.X.Scale * view.X + z.X.Offset) * k, (z.Y.Scale * (view.Y - inset) + z.Y.Offset) * k
	return { x = p.X.Scale * view.X + p.X.Offset - an.X * w, y = inset + p.Y.Scale * (view.Y - inset) + p.Y.Offset - an.Y * h, w = w, h = h }
end
for _, v in ipairs({ { 1920, 1080 }, { 1600, 900 }, { 1280, 720 }, { 1024, 600 } }) do
	game:GetService("GuiService").TopbarInset = { Min = Vector2.new(116, 0), Max = Vector2.new(v[1] - 12, 58), Width = v[1] - 128, Height = 58 }
	cam.ViewportSize = Vector2.new(v[1], v[2])
	cam:GetPropertyChangedSignal("ViewportSize"):Fire()
	SIM.frames(5)
	local view, boxes, clash = cam.ViewportSize, {}, nil
	for _, n in ipairs({ "CantoDoJogador", "Hotbar", "FestaHud", "Bussola", "Online", "Lugar", "AtalhoIlhas", "AtalhoMapa", "AtalhoBarcos", "AtalhoMontarias", "Tracker" }) do
		local g = find(n)
		if g and g.Visible then
			boxes[n] = rect(g, view, if g.Parent.Name == "TopoHUD" then 0 else 36)
		end
	end
	for n, r in pairs(boxes) do
		if r.x < -1 or r.y < -1 or r.x + r.w > view.X + 1 or r.y + r.h > view.Y + 1 then clash = n .. " fora da tela" end
		for m, q in pairs(boxes) do
			if n < m and r.x < q.x + q.w and q.x < r.x + r.w and r.y < q.y + q.h and q.y < r.y + r.h then clash = n .. " x " .. m end
		end
	end
	check(not clash, v[1] .. "x" .. v[2] .. ": nada sobreposto nem fora da tela", clash)
end
-- celular e tablet: a mesma conta, num cliente novo
for _, v in ipairs({ { 844, 390, 48 }, { 1024, 768, 58 }, { 667, 375, 48 } }) do
	pg:Destroy()
	Input.TouchEnabled, Input.KeyboardEnabled, Input.MouseEnabled = true, false, false
	pg = SIM.setupClient(e, v[1], v[2])
	for _, s in ipairs(GAME.client) do
		if s.Name == "ClientController" or s.Name == "LevelClient" or s.Name == "JanelasClient" or s.Name == "TopoClient" or s.Name == "MoveClient" then SIM.runScript(s) end
	end
	SIM.frames(60)
	local view, boxes, clash = Vector2.new(v[1], v[2]), {}, nil
	for _, n in ipairs({ "StatusBars", "GavetaButton", "FestaHud", "Bussola", "Online", "AtalhoIlhas", "AtalhoMapa", "AtalhoBarcos", "AtalhoMontarias", "Hotbar", "CombatFrame" }) do
		local g = find(n)
		if g and g.Visible then
			local r = rect(g, view, if g.Parent.Name == "TopoHUD" then 0 else 36)
			if n == "StatusBars" then
				local corner = rect(g.Parent, view, 36)
				local k = g.Parent:FindFirstChildOfClass("UIScale").Scale
				r = { x = corner.x, y = corner.y, w = g.Size.X.Offset * k, h = g.Size.Y.Offset * k }
			end
			boxes[n] = r
		end
	end
	for n, r in pairs(boxes) do
		for m, q in pairs(boxes) do
			if n < m and not (n == "CombatFrame" or n == "Hotbar") and r.x < q.x + q.w - 1 and q.x < r.x + r.w - 1 and r.y < q.y + q.h - 1 and q.y < r.y + r.h - 1 and not (m == "Hotbar" or m == "CombatFrame") then clash = n .. " x " .. m end
		end
	end
	check(not clash, "toque " .. v[1] .. "x" .. v[2] .. ": nada sobreposto em cima", clash)
	local drawer = find("GavetaButton")
	drawer.Activated:Fire() SIM.frames(30)
	find("LojaButton").Activated:Fire() SIM.frames(20)
	check(find("LojaFrame").Visible, "toque: a gaveta abre e o botão Loja funciona")
	HudWindows.close() SIM.frames(12)
end
print(string.format("RESULTADO HUD: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, x in ipairs(SIM.errors) do print("ERRO " .. tostring(x)) end
