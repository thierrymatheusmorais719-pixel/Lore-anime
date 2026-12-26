-- Testes do Vigia da Tempestade EM CAMPO: servidor REAL e cliente REAL no simulador. Tempo (2 min e meio), golpes, cliques, câmera e fim.
-- O corpo dele andando está em sim_vigia_anda.luau.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local M = RS.Modules
local GameConfig = require(M.GameConfig)
local rule = GameConfig.Vigia
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Dono", 971)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
local Vigia, Cliente = require(M.VigiaAlado), require(M.VigiaCliente)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
DM.givePower(p, "ArcoVoltaico")
DM.equipPower(p, "ArcoVoltaico")
SIM.frames(300)
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function clock() return workspace:GetServerTimeNow() end
local function hurt(from) local n = 0 for i, m in ipairs(SIM.messages(p, "DamageIndicator")) do if i > (from or 0) then n += 1 end end return n end
local function charge() -- enche o Despertar batendo no chefe
	local f = 0
	while (p:GetAttribute("Energy") or 0) < GameConfig.Awakening.MaxEnergy and f < 400 do
		SIM.teleport(p, BOSS.HumanoidRootPart.Position + V(6, 0, 0))
		fire("AttackRequest", BOSS)
		SIM.run(0.5)
		f += 1
	end
end
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local C = "ArcoVoltaicoAltaC"
local EAST = V(1, 0, 0)
local function stand(d) SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * d) SIM.frames(2) end
local function root() return p.Character.HumanoidRootPart end

print("TEMPO")
check(rule.Time == 150 and GameConfig.awakenTime("ArcoVoltaico") == 150 and GameConfig.awakenTime("MolaRubra") == 150 and GameConfig.awakenTime("Zenite") == GameConfig.Awakening.Duration, "Despertar do Sasuke = 2 min e meio; os outros não mudam")
check(math.abs(rule.Reach - Vigia.Reach * Vigia.Scale) < 1, "o alcance do servidor é o das lâminas desenhadas", Vigia.Reach * Vigia.Scale)
fire("TechniqueRequest", C, EAST)
SIM.run(0.2)
check((p:GetAttribute("VigiaUntil") or 0) == 0, "sem Despertar o gigante não vem")
charge()
fire("AwakenRequest")
SIM.frames(6)
check(p:GetAttribute("Awakened") == true and math.abs(p:GetAttribute("AwakenedUntil") - clock() - 150) < 1, "Q: desperto por 150 s", p:GetAttribute("AwakenedUntil") - clock())
fire("TechniqueRequest", C, EAST)
SIM.run(0.2)
check((p:GetAttribute("VigiaUntil") or 0) == 0, "sem os olhos acesos (tecla Y) o gigante não vem")
local Fases = GameConfig.OlharFases
local Artes = require(game:GetService("ServerScriptService").Combat.ArtesGuerra)
for n = 1, 3 do
	fire("TechniqueRequest", "OlharTempestade", EAST)
	fire("TechniqueRequest", "OlharTempestade", EAST) -- dois toques colados contam um só
	SIM.frames(4)
	check(p:GetAttribute("Gotas") == n and p:GetAttribute("Olho") ~= true and Artes.eyeBonus(p, "ArcoVoltaico") == Fases.Bonus[n], "Y: " .. n .. " gota(s), com o dano dessa fase", p:GetAttribute("Gotas"))
	fire("TechniqueRequest", C, EAST)
	SIM.frames(math.ceil(Fases.Every * 60) + 6)
	check((p:GetAttribute("VigiaUntil") or 0) == 0, "só com as gotas o gigante ainda não vem")
end
fire("TechniqueRequest", "OlharTempestade", EAST)
SIM.frames(math.ceil((GameConfig.OlharTempestade.Charge + 0.5) * 60))
check(p:GetAttribute("Olho") == true, "Y: os olhos acendem e ficam acesos")
SIM.run(12) -- chama atrasado de propósito
stand(120)
local seen = hurt()
local born = clock()
fire("TechniqueRequest", C, EAST)
SIM.frames(10)
check(math.abs(p:GetAttribute("VigiaUntil") - born - 150) < 1 and math.abs(p:GetAttribute("AwakenedUntil") - p:GetAttribute("VigiaUntil")) < 0.2, "C: gigante por 150 s, e o Despertar acaba junto com ele", p:GetAttribute("VigiaUntil") - born)
check(Vigia.active(p.Character) and workspace:FindFirstChild("Vigia", true) ~= nil, "o gigante aparece na tela")
SIM.frames(math.ceil((rule.Arrive + 0.9) * 60))
check(hurt() - seen >= 2, "o golpe da tecla C acerta duas vezes quem está a 120 studs, debaixo da lâmina", hurt() - seen)

