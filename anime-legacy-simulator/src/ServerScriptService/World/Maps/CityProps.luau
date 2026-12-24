--!strict
-- CityProps (ModuleScript) — ServerScriptService > World > Maps > CityProps
-- Mobiliário urbano: poste, semáforo, árvore, banco, lixeira, hidrante, canteiro, ponto de ônibus, fonte e portão.
-- A FRENTE é o lado -Z. Os PointLights não fazem sombra, para pesar pouco.

local Kit = require(script.Parent.Parent:WaitForChild("MapKit"))

local CityProps = {}

local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local block, ghost, disc, blob = Kit.block, Kit.ghost, Kit.disc, Kit.blob
local IRON = rgb(72, 80, 92)

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- o braço aponta para -Z (a rua)
function CityProps.lamp(parent: Instance, cf: CFrame)
	local m = model(parent, "StreetLamp")
	disc(m, "LampBase", 1.2, 1.8, cf, IRON, M.Metal)
	disc(m, "LampPole", 18, 0.7, cf, IRON, M.Metal)
	ghost(block(m, "LampArm", V(0.45, 0.45, 7), cf * CF(0, 17.8, -3.3), IRON, M.Metal))
	ghost(block(m, "LampHead", V(1.8, 0.5, 3.4), cf * CF(0, 17.7, -6.6), IRON, M.Metal))
	local bulb = ghost(block(m, "LampGlow", V(1.4, 0.25, 2.8), cf * CF(0, 17.35, -6.6), rgb(255, 226, 176), M.Neon))
	Kit.pointLight(bulb, rgb(255, 206, 140), 32, 1.5)
end

function CityProps.trafficLight(parent: Instance, cf: CFrame)
	local m = model(parent, "TrafficLight")
	disc(m, "SignalPole", 15, 0.7, cf, IRON, M.Metal)
	ghost(block(m, "SignalArm", V(0.4, 0.4, 11), cf * CF(0, 14.6, -5.4), IRON, M.Metal))
	ghost(block(m, "SignalBox", V(1.7, 4.4, 1.3), cf * CF(0, 13.4, -10.4), rgb(28, 30, 34), M.Metal))
	for i, color in ipairs({ rgb(255, 64, 54), rgb(120, 92, 40), rgb(40, 84, 60) }) do
		ghost(block(m, "SignalLight", V(1, 1, 0.2), cf * CF(0, 14.8 - (i - 1) * 1.35, -11.1), color, if i == 1 then M.Neon else M.SmoothPlastic))
	end
end

function CityProps.tree(parent: Instance, pos: Vector3, s: number, leaf: Color3)
	local m = model(parent, "StreetTree")
	ghost(block(m, "TreeGrate", V(5, 0.15, 5), CF(pos + V(0, 0.08, 0)), rgb(78, 60, 46), M.Ground))
	disc(m, "Trunk", 9 * s, 1.2 * s, CF(pos), rgb(104, 78, 60), M.Wood)
	for i = 0, 2 do
		local a = i * 2.1 + pos.X
		blob(m, "Leaves", V(8, 6.6, 8) * s, CF(pos + V(math.cos(a) * 2 * s, (9.5 + i * 1.6) * s, math.sin(a) * 2 * s)), Kit.shade(leaf, i * 0.08 - 0.06))
	end
end

function CityProps.bench(parent: Instance, cf: CFrame)
	local m = model(parent, "Bench")
	block(m, "BenchSeat", V(7, 0.4, 2), cf * CF(0, 1.8, 0), rgb(160, 108, 68), M.WoodPlanks)
	ghost(block(m, "BenchBack", V(7, 1.8, 0.35), cf * CF(0, 3.1, 1) * CFrame.Angles(math.rad(10), 0, 0), rgb(160, 108, 68), M.WoodPlanks))
	for x = -1, 1, 2 do
		ghost(block(m, "BenchLeg", V(0.4, 1.7, 1.8), cf * CF(x * 2.8, 0.85, 0), IRON, M.Metal))
	end
end

function CityProps.bin(parent: Instance, pos: Vector3)
	disc(parent, "TrashBin", 3, 1.9, CF(pos), rgb(62, 92, 84), M.Metal)
	ghost(disc(parent, "TrashLid", 0.4, 2.2, CF(pos + V(0, 3, 0)), IRON, M.Metal))
end

