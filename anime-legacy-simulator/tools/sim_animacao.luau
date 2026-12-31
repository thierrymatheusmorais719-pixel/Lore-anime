-- Teste das animações R6 do jogador, com os scripts REAIS do jogo (fora do Roblox Studio): estados, transições, pés no chão, golpes,
-- esquivas, bloqueio, dano, espada, sinais, queda, renascimento, vários jogadores e limpeza.
local fails, total = 0, 0
local function check(ok, name, info)
	total += 1
	if not ok then
		fails += 1
	end
	print((ok and "  ok    " or "  FALHA ") .. name .. (if ok or info == nil then "" else "  -> " .. tostring(info)))
end
local V, CF = Vector3.new, CFrame.new
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local M = RS.Modules
local A = M.AnimationSystem
SIM.groundPlanes = { { y = 0, center = V(0, 0, 0), radius = 5000 } }
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
for _, n in ipairs({ "PowerEffect", "DashRequest", "ManobraRequest", "AirJumpRequest", "BlockRequest" }) do
	DM.remote(n, "RemoteEvent")
end
local Remotes = RS:FindFirstChild("Remotes")
if not workspace:FindFirstChild("Enemies") then
	local f = Instance.new("Folder")
	f.Name = "Enemies"
	f.Parent = workspace
end

local function put(p, x)
	if p.Character then
		p.CharacterRemoving:Fire(p.Character)
		p.Character:Destroy()
	end
	local c = SIM.makeR6(1)
	c.Name = p.Name
	local animate = Instance.new("LocalScript")
	animate.Name = "Animate"
	animate.Parent = c
	c.Parent = workspace
	c:PivotTo(CF(x, 3, 0))
	c.Humanoid.MaxHealth, c.Humanoid.Health = 100, 100
	c.Humanoid.FloorMaterial = Enum.Material.Grass
	c.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, 0)
	p.Character = c
	p.CharacterAdded:Fire(c)
	return c
end
local p, q = SIM.addPlayer("Ana", 21), SIM.addPlayer("Beto", 22)
p.CharacterRemoving, q.CharacterRemoving = SIM.Signal(), SIM.Signal()
SIM.setupClient(p, 1600, 900)
workspace.CurrentCamera.CFrame = CF(0, 8, 20)
put(p, 0)
put(q, 12)
for _, s in ipairs(GAME.client) do
	if s.Name == "AnimacaoR6" or s.Name == "MoveClient" then
		SIM.runScript(s)
	end
end
SIM.frames(20)
local Controller = require(A.R6AnimationController)
local HeroMoves, HeroPose, MovePose = require(M.HeroMoves), require(M.HeroPose), require(M.MovePose)
local Library, Adapter, Config = require(A.ProceduralPoseLibrary), require(A.R6RigAdapter), require(A.AnimationConfig)
local me = p.Character
check(Controller.Actors[me] ~= nil and Controller.Actors[q.Character] ~= nil, "os dois jogadores são animados nesta tela")
check(me.Animate.Disabled == true and me.Animate.Parent == me, "a animação padrão foi desligada, não apagada")
check(q.Character.Animate.Disabled ~= true, "a do outro jogador quem desliga é o computador dele")

