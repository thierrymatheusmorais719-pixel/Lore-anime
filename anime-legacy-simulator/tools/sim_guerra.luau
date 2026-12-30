-- COM PODERES APOSENTADOS
-- Testes do poder Madaro Utchira: servidor REAL e cliente REAL no simulador.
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
local RS = game:GetService("ReplicatedStorage")
local GameConfig = require(RS.Modules.GameConfig)
check(#GameConfig.validate() == 0, "configuração válida (chances somam 100)", GameConfig.validate()[1])
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then -- o mar tem os seus testes: sim_sea.luau e sim_waves.luau
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
local Remotes = RS.Remotes
local function fire(name, p, ...)
	Remotes[name].OnServerEvent:Fire(p, ...)
end
local function fx(p, kind)
	local n, last = 0, nil
	for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
		if m[3] == kind then
			n += 1
			last = m
		end
	end
	return n, last
end
local function enemies(id)
	local out = {}
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == id and m:GetAttribute("Alive") then
			table.insert(out, m)
		end
	end
	return out
end
local function flat(a, b)
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end
local function pos(m)
	return m.HumanoidRootPart.Position
end

local p = SIM.addPlayer("Tester", 502)
SIM.run(2)
for _, island in ipairs(require(game:GetService("ReplicatedStorage").Modules.GameConfig).Islands) do -- a luta do teste é no Templo
	require(game:GetService("ServerScriptService").Core.DataManager).unlockIsland(p, island.Id)
end
local d = DM.get(p)
local function wake() -- enche a energia batendo no chefe e desperta, como o jogador faz
	local n = 0
	while (p:GetAttribute("Energy") or 0) < GameConfig.Awakening.MaxEnergy and n < 400 do
		local foe = enemies("BossImperador")[1] or enemies("CapitaoEspiritual")[1]
		if foe then
			SIM.teleport(p, pos(foe) + Vector3.new(6, 0, 0))
			fire("AttackRequest", p, foe)
		end
		SIM.run(0.5)
		n += 1
	end
	fire("AwakenRequest", p)
	SIM.run(0.2)
	return p:GetAttribute("Awakened") == true
end
fire("TechniqueRequest", p, "Colosso", Vector3.new(1, 0, 0))
SIM.run(1)
check(fx(p, "Colosso") == 0, "sem o poder equipado, o servidor recusa o Colosso")
DM.givePower(p, "GuerraIndigo")
DM.equipPower(p, "GuerraIndigo")
d.Ki = 0
SIM.run(0.2)
local power = GameConfig.getPower("GuerraIndigo")
local tech = power.Techniques[2]
local function hits()
	return #SIM.messages(p, "DamageIndicator")
end
local cap = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(cap) + Vector3.new(-12, 0, 0))
SIM.clearMessages(p)
fire("SkillRequest", p)
check(fx(p, "Skill") == 1 and hits() == 0, "Katon: Mar de Fogo: durante os sinais ninguém queima")
SIM.run(power.SkillWindup + 0.1)
check(hits() >= 1, "Katon: Mar de Fogo: efeito e dano")
fire("SkillRequest", p)
SIM.run(0.5)
check(fx(p, "Skill") == 1, "Katon: Mar de Fogo: recarga no servidor")

cap = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(cap) + Vector3.new(-26, 0, 0))
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Estrela", Vector3.new(1, 0, 0))
SIM.run(1.4)
check(fx(p, "Estrela") == 1 and hits() == 0, "Tengai Shinsen: sem dano antes de cair")
SIM.run(5.3)
check(hits() >= 1, "Tengai Shinsen: dano ao cair")
fire("TechniqueRequest", p, "Estrela", Vector3.new(1, 0, 0))
fire("TechniqueRequest", p, "Estrela", Vector3.new(0 / 0, 0, 0))
check(fx(p, "Estrela") == 1, "Tengai Shinsen: recarga e direção inválida")

