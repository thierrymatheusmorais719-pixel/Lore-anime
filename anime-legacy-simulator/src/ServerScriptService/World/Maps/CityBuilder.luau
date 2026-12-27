--!strict
-- CityBuilder (ModuleScript) — ServerScriptService > World > Maps > CityBuilder
-- Monta a cidade de um MapConfig.Map e devolve a pasta pronta:
--   Terrain (rua, calçada, faixas) | Structures/<quadra> | Props/<quadra> | Spawns | Vehicles (o VehicleService preenche)
-- Os Props ficam separados por quadra, com o atributo Center, para o CityLod esconder as que estão longe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MapConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("MapConfig"))
local SeaConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SeaConfig"))
local Kit = require(script.Parent.Parent:WaitForChild("MapKit"))
local CityKit = require(script.Parent:WaitForChild("CityKit"))
local CityProps = require(script.Parent:WaitForChild("CityProps"))

local CityBuilder = {}

local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local block, ghost = Kit.block, Kit.ghost
local CURB = 0.6 -- altura da calçada

local TOWERS: { CityKit.Style } = {
	{ wall = rgb(214, 208, 198), mat = M.Concrete, trim = rgb(236, 230, 220), accent = rgb(226, 98, 70), column = 1.2, band = 1.6 },
	{ wall = rgb(96, 112, 132), mat = M.Metal, trim = rgb(188, 198, 210), accent = rgb(70, 160, 190), column = 0.9, band = 1.2 },
	{ wall = rgb(188, 158, 128), mat = M.Limestone, trim = rgb(230, 212, 184), accent = rgb(90, 140, 96), column = 1.8, band = 2.2 },
}
local BRICKS: { CityKit.Style } = {
	{ wall = rgb(158, 84, 66), mat = M.Brick, trim = rgb(226, 214, 196), accent = rgb(58, 118, 108), column = 3, band = 3.8 },
	{ wall = rgb(120, 78, 72), mat = M.Brick, trim = rgb(206, 190, 170), accent = rgb(232, 170, 66), column = 2.6, band = 3.4 },
	{ wall = rgb(196, 142, 98), mat = M.Brick, trim = rgb(240, 228, 206), accent = rgb(176, 62, 70), column = 2.8, band = 3.6 },
}
local HOUSES = { rgb(236, 224, 200), rgb(170, 200, 204), rgb(232, 186, 160), rgb(200, 212, 176) }
local ROOFS = { rgb(120, 62, 56), rgb(70, 78, 96), rgb(96, 74, 62) }
local LEAVES = { rgb(104, 164, 88), rgb(226, 150, 84), rgb(128, 176, 96) }

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

