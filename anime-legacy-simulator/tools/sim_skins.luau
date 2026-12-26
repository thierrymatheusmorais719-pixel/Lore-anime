-- Testes das skins R15, do rosto e dos efeitos com um catálogo SIMULADO.
-- Não prova como os itens reais ficam: isso só dá para ver no Roblox.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local GameConfig = require(RS.Modules.GameConfig)
local EnemySkin = require(SSS.Combat.EnemySkin)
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

-- catálogo simulado: anota o pedido; mode = "ok" | "hang" | "down"; broken = itens removidos
local mode, broken, calls = "ok", {}, {}
Players.CreateHumanoidModelFromDescriptionAsync = function(_, d, rig)
	SIM.task.wait(0.5)
	local got = { rig = rig, scale = d.HeightScale, Head = d.Head, Shirt = d.Shirt, Pants = d.Pants, Hair = d.HairAccessory, Hat = d.HatAccessory,
		FaceAccessory = d.FaceAccessory, Back = d.BackAccessory }
	table.insert(calls, got)
	if mode == "hang" then
		SIM.task.wait(1e6)
	elseif mode == "down" then
		error("HTTP 503")
	end
	for _, slot in ipairs({ "Head", "Shirt", "Pants", "Hair", "Hat", "FaceAccessory", "Back" }) do
		if broken[tonumber(got[slot])] then
			error("asset removido")
		end
	end
	local m = SIM.makeR15(d.HeightScale)
	local s = Instance.new("LocalScript")
	s.Name = "Animate"
	s.Parent = m
	local acc = Instance.new("Accessory")
	acc.Parent = m
	local h = Instance.new("Part")
	h.Name = "Handle"
	h.CanCollide = true
	h.Parent = acc
	return m
end
local function config(id, as)
	local c = table.clone(GameConfig.getEnemy(id))
	c.Id = as
	GameConfig.EnemySkins[as] = GameConfig.EnemySkins[id]
	return c
end
local function make(c, seconds)
	local m
	SIM.task.spawn(function()
		m = EnemySkin.create(c)
	end)
	SIM.run(seconds)
	return m
end

for _, id in ipairs({ "Bandido", "NinjaRenegado", "CapitaoEspiritual", "BossImperador" }) do
	calls = {}
	local m = make(config(id, id .. "_ok"), 2)
	local good = m ~= nil and #calls == 1 and calls[1].rig == Enum.HumanoidRigType.R15 and calls[1].scale == GameConfig.getEnemy(id).Scale
	for slot, item in pairs(GameConfig.EnemySkins[id].Items) do
		good = good and tonumber(calls[1][slot]) == item
	end
	check(good, id .. ": pede um avatar R15 no tamanho certo com todos os itens da lista")
	check(m:FindFirstChild("Animate") == nil and m:FindFirstChild("Handle", true).CanCollide == false, id .. ": sem script do avatar; acessório não colide")