-- posição de cada peça em volta do personagem
local function parts(model)
	local _, cfs = __MOCK_SOLVE(model)
	local out, base = {}, cfs[model.HumanoidRootPart]:Inverse()
	for _, n in ipairs({ "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }) do
		out[n] = base * cfs[model[n]]
	end
	return out
end
local C0 = {}
for _, d in ipairs(me:GetDescendants()) do
	if d:IsA("Motor6D") then
		C0[d] = { d.C0, d.C1 }
	end
end
local root, hum = me.HumanoidRootPart, me.Humanoid

local function sole(leg) -- a quina mais baixa do pé
	return (leg * V(0, -1, 0)).Y - 0.5 * (math.abs(leg.RightVector.Y) + math.abs(leg.LookVector.Y))
end
local sunk = ""
local jump, deepest, worst, bad = 0, 0, "", false
local before = parts(me)
-- `time` segundos com a velocidade local (direita, cima, frente); mede saltos de pose e pés abaixo do chão
local function go(time, x, y, z, ground, watch)
	hum.FloorMaterial = if ground then Enum.Material.Grass else Enum.Material.Air
	local states = {}
	for _ = 1, math.ceil(time * 60) do
		root.AssemblyLinearVelocity = root.CFrame:VectorToWorldSpace(V(x, y, -z))
		SIM.frames(1)
		local now = parts(me)
		for n, cf in pairs(now) do
			local d = (cf.Position - before[n].Position).Magnitude
			if d ~= d then
				bad = true
			end
			if d > jump and (watch == nil or watch) then
				jump, worst = d, n .. " em " .. tostring(Controller.state(me))
			end
		end
		if ground then
			for _, n in ipairs({ "Right Leg", "Left Leg" }) do
				local low = sole(now[n]) + 3
				if low < deepest then
					deepest, sunk = low, n .. " em " .. tostring(Controller.state(me))
				end
			end
		end
		before = now
		local s = Controller.state(me)
		if states[#states] ~= s then
			table.insert(states, s)
		end
	end
	return table.concat(states, ">"), states
end

-- ESTADOS
check(Controller.state(me) == "Idle", "parado: Idle", Controller.state(me))
local line = go(1.2, 0, 0, 26, true)
check(line == "RunStart>Run", "sai do parado: arrancada e corrida", line)
line = go(1.1, 0, 0, 0, true)
check(line == "RunStop>Idle", "para: freada e volta ao parado", line)
line = go(1, 0, 0, 16, true)
check(line == "RunStart>Walk", "caminhada", line)
line = go(1.2, 0, 0, 0, true)
check(line == "WalkStop>Idle", "para de andar: dois passinhos e assenta, sem derrapar", line)
go(1, 0, 0, 16, true)
line = go(0.5, 0, 0, -12, true)
check(string.find(line, "Backpedal") ~= nil, "de costas", line)
line = go(0.5, 14, 0, 0, true)
check(string.find(line, "StrafeRight$") ~= nil, "para a direita", line)
line = go(0.5, -14, 0, 0, true)
check(string.find(line, "StrafeLeft$") ~= nil, "para a esquerda", line)
local _, list = go(1, -10, 0, 10, true)
check(#list <= 2, "diagonal não fica trocando de animação", #list)
go(0.6, 0, 0, 0, true)
line = go(0.3, 0, 50, 0, false)
check(string.sub(line, 1, 4) == "Jump", "pulo", line)
line = go(0.2, 0, 20, 0, false) .. ">" .. go(0.2, 0, 0, 0, false) .. ">" .. go(0.3, 0, -40, 0, false)
check(string.find(line, "Fall$") ~= nil and string.find(line, "FallFast") == nil, "o pulo emenda na queda", line)
line = go(0.6, 0, 0, 0, true)
check(line == "LandSoft>Idle", "pouso leve", line)
go(0.2, 0, 50, 0, false)
line = go(0.5, 0, -110, 0, false)
check(string.find(line, "FallFast$") ~= nil, "queda alta: mergulho", line)
line = go(1, 0, 0, 0, true)
check(line == "LandHard>Idle", "pouso forte", line)
go(0.2, 0, 50, 0, false)
go(0.3, 0, -40, 0, false)
line = go(0.4, 0, 0, 20, true)
check(line == "LandSoft>Walk" or line == "LandSoft>Run", "correr corta a recuperação do pouso", line)
go(0.4, 0, 0, 0, true)
go(0.04, 0, 0, 16, true)
line = go(0.06, 0, -3, 16, false)
check(string.find(line, "Fall") == nil, "um degrau não vira queda", line)
go(0.8, 0, 0, 0, true)
check(not bad, "nenhuma conta quebrada (NaN)")
check(jump < 1.15, "nenhum salto de pose entre um quadro e outro (studs)", string.format("%.2f %s", jump, worst)) -- o pouso forte do pacote do dono é rápido assim mesmo: 1 stud por quadro nas mãos
check(deepest > (if string.find(sunk, "LandSoft") then -0.45 else -0.2), "os pés não atravessam o chão", deepest .. " " .. sunk) -- no pouso do V2 um joelho quase encosta no chão: a perna do R6 não dobra e a quina passa um pouco, como no arquivo

-- PÉ NO CHÃO: quanto o pé apoiado escorrega, correndo e andando
local function slide(speed)
	go(1, 0, 0, speed, true)
	local slip, n, last = 0, 0, parts(me)
	for _ = 1, 120 do
		root.AssemblyLinearVelocity = root.CFrame.LookVector * speed
		SIM.frames(1)
		local now = parts(me)
		for _, leg in ipairs({ "Right Leg", "Left Leg" }) do
			local a, b = last[leg] * V(0, -1, 0), now[leg] * V(0, -1, 0)
			if a.Y < -2.86 and b.Y < -2.86 and b.Z > a.Z then -- indo para trás; o outro passa rente ao chão para a frente
				-- -- apoiado = o meio da sola no chão (só a quina, no R6, encosta também com o pé no ar)
				slip += math.abs((b.Z - a.Z) * 60 - speed)
				n += 1
			end
		end
		last = now
	end
	return if n > 0 then slip / n / speed else 9, n
end
local a, an = slide(26)
local b, bn = slide(16)
local c, cn = slide(6)
check(an > 10 and a < 0.45, "correndo, o pé apoiado acompanha o chão", string.format("%.2f (%d)", a, an))
check(bn > 10 and b < 0.45, "no trote, o pé apoiado acompanha o chão", string.format("%.2f (%d)", b, bn))
check(cn > 10 and c < 0.45, "andando, o pé apoiado acompanha o chão", string.format("%.2f (%d)", c, cn))
go(1, 0, 0, 0, true)

-- CORRIDA do pacote de movimento do dono: tronco bem à frente e braços cortando o ar, igual para todos; curva deita o corpo
local function arms(power) -- média da posição das mãos numa volta (Z+ = atrás) e o quanto elas balançam
	local old = p:GetAttribute("EquippedPower")
	p:SetAttribute("EquippedPower", power)
	go(1, 0, 0, 26, true)
	local sum, lo, hi, tilt = 0, 9, -9, 0
	for _ = 1, 60 do
		go(1 / 60, 0, 0, 26, true)
		local x = parts(me)
		local z = (x["Right Arm"] * V(0, -1, 0)).Z - x.Torso.Position.Z -- em relação ao tronco, que vai deitado na frente
		sum, lo, hi, tilt = sum + z / 60, math.min(lo, z), math.max(hi, z), tilt + x.Torso.UpVector.Z / 60
	end
	p:SetAttribute("EquippedPower", old)
	return sum, hi - lo, tilt
end
local calm, swing, tilt = arms("Nenhum")
local fast, sway, low = arms("Vendaval")
check(tilt < -0.6 and tilt > -0.9 and math.abs(low - tilt) < 0.05, "corrida: tronco bem à frente, como no pacote", string.format("%.2f %.2f", tilt, low))
do -- ANDAR devagar (6): ereto, e cada braço balança ao contrário da perna do mesmo lado
	go(1, 0, 0, 6, true)
	local up, lo, hi, against, n = 0, 9, -9, 0, 60
	for _ = 1, n do
		go(1 / 60, 0, 0, 6, true)
		local x = parts(me)
		local arm, leg = (x["Right Arm"] * V(0, -1, 0)).Z - x.Torso.Position.Z, (x["Right Leg"] * V(0, -1, 0)).Z
		up, lo, hi = up + x.Torso.UpVector.Y / n, math.min(lo, arm), math.max(hi, arm)
		against += (if arm * leg < 0 then 1 else 0) / n
	end
	check(Controller.state(me) == "Walk" and up > 0.97, "andando: corpo ereto", up)
	check(lo < -0.5 and hi > 0.6 and against > 0.6, "andando: os braços balançam para a frente e para trás, ao contrário das pernas", string.format("%.2f a %.2f, %.2f", lo, hi, against))
end
check(swing > 2 and swing < 4.6, "corrida: os braços vão da frente para trás do corpo (studs)", string.format("%.2f / %.2f", calm, swing))
check(math.abs(fast - calm) < 0.1 and math.abs(sway - swing) < 0.2, "todo lutador corre com a corrida do pacote", string.format("%.2f contra %.2f, %.2f", fast, calm, sway))
for _ = 1, 40 do
	root.CFrame *= CFrame.Angles(0, 0.05, 0)
	go(1 / 60, 0, 0, 26, true)
end
check(parts(me).Torso.UpVector.X < -0.08, "curva para a esquerda: o corpo deita para dentro", parts(me).Torso.UpVector.X)
go(1, 0, 0, 0, true)

root.CFrame = CF(0, 3, 0)
q.Character.HumanoidRootPart.CFrame = CF(0, 3, -12)
SIM.frames(30)

-- COMBATE
Remotes.PowerEffect.OnClientEvent:Fire(p, 1, "Hit", root.Position, 1, true)
SIM.frames(30)
check(Controller.state(me) == "CombatIdle", "bateu: entra em guarda", Controller.state(me))
SIM.run(6)
SIM.frames(20)
check(Controller.state(me) == "Idle", "sem luta: volta ao parado", Controller.state(me))
local far = {}
for i = 1, 4 do
	check(HeroMoves.clip(me, "Punch" .. i, 0.42, false) and true, "golpe " .. i .. " aceito")
	SIM.frames(8)
	local x = parts(me)
	far[i] = x
	check(Controller.state(me) == "Punch" .. i, "golpe " .. i .. " aparece", Controller.state(me))
	SIM.frames(40)
end
check((far[1]["Left Arm"] * V(0, -1, 0)).Z < -1.6 and (far[2]["Right Arm"] * V(0, -1, 0)).Z < -1.6, "os socos chegam à frente")
check((far[3]["Left Leg"] * V(0, -1, 0)).Y > -2 and (far[4]["Right Arm"] * V(0, -1, 0)).Y > 1.3, "o chute sobe e o gancho vai para cima", (far[3]["Left Leg"] * V(0, -1, 0)).Y .. " " .. (far[4]["Right Arm"] * V(0, -1, 0)).Y)
check(Controller.state(me) ~= "Punch4" and Controller.Actors[me].layer == nil, "depois do golpe volta ao estado certo")

-- PULOS E GESTO: os pulos alternam a perna, o espelho é exato e o gesto toca sem parar as pernas
do
	local Clips = Library.Clips
	local D = require(A.AnimationDefinitions)
	local P = require(A.MovimentoPack)
	local V2 = require(A.MovimentoV2Pack)
	check(Clips.Run == V2.V2Corre and Clips.Walk == V2.V2Anda and Clips.Jog == V2.V2Trote and Clips.Jump == V2.V2Pula and Clips.Climb == V2.V2Escala and Clips.Back == V2.V2Tras, "andar, trote, corrida, pulo e escalada são os do movimento V2")
	check(Clips.Idle == V2.V2Parado and Clips.CombatIdle == P.MovGuard and Clips.Fall == V2.V2Cai, "parado e queda são do V2; em guarda, a do pacote de movimento")
	check(Clips.LandHard == P.MovLand2 and Clips.Point == D.PackPoint and D.Idle ~= nil and D.Run ~= nil and D.PackRun ~= nil, "o que o pacote não tem continua, e as animações antigas estão guardadas")
	local function mirrored(name, twin, u)
		local a, b = Library.body(name, u, Adapter.body()), Library.body(twin, u, Adapter.body())
		local worst = 0
		for l, r in pairs({ RA = "LA", LA = "RA", RL = "LL", LL = "RL", Torso = "Torso", Head = "Head" }) do
			for _, at in ipairs({ V(0.3, -1, 0.5), V(-0.5, 1, 0.2) }) do
				local x, y = a[l] * at, b[r] * V(-at.X, at.Y, at.Z)
				worst = math.max(worst, (V(-x.X, x.Y, x.Z) - y).Magnitude)
			end
		end
		return worst
	end
	check(mirrored("Jump", "JumpB", 0.4) < 1e-3 and mirrored("Fall", "FallB", 0.4) < 1e-3, "versão espelhada correta", mirrored("Jump", "JumpB", 0.4))
	do -- cada quadro do pacote, montado pelo jogo, tem o corpo inteiro no lugar: braço no ombro e cabeça no pescoço
		local worst = 0
		for name, clip in pairs(P) do
			for i = 0, clip.Count do
				local b = Library.body(name, i / clip.Count, Adapter.body())
				worst = math.max(worst, (b.Head * V(0, -0.5, 0) - V(0, 1, 0)).Magnitude)
			end
		end
		check(worst < 0.35, "a cabeça nunca sai do pescoço em nenhum quadro do pacote", worst)
	end
	local feet = {}
	for i = 1, 2 do
		go(0.3, 0, 40, 0, false)
		feet[i] = Controller.Actors[me].flip
		go(0.2, 0, -30, 0, false)
		go(0.8, 0, 0, 0, true)
	end
	check(feet[1] ~= feet[2], "um pulo com cada perna")
	SIM.run(0.1)
	Remotes.PowerEffect.OnClientEvent:Fire(p, "", "Gesto", root.Position)
	SIM.frames(58)
	check(Controller.state(me) == "Point" and (parts(me)["Right Arm"] * V(0, -1, 0)).Z < -1, "apontar: o braço direito vai para a frente", (parts(me)["Right Arm"] * V(0, -1, 0)).Z)
	SIM.frames(80)
	check(Controller.Actors[me].layer == nil, "e o gesto acaba sozinho")
end

-- ESQUIVAS e PULO NO AR pelo aviso do servidor
for name, dir in pairs({ DashF = V(0, 0, -1), DashB = V(0, 0, 1), DashR = V(1, 0, 0), DashL = V(-1, 0, 0) }) do
	Remotes.PowerEffect.OnClientEvent:Fire(p, 1, "Dash", root.Position, root.CFrame:VectorToWorldSpace(dir))
	SIM.frames(8)
	check(Controller.state(me) == name, "esquiva " .. name, Controller.state(me))
	SIM.frames(50)
end
Remotes.PowerEffect.OnClientEvent:Fire(p, 1, "AirJump", root.Position, 1, 1)
SIM.frames(15)
check(Controller.state(me) == "AirJump" and parts(me).Torso.UpVector.Y < 0.3, "pulo no ar: cambalhota", parts(me).Torso.UpVector.Y)
SIM.frames(60)
check(parts(me).Torso.UpVector.Y > 0.9, "e termina em pé")

-- BLOQUEIO: entra, segura, treme, solta
p:SetAttribute("Blocking", true)
SIM.frames(30)
local guard = parts(me)
check(Controller.state(me) == "Block" and (guard["Right Arm"] * V(0, -1, 0)).Z < -1, "bloqueio com os braços na frente", Controller.state(me))
root.AssemblyLinearVelocity = V(0, 0, -10)
SIM.frames(20)
check(Controller.state(me) == "Block" and Controller.Actors[me].memory.state == "Walk", "anda com a guarda erguida", Controller.Actors[me].memory.state)
root.AssemblyLinearVelocity = V(0, 0, 0)
Remotes.PowerEffect.OnClientEvent:Fire(p, 1, "BlockHit", root.Position)
SIM.frames(30)
check(Controller.state(me) == "Block", "aguenta o golpe e continua", Controller.state(me))
p:SetAttribute("Blocking", false)
SIM.frames(60)
check(Controller.Actors[me].layer == nil, "solta a guarda")

-- DANO: leve e médio; não corta golpe
SIM.frames(40)
hum.Health = 96
SIM.frames(6)
hum.HealthChanged:Fire(96)
SIM.frames(6)
check(Controller.state(me) == "HurtLight", "dano leve", Controller.state(me))
SIM.run(1)
SIM.frames(30)
hum.Health = 70
hum.HealthChanged:Fire(70)
SIM.frames(6)
check(Controller.state(me) == "HurtMedium", "dano médio", Controller.state(me))
SIM.run(1)
SIM.frames(30)
HeroMoves.clip(me, "Punch2", 0.42, false)
hum.Health = 60
hum.HealthChanged:Fire(60)
SIM.frames(5)
check(Controller.state(me) == "Punch2", "apanhar não corta o golpe que já saiu", Controller.state(me))
SIM.frames(60)

-- HABILIDADES: as poses antigas (15 juntas) valem no R6, e no fim volta tudo
local lowest, high = 0, 0
for _, kind in ipairs({ "Selo", "Cruzados" }) do
	check(HeroMoves.play(me, function(t)
		return HeroPose.sign(kind, t, 0.8)
	end, 1, true), "sinal de mão " .. kind .. " no R6")
	SIM.frames(30)
	local x = parts(me)
	if kind == "Selo" then
		local r, l = x["Right Arm"] * V(0, -1, 0), x["Left Arm"] * V(0, -1, 0)
		check((r - l).Magnitude < 1.3 and r.Z < -0.7, "as mãos se encontram na frente do peito", (r - l).Magnitude)
	end
	SIM.frames(60)
end
for i = 1, 4 do
	HeroMoves.play(me, function(t)
		return HeroPose.combo(i, t / 0.42)
	end, 0.42, true)
	for _ = 1, 25 do
		SIM.frames(1)
		local x = parts(me)
		for _, leg in ipairs({ "Right Leg", "Left Leg" }) do
			lowest = math.min(lowest, (x[leg] * V(0, -1, 0)).Y + 3)
		end
		high = math.max(high, (x.Torso.Position).Magnitude)
	end
	SIM.frames(20)
end
check(lowest > -0.45 and high < 4, "combos antigos convertidos sem enterrar os pés", lowest)
check(Controller.Actors[me].layer == nil and Controller.state(me) ~= "Attack", "nada fica preso depois da habilidade")
local changed = false
for motor, c in pairs(C0) do
	changed = changed or motor.C0 ~= c[1] or motor.C1 ~= c[2]
end
check(not changed, "C0 e C1 das juntas nunca mudam")

-- ESPADA E MÃOS
local Espada = require(M.Espada)
check(me:FindFirstChild("RightHand") ~= nil and me.RightHand.Transparency == 1 and me.RightHand.CanCollide == false, "pontas invisíveis nas mãos e pés")
check(Espada.build(me, Color3.new(1, 0, 0), Color3.new(1, 1, 1)) ~= nil, "a espada se prende na mão do R6")
Espada.drop(me)
local fx = Instance.new("Folder")
fx.Name = "FxTeste"
fx.Parent = workspace
require(M.Vfx).start(fx)
-- as malhas demoram alguns quadros para montar: cada efeito roda na sua própria tarefa, como no jogo
local function later(fn)
	local done, out = false, nil
	SIM.task.spawn(function()
		out = fn()
		done = true
	end)
	for _ = 1, 400 do
		if done then
			break
		end
		SIM.frames(1)
	end
	return out
end
local palm = later(function()
	return require(M.HandSign).show(me, "Selo", 0.6, Color3.new(1, 0, 0))
end)
check(palm ~= nil and palm:FindFirstChildOfClass("Weld").Part0 == me.RightHand, "os dedos dos sinais aparecem na ponta do braço")
local other = me:FindFirstChild("SignHandLeft")
check(other ~= nil and other:FindFirstChildOfClass("Weld").Part0 == me.LeftHand, "no R6 cada mão do sinal sai do seu braço")
require(M.RastroMaos).play(me, Color3.new(1, 0, 0), 0.3, nil)
check(me.RightHand:FindFirstChild("RastroMao") ~= nil, "o rastro sai da mão do R6")
later(function()
	require(M.VfxRegente).dress(me, 0.5)
end)
require(M.VfxMovimento).afterimage(me, Color3.new(1, 1, 1), 0.2)
SIM.frames(90)
check(me:FindFirstChild("SignHand") == nil, "os dedos somem no fim do sinal")
local spot = root.CFrame
root.CFrame = CF(0, 3.4, 0)
check(later(function()
	return require(M.Queda).settle(me)
end) and math.abs(root.Position.Y - 3) < 0.05, "derrotado, o corpo R6 assenta na altura certa", root.Position.Y)
root.Anchored = false
root.CFrame = spot

-- MONTARIA, ASSENTO E NADO
p:SetAttribute("Mount", "Lobo")
SIM.frames(30)
check(Controller.state(me) == "Ride", "montado", Controller.state(me))
p:SetAttribute("Mount", nil)
hum.SeatPart = Instance.new("Seat")
SIM.frames(30)
check(Controller.state(me) == "Sit", "sentado", Controller.state(me))
hum.SeatPart = nil
SIM.frames(30)
check(Controller.state(me) == "Idle" or Controller.state(me) == "CombatIdle", "levanta", Controller.state(me))

-- LOBBY: a cópia do personagem recebe poses prontas
local twin = me:Clone()
twin.Parent = workspace
check(HeroMoves.play(twin, function()
	return HeroPose.sign("Selo", 0.5, 1)
end, 5, true), "o avatar do lobby aceita pose")
SIM.frames(20)
check(twin:FindFirstChild("RightHand") ~= nil and parts(twin)["Right Arm"].UpVector.Y < 0.9, "e se mexe")
twin:Destroy()
SIM.frames(3)
check(Controller.Actors[twin] == nil, "a cópia apagada some do sistema")

-- INIMIGO R15 continua como antes
local foe = SIM.makeR15(1)
foe.Parent = workspace.Enemies
check(not HeroMoves.clip(foe, "Punch1", 0.4, true) and HeroMoves.play(foe, function()
	return HeroPose.combo(1, 0.5)
end, 1, true) and Controller.Actors[foe] == nil, "inimigos R15 não passam pelo sistema novo")

-- MORTE E RENASCER
check(HeroMoves.fall(me, HeroPose.defeat), "a queda de derrota funciona no R6")
SIM.frames(60)
check(not (HeroMoves.clip(me, "Punch1", 0.4, true) and Controller.state(me) == "Punch1"), "derrotado, nenhum golpe levanta o corpo")
local count = 0
for i = 1, 5 do
	me = put(p, i)
	SIM.frames(12)
end
for _ in pairs(Controller.Actors) do
	count += 1
end
check(count == 2, "cinco renascimentos: só os dois corpos vivos no sistema", count)
check(Controller.state(me) == "Idle" and me.Animate.Disabled == true, "renasce já animado", Controller.state(me))
local arm = parts(me)["Right Arm"].UpVector
check(math.abs(arm.X) + math.abs(arm.Z) > 0.03, "sem pose em T nem corpo travado")

-- VÁRIOS PERSONAGENS: custo
local t0 = os.clock()
local rigs = {}
for i = 1, 20 do
	local m = SIM.makeR6(1)
	m.Parent = workspace
	m:PivotTo(CF(i * 3, 3, 0))
	m.HumanoidRootPart.AssemblyLinearVelocity = V(0, 0, -20)
	Controller.attach(m, nil, true)
	rigs[i] = m
end
SIM.frames(5)
check(Controller.state(rigs[20]) ~= nil, "vinte personagens animados ao mesmo tempo")
for _, m in ipairs(rigs) do
	Controller.detach(m)
	m:Destroy()
end
SIM.removePlayer(q)
SIM.frames(3)
count = 0
for _ in pairs(Controller.Actors) do
	count += 1
end
check(count == 1, "quem sai do jogo sai do sistema", count)

-- CLIPES: a volta fecha sem emenda e todos os números são válidos
local seam, wrong = 0, 0
for name, clip in pairs(Library.Clips) do
	if #clip.Data ~= (clip.Count + 1) * (if clip.Wide then 42 else Library.Size) then
		wrong += 1
	end
	if clip.Loop then
		local a, b, c = Library.body(name, 0.9999, Adapter.body()), Library.body(name, 0, Adapter.body()), Library.body(name, 0.0001, Adapter.body())
		for key in pairs(Adapter.Parts) do
			for _, at in ipairs({ V(0.5, 1, 0.5), V(-0.5, -1, 0.5) }) do
				seam = math.max(seam, (a[key] * at - b[key] * at).Magnitude, (c[key] * at - b[key] * at).Magnitude)
			end
		end
	end
end
check(wrong == 0 and seam < 0.06, "todos os clipes completos e as voltas sem emenda (studs)", seam)
do -- dash do arquivo do dono: para a frente são duas animações que se revezam; de alto e correndo, rolamento
	local seen = {}
	for _ = 1, 2 do
		seen[Library.pick("DashF")] = true
	end
	check(seen.DashFrente1 and seen.DashFrente2 and Library.pick("DashR") == "DashR", "dash para a frente: duas animações que se revezam")
	for state, name in pairs({ DashF = "DashFrente1", DashR = "DashDireita", DashL = "DashEsquerda", DashB = "DashTras" }) do
		check(Library.Clips[state] == Library.Clips[name] and Library.Clips[name].Wide, "o estado " .. state .. " toca a animação do arquivo")
	end
	local actor = Controller.Actors[me]
	root, hum = me.HumanoidRootPart, me.Humanoid -- renasceu: o corpo é outro
	go(0.2, 0, 50, 0, false)
	go(0.5, 0, -110, 20, false)
	local x, low = nil, 9
	for _ = 1, 20 do
		go(1 / 60, 0, 0, 20, true)
		x = parts(me)
		low = math.min(low, x.Torso.UpVector.Y)
	end
	check(actor.roll and low < 0.3, "queda alta correndo: apoia no chão e segue correndo", low)
	go(1, 0, 0, 20, true)
	check(parts(me).Torso.UpVector.Y > 0.6 and (Controller.state(me) == "Run" or Controller.state(me) == "Walk"), "e termina correndo de pé", Controller.state(me))
	go(1, 0, 0, 0, true)
end
for name in pairs(Library.Poses) do
	Library.pose(name)
end
check(#SIM.errors == 0, "nenhum erro", SIM.errors[1])
do -- VIGIA DA TEMPESTADE: quem usa o golpe sobe até a testa do gigante com o próprio avatar
	local Vigia = require(M.VigiaAlado)
	task.spawn(Vigia.preload)
	SIM.frames(300)
	local me = put(p, 0)
	local root = me.HumanoidRootPart
	SIM.frames(30)
	local floor = root.Position
	Vigia.summon(me, function() return root.CFrame end, 3.2, 3.1)
	Vigia.strike(me, root.CFrame.LookVector, { 0.9, 1.52 })
	local lost, high = 0, 0
	local spot: any
	for f = 1, 290 do
		SIM.frames(1)
		local giant = workspace:FindFirstChild("Vigia", true)
		local _, cfs = __MOCK_SOLVE(me)
		local lift = cfs[me.Torso].Position - floor
		high = math.max(high, lift.Y)
		if giant and f > 45 and f < 150 then -- o corpo acompanha a testa: o lugar dele em relação à cabeça não muda
			local at = giant.Cabeca.CFrame:PointToObjectSpace(cfs[me.Torso].Position)
			spot = spot or at
			lost = math.max(lost, (at - spot).Magnitude, at.Z + 1) -- e fica na frente (Z negativo), nunca enterrado
		end
	end
	local _, cfs = __MOCK_SOLVE(me)
	check(high > 20 and high < 32, "gigante: o jogador sobe até a testa", high)
	check(lost < 3, "gigante: o jogador fica colado na testa durante os dois golpes", lost)
	check((cfs[me.Torso].Position - floor).Magnitude < 1.2 and (root.Position - floor).Magnitude < 0.5, "gigante: no fim ele volta para o chão e o servidor nunca o viu sair do lugar", string.format("corpo %.1f %.1f %.1f, raiz %.1f", (cfs[me.Torso].Position - floor).X, (cfs[me.Torso].Position - floor).Y, (cfs[me.Torso].Position - floor).Z, (root.Position - floor).Magnitude))
end
print(string.format("RESULTADO: %d OK, %d FALHAS", total - fails, fails))
