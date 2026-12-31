-- Testes da forma de QUATRO CAUDAS (tecla 4 do Vendaval): servidor REAL e cliente REAL no simulador. O corpo é o de tools/fauna/fera_corpo.py, no estilo do vídeo do dono do jogo.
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
if not p.Character:FindFirstChild("Head") then
	local head = Instance.new("Part")
	head.Name, head.Size = "Head", V(1.2, 1.2, 1.2)
	head.CFrame = p.Character.HumanoidRootPart.CFrame * CFrame.new(0, 1.5, 0)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Scale, mesh.Parent = Enum.MeshType.Head, V(1.25, 1.25, 1.25), head
	head.Parent = p.Character
end
DM.givePower(p, "Vendaval") DM.equipPower(p, "Vendaval")
SIM.frames(1500)
local Olhar, Temas = require(RS.Modules.OlharTempestade), require(RS.Modules.LutasTemas)
local BOSS
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	if m:GetAttribute("EnemyId") == "BossImperador" then BOSS = m end
end
local EAST = V(1, 0, 0)
local sun, fox, rule = GameConfig.ModoRikudou, GameConfig.Kurama, GameConfig.Guardioes.Kurama
local sage, toad = GameConfig.ModoSabio, GameConfig.Gamabunta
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
local function giant(name) return workspace:FindFirstChild(name or "Kurama", true) end
local function shows(text) -- um botão com esse nome aparece na tela?
	for _, d in ipairs(p.PlayerGui:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text == text then -- o nome só aparece com o mouse em cima; conta se o botão dele está à vista
			local up, on = d.Parent, true
			while up and up ~= p.PlayerGui do
				if up:IsA("GuiObject") and not up.Visible then on = false end
				up = up.Parent
			end
			if on then return true end
		end
	end
	return false
end

local four, Caudas, Bijudama = GameConfig.ModoQuatroCaudas, require(RS.Modules.QuatroCaudas), require(RS.Modules.VfxBijudama)
local kit = PowerConfig.TailKits.Vendaval
local char = p.Character
local root = char.HumanoidRootPart
for _, name in ipairs({ "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do -- o boneco do teste é R15: ganha os membros do R6
	if not char:FindFirstChild(name) then
		local limb = Instance.new("Part")
		limb.Name, limb.Size = name, if name == "Torso" then V(2, 2, 1) else V(1, 2, 1)
		limb.CFrame, limb.Parent = root.CFrame, char
	end
end
local function form() return workspace:FindFirstChild("QuatroCaudas", true) end
local function eye(from) workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + from, root.Position) end
local function frames(n, from) for _ = 1, n do eye(from or V(-9, 5, -12)) SIM.frames(1) end end
local function count(name) local n = 0 for _, d in ipairs(form():GetChildren()) do if d.Name == name then n += 1 end end return n end
local function hiddenBody() for _, d in ipairs(char:GetDescendants()) do if d:IsA("BasePart") and d.LocalTransparencyModifier ~= 1 then return false, d.Name end end return true end

local SeaMesh = require(RS.Modules.SeaMesh)
local function core(part) -- o quadro da peça antes de a malha ser centralizada: a origem dele é a junta
	local spare, center = SeaMesh.clone(SeaMesh.pieces("QuatroCaudas")[part.Name], 1, nil)
	spare:Destroy()
	return part.CFrame * center:Inverse(), center
end

print("ANTES")
stand(300)
SIM.frames(30)
check(four.Key == Enum.KeyCode.Four and shows(four.Label), "o botão da tecla 4 está na barra")
check((cast(kit[1], 20)) == false, "sem a forma, os golpes dela não saem")

print("VIRAR A FERA")
p.PlayerGui.MainHUD.Enabled = true
stand(300)
fire("TechniqueRequest", four.Id, EAST)
SIM.frames(50)
check(attr("QuatroCaudas") ~= true and left("QuatroCaudasCarga") > 1 and root.Anchored and form() == nil, "4: fica parado enquanto o chakra borbulha", left("QuatroCaudasCarga"))
do -- A CENA
	local Lighting = game:GetService("Lighting")
	local veil, gui = char:FindFirstChild("CenaProtegida"), p.PlayerGui:FindFirstChild("CenaQuatroCaudas")
	check(veil ~= nil and veil:IsA("ForceField") and not veil.Visible, "durante a cena ninguém o machuca (escudo invisível do servidor)")
	check(gui ~= nil and Lighting:FindFirstChild("CenaQuatroCaudas") ~= nil and require(RS.Modules.CameraCine).Active, "a cena tem câmera, barras e cor próprias")
	check(require(RS.Modules.CenaQuatroCaudas).preload() == "pronto", "o rosto da cena já estava pintado")
	local off = 0
	for _, g in ipairs(p.PlayerGui:GetChildren()) do if g:IsA("ScreenGui") and g ~= gui and g.Enabled then off += 1 end end
	check(off == 0, "o resto da tela sai da frente", off)
	local shell, shown = nil, 0 -- os olhos são da cabeça dele, não da tela
	local function sheets(name) local n = 0 for _, d in ipairs(shell and shell:GetDescendants() or {}) do if d.Name == name and d.Visible then n += 1 end end return n end
	for _, d in ipairs(gui:GetDescendants()) do if d:IsA("ImageLabel") then shown += 1 end end
	SIM.frames(60) -- 1,85 s: olhos azuis
	shell = char.Head:FindFirstChild("OlharFolha", true)
	local calm = shell and shell:FindFirstChild("OlharAcesos", true)
	local blue = calm and calm.ImageContent
	check(shell ~= nil and shell:IsDescendantOf(char.Head) and sheets("OlharAcesos") > 3 and blue ~= nil and shown == 0, "os olhos estão desenhados na cabeça dele, e não há imagem nenhuma na tela", shown)
	local shut = 1e9
	for _ = 1, 36 do SIM.frames(1) shut = math.min(shut, calm.Size.Y.Offset) end -- 2,45 s
	check(shut < calm.Size.X.Offset * 0.1 and calm.Size.Y.Offset > calm.Size.X.Offset * 0.9 and calm.ImageContent ~= blue, "eles piscam fechados e abrem com outro desenho, o vermelho", shut)
	SIM.frames(74) -- 3,7 s: o casulo
	check(char.Head:FindFirstChild("OlharFolha", true) == nil and char.Head:FindFirstChild("LuzDoRosto", true) == nil, "quando a fera nasce, o rosto desenhado sai da cabeça")
	check(form() ~= nil and attr("QuatroCaudas") ~= true and form().Glow.Transparency == 1, "a fera nasce dentro do casulo, com o rosto apagado")
	local function long(i) return (form()["Cauda" .. i].Position - form().Tronco.Position).Magnitude end
	SIM.frames(70)
	local small = 0
	for i = 1, 4 do small = math.max(small, long(i)) end
	local function mouth() -- em graus: quanto o queixo está aberto
		local a, b = form().Cabeca.CFrame.LookVector, form().Queixo.CFrame.LookVector
		return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
	end
	SIM.frames(75) -- 6,1 s
	check(form().Glow.Transparency == 1, "a cabeça ainda está baixa e apagada")
	SIM.frames(38) -- 6,75 s
	check(form().Glow.Transparency == 0 and form().Goela.Transparency == 1 and mouth() < 2, "no close, primeiro só os dois olhos: a boca está fechada e no escuro", mouth())
	SIM.frames(27) -- 7,2 s
	local growl = mouth()
	check(form().Goela.Transparency == 0 and growl > 8, "depois a boca aparece e se abre na frente da câmera", growl)
	SIM.frames(25) -- 7,6 s: o rugido
	check(mouth() > growl + 6, "e no rugido ela abre inteira", mouth())
	check(form().Glow.Transparency == 0 and attr("QuatroCaudas") ~= true and root.Anchored, "no rugido o rosto está aceso, e ele ainda não anda")
	SIM.frames(four.Charge * 60 // 1 - 455 - 110)
end
SIM.frames(110)
check(attr("QuatroCaudas") == true and not root.Anchored and math.abs(left("QuatroCaudasUntil") - four.Duration) < 1.5, "a forma começa, solta o corpo e dura 90 segundos", left("QuatroCaudasUntil"))
SIM.frames(30)
frames(5)
check(form() ~= nil and Caudas.worn(char), "a fera aparece")
root.AssemblyLinearVelocity = V(0, 0, 0) -- o simulador não freia: sobrou o empurrão de um chefe de antes da forma
frames(40)
do
	local still = 0
	for _, g in ipairs(p.PlayerGui:GetChildren()) do if g:IsA("ScreenGui") and g.Enabled then still += 1 end end
	check(not char:FindFirstChild("CenaProtegida") and not p.PlayerGui:FindFirstChild("CenaQuatroCaudas") and not game:GetService("Lighting"):FindFirstChild("CenaQuatroCaudas") and not require(RS.Modules.CameraCine).Active and still == 1, "acabou a cena: a tela, a cor, a câmera e o escudo voltam ao normal", still)
	local aura, lit = form():FindFirstChild("Aura"), 0
	for _, d in ipairs(if aura then aura:GetDescendants() else {}) do if d:IsA("ParticleEmitter") and d.Enabled then lit += 1 end end
	check(lit == 5, "a aura vermelha do pacote está acesa em volta dela", lit)
end
do
	local names = {}
	for _, n in ipairs({ "Tronco", "Quadril", "BracoD", "AnteD", "MaoD", "BracoE", "AnteE", "MaoE", "PernaD", "CanelaD", "PeD", "PernaE", "CanelaE", "PeE", "Cabeca", "Queixo", "Glow", "Goela", "Cauda1", "Cauda4" }) do if count(n) ~= 1 then table.insert(names, n) end end
	local gomos = 0
	for i = 1, 36 do gomos += count("Gomo" .. i) end
	check(#names == 0 and gomos == 144, "corpo com cotovelos, joelhos, patas, cintura e queixo, e quatro caudas de 36 fatias", table.concat(names, ",") .. " " .. gomos)
	check(form().Glow.Material == Enum.Material.Neon and form().Tronco.Material == Enum.Material.SmoothPlastic, "só os olhos e a boca acendem")
	local fixed = true
	for _, d in ipairs(form():GetChildren()) do if d:IsA("BasePart") then fixed = fixed and d.Anchored and not d.CanCollide and not d.CanQuery and not d.CanTouch end end
	check(fixed, "nenhuma peça bate, segura golpe ou entra na física")
end
check(hiddenBody() and root.Transparency == root.Transparency and char.Torso.Transparency == 0, "o corpo normal some só na tela; a transparência de verdade não muda", select(2, hiddenBody()))
do
	local feet = root.Position.Y - 3
	local function low(name) local d = form()[name] local c, z = d.CFrame, d.Size / 2 return d.Position.Y - math.abs(c.RightVector.Y) * z.X - math.abs(c.UpVector.Y) * z.Y - math.abs(c.LookVector.Y) * z.Z - feet end
	local worst = 0
	for _, n in ipairs({ "MaoD", "MaoE", "PeD", "PeE" }) do worst = math.max(worst, math.abs(low(n))) end
	check(worst < 0.4, "parada, as quatro patas estão no chão", worst)
	local h, t = root.CFrame:PointToObjectSpace(form().Cabeca.Position), root.CFrame:PointToObjectSpace(form().Tronco.Position)
	check(h.Z < -0.8 and math.abs(form().Tronco.CFrame.UpVector.Y) < 0.35, "o corpo fica deitado, com a cabeça na frente", tostring(h) .. " " .. tostring(t))
end
check(not shows(fox.Label) and not shows(toad.Label), "nesta forma a tecla G não mostra ninguém")
do -- andando: nada pula, e as patas alternam
	local jerk, last, up = 0, nil, {}
	local at = root.CFrame
	for i = 1, 150 do
		local speed = if i < 75 then 8 else 20
		at = at * CFrame.new(0, 0, -speed / 60)
		root.CFrame, root.AssemblyLinearVelocity = at, at.LookVector * speed
		frames(1, V(-14, 6, 0))
		if i > 10 then
			for _, n in ipairs({ "MaoD", "MaoE", "PeD", "PeE", "Cabeca" }) do
				local here = root.CFrame:PointToObjectSpace(form()[n].Position)
				if last and last[n] then jerk = math.max(jerk, (here - last[n]).Magnitude) end
				last = last or {}
				last[n] = here
				local u = up[n] or { 9, -9 }
				up[n] = { math.min(u[1], here.Y), math.max(u[2], here.Y) }
			end
		end
	end
	root.AssemblyLinearVelocity = V(0, 0, 0)
	local least = 9
	for _, n in ipairs({ "MaoD", "MaoE", "PeD", "PeE" }) do least = math.min(least, up[n][2] - up[n][1]) end
	do -- cotovelo e joelho: o fim de um osso é o começo do outro
		local apart = 0
		for _, side in ipairs({ "D", "E" }) do
			for _, q in ipairs({ { "Braco", 0.9, "Ante" }, { "Ante", 0.92, "Mao" }, { "Perna", 0.88, "Canela" }, { "Canela", 0.92, "Pe" } }) do
				apart = math.max(apart, (core(form()[q[1] .. side]) * V(0, -q[2], 0) - core(form()[q[3] .. side]).Position).Magnitude)
			end
		end
		check(apart < 0.08, "cotovelos, joelhos e pulsos continuam presos enquanto ela corre", apart)
	end
	check(least > 0.15, "andando e correndo, as quatro patas se levantam", least)
	check(jerk < 0.75, "sem nenhum pulo de um quadro para o outro", jerk)
end
do -- de longe e de trás
	frames(12, V(-160, 60, -200))
	check(form().Cauda1.Transparency == 0 and form().Gomo1.Transparency == 1, "de longe as caudas viram as peças inteiras, bem mais leves")
	frames(8)
	check(form().Cauda1.Transparency == 1 and form().Gomo1.Transparency == 0, "e de perto voltam a se dobrar")
	local back = root.CFrame:VectorToWorldSpace(V(0, 5, 14))
	frames(4, back)
	local fade = form().Gomo1.LocalTransparencyModifier
	frames(4, root.CFrame:VectorToWorldSpace(V(0, 5, -14)))
	check(fade > 0.3 and fade < 0.8 and form().Gomo1.LocalTransparencyModifier == 0, "vistas de trás pelo dono, as caudas deixam enxergar", fade)
end

do -- caudas lisas: cada fatia começa onde a anterior acaba, com a mesma direção e quase sem dobra seca
	local gap, bend, twist, rows = 0, 0, 0, {}
	for j = 1, 36 do rows[j] = {} end
	for _, d in ipairs(form():GetChildren()) do local j = tonumber(string.match(d.Name, "^Gomo(%d+)$")) if j then table.insert(rows[j], d) end end
	for i = 1, 4 do for j = 2, 34 do
		local a, b = rows[j - 1][i], rows[j][i]
		local function edge(part, way) -- a ponta da fatia, sem contar as mechas que passam dela
			local long = part.Size.Z / SeaMesh.pieces("QuatroCaudas")[part.Name].size.Z
			local _, center = core(part)
			return part.CFrame * CFrame.new(0, 0, (way / 2 - center.Position.Z) * long)
		end
		local x, y = edge(a, -1), edge(b, 1)
		gap, bend = math.max(gap, (x.Position - y.Position).Magnitude), math.max(bend, math.deg(math.acos(math.clamp(x.LookVector:Dot(y.LookVector), -1, 1))))
		twist = math.max(twist, math.deg(math.acos(math.clamp(x.RightVector:Dot(y.RightVector), -1, 1))))
	end end
	check(gap < 0.03 and bend < 12 and twist < 12, "as fatias das caudas se encaixam sem degrau e sem torcer", string.format("%.3f studs, %.1f e %.1f graus", gap, bend, twist))
end

print("GOLPES")
local rests = {}
for i, a in ipairs(kit) do rests[i] = a.Cooldown a.Cooldown = 1 end
for _, a in ipairs(kit) do
	if a.Slot ~= "F" and a.Slot ~= "C" then
		local seen, n = cast(a, if a.Slot == "Z" then 28 else 22)
		check(seen and n > 0, a.Slot .. " " .. a.Name .. ": sai e acerta", n)
		p:SetAttribute("Stamina", 100)
	end
end
check(attr("QuatroCaudas") == true, "a forma continua ligada")
check((cast(PowerConfig.slot("Vendaval", "Z", false), 6)) == false and (cast(PowerConfig.SunKits.Vendaval[1], 20)) == false, "os Z normal e do Modo Rikudou dão lugar ao dela")

SIM.run(4)
frames(2)
check(workspace:FindFirstChild("CaudaSolta", true) == nil and workspace:FindFirstChild("FeraGolpe", true) == nil, "as caudas, as mãos e os cacos dos golpes somem depois")

print("BIJUDAMA")
do
	local a = kit[3]
	p:SetAttribute("Stamina", 100)
	stand(60) care() SIM.run(2) stand(60) care()
	local snout = Bijudama.Snouts[char]
	check(snout ~= nil, "a boca dela está pronta para a esfera")
	local n, m = hits(), #SIM.messages(p, "PowerEffect")
	require(RS.Modules.CargaClient).press(a.Id)
	local seen, big = 1e9, 0
	local first, tips
	for i = 1, 240 do
		frames(1)
		local ball = form().Parent:FindFirstChild("SphereCore", true)
		if ball and i > 30 then
			first = first or ball.Size.X
			big = math.max(big, ball.Size.X)
			local mouth = snout.mouth()
			seen = math.min(seen, math.abs((ball.Position - mouth).Magnitude - ball.Size.X / 2))
			if i == 240 then -- as pontas das caudas chegam perto da casca
				tips = 0
				local last = {}
				for _, d in ipairs(form():GetChildren()) do if d.Name == "Gomo36" then table.insert(last, d) end end
				for q = 1, #last do tips = math.max(tips, (last[q].Position - ball.Position).Magnitude - ball.Size.X / 2) end
			end
		end
	end
	check(p:GetAttribute("ChargeId") == a.Id, "segurar a tecla C carrega a Bijudama", p:GetAttribute("ChargeId"))
	check(first ~= nil and seen < 3, "a esfera se junta na frente da boca", seen)
	check(first ~= nil and big > first * 2, "e cresce enquanto a tecla é segurada", tostring(first) .. " -> " .. big)
	check(tips ~= nil and tips < 2.5, "as quatro caudas se juntam em volta dela", tips)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + EAST)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position - EAST * 16 + V(0, 4, 0), root.Position + EAST * 40)
	require(RS.Modules.CargaClient).release(a.Id)
	SIM.run(2.5)
	local shot = false
	for k, x in ipairs(SIM.messages(p, "PowerEffect")) do if k > m and x[3] == a.Id and x[6] == "tiro" then shot = true end end
	check(shot, "ao soltar, ela dispara")
	check(hits() - n == 1, "e o dano é do servidor, uma vez só em quem ela acerta", hits() - n)
	SIM.run(8)
	frames(2)
	check(Caudas.worn(char) and form().Parent:FindFirstChild("SphereCore", true) == nil, "a esfera some e a fera continua")
end
for i, a in ipairs(kit) do a.Cooldown = rests[i] end

print("VOLTAR")
stand(300)
p:SetAttribute("Stamina", 100)
SIM.run(6)
fire("TechniqueRequest", sun.Id, EAST)
SIM.frames(10)
check(attr("QuatroCaudas") ~= true and form() == nil, "ligar o Modo Rikudou desfaz a fera na hora")
check(not (hiddenBody()) and char.Torso.LocalTransparencyModifier == 0, "e o corpo normal volta")
SIM.run(four.Cooldown + 4)
p:SetAttribute("Stamina", 100)
fire("TechniqueRequest", four.Id, EAST)
SIM.run(four.Charge + 1)
check(attr("QuatroCaudas") == true and form() ~= nil, "passada a recarga, ela volta")
char.Humanoid.Health = 0
SIM.run(1)
check(attr("QuatroCaudas") ~= true and form() == nil and Bijudama.Snouts[char] == nil, "cair desfaz a forma e não deixa nada para trás")
print(string.format("RESULTADO QUATRO CAUDAS: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for i = 1, math.min(5, #SIM.errors) do print(SIM.errors[i]) end
