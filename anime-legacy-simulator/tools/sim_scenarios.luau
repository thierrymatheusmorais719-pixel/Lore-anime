-- Cenários do simulador: o servidor REAL (src/ServerScriptService) e o cliente REAL (ClientController)
-- rodando com relógio virtual. Cada check imprime OK/FALHA; o processo termina com erro se algo falhar.

local passed, failed = 0, 0
local function check(cond, label, extra)
	if cond then
		passed += 1
		print("  OK    " .. label)
	else
		failed += 1
		print("  FALHA " .. label .. (extra and ("  (" .. tostring(extra) .. ")") or ""))
	end
end
local function section(name)
	print("\n== " .. name)
end
local function near(a, b, tol)
	return math.abs(a - b) <= (tol or 1e-6)
end

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)

for _, s in ipairs(GAME.server) do
	SIM.runScript(s)
end
SIM.run(2)
local DM = require(SSS.DataManager)
local Remotes = RS.Remotes
local function fire(name, p, ...)
	Remotes[name].OnServerEvent:Fire(p, ...)
end
local function invoke(name, p, ...)
	return Remotes[name].OnServerInvoke(p, ...)
end
local function enemiesOf(id)
	local out = {}
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == id and m:GetAttribute("Alive") then
			table.insert(out, m)
		end
	end
	return out
end
local function root(p)
	return p.Character.HumanoidRootPart
end

