-- Testes do Modo Sábio (tecla Y do Vendaval) e do Gamabunta (tecla G): servidor REAL e cliente REAL no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig, PowerConfig = require(RS.Modules.GameConfig), require(RS.Modules.PowerConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM, Guarda = require(SSS.Core.DataManager), require(SSS.Combat.Guarda)
local p = SIM.addPlayer("Dono", 974)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
if not p.Character:FindFirstChild("Head") then -- o corpo simples do simulador não tem cabeça
	local head = Instance.new("Part")
	head.Name, head.Size = "Head", V(1.2, 1.2, 1.2)
	head.CFrame = p.Character.HumanoidRootPart.CFrame * CFrame.new(0, 1.5, 0)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Scale, mesh.Parent = Enum.MeshType.Head, V(1.25, 1.25, 1.25), head
	head.Parent = p.Character
end
DM.givePower(p, "Vendaval") DM.equipPower(p, "Vendaval")
SIM.frames(1500) -- os rostos são pintados aos poucos
local Olhar = require(RS.Modules.OlharTempestade)
local BOSS
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local EAST = V(1, 0, 0)
local sage, toad, rule = GameConfig.ModoSabio, GameConfig.Gamabunta, GameConfig.Guardioes.Gamabunta
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function stand(d)
	SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * d)
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position, BOSS.HumanoidRootPart.Position)
	SIM.frames(2)
end
local function care() BOSS.Humanoid.Health = BOSS.Humanoid.MaxHealth p.Character.Humanoid.Health = p.Character.Humanoid.MaxHealth end
local function hits() return #SIM.messages(p, "DamageIndicator") end
local function attr(name) return p:GetAttribute(name) end
local function left(name) return (attr(name) or 0) - workspace:GetServerTimeNow() end
local function cast(a, d)
	stand(d) care() SIM.run(6) stand(d) care()
	local m, n = #SIM.messages(p, "PowerEffect"), hits()
	fire("TechniqueRequest", a.Id, EAST)
	SIM.run(a.CastTime + 1.8)
	local seen = false
	for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > m and x[3] == a.Id then seen = true end end
	return seen, hits() - n
end
local function hurt()
	local hum = p.Character.Humanoid
	hum.Health = hum.MaxHealth
	Guarda.hurt(p.Character.HumanoidRootPart, 10)
	return hum.MaxHealth - hum.Health
end
local function giant() return workspace:FindFirstChild("Gamabunta", true) end

print("ANTES")
stand(300)
fire("TechniqueRequest", toad.Id, EAST)
SIM.frames(20)
check(left("GuardiaoUntil") <= 0 and left(toad.Id .. "ReadyAt") < 2, "sem o Modo Sábio o Gamabunta não vem, e a recarga não é gasta")
local list = PowerConfig.SageKits.Vendaval
check((cast(list[1], 20)) == false, "sem o modo, os golpes dele não saem")
local normal = PowerConfig.slot("Vendaval", "Z", false)
check((cast(normal, 6)), "os golpes normais continuam saindo")

print("JUNTAR ENERGIA")
stand(300)
local before = hurt()
fire("TechniqueRequest", sage.Id, EAST)
SIM.frames(60)
check(attr("Sabio") ~= true and left("SabioCarga") > 1 and p.Character.HumanoidRootPart.Anchored, "Y: fica parado juntando a energia", left("SabioCarga"))
SIM.frames(150)
check(attr("Sabio") == true and not p.Character.HumanoidRootPart.Anchored, "em 3 segundos o modo começa e solta o corpo")
check(math.abs(left("SabioUntil") - sage.Duration) < 1.5, "dura 80 segundos", left("SabioUntil"))
check(Olhar.masked(p.Character), "o rosto está pintado")
check(Olhar.stage(p.Character) == Olhar.Sage, "os olhos verdes aparecem no rosto", Olhar.stage(p.Character))
local shutSeen, openSeen = false, false
for _ = 1, 480 do
	SIM.frames(1)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position + V(0, 4, -12), p.Character.HumanoidRootPart.Position)
	for _, d in ipairs(p.Character.Head:GetDescendants()) do
		if d.Name == "OlharFechados" then if d.Visible then shutSeen = true else openSeen = true end break end
	end
end
check(shutSeen and openSeen, "e piscam")

print("GOLPES")
for _, a in ipairs(list) do
	local seen, n = cast(a, if a.Slot == "Z" then 30 else 27)
	check(seen and n > 0, a.Slot .. " " .. a.Name .. ": sai e acerta", n)
end
check((cast(normal, 6)) == false, "o Z normal dá lugar ao do Modo Sábio")

print("GAMABUNTA")
stand(26) care()
local n = hits()
fire("TechniqueRequest", toad.Id, EAST)
SIM.frames(20)
local g = giant()
check(g ~= nil and #g:GetChildren() >= 15, "G: o modelo do arquivo aparece", g and #g:GetChildren())
local function low()
	local y = 1e9
	for _, part in ipairs(g and g:GetChildren() or {}) do y = math.min(y, part.Position.Y - part.Size.Y / 2) end
	return y - (p.Character.HumanoidRootPart.Position.Y - 3)
end
check(low() > 25, "ele vem caindo do céu", low())
SIM.frames(70)
check(hits() > n, "a queda acerta quem está perto", hits() - n)
SIM.frames(60)
check(math.abs(low()) < 4, "e pousa no chão", low())
check(math.abs(hurt() - before * rule.Guard) < 0.05, "em cima dele entra menos dano")
stand(26) care()
local m = #SIM.messages(p, "PowerEffect")
n = hits()
for _ = 1, 5 do fire("AttackRequest", BOSS) end
SIM.frames(math.ceil(rule.Hit * 60) + 6)
local steps = {}
for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > m and x[3] == "DonoSoco" then table.insert(steps, x[6]) end end
check(#steps == 1 and hits() - n == 1, "o clique vira uma patada dele, uma de cada vez", #steps .. " / " .. hits() - n)
local high = 0
for _ = 1, 90 do
	p.Character.HumanoidRootPart.CFrame += V(0, 0, 0.5)
	SIM.frames(1)
	high = math.max(high, low())
end
check(high > 3 and high < 16, "andando, ele vai aos pulos", high)
SIM.frames(60)
check(math.abs(low()) < 4, "e para no chão")
local time = left("GuardiaoUntil")
SIM.run(math.max(0, time) + 1)
SIM.frames(60)
check(giant() == nil, "vai embora no tempo dele", time)

print("FIM")
SIM.run(math.max(0, left("SabioUntil")) + 1)
SIM.frames(30)
check(attr("Sabio") ~= true and Olhar.stage(p.Character) == 0, "o modo acaba e o rosto volta ao normal")
check((cast(normal, 6)), "e o Z normal volta")
fire("TechniqueRequest", sage.Id, EAST)
SIM.frames(20)
check(left("SabioCarga") <= 0, "ainda em recarga: não liga de novo")
SIM.run(math.max(0, left(sage.Id .. "ReadyAt")) + 0.5)
stand(300)
fire("TechniqueRequest", sage.Id, EAST)
SIM.frames(40)
p.Character.Humanoid.Health = 0
SIM.run(6)
check(attr("Sabio") ~= true and left("SabioCarga") <= 0, "cair no meio cancela")
print(string.format("RESULTADO SABIO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
