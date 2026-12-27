--!strict
-- Grama (ModuleScript) — ReplicatedStorage > Modules > Grama
-- Decide onde nasce cada moita do gramado 3D de cada ilha e com que cor. Roda no CLIENTE (GrassClient) e só desenha
-- por cima de chão de grama de verdade: um raio desce até o chão e lê o material e a cor dele.

local Modules = script.Parent
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))

local Grama = {}
Grama.Cell = 8.5 -- studs entre uma moita e outra (cada uma cobre uns 10)

-- name = a relva leve que cobre tudo; fine = a moita de lâminas finas que se soma a ela perto da câmera
export type Tile = { frame: CFrame, name: string, fine: string, size: number, color: Color3 }
-- um gramado: círculo no mapa e a faixa de altura em que o chão dele é procurado
export type Field = { id: string, center: Vector3, radius: number, top: number, bottom: number }
Grama.Village = 346 -- na ilha inicial as moitas ficam só dentro da vila; no resto dela a grama é a do próprio terreno, que é leve
Grama.Fields = {} :: { Field }
for _, zone in ipairs(SeaTerrain.Zones) do
	local flat = Vector3.new(zone.Center.X, 0, zone.Center.Z)
	local isle = if zone.Kind == "Isle" then SeaConfig.get(zone.Id) else nil
	local float = isle and isle.Float
	if float then -- ilha do céu: um gramado em cima e outro na ilha de baixo
		table.insert(Grama.Fields, { id = zone.Id .. "Ceu", center = flat, radius = zone.Radius, top = float.Y + 170, bottom = float.Y - 40 })
		table.insert(Grama.Fields, { id = zone.Id, center = flat, radius = (isle :: any).Radius * 1.2, top = float.Y * 0.45, bottom = SeaConfig.Water })
	else
		table.insert(Grama.Fields, { id = zone.Id, center = flat, radius = if zone.Half then Grama.Village else zone.Radius, top = if isle then 420 else zone.Center.Y + 75, bottom = math.min(zone.Center.Y, SeaConfig.Water) - 12 })
	end
end

-- sorteio fixo por lugar: a mesma moita nasce sempre igual
local function luck(x: number, z: number, salt: number): number
	local v = math.sin(x * 127.1 + z * 311.7 + salt * 74.7) * 43758.5453
	return v - math.floor(v)
end
local function lighter(c: Color3, k: number, warm: number): Color3
	return Color3.new(math.clamp(c.R * k * (1 + warm), 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k * (1 - warm), 0, 1))
end

local GRASSY: { [Enum.Material]: boolean } = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }

-- a moita da quadra (ix, iz), ou nil se ali não é gramado. O segundo valor diz que nem chão havia: vale tentar mais tarde.
-- `step` = espaço entre as moitas em relação ao normal (gráficos baixos usam menos moitas, maiores)
function Grama.tile(ix: number, iz: number, field: Field, params: RaycastParams?, step: number?): (Tile?, boolean)
	local cell = Grama.Cell * (step or 1)
	local x = (ix + 0.5 + (luck(ix, iz, 1) - 0.5) * 0.5) * cell
	local z = (iz + 0.5 + (luck(ix, iz, 2) - 0.5) * 0.5) * cell
	local from = Vector3.new(x, field.top, z)
	local hit = workspace:Raycast(from, Vector3.new(0, field.bottom - from.Y, 0), params)
	for _ = 1, 4 do -- atravessa copa de árvore, flor e outros enfeites sem colisão
		if hit and hit.Instance:IsA("BasePart") and not hit.Instance:IsA("Terrain") and not hit.Instance.CanCollide then
			from = hit.Position - Vector3.new(0, 0.05, 0)
			hit = workspace:Raycast(from, Vector3.new(0, field.bottom - from.Y, 0), params)
		end
	end
	if not hit then
		return nil, true
	elseif not GRASSY[hit.Material] or hit.Normal.Y < 0.58 or hit.Position.Y < SeaConfig.Water + 1 then
		return nil, false
	end
	local color: Color3
	if hit.Instance:IsA("Terrain") then
		color = SeaTerrain.Colors[hit.Material]
	else
		local part = hit.Instance :: BasePart
		if part.Size.X * part.Size.Y * part.Size.Z < 40 then
			return nil, false -- telhado verde, vaso, moita: não é chão
		end
		color = part.Color
	end
	local n = hit.Normal
	local turn = CFrame.Angles(0, luck(ix, iz, 3) * 6.283, 0)
	local axis = Vector3.yAxis:Cross(n)
	local tilt = if axis.Magnitude > 0.01 then CFrame.fromAxisAngle(axis.Unit, math.asin(math.min(axis.Magnitude, 1))) else CFrame.identity
	local tall = luck(ix, iz, 4)
	return {
		frame = CFrame.new(hit.Position) * tilt * turn,
		name = if tall < 0.6 then "Relva1" else "Relva2",
		fine = if tall < 0.52 then "Capim1" elseif tall < 0.94 then "Capim2" else "CapimAlto",
		size = (0.9 + luck(ix, iz, 5) * 0.3) * (step or 1),
		color = lighter(color, 1.32 + luck(ix, iz, 6) * 0.22, 0.02 + math.noise(x / 60, z / 60) * 0.12), -- manchas largas mais secas e mais verdes
	}, false
end

function Grama.load(): boolean
	local list, far = SeaMesh.pieces("Mata"), SeaMesh.pieces("Relva")
	return list.Capim1 ~= nil and list.Capim1.part:IsA("MeshPart") and far.Relva1 ~= nil and far.Relva1.part:IsA("MeshPart")
end

-- cria uma moita da relva. Devolve a peça e o centro dela em relação ao chão
function Grama.make(tile: Tile, parent: Instance): (BasePart, CFrame)
	local p, offset = SeaMesh.clone(SeaMesh.pieces("Relva")[tile.name], tile.size, parent)
	p.Name = "Grama"
	p.Color = tile.color
	p.CastShadow = false
	p.CFrame = tile.frame * offset
	return p, offset
end
-- as lâminas finas da mesma quadra, já enterradas; `kept` = uma peça guardada do mesmo tipo
function Grama.fine(tile: Tile, parent: Instance, kept: BasePart?): (BasePart, CFrame)
	local piece = SeaMesh.pieces("Mata")[tile.fine]
	local size = math.min(tile.size, 1.25)
	local offset = CFrame.new(piece.center * size)
	local p: BasePart
	if kept then
		p = kept
		p.Size = piece.size * size
	else
		p = SeaMesh.clone(piece, size, parent)
		p.Name = "Grama"
		p.CastShadow = false
	end
	p.Color, p.LocalTransparencyModifier = tile.color, 0
	p.CFrame = tile.frame * CFrame.new(0, -p.Size.Y, 0) * offset
	p.Parent = parent
	return p, offset
end

return Grama
