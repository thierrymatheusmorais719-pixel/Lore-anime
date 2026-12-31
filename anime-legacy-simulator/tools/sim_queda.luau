-- COM PODERES APOSENTADOS
-- Testes das animações: todo golpe tem a sua, os pés não afundam no chão, e a derrota (inimigo, chefe e jogador) do servidor à tela.
game:GetService("RunService").RenderStepped = SIM.Signal() -- há módulos do cliente que já ligam o laço ao serem lidos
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
local M = RS.Modules
local GameConfig, PowerConfig = require(M.GameConfig), require(M.PowerConfig)
local Poses, Queda, PoseChao, HeroMoves = require(M.PosePoderes), require(M.Queda), require(M.PoseChao), require(M.HeroMoves)
require(M.Lutas) -- os lutadores registram as poses aqui
local V = Vector3.new

print("GOLPES")
local missing, sunk, wild, total, seen = {}, {}, {}, 0, {}
local function test(power, id, cast, info)
	local sample, length = Poses.get(power, id, cast, info)
	if not sample then
		table.insert(missing, power .. "." .. id)
		return
	end
	total += 1
	local before, sign = nil, ""
	for i = 0, math.ceil(length * 60) do
		local pose = sample(i / 60)
		local low = PoseChao.lowest(pose)
		if low < -0.5 then
			sunk[power .. "." .. id] = string.format("%.2f em %.2f s", low, i / 60)
		end
		for joint, a in pairs(pose) do
			if a.X ~= a.X or (joint ~= "Move" and math.abs(a.X) > 260) then
				wild[power .. "." .. id] = joint
			end
		end
		if i == math.floor(cast * 60) then
			sign = tostring(pose.RightShoulder) .. tostring(pose.LeftShoulder)
		end
	end
	seen[sign] = (seen[sign] or 0) + 1
end
local OWN = { GuerraIndigo = true, RegenteCrepusculo = true } -- as artes destes dois ficam no HeroPose e no LegiaoPoses
for _, power in ipairs(GameConfig.Powers) do
	local kit = PowerConfig.kit(power.Id)
	for _, a in ipairs(kit and kit.Abilities or {}) do
		if not (power.Id == "RegenteCrepusculo" and a.Slot ~= "F") then
			local cast = if a.Shape == "Dash" then a.Range / a.Speed elseif a.Shape == "Blink" then 0.16 else a.CastTime
			test(power.Id, a.Id, cast, { Hits = a.Hits, Interval = a.Interval })
		end
	end
	if not OWN[power.Id] and not power.SemGolpes then
		if not PowerConfig.slot(power.Id, "Z") then
			test(power.Id, "Skill", if power.Pull then power.Pull.Time else 0)
		end
		if power.Projectile and not power.Projectile.Hold then
			test(power.Id, "Merge", power.Projectile.Charge)
		elseif not power.Projectile and not PowerConfig.slot(power.Id, "V") then
			test(power.Id, "Ultimate", 0.25)
		end
		for _, tech in ipairs(power.Techniques or {}) do
			if tech.Kind == "Repel" then
				test(power.Id, tech.Id, tech.Charge)
			end
		end
	end
	test(power.Id, "Awaken", 0.28)
