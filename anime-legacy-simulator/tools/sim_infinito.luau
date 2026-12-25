-- COM PODERES APOSENTADOS
-- Testes do poder Infinito Celeste: servidor REAL e cliente REAL no simulador.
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

local p = SIM.addPlayer("Tester", 501)
SIM.run(2)
for _, island in ipairs(require(game:GetService("ReplicatedStorage").Modules.GameConfig).Islands) do -- a luta do teste é no Templo
	require(game:GetService("ServerScriptService").Core.DataManager).unlockIsland(p, island.Id)
end
local d = DM.get(p)
check(d.EquippedPower == GameConfig.DefaultPowerId, "fora do Studio ninguém ganha o poder de teste", d.EquippedPower)
SIM.clearMessages(p)
fire("TechniqueRequest", p, "Repulsao", Vector3.new(1, 0, 0))
fire("TechniqueRequest", p, "Dominio", Vector3.new(1, 0, 0))
SIM.run(1)
check(fx(p, "Repulsao") == 0 and fx(p, "Dominio") == 0, "sem o poder equipado, o servidor recusa as técnicas")

DM.givePower(p, "InfinitoCeleste")
DM.equipPower(p, "InfinitoCeleste")
p:SetAttribute("Awakened", true)
p:SetAttribute("Awakened", false)
SIM.run(0.2)
check(p.Character:FindFirstChild("InfinityVeil") ~= nil and p.Character.InfinityVeil.Visible == false, "Véu Infinito: ForceField invisível no personagem")

-- Véu Infinito
local radius = GameConfig.getPower("InfinitoCeleste").InfinityRadius
local bandit = enemies("Bandido")[1]
SIM.teleport(p, pos(bandit) + Vector3.new(20, 0, 0))
SIM.clearMessages(p)
local closest = math.huge
for _ = 1, 80 do
	SIM.run(0.1)
	for _, e in ipairs(enemies("Bandido")) do
		closest = math.min(closest, (pos(e) - pos(p.Character)).Magnitude)
	end
end
check(closest >= radius and closest < radius + 6, "inimigo persegue, mas para antes de encostar", closest)
check(fx(p, "Infinity") >= 1, "onda do Véu aparece quando o inimigo é parado")

-- Atração
local function center(e)
	return pos(e)
