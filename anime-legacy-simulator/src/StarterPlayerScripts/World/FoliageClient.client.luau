--!strict
-- FoliageClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > FoliageClient
-- 1) veste as árvores, moitas e cipós com folhas (Foliage) conforme elas chegam; 2) põe os rostos no paredão da Aldeia;
-- 3) vento: capim, folhas de bambu, copas, cipós e bandeiras balançam, só em volta da câmera.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Foliage = require(Modules:WaitForChild("Foliage"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))

local PER_FRAME = 6 -- árvores vestidas por quadro
local CELL, REACH = 48, 120 -- vento: quadras em volta da câmera
local MAX_MOVED = 420
local Olhar = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Olhar"))
local Visao = require(Modules:WaitForChild("Visao"))
local STEP = 1 / 30

local TREES: { [string]: boolean } = { Tree = true, CherryTree = true, PineTree = true, AncientTree = true, GiantTree = true, GreatSakura = true, Treehouse = true, WildTree = true }
local SINGLE: { [string]: boolean } = { Bush = true, Vine = true, TallGrass = true, GrassBlade = true }
-- quanto cada coisa balança (radianos) e onde ela está presa: 1 = embaixo, -1 = em cima
local SWAY: { [string]: { amount: number, root: number } } = {
	GrassMesh = { amount = 0.12, root = 1 }, FernLeaf = { amount = 0.07, root = 1 }, BambooLeaf = { amount = 0.12, root = 1 },
	LeafMesh = { amount = 0.022, root = 1 }, Cortina = { amount = 0.05, root = -1 }, RamenCloth = { amount = 0.16, root = -1 }, CouncilBanner = { amount = 0.06, root = -1 },
}
local FLAGS: { [string]: boolean } = { Banner = true, BannerTrim = true, BannerCrest = true } -- nas ilhas antigas quem mexe é o SceneryLife

type Blade = { part: BasePart, rest: CFrame, pivot: CFrame, amount: number, phase: number, flag: boolean, reach: number }
local cells: { [string]: { [BasePart]: Blade } } = {}
local where: { [BasePart]: string } = {}
local rests: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any -- posição parada: quem sai e volta não fica torto
local queue: { Instance } = {}
local waiting: { [Instance]: boolean } = {}
local dressed: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function plant(p: BasePart, style: { amount: number, root: number }?, flag: boolean)
	if where[p] then
		return
	end
	local rest = rests[p] or p.CFrame
	rests[p] = rest
	local key = math.floor(rest.Position.X / CELL) .. "," .. math.floor(rest.Position.Z / CELL)
	local cell = cells[key]
	if not cell then
		cell = {}
		cells[key] = cell
	end
	local pivot = if flag then CFrame.new(-2, 0, 0) else CFrame.new(0, -(style :: any).root * p.Size.Y / 2, 0)
	cell[p] = { part = p, rest = rest, pivot = pivot, amount = if flag then 0.22 else (style :: any).amount, phase = p.Position.X * 0.21 + p.Position.Z * 0.17, flag = flag, reach = p.Size.Magnitude / 2 + 6 }
	where[p] = key
end

local function forget(p: Instance)
	local key = where[p :: any]
	if key then
		cells[key][p :: any] = nil
		where[p :: any] = nil
	end
end

local function arrived(inst: Instance, sea: boolean)
	if inst:IsA("Model") then
		if TREES[inst.Name] and not CollectionService:HasTag(inst, "ArvoreLoja") and not dressed[inst] and not waiting[inst] then
			waiting[inst] = true
			table.insert(queue, inst)
		end
	elseif inst:IsA("BasePart") then
		if SINGLE[inst.Name] and not dressed[inst] and not waiting[inst] then
			waiting[inst] = true
			table.insert(queue, inst)
		elseif SWAY[inst.Name] then
			plant(inst, SWAY[inst.Name], false)
		elseif sea and FLAGS[inst.Name] then
			plant(inst, nil, true)
		end
	end
