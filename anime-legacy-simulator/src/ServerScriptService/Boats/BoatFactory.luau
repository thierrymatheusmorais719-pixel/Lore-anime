--!strict
-- BoatFactory (ModuleScript) — ServerScriptService > Boats > BoatFactory
-- Barco simples de peças, com a colisão, os bancos e os motores. O cliente veste o modelo 3D por cima (CarMesh).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BoatConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("BoatConfig"))

local BoatFactory = {}
local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local WOOD, DARK, SAIL = rgb(150, 104, 66), rgb(88, 58, 40), rgb(240, 232, 210)

-- waterline: ponto na superfície da água, no meio do barco, olhando para a frente (-Z)
function BoatFactory.build(waterline: CFrame, paint: Color3): Model
	local boat = Instance.new("Model")
	boat.Name = "Boat"
	boat:SetAttribute("VehicleId", BoatConfig.Id)
	boat:SetAttribute("Paint", paint)
	boat:SetAttribute("SkinHeight", BoatConfig.Float)
	local base = waterline * CF(0, BoatConfig.Float, 0)
	local L, W = BoatConfig.Length, BoatConfig.Width

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Anchored = true
	chassis.Size = V(W * 0.8, 1.8, L * 0.86)
	chassis.CFrame = base
	chassis.Transparency = 1
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1, 0.1, 0)
	chassis.Parent = boat
	boat.PrimaryPart = chassis

	local function add(p: BasePart, name: string, offset: CFrame, color: Color3, mat: Enum.Material, solid: boolean)
		p.Name = name
		p.Anchored, p.Massless = false, true
		p.CanCollide, p.CanTouch, p.CanQuery = solid, false, solid
		p.Color, p.Material = color, mat
		p.CFrame = base * offset
		local weld = Instance.new("Weld")
		weld.Name = "Mount"
		weld.Part0, weld.Part1, weld.C0 = chassis, p, offset
		weld.Parent = p
		p.Parent = boat
	end
	local function box(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, solid: boolean)
		local p = Instance.new("Part")
		p.Size = size
		add(p, name, offset, color, mat, solid)
	end
	for side = -1, 1, 2 do
		box("Side", V(0.6, 3, L * 0.8), CF(side * W * 0.46, 0.7, 0.8), paint, M.WoodPlanks, true)
	end
	box("Deck", V(W * 0.86, 0.4, L * 0.84), CF(0, -0.1, 0.4), WOOD, M.WoodPlanks, false)
	box("Bow", V(W * 0.5, 3, 4), CF(0, 0.7, -L * 0.46) * CFrame.Angles(0, math.rad(45), 0), DARK, M.Wood, false)
	box("Stern", V(W * 0.9, 3.4, 0.6), CF(0, 0.9, L * 0.43), DARK, M.Wood, true)
	box("Mast", V(0.7, 19, 0.7), CF(0, 9.4, -1.5), DARK, M.Wood, false)
	box("Sail", V(11.6, 11, 0.2), CF(0, 11.4, -2), SAIL, M.Fabric, false)

	for i, at in ipairs({ V(0, 1, 8), V(-2.2, 1, 3.4), V(2.2, 1, 3.4), V(0, 1, -6) }) do
		local seat = (if i == 1 then Instance.new("VehicleSeat") else Instance.new("Seat")) :: any
		seat.Size = V(2.4, 0.5, 2)
		add(seat, if i == 1 then "DriverSeat" else "Seat" .. i, CF(at), DARK, M.Wood, false)
		if i == 1 then
			seat.HeadsUpDisplay = false
			seat.MaxSpeed, seat.Torque, seat.TurnSpeed = 0, 0, 0 -- quem move o barco é o BoatClient
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = if i == 1 then "Pilotar" else "Ir de carona"
		prompt.ObjectText = BoatConfig.Name
		prompt.KeyboardKeyCode = Enum.KeyCode.T
		prompt.MaxActivationDistance = BoatConfig.PromptDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = seat
	end

	-- motores: velocidade (com força limitada, para as pedras segurarem o barco) e direção
	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = chassis
	local mass = chassis:GetMass()
	local push = Instance.new("LinearVelocity")
	push.Name = "Push"
	push.Attachment0 = center
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	push.MaxAxesForce = V(mass * 90, mass * 600, mass * 90)
	push.VectorVelocity = Vector3.zero
	push.Parent = chassis
	local steer = Instance.new("AlignOrientation")
	steer.Name = "Steer"
	steer.Mode = Enum.OrientationAlignmentMode.OneAttachment
	steer.Attachment0 = center
	steer.MaxTorque = mass * 9000
	steer.Responsiveness = 14
	steer.CFrame = base.Rotation
	steer.Parent = chassis
	return boat
end

return BoatFactory
