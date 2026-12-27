-- Prévia da INTERFACE sem o Roblox Studio: servidor e cliente REAIS no simulador; cada janela é aberta pelo próprio botão dela.
-- PART = pc | hd | tablet | celular. Usado por tools/preview/hud.py
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local LevelConfig = require(RS.Modules.LevelConfig)
local VIEW = { pc = { 1600, 900 }, hd = { 1280, 720 }, tablet = { 1024, 768 }, celular = { 844, 390 } }
local VW, VH = VIEW[PART][1], VIEW[PART][2]
local TOUCH = PART == "tablet" or PART == "celular"
local Input = game:GetService("UserInputService")
Input.TouchEnabled, Input.KeyboardEnabled, Input.MouseEnabled = TOUCH, not TOUCH, not TOUCH
SIM.tough = false
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local lp = SIM.addPlayer("Kaito", 1)
local mates = { SIM.addPlayer("Yuna", 2), SIM.addPlayer("Nilo", 3), SIM.addPlayer("Rin", 4) }
SIM.run(1)
for i, p in ipairs({ lp, table.unpack(mates) }) do
	p.DisplayName = p.Name
	DM.addKi(p, 48_300 * i)
	DM.addYen(p, 62_750)
	local xp = 0
	for l = 1, 24 + i * 3 do
		xp += LevelConfig.need(l)
	end
	DM.addXp(p, xp + 40)
end
local d = DM.get(lp)
d.Rebirths = 2
for _, id in ipairs({ "ChamaAzul", "RelampagoRoxo", "VazioCeleste" }) do
	DM.givePower(lp, id)
end
DM.equipPower(lp, "LanternaFesta")
DM.unlockIsland(lp, "Floresta")
lp.CharacterAdded:Fire(lp.Character)
SIM.run(0.5)
local pg = SIM.setupClient(lp, VW, VH)
local function frames(n)
	SIM.frames(n)
end
local Remotes = RS.Remotes
for _, n in ipairs({ "MountRequest", "CrewRequest", "CrewEffect", "BoatRequest" }) do
	DM.remote(n, "RemoteEvent")
end
local WANTED = { ClientController = true, LevelClient = true, JanelasClient = true, TopoClient = true, MoveClient = true, QuestClient = true, SeaClient = true, BoatMenu = true, MountMenu = true, AdminClient = true, DesfechoClient = true }
lp:SetAttribute("IsAdmin", true)
for _, s in ipairs(GAME.client) do
	if WANTED[s.Name] then
		SIM.runScript(s)
	end
end
frames(60)
--#LAYOUT
local HudWindows = require(RS.Modules.HudWindows)
local tag = "hud" .. PART .. "_"
local function shot(name)
	snapshot(tag .. name)
end
local function window(id, name)
	HudWindows.toggle(id)
	frames(30)
	shot(name)
	HudWindows.close()
	frames(20)
end
workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(0, 20, 0), Vector3.new(-40, 18, -90))
shot("01_tela")
for i, n in ipairs({ 4, 21, 26, 0 }) do
	local stat = LevelConfig.Stats[i]
	if n > 0 then
		Remotes.AssignStat.OnServerEvent:Fire(lp, stat.Id, n)
	end
end
SIM.run(1)
window("Festa", "02_festa_vazia")
window("Clã", "03_cla_fundar")
for i, id in ipairs({ "ArcoVoltaico", "GuerraIndigo", "MolaRubra" }) do -- os desenhos coloridos dos golpes de cada lutador
	lp:SetAttribute("EquippedPower", id)
	frames(90)
	shot("0" .. i .. "b_golpes_" .. id)
end
if HUD_SO_GOLPES then
	return
end
-- festa de três e missão ativa
Remotes.PartyRequest.OnServerEvent:Fire(lp, "Invite", 2)
Remotes.PartyRequest.OnServerEvent:Fire(mates[1], "Accept", 1)
Remotes.PartyRequest.OnServerEvent:Fire(lp, "Invite", 3)
Remotes.PartyRequest.OnServerEvent:Fire(mates[2], "Accept", 1)
Remotes.ClanRequest.OnServerEvent:Fire(lp, "Create", "Lua de Prata", "LUA")
SIM.run(1)
local quest
for _, npc in ipairs(require(RS.Modules.QuestConfig).Npcs) do
	quest = quest or npc.Quests[1]