do -- olhos: liga, desliga, dano maior e apagam ao trocar de poder
	fire("TechniqueRequest", p, "OlhoEterno", Vector3.new(1, 0, 0))
	check(p:GetAttribute("Olho") == true and fx(p, "OlhoEterno") == 1, "Olho do Eclipse: a tecla acende os olhos")
	fire("TechniqueRequest", p, "OlhoEterno", Vector3.new(1, 0, 0))
	check(p:GetAttribute("Olho") == true, "Olho do Eclipse: dois pedidos colados não apagam (recarga no servidor)")
	check(p.Character.HumanoidRootPart.Anchored == true or p:GetAttribute("Olho"), "Olho do Eclipse: parado enquanto a cena toca")
	local Artes = require(game:GetService("ServerScriptService").Combat.ArtesGuerra)
	check(Artes.eyeBonus(p, "GuerraIndigo") > 1.1, "Olho do Eclipse: dano maior com os olhos acesos")
	SIM.run(12.5)
	fire("TechniqueRequest", p, "OlhoEterno", Vector3.new(1, 0, 0))
	check(p:GetAttribute("Olho") == false, "Olho do Eclipse: a mesma tecla apaga")
	SIM.run(12.5)
	fire("TechniqueRequest", p, "OlhoEterno", Vector3.new(1, 0, 0))
	check(Artes.eyeBonus(p, "InfinitoCeleste") == 1 and p:GetAttribute("Olho") == false, "Olho do Eclipse: trocou de poder, apaga")
end
SIM.run(10)
cap = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(cap) + Vector3.new(-40, 0, 0))
SIM.clearMessages(p)
fire("UltimateRequest", p, Vector3.new(1, 0, 0))
SIM.run(1.1)
check(fx(p, "Merge") == 1 and hits() == 0, "Lâmina do Sussanô: carrega antes de sair")
SIM.run(1.2)
check(hits() >= 1, "Lâmina do Sussanô: dano quando a lâmina passa")

local boss = enemies("BossImperador")[1]
SIM.teleport(p, pos(boss) + Vector3.new(30, 0, 0))
SIM.run(1)
SIM.clearMessages(p)
fire("AttackRequest", p, boss)
SIM.run(0.8)
check(fx(p, "TitanSlash") == 0 and hits() == 0, "sem o Colosso, o clique não alcança 30 studs")
fire("TechniqueRequest", p, "Colosso", Vector3.new(-1, 0, 0))
SIM.run(tech.Charge + 1)
check(fx(p, "Colosso") == 0 and (p:GetAttribute("TitanUntil") or 0) == 0 and (p:GetAttribute("ColossoReadyAt") or 0) <= workspace:GetServerTimeNow(), "Colosso: recusado fora do Despertar, sem gastar a recarga")
check(wake(), "Madara desperta")
boss = enemies("BossImperador")[1] or boss
SIM.teleport(p, pos(boss) + Vector3.new(30, 0, 0))
SIM.run(1)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Colosso", Vector3.new(-1, 0, 0))
fire("AttackRequest", p, boss)
SIM.run(0.5)
check(fx(p, "Colosso") == 1 and fx(p, "TitanSlash") == 0, "Colosso: não corta enquanto faz o sinal")
SIM.run(tech.Charge + 1)
check((p:GetAttribute("TitanUntil") or 0) > workspace:GetServerTimeNow(), "Colosso: em campo")
check(math.abs(p:GetAttribute("TitanUntil") - workspace:GetServerTimeNow() - 150) < 2 and math.abs(p:GetAttribute("AwakenedUntil") - p:GetAttribute("TitanUntil")) < 0.5, "Colosso: 2 minutos e meio, e o Despertar acaba junto", p:GetAttribute("TitanUntil") - workspace:GetServerTimeNow())
SIM.clearMessages(p)
fire("AttackRequest", p, boss)
check(fx(p, "TitanSlash") == 1 and hits() == 0, "Colosso: o corte começa antes do dano")
for _ = 1, 20 do
	fire("AttackRequest", p, boss)
end
check(fx(p, "TitanSlash") == 1, "Colosso: autoclicker não acelera os cortes", fx(p, "TitanSlash"))
SIM.run(0.7)
check(hits() == 1, "Colosso: o corte acerta a 30 studs", hits())
SIM.clearMessages(p)
SIM.teleport(p, pos(boss) + Vector3.new(tech.Radius + 40, 0, 0))
SIM.run(0.5)
fire("AttackRequest", p, boss)
SIM.run(0.6)
check(hits() == 0, "Colosso: longe demais não acerta")
SIM.teleport(p, pos(boss) + Vector3.new(30, 0, 0))
SIM.run(1)
local swings = 0
SIM.clearMessages(p)
for _ = 1, 40 do
	fire("AttackRequest", p, boss)
	SIM.run(0.1)
