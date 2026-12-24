-- Testes do buraco do meteoro: servidor REAL (Crateras) e tela REAL (CraterClient) no simulador.
local ok, bad = 0, 0
local function check(c, name, extra)
	if c then
		ok += 1
		print("  OK    " .. name)
	else
		bad += 1
		print("  FALHA " .. name .. (extra ~= nil and ("  (" .. tostring(extra) .. ")") or ""))
	end
end
local RS = game:GetService("ReplicatedStorage")
local V = Vector3.new
local GameConfig, SeaConfig = require(RS.Modules.GameConfig), require(RS.Modules.SeaConfig)
local SeaTerrain, Cratera = require(RS.Modules.SeaTerrain), require(RS.Modules.Cratera)
local p = SIM.addPlayer("Tester", 502)
SIM.setupClient(p, 1600, 900)
SIM.boxAll = true
local fx = Instance.new("Folder")
fx.Name = "LocalFx"
fx.Parent = workspace
require(RS.Modules.Vfx).start(fx)
local islands = Instance.new("Folder")
islands.Name = "Islands"
islands.Parent = workspace
local home = GameConfig.Islands[1].Center
local function part(name, size, pos, parent)
	local b = Instance.new("Part")
	b.Name, b.Size, b.CFrame, b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.Transparency, b.LocalTransparencyModifier = name, size, CFrame.new(pos), true, true, true, true, 0, 0
	b.Parent = parent or islands
	return b
