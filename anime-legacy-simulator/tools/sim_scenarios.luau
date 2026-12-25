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
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then -- o mar tem os seus testes: sim_sea.luau e sim_waves.luau
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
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
check(#workspace.Enemies:GetChildren() == 57, "57 inimigos nasceram nos EnemySpawns", #workspace.Enemies:GetChildren())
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
SIM.teleport(p, bandit.HumanoidRootPart.Position + Vector3.new(0, 60, 0))
fire("AttackRequest", p, bandit)
check(#SIM.messages(p, "DamageIndicator") == 0, "golpe de longe é ignorado")
SIM.teleport(p, bandit.HumanoidRootPart.Position + Vector3.new(4, 0, 0))
SIM.run(0.5)
for _ = 1, 15 do
	fire("AttackRequest", p, bandit)
end
SIM.run(0.2) -- o dano sai quando o punho chega
local dmgMsgs = SIM.messages(p, "DamageIndicator")
local expected = math.floor(GameConfig.Combat.BaseDamage + d.Ki * GameConfig.Combat.KiToDamage)
check(#dmgMsgs == 1, "15 golpes no mesmo instante: só 1 vale", #dmgMsgs)
check(dmgMsgs[1] and (dmgMsgs[1][2] == expected and dmgMsgs[1][4] == false or dmgMsgs[1][2] == math.floor(expected * GameConfig.Combat.CritMultiplier) and dmgMsgs[1][4] == true),
	"dano = (10 + Ki x 0,1) x multiplicadores (ou x2,5 se crítico)", dmgMsgs[1] and dmgMsgs[1][2])
check(state0 ~= nil, "inimigo tem barra de vida")
-- alvos falsos
SIM.clearMessages(p)
SIM.teleport(p, bandit.HumanoidRootPart.Position + Vector3.new(0, 60, 0)) -- longe: sem alvo válido, o golpe procura quem está na frente
fire("AttackRequest", p, "Bandido")
fire("AttackRequest", p, p.Character)
fire("AttackRequest", p, workspace.Islands.Vila)
fire("AttackRequest", p, nil)
SIM.run(1)
check(#SIM.messages(p, "DamageIndicator") == 0 and #SIM.errors == 0, "alvos falsos (texto, personagem, ilha, nil) são ignorados sem erro")
SIM.teleport(p, bandit.HumanoidRootPart.Position + Vector3.new(4, 0, 0))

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
SIM.run(2.9) -- a queda fica na tela antes de sumir
check(bandit.Parent == nil, "corpo some depois da morte")
SIM.run(GameConfig.getEnemy("Bandido").RespawnTime)
check(#enemiesOf("Bandido") == 21, "Bandido renasce depois do RespawnTime", #enemiesOf("Bandido"))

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
	allSkill = allSkill and m[3] == "skill"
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
local farmHits = 0 -- golpes da sequência (a rajada dá vários danos num golpe só)
for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
	farmHits += if m[3] == "Hit" and m[6] then 1 else 0
end
check(farmHits >= 4 and farmHits <= 7, "Auto-Farm: até 2 golpes/s, seguindo a sequência", farmHits)
fire("SetAutoFarm", p, false)
SIM.teleport(p, Vector3.new(-80, 3, 40))
SIM.run(0.5)

section("Combo")
local function powerFx(pl, kind)
	local out = {}
	for _, m in ipairs(SIM.messages(pl, "PowerEffect")) do
		if m[3] == kind then
			table.insert(out, m)
		end
	end
	return out
end
SIM.run(GameConfig.Combat.ComboWindow + 0.3)
check((p:GetAttribute("Combo") or 0) == 0, "combo zera depois da janela sem acertos")
local cb = enemiesOf("BossImperador")[1] -- 5M de vida: não morre no meio do teste
for _ = 1, 3 do
	SIM.teleport(p, cb.HumanoidRootPart.Position + Vector3.new(6, 0, 0))
	fire("AttackRequest", p, cb)
	SIM.run(GameConfig.Combat.AttackCooldown + 0.02)
end
check(p:GetAttribute("Combo") == 3, "3 golpes seguidos = combo 3", p:GetAttribute("Combo"))
SIM.run(GameConfig.Combat.ComboWindow + 0.3)
check(p:GetAttribute("Combo") == 0, "combo some sem acertos")

section("Despertar recusado sem energia")
local novato = SIM.addPlayer("Novato", 303)
SIM.run(1)
fire("AwakenRequest", novato)
SIM.run(0.2)
check(novato:GetAttribute("Awakened") ~= true, "Despertar com energia vazia é recusado")
SIM.removePlayer(novato)
SIM.run(0.5)

section("Golpe Final (raio em linha, validado no servidor)")
SIM.run(1)
local ub = enemiesOf("Bandido")
local aim = ub[1].HumanoidRootPart.Position
SIM.teleport(p, Vector3.new(aim.X - 10, 3, aim.Z))
SIM.run(0.05)
local ultPower = GameConfig.getPower(d.EquippedPower)
local origin = root(p).Position
local expectedHits = 0
for _, m in ipairs(enemiesOf("Bandido")) do
	local rel = m.HumanoidRootPart.Position - origin
	local along = rel.X
	local side = math.abs(rel.Z)
	if along >= -2 and along <= ultPower.UltimateLength + 2 and side <= ultPower.UltimateWidth / 2 + 2 then
		expectedHits += 1
	end
end
SIM.clearMessages(p)
fire("UltimateRequest", p, Vector3.new(1, 0, 0))
fire("UltimateRequest", p, Vector3.new(1, 0, 0))
local ultMsgs = SIM.messages(p, "DamageIndicator")
local allUlt = #ultMsgs > 0
for _, m in ipairs(ultMsgs) do
	allUlt = allUlt and m[3] == "ult"
end
check(expectedHits >= 1 and #ultMsgs == expectedHits, "acerta exatamente os inimigos dentro do raio", #ultMsgs .. " de " .. expectedHits)
check(allUlt, "números marcados como golpe final")
check(#powerFx(p, "Ultimate") == 1, "2º pedido imediato ignorado (recarga)")
check((p:GetAttribute("UltimateReadyAt") or 0) > workspace:GetServerTimeNow() + ultPower.UltimateCooldown - 1, "UltimateReadyAt publicado")
SIM.run(ultPower.UltimateCooldown + 0.1)
SIM.clearMessages(p)
fire("UltimateRequest", p, "pra frente")
SIM.run(ultPower.UltimateCooldown + 0.1)
fire("UltimateRequest", p, Vector3.new(0 / 0, 0, 0))
SIM.run(0.1)
check(#powerFx(p, "Ultimate") == 1 and #SIM.errors == 0, "direção em texto cai na direção do personagem; direção NaN é recusada, sem erro", #powerFx(p, "Ultimate"))

section("Boss: críticos, combo máximo, energia e pancada com aviso")
DM.unlockIsland(p, "Palacio") -- numa ilha bloqueada o servidor não deixa lutar
local boss = enemiesOf("BossImperador")[1]
local bpos = boss.HumanoidRootPart.Position
SIM.clearMessages(p)
local hits, crits = 0, 0
local maxNormal = 0
local slamWarnings = 0
local bossFx = workspace:FindFirstChild("BossFx")
for _ = 1, 400 do
	SIM.teleport(p, boss.HumanoidRootPart.Position + Vector3.new(6, 0, 0))
	fire("AttackRequest", p, boss)
	SIM.run(GameConfig.Combat.AttackCooldown + 0.01)
	if bossFx and bossFx:FindFirstChild("SlamWarning") then
		slamWarnings += 1
	end
end
local base = math.floor((GameConfig.Combat.BaseDamage + d.Ki * GameConfig.Combat.KiToDamage) * GameConfig.getPower(d.EquippedPower).KiMultiplier * GameConfig.getRebirthMultiplier(d.Rebirths))
for _, m in ipairs(SIM.messages(p, "DamageIndicator")) do
	hits += 1
	if m[4] then
		crits += 1
	else
		maxNormal = math.max(maxNormal, m[2])
	end
end
local rate = crits / math.max(hits, 1)
local sd = math.sqrt(GameConfig.Combat.CritChance * (1 - GameConfig.Combat.CritChance) / math.max(hits, 1))
check(hits >= 300, "140 s de sequência no boss: mais de 300 danos", hits)
check(math.abs(rate - GameConfig.Combat.CritChance) <= 4 * sd, string.format("críticos: %.1f%% (esperado %d%%)", rate * 100, GameConfig.Combat.CritChance * 100))
check(maxNormal == math.floor(base * (1 + GameConfig.Combat.ComboMaxBonus) * GameConfig.Chain[#GameConfig.Chain].Damage), "combo para em +75% de dano", maxNormal .. " vs base " .. base)
check(p:GetAttribute("Energy") == GameConfig.Awakening.MaxEnergy, "energia encheu (100)", p:GetAttribute("Energy"))
check(#powerFx(p, "BossSlam") >= 10, "boss fez a pancada várias vezes", #powerFx(p, "BossSlam"))
check(slamWarnings >= 5, "círculo de aviso aparece antes da pancada", slamWarnings)
check(boss:GetAttribute("Alive") == true and (boss.HumanoidRootPart.Position - bpos).Magnitude < 60, "boss segue vivo na arena")

section("Despertar")
fire("AwakenRequest", p)
SIM.run(0.1)
check(p:GetAttribute("Awakened") == true and p:GetAttribute("Energy") == 0, "Despertar com energia cheia: ativa e gasta a energia")
check(#powerFx(p, "Awaken") == 1, "efeito do Despertar enviado a todos")
local auraAtt = root(p):FindFirstChild("PowerAura")
check(auraAtt and auraAtt:FindFirstChild("AwakenWave") ~= nil, "aura reforçada (onda de energia) no personagem")
SIM.run(GameConfig.Combat.ComboWindow + 0.3)
SIM.clearMessages(p)
SIM.teleport(p, boss.HumanoidRootPart.Position + Vector3.new(6, 0, 0))
fire("AttackRequest", p, boss)
SIM.run(0.2)
local aw = SIM.messages(p, "DamageIndicator")[1]
local want = math.floor(base * GameConfig.Awakening.DamageMultiplier)
check(aw and (aw[2] == want or aw[2] == math.floor(want * GameConfig.Combat.CritMultiplier)), "dano x2 desperto", aw and aw[2] .. " vs " .. want)
local kiA = d.Ki
SIM.run(0.3)
fire("TrainRequest", p)
local pm2, rm2 = DM.multipliers(p)
check(near(d.Ki - kiA, pm2 * rm2 * GameConfig.Awakening.KiMultiplier), "treino x2 desperto", d.Ki - kiA)
SIM.run(GameConfig.Awakening.Duration)
check(p:GetAttribute("Awakened") == false and not root(p).PowerAura:FindFirstChild("AwakenWave"), "Despertar acaba no tempo e a aura volta ao normal")

section("Boss enfurecido abaixo de 50%")
local kiSaved = d.Ki
DM.addKi(p, 4e6)
local guardB = 0
while not boss:GetAttribute("Enraged") and boss:GetAttribute("Alive") and guardB < 40 do
	SIM.teleport(p, boss.HumanoidRootPart.Position + Vector3.new(6, 0, 0))
	fire("AttackRequest", p, boss)
	SIM.run(GameConfig.Combat.AttackCooldown + 0.01)
	guardB += 1
end
check(boss:GetAttribute("Enraged") == true and boss:GetAttribute("Alive") == true, "boss enfurece abaixo de 50% de vida", guardB)
check(boss.HumanoidRootPart:FindFirstChildOfClass("Fire") ~= nil and #powerFx(p, "BossRage") == 1, "fogo no boss e efeito de fúria")
d.Ki = kiSaved
DM.addKi(p, 0)
SIM.teleport(p, Vector3.new(-80, 3, 40))
SIM.run(GameConfig.Combat.ComboWindow + 0.5)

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

table.remove(DM.get(p).UnlockedIslands, (table.find(DM.get(p).UnlockedIslands, "Palacio"))) -- volta a ficar bloqueada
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
DM.equipPower(p2, GameConfig.DefaultPowerId) -- a roleta de cima pode ter dado um poder que bloqueia o empurrão
local pg = SIM.setupClient(p2)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(30)
local hud = pg:FindFirstChild("MainHUD")
check(hud ~= nil, "HUD criada (MainHUD)")
for _, name in ipairs({ "KiLabel", "YenLabel", "RebirthLabel", "PowerLabel", "TrainButton", "SpinButton", "AutoTrainButton", "AutoFarmButton",
	"RebirthButton", "IslandsButton", "SlotZ", "GachaFrame", "IslandsFrame", "RebirthBar", "SlotV", "AwakenButton", "ComboLabel" }) do
	check(hud and hud:FindFirstChild(name, true) ~= nil, "elemento " .. name)
end
local kiBefore = d2.Ki
SIM.run(0.3)
do -- tela limpa: só um punhado de botões à vista; o resto abre pelo Menu
	local function seen()
		local names = {}
		for _, b in ipairs(hud:GetDescendants()) do
			if b:IsA("TextButton") then
				local at, visible = b, true
				while at ~= hud do
					visible = visible and at.Visible ~= false
					at = at.Parent
				end
				if visible then
					table.insert(names, b.Name)
				end
			end
		end
		return names
	end
	local names = seen()
	check(#names == 16, "na tela ficam só o menu lateral (7), Treinar, Despertar, os cinco golpes do poder e as duas artes do personagem", table.concat(names, ", "))
	hud:FindFirstChild("MenuButton", true).Activated:Fire()
	SIM.frames(12)
	check(hud.MenuFrame.Visible and #seen() == 28, "o Menu mostra os outros onze botões e o de fechar", #seen())
	hud:FindFirstChild("IslandsButton", true).Activated:Fire()
	SIM.frames(12)
	check(hud.IslandsFrame.Visible and not hud.MenuFrame.Visible, "abrir uma janela fecha a outra")
	hud.IslandsFrame.Close.Activated:Fire()
	SIM.frames(12)
	check(not hud.IslandsFrame.Visible and #seen() == 16, "e o X fecha")
end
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
check(fx and fx:FindFirstChildWhichIsA("BillboardGui", true) ~= nil, "número de dano flutuante criado")
SIM.frames(120)
check(fx:FindFirstChildWhichIsA("BillboardGui", true) == nil, "números de dano somem sozinhos (Debris)")
local before = fx:GetChildren() -- os inimigos seguem atacando: o que existe agora tem que sumir, mesmo que apareçam outros
SIM.frames(480)
local forgotten = 0
for _, thing in ipairs(before) do
	if thing.Parent then
		forgotten += 1
	end
end
check(forgotten == 0, "nenhum efeito fica esquecido no mapa (" .. forgotten .. ")")
-- efeitos de poder no cliente: golpe final (raio + cut-in), pancada do boss (empurrão local)
local rootC = p2.Character.HumanoidRootPart
Remotes.PowerEffect:FireClient(p2, p2, d2.EquippedPower, "Ultimate", rootC.Position, Vector3.new(1, 0, 0))
SIM.frames(20)
check(hud:FindFirstChild("CutIn") ~= nil, "cut-in de anime aparece no golpe final")
local beamParts = 0
for _, c in ipairs(fx:GetDescendants()) do
	if c.ClassName == "Beam" then
		beamParts += 1
	end
end
check(beamParts >= 20, "raio do golpe final criado (camadas, espirais, ondas)", beamParts)
rootC.AssemblyLinearVelocity = Vector3.zero
Remotes.PowerEffect:FireClient(p2, nil, "", "BossSlam", rootC.Position + Vector3.new(-5, -3, 0), Vector3.new(28, 90, 0))
SIM.frames(2)
local v = rootC.AssemblyLinearVelocity
check(v and v.X > 50 and v.Y > 0, "pancada do boss empurra o jogador para longe", v and v.X)
Remotes.DamageIndicator:FireClient(p2, Vector3.new(0, 5, 0), 999, "hit", true)
SIM.frames(2)
local critShown = false
for _, c in ipairs(fx:GetDescendants()) do
	if c.ClassName == "TextLabel" and c.Text == "CRÍTICO" then
		critShown = true
	end
end
check(critShown, "número de crítico com a etiqueta CRÍTICO")
p2:SetAttribute("Combo", 12)
SIM.frames(3)
check(string.find(hud:FindFirstChild("ComboLabel", true).Text, "12") ~= nil, "contador de combo na tela: " .. hud:FindFirstChild("ComboLabel", true).Text)
SIM.frames(120)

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
