-- Testes do Modo Sábio (tecla Y do Vendaval) e do Gamabunta (tecla G): servidor REAL e cliente REAL no simulador.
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
local DM, Guarda = require(SSS.Core.DataManager), require(SSS.Combat.Guarda)
local p = SIM.addPlayer("Dono", 974)
SIM.run(2)
for _, island in ipairs(GameConfig.Islands) do DM.unlockIsland(p, island.Id) end
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do
	if s.Name == "ClientController" then SIM.runScript(s) end
end
if not p.Character:FindFirstChild("Head") then -- o corpo simples do simulador não tem cabeça
	local head = Instance.new("Part")
	head.Name, head.Size = "Head", V(1.2, 1.2, 1.2)
	head.CFrame = p.Character.HumanoidRootPart.CFrame * CFrame.new(0, 1.5, 0)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Scale, mesh.Parent = Enum.MeshType.Head, V(1.25, 1.25, 1.25), head
	head.Parent = p.Character
end
DM.givePower(p, "Vendaval") DM.equipPower(p, "Vendaval")
SIM.frames(1500) -- os rostos são pintados aos poucos
local Olhar = require(RS.Modules.OlharTempestade)
local BOSS
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local EAST = V(1, 0, 0)
local sage, toad, rule = GameConfig.ModoSabio, GameConfig.Gamabunta, GameConfig.Guardioes.Gamabunta
local function fire(name, ...) RS.Remotes[name].OnServerEvent:Fire(p, ...) end
local function stand(d)
	SIM.teleport(p, BOSS.HumanoidRootPart.Position - EAST * d)
	p.Character.HumanoidRootPart.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position, BOSS.HumanoidRootPart.Position)
	SIM.frames(2)
end
local function care() BOSS.Humanoid.Health = BOSS.Humanoid.MaxHealth p.Character.Humanoid.Health = p.Character.Humanoid.MaxHealth end
local function hits() return #SIM.messages(p, "DamageIndicator") end
local function attr(name) return p:GetAttribute(name) end
local function left(name) return (attr(name) or 0) - workspace:GetServerTimeNow() end
local function cast(a, d)
	stand(d) care() SIM.run(6) stand(d) care()
	local m, n = #SIM.messages(p, "PowerEffect"), hits()
	fire("TechniqueRequest", a.Id, EAST)
	SIM.run(a.CastTime + 1.8)
	local seen = false
	for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > m and x[3] == a.Id then seen = true end end
	return seen, hits() - n
end
local function hurt()
	local hum = p.Character.Humanoid
	hum.Health = hum.MaxHealth
	Guarda.hurt(p.Character.HumanoidRootPart, 10)
	return hum.MaxHealth - hum.Health
end
local function giant() return workspace:FindFirstChild("Gamabunta", true) end

-- a loja simulada: devolve um boneco com o item pedido, como o Roblox
local shop = {}
game:GetService("Players").CreateHumanoidModelFromDescriptionAsync = function(_, d, rig)
	SIM.task.wait(0.3)
	local m = Instance.new("Model")
	local function put(class, id, name)
		if not id or id == 0 or id == "" then return end
		shop[tonumber(id)] = rig
		local x = Instance.new(class)
		x.Name = name .. id
		if class == "Accessory" then
			local h = Instance.new("Part") h.Name = "Handle" h.Parent = x
			local w = Instance.new("Weld") w.Name = "AccessoryWeld" w.Parent = h
		end
		x.Parent = m
	end
	put("Shirt", d.Shirt, "S") put("Pants", d.Pants, "P") put("Accessory", d.BackAccessory, "A") put("Accessory", d.ShouldersAccessory, "A")
	return m
end
SIM.classMethods.Humanoid.AddAccessory = function(self, x) x.Parent = self.Parent end
local function dressed(char)
	local n = 0
	for _, x in ipairs(char:GetChildren()) do if x:GetAttribute("RoupaSabio") then n += 1 end end
	return n
end
local mine = Instance.new("Shirt")
mine.Name = "MinhaCamisa"
mine.Parent = p.Character

