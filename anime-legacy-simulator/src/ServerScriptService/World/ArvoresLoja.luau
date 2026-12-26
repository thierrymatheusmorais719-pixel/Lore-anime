--!strict
-- ArvoresLoja (ModuleScript) — ServerScriptService > World > ArvoresLoja
-- Troca as árvores do mapa pelas árvores de anime gratuitas da loja do Roblox. De onde elas vêm, nesta ordem:
--   1) da pasta ServerStorage > ArvoresAnime (coloque ali os modelos da loja; o README tem uma linha pronta que faz isso sozinha);
--   2) direto da loja, com o jogo ligado: precisa de "Allow Loading Third Party Assets" ligado em Experience Settings > Security.
-- Se nenhuma das duas der certo, as árvores que já existem ficam como estão. Todo script que vier num modelo é jogado fora.

local ServerStorage = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local Loja = {}
Loja.Folder = "ArvoresAnime"
Loja.Tag = "ArvoreLoja" -- o cliente (FoliageClient) não veste estas árvores
-- modelos gratuitos e sem script, conferidos na página de cada um. O começo do nome diz onde a árvore é usada
Loja.Modelos = {
	{ Name = "Verde1", Id = 9813558016 }, { Name = "Verde2", Id = 9203561683 },
	{ Name = "Rosa1", Id = 97580195845587 }, { Name = "Rosa2", Id = 80974560057890 },
	{ Name = "Outono1", Id = 96627043728902 }, { Name = "Pinheiro1", Id = 17118898603 }, { Name = "Pinheiro2", Id = 12850055543 },
}
local MAX_PARTS = 60 -- modelo com mais peças que isto pesaria demais repetido pelo mapa inteiro
local PER_STEP = 30 -- árvores trocadas por vez quando o jogo já está rodando

type Mold = { model: Model, height: number }
type Molds = { [string]: { Mold } }

local TREES: { [string]: boolean } = { Tree = true, CherryTree = true, WildTree = true, PineTree = true, StreetTree = true, AncientTree = true, GiantTree = true, GreatSakura = true }
local LEAVES: { [string]: boolean } = { Leaves = true, Blossom = true, AncientCanopy = true, SakuraLeaves = true }
local TRUNKS: { [string]: boolean } = { Trunk = true, AncientTrunk = true, GiantTrunk = true }
local LIMBS: { [string]: boolean } = { Root = true, Branch = true, AncientRoot = true, AncientBranch = true, GiantRoot = true, GiantBranch = true, SakuraBranch = true }
local V, CF = Vector3.new, CFrame.new

local function bounds(p: BasePart): (Vector3, Vector3) -- cantos da peça girada, no mundo
	local c, s = p.CFrame, p.Size / 2
	local x, y, z = c.XVector * s.X, c.YVector * s.Y, c.ZVector * s.Z
	local h = V(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z))
	return c.Position - h, c.Position + h
end

-- modelo da loja -> molde limpo: só as peças visíveis, com o pivô no pé do tronco
local function mold(source: Instance): Mold?
	local parts: { BasePart } = {}
	local all = source:GetDescendants()
	table.insert(all, source)
	for _, d in ipairs(all) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, d)
		end
	end
	if #parts == 0 or #parts > MAX_PARTS then
		return nil
	end
	local lo, hi = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
	for _, p in ipairs(parts) do
		local a, b = bounds(p)
		lo, hi = lo:Min(a), hi:Max(b)
	end
	local high = hi.Y - lo.Y
	if high < 0.5 or math.max(hi.X - lo.X, hi.Z - lo.Z) > high * 4 then
		return nil -- deitado ou achatado: não é uma árvore em pé
	end
	local model = Instance.new("Model")
	model.Name = "ArvoreAnime"
	local foot, thin, crown, wide = (lo + hi) / 2, math.huge, nil :: BasePart?, 0
	for _, p in ipairs(parts) do
		local a, b = bounds(p)
		local area = (b.X - a.X) * (b.Z - a.Z)
		if a.Y < lo.Y + high * 0.15 and area < thin then
			foot, thin = (a + b) / 2, area
		end
		local c = p:Clone()
		for _, inner in ipairs(c:GetChildren()) do
			if not (inner:IsA("DataModelMesh") or inner:IsA("Decal") or inner:IsA("SurfaceAppearance")) then
				inner:Destroy()
			end
		end
		c.Name = "ArvorePeca"
		c.Anchored = true
		c.CanCollide = false -- quem segura o jogador é o tronco antigo, invisível
		c.CanTouch = false
		c.CanQuery = false
		c.Parent = model
		if area > wide then
			crown, wide = c, area
		end
	end
	if crown then
		crown.Name = "LeafMesh" -- a copa: o vento do FoliageClient balança tudo que tem este nome
	end
	model.WorldPivot = CF(foot.X, lo.Y, foot.Z)
	return { model = model, height = high }
