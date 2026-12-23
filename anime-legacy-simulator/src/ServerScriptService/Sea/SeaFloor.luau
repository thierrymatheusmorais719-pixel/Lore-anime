--!strict
-- SeaFloor (ModuleScript) — ServerScriptService > Sea > SeaFloor
-- Fundo de areia do mar aberto e o Rochedo do Kraken (pedras de Terrain em volta da toca, com um lugar para ficar em pé).

local Modules = game:GetService("ReplicatedStorage"):WaitForChild("Modules")
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaLifeConfig = require(Modules:WaitForChild("SeaLifeConfig"))
local V = Vector3.new

local SeaFloor = {}

function SeaFloor.build(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "SeaFloor"
	local edge, plate = SeaConfig.Half + 300, 2000
	for x = -edge, edge - 1, plate do
		for z = -edge, edge - 1, plate do
			local sx, sz = math.min(plate, edge - x), math.min(plate, edge - z)
			local p = Instance.new("Part")
			p.Name = "Sand"
			p.Size = V(sx, 4, sz)
			p.Position = V(x + sx / 2, SeaConfig.Water - SeaConfig.Depth - 1, z + sz / 2)
			p.Anchored = true
			p.Material = Enum.Material.Sand
			p.Color = Color3.fromRGB(150, 146, 118)
			p.CastShadow = false
			p.Parent = folder
		end
	end
	folder.Parent = parent
end

function SeaFloor.rock()
	local terrain, rng = workspace.Terrain, Random.new(9)
	local at, lair, floor = SeaLifeConfig.Kraken.Rock, SeaLifeConfig.Kraken.Lair, SeaConfig.Water - SeaConfig.Depth
	local rock, basalt = Enum.Material.Rock, Enum.Material.Basalt
	local top = SeaConfig.Water + 24 -- acima das ondas da tempestade quase sempre
	terrain:FillCylinder(CFrame.new(at.X, (top + floor) / 2, at.Z), top - floor, 24, rock) -- pedra chata
	for i = 1, 9 do
		local a = i / 9 * 2 * math.pi
		terrain:FillBall(V(at.X + math.cos(a) * 21, SeaConfig.Water + rng:NextNumber(-6, 8), at.Z + math.sin(a) * 21), rng:NextNumber(9, 14), rock)
	end
	for i = 1, 11 do -- presas de pedra num arco aberto para o sul
		local a = math.rad(118 + i / 11 * 304)
		local d = rng:NextNumber(205, 250)
		local base = V(lair.X + math.cos(a) * d, floor, lair.Z + math.sin(a) * d)
		local height = rng:NextNumber(70, 125)
		local lean = V(-math.cos(a), 0, -math.sin(a)) * height * 0.22
		for k = 0, 5 do
			terrain:FillBall(base + V(0, height * k / 5, 0) + lean * (k / 5) ^ 2, 15 - k * 2.2, if k < 3 then basalt else rock)
		end
	end
end

return SeaFloor
