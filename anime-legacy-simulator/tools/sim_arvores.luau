-- Testes das árvores da loja (ArvoresLoja): pasta do ServerStorage, loja, falha da loja e limpeza de scripts.
-- Os modelos daqui são de mentira (o simulador não baixa nada): o que se testa é a troca, o tamanho, o pé no chão e a colisão.
-- Uso: python3 tools/run_sim.py <luau> tools/sim_arvores.luau
local RS, SSS, Storage = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService"), game:GetService("ServerStorage")
local Tags = game:GetService("CollectionService")
local ok, bad = 0, 0
local function check(cond, name, info)
	if cond then
		ok += 1
	else
		bad += 1
	end
	print((cond and "  OK     " or "  FALHA  ") .. name .. (info ~= nil and (" -> " .. tostring(info)) or ""))
end
local V = Vector3.new
-- árvore de mentira: tronco fora do centro, copa, script, luz e uma peça invisível, tudo longe da origem
local function fake(high)
	local box, m = Instance.new("Model"), Instance.new("Model")
	m.Parent = box
	local function part(class, name, size, at, clear)
		local p = Instance.new(class)
		p.Name, p.Size, p.CFrame, p.Transparency = name, size, CFrame.new(at + V(500, 40, -90)), clear or 0
		p.CanCollide = true
		p.Parent = m
		return p
	end
	part("MeshPart", "a", V(2, high * 0.5, 2), V(3, high * 0.25, 0))
	local top = part("MeshPart", "b", V(high * 0.9, high * 0.6, high * 0.9), V(0, high * 0.7, 0))
	part("Part", "limite", V(400, 400, 400), V(0, 0, 0), 1)
	for _, class in ipairs({ "Script", "PointLight", "SurfaceAppearance" }) do
		Instance.new(class).Parent = top
	end
	return box
end
local World = SSS:FindFirstChild("World")
local Loja, Kit = require(World.ArvoresLoja), require(World.MapKit)
local GREEN, PINK, RED, BARK = Color3.fromRGB(98, 176, 78), Color3.fromRGB(244, 164, 190), Color3.fromRGB(214, 78, 48), Color3.fromRGB(98, 66, 58)
local function grove(name)
	local root = Instance.new("Folder")
	root.Name = name
	local island = Instance.new("Model")
	island.Name = "Ilha"
	island.Parent = root
	local deco = Instance.new("Folder")
	deco.Name = "Decoration"
	deco.Parent = island
	Kit.tree(deco, V(0, 5, 0), 2, GREEN, BARK)
	Kit.tree(deco, V(60, 5, 0), 2, PINK, BARK, PINK)
	Kit.tree(deco, V(120, 5, 0), 2, RED, BARK, RED)
	Kit.pine(deco, V(180, 5, 0), 2, GREEN)
	Kit.wild(deco, V(240, 5, 0), 3, 4, GREEN, BARK)
	Kit.ancientTree(deco, V(320, 5, 0), GREEN)
	island:SetAttribute("Pieces", #deco:GetDescendants())
	return root, deco
end
local function high(tree)
	local top = -1e9
	for _, d in ipairs(tree:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "Leaves" or d.Name == "Blossom" or d.Name == "LeafMesh" or d.Name == "AncientCanopy") then
			top = math.max(top, d.Position.Y + d.Size.Y / 2)
		end
	end
	return top
end

-- 1) a loja recusa: fica tudo como estava
local root, deco = grove("Recusa")
local before = #deco:GetDescendants()
Loja.vestir(root)
SIM.run(2)
check(#deco:GetDescendants() == before and #Tags:GetTagged(Loja.Tag) == 0, "loja recusada: as árvores do jogo continuam no lugar")

-- 2) pasta do ServerStorage: troca na hora
local folder = Instance.new("Folder")
folder.Name = Loja.Folder
for name, h in pairs({ Verde1 = 30, Rosa1 = 12, Outono1 = 50, Pinheiro1 = 8 }) do
	local f = fake(h)
	f.Name = name
	f.Parent = folder
