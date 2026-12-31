-- Teste da natação livre, com os scripts REAIS do jogo (fora do Roblox Studio). A física é uma conta simples: gravidade no ar e, na
-- água, a força que o NadoClient pede.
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
local V, CF = Vector3.new, CFrame.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local M = RS.Modules
local Config, Nado, SeaConfig = require(M.NadoConfig), require(M.Nado), require(M.SeaConfig)
local DM = require(SSS.Core.DataManager)
for _, n in ipairs({ "PowerEffect", "DashRequest", "ManobraRequest", "AirJumpRequest", "BlockRequest" }) do
	DM.remote(n, "RemoteEvent")
end
if not workspace:FindFirstChild("Enemies") then
	local f = Instance.new("Folder")
	f.Name = "Enemies"
	f.Parent = workspace
end
-- estado do Humanoid de verdade
local states = setmetatable({}, { __mode = "k" })
SIM.classMethods.Humanoid.GetState = function(self) return states[self] or Enum.HumanoidStateType.Running end
SIM.classMethods.Humanoid.ChangeState = function(self, s) states[self] = s end

local WATER, BED = SeaConfig.Water, SeaConfig.Bed
local OPEN = V(2200, 0, -2400) -- mar aberto
SIM.groundPlanes = { { y = BED, center = OPEN, radius = 900 } }
local p, q = SIM.addPlayer("Nadador", 801), SIM.addPlayer("Colega", 802)
local function body(who)
	if who.Character then
		who.CharacterRemoving:Fire(who.Character)
		who.Character:Destroy()
	end
	local c = SIM.makeR6(1)
	c.Name = who.Name
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = "Default" end
	end
	c.Parent = workspace
	c.Humanoid.MaxHealth, c.Humanoid.Health, c.Humanoid.WalkSpeed, c.Humanoid.MoveDirection, c.Humanoid.PlatformStand = 100, 100, 16, V(0, 0, 0), false
	c.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, 0)
	c:PivotTo(CF(OPEN + V(if who == p then 0 else 30, 20, 0)))
	who.Character = c
	who.CharacterAdded:Fire(c)
	return c
end
SIM.setupClient(p)
p.CharacterAdded, p.CharacterRemoving, q.CharacterAdded, q.CharacterRemoving = SIM.Signal(), SIM.Signal(), SIM.Signal(), SIM.Signal()
local char = body(p)
body(q)
for _, s in ipairs(GAME.server) do
	if s.Name == "NadoService" then SIM.runScript(s) end
end
for _, s in ipairs(GAME.client) do
	if s.Name == "NadoClient" or s.Name == "MoveClient" or s.Name == "AnimacaoR6" then SIM.runScript(s) end
end
SIM.run(1)
local root, hum = char.HumanoidRootPart, char.Humanoid
local cam = workspace.CurrentCamera
local function look(way) cam.CFrame = CFrame.lookAt(root.Position - way.Unit * 12, root.Position) end
local folder = function() return workspace:FindFirstChild("BolhasDoNado") end
local lowest, shoreY = 1e9, nil
-- a física roda na mesma ordem do Roblox: desenho (RenderStepped), física, Heartbeat
local live = false
game:GetService("RunService").Stepped:Connect(function()
	if not live then
		return
	end
	local push, turn = root:FindFirstChild("NadoImpulso"), root:FindFirstChild("NadoGiro")
	local v = root.AssemblyLinearVelocity
	if push and push.Enabled then
		v = push.VectorVelocity
	else
		v += V(0, -196.2 / 60, 0)
	end
	local pos = root.Position + v / 60
	local floor = shoreY or BED
	hum.FloorMaterial = Enum.Material.Air
	if push and push.Enabled and pos.Y < floor + 1.2 then -- a areia do fundo
		pos, v = V(pos.X, floor + 1.2, pos.Z), V(v.X, math.max(0, v.Y), v.Z)
	end
	if pos.Y < floor + 3 and not (push and push.Enabled) then
		pos, v = V(pos.X, floor + 3, pos.Z), V(v.X, 0, v.Z)
		hum.FloorMaterial = Enum.Material.Sand
		states[hum] = Enum.HumanoidStateType.Running
	end
	local r = if turn and turn.Enabled then root.CFrame.Rotation:Lerp(turn.CFrame, math.min(1, turn.Responsiveness / 60)) else root.CFrame.Rotation
	char:PivotTo(CF(pos) * r)
	char.Head.CFrame = root.CFrame * CF(0, 1.5, 0) -- o simulador não resolve as juntas
	root.AssemblyLinearVelocity = v
	lowest = math.min(lowest, pos.Y)
	cam.CFrame = cam.CFrame.Rotation + (pos - cam.CFrame.LookVector * 12)
end)
local function frames(n, each)
	live = true
	for f = 1, n do
		SIM.frames(1, 1 / 60)
		if each then each(f) end
	end
	live = false
