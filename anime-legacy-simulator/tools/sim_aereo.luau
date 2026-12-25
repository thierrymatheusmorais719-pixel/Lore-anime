-- Testes do combate no ar, das reações do corpo e do impacto no chão: servidor REAL e cliente REAL no simulador.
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
local Rules, Chain = GameConfig.Aereo, GameConfig.Chain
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
local p, q = SIM.addPlayer("Lutador", 601), SIM.addPlayer("Rival", 602)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do
	DM.unlockIsland(p, island.Id)
end
local function strongest(boss)
	local best
	for _, m in ipairs(workspace.Enemies:GetChildren()) do
		local c = GameConfig.getEnemy(m:GetAttribute("EnemyId"))
		if m:GetAttribute("Alive") and c and (c.IsBoss == true) == boss and m:FindFirstChild("UpperTorso") and (not best or c.MaxHealth > best.c.MaxHealth) then
			best = { m = m, c = c }
		end
	end
	return best.m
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
local hum = p.Character:FindFirstChildOfClass("Humanoid")
hum.MaxHealth, hum.Health = 1e6, 1e6
local function ground(on)
	hum.FloorMaterial = if on then Enum.Material.Grass else Enum.Material.Air
end
local cast = workspace.Raycast
local floorY = 0
workspace.Raycast = function(_, from, dir)
	if dir.Y < 0 and from.Y >= floorY - 1 and from.Y + dir.Y <= floorY then
		return { Distance = from.Y - floorY, Position = V(from.X, floorY, from.Z), Normal = V(0, 1, 0), Instance = workspace.Islands, Material = Enum.Material.Rock }
	end
	return nil
end
local foe = strongest(false)
floorY = at(foe).Y - 3
local function combo(target, n)
	for i = 1, n do
		ground(true)
		SIM.teleport(p, V(at(target).X + 6, floorY + 3, at(target).Z))
		fire("AttackRequest", p, target)
		SIM.run(if i == n then 0.2 else Chain[i].Time + 0.02)
	end
end
print("LANÇAR")
SIM.run(4)
local base = at(foe).Y
combo(foe, 5)
check(foe:GetAttribute("Reacao") == "Lancado", "o quinto golpe lança o inimigo", foe:GetAttribute("Reacao"))
check(count("PowerEffect", "Launch") == 1, "todos veem o lançamento")
SIM.run(0.35)
check(at(foe).Y - base > Rules.Lift - 1.5 and at(foe).Y - base < Rules.Lift + 1, "sobe até a altura certa, sem passar", at(foe).Y - base)
print("BATER NO AR")
local function up()
	ground(false)
	SIM.teleport(p, at(foe) + V(4, 0, 0))
end
SIM.clearMessages(p)
for i = 1, 60 do -- clicando sem parar
	up()
	fire("AttackRequest", p, foe)
	SIM.run(0.03, 0.03)
	if count("PowerEffect", "Aerial") > 0 then
		break
	end
end
check(count("PowerEffect", "AirHit") == Rules.MaxHits, "no ar cabem só três golpes", count("PowerEffect", "AirHit"))
SIM.run(0.7)
check(count("PowerEffect", "Aerial") == 1 and foe:GetAttribute("Reacao") == "Caido", "o clique seguinte crava o inimigo no chão", foe:GetAttribute("Reacao"))
check(foe:GetAttribute("QuedaForte") == true and math.abs(at(foe).Y - base) < 0.6, "bate no chão com força e não atravessa", at(foe).Y - base)
SIM.run(Rules.Down + 0.3)
check(foe:GetAttribute("Reacao") == nil, "levanta sozinho", foe:GetAttribute("Reacao"))
print("SEM SEQUÊNCIA INFINITA")
if foe:GetAttribute("Alive") then
	SIM.run(0.6)
	SIM.clearMessages(p)
	combo(foe, 5)
	check(count("PowerEffect", "Launch") == 0, "acabou de cair: não pode ser lançado de novo")
	SIM.run(Rules.Rest + 1)
	SIM.clearMessages(p)
	combo(foe, 5)
	check(count("PowerEffect", "Launch") == 1, "depois do descanso, pode")
	local start = os.clock()
	while foe:GetAttribute("Reacao") == "Lancado" and os.clock() - start < 8 do
		SIM.run(0.05)
	end
	check(os.clock() - start < Rules.MaxTime + 1, "ninguém bateu: ele cai sozinho", os.clock() - start)
	SIM.run(2)
	check(math.abs(at(foe).Y - base) < 0.6 and foe:GetAttribute("Reacao") == nil, "e volta ao normal", at(foe).Y - base)
