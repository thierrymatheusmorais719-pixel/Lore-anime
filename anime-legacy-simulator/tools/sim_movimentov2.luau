-- Teste do MOVIMENTO V2 com os scripts REAIS do jogo, num mundo de caixas com gravidade e colisão simples (fora do Roblox Studio)
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 else bad += 1 end
	print((if c then "  OK    " else "  FALHA ") .. name .. (if c or extra == nil then "" else "  (" .. (if typeof(extra) == "Vector3" then string.format("%.1f %.1f %.1f", extra.X, extra.Y, extra.Z) else tostring(extra)) .. ")"))
end
local V, CF = Vector3.new, CFrame.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local UIS = game:GetService("UserInputService")
local M = RS.Modules
local DM = require(SSS.Core.DataManager)
for _, n in ipairs({ "PowerEffect", "DashRequest", "ManobraRequest", "AirJumpRequest", "BlockRequest" }) do
	DM.remote(n, "RemoteEvent")
end
local Remotes = RS.Remotes
-- o mundo: caixas { mínimo, máximo }
local boxes = {}
local function ray(from, way)
	local best, normal = 1, nil
	for _, b in ipairs(boxes) do
		local t0, t1, n = 0, 1, nil
		local hit = true
		for _, a in ipairs({ "X", "Y", "Z" }) do
			local o, d, lo, hi = from[a], way[a], b[1][a], b[2][a]
			if math.abs(d) < 1e-9 then
				if o <= lo or o >= hi then hit = false end
			else
				local x, y = (lo - o) / d, (hi - o) / d
				local s = -1
				if x > y then x, y, s = y, x, 1 end
				if x > t0 then t0, n = x, V(if a == "X" then s else 0, if a == "Y" then s else 0, if a == "Z" then s else 0) end
				t1 = math.min(t1, y)
			end
		end
		if hit and n and t0 <= t1 and t0 < best then best, normal = t0, n end
	end
	return if normal then { Position = from + way * best, Normal = normal, Instance = workspace, Material = Enum.Material.Concrete, Distance = way.Magnitude * best } else nil
end
workspace.Raycast = function(_, from, way) return ray(from, way) end
local function inside(p, size)
	for _, b in ipairs(boxes) do
		if p.X + size.X / 2 > b[1].X and p.X - size.X / 2 < b[2].X and p.Y + size.Y / 2 > b[1].Y and p.Y - size.Y / 2 < b[2].Y and p.Z + size.Z / 2 > b[1].Z and p.Z - size.Z / 2 < b[2].Z then
			return b
		end
	end
	return nil
end
workspace.GetPartBoundsInBox = function(_, at, size) return if inside(at.Position, size) then { workspace } else {} end
workspace.GetPartsInPart = function(_, part) return if inside(part.Position, part.Size) then { workspace } else {} end

local p, q = SIM.addPlayer("Ana", 21), SIM.addPlayer("Beto", 22)
p.CharacterRemoving, q.CharacterRemoving = SIM.Signal(), SIM.Signal()
SIM.setupClient(p, 1600, 900)
if not workspace:FindFirstChild("Enemies") then
	local f = Instance.new("Folder")
	f.Name, f.Parent = "Enemies", workspace
end
for i, who in ipairs({ p, q }) do
	if who.Character then who.Character:Destroy() end
	local c = SIM.makeR6(1)
	c.Name, c.Parent = who.Name, workspace
	c.Humanoid.AutoRotate = true
	c:PivotTo(CF(i * 500 - 500, 3, 0))
	c.Humanoid.MaxHealth, c.Humanoid.Health = 100, 100
	who.Character = c
	who.CharacterAdded:Fire(c)
end
for _, s in ipairs(GAME.client) do
	if s.Name == "AnimacaoR6" or s.Name == "MoveClient" or s.Name == "MovimentoV2Client" then SIM.runScript(s) end
end
SIM.frames(10)
local C = require(M.MovimentoV2)
local HeroMoves = require(M.HeroMoves)
local Controller = require(M.AnimationSystem.R6AnimationController)
local me = p.Character
local root, hum = me.HumanoidRootPart, me.Humanoid
local asked = {}
Remotes.ManobraRequest.FireServer = function(_, kind) table.insert(asked, kind) end
local dashes, airs = 0, 0
Remotes.DashRequest.FireServer = function() dashes += 1 end
Remotes.AirJumpRequest.FireServer = function() airs += 1 end
local function said(kind)
	return table.find(asked, kind) ~= nil