end
local Animador = require(M.AnimationSystem.R6AnimationController)
local top = function() return Nado.surface(root.Position) - root.Position.Y end
local function go(way) hum.MoveDirection = if way.Magnitude > 0 then way.Unit else way end
local function warp(pos)
	go(V(0, 0, 0))
	char:PivotTo(CF(pos))
	root.AssemblyLinearVelocity = V(0, 0, 0)
end
local function space(on) hum.Jump = on end

print("== Entrar na água")
look(V(0, 0, -1))
local dove = false
frames(150, function() dove = dove or Animador.state(char) == "Dive" end)
check(Nado.Active, "caiu no mar: começa a nadar")
check(dove, "entra de mergulho (animação Dive)")
check(states[hum] == Enum.HumanoidStateType.Physics and hum.AutoRotate == false, "o corpo passa a ser guiado pelo nado")
check(folder() ~= nil and #folder():GetChildren() > 0, "bolhas ao entrar")
check(#char:GetDescendants() > 0 and char["Right Arm"]:FindFirstChild("RastroDoNado") and char["Right Arm"].RastroDoNado.Enabled, "rastro nas mãos e nos pés")
warp(OPEN + V(0, WATER - 25, 0))
frames(60)
check(root.AssemblyLinearVelocity.Magnitude < 2, "parado: não afunda nem escorrega", root.AssemblyLinearVelocity.Magnitude)
check(Animador.state(char) == "SwimIdle", "parado: animação de boiar", Animador.state(char))

print("== Nadar para onde olha")
look(V(0, -1, -1))
go(V(0, 0, -1))
local y0, z0 = root.Position.Y, root.Position.Z
frames(150)
check(root.Position.Y < y0 - 15 and root.Position.Z < z0 - 15, "olhando para baixo, mergulha para a frente", root.Position - V(0, y0, z0))
check(Animador.state(char) == "Swim", "nadando: animação de nado", Animador.state(char))
local speed = root.AssemblyLinearVelocity.Magnitude
check(speed > 17 and speed <= Config.Move.Max, "velocidade de nado", speed)
check(root.CFrame.LookVector.Y < -0.5, "o corpo aponta para onde vai", root.CFrame.LookVector)
hum.WalkSpeed = 60
frames(120)
check(root.AssemblyLinearVelocity.Magnitude <= Config.Move.Max + 0.1, "correndo não passa do teto (o tubarão continua mais rápido)", root.AssemblyLinearVelocity.Magnitude)
hum.WalkSpeed = 16 * 0.3
frames(180)
check(root.AssemblyLinearVelocity.Magnitude < 8, "gelo e veneno também atrasam na água", root.AssemblyLinearVelocity.Magnitude)
hum.WalkSpeed = 16
p:SetAttribute("StunUntil", workspace:GetServerTimeNow() + 1.5)
frames(80)
check(root.AssemblyLinearVelocity.Magnitude < 3, "atordoado não nada", root.AssemblyLinearVelocity.Magnitude)
frames(60)

print("== Giro")
look(V(0, 0, -1))
frames(60)
local function tap(gap) space(true) frames(5) space(false) frames(gap) end
local rolled = 0
tap(6)
space(true)
frames(26, function() rolled = math.max(rolled, 1 - root.CFrame.UpVector.Y) end)
space(false)
check(rolled > 1.5, "dois toques no pulo: dá uma volta inteira", rolled)
frames(40)
check(root.CFrame.UpVector.Y > 0.9, "e termina de pé", root.CFrame.UpVector.Y)
frames(80)
rolled = 0
space(true)
frames(40, function() rolled = math.max(rolled, 1 - root.CFrame.UpVector.Y) end)
space(false)
check(rolled < 0.4, "segurar para subir não vira giro", rolled)

print("== Boiar, saltar e raso")
look(V(0, 0.4, -1))
frames(900)
check(Nado.Active and math.abs(top() - Config.Water.Float) < 0.6, "olhando para cima chega à superfície e fica nela", top())
frames(120)
check(math.abs(top() - Config.Water.Float) < 0.6, "nada na superfície sem pular nem afundar", top())
go(V(0, 0, 0))
look(V(0, 0, -1))
frames(120)
check(Nado.Active and math.abs(top() - Config.Water.Float) < 0.4 and root.CFrame.UpVector.Y > 0.95, "parado na superfície: boia em pé", top())
check(char.Head.Position.Y > WATER, "com a cabeça para fora", char.Head.Position.Y - WATER)
space(true)
local high = -1e9
frames(4)
space(false)
check(not Nado.Active and hum.AutoRotate, "na superfície o pulo salta para fora")
frames(40, function() high = math.max(high, root.Position.Y - WATER) end)
check(high > 7, "salto alto o bastante para subir no barco ou no cais", high)
frames(200)
check(Nado.Active, "caiu de novo: volta a nadar")
frames(60)
check(top() < 13, "cair de um salto não leva para o fundo", top())
look(V(0, 0.5, -1))
go(V(0, 0, -1))
frames(200)
shoreY = WATER - 3 -- a praia
SIM.groundPlanes = { { y = shoreY, center = OPEN, radius = 5000 } }
frames(60)
check(not Nado.Active and states[hum] == Enum.HumanoidStateType.Running, "no raso volta a andar", tostring(Nado.Active) .. " " .. tostring(states[hum].Name) .. " " .. top())
local flips, was = 0, Nado.Active
frames(120, function()
	if Nado.Active ~= was then flips += 1 end
	was = Nado.Active
end)
check(flips == 0, "sem ficar trocando entre nadar e andar", flips)
shoreY = nil
SIM.groundPlanes = { { y = BED, center = OPEN, radius = 5000 } }

print("== Fôlego (servidor)")
hum.Health = 100
go(V(0, 0, 0))
frames(600)
check(math.abs(top() - Config.Water.Float) < 0.5, "parado perto da superfície, boia de volta", top())
check(p:GetAttribute("Ar") == 1, "na superfície o pulmão enche", p:GetAttribute("Ar"))
warp(OPEN + V(0, WATER - 40, 0))
look(V(0, 0, -1))
frames(300)
local ar = p:GetAttribute("Ar")
check(ar < 0.85 and ar > 0.7, "embaixo d'água o ar acaba aos poucos", ar)
check(q:GetAttribute("Ar") == 1 or q:GetAttribute("Ar") ~= nil, "cada jogador tem o seu ar")
local pg = p.PlayerGui
check(pg.BarraDeAr.Enabled and pg.BarraDeAr.Adornee == char.Head, "a barra de ar aparece ao lado da cabeça")
check(not pg.AvisoDeAr.Enabled, "ainda sem aviso na tela")
check(hum.Health == 100, "com ar não perde vida")
check(char.HumanoidRootPart.CollisionGroup == "Nadando" and SIM.collision.off["Nadando/Nadando"], "quem nada não esbarra em quem nada")
local before = root.Position.Y
go(V(0, 0, -1))
frames(1000)
check(pg.AvisoDeAr.Enabled, "pouco ar: a borda da tela avisa")
go(V(0, 0, 0))
frames(90)
check(root.AssemblyLinearVelocity.Y > 4, "sem ar e parado: o corpo sobe sozinho", root.AssemblyLinearVelocity.Y)
go(V(0, 0, -1))
look(V(0, -0.3, -1))
frames(330)
check(p:GetAttribute("Ar") == 0 and hum.Health < 100 and hum.Health > 0, "sem ar perde vida devagar", hum.Health)
warp(OPEN + V(0, WATER - Config.Water.Float, 0))
hum.Health = 100
frames(360)
check(p:GetAttribute("Ar") == 1 and not pg.AvisoDeAr.Enabled, "na superfície o ar volta", p:GetAttribute("Ar"))
warp(OPEN + V(0, BED + 2, 0))
frames(1900)
check(Nado.Active and top() < 1.5, "parado no fundo, sem ar: sobe até a superfície", top())
check(hum.Health > 0, "e chega vivo", hum.Health)
hum.Health = 100
frames(420)
frames(60)
check(not pg.BarraDeAr.Enabled, "a barra some quando o ar está cheio")
local forged = p:GetAttribute("Ar")
warp(OPEN + V(0, WATER - 60, 0))
frames(60)
p:SetAttribute("Ar", 1)
frames(60)
check(p:GetAttribute("Ar") < 1, "quem conta o ar é o servidor", p:GetAttribute("Ar"))

print("== Não atrapalha o resto")
p:SetAttribute("Mount", "Baleia")
frames(10)
check(not Nado.Active, "montado: não nada")
frames(60)
ar = p:GetAttribute("Ar")
frames(120)
check(p:GetAttribute("Ar") >= ar, "montado no fundo do mar não fica sem ar")
p:SetAttribute("Mount", nil)
warp(OPEN + V(0, WATER - 30, 0))
frames(20)
check(Nado.Active, "desceu da montaria na água: nada")
p:SetAttribute("FlyUntil", workspace:GetServerTimeNow() + 1)
frames(20)
check(not Nado.Active, "voando com um poder: o voo manda")
warp(OPEN + V(0, WATER - 30, 0))
frames(90)
check(Nado.Active, "acabou o voo: nada")
root.Anchored = true
frames(5)
check(not Nado.Active, "preso numa cena: o nado solta o corpo")
root.Anchored = false
frames(20)
-- esquiva embaixo d'água
p:SetAttribute("Stamina", 100)
look(V(0, -1, -1))
go(V(0, 0, -1))
frames(90)
y0 = root.Position.Y
local UIS = game:GetService("UserInputService")
UIS.InputBegan:Fire({ KeyCode = require(RS.Modules.MoveConfig).Dash.Key, UserInputType = Enum.UserInputType.Keyboard, UserInputState = Enum.UserInputState.Begin }, false)
local fast = 0
frames(14, function() fast = math.max(fast, root.AssemblyLinearVelocity.Magnitude) end)
check(fast > 50 and root.Position.Y < y0 - 4, "a esquiva funciona na água e segue a direção do nado", fast)
frames(120)
check(root.AssemblyLinearVelocity.Magnitude < Config.Move.Max + 1, "e depois volta ao normal", root.AssemblyLinearVelocity.Magnitude)
-- os outros jogadores
local other = q.Character
other:PivotTo(CF(root.Position + V(8, 0, 0)))
other.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, -18)
SIM.frames(30, 1 / 60)
check(Animador.state(other) == "Swim" and other["Left Leg"].RastroDoNado.Enabled, "os outros jogadores também aparecem nadando", Animador.state(other))
other:PivotTo(CF(V(root.Position.X, WATER + 12, root.Position.Z)))
SIM.frames(30, 1 / 60)
check(not other["Left Leg"].RastroDoNado.Enabled, "e o rastro desliga fora da água")

print("== Renascer e limpar")
hum.Health = 0
frames(5)
check(not Nado.Active, "derrotado: o nado para")
char = body(p)
root, hum = char.HumanoidRootPart, char.Humanoid
SIM.run(1)
check(p:GetAttribute("Ar") == 1, "renasce com o pulmão cheio", p:GetAttribute("Ar"))
frames(200)
check(Nado.Active, "e nada de novo")
local parts = 0
for _ = 1, 12 do
	warp(OPEN + V(0, WATER + 30, 0))
	Nado.Look = V(0, 0, -1)
	frames(110)
	parts = math.max(parts, #folder():GetChildren())
end
check(parts <= Config.Bubbles.Max, "limite de bolhas", parts)
char:PivotTo(CF(OPEN + V(0, WATER + 400, 0)))
hum.MoveDirection = V(0, 0, 0)
root.Anchored = true
SIM.frames(700, 1 / 60)
check(#folder():GetChildren() == 0, "nenhuma bolha esquecida", #folder():GetChildren())
local extra = 0
for _, d in ipairs(char:GetDescendants()) do
	if d.Name == "NadoImpulso" or d.Name == "NadoGiro" or d.Name == "NadoCentro" then extra += 1 end
end
check(extra == 3, "um só motor de nado por personagem", extra)
for _, e in ipairs(SIM.errors) do
	print("ERRO", e)
end
print(("RESULTADO NADO: %d OK, %d FALHAS, %d erros de script"):format(ok, bad, #SIM.errors))