function CityProps.hydrant(parent: Instance, pos: Vector3)
	disc(parent, "Hydrant", 2.4, 1.1, CF(pos), rgb(212, 60, 48), M.Metal)
	ghost(block(parent, "HydrantCap", V(2, 0.7, 0.7), CF(pos + V(0, 1.6, 0)), rgb(230, 196, 90), M.Metal))
end

function CityProps.planter(parent: Instance, cf: CFrame, flower: Color3)
	block(parent, "Planter", V(8, 1.8, 2.6), cf * CF(0, 0.9, 0), rgb(176, 170, 164), M.Concrete)
	for i = -1, 1 do
		blob(parent, "PlanterBush", V(3, 2, 2.4), cf * CF(i * 2.4, 2.2, 0), rgb(82, 140, 84))
		blob(parent, "PlanterFlower", V(1, 0.8, 1), cf * CF(i * 2.4 + 0.6, 3.1, -0.4), flower, M.SmoothPlastic)
	end
end

function CityProps.busStop(parent: Instance, cf: CFrame)
	local m = model(parent, "BusStop")
	for x = -1, 1, 2 do
		block(m, "StopPost", V(0.5, 9, 0.5), cf * CF(x * 5.6, 4.5, 1.8), IRON, M.Metal)
	end
	block(m, "StopRoof", V(13, 0.5, 5.4), cf * CF(0, 9.2, 0), rgb(210, 98, 70), M.Metal)
	local glass = block(m, "StopGlass", V(11, 6, 0.3), cf * CF(0, 5, 1.9), rgb(170, 210, 224), M.Glass)
	glass.Transparency = 0.55
	block(m, "StopSeat", V(9, 0.5, 1.6), cf * CF(0, 2, 0.9), rgb(160, 108, 68), M.WoodPlanks)
	ghost(block(m, "StopPanel", V(0.4, 5, 3), cf * CF(6, 5, 0), rgb(255, 226, 180), M.Neon)).Transparency = 0.2
end

function CityProps.fountain(parent: Instance, pos: Vector3)
	local m = model(parent, "Fountain")
	disc(m, "Basin", 2, 26, CF(pos), rgb(196, 190, 182), M.Marble)
	ghost(disc(m, "BasinWater", 0.3, 23.4, CF(pos + V(0, 1.9, 0)), rgb(18, 62, 118), M.Glass)).Transparency = 0.25
	disc(m, "Pedestal", 6, 3.4, CF(pos), rgb(206, 200, 192), M.Marble)
	disc(m, "Bowl", 0.9, 11, CF(pos + V(0, 6, 0)), rgb(206, 200, 192), M.Marble)
	-- a peça do alto é o símbolo da cidade: um sol nascendo atrás de uma onda
	ghost(disc(m, "SunDisc", 0.8, 5, CF(pos + V(0, 11, 0)) * CFrame.Angles(math.rad(90), 0, 0) * CF(0, -0.4, 0), rgb(255, 176, 80), M.Neon))
	ghost(Kit.wedge(m, "WaveCrest", V(1.6, 3.4, 5.4), CF(pos + V(0, 8.6, 0)) * CFrame.Angles(0, math.rad(90), 0), rgb(60, 150, 180), M.Marble))
end

-- Portão de viagem. Devolve a peça que leva ao outro mapa (atributo TravelTo)
function CityProps.gate(parent: Instance, cf: CFrame, target: string, text: string): BasePart
	local m = model(parent, "TravelGate")
	for x = -1, 1, 2 do
		block(m, "GatePillar", V(2, 13, 2), cf * CF(x * 5, 6.5, 0), rgb(196, 190, 182), M.Marble)
		ghost(block(m, "GateLine", V(0.4, 11, 0.3), cf * CF(x * 5, 6.5, -1.1), rgb(255, 170, 80), M.Neon))
	end
	block(m, "GateTop", V(14, 2, 2.6), cf * CF(0, 14, 0), rgb(196, 190, 182), M.Marble)
	local door = block(m, "GateDoor", V(8, 12, 0.8), cf * CF(0, 6.6, 0), rgb(255, 178, 96), M.Neon)
	door.CanCollide = false
	door.Transparency = 0.45
	door:SetAttribute("TravelTo", target)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(260, 60)
	bb.StudsOffset = V(0, 11, 0)
	bb.MaxDistance = 160
	bb.Parent = door
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Fondamento
	t.TextScaled = true
	t.TextColor3 = rgb(255, 232, 200)
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = bb
	return door
end

return CityProps
