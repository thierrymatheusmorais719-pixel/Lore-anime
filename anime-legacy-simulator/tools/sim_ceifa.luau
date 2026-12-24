-- Testes do poder Rei das Maldições: servidor REAL e cliente REAL no simulador.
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
fire("TechniqueRequest", p, "Lanterna", Vector3.new(1, 0, 0))
fire("TechniqueRequest", p, "Colheita", Vector3.new(1, 0, 0))
SIM.run(1)
check(fx(p, "Lanterna") == 0 and fx(p, "Colheita") == 0, "sem o poder equipado, o servidor recusa as técnicas")
DM.givePower(p, "CeifaLunar")
DM.equipPower(p, "CeifaLunar")
d.Ki = 0
SIM.run(0.2)
fire("TechniqueRequest", p, "Repulsao", Vector3.new(1, 0, 0))
check(fx(p, "Repulsao") == 0, "técnica do outro poder recusada")
check(p.Character:FindFirstChild("InfinityVeil") == nil, "não herda o Véu do Infinito")
local power = GameConfig.getPower("CeifaLunar")

local cap = enemies("CapitaoEspiritual")[1]
local function hits()
	return #SIM.messages(p, "DamageIndicator")
end
SIM.teleport(p, pos(cap) + Vector3.new(-12, 0, 0))
SIM.clearMessages(p)
fire("SkillRequest", p)
check(fx(p, "Skill") == 1 and hits() >= 1, "Desmantelar: efeito e dano")
fire("SkillRequest", p)
check(fx(p, "Skill") == 1, "Desmantelar: recarga no servidor")

cap = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(cap) + Vector3.new(-22, 0, 0))
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Lanterna", Vector3.new(1, 0, 0))
SIM.run(0.3)
check(fx(p, "Lanterna") == 1 and hits() == 0, "Fuga: sem dano antes de cair")
SIM.run(1)
check(hits() >= 1, "Fuga: dano ao cair")
fire("TechniqueRequest", p, "Lanterna", Vector3.new(1, 0, 0))
fire("TechniqueRequest", p, "Lanterna", Vector3.new(0 / 0, 0, 0))
check(fx(p, "Lanterna") == 1, "Fuga: recarga e direção inválida")

SIM.run(8)
cap = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(cap) + Vector3.new(-30, 0, 0))
SIM.clearMessages(p)
fire("UltimateRequest", p, Vector3.new(1, 0, 0))
SIM.run(0.8)
check(fx(p, "Merge") == 1 and hits() == 0, "Corte: carrega antes de sair")
SIM.run(1.2)
check(hits() >= 1, "Corte: dano quando a lua passa")

local boss = enemies("BossImperador")[1]
SIM.teleport(p, pos(boss) + Vector3.new(14, 0, 0))
SIM.run(2)
local tech = power.Techniques[2]
fire("TechniqueRequest", p, "Colheita", Vector3.new(-1, 0, 0))
SIM.run(1 + tech.Charge)
local held = pos(boss)
SIM.clearMessages(p)
SIM.run(tech.Duration - 1.5)
check(flat(pos(boss), held) < 0.1 and fx(p, "BossSlam") == 0, "Domínio: o boss não anda nem ataca")
check(hits() >= 10 and hits() <= 14, "Domínio: dano em pulsos", hits())
SIM.run(1.5)
SIM.clearMessages(p)
SIM.run(3)
check(hits() == 0, "Domínio: acaba no tempo")
fire("TechniqueRequest", p, "Colheita", Vector3.new(-1, 0, 0))
check(fx(p, "Colheita") == 0, "Domínio: recarga de 60 s no servidor")
SIM.run(60)
SIM.teleport(p, pos(boss) + Vector3.new(14, 0, 0))
fire("TechniqueRequest", p, "Colheita", Vector3.new(-1, 0, 0))
SIM.run(1 + tech.Charge)
SIM.teleport(p, pos(boss) + Vector3.new(500, 0, 0))
SIM.run(1)
check(fx(p, "DomainEnd") == 1, "Domínio: acaba se o dono sair")

-- cliente
SIM.teleport(p, Vector3.new(0, 4, 60))
local pg = SIM.setupClient(p)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(30)
local b1, b2 = pg.MainHUD:FindFirstChild("SlotX", true), pg.MainHUD:FindFirstChild("SlotC", true)
check(b1.Visible and b2.Visible and string.find(b1.Nome.Text, "Fuga") ~= nil, "botões aparecem: " .. b1.Nome.Text .. " | " .. b2.Nome.Text)
local root = p.Character.HumanoidRootPart
local folder = workspace.LocalFx
SIM.frames(400)
SIM.clearMessages(p)
b1.Activated:Fire()
SIM.frames(3)
check(fx(p, "Lanterna") == 1, "botão da Lanterna funciona")
SIM.frames(400)
for _, kind in ipairs({ "Skill", "Lanterna", "Merge" }) do
	Remotes.PowerEffect:FireClient(p, p, "CeifaLunar", kind, root.Position, Vector3.new(kind == "Lanterna" and 30 or 1, 0, 0))
	SIM.frames(kind == "Merge" and 75 or 30)
	check(#folder:GetChildren() > 5, kind .. ": efeito na tela")
	SIM.frames(620)
	check(#folder:GetChildren() == 0, kind .. ": efeitos somem", (function() local o = {} for _, c in ipairs(folder:GetChildren()) do local k = c:GetChildren()[1] table.insert(o, c.Name .. ":" .. (k and k.ClassName .. "/" .. #c:GetDescendants() or "") .. tostring(c.Position)) end return table.concat(o, " ") end)())
end
local function hidden()
	local n = 0
	for _, x in ipairs(workspace.Islands:GetDescendants()) do
		if x:IsA("BasePart") and (x.LocalTransparencyModifier or 0) > 0 then
			n += 1
		end
	end
	return n
end
Remotes.PowerEffect:FireClient(p, p, "CeifaLunar", "Colheita", root.Position, Vector3.new(1, 0, 0))
SIM.frames(120)
check(hidden() > 10, "Domínio: o cenário some por dentro", hidden())
print("  objetos do Domínio: " .. #folder:GetDescendants())
local function settle() -- um golpe de bandido no jogador, bem nesta hora, deixa uma onda curta na tela: espera ela acabar
	for _ = 1, 300 do
		if #folder:GetChildren() == 0 then
			return
		end
		SIM.frames(1)
	end
end
SIM.frames(math.floor((tech.Duration + 3) * 60))
settle()
check(hidden() == 0 and #folder:GetChildren() == 0, "Domínio: cenário volta e nada sobra", hidden() .. "/" .. #folder:GetChildren())
Remotes.PowerEffect:FireClient(p, p, "CeifaLunar", "Colheita", root.Position, Vector3.new(1, 0, 0))
SIM.frames(120)
Remotes.PowerEffect:FireClient(p, p, "CeifaLunar", "DomainEnd", root.Position)
SIM.frames(700)
settle()
check(hidden() == 0 and #folder:GetChildren() == 0, "Domínio interrompido: tudo volta", (function() local o = {} for _, c in ipairs(folder:GetChildren()) do local k = c:GetChildren()[1] table.insert(o, c.Name .. ":" .. (k and k.ClassName .. "/" .. #c:GetDescendants() or "") .. tostring(c.Position)) end return table.concat(o, " ") end)())

print(string.format("RESULTADO CEIFA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