end
bandit = enemies("Bandido")[1]
SIM.teleport(p, center(bandit) + Vector3.new(-26, 0, 0))
p.Character:PivotTo(CFrame.lookAt(pos(p.Character), pos(p.Character) + Vector3.new(1, 0, 0)))
SIM.clearMessages(p)
fire("SkillRequest", p)
local n, msg = fx(p, "Pull")
check(n == 1, "Azul: efeito enviado")
local spot = msg and msg[4]
local before = flat(pos(bandit), spot)
SIM.run(0.75)
check(flat(pos(bandit), spot) < 3.5 and flat(pos(bandit), spot) < before, "Azul: puxa o inimigo para a esfera", flat(pos(bandit), spot))
local early = #SIM.messages(p, "DamageIndicator")
SIM.run(0.3)
check(early == 0 and #SIM.messages(p, "DamageIndicator") >= 1, "Azul: o dano sai na implosão", early)
fire("SkillRequest", p)
check(fx(p, "Pull") == 1, "Azul: recarga no servidor")

-- Repulsão (num inimigo que aguenta o golpe)
d.Ki = 0
local cap = enemies("CapitaoEspiritual")[1]
SIM.teleport(p, pos(cap) + Vector3.new(-22, 0, 0))
SIM.clearMessages(p)
local at = pos(cap)
fire("TechniqueRequest", p, "Repulsao", Vector3.new(1, 0, 0))
n, msg = fx(p, "Repulsao")
check(n == 1 and msg[5].Magnitude < 40, "Vermelho: a esfera para no primeiro inimigo", msg and msg[5].Magnitude)
SIM.run(0.3)
check(#SIM.messages(p, "DamageIndicator") == 0, "Vermelho: sem dano antes de a esfera chegar")
SIM.run(1)
check(#SIM.messages(p, "DamageIndicator") >= 1 and pos(cap).X > at.X + 8, "Vermelho: dano e empurrão", pos(cap).X - at.X)
local home = math.huge
for _, s in ipairs(workspace.Islands.Templo.EnemySpawns:GetChildren()) do
	home = math.min(home, flat(pos(cap), s.Position))
end
check(home <= 46, "Vermelho: não joga ninguém para fora da ilha", home)
fire("TechniqueRequest", p, "Repulsao", Vector3.new(1, 0, 0))
fire("TechniqueRequest", p, "Repulsao", Vector3.new(0 / 0, 0, 0))
fire("TechniqueRequest", p, { "x" }, "lixo")
fire("TechniqueRequest", p, "NaoExiste")
check(fx(p, "Repulsao") == 1, "recarga da técnica e pedidos inválidos recusados")

-- Vazio Roxo
check(GameConfig.getPower("InfinitoCeleste").UltimateName == "Vazio Roxo", "o golpe final se chama Vazio Roxo")
SIM.teleport(p, pos(cap) + Vector3.new(-30, 0, 0))
SIM.clearMessages(p)
fire("UltimateRequest", p, Vector3.new(1, 0, 0))
SIM.run(1)
check(p.Character.HumanoidRootPart.Anchored == true, "Vazio Roxo: quem usa fica parado na carga")
SIM.run(1.5)
check(fx(p, "Merge") == 1 and #SIM.messages(p, "DamageIndicator") == 0, "Vazio Roxo: carrega antes de sair")
SIM.run(1.4)
check(p.Character.HumanoidRootPart.Anchored == false, "Vazio Roxo: depois do disparo volta a andar")
check(#SIM.messages(p, "DamageIndicator") >= 1, "Vazio Roxo: dano quando a esfera passa")

-- Domínio com o boss dentro
local boss = enemies("BossImperador")[1]
SIM.teleport(p, pos(boss) + Vector3.new(14, 0, 0))
SIM.run(2)
SIM.clearMessages(p)
local tech = GameConfig.getPower("InfinitoCeleste").Techniques[2]
fire("TechniqueRequest", p, "Dominio", Vector3.new(-1, 0, 0))
SIM.run(tech.Charge * 0.8)
check(fx(p, "Dominio") == 1 and #SIM.messages(p, "DamageIndicator") == 0 and p.Character.HumanoidRootPart.Anchored, "Domínio: primeiro o sinal de mão, parado e sem dano")
SIM.run(1 + tech.Charge * 0.2)
local held = pos(boss)
SIM.clearMessages(p)
SIM.run(tech.Duration - 1.5)
check(flat(pos(boss), held) < 0.1, "Domínio: o boss não anda", flat(pos(boss), held))
check(fx(p, "BossSlam") == 0, "Domínio: o boss não consegue dar a pancada")
local hits = #SIM.messages(p, "DamageIndicator")
check(tech.Duration >= 15 and hits >= 2 * (tech.Duration - 1.5) - 3 and hits <= 2 * (tech.Duration - 1.5) + 1, "Domínio: dura pelo menos 15 s, com dano em pulsos até o fim", hits)
SIM.run(1.5)
SIM.clearMessages(p)
SIM.run(3)
check(#SIM.messages(p, "DamageIndicator") == 0, "Domínio: acaba no tempo")
fire("TechniqueRequest", p, "Dominio", Vector3.new(-1, 0, 0))
check(fx(p, "Dominio") == 0, "Domínio: recarga de 60 s no servidor")
SIM.run(60)
SIM.teleport(p, pos(boss) + Vector3.new(14, 0, 0))
fire("TechniqueRequest", p, "Dominio", Vector3.new(-1, 0, 0))
SIM.run(1 + tech.Charge)
SIM.teleport(p, pos(boss) + Vector3.new(500, 0, 0))
SIM.run(1)
check(fx(p, "DomainEnd") == 1, "Domínio: acaba se o dono sair")

-- cliente: botões, bloqueio do empurrão e efeitos
SIM.teleport(p, Vector3.new(0, 4, 60))
local pg = SIM.setupClient(p)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(30)
local hud = pg.MainHUD
local b1, b2 = hud:FindFirstChild("SlotX", true), hud:FindFirstChild("SlotC", true)
check(b1.Visible and b2.Visible and string.find(b1.Nome.Text, "Vermelho") ~= nil, "botões das técnicas aparecem: " .. b1.Nome.Text .. " | " .. b2.Nome.Text)
local root = p.Character.HumanoidRootPart
root.AssemblyLinearVelocity = Vector3.zero
Remotes.PowerEffect:FireClient(p, nil, "", "BossSlam", root.Position + Vector3.new(-5, -3, 0), Vector3.new(28, 90, 0))
SIM.frames(2)
check(root.AssemblyLinearVelocity.Magnitude < 0.01, "Véu Infinito: a pancada do boss não empurra")
local folder = workspace.LocalFx
-- inimigos por perto seguem batendo (efeitos curtos, por sorteio): esquecido é o que ainda existe 4 segundos depois
local function forgotten()
	local before, left = folder:GetChildren(), 0
	SIM.frames(240)
	for _, thing in ipairs(before) do
		if thing.Parent then
			left += 1
			print("  esquecido: " .. thing.Name)
		end
	end
	return left
end
GameConfig.getPower("InfinitoCeleste").InfinityRadius = nil -- só para os bandidos por perto não criarem ondas novas
SIM.frames(260)
check(forgotten() == 0, "efeito do Véu some sozinho", #folder:GetChildren())
SIM.clearMessages(p)
b1.Activated:Fire()
SIM.frames(3)
check(fx(p, "Repulsao") == 1, "botão da Repulsão funciona")
SIM.frames(30)
check(#folder:GetChildren() > 5, "efeito da Repulsão na tela")
SIM.frames(960)
check(forgotten() == 0, "Repulsão: efeitos somem", #folder:GetChildren())
for _, kind in ipairs({ "Pull", "Merge" }) do
	Remotes.PowerEffect:FireClient(p, p, "InfinitoCeleste", kind, root.Position, Vector3.new(1, 0, 0))
	SIM.frames(45)
	check(#folder:GetChildren() > 5, kind .. ": efeito na tela")
	SIM.frames(if kind == "Merge" then 1260 else 900)
	check(forgotten() == 0, kind .. ": efeitos somem", #folder:GetChildren())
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
-- sinal de mão com dedos e viagem pelo vazio (o campo de visão estica)
local body = p.Character
local r15 = SIM.makeR15(1)
r15.Name = p.Name
r15.Parent = workspace
r15:PivotTo(root.CFrame)
p.Character = r15
SIM.frames(400) -- o módulo prepara as malhas
local cam = workspace.CurrentCamera
local rest = cam.FieldOfView
Remotes.PowerEffect:FireClient(p, p, "InfinitoCeleste", "Dominio", r15.HumanoidRootPart.Position, Vector3.new(1, 0, 0))
SIM.frames(40)
local sign = r15:FindFirstChild("SignHand")
check(sign and sign.ClassName == "MeshPart" and r15.RightHand.LocalTransparencyModifier == 1, "Domínio: a mão com dedos entra no lugar da mão do avatar")
check(sign and sign.Weld.Part0 == r15.RightHand and sign.Color == r15.RightHand.Color, "Domínio: a mão fica presa no punho, na cor da pele")
check(cam.FieldOfView < rest - 15 and #folder:GetChildren() < 5, "Domínio: câmera de perto nos dedos antes da cúpula", cam.FieldOfView)
local widest = 0
for i = 1, 260 do
	SIM.frames(1)
	if cam.FieldOfView > widest then
		widest = cam.FieldOfView
	end
end
check(widest > 112 and widest <= 120, "Infinito: o campo de visão estica na viagem até o vazio", string.format("%.0f -> %.0f", rest, widest))
SIM.frames(120)
check(math.abs(cam.FieldOfView - rest) < 0.5, "Infinito: o campo de visão volta ao normal", cam.FieldOfView)
check(not r15:FindFirstChild("SignHand") and r15.RightHand.LocalTransparencyModifier == 0, "Domínio: a mão do avatar volta")
SIM.frames(1000)
check(forgotten() == 0, "Domínio com sinal: nada sobra", #folder:GetChildren())
-- interrompido no meio do sinal: a cúpula não abre
Remotes.PowerEffect:FireClient(p, p, "InfinitoCeleste", "Dominio", r15.HumanoidRootPart.Position, Vector3.new(1, 0, 0))
SIM.frames(50)
Remotes.PowerEffect:FireClient(p, p, "InfinitoCeleste", "DomainEnd", root.Position)
SIM.frames(120)
local dome = false
for _, x in ipairs(folder:GetChildren()) do
	dome = dome or (x:IsA("BasePart") and x.Size.X > 40)
end
check(not dome, "Domínio interrompido no sinal: não abre")
SIM.frames(300)
r15:Destroy()
p.Character = body
Remotes.PowerEffect:FireClient(p, p, "InfinitoCeleste", "Dominio", root.Position, Vector3.new(1, 0, 0))
SIM.frames(200)
check(hidden() > 10, "Domínio: o cenário some por dentro da cúpula", hidden())
print("  objetos do Domínio: " .. #folder:GetDescendants())
SIM.frames(math.floor((tech.Duration + 3) * 60))
check(hidden() == 0 and forgotten() == 0, "Domínio: cenário volta e a cúpula some", hidden() .. "/" .. #folder:GetChildren())
Remotes.PowerEffect:FireClient(p, p, "InfinitoCeleste", "Dominio", root.Position, Vector3.new(1, 0, 0))
SIM.frames(200)
Remotes.PowerEffect:FireClient(p, p, "InfinitoCeleste", "DomainEnd", root.Position)
SIM.frames(200)
check(hidden() == 0, "Domínio interrompido: cenário volta", hidden())
SIM.frames(500)
check(forgotten() == 0, "Domínio interrompido: nada sobra", #folder:GetChildren())

print(string.format("RESULTADO INFINITO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