print("CLIQUES")
SIM.frames(40)
seen = hurt()
local before = #SIM.messages(p, "PowerEffect")
fire("AttackRequest", BOSS)
fire("AttackRequest", BOSS)
SIM.frames(60)
local slashes = 0
for i, m in ipairs(SIM.messages(p, "PowerEffect")) do if i > before and m[3] == "VigiaSlash" then slashes += 1 end end
check(slashes == 1, "dois cliques seguidos = um corte só (o servidor segura o ritmo)", slashes)
check(hurt() - seen == 1, "o corte do clique acerta de longe", hurt() - seen)
SIM.frames(60)
seen = hurt()
SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * (rule.Reach + 60))
SIM.frames(3)
fire("AttackRequest")
SIM.frames(70)
check(hurt() == seen, "além da ponta da espada não acerta", hurt() - seen)
stand(120)
seen = hurt()
fire("TechniqueRequest", "ArcoVoltaicoAltaZ", EAST)
SIM.frames(60)
check((p:GetAttribute("ArcoVoltaicoAltaZReadyAt") or 0) > clock(), "os outros golpes (Z) continuam funcionando com ele em campo")
fire("TechniqueRequest", C, EAST)
SIM.frames(20)
local count = 0
for _, d in ipairs(workspace:GetDescendants()) do if d.Name == "Vigia" then count += 1 end end
check(count == 1 and math.abs(p:GetAttribute("VigiaUntil") - born - 150) < 1, "C de novo: repete o golpe, sem segundo gigante e sem ganhar tempo", count)
SIM.frames(200)

print("FIM")
check(p.CameraMaxZoomDistance == Cliente.Zoom.Far and p.CameraMinZoomDistance == Cliente.Zoom.Near, "a câmera vai longe e a roda do mouse fica livre", p.CameraMinZoomDistance .. " a " .. p.CameraMaxZoomDistance)
check(p.Character.Humanoid.CameraOffset.Y > 200, "a câmera olha para o peito dele", p.Character.Humanoid.CameraOffset.Y)
SIM.run(math.max(0, born + 147 - clock()))
SIM.frames(2)
check(p:GetAttribute("Awakened") == true and p:GetAttribute("VigiaUntil") > clock() and Vigia.active(p.Character), "aos 147 s ainda está em campo", clock() - born)
SIM.run(4)
SIM.frames(120)
check(p:GetAttribute("VigiaUntil") == 0 and p:GetAttribute("Awakened") == false, "aos 150 s o gigante e o Despertar acabam juntos")
check(workspace:FindFirstChild("Vigia", true) == nil and not Vigia.active(p.Character), "ele some da tela sem deixar peça")
check(p.CameraMaxZoomDistance < 200 and p.Character.Humanoid.CameraOffset.Y < 1, "a câmera volta ao normal", p.CameraMaxZoomDistance .. " / " .. p.Character.Humanoid.CameraOffset.Y)

print("QUEDA")
charge()
fire("AwakenRequest")
SIM.run(2)
stand(120)
SIM.run(12)
fire("TechniqueRequest", C, EAST)
SIM.frames(60)
local till = p:GetAttribute("AwakenedUntil")
check(Vigia.active(p.Character), "em campo de novo no Despertar seguinte")
p.Character.Humanoid.Health = 0
SIM.run(1)
SIM.frames(90)
check(p:GetAttribute("VigiaUntil") == 0 and workspace:FindFirstChild("Vigia", true) == nil, "o dono cai: o gigante se desfaz na hora")
check(p:GetAttribute("AwakenedUntil") == till, "e ninguém ganha tempo a mais")
print(string.format("RESULTADO VIGIA: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do print("  ERRO " .. tostring(e)) end