end
folder.Parent = Storage
root, deco = grove("Pasta")
local tall = {}
for i, tree in ipairs(deco:GetChildren()) do
	tall[i] = high(tree)
end
before = #deco:GetDescendants()
Loja.vestir(root)
local good, foot, size, clean, solid, hidden = 0, true, true, true, true, true
local names = {}
for i, tree in ipairs(deco:GetChildren()) do
	local new = tree:FindFirstChild("ArvoreAnime")
	if new then
		good += 1
		size = size and math.abs(high(tree) - tall[i]) < 0.6
		local low, at = math.huge, nil
		for _, d in ipairs(new:GetDescendants()) do
			if d:IsA("BasePart") then
				solid = solid and d.CanCollide == false and d.Anchored == true
				if d.Position.Y - d.Size.Y / 2 < low then
					low, at = d.Position.Y - d.Size.Y / 2, d.Position
				end
			elseif d.ClassName ~= "SurfaceAppearance" then
				clean = false
			end
		end
		local base = V((i - 1) * 60 + (if i == 6 then 20 else 0), 5, 0)
		foot = foot and math.abs(low - 5) < 1.2 and (V(at.X, 5, at.Z) - base).Magnitude < 1
		for _, d in ipairs(tree:GetChildren()) do
			if d.Name == "Trunk" then
				hidden = hidden and d.Transparency == 1 and d.CanCollide ~= false
			elseif d.Name == "Leaves" or d.Name == "Blossom" or d.Name == "Branch" then
				hidden = false
			end
		end
	else
		table.insert(names, tree.Name)
	end
end
check(good == 6, "pasta: as seis espécies foram trocadas", good .. " " .. table.concat(names, ","))
check(size, "mesma altura da árvore antiga")
check(foot, "o pé do tronco fica no lugar do antigo, encostado no chão")
check(clean, "scripts, luzes e peças invisíveis do modelo são jogados fora")
check(solid, "o modelo novo não prende o jogador")
check(hidden, "o tronco antigo fica invisível e continua sólido; folhas e galhos antigos saem")
check(deco.CherryTree:FindFirstChild("Petals") ~= nil, "as pétalas caindo continuam")
check(root.Ilha:GetAttribute("Pieces") == #deco:GetDescendants() and #deco:GetDescendants() < before, "a contagem de peças da ilha foi refeita", before .. " -> " .. #deco:GetDescendants())
local n = #Tags:GetTagged(Loja.Tag)
Loja.vestir(root)
check(#Tags:GetTagged(Loja.Tag) == n and #deco.PineTree:GetChildren() == #deco.PineTree:GetChildren(), "chamar de novo não troca duas vezes")

-- 3) o mapa de verdade com a pasta
for _, s in ipairs(GAME.server) do
	if s.Name == "MapBuilder" then
		SIM.runScript(s)
	end
end
SIM.run(1)
local trees, swapped, small = 0, 0, 1e9
for _, d in ipairs(workspace.Islands:GetDescendants()) do
	if d:IsA("Model") and (d.Name == "Tree" or d.Name == "CherryTree" or d.Name == "PineTree") then
		trees += 1
		swapped += if Tags:HasTag(d, Loja.Tag) or d:FindFirstAncestor("GreatSakura") then 1 else 0
		if d:FindFirstAncestor("Vila") and d.Name ~= "PineTree" and d:GetAttribute("Foot") and not d:FindFirstAncestor("GreatSakura") then
			small = math.min(small, high(d) - d:GetAttribute("Foot").Y)
		end
	end
end
check(swapped == trees and trees > 200, "mapa: todas as árvores trocadas", swapped .. "/" .. trees)
check(small > 28, "ilha inicial: a menor árvore tem mais de 28 studs", small)
local left = 0
for _, d in ipairs(workspace.Islands:GetDescendants()) do
	left += if d.Name == "Blossom" and not d:FindFirstAncestor("Treehouse") then 1 else 0
end
check(left == 0, "nenhuma copa antiga sobrou", left)
print(string.format("RESULTADO ARVORES: %d OK, %d FALHAS, %d erros de script", ok, bad, #(SIM.errors or {})))
