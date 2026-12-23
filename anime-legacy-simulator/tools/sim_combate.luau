-- Testes do combate corpo a corpo, do fôlego e das barras: servidor REAL e cliente REAL no simulador.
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
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM = require(SSS.DataManager)
local Remotes = RS.Remotes
local function fire(name, who, ...)
	Remotes[name].OnServerEvent:Fire(who, ...)
end
local p = SIM.addPlayer("Lutador", 601)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do
	DM.unlockIsland(p, island.Id)
end
local function enemy(id)
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == id and m:GetAttribute("Alive") then
			return m
		end
	end
	return nil
end
local function at(m)
	return m.HumanoidRootPart.Position
end
local function count(name, kind)
	local n, last = 0, nil
	for _, m in ipairs(SIM.messages(p, name)) do
		if not kind or m[3] == kind then
			n, last = n + 1, m
		end
	end
	return n, last
end
local rajada, punho = GameConfig.getMove("Rajada"), GameConfig.getMove("PunhoRelampago")
local boss = enemy("BossImperador")
local function near(gap)
	SIM.teleport(p, at(boss) + V(gap, 0, 0))
end

-- sequência de quatro golpes
SIM.clearMessages(p)
local steps = {}
for _ = 1, 5 do
	near(9)
	fire("AttackRequest", p, boss)
	local _, m = count("PowerEffect", "Hit")
	table.insert(steps, m and m[5])
	SIM.run(0.4)
end
check(table.concat(steps, ",") == "1,2,3,4,1", "o servidor conta a sequência: direto, cruzado, gancho e final", table.concat(steps, ","))

-- Rajada
SIM.run(3)
near(9)
SIM.clearMessages(p)
p:SetAttribute("ki", nil)
local before = p:GetAttribute("Stamina")
fire("MoveRequest", p, "Rajada", V(-1, 0, 0))
check(count("PowerEffect", "Rajada") == 1, "Rajada: todos veem o golpe")
check(p:GetAttribute("Stamina") == before - rajada.Stamina, "Rajada: gasta fôlego", p:GetAttribute("Stamina"))
fire("MoveRequest", p, "Rajada", V(-1, 0, 0))
fire("MoveRequest", p, "PunhoRelampago", V(-1, 0, 0))
fire("UltimateRequest", p, V(-1, 0, 0))
check(count("PowerEffect", "Rajada") == 1 and count("PowerEffect", "PunhoRelampago") == 0 and count("PowerEffect", "Ultimate") == 0, "no meio da Rajada nenhum outro golpe comprido sai")
near(9)
SIM.run(rajada.Hits * rajada.Interval + rajada.FinisherDelay + 0.4)
local hits = count("DamageIndicator")
check(hits == rajada.Hits + 1, "Rajada: um dano por soco e mais o final", hits)
fire("MoveRequest", p, "Rajada", V(-1, 0, 0))
check(count("PowerEffect", "Rajada") == 1, "Rajada: recarga no servidor")