end
local GROUND = { V(-4000, -5, -4000), V(4000, 0, 4000) }
local SIZE = V(1.8, 4.6, 1)
-- um quadro: o jogo decide a velocidade, a física do teste anda, cai e encosta
local function frame(dir)
	hum.MoveDirection = dir
	SIM.frames(1)
	local dt, v, at = 1 / 60, root.AssemblyLinearVelocity, root.Position
	if C.Modo.Agora == "Caminho" then return end
	local ground = hum.FloorMaterial ~= Enum.Material.Air
	if C.Modo.Agora == "" and ground then v = dir * (if p:GetAttribute("Sprinting") then 26.4 else 16) + V(0, v.Y, 0) end
	v -= V(0, 196.2 * dt, 0)
	for _, a in ipairs({ V(1, 0, 0), V(0, 0, 1), V(0, 1, 0) }) do
		local step = a * (v * a)
		local to = at + step * dt
		local center = to - V(0, 0.35, 0)
		if inside(center, SIZE) then
			v -= step
		else
			at = to
		end
	end
	local floor = ray(at, V(0, -3.25, 0))
	if floor and v.Y <= 0.1 then
		at = V(at.X, floor.Position.Y + 3, at.Z)
		v = V(v.X, 0, v.Z)
		hum.FloorMaterial = Enum.Material.Concrete
	else
		hum.FloorMaterial = Enum.Material.Air
	end
	root.CFrame = root.CFrame.Rotation + at
	root.AssemblyLinearVelocity = v
end
local function reset(at, list, sprint)
	boxes = { GROUND }
	for _, b in ipairs(list or {}) do table.insert(boxes, b) end
	for _ = 1, 50 do SIM.frames(1) end
	root.CFrame, root.AssemblyLinearVelocity = CF(at), V(0, 0, 0)
	hum.FloorMaterial = Enum.Material.Concrete
	p:SetAttribute("Sprinting", sprint ~= false)
	p:SetAttribute("Stamina", 100)
	frame(V(0, 0, 0)) frame(V(0, 0, 0))
	table.clear(asked)
	airs, dashes = 0, 0
end
local F = V(0, 0, -1)
local function run(n, dir, each)
	for i = 1, n do
		frame(dir)
		if each then each(i) end
	end
end
local function key(k, down)
	(if down then UIS.InputBegan else UIS.InputEnded):Fire({ KeyCode = k, UserInputType = Enum.UserInputType.Keyboard }, false)
end
local function jump()
	UIS.JumpRequest:Fire()
	if C.Modo.Agora == "" and hum.FloorMaterial ~= Enum.Material.Air and not said("Longo") then
		root.AssemblyLinearVelocity = V(root.AssemblyLinearVelocity.X, 50, root.AssemblyLinearVelocity.Z)
		root.CFrame += V(0, 0.3, 0)
		hum.FloorMaterial = Enum.Material.Air
	end
end

print("== Deslizar")
reset(V(0, 3, 0))
run(30, F)
local before = root.Position
key(C.Deslizar.Key, true)
run(3, F)
check(C.Modo.Agora == "Desliza" and said("Desliza"), "correndo, a tecla começa o deslize", C.Modo.Agora)
check(root.AssemblyLinearVelocity.Magnitude > 27, "e dá um impulso", root.AssemblyLinearVelocity.Magnitude)
run(10, F)
check(Controller.state(me) == "V2Desliza", "com a animação do arquivo", Controller.state(me))
key(C.Deslizar.Key, false)
run(90, F)
local went = (root.Position - before).Magnitude
check(C.Modo.Agora == "" and said("Fim") and went > 22, "acaba sozinho, depois de andar um bom pedaço", went)
check(hum.AutoRotate == true, "e devolve o controle do corpo")
reset(V(0, 3, 0), nil, false)
run(20, F)
key(C.Deslizar.Key, true) run(5, F) key(C.Deslizar.Key, false)
check(not said("Desliza"), "andando devagar não desliza")
reset(V(0, 3, 0))
run(30, F)
p:SetAttribute("Stamina", 5)
key(C.Deslizar.Key, true) run(5, F) key(C.Deslizar.Key, false)
check(not said("Desliza"), "sem fôlego não desliza")
reset(V(0, 3, 0))
run(30, F) key(C.Deslizar.Key, true) run(12, F) key(C.Deslizar.Key, false)
jump() run(12, F)
check(C.Modo.Agora == "" and root.Position.Y > 4 and Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude > 30, "pular do deslize leva a velocidade para o ar", root.AssemblyLinearVelocity)
check(C.slide(30, 0, 0.1) < 30 and C.slide(30, 0.5, 0.1) > 30, "no plano freia; ladeira abaixo acelera")

