-- Testes da movimentação e da defesa: servidor REAL e cliente REAL no simulador.
SIM.tough = false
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
local GameConfig, MoveConfig = require(RS.Modules.GameConfig), require(RS.Modules.MoveConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(2)
local DM, Guarda, StatusEffect = require(SSS.Core.DataManager), require(SSS.Combat.Guarda), require(SSS.Combat.StatusEffect)
local Remotes = RS.Remotes
local function fire(name, who, ...)
	Remotes[name].OnServerEvent:Fire(who, ...)
end
local p, q = SIM.addPlayer("Lutador", 601), SIM.addPlayer("Rival", 602)
SIM.run(2)
for _, who in ipairs({ p, q }) do
	for _, island in ipairs(GameConfig.Islands) do
		DM.unlockIsland(who, island.Id)
	end
end
local hum = p.Character:FindFirstChildOfClass("Humanoid")
local root = p.Character.HumanoidRootPart
local function count(kind)
	local n = 0
	for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
		if m[3] == kind then
			n += 1
		end
	end
	return n
end
local function heal()
	hum.MaxHealth, hum.Health = 100, 100
end
local far = V(0, 500, 9000)
SIM.teleport(p, far)
SIM.teleport(q, far + V(0, 0, 300))

print("== Esquiva")
heal()
SIM.clearMessages(p)
fire("DashRequest", p, V(1, 0, 0))
check(count("Dash") == 1, "a esquiva sai")
check(Guarda.hurt(root, 30, { from = root.Position + V(5, 0, 0) }) == "esquiva" and hum.Health == 100, "durante a esquiva nenhum golpe entra")
fire("DashRequest", p, V(1, 0, 0))
check(count("Dash") == 1, "esquiva seguida é recusada (recarga)")
SIM.run(MoveConfig.Dash.Safe + 0.1)
fire("DashRequest", p, V(1, 0, 0))
check(count("Dash") == 2, "acabou a recarga: dá para emendar outro")
check(Guarda.hurt(root, 30) == "acerto" and hum.Health == 70, "mas a proteção não emenda: esse golpe entra", hum.Health)
SIM.run(1.2)
local before = count("Dash")
for _, junk in ipairs({ "x", 5, V(0, 1, 0), V(0 / 0, 0, 0) }) do
	fire("DashRequest", p, junk)
end
check(count("Dash") == before, "direção inválida é recusada")
local n = 0
for _ = 1, 40 do
	fire("DashRequest", p, V(1, 0, 0))
	SIM.run(0.3)
	n += 1
end
check(count("Dash") - before <= math.ceil((GameConfig.Stamina.Max + GameConfig.Stamina.Regen * 12) / MoveConfig.Dash.Cost), "autoclicker de esquiva respeita recarga e fôlego", count("Dash") - before)
SIM.run(12)

print("== Pulo no ar")
SIM.clearMessages(p)
hum.FloorMaterial = Enum.Material.Air
for _ = 1, 8 do
	fire("AirJumpRequest", p)
	SIM.run(0.3)
end
check(count("AirJump") == MoveConfig.AirJump.Max, "no máximo três pulos sem tocar o chão", count("AirJump"))
hum.FloorMaterial = Enum.Material.Grass
SIM.run(0.5)
hum.FloorMaterial = Enum.Material.Air
fire("AirJumpRequest", p)
check(count("AirJump") == MoveConfig.AirJump.Max + 1, "tocou o chão: recupera os pulos")
hum.FloorMaterial = Enum.Material.Grass
SIM.run(12)

print("== Guarda")
heal()
local front, back = root.Position + root.CFrame.LookVector * 6, root.Position - root.CFrame.LookVector * 6
local speed = hum.WalkSpeed
fire("BlockRequest", p, true)
check(p:GetAttribute("Blocking") == true and hum.WalkSpeed < speed * 0.5, "de guarda anda devagar", hum.WalkSpeed)
local parried = false
SIM.clearMessages(p)
check(Guarda.hurt(root, 40, { from = front, parried = function() parried = true end }) == "perfeita" and hum.Health == 100 and parried, "guarda na hora certa = defesa perfeita")
check(count("Parry") == 1 and (p:GetAttribute("Energy") or 0) >= MoveConfig.Block.ParryEnergy, "defesa perfeita mostra a faísca e enche a energia", p:GetAttribute("Energy"))
SIM.run(MoveConfig.Block.ParryWindow + 0.1)
check(Guarda.hurt(root, 40, { from = front }) == "bloqueio" and math.abs(hum.Health - (100 - 40 * MoveConfig.Block.Pass)) < 0.01, "depois disso o bloqueio segura a maior parte", hum.Health)
check(Guarda.hurt(root, 10, { from = back }) == "acerto", "golpe pelas costas entra inteiro")
fire("AttackRequest", p, nil)
check(count("Hit") == 0, "de guarda erguida não ataca")
local broke
for _ = 1, 10 do
	broke = Guarda.hurt(root, 1, { from = front, heavy = true })
	if broke == "quebra" then
		break
	end
end
check(broke == "quebra" and p:GetAttribute("Blocking") == false, "a guarda quebra quando a postura acaba")
fire("BlockRequest", p, true)
fire("DashRequest", p, V(1, 0, 0))
fire("SkillRequest", p)
check(p:GetAttribute("Blocking") == false and count("Dash") == 0 and count("Skill") == 0, "atordoado não bloqueia, não esquiva e não usa habilidade")
SIM.run(MoveConfig.Block.BreakStun + 0.2)
check(math.abs(hum.WalkSpeed - speed) < 0.01, "passou o atordoamento: a velocidade volta exata", hum.WalkSpeed)
fire("BlockRequest", p, true)
fire("BlockRequest", p, false)
fire("BlockRequest", p, true)
check(Guarda.hurt(root, 4, { from = front }) == "bloqueio", "apertar sem parar não dá defesa perfeita")
fire("BlockRequest", p, false)
SIM.run(8)
check(p:GetAttribute("Posture") == MoveConfig.Block.Posture, "a postura volta com o tempo", p:GetAttribute("Posture"))

print("== Corrida e bloqueio juntos")
heal()
hum.MoveDirection = V(1, 0, 0)
fire("SprintRequest", p, true)
SIM.run(0.4)
check(hum.WalkSpeed > speed * 1.5, "corre", hum.WalkSpeed)
fire("BlockRequest", p, true)
SIM.run(0.4)
check(hum.WalkSpeed < speed * 0.6, "ergueu a guarda: para de correr", hum.WalkSpeed)
fire("BlockRequest", p, false)
fire("SprintRequest", p, false)
SIM.run(0.4)
hum.MoveDirection = V(0, 0, 0)
check(math.abs(hum.WalkSpeed - speed) < 0.01, "no fim a velocidade é a original", hum.WalkSpeed)

print("== Golpe dos inimigos")
local foe
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "Bandido" then
		foe = foe or m
	end
end
heal()
SIM.teleport(p, foe.HumanoidRootPart.Position + V(4, 0, 0))
SIM.run(4)
check(foe:GetAttribute("Windup") ~= nil, "o inimigo avisa antes de bater")
check(hum.Health < 100 and hum.Health > 60, "e o golpe dele tira pouca vida", hum.Health)

print("== Efeitos de estado")
local states = {}
local fake = { config = GameConfig.getEnemy("Bandido"), model = foe, humanoid = foe:FindFirstChildOfClass("Humanoid"), root = foe.HumanoidRootPart, alive = true, heldUntil = 0 }
SIM.teleport(p, far)
SIM.run(1)
local dealt, pushed = 0, false
StatusEffect.start({ damage = function(_, _, amount)
	dealt += amount
	return amount
end, push = function()
	pushed = true
end })
StatusEffect.apply(p, fake, "Queimadura", 1000)
SIM.run(MoveConfig.Status.Queimadura.Duration + 0.3)
local ticks = MoveConfig.Status.Queimadura.Duration / MoveConfig.Status.Queimadura.Tick
check(math.abs(dealt - 1000 * 0.06 * ticks) < 1, "a queimadura tira o dano certo no tempo certo", dealt)
check(foe:GetAttribute("FX_Queimadura") == nil, "e some no fim")
for _, kind in ipairs({ "Congelamento", "Atordoado" }) do
	fake.heldUntil = 0
	StatusEffect.apply(p, fake, kind, 10)
	check(fake.heldUntil > os.clock() + 1, kind .. " prende o inimigo")
	SIM.run(3)
end
StatusEffect.apply(p, fake, "Veneno", 100)
SIM.run(0.2)
check(fake.slow == MoveConfig.Status.Veneno.Slow, "o veneno deixa lento", fake.slow)
SIM.run(9)
check(fake.slow == nil, "e a lentidão acaba junto")
StatusEffect.apply(p, fake, "Repulsao", 100, far)
check(pushed, "a repulsão joga longe")
SIM.run(1)
fake.config = GameConfig.getEnemy("BossImperador")
fake.heldUntil = 0
StatusEffect.apply(p, fake, "Congelamento", 10)
local held = fake.heldUntil - os.clock()
check(held > 0 and held < 1, "boss fica preso por pouco tempo", held)
check(StatusEffect.apply(p, fake, "Congelamento", 10) == false, "e não pode ser preso sem parar")

print("== PvP")
q:SetAttribute("PvP", true)
heal()
check(StatusEffect.strike(q, p, "Queimadura"), "queimadura em jogador")
SIM.run(4.5)
check(hum.Health < 95 and hum.Health > 80, "tira só uma parte da vida", hum.Health)

print("== Cliente")
SIM.setupClient(p)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "MoveClient" or s.Name == "StatusClient" then
		SIM.runScript(s)
	end
end
SIM.frames(60)
SIM.teleport(p, far)
heal()
SIM.clearMessages(p)
local UIS = game:GetService("UserInputService")
local function press(key, up)
	local input = { KeyCode = key, UserInputType = Enum.UserInputType.Keyboard, Position = V(0, 0, 0) }
	if up then
		UIS.InputEnded:Fire(input, false)
	else
		UIS.InputBegan:Fire(input, false)
	end
end
for _, name in ipairs({ "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do -- o boneco deste teste vem só com o tronco
	local limb = Instance.new("Part")
	limb.Name, limb.Size, limb.CFrame = name, V(1, 2, 1), root.CFrame
	limb.Parent = p.Character
end
workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + V(0, 4, 14), root.Position)
press(MoveConfig.Dash.Key)
SIM.frames(6)
check(count("Dash") == 1 and root.AssemblyLinearVelocity.Magnitude > 40, "Q: o personagem dispara", root.AssemblyLinearVelocity.Magnitude)
do -- o que o dash do arquivo faz: vento, rastros, sombras, curva pela câmera, altura mantida no ar, parada na parede; e nada sobra
	local camera = workspace.CurrentCamera
	local fx = workspace:FindFirstChild("LocalFx") or workspace
	local char = p.Character
	local function lit()
		local n = 0
		for _, t in ipairs(char:GetDescendants()) do
			if t.Name == "DashRastro" and t.Enabled then
				n += 1
			end
		end
		return n
	end
	local function flat()
		local v = root.AssemblyLinearVelocity
		return V(v.X, 0, v.Z)
	end
	local wind = fx:FindFirstChild("DashVento", true)
	check(wind ~= nil and #wind:GetDescendants() >= 28 and lit() == 4 and fx:FindFirstChild("Afterimage", true) ~= nil, "vento, rastro nos quatro membros e sombras aparecem", lit())
	local from = flat().Unit
	camera.CFrame = CFrame.Angles(0, math.rad(60), 0) * camera.CFrame.Rotation + camera.CFrame.Position
	SIM.frames(3)
	local turned = math.deg(math.acos(math.clamp(from:Dot(flat().Unit), -1, 1)))
	check(math.abs(turned - 60) < 2 and math.abs(flat().Magnitude - MoveConfig.Dash.Speed) < 1, "virar a câmera curva o caminho sem perder velocidade", turned)
	SIM.frames(150)
	check(lit() == 0 and not fx:FindFirstChild("DashVento", true) and not fx:FindFirstChild("Afterimage", true), "acabou: rastros desligados, vento e sombras removidos")
	-- no ar
	local floor = hum.FloorMaterial
	hum.FloorMaterial = Enum.Material.Air
	root.AssemblyLinearVelocity = V(0, -40, 0)
	press(MoveConfig.Dash.Key)
	SIM.frames(6)
	check(math.abs(root.AssemblyLinearVelocity.Y) < 0.5 and flat().Magnitude > 80, "no ar o dash segura a altura", root.AssemblyLinearVelocity.Y)
	hum.FloorMaterial = floor
	SIM.frames(120)
	-- parede
	local cast, asked = workspace.Blockcast, 0
	workspace.Blockcast = function(_, _, _, dir)
		asked += 1
		return if asked >= 4 then { Normal = -dir.Unit, Position = root.Position, Instance = root } else nil
	end
	press(MoveConfig.Dash.Key)
	SIM.frames(18)
	check(asked >= 4 and flat().Magnitude < 1, "encostou na parede: para", flat().Magnitude)
	workspace.Blockcast = cast
	SIM.frames(120)
	-- para trás e para os lados: o caminho é o do corpo
	for name, side in pairs({ tras = V(0, 0, 1), direita = V(1, 0, 0), esquerda = V(-1, 0, 0) }) do
		hum.MoveDirection = root.CFrame:VectorToWorldSpace((side + V(0.2, 0, 0.1)).Unit)
		press(MoveConfig.Dash.Key)
		SIM.frames(4)
		local here = root.CFrame:VectorToObjectSpace(flat().Unit)
		check(here:Dot(side) > 0.99, "dash para " .. name, here)
		hum.MoveDirection = V(0, 0, 0)
		SIM.frames(110)
	end
	SIM.clearMessages(p)
	-- Despertar foi para o Ctrl; na montaria o Ctrl é descer
	local asks = 0
	local link = Remotes.AwakenRequest.OnServerEvent:Connect(function()
		asks += 1
	end)
	p:SetAttribute("Energy", GameConfig.Awakening.MaxEnergy)
	p:SetAttribute("Mount", "teste")
	press(GameConfig.Combat.AwakenKey)
	SIM.frames(4)
	p:SetAttribute("Mount", nil)
	local before = asks
	press(MoveConfig.Dash.Key)
	SIM.frames(4)
	local byQ = asks
	SIM.frames(110)
	press(GameConfig.Combat.AwakenKey)
	SIM.frames(4)
	check(GameConfig.Combat.AwakenKey == Enum.KeyCode.LeftControl and before == 0 and byQ == 0 and asks == 1, "Ctrl ativa o Despertar; na montaria não; e o Q não ativa mais", asks)
	link:Disconnect()
	SIM.frames(120)
	SIM.clearMessages(p)
	SIM.frames(60)
end
press(Enum.KeyCode.W)
press(Enum.KeyCode.W, true)
SIM.frames(6)
press(Enum.KeyCode.W)
SIM.frames(6)
check(count("Dash") == 1, "dois toques em W: esquiva para a frente", count("Dash"))
SIM.frames(120)
press(MoveConfig.Block.Key)
SIM.frames(12)
check(p:GetAttribute("Blocking") == true, "segurar T ergue a guarda")
press(MoveConfig.Block.Key, true)
SIM.frames(12)
check(p:GetAttribute("Blocking") == false, "soltar T abaixa")
local cam = workspace.CurrentCamera
local rest = cam.FieldOfView
p:SetAttribute("Sprinting", true)
SIM.frames(90)
check(math.abs(cam.FieldOfView - rest - MoveConfig.SprintFov) < 0.5, "correndo o campo de visão abre", cam.FieldOfView)
p:SetAttribute("Sprinting", false)
SIM.frames(120)
check(math.abs(cam.FieldOfView - rest) < 0.01, "parou: volta exato", cam.FieldOfView)
for _, kind in ipairs({ "Queimadura", "Congelamento", "Sangramento", "Atordoado", "Eletrificado", "Veneno" }) do
	p.Character:SetAttribute("FX_" .. kind, workspace:GetServerTimeNow() + 0.6)
end
SIM.frames(180)
check(#SIM.errors == 0, "nenhum erro de script", SIM.errors[1])
print(string.format("RESULTADO MOVIMENTO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO " .. tostring(e))
end