section("Inicialização")
check(#SIM.errors == 0, "servidor sobe sem erros", SIM.errors[1])
check(#workspace.Islands:GetChildren() == #GameConfig.Islands, "MapBuilder criou as " .. #GameConfig.Islands .. " ilhas")
check(#workspace.Enemies:GetChildren() == 23, "23 inimigos nasceram nos EnemySpawns", #workspace.Enemies:GetChildren())
for _, island in ipairs(workspace.Islands:GetChildren()) do
	check(island:FindFirstChild("Spawn") ~= nil, "ilha " .. island.Name .. " tem Spawn")
end

section("Entrada do jogador e dados")
local p = SIM.addPlayer("Jogador", 101)
SIM.run(1)
local d = DM.get(p)
check(d ~= nil and p:GetAttribute("DataLoaded") == true, "perfil carregado")
check(p:GetAttribute("Ki") == 0 and p:GetAttribute("Yen") == 0 and p:GetAttribute("EquippedPower") == GameConfig.DefaultPowerId, "valores iniciais")
check(p:FindFirstChild("leaderstats") and p.leaderstats:FindFirstChild("Ki") ~= nil, "leaderstats criado")
check(p:GetAttribute("CurrentIsland") == "Vila", "começa na Vila")

section("Treino (anti-autoclicker)")
for _ = 1, 20 do
	fire("TrainRequest", p)
end
check(d.Ki == 1, "20 cliques no mesmo instante rendem só 1 treino", d.Ki)
for _ = 1, 10 do
	SIM.run(GameConfig.Training.TrainCooldown + 0.01)
	fire("TrainRequest", p)
end
check(d.Ki == 11, "10 cliques espaçados pelo cooldown rendem 10", d.Ki)
check(p:GetAttribute("Ki") == 11 and p.leaderstats.Ki.Value == "11", "atributo e leaderstats atualizados")
fire("SetAutoTrain", p, "sim")
fire("SetAutoTrain", p, 1)
check(p:GetAttribute("AutoTrain") ~= true, "SetAutoTrain recusa valor que não é booleano")
fire("SetAutoTrain", p, true)
local before = d.Ki
SIM.run(10.05)
local gained = d.Ki - before
check(near(gained, 10 * GameConfig.Training.AutoTrainEfficiency, 0.6), "Auto-Treino: ~0,5 Ki/s em 10 s", gained)
fire("SetAutoTrain", p, false)

section("Golpe validado no servidor")
local bandit = enemiesOf("Bandido")[1]
local state0 = bandit.HealthGui
local function hp(m)
	-- a vida real fica no servidor; lemos pelo texto da barra (o único reflexo público)
	local bar = m.HealthGui:GetChildren()[2]
	for _, c in ipairs(bar:GetChildren()) do
		if c.ClassName == "TextLabel" then
			return c.Text
		end
	end
	return nil
end
SIM.clearMessages(p)
fire("AttackRequest", p, bandit) -- longe (Spawn da Vila fica a ~60 studs)
check(#SIM.messages(p, "DamageIndicator") == 0, "golpe de longe é ignorado")
SIM.teleport(p, bandit.HumanoidRootPart.Position + Vector3.new(4, 0, 0))
SIM.run(0.5)
for _ = 1, 15 do
	fire("AttackRequest", p, bandit)
end
local dmgMsgs = SIM.messages(p, "DamageIndicator")
local expected = math.floor(GameConfig.Combat.BaseDamage + d.Ki * GameConfig.Combat.KiToDamage)
check(#dmgMsgs == 1, "15 golpes no mesmo instante: só 1 vale", #dmgMsgs)
check(dmgMsgs[1] and dmgMsgs[1][2] == expected, "dano = (10 + Ki x 0,1) x multiplicadores", dmgMsgs[1] and dmgMsgs[1][2])
check(state0 ~= nil, "inimigo tem barra de vida")
-- alvos falsos
SIM.clearMessages(p)
fire("AttackRequest", p, "Bandido")
fire("AttackRequest", p, p.Character)
fire("AttackRequest", p, workspace.Islands.Vila)
fire("AttackRequest", p, nil)
SIM.run(1)
check(#SIM.messages(p, "DamageIndicator") == 0 and #SIM.errors == 0, "alvos falsos (texto, personagem, ilha, nil) são ignorados sem erro")

section("Derrota, recompensa e renascimento")
local yen0 = d.Yen
local kills0 = d.TotalKills
local guard = 0
while bandit:GetAttribute("Alive") and guard < 200 do
	SIM.teleport(p, bandit.HumanoidRootPart.Position + Vector3.new(4, 0, 0))
	fire("AttackRequest", p, bandit)
	SIM.run(GameConfig.Combat.AttackCooldown + 0.01)
	guard += 1
end
check(not bandit:GetAttribute("Alive"), "Bandido derrotado com golpes", guard)
check(d.Yen - yen0 == 25 and d.TotalKills == kills0 + 1, "recompensa: +25 Ienes e +1 abate", d.Yen - yen0)
local notes = SIM.messages(p, "Notify")
check(#notes > 0 and string.find(notes[#notes][1], "Bandido") ~= nil, "aviso de inimigo derrotado enviado")
SIM.run(1.5)
check(bandit.Parent == nil, "corpo some depois da morte")
SIM.run(GameConfig.getEnemy("Bandido").RespawnTime)
check(#enemiesOf("Bandido") == 8, "Bandido renasce depois do RespawnTime", #enemiesOf("Bandido"))

section("Skill em área (E/F) com recarga no servidor")
local power = GameConfig.getPower(d.EquippedPower)
local target = enemiesOf("Bandido")[1]
SIM.teleport(p, target.HumanoidRootPart.Position + Vector3.new(2, 0, 0))
SIM.run(0.2)
SIM.clearMessages(p)
fire("SkillRequest", p)
fire("SkillRequest", p)
fire("SkillRequest", p)
local skillHits = SIM.messages(p, "DamageIndicator")
local inRadius = 0
for _, m in ipairs(enemiesOf("Bandido")) do
	if (m.HumanoidRootPart.Position - root(p).Position).Magnitude <= power.SkillRadius + 2 then
		inRadius += 1
	end
end
check(#skillHits >= 1, "Skill acerta inimigos no raio", #skillHits)
local allSkill = true
for _, m in ipairs(skillHits) do
	allSkill = allSkill and m[3] == true
end
check(allSkill, "números de dano marcados como Skill")
local firstBurst = #skillHits
check(firstBurst <= math.max(inRadius, 1) + 1, "3 pedidos seguidos = 1 Skill só (recarga)", firstBurst .. " acertos, " .. inRadius .. " no raio")
check((p:GetAttribute("SkillReadyAt") or 0) > workspace:GetServerTimeNow(), "SkillReadyAt publicado para a HUD")
SIM.run(power.SkillCooldown + 0.1)
SIM.clearMessages(p)
fire("SkillRequest", p)
check(#SIM.messages(p, "DamageIndicator") >= 1, "Skill volta depois da recarga")

section("Auto-Farm (servidor ataca o mais perto no alcance)")
fire("SetAutoFarm", p, true)
SIM.clearMessages(p)
SIM.teleport(p, enemiesOf("Bandido")[1].HumanoidRootPart.Position + Vector3.new(3, 0, 0))
SIM.run(3)
local farmHits = #SIM.messages(p, "DamageIndicator")
check(farmHits >= 4 and farmHits <= 7, "Auto-Farm: ~2 golpes/s (intervalo 0,5 s)", farmHits)
fire("SetAutoFarm", p, false)
SIM.teleport(p, Vector3.new(-80, 3, 40))
SIM.run(0.5)

section("Gacha")
local r = invoke("SpinGacha", p)
check(type(r) == "table" and r.ok == false, "sem Ienes: giro recusado", r and r.message)
d.Yen = 0
DM.addYen(p, GameConfig.Gacha.SpinCost * 2)
SIM.run(GameConfig.Gacha.SpinCooldown + 0.1)
local r1 = invoke("SpinGacha", p)
local r2 = invoke("SpinGacha", p)
check(r1.ok == true and r2.ok == false, "dois giros no mesmo instante: o 2º cai no cooldown", r2.message)
check(d.Yen == GameConfig.Gacha.SpinCost, "cobrou só um giro", d.Yen)
check(d.OwnedPowers[r1.powerId] == true, "poder sorteado foi guardado no perfil")
-- distribuição: 3000 giros
local counts = {}
DM.addYen(p, GameConfig.Gacha.SpinCost * 3000)
local N = 3000
for _ = 1, N do
	SIM.run(GameConfig.Gacha.SpinCooldown + 0.01, 0.5)
	local res = invoke("SpinGacha", p)
	if res.ok then
		counts[res.powerId] = (counts[res.powerId] or 0) + 1
	end
end
local total = 0
for _, c in pairs(counts) do
	total += c
end
check(total == N, "3000 giros pagos e aceitos", total)
for _, pw in ipairs(GameConfig.Powers) do
	local got = (counts[pw.Id] or 0) / N * 100
	local sd = math.sqrt(pw.Chance * (100 - pw.Chance) / N) -- desvio padrão em pontos percentuais
	check(math.abs(got - pw.Chance) <= 4 * sd + 0.2, string.format("%s: %.1f%% (esperado %d%%)", pw.Name, got, pw.Chance))
end
local best = GameConfig.getPower(d.EquippedPower)
for id in pairs(d.OwnedPowers) do
	check(GameConfig.getPower(id).KiMultiplier <= best.KiMultiplier, "equipado é o mais forte que tem: " .. id)
end
local aura = p.Character.HumanoidRootPart:FindFirstChild("PowerAura")
check(aura and aura:FindFirstChildOfClass("ParticleEmitter") and p.Character:FindFirstChild("PowerAuraHighlight"), "aura (ParticleEmitter + Highlight) no personagem")

section("Rebirth")
d.Ki = 0
SIM.run(GameConfig.Rebirth.Cooldown + 0.1)
local rb = invoke("RequestRebirth", p)
check(rb.ok == false, "sem Ki suficiente: recusado", rb.message)
SIM.run(GameConfig.Rebirth.Cooldown + 0.1)
DM.addKi(p, GameConfig.getRebirthCost(0))
local yenBefore = d.Yen
rb = invoke("RequestRebirth", p)
check(rb.ok == true and d.Rebirths == 1 and d.Ki == 0 and d.Yen == 0, "Rebirth: +1, zera Ki e Ienes", rb.message .. " yen antes " .. yenBefore)
local rb2 = invoke("RequestRebirth", p)
check(rb2.ok == false, "Rebirth em sequência bloqueado pelo cooldown")
local pm, rm = DM.multipliers(p)
check(rm == 1.5, "multiplicador de Rebirth 1 = x1,5", rm)

section("Ilhas, viagem e portais")
local u = invoke("UnlockIsland", p, "Floresta")
check(u.ok == false and d.Yen == 0, "Floresta sem Ienes: recusada", u.message)
u = invoke("UnlockIsland", p, "Palacio")
check(u.ok == false, "Palácio sem Rebirths: recusado", u.message)
u = invoke("UnlockIsland", p, { "Floresta" })
check(u.ok == false, "id de ilha inválido (tabela) recusado")
DM.addYen(p, 30000)
u = invoke("UnlockIsland", p, "Floresta")
check(u.ok == true and d.Yen == 5000 and DM.hasIsland(p, "Floresta"), "Floresta liberada por 25K", u.message)
fire("TeleportRequest", p, "Palacio")
check(p:GetAttribute("CurrentIsland") ~= "Palacio", "não viaja para ilha bloqueada")
SIM.run(2.1)
fire("TeleportRequest", p, "Floresta")
local fspawn = workspace.Islands.Floresta.Spawn.Position
check((root(p).Position - fspawn).Magnitude < 8 and p:GetAttribute("CurrentIsland") == "Floresta", "viajou para a Floresta")
local ki0 = d.Ki
SIM.run(0.3)
fire("TrainRequest", p)
check(near(d.Ki - ki0, 1 * pm * rm * 2), "treino na Floresta: x2 da ilha x1,5 do Rebirth", d.Ki - ki0)
-- portal da Vila (leva à Floresta)
SIM.run(2.1)
fire("TeleportRequest", p, "Vila")
SIM.run(2.1)
local portal = workspace.Islands.Vila.Portal
portal.Touched:Fire(p.Character.HumanoidRootPart)
SIM.run(0.1)
check(p:GetAttribute("CurrentIsland") == "Floresta", "Portal da Vila leva à Floresta")
-- portal para ilha bloqueada: só avisa
SIM.clearMessages(p)
SIM.run(2.1)
workspace.Islands.Floresta.Portal.Touched:Fire(p.Character.HumanoidRootPart)
SIM.run(0.1)
check(p:GetAttribute("CurrentIsland") == "Floresta" and #SIM.messages(p, "Notify") == 1, "Portal para ilha bloqueada só avisa")

section("Salvamento")
local saved = { Ki = d.Ki, Rebirths = d.Rebirths, Power = d.EquippedPower }
SIM.removePlayer(p)
SIM.run(1)
local p2 = SIM.addPlayer("Jogador", 101)
SIM.run(1)
local d2 = DM.get(p2)
check(d2 and d2.Rebirths == saved.Rebirths and near(d2.Ki, saved.Ki) and d2.EquippedPower == saved.Power and table.find(d2.UnlockedIslands, "Floresta") ~= nil,
	"progresso volta igual ao entrar de novo")

section("DataStore fora do ar: não sobrescreve o progresso")
local store = SIM.stores[GameConfig.DataStoreName]
local real = store.GetAsync
store.GetAsync = function()
	error("502: DataStore indisponível")
end
local p3 = SIM.addPlayer("Azarado", 202)
SIM.run(10)
check(DM.get(p3) ~= nil, "jogador ainda pode jogar com perfil temporário")
local writes = store.writes
DM.addKi(p3, 999)
SIM.removePlayer(p3)
SIM.run(1)
check(store.writes == writes and store.data["Player_202"] == nil, "perfil temporário NÃO é salvo")
store.GetAsync = real

section("Cliente (ClientController) sobre o servidor")
local pg = SIM.setupClient(p2)
SIM.runScript(GAME.client[1])
SIM.frames(30)
local hud = pg:FindFirstChild("MainHUD")
check(hud ~= nil, "HUD criada (MainHUD)")
for _, name in ipairs({ "KiLabel", "YenLabel", "RebirthLabel", "PowerLabel", "TrainButton", "SpinButton", "AutoTrainButton", "AutoFarmButton",
	"RebirthButton", "IslandsButton", "SkillButton", "GachaFrame", "IslandsFrame", "RebirthBar" }) do
	check(hud and hud:FindFirstChild(name, true) ~= nil, "elemento " .. name)
end
local kiBefore = d2.Ki
SIM.run(0.3)
hud:FindFirstChild("TrainButton", true).Activated:Fire()
SIM.frames(5)
check(d2.Ki > kiBefore, "botão Treinar treina no servidor")
check(string.find(hud:FindFirstChild("KiLabel", true).Text, "Ki") ~= nil, "KiLabel mostra o Ki: " .. hud:FindFirstChild("KiLabel", true).Text)
hud:FindFirstChild("AutoFarmButton", true).Activated:Fire()
SIM.frames(3)
check(p2:GetAttribute("AutoFarm") == true, "botão Auto-Farm liga no servidor")
hud:FindFirstChild("AutoFarmButton", true).Activated:Fire()
SIM.frames(3)
-- número de dano flutuante
Remotes.DamageIndicator:FireClient(p2, Vector3.new(0, 5, 0), 12345, true)
SIM.frames(2)
local fx = workspace:FindFirstChild("LocalFx")
check(fx and #fx:GetChildren() > 0 and fx:GetChildren()[#fx:GetChildren()]:FindFirstChildOfClass("BillboardGui") ~= nil, "número de dano flutuante criado")
SIM.frames(120)
check(#fx:GetChildren() == 0, "números de dano somem sozinhos (Debris)")
-- Gacha pela HUD
DM.addYen(p2, 1000)
SIM.run(2)
hud:FindFirstChild("SpinButton", true).Activated:Fire()
SIM.frames(150)
local result = hud:FindFirstChild("GachaFrame", true):FindFirstChild("ResultLabel")
check(hud:FindFirstChild("GachaFrame", true).Visible == true and result.Text ~= "", "roleta mostra o poder sorteado: " .. result.Text)
SIM.frames(200)

print(string.format("\nRESULTADO: %d OK, %d FALHAS, %d erros de script", passed, failed, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
if failed > 0 or #SIM.errors > 0 then
	error("cenários falharam")
end