end
lp:SetAttribute("QuestId", quest.Id)
lp:SetAttribute("QuestCount", 3)
frames(60)
if PART == "pc" then -- o boneco, para o retrato da janela Personagem (no Roblox é o avatar de quem joga)
	local me = SIM.makeR15(1)
	local LOOK = { UpperTorso = { 38, 42, 58 }, LowerTorso = { 30, 32, 44 }, UpperArm = { 38, 42, 58 }, UpperLeg = { 30, 32, 44 }, LowerLeg = { 30, 32, 44 }, Foot = { 20, 20, 26 } }
	local all, cfs = __MOCK_SOLVE(me)
	local list, base = {}, cfs[me:FindFirstChild("HumanoidRootPart")]
	local function put(shape, z, cf, c)
		local o = {}
		for i, v in ipairs(cf.r) do o[i] = string.format("%.4f", v) end
		table.insert(list, string.format('{"s":"%s","z":[%.3f,%.3f,%.3f],"p":[%.3f,%.3f,%.3f],"r":[%s],"c":[%d,%d,%d],"m":"SmoothPlastic","t":0}', shape, z.X, z.Y, z.Z, cf.p.X, cf.p.Y, cf.p.Z, table.concat(o, ","), c[1], c[2], c[3]))
	end
	for _, d in ipairs(all) do
		if d.Name ~= "HumanoidRootPart" and cfs[d] then
			local color = LOOK[d.Name] or LOOK[(d.Name:gsub("^Left", ""):gsub("^Right", ""))] or { 234, 188, 152 }
			local cf = base:ToObjectSpace(cfs[d])
			put(if d.Name == "Head" then "Head" else "Rounded", d.Size, cf, color)
			if d.Name == "Head" then
				for _, x in ipairs({ -0.2, 0.2 }) do put("Ellipsoid", Vector3.new(0.15, 0.3, 0.1), cf * CFrame.new(x, 0.06, -d.Size.Z / 2), { 24, 24, 32 }) end
			end
		end
	end
	print('SCENE hud_jogador {"cam":{"p":[2.6,0.9,-11.6],"l":[0,-0.1,0],"f":30},"player":{"p":[0,900,0],"aura":[255,255,255],"awake":false,"hide":true},"parts":[' .. table.concat(list, ",") .. '],"boards":[],"fx":[],"vfx":[],"moods":[]}')
end
-- luta: usa artes para mostrar a recarga
local bar = pg.MainHUD:FindFirstChild("BarraDePoder", true)
for _, b in ipairs(bar and bar:GetChildren() or {}) do
	if b:IsA("TextButton") and (b.Name == "SlotX" or b.Name == "SlotC" or b.Name == "SlotF") then
		b.Activated:Fire()
	end
end
lp.Character:FindFirstChildOfClass("Humanoid").Health *= 0.62
frames(90)
shot("04_luta")
for _, w in ipairs({ { "Menu", "05_menu" }, { "Ilhas", "06_ilhas" }, { "Loja", "07_loja" }, { "Festa", "08_festa" }, { "Clã", "09_cla" }, { "Habilidades", "10_arvore" }, { "Personagem", "11_personagem" }, { "Poderes", "21_poderes" }, { "Jornada", "19_jornada" }, { "Atributos", "12_atributos" }, { "Ajustes", "13_graficos" }, { "Mapa", "14_mapa" }, { "Barcos", "15_barcos" }, { "Montarias", "16_montarias" }, { "ADM", "17_adm" } }) do
	if HudWindows.has(w[1]) then
		window(w[1], w[2])
	else
		print("ERRO janela sem registro: " .. w[1])
	end
end
for _, p in ipairs(workspace:FindFirstChild("QuestNpcs") and workspace.QuestNpcs:GetDescendants() or {}) do
	if p.Name == "Talk" then
		SIM.teleport(lp, p.Parent.Position + Vector3.new(0, 0, 4))
		p.Triggered:Fire(lp)
		frames(30)
		shot("18_missao")
		break
	end
end
HudWindows.close()
frames(20)
Remotes.PowerEffect:FireClient(lp, lp, "", "Victory", Vector3.zero, { Name = "Boss Imperador", Yen = 48200, Ki = 125000 })
frames(130)
shot("20_vitoria")
frames(260)
lp.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
frames(80)
shot("21_derrota")
for _, e in ipairs(SIM.errors) do
	print("ERRO " .. tostring(e))
end
