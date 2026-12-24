--!strict
-- Grama (ModuleScript) — ReplicatedStorage > Modules > Grama
-- Decide onde nasce cada moita do gramado 3D em volta da câmera e com que cor. Roda no CLIENTE (GrassClient) e só desenha
-- por cima de chão de grama de verdade: um raio desce até o chão e lê o material e a cor dele.

local Modules = script.Parent
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local SeaMesh = require(Modules:WaitForChild("SeaMesh"))

local Grama = {}
Grama.Cell = 8.5 -- studs entre uma moita e outra (cada uma cobre uns 10)

export type Tile = { frame: CFrame, name: string, size: number, color: Color3 }

-- sorteio fixo por lugar: a mesma moita nasce sempre igual
local function luck(x: number, z: number, salt: number): number
	local v = math.sin(x * 127.1 + z * 311.7 + salt * 74.7) * 43758.5453
	return v - math.floor(v)
end
local function lighter(c: Color3, k: number, warm: number): Color3
	return Color3.new(math.clamp(c.R * k * (1 + warm), 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k * (1 - warm), 0, 1))
end

local GRASSY: { [Enum.Material]: boolean } = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }

-- a moita da quadra (ix, iz), ou nil se ali não é gramado
function Grama.tile(ix: number, iz: number, eyeY: number, params: RaycastParams): Tile?
	local x = (ix + 0.5 + (luck(ix, iz, 1) - 0.5) * 0.5) * Grama.Cell
	local z = (iz + 0.5 + (luck(ix, iz, 2) - 0.5) * 0.5) * Grama.Cell
	local hit = workspace:Raycast(Vector3.new(x, eyeY + 45, z), Vector3.new(0, -150, 0), params)
	if not hit or not GRASSY[hit.Material] or hit.Normal.Y < 0.72 or hit.Position.Y < SeaConfig.Water + 1 then
		return nil
	end
	local color: Color3
	if hit.Instance:IsA("Terrain") then
		color = SeaTerrain.Colors[hit.Material]
	else
		local part = hit.Instance :: BasePart
		if part.Size.X * part.Size.Y * part.Size.Z < 40 then
			return nil -- telhado verde, vaso, moita: não é chão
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
		name = if tall < 0.52 then "Capim1" elseif tall < 0.94 then "Capim2" else "CapimAlto",
		size = 0.9 + luck(ix, iz, 5) * 0.3,
		color = lighter(color, 1.32 + luck(ix, iz, 6) * 0.22, 0.02 + math.noise(x / 60, z / 60) * 0.12), -- manchas largas mais secas e mais verdes
	}
end

function Grama.load(): boolean
	local list = SeaMesh.pieces("Mata")
	return list.Capim1 ~= nil and list.Capim1.part:IsA("MeshPart")
end

-- cria uma moita. Devolve a peça e o centro dela em relação ao chão
function Grama.make(tile: Tile, parent: Instance): (BasePart, CFrame)
	local p, offset = SeaMesh.clone(SeaMesh.pieces("Mata")[tile.name], tile.size, parent)
	p.Name = "Grama"
	p.Color = tile.color
	p.CastShadow = false
	if p:IsA("MeshPart") then
		p.DoubleSided = true
	end
	p.CFrame = tile.frame * offset
	return p, offset
end

return Grama
