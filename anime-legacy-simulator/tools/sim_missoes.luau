-- Testes das missões: NPC em cada ilha, pedidos do cliente conferidos no servidor, contagem, prêmio, salvamento e a tela.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_missoes.luau
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
local GameConfig, QuestConfig = require(RS.Modules.GameConfig), require(RS.Modules.QuestConfig)
local SeaConfig, MapConfig = require(RS.Modules.SeaConfig), require(RS.Modules.MapConfig)

print("CONFIGURAÇÃO")
local places, wrong = {}, {}
local faces, styles, outfits, twins = {}, {}, {}, {}
for _, npc in ipairs(QuestConfig.Npcs) do
	places[npc.Place] = npc
	local skin = npc.Skin
	local outfit = (skin.Items.Shirt or 0) .. "/" .. skin.Items.Pants
	if faces[skin.Items.Head] or styles[skin.IdleAnimation] or outfits[outfit] or not (skin.LookAnimation and skin.Greet and skin.Build) then
		table.insert(twins, npc.Id)
	end
	faces[skin.Items.Head], styles[skin.IdleAnimation], outfits[outfit] = true, true, true
	for _, quest in ipairs(npc.Quests) do
		if not GameConfig.getEnemy(quest.Enemy) or quest.Count < 1 then
			table.insert(wrong, quest.Id)
		end
	end
