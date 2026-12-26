-- Testes do que deixa o jogo leve na placa de vídeo: folhas de longe, inimigos distantes, sombras, nível automático e o medidor (F8).
-- Servidor REAL e cliente REAL no simulador. Uso: python3 tools/run_sim.py <luau> tools/sim_leve.luau
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then ok += 1 else bad += 1 end
	print((cond and "  OK    " or "  FALHA ") .. name .. (info ~= nil and ("  (" .. tostring(info) .. ")") or ""))
end
local V = Vector3.new
local WANT = { SceneryLod = true, FoliageClient = true, EnemyLod = true, Horizonte = true, Medidor = true }
for _, s in ipairs(GAME.server) do SIM.runScript(s) end
SIM.run(3)
local p = SIM.addPlayer("Jogador", 1)
SIM.run(1)
p.CharacterAdded:Fire(p.Character)
SIM.setupClient(p, 1600, 900)
for _, s in ipairs(GAME.client) do if WANT[s.Name] then SIM.runScript(s) end end
local cam = workspace.CurrentCamera
local function look(at) cam.CFrame = CFrame.new(at) end
local function wait_(n) for _ = 1, n do SIM.frames(15) end end
local vila = workspace.Islands.Vila
local eye = vila.Ground.Position + V(0, 30, 0)
look(eye)
wait_(50)

print("FOLHAS")
local function census(limit)
	local wrong, near, far, both = 0, 0, 0, 0
	for _, d in ipairs(vila:GetDescendants()) do
		if d:IsA("BasePart") and (d:GetAttribute("Molde") or d.Name == "LongeMesh") then
			local gap = (d.Position - cam.CFrame.Position).Magnitude
			local low = d.Name == "LongeMesh"
			if low then far += 1 else near += 1 end
			if (low and gap < limit - 30) or (not low and gap > limit + 60) then wrong += 1 end
			local mates = 0
			for _, c in ipairs(d.Parent:GetChildren()) do if c ~= d and c:IsA("BasePart") and (c.Position - d.Position).Magnitude < 0.5 and (c.Name == "LongeMesh") ~= low and (c.Name == "LongeMesh" or c:GetAttribute("Molde")) then mates += 1 end end
			both += mates
		end
	end
	return wrong, near, far, both
end
local wrong, near, far, both = census(210)
check(near > 20 and far > 100, "perto: folha inteira; longe: a versão leve", near .. " / " .. far)
check(wrong == 0, "cada uma na distância certa", wrong)
check(both == 0, "nunca as duas ao mesmo tempo", both)
local tree
for _, d in ipairs(vila:GetDescendants()) do if d.Name == "LongeMesh" and d.Parent.Name == "Tree" then tree = d.Parent break end end
local low = {}
for _, c in ipairs(tree:GetChildren()) do if c.Name == "LongeMesh" then low[c] = c.CFrame.Position end end
look(tree:FindFirstChild("LongeMesh").Position + V(20, 10, 20))
wait_(12)
local leaf, trunk = tree:FindFirstChild("LeafMesh"), tree:FindFirstChild("TrunkMesh")
check(leaf and trunk and not tree:FindFirstChild("LongeMesh"), "chegou perto: a folha e o tronco inteiros voltam")
local shift = 0
for c, at in pairs(low) do
	local best = 1e9
	for _, o in ipairs({ leaf, trunk }) do best = math.min(best, (o.Position - at).Magnitude) end
	shift = math.max(shift, best)
end
check(shift < 3, "a de longe fica no mesmo lugar da de perto", shift)
wrong, near, far, both = census(210)
check(wrong == 0 and both == 0, "depois de andar, continua tudo certo", wrong .. " / " .. both)
tree:Destroy()
wait_(3)
check(leaf.Parent == nil and not workspace:FindFirstChild("LongeMesh"), "árvore destruída leva as duas junto")

print("INIMIGOS")
local shown, gone, boss = 0, 0, true
for _, m in ipairs(workspace.Enemies:GetChildren()) do
	local root = m:FindFirstChild("HumanoidRootPart")
	local body = m:FindFirstChild("UpperTorso")
	if root and body then
		local gap = (root.Position - cam.CFrame.Position).Magnitude
		local off = (body.LocalTransparencyModifier or 0) == 1
		if m:GetAttribute("IsBoss") then boss = boss and not off
		elseif gap > 600 and off then gone += 1
		elseif gap < 500 and not off then shown += 1
		elseif gap > 600 or gap < 500 then bad += 1 print("  FALHA  inimigo a " .. gap, off) end
	end
