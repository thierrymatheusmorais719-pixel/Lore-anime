-- Testes de presença das formas da tecla G do ArcoVoltaico: em cada fase tem de haver um corpo SÓLIDO na tela, mesmo com o aviso do servidor fora de ordem ou a câmera perto.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS = game:GetService("ReplicatedStorage")
local GameConfig = require(RS.Modules.GameConfig)
local tech, plate, awake = GameConfig.Imperfeito, GameConfig.ImperfeitoArmadura, GameConfig.ImperfeitoDesperto
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local p = SIM.addPlayer("Dono", 973)
SIM.run(2)
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
SIM.frames(200)
local Cliente = require(RS.Modules.ImperfeitoCliente)
for _, name in ipairs({ "Desperto", "Armadura", "Imperfeito" }) do SIM.task.spawn(require(RS.Modules.SeaMesh).pieces, name) end
SIM.task.spawn(require(RS.Modules.GuardiaoDesperto).preload)
SIM.task.spawn(require(RS.Modules.GuardiaoOsso).preload)
SIM.task.spawn(require(RS.Modules.GuardiaoOsso).preloadPlate)
SIM.run(4)
local root = p.Character.HumanoidRootPart
local dir = root.CFrame.LookVector * V(1, 0, 1)
local BODY = { Imperfeito = "Tronco", Desperto = "Corpo", Armadura = "Tronco" }
local function solid(name) -- transparência do corpo da forma (nil = não está)
	local best
	for _, m in ipairs(workspace:GetDescendants()) do
		if m.Name == name and m:IsA("Model") and m:FindFirstChild(BODY[name]) then
			local t = m[BODY[name]].Transparency
			best = math.min(best or 1, t)
		end
	end
	return best
end
local function seen(name) local t = solid(name) return t ~= nil and t < 0.05 end
local function phase(n, time)
	p:SetAttribute("ImperfeitoFase", n)
	p:SetAttribute("ImperfeitoUntil", workspace:GetServerTimeNow() + time)
end
local function call() Cliente.call(p, root.Position, dir) end
local function clear()
	p:SetAttribute("ImperfeitoUntil", 0)
	p:SetAttribute("ImperfeitoFase", 0)
	SIM.frames(90)
end
local function eye(back, up) -- põe a câmera atrás do dono e espera
	for _ = 1, 40 do
		workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position - dir * back + V(0, up, 0), root.Position)
		SIM.frames(1)
		workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position - dir * back + V(0, up, 0), root.Position)
	end
end

print("O AVISO CHEGA ANTES DA FASE")
call()
SIM.frames(2)
phase(1, tech.Duration)
SIM.run(1.5)
check(seen("Imperfeito"), "os ossos aparecem", solid("Imperfeito"))
call() -- o servidor já passou de fase, mas o atributo ainda não chegou
SIM.frames(3)
phase(3, awake.Duration)
eye(60, 25)
SIM.frames(math.ceil((awake.Charge + 0.6) * 60)) -- o tempo de ele se formar
check(seen("Desperto") and solid("Imperfeito") == nil, "o Desperto entra no lugar dos ossos", tostring(solid("Desperto")) .. " / " .. tostring(solid("Imperfeito")))
call()
SIM.frames(3)
phase(2, plate.Duration)
SIM.frames(130)
check(seen("Armadura") and solid("Desperto") == nil, "a armadura entra no lugar do Desperto", tostring(solid("Armadura")) .. " / " .. tostring(solid("Desperto")))
clear()
check(not solid("Armadura") and not solid("Desperto") and not solid("Imperfeito"), "tudo some no fim")

print("O AVISO SE PERDE")
phase(1, tech.Duration)
SIM.run(1.5)
phase(3, awake.Duration)
eye(60, 25)
SIM.frames(math.ceil((awake.Charge + 0.6) * 60)) -- o tempo de ele se formar
check(seen("Desperto") and solid("Imperfeito") == nil, "só com a fase o Desperto aparece", tostring(solid("Desperto")) .. " / " .. tostring(solid("Imperfeito")))

print("A CÂMERA PERTO")
eye(32, 14)
check(seen("Desperto"), "Desperto: câmera a 32 studs, fora do corpo", solid("Desperto"))
eye(26, 26)
check(seen("Desperto"), "Desperto: câmera por cima do ombro", solid("Desperto"))
phase(2, plate.Duration)
SIM.run(2.5)
eye(33, 14)
check(seen("Armadura"), "Armadura: câmera a 33 studs, fora do corpo", solid("Armadura"))
check(p.CameraMinZoomDistance >= 26, "a roda do mouse não leva a câmera para dentro do corpo", p.CameraMinZoomDistance)
clear()

print("O TEMPO INTEIRO")
phase(1, tech.Duration)
SIM.run(1)
local gaps, last = 0, 0
for _, stage in ipairs({ { 1, "Imperfeito", 3 }, { 3, "Desperto", awake.Duration }, { 2, "Armadura", plate.Duration } }) do
	phase(stage[1], stage[3])
	call()
	SIM.run(2)
	for _ = 1, math.floor((stage[3] - 2.6) / 1.5) do
		eye(60, 25)
		SIM.run(0.8)
		if not seen(stage[2]) then gaps += 1 last = stage[2] .. " " .. tostring(solid(stage[2])) end
	end
end
check(gaps == 0, "nenhum buraco: o corpo fica sólido do começo ao fim de cada fase", gaps .. " / " .. last)
print(string.format("RESULTADO FORMAS: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(3, #SIM.errors) do print(SIM.errors[i]) end