end
local ground = part("Ground", V(500, 4, 500), home - V(0, 2, 0))
local dirt = part("Dirt", V(494, 16, 494), home - V(0, 12, 0))
local tree, far = part("Trunk", V(2, 9, 2), home + V(110, 4, 0)), part("Trunk", V(2, 9, 2), home + V(190, 4, 0))
-- objetos inteiros: a casa tem uma parede dentro e outra fora do alcance; a flor está em cima de uma pedra; o castelo é grande demais
local root = Instance.new("Model")
root.Name = "Vila"
root.Parent = islands
local deco = Instance.new("Folder")
deco.Name = "Decoration"
deco.Parent = root
local function model(name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = deco
	return m
end
local house = model("House")
local wallIn, wallOut = part("Wall", V(1, 12, 20), home + V(100, 6, 38), house), part("Wall", V(1, 12, 20), home + V(100, 6, 66), house)
local lamp = Instance.new("PointLight")
lamp.Enabled = true
lamp.Parent = wallOut
local stone = part("Rock", V(6, 6, 6), home + V(100, 3, -39), deco)
local flower = part("Flower", V(1, 1, 1), home + V(100, 6.5, -41.8), deco)
local lone = part("Flower", V(1, 1, 1), home + V(100, 0.5, -60), deco)
local shop = part("Balcao", V(4, 4, 4), home + V(-60, 2, 0))
Instance.new("ProximityPrompt").Parent = shop
SIM.classMethods.Part.SubtractAsync = function(self, others) -- só confere as regras e devolve outra peça
	assert(#others == 1 and others[1].Shape == Enum.PartType.Ball, "recorte sem a esfera")
	local u = Instance.new("UnionOperation")
	u.Size, u.CFrame, u.CanCollide, u.Transparency = self.Size, self.CFrame, true, 0
	return u
end
local Crateras = require(game:GetService("ServerScriptService").World.Crateras)
for _, s in ipairs(GAME.client) do
	if s.Name == "CraterClient" then
		SIM.runScript(s)
	end
end
SIM.run(1)

-- ILHA PRINCIPAL: chão recortado
local hit = home + V(100, 0, 0)
workspace.CurrentCamera.CFrame = CFrame.lookAt(hit + V(0, 40, 90), hit)
local pit = Crateras.prepare(hit + V(0, 3, 0), 60)
SIM.run(0.5)
check(pit and pit.hole > 30 and pit.depth > 8 and pit.ground.Y == home.Y, "ilha principal: o buraco é grande e fica no chão", pit and pit.hole)
check(#pit.cuts == 2 and pit.cuts[1].new.Parent == islands and pit.cuts[1].new.Transparency == 1 and not pit.cuts[1].new.CanCollide, "o chão recortado já está no mapa antes da batida, invisível e sem colisão (não pisca)", #pit.cuts)
check(ground.CanCollide and tree.CanCollide, "antes da batida nada muda")
SIM.teleport(p, hit + V(3, -6, 0))
Crateras.open(pit)
SIM.run(0.4)
check(not ground.CanCollide and ground.Transparency == 1 and not dirt.CanCollide and pit.cuts[1].new.Parent == islands, "batida: o chão com buraco entra no lugar do inteiro")
check(not tree.CanCollide and tree.LocalTransparencyModifier == 1, "a árvore perto some e deixa passar")
check(not wallIn.CanCollide and not wallOut.CanCollide and wallOut.LocalTransparencyModifier == 1, "a casa cai inteira, sem deixar meia casa de pé")
check(not lamp.Enabled, "a luz da casa que caiu se apaga")
check(flower.LocalTransparencyModifier == 1 and lone.LocalTransparencyModifier == 0, "a flor em cima da pedra cai com ela; a flor longe fica")
local arrived = part("Rock", V(3, 3, 3), hit + V(10, 1, 0), deco)
SIM.run(0.1)
check(arrived.LocalTransparencyModifier == 1, "enfeite que chega depois não aparece boiando no buraco")
check(far.CanCollide and far.LocalTransparencyModifier == 0 and shop.CanCollide and shop.LocalTransparencyModifier == 0, "o que está longe e a loja continuam inteiros")
local again = Crateras.prepare(hit + V(20, 3, 0), 60)
SIM.run(0.2)
Crateras.open(again)
check(#Crateras.Open == 1 and #again.cuts == 0, "outro meteoro no mesmo lugar não cava por cima")
SIM.teleport(p, hit + V(3, -6, 0))
SIM.run(Cratera.Life + Cratera.Close + 3)
check(ground.CanCollide and ground.Transparency == 0 and dirt.CanCollide and islands:FindFirstChildOfClass("UnionOperation") == nil, "depois o chão volta inteiro")
check(tree.CanCollide and tree.LocalTransparencyModifier == 0, "e a árvore também")
check(wallOut.CanCollide and wallOut.LocalTransparencyModifier == 0 and lamp.Enabled and arrived.LocalTransparencyModifier == 0, "a casa volta com a luz acesa")
local keep = model("Castle")
part("Muro", V(4, 30, 4), home + V(-120, 15, 0), keep)
part("Muro", V(4, 30, 4), home + V(-120, 15, 150), keep)
check(Cratera.room(home + V(-90, 0, 20), 35) < 30 and #Cratera.pick(home + V(-118, 0, 0), 30, true) == 0, "prédio grande demais fica de pé e o buraco encolhe")
check(p.Character.HumanoidRootPart.Position.Y > home.Y + 2, "quem estava no fundo sobe junto com o chão", p.Character.HumanoidRootPart.Position.Y - home.Y)
check(#Crateras.Open == 0, "o lugar fica livre de novo")
local shy = Crateras.prepare(home + V(-60, 3, 18), 60)
check(shy and shy.hole == 0, "em cima da loja: só a marca, sem buraco", shy and shy.hole)
check(Crateras.prepare(V(home.X, 0, home.Z) + V(0, 0, 9000), 60) == nil, "no mar aberto não abre nada")

-- ILHA DO MAR: terreno cavado
local isle = SeaConfig.Isles[1]
SIM.ground = function(x, z)
	return SeaTerrain.ground(isle, x - isle.Center.X, z - isle.Center.Z)
end
local land = SeaTerrain.landing(isle) * 0.45
local at = V(isle.Center.X + land.X, 0, isle.Center.Z + land.Z)
at = V(at.X, SIM.ground(at.X, at.Z), at.Z)
local before = #SIM.voxels
local bay = Crateras.prepare(at + V(0, 3, 0), 60)
check(bay and bay.terrain and bay.hole > 30, "ilha do mar: prepara o buraco no terreno", bay and bay.hole)
Crateras.open(bay)
local function surface(w, x, z) -- altura do chão num pedaço escrito
	local i, k = (x - w.min.X) // 4 + 1, (z - w.min.Z) // 4 + 1
	for j = w.layers, 1, -1 do
		local f = w.channels.SolidOccupancy[i][j][k]
		if f > 0 then
			return w.min.Y + (j - 1 + f) * 4
		end
	end
	return w.min.Y
end
local dug = SIM.voxels[#SIM.voxels]
check(#SIM.voxels == before + 1, "a batida escreve o terreno uma vez")
check(math.abs(at.Y - bay.depth - surface(dug, at.X, at.Z)) < 1.5, "o fundo está na fundura certa", at.Y - surface(dug, at.X, at.Z))
check(surface(dug, at.X, at.Z) > SeaConfig.Water, "e acima do nível do mar")
local edge = at.X + bay.hole + 4
check(surface(dug, edge, at.Z) > SIM.ground(edge, at.Z) + 0.8, "a beira do buraco fica levantada", surface(dug, edge, at.Z) - SIM.ground(edge, at.Z))
local seen = SIM.messages(p, "CraterEffect")
check(#seen >= 1, "as telas são avisadas")
SIM.run(Cratera.Life + Cratera.Close + 1)
local back = SIM.voxels[#SIM.voxels]
local worst = 0
for x = back.min.X + 2, back.max.X - 2, 4 do
	for z = back.min.Z + 2, back.max.Z - 2, 4 do
		worst = math.max(worst, math.abs(surface(back, x, z) - SIM.ground(x, z)))
	end
end
check(worst < 0.01, "o terreno volta exatamente como era", worst)
local grass = true
for _, col in ipairs(back.channels.SolidMaterial) do
	for _, row in ipairs(col) do
		for _, m in ipairs(row) do
			grass = grass and (m == Enum.Material.Grass or m == Enum.Material.Air)
		end
	end
end
check(grass, "com o mesmo material de antes")
print(string.format("RESULTADO: %d OK, %d falhas", ok, bad))