end
check(#wrong == 0, "todos os alvos das missões existem", table.concat(wrong, " "))
check(#twins == 0, "cada personagem tem rosto, roupa e jeito de ficar parado só dele", table.concat(twins, " "))
local missing = {}
for _, list in ipairs({ GameConfig.Islands, SeaConfig.Isles, MapConfig.Maps }) do
	for _, place in ipairs(list) do
		if not places[place.Id] then
			table.insert(missing, place.Id)
		end
	end
end
check(#missing == 0, "toda ilha e a cidade têm quem dê missão", #missing == 0 and #QuestConfig.Npcs .. " NPCs" or table.concat(missing, " "))

print("NO MAPA")
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(3)
local DM = require(SSS.Core.DataManager)
local folder = workspace.QuestNpcs
local good, notes = 0, {}
for _, npc in ipairs(QuestConfig.Npcs) do
	local m = folder:FindFirstChild(npc.Id)
	local root = m and m:FindFirstChild("HumanoidRootPart")
	if root and root.Anchored and root:FindFirstChild("Talk") and folder:FindFirstChild(npc.Id .. "Mural") then
		good += 1
	else
		table.insert(notes, npc.Id)
	end
end
check(good == #QuestConfig.Npcs, "todos os NPCs de pé, fixos, com botão de conversa e mural", good .. " " .. table.concat(notes, " "))
local SeaTerrain = require(RS.Modules.SeaTerrain)
local low, steep = {}, {}
for _, isle in ipairs(SeaConfig.Isles) do
	local p = folder[places[isle.Id].Id].HumanoidRootPart.Position
	local g = SeaTerrain.ground(isle, p.X - isle.Center.X, p.Z - isle.Center.Z)
	if g < SeaConfig.Water + 4 or math.abs(p.Y - g - 3) > 0.6 then
		table.insert(low, isle.Id)
	end
	for _, o in ipairs({ { 7, 0 }, { -7, 0 }, { 0, 7 }, { 0, -7 } }) do
		if math.abs(SeaTerrain.ground(isle, p.X - isle.Center.X + o[1], p.Z - isle.Center.Z + o[2]) - g) > 1 then
			table.insert(steep, isle.Id)
		end
	end
end
check(#low == 0, "nas ilhas do mar eles pisam no chão, em lugar seco", table.concat(low, " "))
check(#steep == 0, "o chão em volta é plano", table.concat(steep, " "))
local clash = {}
for _, npc in ipairs(QuestConfig.Npcs) do
	local p = folder[npc.Id].HumanoidRootPart.Position
	for _, home in ipairs({ workspace.Islands, workspace.Maps }) do
		for _, x in ipairs(home:GetDescendants()) do
			if x:IsA("BasePart") and x.CanCollide and x.Name ~= "Ground" and (x.Position - p).Magnitude < 40 then
				local q = x.CFrame:PointToObjectSpace(p)
				if math.abs(q.X) < x.Size.X / 2 + 0.8 and math.abs(q.Y) < x.Size.Y / 2 + 1 and math.abs(q.Z) < x.Size.Z / 2 + 0.8 then
					table.insert(clash, npc.Id .. "/" .. x.Name)
				end
			end
		end
	end
end
check(#clash == 0, "ninguém dentro de casa, pedra ou árvore", table.concat(clash, " "))

local function sole(m)
	local low = 1e9
	for _, name in ipairs({ "LeftFoot", "RightFoot" }) do
		low = math.min(low, m[name].Position.Y - m[name].Size.Y / 2)
	end
	return low
end
do -- chão que só fica pronto depois, mais alto ou mais baixo que o previsto
	local before, mural = {}, folder.TomoMural.BoardPost.Position.Y
	for _, npc in ipairs(QuestConfig.Npcs) do
		before[npc.Id] = sole(folder[npc.Id])
	end
	for i, npc in ipairs(QuestConfig.Npcs) do
		local at = folder[npc.Id].HumanoidRootPart.Position
		table.insert(SIM.groundPlanes, { y = before[npc.Id] + (if i % 2 == 0 then 1.7 else -1.2), center = at, radius = 12 })
	end
	SIM.run(5)
	local off = {}
	for i, npc in ipairs(QuestConfig.Npcs) do
		if math.abs(sole(folder[npc.Id]) - SIM.groundPlanes[#SIM.groundPlanes - #QuestConfig.Npcs + i].y) > 0.05 then
			table.insert(off, npc.Id)
		end
	end
	check(#off == 0, "a sola do pé encosta no chão de verdade, nem enterrada nem flutuando", table.concat(off, " "))
	check(math.abs(folder.TomoMural.BoardPost.Position.Y - mural + 1.2) < 0.05, "o mural acompanha o chão")
end

print("PEDIDOS")
local p = SIM.addPlayer("Heroi", 7)
SIM.run(1)
local remote = RS.Remotes.QuestRequest
local function ask(...)
	remote.OnServerEvent:Fire(p, ...)
	SIM.run(QuestConfig.Cooldown + 0.1)
end
local d = DM.get(p)
SIM.teleport(p, Vector3.new(0, 3, 0))
ask("Accept", "Vila1")
check(d.QuestId == "", "longe do NPC não aceita")
local function near(id)
	SIM.teleport(p, folder[id].HumanoidRootPart.Position + Vector3.new(4, 0, 3))
end
near("Kaede")
ask("Accept", "Floresta1")
check(d.QuestId == "", "ilha bloqueada não dá missão")
near("Tomo")
SIM.run(1)
local waved, looking = false, 0
for _, t in ipairs(SIM.tracks) do
	if t.humanoid == folder.Tomo.Humanoid and t.id == "rbxassetid://" .. QuestConfig.npc("Tomo").Skin.Greet and t.IsPlaying then
		waved = true
	end
	if t.humanoid.Parent and t.humanoid.Parent.Parent == folder and t.IsPlaying then
		looking += 1
	end
end
check(waved and looking >= #QuestConfig.Npcs, "todos animados, e Tomo cumprimenta quem chega", looking .. " animações")
for _, trash in ipairs({ 5, {}, "NaoExiste", "Floresta1", 0 / 0 }) do
	ask("Accept", trash)
end
ask("Accept")
ask(nil, "Vila1")
ask({}, "Vila1")
check(d.QuestId == "" and #SIM.errors == 0, "pedidos inválidos são ignorados sem erro", SIM.errors[1])
ask("Accept", "Vila1")
check(d.QuestId == "Vila1" and p:GetAttribute("QuestId") == "Vila1", "perto do NPC a missão começa")
ask("Accept", "Vila2")
check(d.QuestId == "Vila1", "só uma missão por vez")
ask("Finish", "Vila1")
ask("Complete", "Vila1")
check(d.QuestId == "Vila1" and d.QuestCount == 0, "o cliente não consegue completar sozinho")

print("CONTAGEM E PRÊMIO")
local quest = QuestConfig.get("Vila1")
DM.addKill(p, "NinjaRenegado")
SIM.run(0.1)
check(d.QuestCount == 0, "inimigo errado não conta")
DM.addKi(p, 1e5) -- forte o bastante para derrubar bandidos com um golpe
local yen0, kills = d.Yen, 0
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if kills < quest.Count and m:GetAttribute("EnemyId") == "Bandido" and m:GetAttribute("Alive") then
		SIM.teleport(p, m.HumanoidRootPart.Position + Vector3.new(4, 0, 0))
		for _ = 1, 4 do
			if m:GetAttribute("Alive") then
				RS.Remotes.AttackRequest.OnServerEvent:Fire(p, m, Vector3.new(-1, 0, 0))
				SIM.run(0.7)
			end
		end
		if not m:GetAttribute("Alive") or not m.Parent then
			kills += 1
		end
		if kills == 2 and d.QuestId == "Vila1" then
			check(d.QuestCount >= 2, "cada bandido derrotado de verdade soma", d.QuestCount)
		end
	end
end
SIM.run(0.2)
local yen, ki = QuestConfig.reward(quest, true)
check(d.QuestId == "" and d.QuestsDone.Vila1 == true, "ao derrotar todos a missão termina", kills .. " bandidos")
check(d.Yen - yen0 >= yen and d.Yen - yen0 < yen + 25 * (kills + 6), "prêmio pago uma vez só, em dobro na primeira", d.Yen - yen0)
check(select(1, QuestConfig.reward(quest, false)) * 2 <= yen + 1 and ki > 0, "nas próximas vezes o prêmio é o normal")
near("Tomo")
ask("Accept", "Vila2")
remote.OnServerEvent:Fire(p, "Cancel")
remote.OnServerEvent:Fire(p, "Accept", "Vila2") -- rápido demais
SIM.run(0.1)
check(d.QuestId == "", "cancelar funciona e pedidos seguidos são barrados")
SIM.run(1)
ask("Accept", "Vila2")
DM.addKill(p, "Bandido")
SIM.run(0.2)
check(DM.save(p) == true, "salva")
SIM.removePlayer(p)
SIM.run(1)
local p2 = SIM.addPlayer("Heroi", 7)
SIM.run(1)
local d2 = DM.get(p2)
check(d2.QuestId == "Vila2" and d2.QuestCount == 1 and d2.QuestsDone.Vila1 == true, "missão, contagem e completadas voltam ao entrar de novo", d2.QuestId .. " " .. d2.QuestCount)

print("TELA")
local pg = SIM.setupClient(p2, 1600, 900)
DM.remote("BoatRequest", "RemoteEvent")
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "QuestClient" then
		SIM.runScript(s)
	end
end
SIM.frames(40)
local hud = pg:FindFirstChild("QuestHUD")
check(hud.Tracker.Visible and string.find(hud.Tracker.Goal.Text, "1/15", 1, true) ~= nil, "quadrinho da missão ativa", hud.Tracker.Goal.Text)
local tomo = folder.Tomo.HumanoidRootPart
SIM.teleport(p2, tomo.Position + Vector3.new(3, 0, 3))
tomo.Talk.Triggered:Fire(p2)
SIM.frames(5)
check(hud.QuestPanel.Visible and hud.QuestPanel.Title.Text == "Tomo", "conversa abre")
check(hud.QuestPanel.Quest2.Ask.Text == "Cancelar" and hud.QuestPanel.Quest1.Ask.Text == "Ocupado", "botões mostram a missão ativa")
SIM.run(1)
hud.QuestPanel.Quest2.Ask.Activated:Fire()
SIM.frames(30)
SIM.run(0.6)
check(d2.QuestId == "" and not hud.Tracker.Visible, "cancelar pela tela esconde o quadrinho", d2.QuestId)
hud.QuestPanel.Quest1.Ask.Activated:Fire()
SIM.frames(30)
SIM.run(0.6)
check(d2.QuestId == "Vila1" and not hud.QuestPanel.Visible and hud.Tracker.Visible, "aceitar pela tela", d2.QuestId)
tomo.Talk.Triggered:Fire(p2)
SIM.frames(5)
SIM.teleport(p2, tomo.Position + Vector3.new(60, 0, 0))
SIM.frames(60)
check(not hud.QuestPanel.Visible, "afastou, a conversa fecha")
print(string.format("\nRESULTADO MISSOES: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
if bad > 0 or #SIM.errors > 0 then
	error("testes de missão falharam")
end
