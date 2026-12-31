-- Testes do GUTS (Berserque): os cinco golpes (forma Coreo), o espadão na mão, a fúria, a cena do capacete e a limpeza. Dano só no servidor.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local p = SIM.addPlayer("Gatts", 822)
SIM.run(1)
local M, R = RS.Modules, RS.Remotes
local DM = require(SSS.Core.DataManager)
local PowerConfig, Coreo, Arquivo, Guts = require(M.PowerConfig), require(M.Coreo), require(M.VfxArquivo), require(M.VfxGuts)
local Bencao, Guarda, Espada = require(SSS.Combat.Bencao), require(SSS.Combat.Guarda), require(M.Espada)
SIM.setupClient(p, 1600, 900)
do -- corpo R6 completo, com braços e cabeça
	local old, body = p.Character, SIM.makeR6(1)
	body.Name, body.Parent = p.Name, workspace
	body:PivotTo(CFrame.new(old.HumanoidRootPart.Position))
	p.Character = body
	old:Destroy()
end
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "MoveClient" then SIM.runScript(s) end
end
SIM.run(2)

print("FICHA")
local kit = PowerConfig.kit("Berserque")
check(#kit.Abilities == 5 and #kit.Awake == 5, "cinco golpes na base e cinco no Despertar")
for _, name in ipairs({ "Salto", "Corte", "Chao", "Pancada", "Corpo" }) do check(RS.Modelos:FindFirstChild("Guts" .. name) ~= nil, "o modelo Guts" .. name .. " chegou") end
for _, list in ipairs({ kit.Abilities, kit.Awake }) do
	for _, a in ipairs(list) do
		check(a.Shape == "Coreo" and Guts.Draw[a.Id] ~= nil and kit.Texts[a.Id] ~= nil, a.Id .. ": tem forma, desenho e texto")
		local last = 0
		for _, b in ipairs(a.Batidas or {}) do last = math.max(last, b.Em) end
		check(Coreo.length(a) >= last and select(2, Coreo.at(a, 9)) == 0, a.Id .. ": o corpo termina no chão", select(2, Coreo.at(a, 9)))
	end
end

DM.givePower(p, "Berserque") DM.equipPower(p, "Berserque")
SIM.run(2)
local root = p.Character.HumanoidRootPart
local hum = p.Character:FindFirstChildOfClass("Humanoid")
local home = root.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(home + V(-30, 14, 0), home)
local EAST = V(1, 0, 0)
local blades = 0
for _, d in ipairs(p.Character:GetDescendants()) do if d.Name == "Lamina" and d:IsA("MeshPart") then blades += 1 end end
check(blades == 5, "o espadão do arquivo está na mão, com as 5 partes", blades)

local sent = {}
R.PowerEffect.OnClientEvent:Connect(function(who, _, kind) if who == p then table.insert(sent, tostring(kind)) end end)
local folder = require(M.Vfx).kit.folder()
local foes = workspace.Enemies
local used = {}
local function foesAhead(a) -- inimigos nos lugares por onde o golpe passa
	local list = {}
	local spots = ({ Z = { 10 }, X = { 8, 16 }, C = { 8, 14, 20, 26, 40 }, V = { 6, 20 }, F = { 8 } })[a.Slot] or {}
	for _, m in ipairs(foes:GetChildren()) do
		local h = m:FindFirstChildOfClass("Humanoid")
		if #list < #spots and not used[m] and h and h.Health > 0 and m.PrimaryPart and m.PrimaryPart.Anchored == false then
			m.PrimaryPart.CFrame = CFrame.new(home + EAST * spots[#list + 1])
			used[m] = true -- um inimigo novo por golpe: o anterior pode já ter caído
			table.insert(list, { at = m.PrimaryPart.CFrame, model = m, life = m:GetAttribute("Hits") or 0 })
		end
	end
	return list
end
for _, island in ipairs(require(M.GameConfig).Islands) do DM.unlockIsland(p, island.Id) end
print("GOLPES")
for _, a in ipairs(kit.Abilities) do
	SIM.run(26)
	root.CFrame, root.AssemblyLinearVelocity = CFrame.lookAt(home, home + EAST), V(0, 0, 0)
	p:SetAttribute("Stamina", 100)
	SIM.frames(3)
	local hits, hurt = {}, foesAhead(a)
	table.clear(sent)
	local far = Coreo.far(a)
	hum.MaxHealth, hum.Health = 1e7, 1e7
	local best, most, hidden, swords = 0, 0, false, 0
	R.TechniqueRequest:FireServer(a.Id, EAST)
	SIM.frames(1)
	check(table.find(sent, a.Id) ~= nil, a.Name .. ": sai", table.concat(sent, " ") .. " vida " .. hum.Health .. " fôlego " .. tostring(p:GetAttribute("Stamina")) .. " poder " .. tostring(p:GetAttribute("EquippedPower")) .. " corpo " .. tostring(p.Character == hum.Parent))
	local high = 0
		for _ = 1, math.ceil(Coreo.length(a) * 60) + 30 do
		for _, one in ipairs(hurt) do if one.model.PrimaryPart then one.model.PrimaryPart.CFrame = one.at end end -- parado no lugar: sozinho ele volta para a ilha dele
		SIM.frames(1)
		root.CFrame += root.AssemblyLinearVelocity / 60 -- o simulador não tem física: anda com a velocidade pedida, e o chão segura
		if root.Position.Y < home.Y then root.CFrame += V(0, home.Y - root.Position.Y, 0) end
		best = math.max(best, (root.Position - home).X)
		high = math.max(high, root.Position.Y - home.Y)
		most = math.max(most, Arquivo.count())
		if p.Character:FindFirstChild("Head") and p.Character.Head.Transparency > 0.9 then hidden = true end
	end
	print(string.format("     andou %.1f de %.1f, subiu %.1f, peças %d", best, far, high, most))
	check(most >= 1 and most <= 12, a.Name .. ": o efeito do arquivo aparece", most)
	check(math.abs(best - far) < 2.5, a.Name .. ": o corpo anda o que a ficha diz", string.format("%.1f de %.1f", best, far))
	check(math.abs(root.Position.Y - home.Y) < 1.2, a.Name .. ": termina na altura do chão", root.Position.Y - home.Y)
	if a.Damage > 0 then
		for i, one in ipairs(hurt) do if (one.model:GetAttribute("Hits") or 0) > one.life then table.insert(hits, i) end end
		check(#hits == #hurt and #hurt > 0, a.Name .. ": o servidor acerta quem está no caminho", #hits .. " de " .. #hurt)
	end
	SIM.run(4)
	local rims = 0
	for _, d in ipairs(p.Character:GetChildren()) do if d.Name == "ContornoGolpe" then rims += 1 end end
	check(rims == (if a.Slot == "F" then 1 else 0), a.Name .. ": o contorno só fica na fúria", rims)
end

print("FÚRIA (servidor)")
SIM.run(26)
Bencao.clear(p)
p:SetAttribute("Stamina", 100)
R.TechniqueRequest:FireServer("BerserqueBaseF", EAST)
SIM.run(1.2)
check(Bencao.power(p) > 1.2 and Bencao.guard(p) < 0.9, "bate mais forte e sente menos", Bencao.power(p) .. " / " .. Bencao.guard(p))
SIM.run(13)
check(Bencao.power(p) == 1, "a fúria acaba")
check(p.Character:FindFirstChild("ContornoGolpe") == nil, "e o contorno some junto")

print("CENA DO DESPERTAR")
local Cena, Cine = require(M.CenaGuts), require(M.CameraCine)
local GameConfig = require(M.GameConfig)
check(math.abs(Cena.Time - GameConfig.Awakening.Cenas.Berserque) < 0.05, "a cena dura o mesmo no servidor e no cliente", Cena.Time)
root.CFrame = CFrame.lookAt(home, home + EAST)
check(p.Character:FindFirstChild("ElmoBerserker") == nil, "antes não há capacete")
for _ = 1, 400 do -- enche a energia batendo
	if (p:GetAttribute("Energy") or 0) >= GameConfig.Awakening.MaxEnergy then break end
	local m
	for _, e in ipairs(foes:GetChildren()) do
		local h = e:FindFirstChildOfClass("Humanoid")
		if h and h.Health > 0 and e.PrimaryPart then m = e break end
	end
	if not m then break end
	m.PrimaryPart.CFrame = CFrame.new(home + EAST * 4)
	R.AttackRequest:FireServer(m)
	SIM.frames(24)
end
check((p:GetAttribute("Energy") or 0) >= 100, "a energia encheu batendo com o espadão", p:GetAttribute("Energy"))
SIM.run(1)
root.CFrame = CFrame.lookAt(home, home + EAST)
workspace.CurrentCamera.CFrame = CFrame.lookAt(home + V(-9, 5, 0), home)
R.AwakenRequest:FireServer()
SIM.frames(12)
check(p:GetAttribute("Awakened") == true, "despertou")
check(p.Character:GetAttribute("EmCena") == true and Cine.Active, "a cena toma a câmera")
local helm = p.Character:FindFirstChild("ElmoBerserker")
check(helm ~= nil and helm:FindFirstChild("Cima") ~= nil and helm:FindFirstChild("Baixo") ~= nil, "o capacete tem as duas metades")
local open0 = helm and helm.Cima:FindFirstChildOfClass("Weld").C0.Position
SIM.run(1.5)
local shut = helm and helm.Cima:FindFirstChildOfClass("Weld").C0.Position
check(open0 and (open0 - shut).Magnitude > 0.5, "ele fecha na cabeça", open0 and (open0 - shut).Magnitude)
local text = 0
for _, d in ipairs(p.PlayerGui:GetDescendants()) do if d:IsA("TextLabel") and d.Text == "Armadura do Berserker" and d.Visible and d.TextTransparency < 1 and d.Parent.Visible then text += 1 end end
print("     textos com o nome da forma na tela: " .. text)
SIM.run(5.5)
check(not Cine.Active and p.Character:GetAttribute("EmCena") == nil, "a câmera volta e a cena acaba")
check(p.Character:FindFirstChild("ElmoBerserker") ~= nil, "o capacete continua durante o Despertar")
SIM.run(56)
check(p:GetAttribute("Awakened") ~= true and p.Character:FindFirstChild("ElmoBerserker") == nil, "no fim do Despertar o capacete sai")
print(string.format("RESULTADO GUTS: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
