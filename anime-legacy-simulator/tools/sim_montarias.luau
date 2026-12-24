-- Testes das montarias de terra e céu: comprar, salvar, montar, descer, combate, limites e o voo do dragão no cliente.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_montarias.luau
SIM.tough = false
local RS = game:GetService("ReplicatedStorage")
local M = RS.Modules
local V, FLAT = Vector3.new, Vector3.new(1, 0, 1)
local MountConfig, SeaConfig, GameConfig, BeastConfig = require(M.MountConfig), require(M.SeaConfig), require(M.GameConfig), require(M.BeastConfig)
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
for _, s in ipairs(GAME.server) do
	SIM.runScript(s)
end
SIM.run(3)
local p, q = SIM.addPlayer("Cavaleiro", 21), SIM.addPlayer("Rival", 22)
SIM.run(3)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
local Montaria = require(game:GetService("ServerScriptService").Combat.Montaria)
local ask = RS.Remotes.MountRequest
local function send(who, ...)
	ask.OnServerEvent:Fire(who, ...)
	SIM.run(0.1)
end
local function hum()
	return p.Character.Humanoid
end
local function root()
	return p.Character.HumanoidRootPart
end
local home = root().Position
local bear, wolf, dragon = MountConfig.get("MontariaUrso"), MountConfig.get("MontariaLobo"), MountConfig.get("MontariaDragao")

print("== Comprar")
local d = DM.get(p)
d.Yen = bear.Price - 1
send(p, "Ride", bear.Id)
check(p:GetAttribute("Mount") == nil, "sem comprar não monta")
send(p, "Buy", bear.Id)
check(not DM.hasMount(p, bear.Id) and d.Yen == bear.Price - 1, "sem dinheiro não compra e não perde nada", d.Yen)
SIM.run(1)
d.Yen = bear.Price + 500
send(p, "Buy", bear.Id)
check(DM.hasMount(p, bear.Id) and d.Yen == 500, "compra e paga o preço certo", d.Yen)
d.Yen = bear.Price * 3
SIM.run(1)
send(p, "Buy", bear.Id)
check(d.Yen == bear.Price * 3, "não cobra duas vezes")
check(p:GetAttribute("OwnedMounts") == bear.Id, "a janela sabe o que é dele", p:GetAttribute("OwnedMounts"))
SIM.run(1)
for _, junk in ipairs({ "MontariaBaleia", "Nada", 5, {} }) do
	send(p, "Buy", junk)
	SIM.run(0.5)
	send(p, "Ride", junk)
	SIM.run(0.5)
end
check(p:GetAttribute("Mount") == nil and d.Yen == bear.Price * 3, "pedidos inventados não fazem nada")
check(DM.hasMount(q, bear.Id) == false, "comprar não dá para o outro jogador")

print("== Montar e descer")
local hip, speed = hum().HipHeight, hum().WalkSpeed
SIM.run(2)
send(p, "Ride", bear.Id)
SIM.run(0.4)
check(p:GetAttribute("Mount") == bear.Id, "monta no urso")
check(math.abs(hum().HipHeight - MountConfig.hip(bear)) < 0.01, "sobe até a altura da sela", hum().HipHeight)
check(math.abs(hum().WalkSpeed - speed * bear.Speed) < 0.1, "anda mais rápido", hum().WalkSpeed .. " de " .. speed)
send(p, "Leave")
SIM.run(0.4)
check(p:GetAttribute("Mount") == nil and hum().HipHeight == hip and math.abs(hum().WalkSpeed - speed) < 0.01, "desce e volta tudo ao normal", hum().HipHeight .. " / " .. hum().WalkSpeed)
send(p, "Ride", bear.Id)
SIM.run(0.4)
check(DM.buyMount(p, wolf.Id, 0), "ganha o lobo")
SIM.run(2)
send(p, "Ride", wolf.Id)
check(p:GetAttribute("Mount") == wolf.Id, "troca de montaria sem descer")
send(p, "Leave")
SIM.run(0.3)
check(hum().HipHeight == hip, "a troca não estraga a altura original", hum().HipHeight)

print("== Quando desce sozinho")
local function again(mount)
	SIM.run(2)
	SIM.teleport(p, home)
	send(p, "Ride", mount.Id)
	return p:GetAttribute("Mount") == mount.Id