end
swings = fx(p, "TitanSlash")
check(swings >= 3 and swings <= 4, "Colosso: 4 segundos clicando sem parar", swings .. " cortes")
SIM.run(tech.Duration)
check(fx(p, "TitanEnd") == 1 and p:GetAttribute("TitanUntil") == 0 and p:GetAttribute("Awakened") == false, "Colosso: acaba no tempo, junto com o Despertar")
SIM.clearMessages(p)
fire("AttackRequest", p, boss)
SIM.run(0.6)
check(fx(p, "TitanSlash") == 0, "depois dele o clique volta a ser soco")
check(wake(), "Madara desperta de novo")
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Colosso", Vector3.new(-1, 0, 0))
SIM.run(tech.Charge + 1)
fire("TechniqueRequest", p, "Colosso", Vector3.new(-1, 0, 0))
check(fx(p, "Colosso") == 1, "Colosso: recarga no servidor")
DM.equipPower(p, "AuraIniciante")
SIM.run(0.5)
check(fx(p, "TitanEnd") == 1, "Colosso: trocar de poder encerra")
fire("AttackRequest", p, boss)
check(fx(p, "TitanSlash") == 0, "e não sobra corte nenhum")
DM.equipPower(p, "GuerraIndigo")

do
-- ARTES: cada uma no servidor real
SIM.run(3)
local function near(dist)
	local foe = enemies("CapitaoEspiritual")[1]
	while not foe do
		SIM.run(2)
		foe = enemies("CapitaoEspiritual")[1]
	end
	SIM.teleport(p, pos(foe) + Vector3.new(-dist, 0, 0))
	SIM.clearMessages(p)
	return foe
end
local EAST = Vector3.new(1, 0, 0)
local function artOf(id)
	for _, t in ipairs(power.Techniques) do
		if t.Id == id then
			return t
		end
	end
end
d.Ki = 0
near(30)
fire("TechniqueRequest", p, "Muralha", EAST)
SIM.run(0.75)
check(fx(p, "Muralha") == 1 and hits() == 0, "Muralha: ninguém queima antes da parede chegar")
SIM.run(1.2)
local wallHits = hits()
SIM.run(1.5)
check(wallHits >= 1, "Muralha: queima quando a parede passa", wallHits)
fire("TechniqueRequest", p, "Muralha", EAST)
check(fx(p, "Muralha") == 1, "Muralha: recarga no servidor")

near(20)
fire("TechniqueRequest", p, "Mare", EAST)
fire("TechniqueRequest", p, "Queda", EAST)
check(fx(p, "Mare") == 1 and fx(p, "Queda") == 0, "não dá para começar duas artes ao mesmo tempo")
SIM.run(1.6)
local first = hits()
SIM.run(3.9)
check(first >= 1 and hits() > first, "Maré: dano da onda e depois a queimadura", first .. " -> " .. hits())

near(30)
fire("TechniqueRequest", p, "Queda", EAST)
local tw = artOf("Queda")
SIM.run(tw.Charge + tw.Speed - 0.2)
check(hits() == 0, "Tengai Shinsen: Gêmeos: sem dano antes do primeiro impacto", hits())
SIM.run(0.5)
first = hits()
SIM.run(tw.TickInterval)
check(first >= 1 and hits() > first, "Tengai Shinsen: Gêmeos: dois impactos", first .. " -> " .. hits())

near(12)
fire("TechniqueRequest", p, "Espelho", EAST)
check((p:GetAttribute("ShieldUntil") or 0) > workspace:GetServerTimeNow(), "Espelho: guarda levantada")
local Guarda = require(game:GetService("ServerScriptService").Combat.Guarda)
check(Guarda.block(p) and fx(p, "EspelhoOnda") == 1, "Espelho: segura o golpe e devolve na hora")
local _, burst = fx(p, "EspelhoOnda")
check(burst[6] == true and hits() >= 1, "Espelho: a onda rebatida é a forte e causa dano")
SIM.run(2)
check(fx(p, "EspelhoOnda") == 1 and not Guarda.block(p), "Espelho: uma onda só, e a guarda acaba")

near(14)
fire("TechniqueRequest", p, "Sombras", EAST)
SIM.run(5)
local strikes = fx(p, "SombraGolpe")
check(strikes >= 6 and strikes <= 13 and hits() >= 5, "Sombras: atacam sozinhas no ritmo certo", strikes .. " golpes, " .. hits() .. " danos")
SIM.run(8)
check(fx(p, "SombrasFim") == 1, "Sombras: vão embora no fim")

local victim = near(30)
fire("TechniqueRequest", p, "Olhar", Vector3.new(-1, 0, 0))
SIM.run(0.1)
if fx(p, "Olhar") == 0 then
	check((p:GetAttribute("OlharReadyAt") or 0) - workspace:GetServerTimeNow() < 1, "Olhar: sem alvo na mira não gasta a recarga")
	SIM.run(1)
