-- Testes da CHEGADA e dos GOLPES PRÓPRIOS do Vigia da Tempestade: servidor REAL e cliente REAL no simulador.
-- Chegada: ele cresce, a câmera chega no rosto, os olhos acendem em vermelho e voltam a ser pretos antes do primeiro golpe.
-- Golpes (GameConfig.VigiaArsenal): só com ele em campo, dano no servidor, recarga, área, poses e nada sobrando na tela.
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
local p = SIM.addPlayer("Dono", 973)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
local Vigia, Cine = require(M.VigiaAlado), require(M.CameraCine)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
DM.givePower(p, "ArcoVoltaico")
DM.equipPower(p, "ArcoVoltaico")
SIM.frames(300)
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function clock() return workspace:GetServerTimeNow() end
local function hits(from) return #SIM.messages(p, "DamageIndicator") - from end
local function sent(from, id)
	local n = 0
	for i, m in ipairs(SIM.messages(p, "PowerEffect")) do if i > from and m[3] == "VigiaArte" and m[6] == id then n += 1 end end
	return n
end
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local C, EAST = "ArcoVoltaicoAltaC", V(1, 0, 0)
local function stand(d) SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * d) SIM.frames(2) end
local function bar() -- letreiros da barra de artes que estão à mostra
	local n = 0
	for _, d in ipairs(p.PlayerGui:GetDescendants()) do
		if d.Name == "BarraDeArtes" and d.Visible then for _, b in ipairs(d:GetChildren()) do if b:IsA("TextButton") and b.Visible then n += 1 end end end
	end
	return n
end

