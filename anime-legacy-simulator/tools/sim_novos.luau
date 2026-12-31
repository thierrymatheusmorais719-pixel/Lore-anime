-- Testes do Guts, do Toji e da Saber enquanto não têm habilidades: escolher, lutar no clique, nenhum botão morto e nenhuma tecla que faça algo.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local M = RS.Modules
local GameConfig, PowerConfig, Carga = require(M.GameConfig), require(M.PowerConfig), require(M.CargaConfig)
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Dono", 978)
SIM.run(2)
SIM.setupClient(p, 1600, 900)
local body = SIM.makeR6(1)
body.Name = "Dono"
if p.Character then p.Character:Destroy() end
body.Parent, p.Character = workspace, body
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
SIM.frames(200)
if not SSS:FindFirstChild("AdminFillEnergy") then local e = Instance.new("BindableEvent") e.Name, e.Parent = "AdminFillEnergy", SSS SIM.run(1) end
local R, hud = RS.Remotes, p.PlayerGui.MainHUD
local bar = hud:FindFirstChild("BarraDePoder", true)
local ctrl = hud:FindFirstChild("AwakenButton", true)
local Lutas, Poderes = require(M.Lutas), require(M.Janelas.Poderes)
local sent = {}
R.PowerEffect.OnClientEvent:Connect(function(who, power, kind) if who == p and kind ~= "Hit" then table.insert(sent, tostring(kind)) end end)
local function buttons() local n = 0 for _, b in ipairs(bar:GetChildren()) do if b:IsA("GuiButton") and b.Visible then n += 1 end end return if bar.Visible then n else 0 end
DM.equipPower(p, "Moncao") SIM.frames(60)
check(buttons() == 5 and ctrl.Visible, "o Zoro mostra os cinco golpes e a barra do Despertar", buttons())
for id, name in pairs({ Berserque = "Guts", Algoz = "Toji", Cavaleira = "Saber" }) do
	local power = GameConfig.getPower(id)
	check(power and power.Name == name and power.Free and DM.get(p).OwnedPowers[id] == true, name .. ": existe, é livre e todo mundo já tem")
	check(DM.equipPower(p, id), name .. ": dá para escolher")
	SIM.frames(60)
	check(buttons() == 0 and not ctrl.Visible, name .. ": nenhum botão morto na tela", buttons())
	check(#Poderes.skills(power, false) == 0 and #Poderes.skills(power, true) == 0, name .. ": a janela Poderes não inventa golpe")
	check(not Carga.allows(id, "Skill") and not Carga.allows(id, "Ultimate"), name .. ": nada para carregar")
	check(Lutas.of(p) == nil, name .. ": o clique é a luta comum")
	table.clear(sent)
	SSS.AdminFillEnergy:Fire(p) SIM.frames(4)
	check((p:GetAttribute("Energy") or 0) >= GameConfig.Awakening.MaxEnergy, name .. ": energia cheia para o teste valer", p:GetAttribute("Energy"))
	R.SkillRequest:FireServer() R.UltimateRequest:FireServer(Vector3.new(0, 0, -1)) R.AwakenRequest:FireServer()
	for _, slot in ipairs({ "Skill", "Ultimate", "MoncaoBaseZ" }) do R.TechniqueRequest:FireServer(slot, Vector3.new(0, 0, -1)) end
	SIM.frames(120)
	check(#sent == 0 and p:GetAttribute("Awakened") ~= true, name .. ": nem forçando o servidor sai golpe ou Despertar", table.concat(sent, " "))
	for step = 1, #GameConfig.Chain do R.PowerEffect:FireClient(p, p, id, "Hit", Vector3.new(0, 3, -6), step, true) SIM.frames(30) end
	check(#SIM.errors == 0, name .. ": sem erro de script", SIM.errors[1])
end
DM.equipPower(p, "Moncao") SIM.frames(60)
check(buttons() == 5 and ctrl.Visible, "voltando para o Zoro os botões voltam", buttons())
print("RESULTADO NOVOS: " .. ok .. " OK, " .. bad .. " FALHAS, " .. #SIM.errors .. " erros de script")
for i = 1, math.min(6, #SIM.errors) do print("  ERRO " .. tostring(SIM.errors[i])) end
