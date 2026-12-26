-- Testes das cenas grandes: fera da tempestade e sinais da bola de fogo (Sasuke), vazio roxo e domínio (Gojo), corpo de borracha e cabelo com mola (Luffy).
-- Servidor REAL e cliente REAL no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then ok += 1 print("  OK    " .. name) else bad += 1 print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or "")) end
end
local V = Vector3.new
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local M = RS.Modules
local GameConfig, PowerConfig = require(M.GameConfig), require(M.PowerConfig)
check(#GameConfig.validate() == 0, "configuração válida", GameConfig.validate()[1])
for _, s in ipairs(GAME.server) do
	if s.Name ~= "SeaService" and s.Name ~= "BoatService" then SIM.runScript(s) end
end
SIM.run(2)
local DM = require(SSS.Core.DataManager)
local p = SIM.addPlayer("Cena", 971)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
local boss
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then boss = m end
end
local EAST = V(1, 0, 0)
local function near(d)
	SIM.teleport(p, boss.HumanoidRootPart.Position - EAST * d)
	local r = p.Character.HumanoidRootPart
	r.CFrame = CFrame.lookAt(r.Position, r.Position + EAST)
end
local function heard(id, word)
	local list = {}
	for _, m in ipairs(SIM.messages(p, "PowerEffect")) do
		if m[3] == id and (word == nil or m[6] == word) then table.insert(list, m) end
	end
	return list
end
local function hurt()
	local n, sum, big = 0, 0, 0
	for _, m in ipairs(SIM.messages(p, "DamageIndicator")) do
		if type(m[2]) == "number" and m[5] == boss and m[3] ~= "status" then n += 1 sum += m[2] big = math.max(big, m[2]) end
	end
	return n, sum, big
end
local human = p.Character:FindFirstChildOfClass("Humanoid")
local function use(power, id, d)
	DM.givePower(p, power)
	DM.equipPower(p, power)
	SIM.run(62)
	human.Health = human.MaxHealth
	local bh = boss:FindFirstChildOfClass("Humanoid")
	bh.MaxHealth, bh.Health = 1e9, 1e9
	p:SetAttribute("Stamina", 100)
	p:SetAttribute("Awakened", true)
	near(d)
	SIM.clearMessages(p)
	return PowerConfig.ability(power, id)
end
local function press(id)
	RS.Remotes.TechniqueRequest.OnServerEvent:Fire(p, id, EAST)
end

print("== KIRIN: A CENA DE 20 SEGUNDOS")
do
	local a = use("ArcoVoltaico", "ArcoVoltaicoAltaV", 34)
	check(a.CastTime == 20 and a.Cena ~= nil, "a cena dura 20 segundos até a explosão", a.CastTime)
	press(a.Id)
	SIM.run(1)
	local before = human.Health
	local root = p.Character.HumanoidRootPart
	local at = root.Position
	SIM.run(18.4)
	check(hurt() == 0, "enquanto ele desce ninguém leva dano", hurt())
	check((root.Position - at).Magnitude < 3 and human.Health >= before, "quem usa fica no lugar, protegido", (root.Position - at).Magnitude)
	SIM.run(1.2)
	local n, _, big = hurt()
	check(n == 1 and big > 0, "a explosão é um golpe só, no fim", n .. " / " .. big)
	SIM.run(4)
	check(hurt() == 1, "e acaba aí", hurt())
end
do
	local a = use("ArcoVoltaico", "ArcoVoltaicoAltaV", 34)
	press(a.Id)
	SIM.run(6)
	human.Health = 0
	SIM.run(18)
	check(hurt() == 0, "quem morre no meio não solta o Kirin", hurt())
	human = p.Character:FindFirstChildOfClass("Humanoid")
end

print("== CHIDORI: CORRER COM ELE NA MÃO")
do
	local a = use("ArcoVoltaico", "ArcoVoltaicoBaseZ", 60)
	p:SetAttribute("Awakened", false)
	local walk = human.WalkSpeed
	press(a.Id)
	SIM.run(a.CastTime + 0.4)
	check(human.WalkSpeed > walk * 1.4 and hurt() == 0, "correndo mais rápido, sem acertar ninguém ainda", walk .. " -> " .. human.WalkSpeed)
	SIM.run(0.6)
	check(#heard(a.Id, "bate") == 0, "o golpe espera o alvo")
	near(5)
	SIM.run(0.3)
	check(#heard(a.Id, "bate") == 1 and hurt() == 1, "encostou no alvo: o golpe estoura uma vez", #heard(a.Id, "bate") .. " / " .. hurt())
	check(math.abs(human.WalkSpeed - walk) < 0.5, "e a velocidade volta ao normal", human.WalkSpeed)
	SIM.run(5)
	check(hurt() == 1 and #heard(a.Id, "fim") == 0, "não bate de novo depois")
end
do
	local a = use("ArcoVoltaico", "ArcoVoltaicoBaseZ", 90)
	p:SetAttribute("Awakened", false)
	SIM.teleport(p, boss.HumanoidRootPart.Position + V(-37, 0, 700)) -- longe de tudo
	local walk = human.WalkSpeed
	press(a.Id)
	SIM.run(a.CastTime + a.Corre.Time + 0.5)
	check(#heard(a.Id, "fim") == 1 and hurt() == 0 and math.abs(human.WalkSpeed - walk) < 0.5, "sem achar ninguém, os raios apagam no fim do tempo", #heard(a.Id, "fim") .. " / " .. human.WalkSpeed)
end

print("== BOLA DE FOGO COM SINAIS DE MÃO")
do
	local a = PowerConfig.ability("ArcoVoltaico", "ArcoVoltaicoBaseX")
	local steps, close = require(M.HeroPose).fireSeals(a.CastTime)
	local rising = true
	for i = 2, #steps do rising = rising and steps[i][1] > steps[i - 1][1] end
	check(#steps == 4 and rising and steps[4][1] < close and close < a.CastTime, "quatro sinais em ordem, antes do sopro", close)
end

print("== VAZIO ROXO")
do
	local a = use("Paralaxe", "ParalaxeAltaC", 30)
	press(a.Id)
	SIM.run(a.CastTime - 0.2)
	check(hurt() == 0, "enquanto junta as duas esferas ninguém leva dano")
	SIM.run(2)
	local n, sum = hurt()
	check(n >= 1 and sum > 0, "a esfera acerta quem está no caminho", n .. " / " .. sum)
end

print("== EXPANSÃO DE DOMÍNIO")
do
	local a = use("Paralaxe", "ParalaxeAltaV", 16)
	press(a.Id)
	SIM.run(a.CastTime + a.Interval * 3 + 0.2)
	local n = hurt()
	local br = boss.HumanoidRootPart
	local at = br.Position
	SIM.run(a.Interval * 2)
	check(n >= 2 and (br.Position - at).Magnitude < 1.5, "quem está dentro leva pulsos e fica preso", n .. " / " .. (br.Position - at).Magnitude)
	SIM.run(4)
	local total = hurt()
	check(total <= a.Hits and #heard(a.Id, "fim") == 0, "acaba sozinho em cerca de 5 s", total)
end
do
	local a = use("Paralaxe", "ParalaxeAltaV", 16)
	press(a.Id)
	SIM.run(a.CastTime + a.Interval * 2 + 0.2)
	SIM.teleport(p, boss.HumanoidRootPart.Position - EAST * 160)
	SIM.run(0.8)
	local n = hurt()
	SIM.run(4)
	check(#heard(a.Id, "fim") == 1 and hurt() == n, "sair de dentro derruba o domínio", #heard(a.Id, "fim") .. " / " .. n .. " -> " .. hurt())
end

print("== PUNHO EM DOIS TEMPOS (Z) E CENA DO GOLPE FINAL (V)")
do
	local a = use("MolaRubra", "MolaRubraAltaZ", 24)
	press(a.Id)
	SIM.run(a.CastTime + 0.35)
	local n1, first = hurt()
	check(n1 == 1 and first > 0, "o soco reto acerta uma vez", n1 .. " / " .. first)
	SIM.run(a.Queda.Wait - 0.6)
	check(hurt() == 1, "enquanto o braço passa por cima da cabeça ninguém leva dano", hurt())
	SIM.run(1)
	local n2, both, big = hurt()
	check(n2 == 2 and big > first, "depois a mão desce e bate mais forte", n2 .. " / " .. first .. " -> " .. big)
	SIM.run(2)
	check(hurt() == 2, "e acaba aí")
end
do
	local a = use("MolaRubra", "MolaRubraAltaV", 24)
	local br, r = boss.HumanoidRootPart, p.Character.HumanoidRootPart
	press(a.Id)
	SIM.run(0.4)
	local at, mine = br.Position, r.Position
	SIM.run(a.CastTime - 0.8)
	check(hurt() == 0, "durante a cena ninguém leva dano", hurt())
	check(((br.Position - at) * V(1, 0, 1)).Magnitude < 2, "quem está na área fica preso até a batida", (br.Position - at).Magnitude)
	check((r.Position - mine).Magnitude < 2, "o dono fica no lugar", (r.Position - mine).Magnitude)
	SIM.run(1)
	local n, sum = hurt()
	check(n == 1 and sum > 0, "o dano sai uma vez só, na batida", n .. " / " .. sum)
	SIM.run(3)
	check(hurt() == 1, "nada bate depois", hurt())
	near(24)
	SIM.clearMessages(p)
	p:SetAttribute("Stamina", 100)
	press(a.Id)
	SIM.run(a.CastTime + 1)
	check(hurt() == 0, "a recarga impede repetir em seguida", hurt())
end
do
	local a = use("MolaRubra", "MolaRubraAltaV", 24)
	press(a.Id)
	SIM.run(2)
	human.Health = 0
	SIM.run(a.CastTime + 1)
	check(hurt() == 0, "quem morre no meio da cena não acerta ninguém", hurt())
	SIM.run(8)
	human = p.Character:FindFirstChildOfClass("Humanoid")
end

print("== CORPO DE BORRACHA E CABELO")
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
SIM.frames(300)
do
	local Borracha, Lutas = require(M.Borracha), require(M.Lutas)
	local body = SIM.makeR6(1)
	body.Name = "CorpoR6"
	if p.Character then p.Character:Destroy() end
	body.Parent = workspace
	p.Character = body
	body:PivotTo(CFrame.new(3000, 203, 3000))
	local fx = workspace:FindFirstChild("LocalFx")
	SIM.frames(1000)
	local rest = #fx:GetDescendants()
	for _, limb in ipairs({ "Right Arm", "Left Arm", "Right Leg", "Left Leg" }) do
		local goal = V(3000, 203, 2960)
		task.spawn(Borracha.stretch, body, { limb = limb, goal = function() return goal end, out = 0.1, hold = 0.3, back = 0.2 })
		SIM.frames(12)
		local near2 = 1e9
		for _, d in ipairs(fx:GetDescendants()) do
			if d:IsA("BasePart") then near2 = math.min(near2, (d.Position - goal).Magnitude) end
		end
		check(near2 < 4, limb .. ": estica até o alvo, a 40 studs", near2)
		SIM.frames(60)
	end
	check(#fx:GetDescendants() <= rest, "volta e não deixa peça", #fx:GetDescendants() - rest)
	-- braço liso: nenhuma parte incha mais que a mão e cada trecho tem quase a grossura do vizinho
	for _, size in ipairs({ 1, 4.6, 14 }) do
		task.spawn(Borracha.arm, body, { limb = "Right Arm", life = 1, slim = 0.5, size = function() return size end, at = function(_, from) return from + V(0, 0, -40) end })
		SIM.frames(20)
		local wides, mesh = {}, 0
		for _, d in ipairs(fx:GetDescendants()) do
			if d.Name == "Junta" then table.insert(wides, d.Size.X) end
			if d:IsA("BasePart") and string.find(d.Name, "Bulbo") then mesh += 1 end
		end
		table.sort(wides)
		local jump = 1
		for i = 2, #wides do jump = math.max(jump, wides[i] / wides[i - 1]) end
		check(#wides == 14 and jump < 1.35 and wides[#wides] <= math.max(1.1, size * 1.12) and mesh == 0, "braço liso, sem bola, com a mão tamanho " .. size, #wides, jump, wides[#wides])
		SIM.frames(80)
	end
	check(#fx:GetDescendants() <= rest, "o braço grande volta e não deixa peça", #fx:GetDescendants() - rest)
	DM.equipPower(p, "MolaRubra")
	for _ = 1, 60 do -- o servidor desliga o Despertar de quem não encheu a energia: aqui ele é mantido ligado à força
		p:SetAttribute("Awakened", true)
		SIM.frames(3)
		if body:FindFirstChild("Traje") and body.Traje:GetAttribute("Forma") and #body.Traje:GetChildren() > 3 then break end
	end
	local suit = body:FindFirstChild("Traje")
	check(suit ~= nil and suit:GetAttribute("Forma") == "Gear 5", "no Despertar entra a roupa branca do arquivo do dono")
	local locks = {}
	for _, d in ipairs(suit and suit:GetChildren() or {}) do
		if string.find(d.Name, "Mecha") or string.find(d.Name, "Tufo") then table.insert(locks, d) end
	end
	check(#locks >= 8, "o cabelo do Despertar tem mechas soltas", #locks)
	local head = body.Head
	local function spin(cf) local _, _, _, a, b, c, d, e, f, g, h, i = cf:GetComponents() return math.acos(math.clamp((a + e + i - 1) / 2, -1, 1)) end
	local still, moving, worst = 0, 0, 0
	local clock = os.clock()
	for i = 1, 60 do clock += 1 / 30 still = math.max(still, spin(Borracha.sway(head, 99, V(1, 0, 0), clock))) end
	for i = 1, 90 do
		clock += 1 / 30
		head.CFrame = head.CFrame + V(0, 0, -1.2) -- corre e para de repente
		moving = math.max(moving, spin(Borracha.sway(head, 99, V(1, 0, 0), clock)))
	end
	for i = 1, 200 do
		clock += if i % 40 == 0 then 0.5 else 1 / 12 -- quadros ruins
		head.CFrame = head.CFrame + V(math.sin(i) * 9, math.cos(i * 1.7) * 9, 0)
		worst = math.max(worst, spin(Borracha.sway(head, 99, V(1, 0, 0), clock)))
	end
	local last = 0
	for i = 1, 150 do clock += 1 / 30 last = spin(Borracha.sway(head, 99, V(1, 0, 0), clock)) end
	check(moving > still * 3 and moving > 0.2, "correndo, o cabelo vai para trás", still .. " -> " .. moving)
	check(worst < 0.9 and worst == worst, "nem com quadros ruins a mola escapa", worst)
	check(last < 0.12, "parado, ele assenta", last)
	-- a cena do golpe final, na tela do dono
	do
		local a = PowerConfig.ability("MolaRubra", "MolaRubraAltaV")
		local cam, light = workspace.CurrentCamera, game:GetService("Lighting")
		SIM.frames(900)
		local count, fov, kind = #fx:GetDescendants(), cam.FieldOfView, cam.CameraType
		local at = body.HumanoidRootPart.Position
		RS.Remotes.PowerEffect:FireClient(p, p, "MolaRubra", a.Id, at + EAST * a.Range, EAST, a.Size, a.CastTime)
		local far, tinted, word, peak = 0, false, false, 0
		for _ = 1, 100 do
			SIM.frames(4)
			far = math.max(far, (cam.CFrame.Position - at).Magnitude)
			tinted = tinted or light:FindFirstChild("PunhoLuz") ~= nil
			word = word or fx:FindFirstChild("Onomatopeia", true) ~= nil
			peak = math.max(peak, #fx:GetDescendants() - count)
		end
		check(far > 20 and tinted and word, "a câmera, a luz vermelha e o BOOM! aparecem", far .. " / " .. tostring(tinted) .. " / " .. tostring(word))
		check(peak < 1500, "a cena não passa de 1500 objetos", peak)
		SIM.frames(1100)
		check(light:FindFirstChild("PunhoLuz") == nil and fx:FindFirstChild("Onomatopeia", true) == nil and #fx:GetDescendants() <= count, "no fim não sobra nada na tela", #fx:GetDescendants() - count)
		check(math.abs(cam.FieldOfView - fov) < 2 and cam.CameraType == kind, "a câmera volta para o jogador", cam.FieldOfView .. " / " .. fov .. " / " .. tostring(cam.CameraType))
	end
	p:SetAttribute("Awakened", false)
	SIM.frames(60)
	local Lutas, back = require(M.Lutas), body:FindFirstChild("Traje")
	check(back ~= nil and back:GetAttribute("Forma") == nil and #back:GetChildren() >= 12, "no fim do Despertar volta o Traje Vento Livre", back and #back:GetChildren())
	-- cabelo do avatar: some com a roupa e volta quando ela sai
	local cap = Instance.new("Accessory")
	cap.AccessoryType = Enum.AccessoryType.Hair
	local handle = Instance.new("Part")
	handle.Name, handle.Transparency, handle.Parent, cap.Parent = "Handle", 0, cap, body
	Lutas.dress(body, "MolaRubra")
	local gone = handle.Transparency
	Lutas.dress(body, "MolaRubra") -- vestir de novo não pode perder a transparência de antes
	Lutas.strip(body)
	check(gone == 1 and handle.Transparency == 0, "o cabelo do avatar some com a roupa e volta depois", gone .. " / " .. handle.Transparency)
	Lutas.dress(body, "MolaRubra")
	local welds, moved, wild, first = {}, 0, 0, {}
	for _, d in ipairs(body.Traje:GetChildren()) do
		local w = d:FindFirstChildOfClass("Weld")
		if w and (string.find(d.Name, "Cacho") or string.find(d.Name, "Fita") or string.find(d.Name, "Ball")) then table.insert(welds, w) first[w] = w.C0.Position end
	end
	workspace.CurrentCamera.CFrame = CFrame.new(body.HumanoidRootPart.Position + V(0, 4, 14))
	for i = 1, 90 do
		body.Head.CFrame += V(0, 0, if i < 45 then -0.7 else 0)
		SIM.frames(2)
		for _, w in ipairs(welds) do
			local d = (w.C0.Position - first[w]).Magnitude
			moved, wild = math.max(moved, d), math.max(wild, d)
		end
	end
	check(#welds >= 9 and moved > 0.03 and wild < 1, "as mechas balançam sem se soltar da cabeça", #welds .. " / " .. moved)
end
print("RESULTADO CENAS: " .. ok .. " OK, " .. bad .. " FALHAS, " .. #SIM.errors .. " erros de script")
for i = 1, math.min(6, #SIM.errors) do print("  ERRO " .. tostring(SIM.errors[i])) end
