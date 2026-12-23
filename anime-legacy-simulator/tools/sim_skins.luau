-- Testes das skins R6 com um catálogo SIMULADO (itens bons, item removido, catálogo fora do ar e catálogo travado).
-- Não prova que os itens reais carregam: isso só dá para ver no Roblox.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local GameConfig = require(RS.Modules.GameConfig)
local EnemySkin = require(SSS.EnemySkin)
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
local JOINTS = { "RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" }
local function isR6(m)
	for _, j in ipairs(JOINTS) do
		if not m:FindFirstChild(j, true) then
			return false
		end
	end
	return m:FindFirstChildOfClass("Humanoid").RigType == Enum.HumanoidRigType.R6
end
local function isParts(m)
	return m:FindFirstChild("Hair") ~= nil
end

-- 1) catálogo fora do ar (o simulador não tem essa função): roupa de peças
local fallback = {}
SIM.task.spawn(function()
	for _, c in ipairs(GameConfig.Enemies) do
		fallback[c.Id] = EnemySkin.create(c)
	end
end)
SIM.run(2)
local base = fallback.Bandido
for _, c in ipairs(GameConfig.Enemies) do
	local m = fallback[c.Id]
	check(m ~= nil and isR6(m) and isParts(m), c.Id .. ": sem catálogo, R6 com roupa de peças")
	local at = CFrame.new(10, 50, -20) * CFrame.Angles(0, 0.7, 0)
	m.HumanoidRootPart.CFrame = at
	local parts, cfs = __MOCK_SOLVE(m)
	local want = { Torso = Vector3.new(0, 0, 0), Head = Vector3.new(0, 1.5, 0), ["Right Arm"] = Vector3.new(1.5, 0, 0),
		["Left Arm"] = Vector3.new(-1.5, 0, 0), ["Right Leg"] = Vector3.new(0.5, -2, 0), ["Left Leg"] = Vector3.new(-0.5, -2, 0) }
	local good = true
	for name, v in pairs(want) do
		good = good and (cfs[m:FindFirstChild(name)].Position - at * (v * c.Scale)).Magnitude < 0.02 * c.Scale
	end
	for _, p in ipairs(parts) do
		good = good and cfs[p] ~= nil -- nenhuma peça solta
	end
	check(good, c.Id .. ": juntas colocam cada membro no lugar do R6 padrão")
end

-- catálogo simulado: devolve um R6 e anota o pedido
local mode, broken, calls = "ok", {}, {}
Players.CreateHumanoidModelFromDescriptionAsync = function(_, d, rig)
	SIM.task.wait(0.5)
	local got = { rig = rig, Shirt = d.Shirt, Pants = d.Pants, Hair = d.HairAccessory, Hat = d.HatAccessory, FaceAccessory = d.FaceAccessory, Back = d.BackAccessory }
	table.insert(calls, got)
	if mode == "hang" then
		SIM.task.wait(1e6)
	end
	for _, v in pairs(got) do
		if broken[tonumber(v)] then
			error("asset removido")
		end
	end
	local m = base:Clone()
	for _, x in ipairs(m:GetChildren()) do
		if x.Name == "Hair" then
			x:Destroy()
		end
	end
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
	local good = m ~= nil and not isParts(m) and #calls == 1 and calls[1].rig == Enum.HumanoidRigType.R6
	for slot, item in pairs(GameConfig.EnemySkins[id].Items) do
		good = good and tonumber(calls[1][slot]) == item
	end
	check(good, id .. ": pede ao catálogo um R6 com todos os itens da lista")
	check(m:FindFirstChild("Animate") == nil and m:FindFirstChild("Handle", true).CanCollide == false, id .. ": sem script do avatar; acessório não colide")
	check(math.abs(m.HumanoidRootPart.Size.Y - 2 * GameConfig.getEnemy(id).Scale) < 0.01, id .. ": tamanho certo")
end

local c = config("BossImperador", "Boss_quebrado")
calls, broken = {}, { [GameConfig.EnemySkins.BossImperador.Items.Hat] = true }
local m = make(c, 10)
check(m ~= nil and not isParts(m) and calls[#calls].Hat == nil and calls[#calls].Hair ~= nil, "um item removido do catálogo: só ele fica de fora")
local n = #calls
local a, b = make(c, 0.1), make(c, 0.1)
check(a ~= nil and a ~= b and #calls == n, "os seguintes são cópias do molde, sem novo pedido")
broken, mode = {}, "hang"
m = make(config("Bandido", "Bandido_travado"), 15)
check(m == nil, "catálogo travado: ainda esperando aos 15 s")
m = make(config("Bandido", "Bandido_travado2"), 25)
check(m ~= nil and isParts(m), "catálogo travado: depois de 20 s usa a roupa de peças")
mode = "ok"

-- jogo inteiro com o catálogo respondendo
SIM.run(20)
for _, s in ipairs(GAME.server) do
	SIM.runScript(s)
end
SIM.run(5)
local list = workspace.Enemies:GetChildren()
local boss
local allR6 = true
for _, e in ipairs(list) do
	allR6 = allR6 and isR6(e)
	boss = e:GetAttribute("IsBoss") and e or boss
end
check(#list == 23 and allR6 and boss ~= nil, "os 23 inimigos nascem em R6", #list)

-- animação no cliente
local lp = SIM.addPlayer("Jogador", 1)
SIM.run(1)
SIM.setupClient(lp)
local step = SIM.Signal()
game:GetService("RunService").Stepped = step
workspace.CurrentCamera.CFrame = CFrame.new(boss.HumanoidRootPart.Position)
for _, s in ipairs(GAME.client) do
	if s.Name == "EnemyAnimator" then
		SIM.runScript(s)
	end
end
local function frames(k)
	for _ = 1, k do
		step:Fire(0, 1 / 60)
	end
end
local function maxAngle(name)
	local top = 0
	for _ = 1, 200 do
		frames(1)
		local v = boss:FindFirstChild(name, true).Transform.UpVector
		top = math.max(top, math.deg(math.acos(math.clamp(v.Y, -1, 1))))
	end
	return top
end
boss.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
check(maxAngle("Right Hip") < 3, "parado: pernas quietas")
boss.HumanoidRootPart.AssemblyLinearVelocity = Vector3.new(18, 0, 0)
local walk = maxAngle("Right Hip")
check(walk > 25 and walk < 50, "andando: passada nas pernas", walk)
local mark = Instance.new("Part")
mark.Name = "SlamWarning"
mark.Parent = workspace.BossFx
boss.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
frames(90)
local _, cfs = __MOCK_SOLVE(boss)
check(cfs[boss["Right Arm"]].Position.Y > cfs[boss.Torso].Position.Y + 1, "aviso da pancada: boss ergue os braços")
mark:Destroy()
print(string.format("RESULTADO SKINS: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