end
local c = config("BossImperador", "Boss_quebrado")
calls, broken = {}, { [GameConfig.EnemySkins.BossImperador.Items.Hat] = true }
local m = make(c, 10)
check(m ~= nil and calls[#calls].Hat == nil and calls[#calls].Hair ~= nil, "um item removido do catálogo: só ele fica de fora")
local n = #calls
local a, b = make(c, 0.1), make(c, 0.1)
check(a ~= nil and a ~= b and #calls == n, "os seguintes são cópias do molde, sem novo pedido")
broken, mode = {}, "down"
c = config("Bandido", "Bandido_fora")
local late
SIM.task.spawn(function()
	late = EnemySkin.create(c)
end)
SIM.run(12)
check(late == nil, "catálogo fora do ar: espera, sem boneco improvisado")
mode = "ok"
SIM.run(10)
check(late ~= nil, "catálogo voltou: o inimigo aparece")
mode = "hang"
late = nil
c = config("Bandido", "Bandido_travado")
SIM.task.spawn(function()
	late = EnemySkin.create(c)
end)
SIM.run(20)
mode = "ok"
SIM.run(60)
check(late ~= nil, "catálogo travado: desiste do pedido e tenta de novo")

-- jogo inteiro
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then -- o mar tem os seus testes: sim_sea.luau e sim_waves.luau
		SIM.runScript(s)
	end
end
SIM.run(5)
local list = workspace.Enemies:GetChildren()
local boss, bandit
for _, e in ipairs(list) do
	boss = e:GetAttribute("IsBoss") and e or boss
	bandit = e:GetAttribute("EnemyId") == "Bandido" and e or bandit
end
check(#list == 57, "os 57 inimigos nascem", #list)
local function track(model, id)
	for _, t in ipairs(SIM.tracks) do
		if t.humanoid == model.Humanoid and t.id == "rbxassetid://" .. id then
			return t
		end
	end
	return nil
end
local skin = GameConfig.EnemySkins.Bandido
local idle, walk = track(bandit, skin.IdleAnimation), track(bandit, skin.WalkAnimation)
check(idle and not idle.IsPlaying and bandit.HumanoidRootPart.Anchored, "sem ninguém no servidor: dorme, sem tocar animação")
require(game:GetService("ServerScriptService").Combat.EnemySkin).doze(bandit, false)
check(idle and idle.IsPlaying and walk and not walk.IsPlaying, "parado: toca a animação oficial de parado")
bandit.Humanoid.Running:Fire(10)
check(walk.IsPlaying and math.abs(walk.speed - 10 / 12) < 0.01, "andando: toca a passada no ritmo da velocidade", walk.speed)
bandit.Humanoid.Running:Fire(0)
check(not walk.IsPlaying and idle.IsPlaying, "parou: volta para a animação de parado")

-- rosto e efeitos no cliente
local lp = SIM.addPlayer("Jogador", 1)
SIM.run(1)
SIM.setupClient(lp)
workspace.CurrentCamera.CFrame = CFrame.new(boss.HumanoidRootPart.Position)
for _, s in ipairs(GAME.client) do
	if s.Name == "EnemyFace" then
		SIM.runScript(s)
	end
end
local face = boss.Head:FindFirstChildOfClass("FaceControls")
boss.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
local blinks, was, closedFrames, looked, inRange = 0, false, 0, false, true
for _ = 1, 60 * 40 do
	SIM.frames(1)
	local v = face.LeftEyeClosed or 0
	inRange = inRange and v >= 0 and v <= 1 and v == face.RightEyeClosed
	if v > 0.5 then
		closedFrames += 1
	end
	if v > 0.5 and not was then
		blinks += 1
	end
	was = v > 0.5
	looked = looked or (face.EyesLookLeft or 0) > 0.1 or (face.EyesLookRight or 0) > 0.1
end
check(blinks >= 6 and blinks <= 25, "pisca de vez em quando (40 s)", blinks)
check(inRange and closedFrames < 60 * 40 * 0.1, "os dois olhos juntos, e abertos quase o tempo todo", closedFrames)
check(looked, "parado: olha para os lados")
local mark = Instance.new("Part")
mark.Name = "SlamWarning"
mark.Parent = workspace.BossFx
SIM.frames(60)
check(face.JawDrop > 0.6 and face.LeftBrowLowerer > 0.8, "aviso da pancada: o boss grita, com cara de bravo")
mark:Destroy()

-- todos os efeitos, de todos os poderes, sem erro e sem deixar lixo
local Vfx = require(RS.Modules.Vfx)
local fx = Instance.new("Folder")
fx.Name = "FxTest"
fx.Parent = workspace
Vfx.start(fx)
local pos = boss.HumanoidRootPart.Position
local peak = 0
for _, p in ipairs(GameConfig.Powers) do
	Vfx.hit(pos, p.AuraColor)
	Vfx.skill(p, pos)
	SIM.frames(20)
	peak = math.max(peak, #fx:GetDescendants())
	Vfx.ultimate(p, pos, Vector3.new(1, 0, 0))
	SIM.frames(30)
	peak = math.max(peak, #fx:GetDescendants())
	Vfx.awaken(p, pos)
	SIM.frames(330)
	check(#fx:GetChildren() == 0, p.Name .. ": efeitos somem sozinhos", #fx:GetChildren())
end
Vfx.enemyDown(pos)
Vfx.rebirth(pos, Color3.new(1, 0, 0))
Vfx.bossSlam(pos, 28)
Vfx.bossRage(pos)
SIM.frames(330)
check(#fx:GetChildren() == 0, "derrota, Rebirth, pancada e fúria somem sozinhos")
print("  pico de objetos de efeito ao mesmo tempo: " .. peak)
Vfx.hit(pos + Vector3.new(5000, 0, 0), Color3.new(1, 1, 1))
check(#fx:GetChildren() == 0, "efeito longe da câmera não é criado")
print(string.format("RESULTADO SKINS: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