function CityBuilder.build(map: MapConfig.Map, parent: Instance): Folder
	local rng = Random.new(77)
	local center, pitch, road = map.Center, map.Pitch, map.Road
	local n = #map.Layout
	local half = MapConfig.half(map)
	local size = pitch - road -- lado da quadra, com calçada
	local lot = size - map.Sidewalk * 2
	local root = folder(parent, map.Id)
	local terrain, structures, props, spawns = folder(root, "Terrain"), folder(root, "Structures"), folder(root, "Props"), folder(root, "Spawns")
	folder(root, "Vehicles")
	root:SetAttribute("Center", center)
	root:SetAttribute("Half", half)

	----------------------------------------------------------------------------
	-- CHÃO: uma única placa de asfalto sobre o cais, e a barreira na borda
	----------------------------------------------------------------------------
	local plate = half * 2 + 16
	block(terrain, "Asphalt", V(plate, 4, plate), CF(center - V(0, 2, 0)), rgb(70, 72, 78), M.Asphalt)
	block(terrain, "Quay", V(plate + 6, 40, plate + 6), CF(center - V(0, 24, 0)), rgb(138, 134, 130), M.Concrete)
	local floor = SeaConfig.Bed - 2 -- o cais desce até a areia
	block(terrain, "QuayRoot", V(plate - 4, center.Y - 44 - floor, plate - 4), CF(center.X, (center.Y - 44 + floor) / 2, center.Z), rgb(104, 104, 106), M.Rock)
	local edge = half + 5
	for side = 0, 3 do
		local turn = CF(center) * CFrame.Angles(0, side * math.pi / 2, 0)
		-- cada lado tem uma saída no meio, onde a avenida encontra a estrada da ilha
		local gap = road / 2
		CityKit.barrier(terrain, (turn * CF(-edge, 0, -edge)).Position, (turn * CF(-gap, 0, -edge)).Position)
		CityKit.barrier(terrain, (turn * CF(gap, 0, -edge)).Position, (turn * CF(edge, 0, -edge)).Position)
	end

	----------------------------------------------------------------------------
	-- RUAS: faixa dupla no meio, tracejado e faixa de pedestre
	----------------------------------------------------------------------------
	local YELLOW, WHITE = rgb(236, 184, 72), rgb(232, 232, 228)
	local function paint(name: string, w: number, l: number, cf: CFrame, color: Color3)
		local p = ghost(block(terrain, name, V(w, 0.08, l), cf * CF(0, 0.05, 0), color, M.SmoothPlastic))
		p.CastShadow = false
	end
	for axis = 0, 1 do
		local turn = CF(center) * CFrame.Angles(0, axis * math.pi / 2, 0)
		for i = 0, n do
			local x = (i - n / 2) * pitch
			for j = 1, n do
				local z = (j - (n + 1) / 2) * pitch
				for s = -1, 1, 2 do
					paint("CenterLine", 0.4, size - 14, turn * CF(x + s * 0.5, 0, z), YELLOW)
					for k = -2, 2 do
						paint("LaneDash", 0.45, 6, turn * CF(x + s * road / 4, 0, z + k * 14), WHITE)
					end
					for k = -3, 3 do -- faixa de pedestre nas duas pontas
						paint("Crosswalk", 3, 6, turn * CF(x + k * 5.6, 0, z + s * (size / 2 - 3.5)), WHITE)
					end
				end
			end
		end
	end

	----------------------------------------------------------------------------
	-- QUADRAS
	----------------------------------------------------------------------------
	local pads = 0
	for row = 1, n do
		for col = 1, n do
			local kind = string.sub(map.Layout[row], col, col)
			local spot = center + V((col - (n + 1) / 2) * pitch, 0, (row - (n + 1) / 2) * pitch)
			local name = string.format("Quadra_%d_%d", row, col)
			local built, detail = folder(structures, name), folder(props, name)
			detail:SetAttribute("Center", spot)
			local top = spot + V(0, CURB, 0)

			block(terrain, "Sidewalk", V(size, CURB, size), CF(spot + V(0, CURB / 2, 0)), rgb(178, 174, 168), M.Pavement)
			for side = 0, 3 do -- meio-fio claro
				local turn = CF(top) * CFrame.Angles(0, side * math.pi / 2, 0)
				ghost(block(terrain, "Curb", V(size, 0.12, 1), turn * CF(0, 0.05, -size / 2 + 0.5), rgb(214, 210, 202), M.Concrete))
				-- na calçada: postes, árvores, bancos e miudezas
				local line = -size / 2 + 2.6
				for s = -1, 1, 2 do
					CityProps.lamp(detail, turn * CF(s * size * 0.27, 0, line))
				end
				if kind ~= "G" or side ~= 0 then
					for _, x in ipairs({ -33, 0, 33 }) do
						CityProps.tree(detail, (turn * CF(x, 0, line + 0.8)).Position, rng:NextNumber(0.85, 1.1), LEAVES[rng:NextInteger(1, 3)])
					end
					if side == 1 then
						CityProps.busStop(detail, turn * CF(12, 0, line + 2))
					else
						CityProps.bench(detail, turn * CF(10, 0, line + 2.4))
					end
					CityProps.bin(detail, (turn * CF(18.5, 0, line)).Position)
					if side == 2 then
						CityProps.hydrant(detail, (turn * CF(-12, 0, line)).Position)
					end
				end
			end
			for s = 0, 1 do -- semáforos em duas esquinas opostas
				CityProps.trafficLight(detail, CF(top) * CFrame.Angles(0, s * math.pi, 0) * CF(size / 2 - 2, 0, -size / 2 + 2))
			end

			-- a frente dos prédios fica para as ruas de cima e de baixo
			local function corners(place: (CFrame, number) -> ())
				for i = 0, 3 do
					local fz = if i < 2 then 0 else math.pi
					place(CF(top) * CFrame.Angles(0, fz, 0) * CF((i % 2 - 0.5) * 38, 0, -lot / 2 + 17), i)
				end
			end
			if kind == "T" then
				corners(function(cf)
					CityKit.tower(built, cf, rng:NextInteger(28, 33), 32, rng:NextInteger(5, 12), TOWERS[rng:NextInteger(1, 3)], rng)
				end)
			elseif kind == "B" then
				corners(function(cf)
					CityKit.tower(built, cf, 34, 30, rng:NextInteger(2, 4), BRICKS[rng:NextInteger(1, 3)], rng)
				end)
			elseif kind == "S" then
				block(terrain, "Lawn", V(lot, 0.3, lot), CF(top + V(0, 0.1, 0)), rgb(112, 164, 92), M.Grass)
				corners(function(cf, i)
					CityKit.house(built, cf * CF(0, 0.2, 3), HOUSES[i + 1], ROOFS[rng:NextInteger(1, 3)])
					block(terrain, "Walkway", V(4, 0.15, 9), cf * CF(0, 0.3, -13.5), rgb(196, 188, 176), M.Cobblestone)
				end)
				CityKit.wall(built, top + V(-lot / 2, 0, 0), top + V(lot / 2, 0, 0), 5, rgb(168, 104, 84))
			elseif kind == "M" then
				local cloths = { rgb(214, 74, 66), rgb(66, 140, 158), rgb(236, 170, 66) }
				for i = -2, 2 do
					for s = 0, 1 do
						CityKit.stall(built, CF(top) * CFrame.Angles(0, s * math.pi, 0) * CF(i * 15, 0, -11) * CFrame.Angles(0, math.pi, 0), cloths[(i + s + 2) % 3 + 1], cloths[(i + 3) % 3 + 1])
					end
				end
				for s = 0, 1 do
					CityKit.tower(built, CF(top) * CFrame.Angles(0, s * math.pi, 0) * CF(0, 0, 25) * CFrame.Angles(0, math.pi, 0), 60, 18, 2, BRICKS[s + 1], rng)
				end
			elseif kind == "P" then
				block(terrain, "Plaza", V(lot, 0.2, lot), CF(top + V(0, 0.08, 0)), rgb(206, 190, 170), M.Cobblestone)
				CityProps.fountain(detail, top)
				for i = 0, 3 do
					local turn = CF(top) * CFrame.Angles(0, i * math.pi / 2, 0)
					block(terrain, "Lawn", V(24, 0.5, 24), turn * CF(23, 0.25, -23), rgb(112, 164, 92), M.Grass)
					CityProps.tree(detail, (turn * CF(26, 0.4, -26)).Position, 1.5, LEAVES[i % 3 + 1])
					CityProps.planter(detail, turn * CF(17, 0, -8.4), rgb(240, 130, 110))
					CityProps.bench(detail, turn * CF(0, 0, -17.5) * CFrame.Angles(0, math.pi, 0))
				end
				local arrive = ghost(block(spawns, "Spawn", V(12, 1, 12), CF(top + V(0, 0.2, 28)), rgb(255, 178, 96), M.SmoothPlastic))
				arrive.Transparency = 1
				CityProps.gate(spawns, CF(top + V(-30, 0, 0)) * CFrame.Angles(0, math.rad(-90), 0), map.GateIsland, "Voltar para as ilhas")
			elseif kind == "G" then
				-- vagas de frente para a rua de cima
				block(terrain, "Parking", V(lot, 0.12, lot), CF(top + V(0, 0.03, 0)), rgb(92, 94, 100), M.Concrete)
				CityKit.garage(built, CF(top + V(0, 0, 12)), 72, 26)
				for i = 0, 5 do
					local pad = CF(top) * CF(-27.5 + i * 11, 0.1, 12)
					paint("ParkingLine", 0.4, 22, pad * CF(-5.5, 0, 0), WHITE)
					if i == 5 then
						paint("ParkingLine", 0.4, 22, pad * CF(5.5, 0, 0), WHITE)
					end
					if map.VehiclesEnabled then
						pads += 1
						local p = ghost(block(spawns, "VehicleSpawn" .. pads, V(9, 0.2, 18), pad, rgb(255, 255, 255), M.SmoothPlastic))
						p.Transparency = 1
						p:SetAttribute("VehicleSlot", pads)
					end
				end
				-- entrada e saída, entre os dois postes
				ghost(block(terrain, "DrivewayMark", V(44, 0.1, 8.5), CF(top + V(0, 0.06, -size / 2 + 4.8)), rgb(110, 112, 118), M.Concrete))
			end
		end
	end
	return root
end

return CityBuilder
