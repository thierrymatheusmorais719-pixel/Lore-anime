--!strict
-- Foliage (ModuleScript) — ReplicatedStorage > Modules > Foliage
-- Troca as copas lisas por folhas de verdade (malhas de SeaMeshes/Folhagem) e põe os rostos no paredão da Aldeia. Roda no CLIENTE.
-- A malha nasce clara e recebe a cor da árvore. Uma copa inteira (umas 10 bolas) vira UMA peça: fica mais bonito e mais leve.
-- Se o Roblox não liberar a criação de malhas, nada muda e as copas antigas continuam no lugar.

local Modules = script.Parent
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))

local Foliage = {}
local V, CF = Vector3.new, CFrame.new
local LEAFY: { [string]: boolean } = { Leaves = true, Blossom = true, AncientCanopy = true, SakuraLeaves = true }
local TREES: { [string]: boolean } = { Tree = true, CherryTree = true, PineTree = true } -- a copa toda vira uma peça só
local WOODY: { [string]: boolean } = { Trunk = true, Root = true, Branch = true, AncientTrunk = true, AncientRoot = true, AncientBranch = true, GiantTrunk = true, GiantRoot = true, GiantBranch = true }
local pieces: SeaMesh.Pieces? = nil
local ready: boolean? = nil

-- true quando as malhas existem de verdade (e não as formas simples de reserva)
function Foliage.load(): boolean
	if ready == nil then
		local list = SeaMesh.pieces("Folhagem")
		pieces = list
		ready = list.Copa1 ~= nil and list.Copa1.part:IsA("MeshPart")
	end
	return ready == true
end

local BRIGHT = 1.5 -- a malha é pintada com sombra entre as folhas; isto devolve a claridade
local function lit(c: Color3): Color3 -- mais claro, sem estourar: cor que já é clara (cerejeira) fica mais viva em vez de virar branco
	local top = math.max(c.R, c.G, c.B, 0.01)
	local k = math.min(BRIGHT, 1 / top)
	local vivid = 1 + (BRIGHT - k) * 0.55
	local function channel(v: number): number
		return math.clamp((top - (top - v) * vivid) * k, 0, 1)
	end
	return Color3.new(channel(c.R), channel(c.G), channel(c.B))
end

local function put(name: string, cf: CFrame, size: Vector3, color: Color3, parent: Instance): BasePart
	local piece = (pieces :: SeaMesh.Pieces)[name]
	local p = SeaMesh.clone(piece, 1, parent)
	p.Name = "LeafMesh"
	p.Size = V(size.X, size.Y, size.Z)
	p.CFrame = cf
	p.Color = lit(color)
	p:SetAttribute("Molde", name)
	if p:IsA("MeshPart") then
		p.DoubleSided = true -- folha aparece dos dois lados
	end
	return p
end

local function isLeaf(p: Instance): boolean
	return LEAFY[p.Name] == true and p:IsA("BasePart") and p.Name ~= "LeafMesh"
end

local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
end

local function pick(at: Vector3): number
	return math.floor(math.abs(at.X * 7.3 + at.Z * 3.1)) % 3 + 1
end

-- troca os cilindros do tronco pelo tronco esculpido, com casca, raízes e galhos (o cilindro fica invisível e continua segurando o jogador)
function Foliage.dressTrunk(model: Instance)
	local kind, foot, girth = model:GetAttribute("Trunk"), model:GetAttribute("Foot"), model:GetAttribute("Girth")
	if type(kind) ~= "string" or typeof(foot) ~= "Vector3" or typeof(girth) ~= "Vector3" then
		return
	end
	local piece = SeaMesh.pieces("Mata")[kind]
	if not piece or not piece.part:IsA("MeshPart") then
		return
	end
	local color: Color3? = nil
	for _, p in ipairs(model:GetChildren()) do
		if WOODY[p.Name] and p:IsA("BasePart") then
			color = color or p.Color
			hide(p)
		end
	end
	if not color then
		return
	end
	local grow = V(girth.X, girth.Y, girth.X)
	local p = SeaMesh.clone(piece, 1, model)
	p.Name = "TrunkMesh"
	p:SetAttribute("Molde", kind)
	p.Size = piece.size * grow
	p.CFrame = CF(foot) * CFrame.Angles(0, girth.Z, 0) * CF(piece.center * grow)
	p.Color = lit(color)
	p.Material = Enum.Material.Slate -- fosco e áspero, como casca
end

-- capim solto: a peça invisível do servidor ganha a moita de lâminas curvas
function Foliage.dressGrass(p: BasePart): BasePart?
	local piece = SeaMesh.pieces("Mata").CapimAlto
	if not piece or not piece.part:IsA("MeshPart") then
		return nil
	end
	local m = SeaMesh.clone(piece, 1, p)
	m.Name = "GrassMesh"
	m.Size = p.Size * V(1.25, 1, 1.25)
	m.CFrame = p.CFrame
	m.Color = lit(p.Color)
	m.CastShadow = false
	return m
end