end

local function watch(root: Instance)
	local sea = root.Name == "Sea"
	root.DescendantAdded:Connect(function(d)
		arrived(d, sea)
	end)
	root.DescendantRemoving:Connect(forget)
	for i, d in ipairs(root:GetDescendants()) do
		arrived(d, sea)
		if i % 4000 == 0 then
			task.wait()
		end
	end
end
for _, name in ipairs({ "Islands", "Sea" }) do
	task.spawn(function()
		local root = workspace:WaitForChild(name, 120)
		if root then
			watch(root)
		end
	end)
end

-- DE LONGE a copa, a moita e o tronco trocam para a versão leve (Foliage.distant): a forma é a mesma, com um quinto dos triângulos
local FAR, SLACK = 210, 20
type Pair = { near: BasePart, far: BasePart, at: Vector3, home: Instance, away: boolean }
local pairsOf: { [Instance]: { Pair } } = {}
local function swap(pair: Pair, away: boolean)
	pair.away = away
	pair.near.Parent = if away then nil else pair.home
	pair.far.Parent = if away then pair.home else nil
end
local function thin(home: Instance)
	local eye = if workspace.CurrentCamera then Olhar.of(workspace.CurrentCamera) else nil
	local list: { Pair } = {}
	for _, d in ipairs(home:GetChildren()) do
		if d:IsA("BasePart") and d:GetAttribute("Molde") then
			local far = Foliage.distant(d)
			if far then
				table.insert(list, { near = d, far = far, at = d.Position, home = home, away = false })
			end
		end
	end
	if #list == 0 then
		return
	end
	pairsOf[home] = list
	for _, pair in ipairs(list) do
		if eye and (pair.at - eye).Magnitude > FAR * math.min(1, Graphics.Current.Range) then
			swap(pair, true)
		end
	end
	home.Destroying:Connect(function()
		pairsOf[home] = nil
		for _, pair in ipairs(list) do
			pair.near:Destroy()
			pair.far:Destroy()
		end
	end)
end
task.spawn(function()
	while true do
		local camera = workspace.CurrentCamera
		if camera then
			local eye, limit = Olhar.of(camera), FAR * math.min(1, Graphics.Current.Range)
			local seen, changed = 0, 0
			for home, list in pairs(table.clone(pairsOf)) do
				for _, pair in ipairs(list) do
					local d = (pair.at - eye).Magnitude
					if pairsOf[home] and ((pair.away and d < limit) or (not pair.away and d > limit + SLACK)) then
						swap(pair, not pair.away)
						changed += 1
					end
				end
				seen += #list
				if seen > 400 or changed > 24 then -- poucas trocas por quadro
					seen, changed = 0, 0
					task.wait()
				end
			end
		end
		task.wait(0.3)
	end
end)

-- vestir: poucas por quadro; árvore que chegou pela metade (streaming) espera o resto
task.spawn(function()
	if not Foliage.load() then
		return
	end
	while true do
		for _ = 1, PER_FRAME do
			local inst = table.remove(queue)
			if not inst then
				break
			end
			waiting[inst] = nil
			if inst.Parent and not dressed[inst] and not CollectionService:HasTag(inst, "ArvoreLoja") then
				if inst:IsA("BasePart") and (inst.Name == "TallGrass" or inst.Name == "GrassBlade") then
					dressed[inst] = true
					local mesh = Foliage.dressGrass(inst)
					if mesh then
						plant(mesh, SWAY.GrassMesh, false)
					end
				elseif inst:IsA("BasePart") then
					dressed[inst] = true
					local mesh = if inst.Name == "Bush" then Foliage.dressBush(inst) else Foliage.dressVine(inst)
					if mesh then
						local vine = inst.Name == "Vine"
						mesh.Name = if vine then "Cortina" else "LeafMesh"
						plant(mesh, if vine then SWAY.Cortina else SWAY.LeafMesh, false)
						thin(inst)
					end
				elseif #inst:GetChildren() < (if inst.Name == "WildTree" then 2 else 4) then
					task.delay(2, arrived, inst, false)
				else
					dressed[inst] = true
					for _, mesh in ipairs(Foliage.dress(inst)) do
						plant(mesh, SWAY.LeafMesh, false)
					end
					thin(inst)
				end
			end
		end
		task.wait()
	end
end)