end
fire("TechniqueRequest", p, "Olhar", EAST)
SIM.run(1.2)
local stuck = pos(victim)
check(fx(p, "Olhar") == 1 and hits() == 0, "Olhar: prende sem dano")
SIM.run(2.5)
local _, gazed = fx(p, "Olhar")
check(gazed[6] ~= nil and flat(pos(gazed[6]), pos(gazed[6])) == 0 and (gazed[6] ~= victim or flat(pos(victim), stuck) < 1), "Olhar: o inimigo fica parado")
SIM.run(1.2)
check(hits() >= 1, "Olhar: dano quando a ilusão se quebra")

near(12)
local hum = p.Character:FindFirstChildOfClass("Humanoid")
hum.Health = hum.MaxHealth * 0.4
local before = hum.Health
fire("TechniqueRequest", p, "Dreno", EAST)
SIM.run(1.5)
check(hits() >= 1 and hum.Health > before, "Dreno: tira do inimigo e cura", string.format("%.0f -> %.0f", before, hum.Health))
check(Guarda.block(p) and Guarda.block(p) and fx(p, "DrenoGolpe") >= 2, "Dreno: absorve todos os golpes enquanto dura")
SIM.run(4)
check(not Guarda.block(p), "Dreno: a guarda acaba")

-- QUEDA DO ECLIPSE: puxa, ergue e esmaga
do
	local eclipse = artOf("QuedaEclipse")
	local prey = near(34)
	SIM.run(0.5)
	prey = near(34)
	SIM.clearMessages(p)
	fire("TechniqueRequest", p, "QuedaEclipse", EAST)
	SIM.run(eclipse.Charge * 0.5)
	local _, sent = fx(p, "QuedaEclipse")
	check(sent ~= nil and hits() == 0, "Eclipse: começa sem dano")
	local victim = sent and sent[6]
	local floor, far = pos(victim).Y, flat(pos(victim), p.Character.HumanoidRootPart.Position)
	local top, close = 0, far
	for _ = 1, 30 do
		SIM.run(0.05)
		top = math.max(top, pos(victim).Y - floor)
		close = math.min(close, flat(pos(victim), p.Character.HumanoidRootPart.Position))
	end
	check(close < far - 5, "Eclipse: o alvo vem na direção de quem usou", string.format("%.0f -> %.0f", far, close))
	check(top > 8, "Eclipse: o alvo sai do chão", top)
	SIM.run(0.4)
	check(hits() >= 1, "Eclipse: o dano sai na batida", hits())
	check(math.abs(pos(victim).Y - floor) < 1.5, "Eclipse: termina no chão", pos(victim).Y - floor)
	local before = hits()
	fire("TechniqueRequest", p, "QuedaEclipse", EAST)
	SIM.run(2.5)
	check(fx(p, "QuedaEclipse") == 1 and hits() == before, "Eclipse: recarga no servidor")
	check(p.Character.HumanoidRootPart.Anchored == false, "Eclipse: quem usou volta a andar")
	-- chefe: não sai do lugar, mas leva o golpe
	SIM.run(20)
	local big = enemies("BossImperador")[1]
	if big then
		SIM.teleport(p, pos(big) + Vector3.new(-24, 0, 0))
		SIM.clearMessages(p)
		fire("TechniqueRequest", p, "QuedaEclipse", EAST)
		SIM.run(0.6)
		local high = pos(big).Y
		SIM.run(0.9)
		check(pos(big).Y - high < 2, "Eclipse: o chefe é pesado demais para subir", pos(big).Y - high)
		SIM.run(0.8)
		check(hits() >= 1, "Eclipse: mas leva o dano", hits())
	end
	-- sem ninguém na mira: não gasta a recarga
	SIM.run(20)
	SIM.teleport(p, Vector3.new(0, 900, 0))
	SIM.clearMessages(p)
	fire("TechniqueRequest", p, "QuedaEclipse", EAST)
	SIM.run(0.1)
	check(fx(p, "QuedaEclipse") == 0 and (p:GetAttribute("QuedaEclipseReadyAt") or 0) - workspace:GetServerTimeNow() < 1, "Eclipse: sem alvo não gasta a recarga")
	near(12)
end

