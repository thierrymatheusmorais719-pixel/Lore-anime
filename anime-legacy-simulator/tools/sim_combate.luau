-- COM PODERES APOSENTADOS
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
local DM = require(SSS.Core.DataManager)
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
local Chain = GameConfig.Chain
local boss = enemy("BossImperador")
local function near(gap)
	SIM.teleport(p, at(boss) + V(gap, 0, 0))
end

-- a sequência inteira, só no clique
SIM.clearMessages(p)
local steps, blows = {}, {}
for i = 1, #Chain + 1 do
	near(9)
	local before = count("DamageIndicator")
	fire("AttackRequest", p, boss)
	local _, m = count("PowerEffect", "Hit")
	table.insert(steps, m and m[5])
	SIM.run(Chain[(i - 1) % #Chain + 1].Time + 0.02)
	blows[i] = count("DamageIndicator") - before
end
check(table.concat(steps, ",") == "1,2,3,4,5,6,1", "o servidor conta a sequência de seis golpes e recomeça", table.concat(steps, ","))
check(blows[1] == 1 and blows[4] == Chain[4].Hits and blows[6] >= 1, "a rajada dá vários socos e o final explode", table.concat(blows, ","))
SIM.run(4)
near(9)
fire("AttackRequest", p, boss)
local _, first = count("PowerEffect", "Hit")
check(first[5] == 1, "parou de bater: volta ao primeiro golpe", first[5])
SIM.run(4)

-- ritmo: pedir sem parar não acelera nada
near(9)
SIM.clearMessages(p)
local started, longest = os.clock(), 0
for _, blow in ipairs(Chain) do
	longest += blow.Time
end
while os.clock() - started < longest - 0.05 do
	near(9)
	fire("AttackRequest", p, boss)
	SIM.run(0.03, 0.03)
end
check(count("PowerEffect", "Hit") == #Chain, "autoclicker: uma sequência inteira leva o tempo certo", count("PowerEffect", "Hit"))
SIM.run(4)

-- soco no ar e pedidos inválidos
SIM.teleport(p, at(boss) + V(200, 0, 0))
SIM.clearMessages(p)
fire("AttackRequest", p, nil)
local _, air = count("PowerEffect", "Hit")
check(air and air[6] == false, "sem ninguém perto o soco sai no ar")
SIM.run(1)
fire("AttackRequest", p, boss)
SIM.run(1)
check(count("DamageIndicator") == 0, "de longe ninguém apanha")
local n = count("PowerEffect", "Hit")
fire("AttackRequest", p, "lixo")
fire("AttackRequest", p, {})
fire("AttackRequest", p, p.Character)
check(count("PowerEffect", "Hit") == n, "alvo inventado é recusado")
check(RS.Remotes:FindFirstChild("MoveRequest") == nil, "não existe mais golpe de luta como habilidade")

-- o inimigo comum fica parado ao apanhar e voa no golpe final
SIM.run(4)
local foe = enemy("GuardaImperial") or enemy("NinjaRenegado") or enemy("Bandido")
local flew = 0
for i = 1, #Chain do
	if not foe:GetAttribute("Alive") then
		foe = enemy(foe.Name) or foe
	end
	SIM.teleport(p, at(foe) + V(6, 0, 0))
	local was = at(foe)
	fire("AttackRequest", p, foe)
	SIM.run(Chain[i].Time + 0.02)
	flew = (at(foe) - was).Magnitude
end
check(flew > 8 or not foe:GetAttribute("Alive"), "o golpe final joga o inimigo longe", flew)

-- sem fôlego
SIM.run(16)
SIM.clearMessages(p)
p:SetAttribute("Stamina", 9999) -- o cliente mentindo não muda nada: o valor de verdade fica no servidor
local Stamina = require(SSS.Combat.Stamina)
check(Stamina.spend(p, GameConfig.Stamina.Max) and not Stamina.spend(p, 40), "fôlego: não dá para gastar o que não tem")
near(9)
fire("AttackRequest", p, boss)
check(count("PowerEffect", "Hit") == 1, "a luta normal não gasta fôlego")
SIM.run(12)
check(p:GetAttribute("Stamina") == GameConfig.Stamina.Max, "o fôlego volta sozinho até encher", p:GetAttribute("Stamina"))

-- corrida
local hum = p.Character.Humanoid
hum.WalkSpeed, hum.MaxHealth, hum.Health = 16, 1e6, 1e6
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
check(life:FindFirstChild("Fill"):FindFirstChildWhichIsA("GuiObject", true) ~= nil, "barras: líquido desenhado dentro da barra")
check(SIM.coreGui and SIM.coreGui.Health == false, "a vida padrão do Roblox some")
me.MaxHealth, me.Health = 1e6, 1e6 -- daqui em diante o boss bate de verdade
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
for step, blow in ipairs(Chain) do
	Remotes.PowerEffect:FireClient(p, p, "", "Hit", at(avatar) + V(0, 0, -6), step, true)
	SIM.frames(if blow.Radius > 0 then math.floor(blow.Delay * 60) + 6 else 9)
	seen[step] = pose()
	Remotes.DamageIndicator:FireClient(p, at(avatar) + V(0, 2, -6), 10, "hit", false, nil, at(avatar) + V(0, 0, -6), nil)
	SIM.frames(1)
	check(#folder:GetChildren() > 2, blow.Name .. ": efeito na tela")
	SIM.frames(90)
	rest()
end
local different = true
for step = 2, #Chain do
	different = different and differs(seen[step - 1], seen[step]) > 4
end
check(different, "cada golpe tem a sua pose")
SIM.frames(420)
check(#folder:GetChildren() == 0, "golpes: efeitos somem", #folder:GetChildren())
check(hud:FindFirstChild("MoveButton1", true) == nil and hud:FindFirstChild("PunchButton", true) == nil, "nenhum botão de golpe na tela do computador")
-- segurar o clique
SIM.run(20)
SIM.teleport(p, V(0, 4, 4000))
SIM.clearMessages(p)
local UIS = game:GetService("UserInputService")
local click = { UserInputType = Enum.UserInputType.MouseButton1, KeyCode = Enum.KeyCode.Unknown, Position = V(800, 450, 0) }
UIS.InputBegan:Fire(click, false)
local before = count("PowerEffect", "Hit")
check(before == 1, "clicou: o soco sai na hora", before)
SIM.frames(60 * 3)
UIS.InputEnded:Fire(click, false)
local held = count("PowerEffect", "Hit")
check(held >= 5, "segurar o clique continua a sequência", held .. " golpes em 3 s")
SIM.frames(120)
check(count("PowerEffect", "Hit") - held <= 1, "soltou: para")

-- câmera de cinema do Vazio Roxo: liga, e devolve a câmera no fim
SIM.teleport(p, V(0, 4, 60))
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
