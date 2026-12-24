--!strict
-- VehicleFactory (ModuleScript) — ServerScriptService > World > Vehicles > VehicleFactory
-- Constrói o carro simples de peças (o cliente veste o modelo 3D por cima: ver CarMesh). Só o Chassis tem massa; o resto é Massless e preso nele com Weld, então nada se solta.
-- Frente = -Z. Os pneus são só visuais (CanCollide desligado): quem segura o carro é a suspensão do VehiclePhysics.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local VehicleConfig = require(Modules:WaitForChild("VehicleConfig"))
local VehiclePhysics = require(Modules:WaitForChild("VehiclePhysics"))

local VehicleFactory = {}

local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local BLACK, CHROME, GLASS = rgb(26, 28, 32), rgb(196, 200, 206), rgb(120, 160, 180)

function VehicleFactory.build(cfg: VehicleConfig.Vehicle, pad: CFrame, paint: Color3): Model
	local car = Instance.new("Model")
	car.Name = cfg.Id
	car:SetAttribute("VehicleId", cfg.Id)
	car:SetAttribute("Paint", paint)
	local base = pad * CF(0, VehiclePhysics.rideHeight(cfg), 0)
	local w, l = cfg.Width, cfg.Length

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Anchored = true -- parado na vaga não gasta física; solta quando alguém senta
	chassis.Size = V(w - 1.6, 1, l - 1)
	chassis.CFrame = base
	chassis.Color = BLACK
	chassis.Material = M.Metal
	chassis.CustomPhysicalProperties = PhysicalProperties.new(2, 0.2, 0.1)
	chassis.Parent = car
	car.PrimaryPart = chassis

	local function attach(p: BasePart, offset: CFrame, name: string, color: Color3, mat: Enum.Material, solid: boolean): Weld
		p.Name = name
		p.Anchored = false
		p.Massless = true
		p.CanCollide = solid
		p.CanTouch = false
		p.CanQuery = solid
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = base * offset
		p.CastShadow = math.max(p.Size.X, p.Size.Y, p.Size.Z) > 3
		local weld = Instance.new("Weld")
		weld.Name = "Mount"
		weld.Part0 = chassis
		weld.Part1 = p
		weld.C0 = offset
		weld.Parent = p
		p.Parent = car
		return weld
	end
	local function box(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, solid: boolean?): Part
		local p = Instance.new("Part")
		p.Size = size
		attach(p, offset, name, color, mat, solid == true)
		return p
	end
	local function ramp(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material): WedgePart
		local p = Instance.new("WedgePart")
		p.Size = size
		attach(p, offset, name, color, mat, false)
		return p
	end
	local function tube(name: string, thick: number, diameter: number, offset: CFrame, color: Color3, mat: Enum.Material): Part
		local p = box(name, V(thick, diameter, diameter), offset, color, mat)
		p.Shape = Enum.PartType.Cylinder
		return p
	end

	-- colisão: duas caixas invisíveis (lataria e cabine), iguais com ou sem o modelo 3D
	local ride = VehiclePhysics.rideHeight(cfg)
	local pickup = cfg.Body == "Picape"
	box("BodyCollider", V(w - 0.3, cfg.Belt - 1, l), CF(0, (cfg.Belt + 1) / 2 - ride, 0), paint, M.SmoothPlastic, true).Transparency = 1
	box("CabinCollider", V(w * 0.8, cfg.Height - cfg.Belt, l * (if pickup then 0.3 else 0.5)), CF(0, (cfg.Height + cfg.Belt) / 2 - ride, if pickup then -0.4 else l * 0.06), paint, M.SmoothPlastic, true).Transparency = 1

	-- carroceria: saia, portas, capô inclinado e traseira
	local sport = cfg.Body == "Esportivo"
	local belt = if sport then 2.1 elseif pickup then 3 else 2.7 -- altura da linha das portas
	local front, back = -l * 0.2, if pickup then l * 0.1 else l * 0.27 -- começo e fim da cabine
	for s = -1, 1, 2 do
		box("SidePanel", V(0.6, belt, back - front + 1.2), CF(s * (w / 2 - 0.3), belt / 2, (front + back) / 2), paint, M.SmoothPlastic)
		box("DoorHandle", V(0.15, 0.25, 0.9), CF(s * (w / 2 + 0.05), belt - 0.6, back - 1.6), CHROME, M.Metal)
		box("Mirror", V(0.9, 0.7, 0.5), CF(s * (w / 2 + 0.4), belt + 0.4, front + 0.6), paint, M.SmoothPlastic)
	end
	local nose = l / 2 + front
	box("Hood", V(w - 0.1, belt * 0.62, nose), CF(0, belt * 0.31, -l / 2 + nose / 2), paint, M.SmoothPlastic)
	ramp("HoodSlope", V(w - 0.5, belt * 0.38, nose), CF(0, belt * 0.81, -l / 2 + nose / 2), paint, M.SmoothPlastic)
	local tail = l / 2 - back
	if pickup then
		box("BedFloor", V(w - 0.4, 0.6, tail - 0.8), CF(0, 0.65, back + tail / 2 - 0.4), BLACK, M.DiamondPlate)
		for s = -1, 1, 2 do
			box("BedSide", V(0.6, belt, tail), CF(s * (w / 2 - 0.3), belt / 2, back + tail / 2), paint, M.SmoothPlastic)
		end
		box("Tailgate", V(w, belt, 0.6), CF(0, belt / 2, l / 2 - 0.3), paint, M.SmoothPlastic)
	else
		box("Trunk", V(w - 0.1, belt * (if sport then 0.95 else 1), tail), CF(0, belt / 2, back + tail / 2), paint, M.SmoothPlastic)
	end
	box("CabinFloor", V(w - 1.2, 0.3, back - front), CF(0, 0.3, (front + back) / 2), rgb(52, 48, 48), M.Fabric)
	box("Dashboard", V(w - 1.2, 0.9, 0.9), CF(0, belt - 0.4, front + 0.5), rgb(40, 40, 46), M.SmoothPlastic)
	tube("SteeringWheel", 0.2, 1.5, CF(-w * 0.22, belt + 0.1, front + 1.3) * CFrame.Angles(0, math.rad(90), math.rad(20)), BLACK, M.SmoothPlastic)

	-- parte de baixo: só entre as rodas e nas pontas, para formar as caixas de roda
	local axle, arch = cfg.Axle, cfg.WheelRadius + 0.4
	local low, lowTop = -1.15, 0.35
	local lowY, lowH = (low + lowTop) / 2, lowTop - low
	local tip = l / 2 - axle - arch
	box("LowerBody", V(w - 0.1, lowH, (axle - arch) * 2), CF(0, lowY, 0), paint, M.SmoothPlastic)
	box("SideSkirt", V(w + 0.15, 0.4, (axle - arch) * 2 + 0.2), CF(0, low + 0.1, 0), BLACK, M.Metal)
	for s = -1, 1, 2 do
		box("LowerTip", V(w - 0.1, lowH, tip), CF(0, lowY, s * (l / 2 - tip / 2)), paint, M.SmoothPlastic)
		for x = -1, 1, 2 do
			box("ArchTrim", V(0.4, 0.3, arch * 2 - 0.6), CF(x * (w / 2 + 0.05), lowTop + 0.05, s * axle), BLACK, M.Metal)
			for k = -1, 1, 2 do -- cantos do arco
				ramp("ArchCorner", V(0.5, 0.75, 0.75), CF(x * (w / 2 - 0.3), lowTop - 0.37, s * axle + k * (arch - 0.37)) * CFrame.Angles(math.rad(180), if k > 0 then 0 else math.pi, 0), paint, M.SmoothPlastic)
			end
		end
	end

	-- vidros e teto
	local top = 5.4
	local windshield = box("Windshield", V(w - 1, (if sport then 1.9 else top - belt + 0.6), 0.2), CF(0, if sport then belt + 0.8 else (top + belt) / 2, front + (if sport then 0.5 else 0.7)) * CFrame.Angles(math.rad(24), 0, 0), GLASS, M.Glass)
	windshield.Transparency = 0.6
	if sport then
		box("RollBar", V(w - 1.4, 0.4, 0.5), CF(0, belt + 1.7, back - 0.3), BLACK, M.Metal)
		for s = -1, 1, 2 do
			box("RollPost", V(0.4, 1.7, 0.5), CF(s * (w / 2 - 0.9), belt + 0.85, back - 0.3), BLACK, M.Metal)
			box("SpoilerPost", V(0.3, 1.2, 0.6), CF(s * w * 0.3, belt + 0.6, l / 2 - 1), BLACK, M.Metal)
		end
		box("Spoiler", V(w - 0.4, 0.25, 1.6), CF(0, belt + 1.25, l / 2 - 0.9) * CFrame.Angles(math.rad(6), 0, 0), paint, M.SmoothPlastic)
	else
		local roofLength = back - front - 1.6
		box("Roof", V(w - 0.8, 0.4, roofLength), CF(0, top + 0.1, (front + back) / 2 + 0.8), paint, M.SmoothPlastic)
		for s = -1, 1, 2 do
			box("RoofPillar", V(0.4, top - belt, 0.5), CF(s * (w / 2 - 0.6), (top + belt) / 2, back - 0.3), paint, M.SmoothPlastic)
			box("WindshieldPillar", V(0.35, top - belt + 0.6, 0.35), CF(s * (w / 2 - 0.5), (top + belt) / 2, front + 0.7) * CFrame.Angles(math.rad(24), 0, 0), paint, M.SmoothPlastic)
		end
		box("RearGlass", V(w - 1.4, top - belt, 0.2), CF(0, (top + belt) / 2, back - 0.2), GLASS, M.Glass).Transparency = 0.6
	end

	-- para-choques, grade, faróis, lanternas e placa
	for s = -1, 1, 2 do
		box("Bumper", V(w + 0.2, 0.9, 0.8), CF(0, -0.75, s * (l / 2 + 0.1)), BLACK, M.Metal)
		local lamp = box("Headlight", V(1.5, 0.7, 0.3), CF(s * (w / 2 - 1.2), belt * 0.42, -l / 2 - 0.1), rgb(255, 244, 214), M.Neon)
		local beam = Instance.new("SpotLight")
		beam.Name = "Beam"
		beam.Face = Enum.NormalId.Front
		beam.Color = rgb(255, 240, 206)
		beam.Range, beam.Angle, beam.Brightness = 55, 70, 2.5
		beam.Enabled = false -- acende com motorista
		beam.Parent = lamp
		box("Taillight", V(1.5, 0.6, 0.3), CF(s * (w / 2 - 1.2), belt * 0.62, l / 2 + 0.1), rgb(210, 24, 30), M.Neon)
	end
	box("Grille", V(w * 0.42, 0.8, 0.2), CF(0, belt * 0.36, -l / 2 - 0.08), CHROME, M.DiamondPlate)
	box("Plate", V(2.2, 0.7, 0.15), CF(0, belt * 0.3, l / 2 + 0.12), rgb(238, 236, 226), M.SmoothPlastic)

	-- bancos: motorista à esquerda
	for i, at in ipairs({ cfg.Seat, cfg.PassengerSeat }) do
		local spot = at - V(0, ride, 0)
		local seat = (if i == 1 then Instance.new("VehicleSeat") else Instance.new("Seat")) :: any
		seat.Size = V(2.2, 0.6, 2.2)
		attach(seat, CF(spot), if i == 1 then "DriverSeat" else "PassengerSeat", rgb(62, 50, 46), M.Leather, false)
		if i == 1 then
			seat.HeadsUpDisplay = false
			seat.MaxSpeed, seat.Torque, seat.TurnSpeed = 0, 0, 0 -- quem move o carro é o VehiclePhysics
		end
		box("SeatBack", V(2.2, 2.8, 0.5), CF(spot + V(0, 1.45, 1.3)) * CFrame.Angles(math.rad(8), 0, 0), rgb(62, 50, 46), M.Leather)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = if i == 1 then "Dirigir" else "Ir de carona"
		prompt.ObjectText = cfg.Name
		prompt.KeyboardKeyCode = VehicleConfig.EnterKey
		prompt.MaxActivationDistance = VehicleConfig.PromptDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = seat
	end

	-- rodas e molas
	for i, mount in ipairs(VehiclePhysics.mounts(cfg)) do
		local center = CF(mount + V(0, -(VehiclePhysics.rideHeight(cfg) - 0.3 - cfg.WheelRadius), 0))
		local r = cfg.WheelRadius
		tube("Wheel" .. i, 1.3, r * 2, center, rgb(24, 24, 26), M.Rubber)
		local wheel = car:FindFirstChild("Wheel" .. i) :: Part
		local function onWheel(name: string, thick: number, diameter: number, turn: CFrame, color: Color3)
			local p = tube(name, thick, diameter, center, color, M.Metal)
			local weld = p:FindFirstChild("Mount") :: Weld
			weld.Part0, weld.C0 = wheel, turn
			p.CFrame = wheel.CFrame * turn
			return p
		end
		onWheel("Rim", 1.36, r * 1.25, CF(), CHROME)
		for k = 0, 1 do -- raios: sem eles não dá para ver a roda girando
			local spoke = onWheel("Spoke", 1.42, 1, CFrame.Angles(k * math.pi / 2, 0, 0), BLACK)
			spoke.Shape = Enum.PartType.Block
			spoke.Size = V(1.42, r * 1.15, 0.35)
		end
		local a = Instance.new("Attachment")
		a.Name = "Mount" .. i
		a.Position = mount
		a.Parent = chassis
		local force = Instance.new("VectorForce")
		force.Name = "Suspension" .. i
		force.Attachment0 = a
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.ApplyAtCenterOfMass = false
		force.Force = Vector3.zero
		force.Parent = chassis
	end
	return car
end

return VehicleFactory