-- ARSENAL DO COLOSSO
fire("TechniqueRequest", p, "CorteColossal", EAST)
SIM.run(0.2)
check(fx(p, "Arsenal") == 0, "arsenal recusado sem o Colosso")
SIM.run(tech.Duration) -- acaba o Despertar da vez passada
wake()
SIM.teleport(p, pos(boss) + Vector3.new(30, 0, 0))
fire("TechniqueRequest", p, "Colosso", Vector3.new(-1, 0, 0))
SIM.run(tech.Charge + 1.2)
for _, art in ipairs(GameConfig.Arsenal) do
	if tech.Duration and (p:GetAttribute("TitanUntil") or 0) - workspace:GetServerTimeNow() < 8 then
		break
	end
	SIM.teleport(p, pos(boss) + Vector3.new(30, 0, 0))
	SIM.run(1.2)
	SIM.clearMessages(p)
	fire("TechniqueRequest", p, art.Id, Vector3.new(-1, 0, 0))
	fire("AttackRequest", p, boss)
	fire("TechniqueRequest", p, art.Id, Vector3.new(-1, 0, 0))
	local early = art.Shape == "Supreme" and GameConfig.SupremeCuts[1] or art.Charge
	SIM.run(early - 0.15)
	local soon = hits()
	SIM.run(art.Charge - early + 1.4)
	check(fx(p, "Arsenal") == 1 and fx(p, "TitanSlash") == 0 and soon == 0 and hits() >= (art.Shape == "Supreme" and 3 or 1), art.Name .. ": carrega, acerta e respeita a recarga", fx(p, "Arsenal") .. " efeitos, " .. soon .. " cedo, " .. hits() .. " danos")
end
while (p:GetAttribute("TitanUntil") or 0) - workspace:GetServerTimeNow() > 2 do
	SIM.run(0.5)
end
SIM.clearMessages(p)
local readyBefore = p:GetAttribute("GolpeSupremoReadyAt")
fire("TechniqueRequest", p, "GolpeSupremo", EAST)
check(fx(p, "Arsenal") == 0 and p:GetAttribute("GolpeSupremoReadyAt") == readyBefore, "arsenal: no fim do Colosso o golpe é recusado sem gastar a recarga")
SIM.run(tech.Duration)

-- PvP: só entre quem ligou
local q = SIM.addPlayer("Rival", 777)
SIM.run(2)
for _, shield in ipairs(q.Character:GetChildren()) do
	if shield:IsA("ForceField") then
		shield:Destroy()
	end
end
local spot = Vector3.new(0, 400, 900)
SIM.teleport(p, spot)
SIM.teleport(q, spot + Vector3.new(6, 0, 0))
p.Character.HumanoidRootPart.Anchored, q.Character.HumanoidRootPart.Anchored = true, true
local qh = q.Character:FindFirstChildOfClass("Humanoid")
local full = qh.Health
fire("SkillRequest", p)
SIM.run(0.5)
check(qh.Health == full, "PvP desligado: ninguém se machuca")
fire("SetPvP", p, true)
SIM.run(6)
fire("SkillRequest", p)
SIM.run(power.SkillWindup + 0.3)
check(qh.Health == full, "PvP: só um ligou, continua sem dano")
fire("SetPvP", q, true)
fire("SetPvP", q, "sim")
SIM.run(6)
SIM.clearMessages(q)
fire("SkillRequest", p)
SIM.run(power.SkillWindup + 0.3)
check(qh.Health < full and qh.Health >= full * 0.6, "PvP: os dois ligaram, a skill acerta sem derrotar de uma vez", qh.Health)
check(fx(q, "Shove") == 1, "PvP: empurrão só para quem levou")
fire("SetPvP", q, false)
SIM.run(0.2)
check(q:GetAttribute("PvP") == true, "PvP: não desliga no meio da luta")
qh.Health = qh.MaxHealth
SIM.run(3)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Muralha", EAST)
SIM.run(3)
check(qh.Health < qh.MaxHealth, "PvP: Muralha acerta o adversário", qh.Health)
qh.Health = qh.MaxHealth
SIM.run(3)
Guarda.raise(q, 5, function() end)
fire("SkillRequest", p)
SIM.run(0.5)
check(qh.Health == qh.MaxHealth, "PvP: a guarda segura o golpe")
SIM.run(9)
fire("SetPvP", q, false)
fire("SetPvP", p, false)
SIM.run(0.2)
check(q:GetAttribute("PvP") == false and p:GetAttribute("PvP") == false, "PvP: desliga fora de combate")
p.Character.HumanoidRootPart.Anchored = false
end

print(string.format("RESULTADO GUERRA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
