--!strict
-- Quebraveis (ModuleScript) — ServerScriptService > World > Quebraveis
-- Caixas de madeira que se despedaçam com as artes da Tripulação e voltam sozinhas depois de um tempo.

local ServerScriptService = game:GetService("ServerScriptService")
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local CrewEffect = DataManager.remote("CrewEffect", "RemoteEvent") :: RemoteEvent

local Quebraveis = {}
Quebraveis.Return = 26 -- segundos até a caixa voltar

type Crate = { model: Model, pos: Vector3, broken: boolean }
local crates: { Crate } = {}
local folder: Folder? = nil

local function home(): Folder
	local f = folder
	if not f then
		f = Instance.new("Folder")
		f.Name = "Quebraveis"
		f.Parent = workspace
		folder = f
	end
	return f :: Folder
end

local function part(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, solid: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = solid, solid, false
	p.Size, p.CFrame = size, cf
	p.Color, p.Material = color, material
	p.Parent = parent
	return p
end

-- `cf` = centro da caixa (3,5 studs de lado)
function Quebraveis.crate(cf: CFrame)
	local dark, plank = Color3.fromRGB(49, 37, 49), Color3.fromRGB(130, 77, 49)
	local m = Instance.new("Model")
	m.Name = "Carga"
	m.PrimaryPart = part(m, "Madeira", cf, Vector3.new(3.5, 3.5, 3.5), plank, Enum.Material.WoodPlanks, true)
	for y = -1, 1, 2 do
		part(m, "Aro", cf * CFrame.new(0, y * 1.35, 0), Vector3.new(3.68, 0.37, 3.68), dark, Enum.Material.Metal, false)
	end
	part(m, "Trava", cf * CFrame.new(0, 0, -1.8) * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(4.5, 0.32, 0.22), Color3.fromRGB(227, 172, 84), Enum.Material.Wood, false)
	m.Parent = home()
	table.insert(crates, { model = m, pos = cf.Position, broken = false })
end

-- quebra as caixas a até `radius` studs de `center`; devolve quantas
function Quebraveis.shatter(center: Vector3, radius: number): number
	local count = 0
	for _, crate in ipairs(crates) do
		if not crate.broken and (crate.pos - center).Magnitude <= radius then
			crate.broken = true
			count += 1
			crate.model.Parent = nil
			CrewEffect:FireAllClients("Break", crate.pos)
			task.delay(Quebraveis.Return, function()
				crate.broken = false
				crate.model.Parent = home()
			end)
		end
	end
	return count
end

return Quebraveis
