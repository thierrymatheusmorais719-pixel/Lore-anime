-- Testes da SABER (Cavaleira): os cinco golpes dos arquivos day1 a day4 (forma Coreo), dano só no servidor, caminho do corpo, bênçãos, desenho e limpeza.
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
local p = SIM.addPlayer("Artoria", 821)
SIM.run(1)
local M, R = RS.Modules, RS.Remotes
local DM = require(SSS.Core.DataManager)
local PowerConfig, Coreo, Pecas, Saber = require(M.PowerConfig), require(M.Coreo), require(M.VfxPecas), require(M.VfxSaber)
local Bencao, Guarda, Espada = require(SSS.Combat.Bencao), require(SSS.Combat.Guarda), require(M.Espada)
local Clips = require(M.AnimationSystem.SaberPack)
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
local kit = PowerConfig.kit("Cavaleira")
check(#kit.Abilities == 5 and #kit.Awake == 5, "cinco golpes na base e cinco no Despertar")
local shelf = RS.Modelos:FindFirstChild("Saber")
local lost = {}
for set, names in pairs({ LightAxes = "appear appearhandle disappear reappear trail RealAxe", FlameGrant = "granting grantanend", GoldenVow = "goldenstart halfbakedvowaura goldenvow", Dragonwound = "ProjSlash fx jump slash", LightThrust = "SpinPart fx initial" }) do
	for name in string.gmatch(names, "%S+") do
		if not (shelf and shelf[set]:FindFirstChild(name)) then table.insert(lost, set .. "/" .. name) end
	end
end
check(#lost == 0, "todas as peças de efeito dos arquivos chegaram", table.concat(lost, " "))
local counted = 0
for _, d in ipairs(shelf:GetDescendants()) do if d:IsA("ParticleEmitter") and d:GetAttribute("EmitCount") then counted += 1 end end
check(counted > 60, "a quantidade de cada partícula é a do arquivo (EmitCount)", counted)
for _, list in ipairs({ kit.Abilities, kit.Awake }) do
	for _, a in ipairs(list) do
		check(a.Shape == "Coreo" and Saber.Draw[a.Id] ~= nil and kit.Texts[a.Id] ~= nil, a.Id .. ": tem forma, desenho e texto")
		local last = 0
		for _, b in ipairs(a.Batidas or {}) do last = math.max(last, b.Em) end
		check(Coreo.length(a) >= last and select(2, Coreo.at(a, 9)) == 0, a.Id .. ": o corpo termina no chão", select(2, Coreo.at(a, 9)))
	end
end

DM.givePower(p, "Cavaleira") DM.equipPower(p, "Cavaleira")
SIM.run(2)
local root = p.Character.HumanoidRootPart
local hum = p.Character:FindFirstChildOfClass("Humanoid")
local home = root.Position
workspace.CurrentCamera.CFrame = CFrame.lookAt(home + V(-30, 14, 0), home)
local EAST = V(1, 0, 0)
local blades = 0
for _, d in ipairs(p.Character:GetDescendants()) do if d.Name == "Lamina" and d:IsA("MeshPart") then blades += 1 end end
check(blades == 7, "a Excalibur do arquivo está na mão, com as 7 partes", blades)

local sent = {}
R.PowerEffect.OnClientEvent:Connect(function(who, _, kind) if who == p then table.insert(sent, tostring(kind)) end end)
local folder = require(M.Vfx).kit.folder()
local foes = workspace.Enemies
local used = {}
local function foesAhead(a) -- inimigos nos lugares por onde o golpe passa
	local list = {}
	local spots = ({ Z = { 12, 24 }, X = { 20, 34, 48 }, C = { 8 }, V = { 8, 30, 48 } })[a.Slot] or {}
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
		most = math.max(most, Pecas.count())
		if p.Character:FindFirstChild("Head") and p.Character.Head.Transparency > 0.9 then hidden = true end
	end
	print(string.format("     andou %.1f de %.1f, subiu %.1f, peças %d", best, far, high, most))
	check(most >= 2 and most <= Pecas.Most, a.Name .. ": o efeito do arquivo aparece", most)
	check(math.abs(best - far) < 2.5, a.Name .. ": o corpo anda o que a ficha diz", string.format("%.1f de %.1f", best, far))
	check(math.abs(root.Position.Y - home.Y) < 1.2, a.Name .. ": termina na altura do chão", root.Position.Y - home.Y)
	if a.Damage > 0 then
		for i, one in ipairs(hurt) do if (one.model:GetAttribute("Hits") or 0) > one.life then table.insert(hits, i) end end
		check(#hits == #hurt and #hurt > 0, a.Name .. ": o servidor acerta quem está no caminho", #hits .. " de " .. #hurt)
	end
	if a.Slot == "V" then check(high > 6 and high < 8.5, "a Estocada sobe 7 studs", high) end
	if a.Slot == "X" then check(hidden, "o corpo some no raio e volta") end
	SIM.run(6)
	check(Pecas.count() == 0 and p.Character.Head.Transparency < 0.1, a.Name .. ": não deixa sobra e o corpo está visível", Pecas.count())
end

print("BÊNÇÃOS (servidor)")
SIM.run(20)
Bencao.clear(p)
check(Bencao.power(p) == 1 and Bencao.guard(p) == 1, "sem bênção o dano é o de sempre")
root.CFrame = CFrame.lookAt(home, home + EAST)
p:SetAttribute("Stamina", 100)
R.TechniqueRequest:FireServer("CavaleiraBaseF", EAST)
SIM.run(1)
check(Bencao.power(p) == 1, "antes de terminar o gesto ainda não vale")
SIM.run(1)
check(Bencao.power(p) > 1.1 and Bencao.guard(p) < 0.75, "o Voto Dourado fortalece e protege", Bencao.power(p) .. " / " .. Bencao.guard(p))
hum.Health = hum.MaxHealth
SIM.run(3)
local before = hum.Health
Guarda.hurt(root, 10)
local lossVow = before - hum.Health
Bencao.clear(p)
hum.Health = before
Guarda.hurt(root, 10)
check(lossVow < (before - hum.Health) * 0.75, "apanhando com o voto dói menos", lossVow .. " / " .. (before - hum.Health))
SIM.run(20)
p:SetAttribute("Stamina", 100)
R.TechniqueRequest:FireServer("CavaleiraBaseC", EAST)
SIM.run(2)
check(Bencao.status(p) == "Queimadura" and Bencao.power(p) > 1.2, "a Chama da Força faz os golpes queimarem")
SIM.run(12)
check(Bencao.power(p) == 1 and Bencao.status(p) == nil, "a bênção acaba no tempo certo")
Bencao.give(p, "teste", { Em = 0, Tempo = 60, Dano = 2 })
DM.equipPower(p, "Moncao")
SIM.frames(3)
check(Bencao.power(p) == 1, "trocar de lutador tira a bênção")
print("PARADAS")
DM.equipPower(p, "Cavaleira") SIM.run(3)
p:SetAttribute("Stamina", 100)
table.clear(sent)
R.TechniqueRequest:FireServer("CavaleiraAltaZ", EAST) SIM.frames(5)
check(table.find(sent, "CavaleiraAltaZ") == nil, "golpe do Despertar não sai sem o Despertar")
print(string.format("RESULTADO SABER: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
