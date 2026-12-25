-- COM PODERES APOSENTADOS
-- Testes do poder Regente do Crepúsculo: servidor REAL e cliente REAL no simulador.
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
local LegiaoConfig = require(RS.Modules.LegiaoConfig)
local LegiaoPoses = require(RS.Modules.LegiaoPoses)
check(#GameConfig.validate() == 0, "configuração válida (chances somam 100)", GameConfig.validate()[1])
local wrong = LegiaoPoses.validate()
check(#wrong == 0, "todo golpe tem animação e bate na mesma hora do dano", table.concat(wrong, " | "))
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
local Stamina = require(game:GetService("ServerScriptService").Combat.Stamina)
local Remotes = RS.Remotes
local ID = "RegenteCrepusculo"
local function cast(p, id, dir)
	Remotes.TechniqueRequest.OnServerEvent:Fire(p, id, dir or Vector3.new(1, 0, 0))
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
local function pos(m)
	return m.HumanoidRootPart.Position
end
local function units(p, leaving)
	local n, kinds = 0, {}
	for _, u in ipairs(workspace.Legiao:GetChildren()) do
		if u:GetAttribute("Owner") == p.UserId and (leaving or not u:GetAttribute("Leaving")) then
			n += 1
			kinds[u.Name] = (kinds[u.Name] or 0) + 1
		end
	end
	return n, kinds
end
local function rest(p) -- recarrega fôlego e tempos de espera
	SIM.run(1)
	Stamina.spend(p, -300)
end
local function hits(p)
	return #SIM.messages(p, "DamageIndicator")
end

local p = SIM.addPlayer("Tester", 502)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do
	DM.unlockIsland(p, island.Id)
end
cast(p, "Legiao")
SIM.run(1.5)
check(units(p) == 0 and fx(p, "Legiao") == 0, "sem o poder equipado o servidor recusa")
DM.givePower(p, ID)
DM.equipPower(p, ID)
SIM.run(0.3)
local cap = enemies("CapitaoEspiritual")[1]
local GROUND = pos(cap).Y - 3
table.insert(SIM.groundPlanes, { y = GROUND, center = pos(cap), radius = 400 }) -- o simulador não tem o chão das ilhas
SIM.teleport(p, pos(cap) + Vector3.new(-30, 0, 0))
SIM.run(0.5)
local first = {}

-- X: esquadrão
local before = Stamina.get and Stamina.get(p) or p:GetAttribute("Stamina")
SIM.clearMessages(p)
cast(p, "Legiao")
cast(p, "Legiao")
SIM.run(0.3)
check(fx(p, "Legiao") == 1, "Legião: pedido repetido não passa (recarga no servidor)", fx(p, "Legiao"))
check(units(p) == 0, "Legião: ninguém aparece antes do gesto acabar")
SIM.run(0.8)
local n, kinds = units(p)
check(n == 4 and kinds.Sentinela and kinds.Punho and kinds.Baluarte and kinds.Augure, "Legião: quatro guerreiros diferentes em campo", n)
local after = Stamina.get and Stamina.get(p) or p:GetAttribute("Stamina")
check(after and before and after < before - 30, "Legião: gasta energia", tostring(before) .. " -> " .. tostring(after))
for _, u in ipairs(workspace.Legiao:GetChildren()) do
	first[u.Name] = u.Position
end
check(hits(p) == 0, "Legião: não batem enquanto estão chegando", hits(p))
SIM.run(6)
check(hits(p) >= 4, "Legião: acham o inimigo sozinhos e batem", hits(p))
local acted, walked = {}, 0
for _, u in ipairs(workspace.Legiao:GetChildren()) do
	acted[u.Name] = u:GetAttribute("Act")
	walked += if first[u.Name] and (first[u.Name] - u.Position).Magnitude > 4 then 1 else 0
	check(u.Anchored and not u.CanCollide and not u.CanQuery and u.Transparency == 1, u.Name .. ": peça do servidor invisível e sem colisão")
end
check(acted.Sentinela and acted.Punho and acted.Baluarte and acted.Augure, "Legião: os quatro lutaram")
check(walked >= 3, "Legião: andam até o inimigo", walked)
-- não entram no chão nem voam
local worst = 0
for _ = 1, 30 do
	SIM.run(0.2)
	for _, u in ipairs(workspace.Legiao:GetChildren()) do
		worst = math.max(worst, math.abs(u.Position.Y - GROUND))
	end
end
check(worst < 1.5, "Legião: os pés ficam no chão", worst)

SIM.groundPlanes[1].radius = 60 -- beirada: depois dali é vazio
SIM.teleport(p, SIM.groundPlanes[1].center + Vector3.new(54, 3, 0))
SIM.run(3)
local out = 0
for _, u in ipairs(workspace.Legiao:GetChildren()) do
	out = math.max(out, ((u.Position - SIM.groundPlanes[1].center) * Vector3.new(1, 0, 1)).Magnitude)
end
check(out <= 62, "Legião: não andam para fora da ilha", out)
SIM.groundPlanes[1].radius = 400

-- Cerco
rest(p)
local foe = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(foe) + Vector3.new(-20, 0, 0))
SIM.run(0.4)
SIM.clearMessages(p)
if units(p) > 0 then
	cast(p, "Cerco")
	SIM.run(0.2)
	local dived = 0
	for _, u in ipairs(workspace.Legiao:GetChildren()) do
		dived += if u:GetAttribute("Dive") then 1 else 0
	end
	check(fx(p, "Cerco") == 1 and dived >= 3, "Cerco: todos mergulham até o alvo", dived)
	SIM.run(2)
	check(hits(p) >= 3 or not foe:GetAttribute("Alive"), "Cerco: atacam juntos ou derrubam o alvo", hits(p))
end
SIM.run(24)
check(units(p) == 0, "Legião: vão embora quando o tempo acaba", units(p))
check(#workspace.Legiao:GetChildren() == 0, "Legião: nenhuma peça sobra no servidor")
rest(p)
SIM.clearMessages(p)
cast(p, "Cerco")
SIM.run(0.2)
check(fx(p, "Cerco") == 0, "Cerco: sem legião em campo não faz nada")

-- Vésper
rest(p)
foe = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(foe) + Vector3.new(-26, 0, 0))
SIM.clearMessages(p)
cast(p, "ChamarVesper")
SIM.run(2)
local _, k2 = units(p)
check(k2.Vesper == 1 and hits(p) == 0, "Vésper: chega e ainda não luta")
SIM.run(9)
check(hits(p) >= 3, "Vésper: luta sozinho", hits(p))
DM.equipPower(p, GameConfig.DefaultPowerId)
SIM.run(0.4)
check(units(p) == 0, "trocou de poder: Vésper se desfaz")
SIM.run(2)
DM.equipPower(p, ID)
SIM.run(60)

-- Soberania
rest(p)
foe = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(foe) + Vector3.new(-12, 0, 0))
SIM.clearMessages(p)
cast(p, "Soberania")
SIM.run(2)
check(fx(p, "Soberania") == 1 and hits(p) == 0, "Soberania: sem dano durante a ativação", hits(p))
SIM.run(0.8)
n, kinds = units(p)
check(n == 7 and kinds.Vesper == 1, "Soberania: a corte inteira em campo", n)
check(hits(p) >= 1, "Soberania: a onda acerta quem está perto", hits(p))
local Legiao = require(game:GetService("ServerScriptService").Combat.Legiao)
check(Legiao.bonus(p) == LegiaoConfig.ReignDamage, "Soberania: dano maior enquanto dura")
SIM.run(5)
check(fx(p, "SoberaniaHora") >= 4, "Soberania: o mostrador bate a cada hora", fx(p, "SoberaniaHora"))
SIM.run(8)
local hours = fx(p, "SoberaniaHora")
SIM.run(4)
check(fx(p, "SoberaniaHora") == hours and hours <= LegiaoConfig.Arena.Time, "Soberania: o domínio fecha na hora", hours)
SIM.run(16)
check(fx(p, "SoberaniaFim") == 1 and units(p) == 0 and Legiao.bonus(p) == 1, "Soberania: tudo volta ao normal no fim", units(p))
SIM.run(90)
rest(p)
cast(p, "Soberania")
SIM.run(3)
p.Character.Humanoid.Health = 0
SIM.run(1)
check(units(p) == 0 and fx(p, "SoberaniaFim") >= 1, "morreu no meio: a corte vai embora", units(p))
SIM.run(12)

-- limites: muita gente ao mesmo tempo
local crowd = {}
for i = 1, 8 do
	local q = SIM.addPlayer("Regente" .. i, 900 + i)
	SIM.run(0.2)
	DM.givePower(q, ID)
	DM.equipPower(q, ID)
	crowd[i] = q
end
SIM.run(3)
for _, q in ipairs(crowd) do
	cast(q, "Soberania")
end
SIM.run(4)
local count = #workspace.Legiao:GetChildren()
check(count > 20 and count <= LegiaoConfig.MaxInServer, "limite de guerreiros no servidor respeitado", count)
for _, q in ipairs(crowd) do
	SIM.removePlayer(q)
end
SIM.run(3)
check(#workspace.Legiao:GetChildren() == 0, "quem sai leva os seus embora", #workspace.Legiao:GetChildren())

print(string.format("RESULTADO REGENTE: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