end

local function kindOf(name: string): string
	local low = string.lower(name)
	if string.find(low, "^rosa") or string.find(low, "sakura") or string.find(low, "cherry") then
		return "Rosa"
	elseif string.find(low, "^outono") or string.find(low, "maple") or string.find(low, "autumn") then
		return "Outono"
	elseif string.find(low, "^pinheiro") or string.find(low, "pine") then
		return "Pinheiro"
	end
	return "Verde"
end

local function add(molds: Molds, name: string, source: Instance): boolean
	local list, any = { source }, false
	if not source:IsA("BasePart") then -- pacote com várias árvores: cada uma vira um molde
		local inner = {}
		for _, c in ipairs(source:GetChildren()) do
			if c:IsA("Model") then
				table.insert(inner, c)
			end
		end
		list = if #inner >= 3 then inner else list
	end
	for _, one in ipairs(list) do
		local made = mold(one)
		if made then
			local kind = kindOf(name)
			molds[kind] = molds[kind] or {}
			table.insert(molds[kind], made)
			any = true
		end
	end
	return any
end

-- moldes da pasta do ServerStorage (nil = a pasta não existe ou está vazia)
local function fromFolder(): Molds?
	local folder = ServerStorage:FindFirstChild(Loja.Folder)
	if not folder then
		return nil
	end
	local molds: Molds, any = {}, false
	for _, item in ipairs(folder:GetChildren()) do
		any = add(molds, item.Name, item) or any
	end
	return if any then molds else nil
end

-- moldes baixados da loja (demora: rede)
local function fromStore(): Molds?
	local molds: Molds, any, waiting = {}, false, #Loja.Modelos
	for _, entry in ipairs(Loja.Modelos) do
		task.spawn(function()
			local ok, got = pcall(function(): any
				return (AssetService :: any):LoadAssetAsync(entry.Id)
			end)
			if ok and typeof(got) == "Instance" then
				any = add(molds, entry.Name, got) or any
				got:Destroy()
			end
			waiting -= 1
		end)
	end
	local limit = os.clock() + 30
	while waiting > 0 and os.clock() < limit do
		task.wait(0.1)
	end
	return if any then molds else nil
end

local function wanted(model: Instance, c: Color3): string
	if model.Name == "PineTree" then
		return "Pinheiro"
	elseif model.Name == "CherryTree" or model.Name == "GreatSakura" then
		local h = c:ToHSV()
		return if h > 0.03 and h < 0.14 or c.B < 0.4 then "Outono" else "Rosa" -- as da ilha vermelha também soltam pétalas
	end
	local h, s = c:ToHSV()
	if s > 0.3 and (h < 0.15 or h > 0.97) then
		return "Outono"
	end
	return if h > 0.55 then "Rosa" else "Verde"
end