end
local boss = strongest(true)
floorY = at(boss).Y - 3
SIM.run(5)
SIM.clearMessages(p)
combo(boss, 5)
check(count("PowerEffect", "Launch") == 0, "chefe não voa")
print("PVP")
SIM.run(6)
floorY = 0
p:SetAttribute("PvP", true)
q:SetAttribute("PvP", true)
local other = q.Character:FindFirstChildOfClass("Humanoid")
other.MaxHealth, other.Health = 1e6, 1e6
SIM.teleport(q, V(4000, 3, 0))
SIM.clearMessages(q)
for i = 1, 5 do
	ground(true)
	SIM.teleport(p, V(4005, 3, 0))
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(V(4005, 3, 0), V(4000, 3, 0))
	fire("AttackRequest", p, nil)
	SIM.run(if i == 5 then 0.1 else Chain[i].Time + 0.02)
end
check(q.Character:GetAttribute("Reacao") == "Lancado", "no PvP o adversário também sobe", q.Character:GetAttribute("Reacao"))
SIM.run(1.5)
check(q.Character:GetAttribute("Reacao") == nil and ((q:GetAttribute("StunUntil") or 0) < workspace:GetServerTimeNow()), "e recupera o controle")

print("TELA")
SIM.setupClient(p, 1600, 900)
local old = p.Character
local me = SIM.makeR15(1)
me.Name, me.Parent = "Lutador", workspace
p.Character = me
old:Destroy()
me:PivotTo(CFrame.new(0, 3, 0))
for _, n in ipairs({ "MountRequest", "CrewRequest", "CrewEffect", "BoatRequest", "AssignStat" }) do
	DM.remote(n, "RemoteEvent")
end
local dummy = SIM.makeR15(1)
dummy.Name, dummy.Parent = "Alvo", workspace.Enemies
dummy:PivotTo(CFrame.new(0, 3, -5))
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "ReacaoClient" then
		SIM.runScript(s)
	end
end
SIM.frames(120)
workspace.CurrentCamera.CFrame = CFrame.lookAt(V(9, 6, 14), V(0, 3, 0))
local Solo = require(RS.Modules.ImpactoSolo)
local Reacao, PoseChao = require(RS.Modules.Reacao), require(RS.Modules.PoseChao)
for _, kind in ipairs({ "Lancado", "Caido" }) do
	local sample, low, wild = Reacao.pose(kind, if kind == "Caido" then 0.95 else 2.8), 99, false
	for i = 0, 60 do
		local pose = sample(i / 60 * 2.8)
		low = math.min(low, PoseChao.lowest(pose))
		for _, a in pairs(pose) do
			wild = wild or a.X ~= a.X
		end
	end
	check(not wild and (kind == "Lancado" or low > -0.5), kind .. ": pose inteira, sem afundar", low)
end
dummy:SetAttribute("ReacaoAte", workspace:GetServerTimeNow() + 2)
dummy:SetAttribute("Reacao", "Lancado")
SIM.frames(20)
check(dummy.LowerTorso.Root.Transform.UpVector.Y < 0.9, "o corpo arqueia ao ser lançado", dummy.LowerTorso.Root.Transform.UpVector.Y)
Remotes.PowerEffect:FireClient(p, p, "", "Launch", V(0, 3, -5), dummy)
game:GetService("UserInputService").JumpRequest:Fire()
SIM.frames(3)
check(me.HumanoidRootPart:FindFirstChildOfClass("LinearVelocity") ~= nil, "pular leva você até o alvo")
Remotes.PowerEffect:FireClient(p, p, "", "AirHit", V(0, 3, -5), dummy, 1)
SIM.frames(200)
check(me.HumanoidRootPart:FindFirstChildOfClass("LinearVelocity") == nil, "nada continua segurando o seu corpo")
dummy:SetAttribute("Reacao", nil)
SIM.frames(300)
local before = #workspace.LocalFx:GetChildren()
check(Solo.play({ Position = V(0, 0.2, 0), Radius = 12, Intensity = 1.2 }), "impacto no chão: acha o piso e desenha")
SIM.frames(12)
check(Solo.active() > 10, "impacto no chão: as placas se erguem em anel", Solo.active())
local solid = 0
for _, d in ipairs(workspace.LocalFx:GetChildren()) do
	solid += if d:IsA("BasePart") and (d.CanCollide or d.CanQuery) then 1 else 0
end
check(solid == 0, "impacto no chão: ninguém tropeça nas pedras", solid)
for _ = 1, 20 do
	Solo.play({ Position = V(0, 0.2, 0), Radius = 30 })
end
check(Solo.active() <= Solo.Max, "impacto no chão: tem limite de placas", Solo.active())
SIM.frames(420)
check(Solo.active() == 0 and #workspace.LocalFx:GetChildren() <= before, "impacto no chão: tudo some", #workspace.LocalFx:GetChildren() - before)
check(not Solo.play({ Position = V(0, 60, 0), Radius = 12 }), "no ar não inventa chão")
print(string.format("RESULTADO: %d OK, %d falhas, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do
	print("ERRO: " .. tostring(e))
end
