-- Testes do poder Guerra Índigo: servidor REAL e cliente REAL no simulador.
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
local DM = require(game:GetService("ServerScriptService").DataManager)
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
	require(game:GetService("ServerScriptService").DataManager).unlockIsland(p, island.Id)
end
local d = DM.get(p)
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
check(fx(p, "Skill") == 1 and hits() >= 1, "Mar de Chamas: efeito e dano")
fire("SkillRequest", p)
check(fx(p, "Skill") == 1, "Mar de Chamas: recarga no servidor")

cap = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(cap) + Vector3.new(-26, 0, 0))
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Estrela", Vector3.new(1, 0, 0))
SIM.run(0.7)
check(fx(p, "Estrela") == 1 and hits() == 0, "Estrela Cadente: sem dano antes de cair")
SIM.run(1)
check(hits() >= 1, "Estrela Cadente: dano ao cair")
fire("TechniqueRequest", p, "Estrela", Vector3.new(1, 0, 0))
fire("TechniqueRequest", p, "Estrela", Vector3.new(0 / 0, 0, 0))
check(fx(p, "Estrela") == 1, "Estrela Cadente: recarga e direção inválida")

SIM.run(10)
cap = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(cap) + Vector3.new(-40, 0, 0))
SIM.clearMessages(p)
fire("UltimateRequest", p, Vector3.new(1, 0, 0))
SIM.run(1.1)
check(fx(p, "Merge") == 1 and hits() == 0, "Corte do Horizonte: carrega antes de sair")
SIM.run(1.2)
check(hits() >= 1, "Corte do Horizonte: dano quando a lâmina passa")

local boss = enemies("BossImperador")[1]
SIM.teleport(p, pos(boss) + Vector3.new(30, 0, 0))
SIM.run(1)
SIM.clearMessages(p)
fire("AttackRequest", p, boss)
SIM.run(0.8)
check(fx(p, "TitanSlash") == 0 and hits() == 0, "sem o Colosso, o clique não alcança 30 studs")
fire("TechniqueRequest", p, "Colosso", Vector3.new(-1, 0, 0))
fire("AttackRequest", p, boss)
SIM.run(0.5)
check(fx(p, "Colosso") == 1 and fx(p, "TitanSlash") == 0, "Colosso: não corta enquanto faz o sinal")
SIM.run(tech.Charge + 1)
check((p:GetAttribute("TitanUntil") or 0) > workspace:GetServerTimeNow(), "Colosso: em campo")
SIM.clearMessages(p)
fire("AttackRequest", p, boss)
check(fx(p, "TitanSlash") == 1 and hits() == 0, "Colosso: o corte começa antes do dano")
for _ = 1, 20 do
	fire("AttackRequest", p, boss)
end
check(fx(p, "TitanSlash") == 1, "Colosso: autoclicker não acelera os cortes", fx(p, "TitanSlash"))
SIM.run(0.5)
check(hits() == 1, "Colosso: o corte acerta a 30 studs", hits())
SIM.clearMessages(p)
SIM.teleport(p, pos(boss) + Vector3.new(90, 0, 0))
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
check(swings >= 4 and swings <= 6, "Colosso: 4 segundos clicando sem parar", swings .. " cortes")
SIM.run(tech.Duration)
check(fx(p, "TitanEnd") == 1 and p:GetAttribute("TitanUntil") == 0, "Colosso: acaba no tempo")
SIM.clearMessages(p)
fire("AttackRequest", p, boss)
SIM.run(0.6)
check(fx(p, "TitanSlash") == 0, "depois dele o clique volta a ser soco")
fire("TechniqueRequest", p, "Colosso", Vector3.new(-1, 0, 0))
check(fx(p, "Colosso") == 0, "Colosso: recarga no servidor")
SIM.run(tech.Cooldown)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Colosso", Vector3.new(-1, 0, 0))
SIM.run(tech.Charge + 1)
DM.equipPower(p, "AuraIniciante")
SIM.run(0.5)
check(fx(p, "TitanEnd") == 1, "Colosso: trocar de poder encerra")
fire("AttackRequest", p, boss)
check(fx(p, "TitanSlash") == 0, "e não sobra corte nenhum")
DM.equipPower(p, "GuerraIndigo")

-- cliente (com um corpo R15 inteiro, para ver a pose)
local pg = SIM.setupClient(p)
p.Character:Destroy()
local avatar = SIM.makeR15(1)
avatar.Name = p.Name
avatar.Parent = workspace
avatar:PivotTo(CFrame.new(0, 4, 60))
p.Character = avatar
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(400)
local b1, b2 = pg.MainHUD:FindFirstChild("TechniqueButton1", true), pg.MainHUD:FindFirstChild("TechniqueButton2", true)
check(b1.Visible and b2.Visible and string.find(b2.Text, "Colosso") ~= nil, "botões aparecem: " .. b1.Text .. " | " .. b2.Text)
local root = p.Character.HumanoidRootPart
local folder = workspace.LocalFx
for _, kind in ipairs({ "Skill", "Estrela", "Merge" }) do
	Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", kind, root.Position, Vector3.new(kind == "Estrela" and 40 or 1, 0, 0))
	SIM.frames(kind == "Merge" and 100 or 40)
	check(#folder:GetChildren() > 5, kind .. ": efeito na tela")
	if kind == "Merge" then
		check(folder:FindFirstChild("Colosso") ~= nil, "Corte do Horizonte: o colosso aparece para o golpe")
	end
	SIM.frames(600)
	check(#folder:GetChildren() == 0, kind .. ": efeitos somem", #folder:GetChildren())
end
local zoom = p.CameraMaxZoomDistance
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "Colosso", root.Position, Vector3.new(1, 0, 0))
SIM.frames(75 + 110)
local body = folder:FindFirstChild("Colosso")
local meshes = 0
for _, x in ipairs(body and body:GetChildren() or {}) do
	if x:IsA("BasePart") then
		meshes += 1
	end
end
check(meshes == 15, "Colosso: corpo inteiro na tela", meshes)
local core = require(RS.Modules.Colosso).core(p)
check(core and core.Y - root.Position.Y > 25, "Colosso: o peito fica lá no alto", core and core.Y - root.Position.Y)
local lift = p.Character.LowerTorso.Root.Transform.Position.Y
check(lift > 25, "o avatar flutua no peito, sem sair do chão para o servidor", lift)
local blade = body.RSword.Position
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "TitanSlash", root.Position, Vector3.new(1, 0, 0), 1)
SIM.frames(21)
check((body.RSword.Position - blade).Magnitude > 8, "Colosso: a espada desce no corte", (body.RSword.Position - blade).Magnitude)
print("  objetos com o Colosso em campo: " .. #folder:GetDescendants())
SIM.frames(300)
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "TitanEnd", root.Position)
SIM.frames(600)
check(#folder:GetChildren() == 0, "Colosso: tudo some no fim", #folder:GetChildren())
check(p.CameraMaxZoomDistance == zoom and p.Character.LowerTorso.Root.Transform.Position.Y < 1, "a câmera e o avatar voltam ao normal")
-- só a peça de sobra dos efeitos é apagada: outro colosso pode ser chamado em seguida
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "Colosso", root.Position, Vector3.new(1, 0, 0))
SIM.frames(30)
Remotes.PowerEffect:FireClient(p, p, "GuerraIndigo", "TitanEnd", root.Position)
SIM.frames(500)
check(folder:FindFirstChild("Colosso") == nil, "interrompido no sinal de mão, ele não aparece")

print(string.format("RESULTADO GUERRA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