local NEAR: { [string]: { string } } = { Rosa = { "Rosa" }, Outono = { "Outono" }, Pinheiro = { "Pinheiro", "Verde" }, Verde = { "Verde" } }
-- troca uma árvore. false = ficou a antiga (não há molde do tipo dela, ou não é uma árvore completa)
local function swap(tree: Instance, molds: Molds): boolean
	local leaves: { BasePart }, trunks: { BasePart }, rest: { Instance } = {}, {}, {}
	local foot: Vector3? = nil
	for _, d in ipairs(tree:GetDescendants()) do
		if d:IsA("BasePart") then
			if LEAVES[d.Name] then
				table.insert(leaves, d)
			elseif TRUNKS[d.Name] then
				table.insert(trunks, d)
			elseif LIMBS[d.Name] or (d.Name == "Vine" and tree.Name == "WildTree") then
				table.insert(rest, d)
			end
		end
	end
	if #leaves == 0 or #trunks == 0 then
		return false
	end
	local top, r, g, b = -1e9, 0, 0, 0
	for _, p in ipairs(leaves) do
		top = math.max(top, p.Position.Y + p.Size.Y / 2)
		r, g, b = r + p.Color.R, g + p.Color.G, b + p.Color.B
	end
	local low = math.huge -- o pé: a ponta de baixo do tronco mais baixo
	for _, p in ipairs(trunks) do
		local axis = if p.Size.X >= p.Size.Y then p.CFrame.XVector * p.Size.X else p.CFrame.YVector * p.Size.Y
		local tip = p.Position - axis * (if axis.Y >= 0 then 0.5 else -0.5)
		if tip.Y < low then
			low, foot = tip.Y, tip
		end
	end
	local kind = wanted(tree, Color3.new(r / #leaves, g / #leaves, b / #leaves))
	local choices: { Mold }? = nil
	for _, k in ipairs(NEAR[kind]) do
		choices = choices or molds[k]
	end
	if not choices or not foot then
		return false
	end
	local at = foot :: Vector3
	local seed = math.floor(math.abs(at.X * 7.3 + at.Z * 3.1))
	local chosen = choices[seed % #choices + 1]
	local new = chosen.model:Clone()
	new:ScaleTo(math.max(0.05, (top - at.Y) / chosen.height))
	new:PivotTo(CF(at) * CFrame.Angles(0, seed % 63 / 10, 0))
	for _, p in ipairs(leaves) do
		p:Destroy()
	end
	for _, p in ipairs(rest) do
		p:Destroy()
	end
	for _, p in ipairs(trunks) do
		p.Transparency = 1
		p.CastShadow = false
	end
	new.Parent = tree
	CollectionService:AddTag(tree, Loja.Tag)
	return true
end

local function recount(root: Instance) -- o cliente espera chegar este número de peças antes de animar a ilha (SceneryLife)
	for _, island in ipairs(root:GetChildren()) do
		local deco = island:FindFirstChild("Decoration")
		if deco and island:GetAttribute("Pieces") then
			island:SetAttribute("Pieces", #deco:GetDescendants())
		end
	end
end

local function swapAll(root: Instance, molds: Molds, calm: boolean): number
	local list: { Instance } = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("Model") and TREES[d.Name] and not d:FindFirstAncestor("GreatSakura") and not d:FindFirstAncestor("Treehouse") then
			table.insert(list, d)
		end
	end
	local n = 0
	for i, tree in ipairs(list) do
		if tree.Parent and not CollectionService:HasTag(tree, Loja.Tag) and swap(tree, molds) then
			n += 1
		end
		if calm and i % PER_STEP == 0 then
			task.wait()
		end
	end
	recount(root)
	return n
end

local store: Molds? = nil
local asked, answered = false, false
-- chame depois de montar um pedaço do mapa e antes de colocá-lo no Workspace
function Loja.vestir(root: Instance)
	local ready = fromFolder()
	if ready then
		print(string.format("[ArvoresLoja] %s: %d árvores trocadas pelas de ServerStorage > %s", root.Name, swapAll(root, ready, false), Loja.Folder))
		return
	end
	task.spawn(function()
		if not asked then
			asked = true
			store = fromStore()
			answered = true
			if not store then
				warn("[ArvoresLoja] As árvores da loja não carregaram, então ficam as do jogo. Para usar as da loja, veja \"Árvores de anime\" no README.")
			end
		end
		while not answered do
			task.wait(0.1)
		end
		if store then
			print(string.format("[ArvoresLoja] %s: %d árvores trocadas pelas da loja", root.Name, swapAll(root, store, true)))
		end
	end)
end

return Loja
