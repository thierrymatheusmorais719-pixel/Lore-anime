-- Testes do Guardião Imperfeito (tecla G do ArcoVoltaico): servidor REAL e cliente REAL no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local GameConfig = require(RS.Modules.GameConfig)
local tech, arm = GameConfig.Imperfeito, GameConfig.ImperfeitoBraco
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM, Guarda = require(SSS.Core.DataManager), require(SSS.Combat.Guarda)
local p = SIM.addPlayer("Dono", 972)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
DM.givePower(p, "ArcoVoltaico")
DM.equipPower(p, "ArcoVoltaico")
SIM.frames(300)
local BOSS
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local EAST = V(1, 0, 0)
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function stand(d)
	SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * d)
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position, BOSS.HumanoidRootPart.Position)
	SIM.frames(2)
end
local function hits() return #SIM.messages(p, "DamageIndicator") end
local function left() return (p:GetAttribute("ImperfeitoUntil") or 0) - workspace:GetServerTimeNow() end
local function bones() return workspace:FindFirstChild("Imperfeito", true) end
local function eyes(on)
	if (p:GetAttribute("Olho") == true) ~= on then
		SIM.run(GameConfig.OlharTempestade.Cooldown)
		if on then for _ = 1, 3 do fire("TechniqueRequest", "OlharTempestade", EAST) SIM.frames(math.ceil(GameConfig.OlharFases.Every * 60) + 6) end end -- as três gotas
		fire("TechniqueRequest", "OlharTempestade", EAST)
		SIM.frames(math.ceil((GameConfig.OlharTempestade.Charge + 0.6) * 60))
	end
end

print("CHAMAR")
stand(20)
fire("TechniqueRequest", tech.Id, EAST)
SIM.frames(10)
check(left() <= 0 and (p:GetAttribute(tech.Id .. "ReadyAt") or 0) <= workspace:GetServerTimeNow(), "sem os olhos acesos ele não vem e a recarga não é gasta")
eyes(true)
check(p:GetAttribute("Olho") == true, "os olhos acendem (tecla Y)")
stand(20)
local n = hits()
fire("TechniqueRequest", tech.Id, EAST)
SIM.frames(20)
check(math.abs(left() + 20 / 60 - tech.Duration) < 0.3, "G: fica 25 segundos, sem precisar do Despertar", left())
check(bones() ~= nil, "os ossos aparecem em volta do dono")
SIM.frames(60)
check(hits() - n == 1, "quando os braços fecham, quem está perto leva o golpe", hits() - n)

print("CLIQUES")
SIM.frames(30)
stand(26)
local m = #SIM.messages(p, "PowerEffect")
n = hits()
fire("AttackRequest", BOSS)
fire("AttackRequest", BOSS) -- autoclicker
SIM.frames(30)
local punches = {}
for i, x in ipairs(SIM.messages(p, "PowerEffect")) do if i > m and x[3] == "ImperfeitoSoco" then table.insert(punches, x[6]) end end
check(#punches == 1 and hits() - n == 1, "o clique vira um soco dele, um de cada vez, e acerta a 26 studs", #punches .. " / " .. hits() - n)
SIM.frames(30)
fire("AttackRequest", BOSS)
SIM.frames(30)
for i, x in ipairs(SIM.messages(p, "PowerEffect")) do if i > m and x[3] == "ImperfeitoSoco" then punches[#punches + 1] = x[6] end end
check(punches[#punches] == 2, "o segundo clique usa o outro braço", punches[#punches])
stand(60)
n = hits()
SIM.frames(50)
fire("AttackRequest", BOSS)
SIM.frames(40)
check(hits() == n, "longe demais ele não acerta", hits() - n)

print("DEFESA")
stand(200)
SIM.run(1)
local hum = p.Character.Humanoid
local function hurt()
	hum.Health = hum.MaxHealth
	Guarda.hurt(p.Character.HumanoidRootPart, 10)
	return hum.MaxHealth - hum.Health
end
local with = hurt()
local root = p.Character.HumanoidRootPart
root.CFrame += V(0, 0, 12)
SIM.frames(10)
local b = bones()
check(b and ((b.Tronco.Position - root.Position) * V(1, 0, 1)).Magnitude < 12, "ele acompanha o dono")
SIM.run(left() + 0.5)
SIM.frames(60)
check(left() <= 0 and bones() == nil, "acaba no tempo e o desenho some")
local without = hurt()
check(math.abs(with - without * arm.Guard) < 0.01 and without > 0, "com ele em campo entra só metade do dano", with .. " / " .. without)

print("SAÍDAS")
SIM.run(tech.Cooldown)
fire("TechniqueRequest", tech.Id, EAST)
SIM.frames(90)
check(left() > 0, "volta depois da recarga")
eyes(false)
SIM.frames(20)
check(left() <= 0 and bones() == nil, "apagar os olhos desfaz o guardião")
print(string.format("RESULTADO IMPERFEITO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