print("ANTES")
do
	local suit = p.Character:FindFirstChild("Traje")
	check(suit == nil or #suit:GetChildren() == 0, "sem a roupa e o cabelo verdes")
	check(dressed(p.Character) == 0 and mine.Parent == p.Character, "fora do modo fica a roupa do jogador")
end
stand(300)
fire("TechniqueRequest", toad.Id, EAST)
SIM.frames(20)
check(left("GuardiaoUntil") <= 0 and left(toad.Id .. "ReadyAt") < 2, "sem o Modo Sábio o Gamabunta não vem, e a recarga não é gasta")
local list = PowerConfig.SageKits.Vendaval
check((cast(list[1], 20)) == false, "sem o modo, os golpes dele não saem")
local normal = PowerConfig.slot("Vendaval", "Z", false)
check((cast(normal, 6)), "os golpes normais continuam saindo")

print("JUNTAR ENERGIA")
stand(300)
SIM.run(4) -- sem resto de armadura de quem acabou de entrar
local before = hurt()
fire("TechniqueRequest", sage.Id, EAST)
SIM.frames(60)
check(attr("Sabio") ~= true and left("SabioCarga") > 1 and p.Character.HumanoidRootPart.Anchored, "Y: fica parado juntando a energia", left("SabioCarga"))
SIM.frames(150)
check(attr("Sabio") == true and not p.Character.HumanoidRootPart.Anchored, "em 3 segundos o modo começa e solta o corpo")
check(math.abs(left("SabioUntil") - sage.Duration) < 1.5, "dura 80 segundos", left("SabioUntil"))
check(Olhar.masked(p.Character), "o rosto está pintado")
SIM.frames(90)
do
	local asked, r6 = 0, true
	for _, id in pairs(GameConfig.RoupaModos.Sabio) do asked += if shop[id] then 1 else 0 end
	for _, rig in pairs(shop) do r6 = r6 and rig == Enum.HumanoidRigType.R6 end
	check(asked == 5 and r6, "os 5 itens foram pedidos à loja, para corpo R6", asked)
	check(dressed(p.Character) == 5, "camisa, calça, manto e as duas mangas no corpo", dressed(p.Character))
	check(mine.Parent == nil, "a camisa do jogador fica guardada")
	local loose = 0
	for _, d in ipairs(p.Character:GetDescendants()) do if d.Name == "AccessoryWeld" and d.Parent.Parent:GetAttribute("RoupaSabio") then loose += 1 end end
	check(loose == 0, "sem solda velha apontando para o molde", loose)
end
check(Olhar.stage(p.Character) == Olhar.Sage, "os olhos do desenho aparecem no rosto", Olhar.stage(p.Character))
local seenLids = {}
local names = {}
for n = 1, 3 do names[Olhar.image("Sabio" .. n .. "D")] = n end
for _ = 1, 480 do
	SIM.frames(1)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position + V(0, 4, -12), p.Character.HumanoidRootPart.Position)
	for _, d in ipairs(p.Character.Head:GetDescendants()) do
		if d.Name == "OlharIrisD" and d.Visible then seenLids[names[d.ImageContent] or 0] = true break end
	end
end
check(seenLids[1] and seenLids[2] and seenLids[3] and not seenLids[0], "e piscam: abertos, na metade e fechados")
do -- a pintura é a do arquivo do dono: cores nos mesmos lugares do SVG
	local Olhos = require(RS.Modules.OlhosSabio)
	local data = Olhos.paint(435, 189, 0)
	local function at(x, y)
		local w = buffer.readu32(data, (math.floor((y - Olhos.Box[2]) / 2) * 435 + math.floor((x - Olhos.Box[1]) / 2)) * 4)
		return w % 256, w // 256 % 256, w // 65536 % 256, w // 16777216
	end
	local function near(x, y, r, g, b) local a1, a2, a3, a4 = at(x, y) return a4 == 255 and math.abs(a1 - r) + math.abs(a2 - g) + math.abs(a3 - b) < 24 end
	check(near(528, 250, 22, 17, 15) and near(260, 280, 255, 250, 243) and near(528, 350, 255, 215, 76) and near(120, 100, 237, 92, 33) and select(4, at(880, 100)) == 0, "o olho é o do desenho: pupila deitada, branco, dourado, laranja e o fundo vazio")
end


print("GOLPES")
for _, a in ipairs(list) do
	local seen, n = cast(a, if a.Shape == "Dash" then 9 elseif a.Shape == "Burst" then a.Range + 6 else 30)
	check(seen and n > 0, a.Slot .. " " .. a.Name .. ": sai e acerta", n)