-- veste uma árvore. Devolve as peças novas (vazio = nada a fazer)
function Foliage.dress(model: Instance): { BasePart }
	local made: { BasePart } = {}
	if not Foliage.load() then
		return made
	end
	Foliage.dressTrunk(model)
	local leaves: { BasePart } = {}
	for _, p in ipairs(model:GetChildren()) do
		if isLeaf(p) and (p :: BasePart).Transparency < 1 then
			table.insert(leaves, p :: BasePart)
		end
	end
	if #leaves == 0 then
		return made
	end
	if TREES[model.Name] then
		local lo, hi = V(1e6, 1e6, 1e6), V(-1e6, -1e6, -1e6)
		local r, g, b = 0, 0, 0
		for _, p in ipairs(leaves) do
			local h = p.Size / 2
			lo, hi = lo:Min(p.Position - h), hi:Max(p.Position + h)
			r, g, b = r + p.Color.R, g + p.Color.G, b + p.Color.B
			hide(p)
		end
		local n = #leaves
		local color = Color3.new(r / n, g / n, b / n)
		if model.Name == "PineTree" then
			local mid, size = (lo + hi) / 2, hi - lo
			local wide = math.max(size.X, size.Z) * 0.98
			table.insert(made, put("Pinho", CF(mid) * CFrame.Angles(0, mid.X * 1.9, 0), V(wide, size.Y * 1.06, wide), color, model))
			return made
		end
		local mid, size = (lo + hi) / 2, (hi - lo) * 1.12
		table.insert(made, put("Copa" .. pick(mid), CF(mid) * CFrame.Angles(0, math.rad(pick(mid + V(5, 0, 3)) * 90), 0), V(math.max(size.X, size.Z), size.Y * 1.06, math.max(size.X, size.Z)), color, model))
	elseif model.Name == "WildTree" then -- árvore da mata: uma copa por andar de folhas
		for i, p in ipairs(leaves) do
			hide(p)
			table.insert(made, put("Copa" .. (pick(p.Position) + i) % 3 + 1, CF(p.Position) * CFrame.Angles(0, p.Position.X * 1.3, 0), p.Size * V(1.1, 1.16, 1.1), p.Color, model))
		end
		for _, p in ipairs(model:GetChildren()) do
			if p.Name == "Vine" and p:IsA("BasePart") then
				Foliage.dressVine(p)
			end
		end
	else -- árvores gigantes: uma copa de folhas por galho grande
		table.sort(leaves, function(p, q)
			return p.Size.X > q.Size.X
		end)
		for i, p in ipairs(leaves) do
			hide(p)
			if i <= 14 then
				table.insert(made, put("Copa" .. (i % 3 + 1), CF(p.Position) * CFrame.Angles(0, i * 1.7, 0), p.Size * 1.3, p.Color, model))
			end
		end
	end
	return made
end

-- a mesma folha ou tronco para ver de longe, com um quinto dos triângulos, já no lugar e ainda sem pai (nil = não há versão de longe)
function Foliage.distant(p: BasePart): BasePart?
	local name = p:GetAttribute("Molde")
	local far = if type(name) == "string" then SeaMesh.pieces("Longe")[name] else nil
	if not far or not far.part:IsA("MeshPart") then
		return nil
	end
	local close = SeaMesh.pieces(if p.Name == "TrunkMesh" then "Mata" else "Folhagem")[name :: string]
	local grow = p.Size / close.size
	local m = far.part:Clone()
	m.Name = "LongeMesh"
	m.Size = far.size * grow
	m.CFrame = p.CFrame * CF((far.center - close.center) * grow)
	m.Color, m.Material = p.Color, p.Material
	m.CastShadow = false
	;(m :: MeshPart).DoubleSided = true
	return m
end

-- moita: cada bola vira um tufo de folhas, preso nela (some junto quando a moita é escondida)
function Foliage.dressBush(p: BasePart): BasePart?
	if not Foliage.load() or p.Transparency >= 1 then
		return nil
	end
	hide(p)
	return put("Moita", CF(p.Position) * CFrame.Angles(0, p.Position.X * 2.3, 0), p.Size * 1.45, p.Color, p)
end

-- cipó: a placa lisa vira fios de folhas
function Foliage.dressVine(p: BasePart): BasePart?
	if not Foliage.load() or p.Transparency >= 1 or p.Size.X < 4 then
		return nil
	end
	hide(p)
	return put("Cortina", p.CFrame, V(p.Size.X, p.Size.Y, 1.6), p.Color, p)
end

-- os quatro rostos esculpidos no paredão
function Foliage.faces(parent: Instance)
	local isle = SeaConfig.get("Folhas") :: any
	local list = SeaMesh.pieces("Guardioes")
	for _, face in ipairs(SeaConfig.Faces) do
		local piece = list[face.Piece]
		if piece then
			local p, offset = SeaMesh.clone(piece, face.Scale, parent)
			p.Name = face.Piece
			p.CFrame = CF(isle.Center.X + face.X, SeaConfig.Water + face.Y, isle.Center.Z + isle.Cliff.Z - 5) * offset
			p.CastShadow = true
		end
	end
end

return Foliage