-- pedidos inválidos
SIM.run(10)
SIM.clearMessages(p)
fire("MoveRequest", p, "NaoExiste", V(1, 0, 0))
fire("MoveRequest", p, { "x" }, "lixo")
fire("MoveRequest", p, nil, nil)
check(#SIM.messages(p, "PowerEffect") == 0, "golpe que não existe é recusado")
SIM.teleport(p, at(boss) + V(200, 0, 0))
fire("MoveRequest", p, "Rajada", V(0 / 0, 0, 0))
SIM.run(3)
check(count("DamageIndicator") == 0, "de longe ninguém apanha")

-- Punho Relâmpago
SIM.run(12)
near(9)
SIM.clearMessages(p)
fire("MoveRequest", p, "PunhoRelampago", V(-1, 0, 0))
SIM.run(punho.Hits * punho.Interval + 0.2)
local punches = count("DamageIndicator")
SIM.run(punho.FinisherDelay + 0.3)
local total, last = count("DamageIndicator")
check(punches >= 5 and total > punches, "Punho Relâmpago: socos e depois a explosão", punches .. "/" .. total)
check(last and last[3] == "skill", "Punho Relâmpago: o final é o golpe grande")

-- sem fôlego
SIM.run(16)
SIM.clearMessages(p)
p:SetAttribute("Stamina", 9999) -- o cliente mentindo não muda nada: o valor de verdade fica no servidor
local Stamina = require(SSS.Stamina)
check(Stamina.spend(p, GameConfig.Stamina.Max) and not Stamina.spend(p, 40), "fôlego: não dá para gastar o que não tem")
fire("MoveRequest", p, "Rajada", V(-1, 0, 0))
check(count("PowerEffect", "Rajada") == 0, "sem fôlego o golpe não sai")
SIM.run(12)
check(p:GetAttribute("Stamina") == GameConfig.Stamina.Max, "o fôlego volta sozinho até encher", p:GetAttribute("Stamina"))

-- corrida
local hum = p.Character.Humanoid
hum.WalkSpeed, hum.Health, hum.MaxHealth = 16, 100, 100
hum.MoveDirection = V(1, 0, 0)
fire("SprintRequest", p, "sim")
SIM.run(0.5)
check(hum.WalkSpeed == 16, "corrida: pedido inválido é ignorado")
fire("SprintRequest", p, true)
SIM.run(1)
check(math.abs(hum.WalkSpeed - 16 * GameConfig.Stamina.SprintSpeed) < 0.01 and p:GetAttribute("Sprinting") == true, "corrida: fica mais rápido", hum.WalkSpeed)
check(p:GetAttribute("Stamina") < GameConfig.Stamina.Max - 10, "corrida: gasta fôlego", p:GetAttribute("Stamina"))
SIM.run(14)
check(p:GetAttribute("Stamina") < 30, "corrida: acaba o fôlego", p:GetAttribute("Stamina"))
fire("SprintRequest", p, false)
SIM.run(0.5)
check(hum.WalkSpeed == 16 and p:GetAttribute("Sprinting") == false, "corrida: soltou, volta a andar", hum.WalkSpeed)
SIM.run(12)

-- cliente com avatar R15
local old = p.Character
local avatar = SIM.makeR15(1)
avatar.Name = p.Name
avatar.Parent = workspace
p.Character = avatar
old:Destroy()
SIM.teleport(p, V(0, 4, 60))
local me = avatar:FindFirstChildOfClass("Humanoid")
me.Health, me.MaxHealth, me.MoveDirection = 75, 100, V(0, 0, 0)
local pg = SIM.setupClient(p)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then
		SIM.runScript(s)
	end
end
SIM.frames(90)
local hud = pg.MainHUD
local bars = hud:FindFirstChild("StatusBars", true)
local life, breath = bars.VidaBar, bars.StaminaBar
check(life.Value.Text == "75/100" and breath.Value.Text == "300/300", "barras: números certos", life.Value.Text .. " " .. breath.Value.Text)
check(life.Fill.Size.X.Scale < breath.Fill.Size.X.Scale and life.Fill.Size.X.Scale > 0.4, "barras: a energia acompanha a vida", life.Fill.Size.X.Scale)
check(life:FindFirstChild("Art") and life.Art.ImageContent ~= nil, "barras: moldura desenhada")
check(SIM.coreGui and SIM.coreGui.Health == false, "a vida padrão do Roblox some")
local folder = workspace.LocalFx
local function pose()
	local list = {}
	for _, j in ipairs(avatar:GetDescendants()) do
		if j:IsA("Motor6D") then
			list[j.Name] = j.Transform
		end
	end
	return list
end
local function differs(a, b)
	local n = 0
	for name, cf in pairs(a) do
		if (cf.LookVector - b[name].LookVector).Magnitude + (cf.UpVector - b[name].UpVector).Magnitude > 0.1 then
			n += 1
		end
	end
	return n
end
local function rest()
	for _, j in ipairs(avatar:GetDescendants()) do
		if j:IsA("Motor6D") then
			j.Transform = CFrame.new() -- no Roblox quem faz isto a cada quadro é o Animator
		end
	end
end
rest()
local seen = {}
for step = 1, 4 do
	Remotes.PowerEffect:FireClient(p, p, "", "Hit", at(avatar) + V(0, 0, -6), step)
	SIM.frames(9)
	seen[step] = pose()
	check(#folder:GetChildren() > 2, "golpe " .. step .. ": efeito na tela")
	SIM.frames(60)
	rest()
end
check(differs(seen[1], seen[2]) > 4 and differs(seen[2], seen[3]) > 4 and differs(seen[3], seen[4]) > 4, "os quatro golpes têm poses diferentes")
SIM.frames(240)
check(#folder:GetChildren() == 0, "golpes: efeitos somem", #folder:GetChildren())
for _, move in ipairs(GameConfig.Moves) do
	rest()
	local calm = pose()
	Remotes.PowerEffect:FireClient(p, p, "", move.Id, at(avatar), V(0, 0, -1))
	SIM.frames(math.floor((move.Hits * move.Interval + move.FinisherDelay) * 60 + 14))
	check(#folder:GetChildren() > 8 and differs(pose(), calm) > 4, move.Name .. ": pose e efeito na tela", #folder:GetChildren())
	SIM.frames(420)
	check(#folder:GetChildren() == 0, move.Name .. ": efeitos somem", #folder:GetChildren())
end
SIM.run(20)
SIM.clearMessages(p)
hud:FindFirstChild("MoveButton1", true).Activated:Fire()
SIM.frames(3)
check(count("PowerEffect", "Rajada") == 1, "botão da Rajada funciona")

-- câmera de cinema do Vazio Roxo: liga, e devolve a câmera no fim
SIM.run(20)
SIM.frames(300)
local CameraCine = require(RS.Modules.CameraCine)
local fov = workspace.CurrentCamera.FieldOfView
Remotes.PowerEffect:FireClient(p, p, "InfinitoCeleste", "Merge", at(avatar), V(0, 0, -1))
SIM.frames(60)
check(CameraCine.Active and SIM.renderSteps.CameraCine ~= nil, "Vazio Roxo: a câmera de cinema liga")
SIM.frames(500)
check(not CameraCine.Active and SIM.renderSteps.CameraCine == nil and math.abs(workspace.CurrentCamera.FieldOfView - fov) < 0.01, "Vazio Roxo: a câmera volta ao normal", workspace.CurrentCamera.FieldOfView)
check(game:GetService("Lighting"):FindFirstChild("VazioRoxoLuz") == nil, "Vazio Roxo: a luz do ambiente volta ao normal")
SIM.frames(200)
Remotes.PowerEffect:FireClient(p, p, "InfinitoCeleste", "Merge", at(avatar), V(0, 0, -1))
SIM.frames(40)
me.Health = 0
SIM.frames(5)
check(not CameraCine.Active, "se a pessoa morre no meio, a câmera é solta")

print(string.format("RESULTADO COMBATE: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