print("== Passar por cima")
local wall3 = { V(-10, 0, -31), V(10, 3, -30) }
reset(V(0, 3, 0), { wall3 })
local top, crossed = 0, false
run(120, F, function() top = math.max(top, root.Position.Y) crossed = crossed or root.Position.Z < -33 end)
check(crossed and (said("Passa1") or said("Passa2") or said("Passa3")), "correndo, passa por cima da mureta sozinho", root.Position)
check(top > 4.3 and top < 7.5, "o corpo sobe o bastante para passar e não voa", top)
reset(V(0, 3, 0), { { V(-10, 0, -31), V(10, 8, -30) } })
run(100, F)
check(#asked == 0 and root.Position.Z > -30, "parede alta não é mureta: fica no lugar", asked[1])
reset(V(0, 3, 0), { { V(-10, 0, -60), V(10, 3, -30) } })
run(100, F)
check(not said("Passa1") and not said("Passa2") and not said("Passa3"), "um degrau largo não é atravessado")
reset(V(0, 3, 0), { wall3, { V(-10, 4.4, -34), V(10, 9, -28) } })
run(100, F)
check(#asked == 0, "sem espaço em cima, não passa", asked[1])
reset(V(0, 3, 0), { { V(-10, 0, -31), V(10, 3, -30) } }, false)
run(100, F)
check(#asked == 0, "andando, só passa se pular", asked[1])
jump() run(3, F)
root.AssemblyLinearVelocity = V(0, 0, -16)

print("== Beirada")
local house = { V(-20, 0, -60), V(20, 9, -30) }
reset(V(0, 3, -18), { house })
run(20, F)
jump()
run(95, F)
check((said("Normal") or said("Rapida")) and math.abs(root.Position.Y - 12) < 0.2 and root.Position.Z < -30, "pula contra o muro de 9 studs e sobe a beirada", root.Position)
check(C.Modo.Agora == "" and hum.AutoRotate, "fica em pé lá em cima, com o controle de volta")
reset(V(0, 3, -26), { { V(-20, 0, -60), V(20, 40, -30) } }, false)
run(10, F) jump() run(60, F)
check(#asked == 0, "parede sem beira: nada acontece", asked[1])
reset(V(0, 3, -26), { house, { V(-20, 11, -60), V(20, 20, -30) } }, false)
run(10, F) jump() run(60, F)
check(#asked == 0, "beirada sem lugar para ficar em pé: não sobe", asked[1])
for kind, climb in pairs(C.Subidas) do
	local l = { edge = V(0, 20, 0), normal = V(0, 0, 1), stand = V(0, 23, -1.3) }
	local last, worst = C.hang(l, climb, 0), 0
	for i = 1, 60 do
		local now = C.hang(l, climb, climb.Time * i / 60)
		worst = math.max(worst, (now - last).Magnitude)
		last = now
	end
	check((last - l.stand).Magnitude < 0.02 and worst < 1.7, "subida " .. kind .. ": acaba em pé e sem salto no caminho", worst)
end

print("== Correr na parede")
local long = { V(3, 0, -300), V(6, 60, 10) }
reset(V(0.8, 3, 0), { long })
run(30, F)
root.CFrame += V(0, 6, 0)
root.AssemblyLinearVelocity = V(0, 20, -26)
hum.FloorMaterial = Enum.Material.Air
local z0 = root.Position.Z
run(12, F)
check(C.Modo.Agora == "Parede" and said("ParedeD"), "no ar, ao lado da parede da direita: corre nela", C.Modo.Agora)
run(20, F)
check(Controller.state(me) == "V2ParedeD" and root.Position.Y > 7 and z0 - root.Position.Z > 12, "segue em frente sem cair", root.Position)
jump()
check(airs == 0, "o pulo na parede não gasta o pulo duplo")
run(6, F)
check(said("SaltaD") and root.AssemblyLinearVelocity.X < -15 and root.AssemblyLinearVelocity.Y > 20, "e joga para longe dela", root.AssemblyLinearVelocity)
run(20, F)
jump()
check(airs == 1, "depois do salto o pulo duplo continua valendo", airs)
reset(V(0.8, 3, 0), { long })
run(30, F)
root.CFrame += V(0, 20, 0) root.AssemblyLinearVelocity = V(0, 0, -26) hum.FloorMaterial = Enum.Material.Air
local held, walls = 0, 0
run(150, F, function() if C.Modo.Agora == "Parede" then held += 1 end end)
for _, k in ipairs(asked) do if k == "ParedeD" then walls += 1 end end
check(held / 60 < C.Parede.Time + 0.1 and held > 40 and walls == 1, "a mesma parede vale uma vez até pisar no chão", held / 60 .. " " .. walls)
reset(V(0, 3, 0), { { V(-6, 0, -300), V(-3, 60, 10) } })
run(30, F)
root.CFrame += V(-0.8, 6, 0) root.AssemblyLinearVelocity = V(0, 20, -26) hum.FloorMaterial = Enum.Material.Air
run(12, F)
check(said("ParedeE"), "parede da esquerda: a animação do outro lado")

print("== Pulo longo e rolamento")
reset(V(0, 33, 0), { { V(-20, 0, -30), V(20, 30, 20) } })
local launched = false
run(150, F, function()
	if not launched and root.Position.Z < -26 then
		launched = true
		jump()
	end
end)
check(said("Longo") and root.Position.Z < -60, "na ponta de um lugar alto, pulo longo", root.Position)
run(40, F)
check(said("Rola"), "e cai rolando", table.concat(asked, " "))
reset(V(0, 3, 0))
run(30, F) jump() run(6, F)
check(not said("Longo"), "no chão plano é o pulo de sempre")
reset(V(0, 30, 0))
hum.FloorMaterial = Enum.Material.Air
local pressed = false
root.AssemblyLinearVelocity = V(0, 0, -26)
run(60, F, function()
	if not pressed and root.Position.Y < 10 then pressed = true key(C.Deslizar.Key, true) end
end)
key(C.Deslizar.Key, false)
check(said("Rola"), "apertar deslizar antes de cair vira rolamento", table.concat(asked, " "))

print("== Quando não pode")
for name, value in pairs({ Mount = "Cavalo", Blocking = true, StunUntil = workspace:GetServerTimeNow() + 1e6, FlyUntil = workspace:GetServerTimeNow() + 1e6 }) do
	reset(V(0, 3, 0))
	run(30, F)
	p:SetAttribute(name, value)
	key(C.Deslizar.Key, true) run(5, F) key(C.Deslizar.Key, false)
	check(not said("Desliza"), "com " .. name .. " não desliza")
	p:SetAttribute(name, nil)
end
reset(V(0, 3, 0))
run(30, F)
me:SetAttribute("EmCena", true)
key(C.Deslizar.Key, true) run(5, F) key(C.Deslizar.Key, false)
check(not said("Desliza"), "em cena não desliza")
me:SetAttribute("EmCena", nil)
reset(V(0, 3, 0), { wall3 })
HeroMoves.clip(me, "V2Beira", 5, true, 9) -- faz de conta que é uma habilidade
Controller.Actors[me].layer.name = "Habilidade"
local state = Controller.state(me)
run(80, F)
check(state == "V2Beira" or #asked == 0, "no meio de uma habilidade não atrapalha", tostring(state) .. " " .. tostring(asked[1]))
HeroMoves.stop(me)
reset(V(0, 3, 0))
run(30, F) key(C.Deslizar.Key, true) run(5, F)
hum.Health = 0
run(3, F)
check(C.Modo.Agora == "", "quem cai derrotado para de deslizar")
hum.Health = 100
key(C.Deslizar.Key, false)

do -- a corrida na parede toca na velocidade do arquivo (0,53 s por volta), sem esticar
	Remotes.PowerEffect.OnClientEvent:Fire(q, "", "Manobra", V(500, 3, 0), nil, "ParedeD")
	SIM.frames(20)
	local L = require(M.AnimationSystem.ProceduralPoseLibrary)
	local A = require(M.AnimationSystem.R6RigAdapter)
	local far = 0
	local first = Controller.Actors[q.Character].layer.body.RL.Position
	for _ = 1, 16 do SIM.frames(1) far = math.max(far, (Controller.Actors[q.Character].layer.body.RL.Position - first).Magnitude) end
	check(far > 0.6 and L.Clips.V2ParedeD.Time < 0.6, "correndo na parede as pernas dão passos de verdade", far)
	Remotes.PowerEffect.OnClientEvent:Fire(q, "", "Manobra", V(500, 3, 0), nil, "Fim")
	SIM.frames(30)
end
print("== Os outros veem")
Remotes.PowerEffect.OnClientEvent:Fire(q, "", "Manobra", V(500, 3, 0), nil, "Desliza")
SIM.frames(30)
check(Controller.state(q.Character) == "V2Desliza", "o outro jogador aparece deslizando", Controller.state(q.Character))
Remotes.PowerEffect.OnClientEvent:Fire(q, "", "Manobra", V(500, 3, 0), nil, "Fim")
SIM.frames(30)
check(Controller.state(q.Character) ~= "V2Desliza", "e para quando ele para")
local Library = require(M.AnimationSystem.ProceduralPoseLibrary)
for kind, look in pairs(C.Mostra) do
	for _, clip in ipairs(look.Clips) do
		if not Library.Clips[clip] then check(false, "falta a animação " .. clip) end
	end
end
check(p:GetAttribute("Mount") == nil and Library.Clips.Run == Library.Clips.V2Corre and Library.Clips.Idle == Library.Clips.V2Parado, "o andar do arquivo é o do jogo")
print(string.format("RESULT %d OK, %d falhas", ok, bad))