print("SEM ELE")
check(#GameConfig.validate() == 0, "ficha válida")
local names = {}
for _, a in ipairs(GameConfig.Arsenal) do names[a.Id] = true end
local own = true
for _, a in ipairs(GameConfig.VigiaArsenal) do own = own and not names[a.Id] end
check(#GameConfig.VigiaArsenal == 6 and own, "seis golpes só dele, nenhum repetido do Colosso")
local drawings = require(M.HudArte).Skills
local art = true
for _, a in ipairs(GameConfig.VigiaArsenal) do art = art and drawings[a.Id] ~= nil end
check(art, "cada golpe tem o seu desenho na barra")
local mark = #SIM.messages(p, "PowerEffect")
fire("TechniqueRequest", "CruzTormenta", EAST)
SIM.frames(10)
check(sent(mark, "CruzTormenta") == 0, "sem o gigante em campo o golpe não sai")
local f = 0
while (p:GetAttribute("Energy") or 0) < GameConfig.Awakening.MaxEnergy and f < 400 do
	stand(6)
	fire("AttackRequest", BOSS)
	SIM.run(0.5)
	f += 1
end
fire("AwakenRequest")
SIM.frames(140)
stand(200)

print("CHEGADA")
local pieces0 = #workspace:GetDescendants()
fire("TechniqueRequest", C, EAST)
SIM.frames(2)
local giant = workspace:FindFirstChild("Vigia", true)
local cam = workspace.CurrentCamera
local small, big, redAt, blackAt, near, front, cine, sized = math.huge, 0, nil, nil, math.huge, -1, false, true
local before = #SIM.messages(p, "DamageIndicator")
local first
for i = 1, math.ceil((rule.Arrive + 0.2) * 60) do
	SIM.frames(1)
	local t = i / 60
	local face, size = Vigia.face(p.Character)
	small, big = math.min(small, giant.Cabeca.Size.Y), math.max(big, giant.Cabeca.Size.Y)
	local red = 1 - giant.Glow.Transparency
	if red > 0.98 and not redAt then redAt = t end
	if redAt and red < 0.02 and not blackAt then blackAt = t end
	if not first and hits(before) > 0 then first = t end
	if Cine.Active then cine = true end
	if redAt and not blackAt and face then
		local rel = (cam.CFrame.Position - face.Position) / size
		near = math.min(near, rel.Magnitude)
		front = math.max(front, cam.CFrame.LookVector:Dot((face.Position - cam.CFrame.Position).Unit))
	end
end
check(small < big * 0.25, "ele cresce: começa pequeno e chega ao tamanho inteiro", small .. " -> " .. big)
check(math.abs(big - require(M.SeaMesh).pieces("Vigia").Cabeca.size.Y * Vigia.Scale) < 0.01, "termina no tamanho certo", big)
check(cine and near < 4 and front > 0.98, "a câmera chega no rosto dele com os olhos acesos", near .. " / " .. front)
check(redAt and blackAt and redAt < blackAt and blackAt < rule.Arrive, "os olhos acendem em vermelho e voltam a ser pretos antes do golpe", tostring(redAt) .. " / " .. tostring(blackAt))
check(giant.Olhos.Transparency < 0.01 and giant.Glow.Transparency == 1, "depois disso só sobra o olho preto")
check(first ~= nil and math.abs(first - rule.Arrive) < 0.2, "o primeiro corte acerta no fim da chegada", first)
SIM.frames(120)
check(not Cine.Active and p.Character.HumanoidRootPart.Anchored == false, "a câmera e o jogador ficam livres de novo")
check(bar() == 6, "a barra mostra os seis golpes do gigante", bar())

print("GOLPES")
local WHERE = { CruzTormenta = 200, PisadaTrovao = 100, VendavalAsas = 260, LancaRelampago = 480, MergulhoAlado = 375, JuizoTempestade = 284 }
local AWAY = { CruzTormenta = 330, PisadaTrovao = 200, VendavalAsas = 390, LancaRelampago = 660, MergulhoAlado = 230, JuizoTempestade = 90 }
for _, a in ipairs(GameConfig.VigiaArsenal) do
	stand(WHERE[a.Id])
	SIM.frames(50)
	stand(WHERE[a.Id])
	local n, m = #SIM.messages(p, "DamageIndicator"), #SIM.messages(p, "PowerEffect")
	fire("TechniqueRequest", a.Id, EAST)
	fire("TechniqueRequest", a.Id, EAST)
	local early, lift, pose = 0, 0, false
	local base = giant.Tronco.Position.Y
	for i = 1, math.ceil((a.Charge + 1.2) * 60) do
		SIM.frames(1)
		if i < (a.Charge - 0.1) * 60 then early = hits(n) end
		lift = math.max(lift, giant.Tronco.Position.Y - base)
	end
	check(sent(m, a.Id) == 1 and early == 0 and hits(n) == 1, a.Name .. ": carrega e acerta uma vez (o pedido repetido é recusado)", sent(m, a.Id) .. " / " .. early .. " / " .. hits(n))
	check((p:GetAttribute(a.Id .. "ReadyAt") or 0) > clock(), a.Name .. ": recarga no servidor")
	if a.Id == "MergulhoAlado" then check(lift > 2.5 * Vigia.Scale, "no mergulho ele sai do chão", lift / Vigia.Scale) end
	SIM.frames(30)
	n, m = #SIM.messages(p, "DamageIndicator"), #SIM.messages(p, "PowerEffect")
	fire("TechniqueRequest", a.Id, EAST)
	SIM.frames(10)
	check(sent(m, a.Id) == 0, a.Name .. ": na recarga não sai de novo")
end
check(Vigia.active(p.Character) and workspace:FindFirstChild("Vigia", true) == giant, "continua o mesmo gigante depois dos seis golpes")

print("ÁREA")
SIM.run(math.max(0, (p:GetAttribute("MergulhoAladoReadyAt") or 0) - clock()) + 0.2)
for _, a in ipairs(GameConfig.VigiaArsenal) do
	if a.Shape ~= "Supreme" then
		stand(AWAY[a.Id])
		SIM.frames(50)
		stand(AWAY[a.Id])
		local n, m = #SIM.messages(p, "DamageIndicator"), #SIM.messages(p, "PowerEffect")
		fire("TechniqueRequest", a.Id, EAST)
		SIM.frames(math.ceil((a.Charge + 1.2) * 60))
		check(sent(m, a.Id) == 1 and hits(n) == 0, a.Name .. ": fora da área não acerta", sent(m, a.Id) .. " / " .. hits(n))
	end
end
stand(200)
SIM.frames(60)
SIM.run(math.max(0, (p:GetAttribute("CruzTormentaReadyAt") or 0) - clock()) + 0.2)
stand(200)
local n, m = #SIM.messages(p, "DamageIndicator"), #SIM.messages(p, "PowerEffect")
fire("TechniqueRequest", "CruzTormenta", -EAST)
SIM.frames(130)
check(sent(m, "CruzTormenta") == 1 and hits(n) == 0, "de costas não acerta", hits(n))
SIM.run(6)
SIM.frames(240)
local left = 0
for _, d in ipairs(workspace:GetDescendants()) do
	if string.find(d.Name, "^Energia") or string.find(d.Name, "^Glaciar") then left += 1 end
end
check(left == 0, "os efeitos somem sozinhos", left)
p.Character.Humanoid.Health = 0
SIM.run(1)
SIM.frames(90)
check(workspace:FindFirstChild("Vigia", true) == nil, "o dono cai: o gigante se desfaz")
print(string.format("RESULTADO VIGIA GOLPES: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do print("  ERRO " .. tostring(e)) end