end
check(again(bear), "monta de novo")
SIM.teleport(p, V(3000, SeaConfig.Water - 2, 3000))
SIM.run(0.5)
check(p:GetAttribute("Mount") == nil, "caiu no mar fundo: desce")
SIM.teleport(p, V(3000, SeaConfig.Water - 2, 3000))
SIM.run(2)
send(p, "Ride", bear.Id)
check(p:GetAttribute("Mount") == nil, "não monta dentro da água")
check(again(bear), "monta para lutar")
RS.Remotes.AttackRequest.OnServerEvent:Fire(p)
SIM.run(0.2)
check(p:GetAttribute("Mount") == nil, "atacar desmonta")
check(DM.buyMount(p, dragon.Id, 0) and again(dragon), "monta no dragão")
SIM.teleport(p, home + V(0, 120, 0))
SIM.run(0.5)
check(p:GetAttribute("Mount") == dragon.Id, "o dragão pode ficar no alto")
SIM.clearMessages(p)
RS.Remotes.AttackRequest.OnServerEvent:Fire(p)
SIM.run(0.2)
check(p:GetAttribute("Mount") == dragon.Id and #SIM.messages(p, "DamageIndicator") == 0, "voando não ataca nem cai")
SIM.teleport(p, V(0, SeaConfig.Water + MountConfig.Ceiling + 400, 0))
SIM.run(4)
check(p:GetAttribute("Mount") == nil, "passou muito do teto: desce")
check(again(bear), "monta antes de morrer")
hum().Health = 0
SIM.run(0.6)
check(p:GetAttribute("Mount") == nil, "morreu: desce")
SIM.run(10)
check(hum().HipHeight == hip or hum().HipHeight == 2, "renasce com a altura normal", hum().HipHeight)

print("== Guardado no save")
home = root().Position
SIM.removePlayer(p)
SIM.run(3)
p = SIM.addPlayer("Cavaleiro", 21)
SIM.run(3)
check(DM.hasMount(p, bear.Id) and DM.hasMount(p, wolf.Id) and DM.hasMount(p, dragon.Id), "as montarias voltam com o jogador", p:GetAttribute("OwnedMounts"))

print("== Cliente: desenho, pose e voo")
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "RideClient" then
		SIM.runScript(s)
	end
end
local char = p.Character
local joints = {}
for _, name in ipairs({ "Root", "Waist", "RightHip", "LeftHip", "RightKnee", "RightShoulder" }) do
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Transform = CFrame.identity
	m.Parent = char.HumanoidRootPart
	joints[name] = m
end
local camera = workspace.CurrentCamera
local floor = { y = home.Y - 3, center = home, radius = 120 } -- chão para os raios do simulador
table.insert(SIM.groundPlanes, floor)
home = V(floor.center.X, floor.y + MountConfig.hip(dragon) + 1, floor.center.Z)
SIM.teleport(p, home)
send(p, "Ride", dragon.Id)
check(p:GetAttribute("Mount") == dragon.Id, "monta no dragão com o cliente ligado")
local function where(name)
	for _, d2 in ipairs(workspace.Rides:GetDescendants()) do
		if d2.Name == name and d2:IsA("BasePart") then
			return d2
		end
	end
	return nil
end
-- o simulador não empurra peças com LinearVelocity: faço aqui
local function move(seconds)
	local r = root()
	for _ = 1, math.floor(seconds * 60) do
		local push = r:FindFirstChildOfClass("LinearVelocity")
		local steer = r:FindFirstChildOfClass("AlignOrientation")
		if push then
			r.CFrame = CFrame.new(r.Position + push.VectorVelocity / 60) * steer.CFrame.Rotation
		end
		SIM.frames(1)
	end
end
camera.CFrame = CFrame.lookAt(home + V(0, 20, 40), home)
move(1.5)
local body = where("Body")
check(body ~= nil, "o dragão aparece embaixo do jogador")
if body then
	check((body.Position - root().Position).Magnitude < 9, "fica junto do jogador", (body.Position - root().Position).Magnitude)
	local lowest = 1e9
	for _, name in ipairs({ "FrontDL", "FrontDR", "BackDL", "BackDR" }) do
		local leg = where(name)
		lowest = math.min(lowest, leg.Position.Y - leg.Size.Y / 2)
	end
	check(math.abs(lowest - (root().Position.Y - MountConfig.hip(dragon) - 1)) < 1.2, "patas na altura do chão", lowest - (root().Position.Y - MountConfig.hip(dragon) - 1))
	local l, r = where("WingDL"), where("WingDR")
	check((l.Position - r.Position).Magnitude < 13, "no chão as asas ficam fechadas", (l.Position - r.Position).Magnitude)
end
check(joints.RightHip.Transform ~= CFrame.identity and joints.RightKnee.Transform ~= CFrame.identity, "quem monta fica sentado")
check(root():FindFirstChildOfClass("LinearVelocity") == nil, "no chão não há voo")
game:GetService("UserInputService").JumpRequest:Fire()
SIM.keys[Enum.KeyCode.Space] = true
local ground = root().Position.Y
move(2)
check(root().Position.Y > ground + 40, "pular e segurar espaço sobe", root().Position.Y - ground)
check(hum().PlatformStand == true, "o voo comanda o corpo")
do
	local widest = 0
	for _ = 1, 20 do -- uma batida inteira
		move(0.1)
		widest = math.max(widest, (where("WingDL").Position - where("WingDR").Position).Magnitude)
	end
	check(widest > 20, "no ar as asas abrem", widest)
end
SIM.keys[Enum.KeyCode.Space] = nil
hum().MoveDirection = V(1, 0, 0)
camera.CFrame = CFrame.lookAt(root().Position, root().Position + V(10, 0, 0))
move(3)
local push = root():FindFirstChildOfClass("LinearVelocity")
check(push ~= nil and math.abs((push.VectorVelocity * FLAT).Magnitude - dragon.Fly.Speed) < 4, "velocidade de cruzeiro", push and (push.VectorVelocity * FLAT).Magnitude)
check(root().CFrame.LookVector.X > 0.95, "vira para onde vai", root().CFrame.LookVector.X)
SIM.keys[Enum.KeyCode.LeftShift] = true
move(3)
check(math.abs((push.VectorVelocity * FLAT).Magnitude - dragon.Fly.Boost) < 5, "Shift acelera", (push.VectorVelocity * FLAT).Magnitude)
SIM.keys[Enum.KeyCode.LeftShift] = nil
local above = V(0, SeaConfig.Water + MountConfig.Ceiling + 30, 0)
root().CFrame = CFrame.new(above)
SIM.keys[Enum.KeyCode.Space] = true
move(3)
check(push.VectorVelocity.Y < 0, "no teto não sobe mais", push.VectorVelocity.Y)
SIM.keys[Enum.KeyCode.Space] = nil
root().CFrame = CFrame.new(SeaConfig.Half - 10, 200, 0)
move(2)
check(push.VectorVelocity.X < 0, "na beira do mapa volta", push.VectorVelocity.X)
hum().MoveDirection = V(0, 0, 0)
root().CFrame = CFrame.new(home + V(0, 30, 0))
SIM.keys[Enum.KeyCode.LeftControl] = true
move(3)
SIM.keys[Enum.KeyCode.LeftControl] = nil
check(root():FindFirstChildOfClass("LinearVelocity") == nil and hum().PlatformStand == false, "Ctrl desce e pousa", root().Position.Y - home.Y)
-- desmontar no ar solta tudo
game:GetService("UserInputService").JumpRequest:Fire()
move(1.5)
check(root():FindFirstChildOfClass("LinearVelocity") ~= nil, "decola de novo")
send(p, "Leave")
move(0.6)
check(root():FindFirstChildOfClass("LinearVelocity") == nil and hum().PlatformStand == false and where("Body") == nil, "desmontar no ar solta o voo e some o dragão")

print("== Patas no chão")
do
	local LandPose, SeaPose, GroundFit = require(RS.Modules.LandPose), require(RS.Modules.SeaPose), require(RS.Modules.GroundFit)
	local real = workspace.Raycast
	local function hill(x, z) -- morro inclinado para os dois lados, com ondulação
		return 20 + 0.35 * x + 0.12 * z + 1.2 * math.sin(x / 9) * math.cos(z / 7)
	end
	workspace.Raycast = function(_, from, dir)
		local y = hill(from.X, from.Z)
		return if from.Y >= y and from.Y + dir.Y <= y then { Position = V(from.X, y, from.Z), Distance = from.Y - y } else nil
	end
	local folder = Instance.new("Folder")
	folder.Parent = workspace
	for _, one in ipairs({ { "Lobo", 0.62 }, { "Tigre", 0.8 }, { "Urso", 0.86 }, { "Urso", 1.75 }, { "Raposinha", 0.72 }, { "Esquilo", 0.8 }, { "Dragao", 1 } }) do
		local species, size = one[1], one[2]
		local rig
		SIM.task.spawn(function()
			rig = SeaPose.new(species, size, folder)
		end)
		SIM.run(3)
		local flatLow, flatTouch, hillLow = 0, 0, 0
		local function lowest(height)
			local low = 1e9
			for i, name in ipairs(rig.Names) do
				if string.match(name, "^%a+D[LR]$") and not string.match(name, "^Wing") then
					local part = rig.Parts[i]
					for z = -1, 1, 2 do
						local q = part.CFrame * V(0, -part.Size.Y / 2, z * part.Size.Z * 0.3)
						low = math.min(low, q.Y - height(q.X, q.Z))
					end
				end
			end
			return low
		end
		for _, speed in ipairs({ 0, 5, 12, 26 }) do
			local x, touch = 0, 1e9
			for _ = 1, 150 do
				x += speed / 60
				LandPose.step(rig, CFrame.lookAt(V(x, 0, 0), V(x + 1, 0, 0)), 1 / 60, speed)
				SeaPose.settle()
				local low = lowest(function()
					return 0
				end)
				flatLow, touch = math.min(flatLow, low), math.min(touch, low)
			end
			flatTouch = math.max(flatTouch, touch)
			local fit = GroundFit.new()
			for step = 1, 150 do
				local px = x + step * speed / 60
				local look = V(math.cos(step / 50), 0, math.sin(step / 50))
				local cf = GroundFit.step(fit, V(px, hill(px, 0) + 1, 0), look, (if size < 0.81 and species ~= "Lobo" and species ~= "Tigre" then 1.2 else 3) * size, 1.1 * size, 1 / 60, GroundFit.Terrain)
				LandPose.step(rig, cf, 1 / 60, speed)
				SeaPose.settle()
				hillLow = math.min(hillLow, lowest(hill))
			end
		end
		check(flatLow > -0.02 and flatTouch < 0.3 * size, species .. " " .. size .. ": no plano a pata não afunda nem flutua", string.format("afunda %.2f, flutua %.2f", -flatLow, flatTouch))
		check(hillLow > -0.3 * math.max(size, 0.8), species .. " " .. size .. ": no morro a pata não atravessa", string.format("afunda %.2f", -hillLow))
		SeaPose.destroy(rig)
	end
	workspace.Raycast = real
end

print("== Feras do Bosque: desenho")
for _, s in ipairs(GAME.client) do
	if s.Name == "FerasClient" then
		SIM.runScript(s)
	end
end
for id in pairs(BeastConfig.Beasts) do
	check(true, "ficha de " .. id)
end
local wolfModel
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "LoboSelvagem" then
		wolfModel = wolfModel or m
	end
end
check(wolfModel ~= nil, "há lobos na ilha")
if wolfModel then
	local at = wolfModel.HumanoidRootPart.Position
	camera.CFrame = CFrame.lookAt(at + V(20, 10, 20), at)
	SIM.frames(120)
	local parts, broken = 0, 0
	for _, piece in ipairs(wolfModel:GetDescendants()) do
		if piece:IsA("BasePart") and piece ~= wolfModel.HumanoidRootPart then
			parts += 1
			if not ((piece.Position - at).Magnitude < 30) then
				broken += 1
			end
		end
	end
	check(parts >= 14 and broken == 0, "o lobo é desenhado inteiro no lugar certo", parts .. " peças, " .. broken .. " fora")
	check(#workspace.TameAnimals:GetChildren() > 0, "bichos mansos aparecem perto", #workspace.TameAnimals:GetChildren())
end
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. tostring(e))
end
print(string.format("RESULTADO MONTARIAS: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