-- árvore trocada pela da loja (ArvoresLoja, no servidor): tira a folha e a casca que já tinham sido postas nela aqui
local function undress(tree: Instance)
	dressed[tree] = true
	for _, pair in ipairs(pairsOf[tree] or {}) do
		pair.near:Destroy()
		pair.far:Destroy()
	end
	pairsOf[tree] = nil
	for _, d in ipairs(tree:GetDescendants()) do
		if d.Name == "TrunkMesh" or (d.Name == "LeafMesh" and not d:FindFirstAncestor("ArvoreAnime")) then
			d:Destroy()
		elseif d.Name == "Trunk" or d.Name == "AncientTrunk" or d.Name == "GiantTrunk" then
			(d :: BasePart).Transparency = 1
		end
	end
end
CollectionService:GetInstanceAddedSignal("ArvoreLoja"):Connect(undress)
for _, tree in ipairs(CollectionService:GetTagged("ArvoreLoja")) do
	undress(tree)
end

-- rostos do paredão: só para quem está perto o bastante para ver
task.spawn(function()
	local isle = SeaConfig.get("Folhas")
	local shown: Folder? = nil
	while isle do
		local camera = workspace.CurrentCamera
		local d = if camera then (Olhar.of(camera) - isle.Center).Magnitude else 1e6
		if not shown and d < 1700 then
			local folder = Instance.new("Folder")
			folder.Name = "StoneFaces"
			Foliage.faces(folder)
			folder.Parent = workspace
			shown = folder
		elseif shown and d > 2000 then
			shown:Destroy()
			shown = nil
		end
		task.wait(1)
	end
end)

-- vento
local clock, waited = 0, 0
local parts: { BasePart }, frames: { CFrame } = {}, {}
RunService.Heartbeat:Connect(function(dt: number)
	clock += dt
	waited += dt
	if waited < STEP then
		return
	end
	waited %= STEP
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = Olhar.of(camera)
	local reach = REACH * math.min(1, Graphics.Current.Range)
	local limit = MAX_MOVED * math.min(1, Graphics.Current.Range)
	local gust = 0.75 + 0.45 * math.sin(clock * 0.37) * math.sin(clock * 0.19 + 1) -- rajadas
	table.clear(parts)
	table.clear(frames)
	Visao.look(camera, Visao.Slow)
	local counted = 0 -- o limite conta também quem está fora da tela: assim são sempre as mesmas folhas que balançam
	local x0, z0, n = math.floor(eye.X / CELL), math.floor(eye.Z / CELL), math.ceil(reach / CELL)
	for ring = 0, n do -- de perto para longe: se passar do limite, quem fica parado é o de longe
		for i = -ring, ring do
			for k = -ring, ring do
				if math.max(math.abs(i), math.abs(k)) == ring and counted < limit then
					local cell = cells[(x0 + i) .. "," .. (z0 + k)]
					if cell then
						for p, blade in pairs(cell) do
							counted += 1
							if not Visao.sees(blade.rest.Position, blade.reach) then
								continue
							end
							local s = math.sin(clock * 1.7 + blade.phase) * 0.7 + math.sin(clock * 4.1 + blade.phase * 1.7) * 0.3
							local a = blade.amount * gust * (s + (if blade.flag then 0 else 0.4))
							local turn = if blade.flag then CFrame.Angles(0, a, 0) else CFrame.Angles(a, 0, a * 0.6)
							table.insert(parts, p)
							table.insert(frames, blade.rest * blade.pivot * turn * blade.pivot:Inverse())
						end
					end
				end
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