end
check(#list == 5, "as cinco teclas têm golpe próprio do Modo Sábio", #list)
do -- a esfera vai junto: anda para onde quiser e só estoura no primeiro alvo
	stand(60) care() SIM.run(7) stand(60) care()
	p:SetAttribute("Stamina", 100)
	local from, n, hum = #SIM.messages(p, "PowerEffect"), hits(), p.Character:FindFirstChildOfClass("Humanoid")
	local slow = hum.WalkSpeed
	fire("TechniqueRequest", list[1].Id, EAST)
	SIM.frames(60)
	check(hum.WalkSpeed > slow * 1.5 and not p.Character.HumanoidRootPart.Anchored and hits() == n, "com a esfera na mão ele corre solto", hum.WalkSpeed)
	stand(9)
	SIM.frames(20)
	local bang = false
	for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > from and x[3] == list[1].Id and x[6] == "bate" then bang = true end end
	check(bang and hits() > n, "e ela estoura ao encostar no inimigo", hits() - n)
	SIM.frames(20)
	check(hum.WalkSpeed <= slow * 1.05, "depois a velocidade volta", hum.WalkSpeed)
end
check((cast(normal, 6)) == false, "o Z normal dá lugar ao do Modo Sábio")

print("GAMABUNTA")
stand(26) care()
local n = hits()
fire("TechniqueRequest", toad.Id, EAST)
SIM.frames(20)
local g = giant()
check(g ~= nil and #g:GetChildren() >= 15, "G: o modelo do arquivo aparece", g and #g:GetChildren())
local function low()
	local y = 1e9
	for _, part in ipairs(g and g:GetChildren() or {}) do if part.Transparency < 0.9 then y = math.min(y, part.Position.Y - part.Size.Y / 2) end end -- a espada guardada não conta
	return y - (p.Character.HumanoidRootPart.Position.Y - 3)
end
check(low() > 25, "ele vem caindo do céu", low())
SIM.frames(70)
check(hits() > n, "a queda acerta quem está perto", hits() - n)
for _ = 1, 60 do
	workspace.CurrentCamera.CFrame = CFrame.lookAt(p.Character.HumanoidRootPart.Position + V(-110, 60, 0), p.Character.HumanoidRootPart.Position) -- de longe: de perto ele some da tela do dono
	SIM.frames(1)
end
check(math.abs(low()) < 4, "e pousa no chão", low() .. " / " .. #g:GetChildren() .. " / " .. left("GuardiaoUntil"))
check(math.abs(hurt() - before * rule.Guard) < 0.05, "em cima dele entra menos dano", hurt() .. " / " .. before)
stand(26) care()
local m = #SIM.messages(p, "PowerEffect")
n = hits()
for _ = 1, 5 do fire("AttackRequest", BOSS) end
SIM.frames(math.ceil(rule.Hit * 60) + 6)
local steps = {}
for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > m and x[3] == "DonoSoco" then table.insert(steps, x[6]) end end
check(#steps == 1 and hits() - n == 1, "o clique vira uma patada dele, uma de cada vez", #steps .. " / " .. hits() - n)
local high, deep, foot = -1e9, 1e9, -1e9
for _ = 1, 90 do
	p.Character.HumanoidRootPart.CFrame += V(0, 0, 0.5)
	SIM.frames(1)
	local floor = p.Character.HumanoidRootPart.Position.Y - 3
	high, deep, foot = math.max(high, g.Corpo.Position.Y - floor), math.min(deep, g.Corpo.Position.Y - floor), math.max(foot, math.min(g.PeD.Position.Y, g.PeE.Position.Y) - floor)
end
check(high - deep > 8 and high - deep < 26 and foot > 3, "andando, ele vai aos pulos, com os dois pés fora do chão", string.format("corpo sobe %.1f, pés %.1f", high - deep, foot))
SIM.frames(60)
check(math.abs(low()) < 4, "e para no chão", low())
do -- com ele em campo, os golpes da natureza de antes continuam no jogo
	local wild = PowerConfig.ToadKits.Vendaval
	check(GameConfig.kitOf(p) == "Gamabunta" and PowerConfig.slot("Vendaval", "Z", false, "Gamabunta") == wild[1] and PowerConfig.slot("Vendaval", "V", false, "Gamabunta") == list[4], "com o Gamabunta, Z, X e C são os da natureza; V e F, os do modo")
	for _, a in ipairs(wild) do
		p:SetAttribute("Stamina", 100)
		stand(if a.Slot == "Z" then 30 else 27) care()
		local n = hits()
		fire("TechniqueRequest", a.Id, EAST)
		SIM.run(a.CastTime + 1.4) -- sem espera a mais: ele só fica 45 segundos
		check(hits() > n, a.Slot .. " " .. a.Name .. ": sai e acerta", hits() - n)
	end
end
do -- o corpo de sapo: juntas ligadas, perna que estica, pé que não escorrega, pálpebra e a espada
	local Sapo = require(RS.Modules.GuardiaoSapo)
	local frog = Sapo.new(CFrame.new(0, 0, 0), 1, 0.5)
	local dt, clock = 1 / 60, os.clock()
	local JOINTS = { { "Corpo", "BracoD", V(3.8, 6.1, -1.1) }, { "BracoD", "AnteD", V(5.7, 4.1, -2.9) }, { "AnteD", "MaoD", V(6.45, 2.6, -3.6) }, { "Corpo", "CoxaE", V(-2.2, 1.5, 1.9) }, { "CoxaE", "CanelaE", V(-6.1, 1.9, -1.2) }, { "CanelaE", "PeE", V(-3.3, 0.5, 1.9) } }
	local gap, jerk, finite, last, live = 0, 0, true, nil, false
	local at = CFrame.new(0, 0, 0)
	local function step(speed)
		if live then SIM.frames(1) clock = os.clock() else clock += dt end -- o golpe conta pelo relógio do jogo
		at += V(0, 0, -speed * dt)
		local root = frog.step(at, dt, clock)
		for _, j in ipairs(JOINTS) do
			gap = math.max(gap, (frog.bones[j[1]] * j[3] - frog.bones[j[2]] * j[3]).Magnitude)
		end
		local body = (root * frog.bones.Corpo).Position
		if last then jerk = math.max(jerk, (body - last).Magnitude) end
		last = body
		for _, cf in pairs(frog.bones) do finite = finite and cf.X == cf.X and math.abs(cf.X) + math.abs(cf.Y) + math.abs(cf.Z) < 60 end
		return root
	end
	for _ = 1, 120 do step(0) end -- a queda do céu fica fora da medida
	jerk, finite = 0, true
	local blink, base = 0, frog.bones.PalpebraD.LookVector.Y
	for _ = 1, 400 do step(0) blink = math.max(blink, math.abs(frog.bones.PalpebraD.LookVector.Y - base)) end
	check(blink > 0.4 and frog.bones.Papo == nil, "parado, ele pisca, e não há bola no pescoço", blink)
	local slide, foot, lands, up, short, long = 0, nil, 0, 0, 99, 0
	for _ = 1, 360 do
		local root = step(6)
		lands += #frog.landed
		up = math.max(up, frog.height)
		local heel = (root * frog.bones.PeE * V(-3.3, 0.5, -4.2)) -- a ponta dos dedos, que é o que segura no chão
		local leg = (frog.bones.Corpo * V(-2.2, 1.5, 1.9) - frog.bones.PeE * V(-3.3, 0.5, 1.9)).Magnitude
		short, long = math.min(short, leg), math.max(long, leg)
		if frog.height <= 0.12 and foot then slide = math.max(slide, math.abs(heel.Z - foot.Z)) end
		foot = if frog.height <= 0.12 then heel else nil
	end
	check(lands >= 5 and up > 1.5, "andando ele salta e pousa de novo e de novo", lands .. " pousos em 6 s")
	check(long > short + 2, "a perna encolhe e estica no empurrão", string.format("%.1f a %.1f", short, long))
	check(slide < 0.12, "com o pé no chão, ele não patina", string.format("%.3f", slide))
	local drawn, height = 0, 0
	SIM.run(15)
	live = true
	local calm = 0
	for i, name in ipairs({ "D", "D", "E", "E", "Dois" }) do
		calm = if i == 5 then jerk else calm -- o salto enorme é rápido de propósito
		frog.gesture(name, 0.46)
		for _ = 1, 100 do step(0) if frog.armed then drawn += 1 end if i == 5 then height = math.max(height, frog.height) end end
	end
	check(drawn > 60 and not frog.armed, "ele saca a espada, corta e guarda", drawn .. " quadros com ela na mão")
	check(height > 5, "e tem o salto enorme", height)
	check(gap < 0.01 and finite, "nenhuma junta se solta", gap)
	check(calm < 1.2, "nada de pulo seco: o corpo se move macio", calm)
end
local time = left("GuardiaoUntil")
SIM.run(math.max(0, time) + 1)
SIM.frames(60)
check(giant() == nil, "vai embora no tempo dele", time)

print("FIM")
do -- liga de novo do zero, para medir o fim e a recarga
	SIM.run(math.max(0, left("SabioUntil"), left(sage.Id .. "ReadyAt")) + 1)
	stand(300)
	fire("TechniqueRequest", sage.Id, EAST)
	SIM.frames(260)
	check(attr("Sabio") == true, "depois da recarga, liga de novo")
end
SIM.run(math.max(0, left("SabioUntil")) + 1)
SIM.frames(30)
check(attr("Sabio") ~= true and Olhar.stage(p.Character) == 0, "o modo acaba e o rosto volta ao normal")
check(dressed(p.Character) == 0 and mine.Parent == p.Character, "a roupa do modo sai e a do jogador volta", dressed(p.Character))
check((cast(normal, 6)), "e o Z normal volta")
fire("TechniqueRequest", sage.Id, EAST)
SIM.frames(20)
check(left("SabioCarga") <= 0, "ainda em recarga: não liga de novo")
SIM.run(math.max(0, left(sage.Id .. "ReadyAt")) + 0.5)
stand(300)
fire("TechniqueRequest", sage.Id, EAST)
SIM.frames(40)
p.Character.Humanoid.Health = 0
SIM.run(6)
check(attr("Sabio") ~= true and left("SabioCarga") <= 0, "cair no meio cancela")
print(string.format("RESULTADO SABIO: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
