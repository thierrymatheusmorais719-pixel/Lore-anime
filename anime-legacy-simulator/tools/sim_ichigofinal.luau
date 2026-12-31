-- Testes do ICHIGO, segunda parte: o clique (Crimson String) e o ataque da Bankai (osichigo), com servidor REAL e cliente REAL no simulador.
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
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Dono", 975)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" or s.Name == "AuraClient" then SIM.runScript(s) end
end
local char = p.Character
local root = char.HumanoidRootPart
for name, at in pairs({ RightHand = V(1.5, -1, 0), Head = V(0, 1.5, 0), Torso = V(0, 0, 0), ["Left Arm"] = V(-1.5, 0, 0), ["Right Arm"] = V(1.5, 0, 0), ["Left Leg"] = V(-0.5, -2, 0), ["Right Leg"] = V(0.5, -2, 0) }) do -- o boneco do teste é R15: ganha os membros do R6
	if not char:FindFirstChild(name) then
		local limb = Instance.new("Part")
		limb.Name, limb.Size = name, if name == "Torso" then V(2, 2, 1) elseif name == "Head" then V(1.2, 1.2, 1.2) else V(1, 2, 1)
		limb.CFrame, limb.Parent = root.CFrame * CFrame.new(at), char
	end
end
DM.givePower(p, "Umbral") DM.equipPower(p, "Umbral")
SIM.frames(1500)
local EAST = V(1, 0, 0)
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function frames(n, from) for _ = 1, n do workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + (from or V(-9, 5, -12)), root.Position) SIM.frames(1) end end
local kit = PowerConfig.kit("Umbral")
local Dados, Arquivo, Ichigo, Cena = require(RS.Modules.IchigoDados), require(RS.Modules.VfxArquivo), require(RS.Modules.VfxIchigo), require(RS.Modules.CenaBankai)
local Library, Hero, Audio, Espada = require(RS.Modules.AnimationSystem.ProceduralPoseLibrary), require(RS.Modules.HeroMoves), require(RS.Modules.Audio), require(RS.Modules.Espada)
local folder = require(RS.Modules.Vfx).kit.folder()
local played, heard = {}, {}
local clip, sound = Hero.clip, Audio.play
Hero.clip = function(model, names, ...) table.insert(played, if type(names) == "table" then names[1] else names) return clip(model, names, ...) end
Audio.play = function(name, ...) heard[name] = (heard[name] or 0) + 1 return sound(name, ...) end

local rows = (require(SSS.Combat.ArtesGuerra) :: any).Targets
local Rubro = require(RS.Modules.VfxRubro)
local foes = {}
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
	if h and r and h.Health > 0 and not string.find(m:GetAttribute("EnemyId") or "Boss", "Boss") then table.insert(foes, r) end
end
local function near(d, n) -- vai para perto do inimigo n
	local r = foes[n or 1]
	SIM.teleport(p, r.Position - EAST * d)
	root.CFrame = CFrame.lookAt(root.Position, V(r.Position.X, root.Position.Y, r.Position.Z))
	SIM.frames(2)
	local foe
	for _, f in ipairs(rows.around(p, r.Position, 3)) do if f.root == r then foe = f end end
	if foe then foe.health = 1e9 end
	return r, foe
end
local function onlyRubro()
	local list = {}
	for _, m in ipairs(folder:GetChildren()) do if m.Name:match("^Corte%d$") then table.insert(list, m) end end
	return list
end
local function lit()
	local beams, lights = 0, 0
	for _, m in ipairs(onlyRubro()) do for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Beam") and d.Enabled then beams += 1 elseif d:IsA("PointLight") and d.Enabled then lights += 1 end
	end end
	return beams, lights
end

