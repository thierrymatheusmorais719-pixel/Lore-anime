-- Testes da CHEGADA e dos GOLPES PRÓPRIOS do Vigia da Tempestade: servidor REAL e cliente REAL no simulador.
-- Chegada: ele cresce, a câmera chega no rosto, os olhos acendem em vermelho e voltam a ser pretos antes do primeiro golpe.
-- Golpes (GameConfig.VigiaArsenal): só com ele em campo, dano no servidor, recarga, área, poses e nada sobrando na tela.
local ok, bad = 0, 0
local legsFirst, cocoonSeen = false, false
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
stand(100)

if not p.Character:FindFirstChild("Head") then
	local head = Instance.new("Part")
	head.Name, head.Size = "Head", V(1.2, 1.2, 1.2)
	head.Parent = p.Character
	local drawn = Instance.new("Decal")
	drawn.Name = "face"
	drawn.Transparency = 0
	drawn.Parent = head
end
print("OLHOS (tecla Y)")
local Olhar = require(M.OlharTempestade)
do
	check(bar() == 2 and drawings.OlharTempestade ~= nil and drawings.GuardiaoImperfeito ~= nil, "os olhos (tecla Y) e o guardião imperfeito (tecla G) têm botão próprio na barra", bar())
	stand(60)
	local here = p.Character.HumanoidRootPart.Position
	table.insert(SIM.groundPlanes, { y = here.Y - 3, center = here, radius = 40 }) -- um chão para o sangue cair
	local before0, life = #SIM.messages(p, "PowerEffect"), p.Character.Humanoid.Health
	fire("TechniqueRequest", C, EAST)
	SIM.frames(4)
	check((p:GetAttribute("VigiaUntil") or 0) == 0 and sent(before0, C) == 0, "sem os olhos o gigante não vem e nada é gasto")
	p.Character.Head.CFrame = p.Character.HumanoidRootPart.CFrame * CFrame.new(0, 1.5, 0) -- o simulador não move a cabeça posta à mão
	for n = 1, 3 do
		fire("TechniqueRequest", "OlharTempestade", EAST)
		SIM.frames(12)
		local gui = p.PlayerGui:FindFirstChild("OlharTempestade")
		local star = gui and gui.OlhoD.Iris:FindFirstChild("Iris3")
		local was, turned = star and star:GetAttribute("Fase"), star and star.Rotation
		SIM.frames(30)
		check(star ~= nil and was == n - 1 and star:GetAttribute("Fase") == n and star.Rotation ~= turned and Olhar.stage(p.Character) == n, "gota " .. n .. ": nasce na tela girando e fica no rosto", tostring(was) .. " / " .. Olhar.stage(p.Character))
		check(not p.Character.HumanoidRootPart.Anchored and not Cine.Active, "ganhar a gota não prende o jogador")
		SIM.frames(60)
		check(p.PlayerGui:FindFirstChild("OlharTempestade") == nil, "os olhos saem da tela")
	end
	if not p.Character.Head:FindFirstChildOfClass("SpecialMesh") then -- a cabeça R6 de verdade tem esta malha
		local m = Instance.new("SpecialMesh")
		m.MeshType, m.Scale, m.Parent = Enum.MeshType.Head, Vector3.new(1.25, 1.25, 1.25), p.Character.Head
		Olhar.unmask(p.Character)
		Olhar.mask(p.Character, false, 3)
	end
	fire("TechniqueRequest", "OlharTempestade", EAST)
	local seen, gone, plate, drops, stains, cine = {}, nil, false, 0, 0, false
	for i = 1, 11 * 60 do
		SIM.frames(1)
		local t = i / 60
		local gui = p.PlayerGui:FindFirstChild("OlharTempestade")
		if gui and not seen.gui then seen.gui = t elseif seen.gui and not gui and not gone then gone = t end
		if Olhar.masked(p.Character) then
			local head = p.Character.Head
			plate = plate or (head.face.Transparency == 1 and head:FindFirstChild("OlharFolha") ~= nil and not p.Character:FindFirstChild("OlharRosto", true))
			local awake, wet = Olhar.look(p.Character)
			if awake and not seen.lit and t > 1 then seen.lit, seen.phase = t, Olhar.stage(p.Character) end
			if seen.lit and not seen.evolve and Olhar.stage(p.Character) == 4 then seen.evolve, seen.star = t, head:FindFirstChild("OlharIrisD", true).ImageContent.Object.writes end
			if wet > 0.95 and not seen.blood then seen.blood = t end
		end
		local orb = gui and gui:FindFirstChild("OlhoD")
		if orb and orb.Visible and not seen.lines then seen.lines = t end
		local first = gui and gui:FindFirstChild("OlhoE")
		if first and first.Visible and first:FindFirstChild("Iris").Visible and not seen.first then seen.first = t end
		if orb and orb.Visible and orb:FindFirstChild("Iris").Visible and not seen.open then seen.open = t end
		if t < Olhar.Time and Cine.Active then cine = true end
		if workspace:FindFirstChild("OlharGota", true) then drops += 1 end
	end
	for _, d in ipairs(workspace:GetDescendants()) do if d.Name == "OlharMancha" then stains += 1 end end
	check(p:GetAttribute("Olho") == true and cine and seen.gui and gone and gone < Olhar.Time + 0.3, "a cena toca na tela de quem usou e termina sozinha", tostring(seen.gui) .. " / " .. tostring(gone))
	check(seen.lines and seen.open and math.abs(seen.lines - Olhar.Lines) < 0.06 and seen.first and math.abs(seen.first - Olhar.Open) < 0.06 and math.abs(seen.open - Olhar.Open - Olhar.Second) < 0.06, "os traços se desenham, abre um olho e logo depois o outro", tostring(seen.lines) .. " / " .. tostring(seen.first) .. " / " .. tostring(seen.open))
	check(plate and seen.lit and math.abs(seen.lit - Olhar.Open) < 0.06 and seen.blood and seen.blood > seen.lit, "o rosto acende junto com os da tela e depois o sangue desce", tostring(seen.lit) .. " / " .. tostring(seen.blood))
	check(seen.phase == 3 and seen.evolve and math.abs(seen.evolve - Olhar.Evolve) < 0.06, "abre com três gotas, que viram a estrela", tostring(seen.phase) .. " / " .. tostring(seen.evolve))
	check(p.Character.Head:FindFirstChild("OlharIrisD", true).ImageContent.Object.writes > (seen.star or 1e9) + 60, "o desenho fica colado na cabeca e a estrela gira sem parar")
	check(drops > 0 and stains > 0 and stains <= 12, "o sangue pinga e mancha o chão, com limite", drops .. " / " .. stains)
	do -- na última fase os olhos brilham; a luz sai do lugar dos olhos, e a boca fechada está no rosto
		local head = p.Character.Head
		local halo, sun = head.OlharFolha:FindFirstChild("OlharHaloD", true), head:FindFirstChild("OlharLuzE")
		check(halo and halo.Visible and halo.ImageTransparency < 0.45 and sun and sun.Luz.Enabled and sun.Position.X > 0 and sun.Position.Z < -0.4 and #head:GetChildren() < 20, "os olhos brilham no rosto")
		local px = Olhar.image("Acesos").Object
		local function alpha(x, y) return bit32.rshift(buffer.readu32(px.pixels, (math.floor((0.92 - y) / 2 * px.Size.Y) * px.Size.X + math.floor((x + 1) / 2 * px.Size.X)) * 4), 24) end
		check(alpha(0, -0.54) > 200 and alpha(0.12, -0.547) > 120 and alpha(0.3, -0.54) == 0, "e a boca fechada aparece", alpha(0, -0.54))
	end
	check(Olhar.masked(p.Character) and not Cine.Active and p.Character.HumanoidRootPart.Anchored == false, "os olhos continuam acesos no rosto e o jogador fica livre")
	check(p.Character.Humanoid.Health >= life, "ninguém o machuca durante a cena")
	SIM.frames(180)
	fire("TechniqueRequest", "OlharTempestade", EAST)
	SIM.frames(60)
	check(p:GetAttribute("Olho") == false and not Olhar.masked(p.Character) and p.Character.Head.face.Transparency == 0 and not p.Character.Head:FindFirstChild("OlharFolha") and p:GetAttribute("Gotas") == 0, "a mesma tecla apaga e o rosto volta ao normal")
	check(p.Character.Head:FindFirstChild("OlharLuzE") == nil and p.Character.Head:FindFirstChild("OlharLuzD") == nil, "e a luz dos olhos some junto")
	SIM.frames(13 * 60)
	for _ = 1, 3 do fire("TechniqueRequest", "OlharTempestade", EAST) SIM.frames(math.ceil(GameConfig.OlharFases.Every * 60) + 6) end
	fire("TechniqueRequest", "OlharTempestade", EAST)
	SIM.frames(math.ceil((Olhar.Time + 0.6) * 60))
	check(p:GetAttribute("Olho") == true, "e acende de novo")
	do -- a casca: cada canto de cada tira está rente à cabeça e mostra o pedaço certo do desenho, sem buraco entre as vizinhas
		local head = p.Character.Head
		local far, off, turned, last, gap, n = 0, 0, true, nil, 0, 0
		for _, s in ipairs(head.OlharFolha:GetChildren()) do
			local g, at = s:FindFirstChildOfClass("SurfaceGui"), s:FindFirstChildOfClass("Weld").C0
			local l = g.OlharAcesos
			turned = turned and at.LookVector.Z < 0 and l.Visible and l.ImageContent ~= nil and not g.OlharFechados.Visible
			n += 1
			for _, c in ipairs({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }) do
				local w = at * Vector3.new((0.5 - c[1]) * s.Size.X, (0.5 - c[2]) * s.Size.Y, -s.Size.Z / 2) / head.Size.Y -- o lado esquerdo de quem olha é o +X da cabeça
				local u, v = (c[1] * g.CanvasSize.X - l.Position.X.Offset) / l.Size.X.Offset, (c[2] * g.CanvasSize.Y - l.Position.Y.Offset) / l.Size.Y.Offset
				off = math.max(off, math.abs(-w.X / 1.2 + 0.5 - u), math.abs(0.5 - w.Y / 1.2 - v))
				if w.Y > -0.41 then far = math.max(far, math.abs(math.sqrt(w.X ^ 2 + w.Z ^ 2) - 0.6)) end
				if c[1] == 0 and c[2] == 0 and last and math.abs(last.Y - w.Y) < 0.01 then gap = math.max(gap, (last - w).Magnitude) end
				if c[1] == 1 and c[2] == 0 then last = w end
			end
		end
		check(n == 16 and turned and far < 0.03 and off < 0.04 and gap < 0.01, "o rosto é uma casca rente à cabeça, com cada pedaço do desenho no lugar", string.format("%d tiras, rente %.3f, desenho %.3f, vão %.3f", n, far, off, gap))
	end
	do -- skins: cabeça nova do Roblox (rosto na textura) com máscara e cabelo
		local model, head = p.Character, p.Character.Head
		local old = head:FindFirstChildOfClass("SpecialMesh")
		Olhar.unmask(model)
		local shape = old or Instance.new("SpecialMesh")
		local kind = shape.MeshType
		shape.MeshType, shape.Parent = Enum.MeshType.FileMesh, head
		local function wear(name, type, hook)
			local a, h, at = Instance.new("Accessory"), Instance.new("Part"), Instance.new("Attachment")
			a.Name, a.AccessoryType, h.Name, at.Name = name, type, "Handle", hook
			at.Parent, h.Parent, a.Parent = h, a, model
			return h
		end
		local cover, hair = wear("Mascara", Enum.AccessoryType.Face, "FaceFrontAttachment"), wear("Cabelo", Enum.AccessoryType.Hair, "HairAttachment")
		Olhar.mask(model, false)
		local new = head:FindFirstChild("OlharRosto")
		check(new ~= nil and new:FindFirstChild("OlharAcesos", true) ~= nil and new:FindFirstChild("OlharAcesos", true).Visible and new.Transparency == 0 and head.Transparency == 1, "cabeça da skin com rosto na textura: entra a cabeça com os olhos no lugar")
		check(cover.Transparency == 1 and hair.Transparency == 0, "a máscara sai da frente dos olhos e o cabelo fica")
		head.Transparency = 0
		SIM.frames(6)
		check(head.Transparency == 1, "a cabeça da skin não volta por cima")
		Olhar.unmask(model)
		check(head.Transparency == 0 and cover.Transparency == 0 and head:FindFirstChild("OlharRosto") == nil, "apagou: a skin volta inteira")
		cover.Parent:Destroy()
		hair.Parent:Destroy()
		if old then shape.MeshType = kind else shape:Destroy() end
		Olhar.mask(model, false)
	end
	table.clear(SIM.groundPlanes)
end
print("CHEGADA")
stand(100)
local pieces0 = #workspace:GetDescendants()
fire("TechniqueRequest", C, EAST)
SIM.frames(2)
local giant = workspace:FindFirstChild("Vigia", true)
local function inHand() -- as duas katanas nas mãos: o punho encosta na mão
	for _, m in ipairs({ "D", "E" }) do
		local hand = giant[m .. "Mao"]
		if giant[m .. "Raio"].Transparency > 0.6 or (giant[m .. "Cabo"].Position - hand.Position).Magnitude > 1.9 * Vigia.Scale then return false end
	end
	return true
end
local function onWing() -- guardadas: a ponta de cada asa é o cabo, sem lâmina à mostra
	for _, m in ipairs({ "D", "E" }) do
		local hilt, wing = giant[m .. "Cabo"].Position, giant[m .. "AsaAlta"]
		local at = wing.CFrame:PointToObjectSpace(hilt) / Vigia.Scale
		if giant[m .. "Raio"].Transparency < 0.99 or giant[m .. "Nucleo"].Transparency < 0.99 or giant[m .. "Cabo"].Transparency > 0.1 or at.Y < 3.6 or at.Y > 5.2 or math.abs(at.X) > 2.6 or (hilt - giant[m .. "Mao"].Position).Magnitude < 3 * Vigia.Scale then return false end
	end
	return true
end
local cam = workspace.CurrentCamera
local small, big, redAt, blackAt, near, front, cine, sized = math.huge, 0, nil, nil, math.huge, -1, false, true
local before = #SIM.messages(p, "DamageIndicator")
local first
local ghost, ghostGone, dusk, duskGone = nil, nil, nil, nil
local safe, bare, lit = true, true, false
local life0 = p.Character.Humanoid.Health
for i = 1, math.ceil((rule.Arrive + 0.2) * 60) do
	SIM.frames(1)
	local t = i / 60
	local face, size = Vigia.face(p.Character)
	local vulto, dim = giant:FindFirstChild("VigiaVulto"), game:GetService("Lighting"):FindFirstChild("VigiaCrepusculo")
	if vulto and not ghost then ghost = t elseif ghost and not vulto and not ghostGone then ghostGone = t end
	if dim and not dusk then dusk = t elseif dusk and not dim and not duskGone then duskGone = t end
	if giant.DGarra.Transparency < 0.5 and giant.Cabeca.Transparency > 0.99 then legsFirst = true end
	cocoonSeen = cocoonSeen or workspace:FindFirstChild("Casulo", true) ~= nil
	if t < rule.Birth and giant.Tronco.Transparency < 1 then safe = false end -- o gigante só aparece depois das costelas
	if t > rule.Birth + 1.6 and t < rule.Birth + 2.5 and not onWing() then bare = false end
	if t > rule.Arrive - 0.4 and inHand() then lit = true end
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
check(safe, "o gigante só nasce depois das costelas")
check(ghost and ghost >= rule.Birth - 0.05 and ghostGone and redAt and ghostGone < rule.Arrive, "ele se forma como vulto de luz roxa e recupera as cores", tostring(ghost) .. " / " .. tostring(ghostGone))
check(dusk and duskGone and duskGone < rule.Arrive, "o mundo escurece em violeta e volta ao normal antes do golpe", tostring(duskGone))
check(bare and lit, "nasce com as katanas nas asas e pega as duas para o primeiro corte")
check(small < big * 0.8, "ele cresce até o tamanho inteiro", small .. " -> " .. big)
check(legsFirst, "ele se forma de baixo para cima: as pernas aparecem antes da cabeça")
check(cocoonSeen and workspace:FindFirstChild("Casulo", true) == nil, "o casulo de luz aparece em volta dele e some depois")
check(math.abs(big - require(M.SeaMesh).pieces("Vigia").Cabeca.size.Y * 0.86 * Vigia.Scale) < 0.01, "termina no tamanho certo", big)
check(cine and near < 4 and front > 0.98, "a câmera chega no rosto dele com os olhos acesos", near .. " / " .. front)
check(redAt and blackAt and redAt < blackAt and blackAt < rule.Arrive, "os olhos acendem em vermelho e voltam a ser pretos antes do golpe", tostring(redAt) .. " / " .. tostring(blackAt))
check(giant.Olhos.Transparency < 0.01 and giant.Glow.Transparency == 1, "depois disso só sobra o olho preto com o ponto vermelho")
check(first ~= nil and math.abs(first - rule.Arrive) < 0.2, "o primeiro corte acerta no fim da chegada", first)
SIM.frames(120)
check(not Cine.Active and p.Character.HumanoidRootPart.Anchored == false, "a câmera e o jogador ficam livres de novo")
check(bar() == 7, "a barra mostra os seis golpes do gigante e, na tecla 7, as espadas", bar())

print("ESPADAS (tecla 7)")
do -- a espada dele: malha na mão e na bainha, e volta sozinha
	local Espada = require(RS.Modules.Espada)
	local doll = SIM.makeR15(1)
	doll.Parent = workspace
	Espada.build(doll, Color3.new(1, 1, 1), Color3.new(1, 1, 1), true)
	local blade = doll:FindFirstChild("Katana")
	local names = {}
	for _, d in ipairs(blade and blade:GetChildren() or {}) do names[d.Name] = d end
	check(names.SabreLamina and names.SabreCabo and names.SabreBainha and not names.Lamina, "espada: a malha entra no lugar das peças")
	if names.SabreLamina then
		check(names.SabreLamina.Transparency == 1, "espada: guardada, a lâmina não aparece")
		Espada.swing(doll, 0.3)
		SIM.frames(3)
		check(names.SabreLamina.Transparency == 0, "espada: no corte a lâmina vai para a mão")
		SIM.frames(240)
		check(names.SabreLamina.Transparency == 1, "espada: depois volta para a bainha")
	end
	Espada.drop(doll)
	doll:Destroy()
end
local S7 = GameConfig.VigiaLaminas
check(S7.Key == Enum.KeyCode.Seven and drawings[S7.Id] ~= nil, "tecla 7, com desenho próprio na barra")
check(p:GetAttribute("VigiaLaminas") == false and onWing(), "depois da chegada as katanas voltam para as pontas das asas")
do -- defesa: com as espadas na mão, segurar a guarda cruza as lâminas; soltar volta à postura
	fire("TechniqueRequest", S7.Id, EAST)
	SIM.frames(150)
	local function up() return giant.DRaio.CFrame.LookVector.Y end
	local function flat() return giant.ERaio.CFrame.LookVector.Y end
	local rest = flat()
	p:SetAttribute("Blocking", true)
	SIM.frames(45)
	local held, across = up(), flat()
	p:SetAttribute("Blocking", nil)
	SIM.frames(60)
	check(rest > 0.5 and held > 0.85 and math.abs(across) < 0.3 and flat() > 0.5, "na defesa uma espada fica em pé e a outra atravessada; ao soltar, ele volta à postura", string.format("%.2f / %.2f / %.2f / %.2f", rest, held, across, flat()))
	local low, high = 1, -1 -- esperando, as lâminas balançam
	for _ = 1, 170 do SIM.frames(1) low, high = math.min(low, up()), math.max(high, up()) end
	check(high - low > 0.4, "parado, as lâminas balançam devagar como no vídeo", string.format("%.2f a %.2f", low, high))
	-- a base de lado: um pé bem à frente do outro, quadril girado
	local rot = giant.Tronco.CFrame:PointToObjectSpace(giant.EGarra.Position) - giant.Tronco.CFrame:PointToObjectSpace(giant.DGarra.Position)
	local face = CFrame.lookAt(Vector3.zero, EAST)
	local apart = face:VectorToObjectSpace(giant.EGarra.Position - giant.DGarra.Position) / Vigia.Scale
	check(apart.Z < -1.8 and apart.X < -2.8, "parado, fica de lado: a perna esquerda à frente e a direita atrás", tostring(apart))
	check(rot.Magnitude > 3 * Vigia.Scale, "os pés ficam longe um do outro")
	fire("TechniqueRequest", S7.Id, EAST)
	SIM.frames(150)
end
local function click(d) -- um clique a `d` studs do chefe: devolve o que foi mandado para a tela e quantos golpes acertaram
	stand(d)
	SIM.frames(90)
	stand(d)
	local n, m = #SIM.messages(p, "DamageIndicator"), #SIM.messages(p, "PowerEffect")
	fire("AttackRequest", BOSS)
	SIM.frames(70)
	local step
	for i, x in ipairs(SIM.messages(p, "PowerEffect")) do if i > m and x[3] == "VigiaSlash" then step = x[6] end end
	return step, hits(n)
end
local near7, far7 = 82, rule.Fist.Reach + 16 -- o segundo ponto só a espada alcança
local s1, h1 = click(near7)
check(s1 and s1 < 0 and h1 == 1, "de mãos vazias o clique é soco e acerta", tostring(s1) .. " / " .. h1)
local s2, h2 = click(far7)
check(s2 and s2 < 0 and h2 == 0, "o soco não chega onde só a espada chega", tostring(s2) .. " / " .. h2)
SIM.frames(60)
fire("TechniqueRequest", S7.Id, EAST)
fire("TechniqueRequest", S7.Id, EAST)
SIM.frames(50)
check(p:GetAttribute("VigiaLaminas") == true, "7: pega as espadas (o pedido repetido não guarda de novo)")
check(inHand() and giant.ERaio.Size.Z > 5 * Vigia.Scale, "as duas katanas saem inteiras das asas para as mãos", giant.ERaio.Size.Z / Vigia.Scale)
local s3, h3 = click(far7)
check(s3 and s3 > 0 and h3 == 1, "com as espadas o clique é corte e alcança mais longe", tostring(s3) .. " / " .. h3)
SIM.frames(60)
fire("TechniqueRequest", S7.Id, EAST)
SIM.frames(70)
check(p:GetAttribute("VigiaLaminas") == false and onWing(), "7 de novo: devolve as katanas às asas")
SIM.frames(60)

print("GOLPES")
local WHERE = { CruzTormenta = 78, PisadaTrovao = 38, VendavalAsas = 100, LancaRelampago = 186, MergulhoAlado = 145, JuizoTempestade = 110 }
local AWAY = { CruzTormenta = 131, PisadaTrovao = 79, VendavalAsas = 154, LancaRelampago = 260, MergulhoAlado = 91, JuizoTempestade = 33 }
for _, a in ipairs(GameConfig.VigiaArsenal) do
	stand(WHERE[a.Id])
	SIM.frames(50)
	stand(WHERE[a.Id])
	local n, m = #SIM.messages(p, "DamageIndicator"), #SIM.messages(p, "PowerEffect")
	fire("TechniqueRequest", a.Id, EAST)
	fire("TechniqueRequest", a.Id, EAST)
	local early, lift, pose, blades = 0, 0, false, false
	local base = giant.Tronco.Position.Y
	for i = 1, math.ceil((a.Charge + 1.2) * 60) do
		SIM.frames(1)
		if i < (a.Charge - 0.1) * 60 then early = hits(n) end
		lift = math.max(lift, giant.Tronco.Position.Y - base)
		blades = blades or inHand()
	end
	check(sent(m, a.Id) == 1 and early == 0 and hits(n) == 1, a.Name .. ": carrega e acerta uma vez (o pedido repetido é recusado)", sent(m, a.Id) .. " / " .. early .. " / " .. hits(n))
	check((p:GetAttribute(a.Id .. "ReadyAt") or 0) > clock(), a.Name .. ": recarga no servidor")
	local steel = a.Id == "CruzTormenta" or a.Id == "MergulhoAlado" or a.Id == "JuizoTempestade"
	check(blades == steel, a.Name .. (if steel then ": acende as espadas só para o golpe" else ": sai de mãos vazias"), blades)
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
stand(100)
SIM.frames(60)
SIM.run(math.max(0, (p:GetAttribute("CruzTormentaReadyAt") or 0) - clock()) + 0.2)
stand(100)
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
fire("TechniqueRequest", S7.Id, EAST)
SIM.frames(30)
check(p:GetAttribute("VigiaLaminas") == true, "espadas na mão antes de cair")
p.Character.Humanoid.Health = 0
SIM.run(1)
SIM.frames(90)
check(workspace:FindFirstChild("Vigia", true) == nil and p:GetAttribute("VigiaLaminas") == false, "o dono cai: o gigante se desfaz e as espadas também")
print(string.format("RESULTADO VIGIA GOLPES: %d OK, %d FALHAS, %d erros de script", ok, bad, #SIM.errors))
for _, e in ipairs(SIM.errors) do print("  ERRO " .. tostring(e)) end