end
check(gone > 50 and shown > 0 and boss, "inimigo comum só é desenhado até uns 520 studs; chefe sempre", shown .. " na tela, " .. gone .. " fora")
local far1
for _, m in ipairs(workspace.Enemies:GetChildren()) do if m:FindFirstChild("UpperTorso") and (m.UpperTorso.LocalTransparencyModifier or 0) == 1 then far1 = m break end end
local gui = far1:FindFirstChild("HealthGui")
check(gui.Enabled == false and far1.HumanoidRootPart.Anchored, "longe de todos: dorme, sem placa de nome")
SIM.teleport(p, far1.HumanoidRootPart.Position + V(12, 3, 0))
look(far1.HumanoidRootPart.Position + V(16, 8, 0))
SIM.run(1.5)
wait_(6)
check((far1.UpperTorso.LocalTransparencyModifier or 0) == 0 and gui.Enabled and not far1.HumanoidRootPart.Anchored, "alguém chegou: aparece, acorda e a placa volta")

print("HORIZONTE")
local function city()
	local small, big, on, close = 0, 0, 0, 0
	for _, d in ipairs(workspace.Maps:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and not d:FindFirstAncestor("Props") then
			local off = (d.LocalTransparencyModifier or 0) == 1
			local gap = (d.Position - cam.CFrame.Position).Magnitude
			if off then small += 1 else on += 1 end
			if off and math.min(d.Size.X, d.Size.Y, d.Size.Z) > 9 then big += 1 end
			if off and gap < 280 then close += 1 end
		end
	end
	return small, on, big, close
end
look(eye)
wait_(20)
local hiddenFar, onFar, bigFar = city()
check(hiddenFar > 2500 and onFar > 100 and bigFar == 0, "cidade longe: some o miúdo, ficam as paredes", hiddenFar .. " fora, " .. onFar .. " na tela")
local gate = workspace.Maps:GetChildren()[1]:GetAttribute("Center")
look(gate + V(0, 20, 0))
wait_(20)
local hiddenNear, onNear, _, close = city()
check(close == 0 and onNear > onFar * 2, "chegando na cidade, tudo volta", hiddenNear .. " fora, " .. onNear .. " na tela")

print("SOMBRAS")
local Sombra = require(game:GetService("ServerScriptService").World.Sombra)
local extra, kept = 0, 0
for _, root in ipairs({ workspace.Islands, workspace.Maps, workspace.Sea }) do
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") and d.CastShadow == true and d.Name ~= "LeafMesh" and d.Name ~= "TrunkMesh" then if Sombra.keeps(d) then kept += 1 else extra += 1 end end
	end
end
check(kept > 5000 and extra < 60, "casas, muros e copas têm sombra; friso, janela e vareta não", kept .. " / " .. extra)

print("NÍVEL AUTOMÁTICO E MEDIDOR")
local Graphics = require(game:GetService("ReplicatedStorage").Modules.Graphics)
Graphics.start()
local first = Graphics.name()
SIM.frames(60 * 20)
check(Graphics.name() == first, "nos primeiros segundos (mapa chegando) o nível não muda", first)
local uis = game:GetService("UserInputService")
local function key() uis.InputBegan:Fire({ KeyCode = Enum.KeyCode.F8, UserInputType = Enum.UserInputType.Keyboard }, false) end
key()
SIM.frames(60)
local hud = p.PlayerGui:FindFirstChild("MedidorHUD")
check(hud ~= nil and string.find(hud:FindFirstChild("Numeros", true).Text, "FPS") ~= nil, "F8 mostra o medidor", hud and hud:FindFirstChild("Numeros", true).Text:gsub("\n", " | "))
key()
SIM.frames(5)
check(p.PlayerGui:FindFirstChild("MedidorHUD") == nil, "F8 de novo esconde")
print(string.format("RESULTADO LEVE: %d OK, %d FALHAS, %d erros de script", ok, bad, SIM.errors and #SIM.errors or 0))