print("CLIQUE: ARQUIVO")
local whole = RS.Modelos:FindFirstChild("CortesRubros")
check(whole ~= nil and #whole:GetChildren() == 4, "os quatro cortes estão no jogo")
local blank, beams, puffs = 0, 0, 0
for _, d in ipairs(whole:GetDescendants()) do
	if d:IsA("Beam") or d:IsA("ParticleEmitter") then
		if (d.Texture or "") == "" then blank += 1 end
		if d:IsA("Beam") then beams += 1 if not (d.Attachment0 and d.Attachment1) then blank += 1 end else puffs += 1 end
	end
end
check(blank == 0 and beams == 80 and puffs >= 60, "80 faixas e as partículas, todas com imagem e presas", blank .. " " .. beams .. " " .. puffs)
for _, n in ipairs(Rubro.Clips) do check(Library.Clips[n] ~= nil, "animação " .. n) end

print("CLIQUE")
for _, form in ipairs({ false, true }) do
	p:SetAttribute("Awakened", form)
	SIM.run(2)
	played = {}
	local r, foe = near(6)
	r.Anchored = true
	local spots, burst, flashes, mostB, mostL = {}, 0, 0, 0, 0
	local before = #SIM.messages(p, "DamageIndicator")
	for _ = 1, 6 do
		fire("AttackRequest", foe.model)
		for _ = 1, 26 do
			if (p:GetAttribute("Awakened") == true) ~= form then p:SetAttribute("Awakened", form) end
			frames(1)
			local b, l = lit()
			mostB, mostL = math.max(mostB, b), math.max(mostL, l)
			if foe.model:FindFirstChild("ClaraoRubro") then flashes += 1 end
		end
		SIM.run(0.75)
	end
	local tag = if form then "Bankai: " else "sem Bankai: "
	local used = {}
	for _, n in ipairs(played) do if n:match("^Rubro") then used[n] = true end end
	local count = 0
	for _ in pairs(used) do count += 1 end
	check(count >= 5, tag .. "a sequência toca as animações do arquivo", table.concat(played, " "))
	check(#SIM.messages(p, "DamageIndicator") > before, tag .. "o servidor dá o dano")
	check(mostB >= 10 and mostL >= 1, tag .. "as faixas e a luz acendem", mostB .. " " .. mostL)
	check(flashes > 5, tag .. "o alvo pisca quando apanha", flashes)
	SIM.run(2.5)
	local b, l = lit()
	check(b == 0 and l == 0, tag .. "tudo apaga", b .. " " .. l)
	check(foe.model:FindFirstChild("ClaraoRubro") == nil, tag .. "o clarão sai do inimigo")
	r.Anchored = false
end
p:SetAttribute("Awakened", false)
do -- bater no vento: só o rastro
	SIM.teleport(p, V(0, 400, 0)) root.Anchored = true
	SIM.run(1.5)
	local most = 0
	fire("AttackRequest", nil)
	for _ = 1, 30 do frames(1) local _, l = lit() most = math.max(most, l) end
	check(most == 0, "no vento não aparece batida", most)
	root.Anchored = false
end
SIM.run(22)
check(Rubro.count() == 0, "as peças guardadas somem sem uso", Rubro.count())

print("ATAQUE DA BANKAI")
local tech, Final = GameConfig.GetsugaFinal, require(RS.Modules.CenaIchigoFinal)
check(math.abs(Library.Clips.IchigoFinal.Time - tech.Duration) < 0.1 and math.abs(Final.Time - tech.Duration) < 0.05, "corpo, câmera e servidor têm o mesmo tempo", Library.Clips.IchigoFinal.Time)
do
	local _, f0 = require(RS.Modules.CenaArquivo).lens(require(RS.Modules.IchigoFinalDados).Cena, 1)
	local _, f1 = require(RS.Modules.CenaArquivo).lens(require(RS.Modules.IchigoFinalDados).Cena, 13)
	check(math.abs(f0 - 24.94) < 0.1 and math.abs(f1 - 57.4) < 0.2, "a abertura da lente é a do arquivo", f0 .. " " .. f1)
end
local shots, real = nil, require(RS.Modules.CameraCine).play
require(RS.Modules.CameraCine).play = function(list, time) shots = { list = list, time = time } return real(list, time) end
local r, foe = near(20)
SIM.run(1)
local calls = #SIM.messages(p, "PowerEffect")
fire("TechniqueRequest", tech.Id, EAST) SIM.run(0.5)
check(shots == nil and not root.Anchored, "sem a Bankai não sai")
local function wake() -- enche a energia batendo e desperta de verdade
	near(6)
	for _ = 1, 500 do
		if (p:GetAttribute("Energy") or 0) >= GameConfig.Awakening.MaxEnergy then break end
		fire("AttackRequest", foes[1].Parent)
		SIM.run(0.4)
	end
	fire("AwakenRequest")
	SIM.run(GameConfig.Awakening.BankaiScene + 0.5)
end
wake()
check(p:GetAttribute("Awakened") == true, "a Bankai liga")
shots = nil
SIM.run(38)
fire("TechniqueRequest", tech.Id, EAST) SIM.run(0.5)
check(shots == nil and not root.Anchored, "com a Bankai acabando não sai (e não gasta a recarga)")
SIM.run(14)
wake()
shots = nil
r, foe = near(20)
local life, hp = foe.health, char.Humanoid.Health
heard, played = {}, {}
local first, at, peak, carga, wave, scene, words = nil, root.Position, 0, false, false, 0, nil
fire("TechniqueRequest", tech.Id, EAST)
for i = 1, 60 * 16 do
	SIM.frames(1)
	if i % 30 == 0 and i < 700 then require(SSS.Combat.Guarda).hurt(root, 20, { from = root.Position }) end
	if foe.health < life and not first then first = i / 60 end
	if root.Anchored then peak = i / 60 end
	if char:GetAttribute("EmCena") then scene = i / 60 end
	for _, m in ipairs(folder:GetChildren()) do if m.Name == "IchigoCarga" then carga = true elseif m.Name == "IchigoGetsuga" then wave = true end end
	for _, d in ipairs(p.PlayerGui:GetDescendants()) do if d:IsA("TextLabel") and d.Visible and string.find(d.Text or "", "Getsuga Tensho da Bankai") and (d.TextTransparency or 0) < 1 then words = d:GetFullName() end end
end
check(first ~= nil and math.abs(first - tech.Charge) < 0.3, "o dano sai na hora do corte do arquivo", first)
check(peak > 13.8 and peak < 14.4, "ele fica parado a cena inteira e depois é solto", peak)
check(char.Humanoid.Health >= hp - 0.01, "ninguém o machuca durante a cena", hp - char.Humanoid.Health)
check(table.find(played, "IchigoFinal") ~= nil, "toca a animação do arquivo", table.concat(played, " "))
check(carga and wave, "a energia e a onda aparecem")
check((heard.IchigoGetsuga or 0) == 1, "o som do Getsuga toca uma vez", heard.IchigoGetsuga)
check(shots ~= nil and #shots.list >= 2, "a câmera do arquivo toca", shots and #shots.list)
check(words == nil, "nenhum título na tela", words)
check(char:GetAttribute("EmCena") == nil and scene > 13.5, "a marca de cena sai no fim", scene)
local again = foe.health
fire("TechniqueRequest", tech.Id, EAST) SIM.run(1)
check(not root.Anchored, "a recarga segura o segundo pedido")
do -- fora da faixa
	SIM.run(30) -- a recarga acaba
	wake()
	local mark
	r, mark = near(20)
	mark.health = 1e9
	SIM.teleport(p, r.Position + V(-20, 0, 40)) SIM.frames(2)
	local spot = root.Position + V(20, 0, -40)
	fire("TechniqueRequest", tech.Id, EAST)
	SIM.run(0.5)
	check(root.Anchored, "depois da recarga sai de novo")
	for _ = 1, 60 * 13 do r.CFrame = CFrame.new(spot) SIM.frames(1) end
	check(mark.health == 1e9, "quem está fora da faixa não leva", 1e9 - mark.health)
end
print(string.format("RESULT %d OK, %d falhas", ok, bad))