end
check(#missing == 0 and total > 60, "todo golpe tem a sua animação (" .. total .. ")", table.concat(missing, ", "))
local name, how = next(sunk)
check(name == nil, "nenhuma animação afunda no chão", name and name .. " " .. how)
check(next(wild) == nil, "nenhuma junta faz ângulo impossível", next(wild))
local kinds = 0
for _ in pairs(seen) do
	kinds += 1
end
check(kinds >= 48, "os golpes não repetem o mesmo gesto", kinds)

print("QUEDAS")
for id, fall in pairs(Queda.Falls) do
	local pose = Queda.pose(id)
	local low, stop = 0, fall.Keys[#fall.Keys][1]
	for i = 0, math.ceil(stop * 60) do
		low = math.min(low, PoseChao.lowest(pose(i / 60)))
	end
	local last = pose(stop + 3)
	check(low > -0.5 and math.abs(PoseChao.lowest(last)) < 0.03 and math.abs(last.Root.X) > 80, id .. ": termina deitado e encostado no chão", string.format("%.2f / %.2f", low, PoseChao.lowest(last)))
	check(stop < Queda.Stay.Enemy - Queda.Fade or id == "Chefe" and stop < Queda.Stay.Boss - Queda.Fade, id .. ": acaba antes de o corpo sumir", stop)
end
local at = CFrame.lookAt(V(0, 3, 0), V(0, 3, -10))
check(Queda.choose(at, V(0, 3, 8), true, 1) == "Joelhos", "golpe pelas costas: tomba para a frente")

print("SERVIDOR E TELA")
for _, id in ipairs({ "Bandido", "BossImperador" }) do
	GameConfig.getEnemy(id).MaxHealth = 40 -- luta curta: aqui só interessa a queda
end
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then
		SIM.runScript(s)
	end
end
SIM.run(3)
local p = SIM.addPlayer("Tester", 502)
SIM.run(3)
workspace.Raycast = function(_, from, dir) -- chão liso logo abaixo de quem pergunta, sem paredes
	if dir.Y < 0 and math.abs(dir.X) < 0.1 then
		return { Distance = 3, Position = V(from.X, from.Y - 3, from.Z), Normal = V(0, 1, 0), Instance = workspace.Islands, Material = Enum.Material.Grass }
	end
	return nil
end
SIM.setupClient(p, 1600, 900)
local DM = require(game:GetService("ServerScriptService").Core.DataManager)
for _, n in ipairs({ "MountRequest", "CrewRequest", "CrewEffect", "BoatRequest", "AssignStat" }) do
	DM.remote(n, "RemoteEvent")
end
for _, s in ipairs(GAME.client) do
	if s.Name == "QuedaClient" or s.Name == "DesfechoClient" or s.Name == "BanditMoves" or s.Name == "EnemyFace" then
		SIM.runScript(s)
	end
end
SIM.frames(30)
local function find(id)
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		if m:GetAttribute("EnemyId") == id and m:GetAttribute("Alive") then
			return m
		end
	end
end
DM.unlockIsland(p, "Palacio")
local function kill(id)
	local m = find(id)
	DM.addKi(p, 1e6)
	for _ = 1, 60 do
		if not m:GetAttribute("Alive") then
			break
		end
		SIM.teleport(p, m.HumanoidRootPart.Position + m.HumanoidRootPart.CFrame.LookVector * 5)
		RS.Remotes.AttackRequest.OnServerEvent:Fire(p, m)
		SIM.run(0.42)
	end
	return m
end
workspace.CurrentCamera.CFrame = CFrame.new(find("Bandido").HumanoidRootPart.Position + V(0, 6, 14))
local m = kill("Bandido")
check(m:GetAttribute("Alive") == false and Queda.Falls[m:GetAttribute("Fall")] ~= nil, "bandido derrotado recebe uma queda", m:GetAttribute("Fall"))
SIM.frames(1)
check(m.HumanoidRootPart.Anchored == true and m.Parent ~= nil, "o corpo fica preso no lugar e continua na tela")
SIM.frames(80)
local lean = m.LowerTorso.Root.Transform.LookVector.Y
check(m.Parent ~= nil and math.abs(lean) > 0.9, "na tela o corpo está deitado", lean)
check(HeroMoves.play(m, function() return {} end, 1, true) and math.abs(m.LowerTorso.Root.Transform.LookVector.Y) > 0.9, "golpe atrasado não levanta o derrotado")
SIM.frames(48)
check(m.Parent == nil or (m.UpperTorso.LocalTransparencyModifier or 0) > 0.05, "o corpo se desfaz no fim", m.Parent and m.UpperTorso.LocalTransparencyModifier)
SIM.frames(60)
check(m.Parent == nil, "e some")
local b = kill("BossImperador")
check(b:GetAttribute("Fall") == "Chefe", "o chefe tem a queda própria", b:GetAttribute("Fall"))
SIM.run(3.4)
check(b.Parent ~= nil and math.abs(b.LowerTorso.Root.Transform.LookVector.Y) > 0.9, "o chefe luta para ficar em pé e só então desaba")

-- jogador
local avatar = SIM.makeR15(1)
avatar.Name = p.Name
avatar.Parent = workspace
avatar:PivotTo(CFrame.new(0, 53, 0))
avatar:FindFirstChildOfClass("Humanoid").Health = 100
p.Character = avatar
p.CharacterAdded:Fire(avatar)
SIM.frames(5)
local hum = avatar:FindFirstChildOfClass("Humanoid")
hum.HipHeight = 2
hum.Health = 0
hum.Died:Fire()
SIM.frames(130)
check(avatar.HumanoidRootPart.Anchored == true and math.abs(avatar.LowerTorso.Root.Transform.LookVector.Y) > 0.9, "jogador derrotado cai com a animação", avatar.LowerTorso.Root.Transform.LookVector.Y)
check(p.PlayerGui.DesfechoHUD ~= nil, "a tela de derrota continua")
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. e)
end
print(string.format("RESULTADO: %d OK, %d falhas, %d erros de script", ok, bad, #SIM.errors))
