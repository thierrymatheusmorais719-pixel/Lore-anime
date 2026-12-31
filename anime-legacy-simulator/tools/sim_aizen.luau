-- Testes do AIZEN (Hipnose): a ficha, os cinco golpes (forma Coreo), o escudo, a roupa e os óculos, a cena do Despertar e a limpeza. Dano só no servidor.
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
local p = SIM.addPlayer("Sosuke", 823)
SIM.run(1)
local M, R = RS.Modules, RS.Remotes
local DM = require(SSS.Core.DataManager)
local PowerConfig, Coreo, Arquivo, Aizen = require(M.PowerConfig), require(M.Coreo), require(M.VfxArquivo), require(M.VfxAizen)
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
local kit = PowerConfig.kit("Hipnose")
check(#kit.Abilities == 5 and #kit.Awake == 5, "cinco golpes na base e cinco no Despertar")
check(RS.Modelos:FindFirstChild("Aizen") ~= nil and #RS.Modelos.Aizen:GetChildren() == 7, "as 7 peças da cena chegaram")
for _, list in ipairs({ kit.Abilities, kit.Awake }) do
	for _, a in ipairs(list) do
		check(a.Shape == "Coreo" and Aizen.Draw[a.Id] ~= nil and kit.Texts[a.Id] ~= nil, a.Id .. ": tem forma, desenho e texto")
		local last = 0
		for _, b in ipairs(a.Batidas or {}) do last = math.max(last, b.Em) end
		check(Coreo.length(a) >= last and select(2, Coreo.at(a, 9)) == 0, a.Id .. ": o corpo termina no chão", select(2, Coreo.at(a, 9)))
	end
end

DM.givePower(p, "Hipnose") DM.equipPower(p, "Hipnose")
SIM.run(2)
local root = p.Character.HumanoidRootPart
local hum = p.Character:FindFirstChildOfClass("Humanoid")
local home = root.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(home + V(-30, 14, 0), home)
local EAST = V(1, 0, 0)

local sent = {}
R.PowerEffect.OnClientEvent:Connect(function(who, _, kind) if who == p then table.insert(sent, tostring(kind)) end end)
local folder = require(M.Vfx).kit.folder()
local foes = workspace.Enemies
local used = {}
local function foesAhead(a) -- inimigos nos lugares por onde o golpe passa
	local list = {}
	local spots = ({ Z = { 9 }, X = { 12, 32 }, C = { 16 }, V = { 8, 15 }, F = {} })[a.Slot] or {}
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
		most = math.max(most, #folder:GetDescendants())
		if p.Character:FindFirstChild("Head") and p.Character.Head.Transparency > 0.9 then hidden = true end
	end
	print(string.format("     andou %.1f de %.1f, subiu %.1f, peças %d", best, far, high, most))
	check(most >= 8 and most <= 400, a.Name .. ": o efeito aparece, sem exagero de peças", most)
	check(math.abs(best - far) < 2.5, a.Name .. ": o corpo anda o que a ficha diz", string.format("%.1f de %.1f", best, far))
	check(math.abs(root.Position.Y - home.Y) < 1.2, a.Name .. ": termina na altura do chão", root.Position.Y - home.Y)
	if a.Damage > 0 then
		for i, one in ipairs(hurt) do if (one.model:GetAttribute("Hits") or 0) > one.life then table.insert(hits, i) end end
		check(#hits == #hurt and #hurt > 0, a.Name .. ": o servidor acerta quem está no caminho", #hits .. " de " .. #hurt)
	end
	SIM.run(6) -- a mancha no chão fica uns 5 s
	if a.Slot ~= "F" then check(#folder:GetDescendants() <= 6, a.Name .. ": nada sobra", #folder:GetDescendants()) end
end

print("ESCUDO (servidor)")
SIM.run(26)
Bencao.clear(p)
p:SetAttribute("Stamina", 100)
R.TechniqueRequest:FireServer("HipnoseBaseF", EAST)
SIM.run(1.2)
check(Bencao.power(p) > 1.05 and Bencao.guard(p) < 0.8, "sente menos e bate um pouco mais", Bencao.power(p) .. " / " .. Bencao.guard(p))
SIM.run(13)
check(Bencao.power(p) == 1 and Bencao.guard(p) == 1, "o escudo acaba")

print("ROUPA, ÓCULOS E CENA DO DESPERTAR")
local Cena, Cine = require(M.CenaAizen), require(M.CameraCine)
local GameConfig, Dados, Roupa = require(M.GameConfig), require(M.AizenDados), require(M.RoupaModelo)
check(math.abs(Cena.Time - GameConfig.Awakening.Cenas.Hipnose) < 0.01, "a cena dura o mesmo no servidor e no cliente", Cena.Time)
check(#Dados.Cena.camera == 448 * 8 and #Dados.Cena.Oculos == 448 * 8, "câmera e óculos quadro a quadro")
local forms = { Normal = {}, Desperto = {} }
for _, q in ipairs(GameConfig.RoupaLutadores.Hipnose) do forms[q.Forma][q.Name] = q.Id end
check(forms.Normal.Oculos and not forms.Desperto.Oculos, "óculos só antes de despertar")
-- a estante da loja como o servidor monta (aqui não há loja: peças de teste com os mesmos nomes)
local depot = RS:FindFirstChild("RoupaLoja") or Instance.new("Folder")
depot.Name, depot.Parent = "RoupaLoja", RS
local shelf = depot:FindFirstChild("Hipnose") or Instance.new("Folder")
shelf:ClearAllChildren()
shelf.Name, shelf.Parent = "Hipnose", depot
for _, q in ipairs({ { "Oculos", "Normal", Enum.AccessoryType.Face, "FaceFrontAttachment" }, { "Cabelo", "Normal", Enum.AccessoryType.Hair, "HairAttachment" }, { "CabeloDesperto", "Desperto", Enum.AccessoryType.Hair, "HairAttachment" } }) do
	local acc, handle, hook = Instance.new("Accessory"), Instance.new("Part"), Instance.new("Attachment")
	acc.Name, acc.AccessoryType = q[1], q[3]
	acc:SetAttribute("Forma", q[2])
	handle.Name, handle.Size, handle.Parent = "Handle", V(1, 0.4, 0.2), acc
	hook.Name, hook.CFrame, hook.Parent = q[4], CFrame.new(), handle
	acc.Parent = shelf
end
require(M.Lutas).dress(p.Character, "Hipnose")
local function worn(name) local suit = p.Character:FindFirstChild("Traje") return suit ~= nil and suit:FindFirstChild(name) ~= nil end
check(worn("Oculos") and worn("Cabelo") and not worn("CabeloDesperto"), "antes: de óculos e cabelo de capitão")
root.CFrame = CFrame.lookAt(home, home + EAST)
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
check((p:GetAttribute("Energy") or 0) >= 100, "a energia encheu batendo", p:GetAttribute("Energy"))
SIM.run(1)
root.CFrame = CFrame.lookAt(home, home + EAST)
workspace.CurrentCamera.CFrame = CFrame.lookAt(home + V(-9, 5, 0), home)
R.AwakenRequest:FireServer()
SIM.frames(12)
check(p:GetAttribute("Awakened") == true, "despertou")
check(p.Character:GetAttribute("EmCena") == true and Cine.Active, "a cena toma a câmera")
local glass = p.Character:FindFirstChild("OculosDaCena")
check(glass ~= nil and p.Character.Traje.Oculos.Transparency == 1, "os óculos que ele joga são os da roupa")
check(p.PlayerGui:FindFirstChild("EscuroDoAizen") ~= nil, "o escuro do arquivo só na tela dele")
local start = glass and glass:FindFirstChildOfClass("Weld").C0.Position
SIM.run(1.8)
local thrown = glass and glass:FindFirstChildOfClass("Weld").C0.Position
check(start and (start - thrown).Magnitude > 1.2, "ele tira os óculos do rosto", start and (start - thrown).Magnitude)
check(folder:FindFirstChild("Luz") ~= nil and folder:FindFirstChild("Folhas") ~= nil, "a coluna de luz e as folhas do arquivo aparecem")
SIM.run(1.7)
check(glass.Transparency == 1, "e eles somem")
check(p.Character:GetAttribute(Roupa.Form) == true and worn("CabeloDesperto") and not worn("Oculos") and not worn("Cabelo"), "a roupa muda no escuro, sem óculos")
check(folder:FindFirstChild("Estrelas") ~= nil and folder:FindFirstChild("Hogyoku") ~= nil, "estrelas e Hogyoku aparecem")
local text = 0
for _, d in ipairs(p.PlayerGui.EscuroDoAizen:GetDescendants()) do if d:IsA("TextLabel") then text += 1 end end
check(text == 0, "nenhum texto na cena")
SIM.run(4.5)
check(not Cine.Active and p.Character:GetAttribute("EmCena") == nil and p.PlayerGui:FindFirstChild("EscuroDoAizen") == nil, "a câmera volta e a cena acaba")
check(p.Character:FindFirstChild("OculosDaCena") == nil and folder:FindFirstChild("Estrelas") == nil and folder:FindFirstChild("Hogyoku") == nil, "nada da cena sobra")
SIM.run(56)
check(p:GetAttribute("Awakened") ~= true and worn("Oculos") and not worn("CabeloDesperto"), "no fim do Despertar volta de óculos")
print(string.format("RESULTADO AIZEN: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
