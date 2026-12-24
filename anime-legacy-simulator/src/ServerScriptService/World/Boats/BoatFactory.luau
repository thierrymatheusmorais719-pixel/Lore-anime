--!strict
-- BoatFactory (ModuleScript) — ServerScriptService > World > Boats > BoatFactory
-- Barco simples de peças, com a colisão, os bancos e os motores. O cliente veste o modelo 3D por cima (CarMesh).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BoatConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("BoatConfig"))

local BoatFactory = {}
local V, CF, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local WOOD, DARK, SAIL = rgb(150, 104, 66), rgb(88, 58, 40), rgb(240, 232, 210)

-- waterline: ponto na superfície da água, no meio do barco, olhando para a frente (-Z)
function BoatFactory.build(cfg: BoatConfig.Boat, waterline: CFrame, paint: Color3): Model
	local boat = Instance.new("Model")
	boat.Name = "Boat"
	boat:SetAttribute("VehicleId", cfg.Id)
	boat:SetAttribute("Paint", paint)
	if cfg.Creature then
		boat:SetAttribute("Creature", cfg.Creature) -- quem desenha é o MountClient
	else
		boat:SetAttribute("SkinHeight", cfg.Float)
	end
	local base = waterline * CF(0, cfg.Float, 0)
	local down = V(0, cfg.Float, 0) -- as medidas da ficha partem da linha d'água
	local L, W = cfg.Length, cfg.Width

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Anchored = true
	chassis.Size = cfg.Hull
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
	for _, b in ipairs(cfg.Blocks) do
		if b.Ramp then -- escada: uma rampa lisa, para não tropeçar nos degraus
			local w = Instance.new("WedgePart")
			w.Size = b.Size
			add(w, b.Name, CF(b.At - down), DARK, M.WoodPlanks, true)
		else
			box(b.Name, b.Size, CF(b.At - down), if b.Dark then DARK else WOOD, M.WoodPlanks, true)
		end
	end
	if not cfg.Creature then
		-- só para quem não tem o modelo 3D: convés, bico, mastro e vela simples
		box("Deck", V(W * 0.86, 0.4, L * 0.84), CF(0, cfg.Hull.Y / 2 - 0.1, 0.4), WOOD, M.WoodPlanks, false)
		box("Beak", V(W * 0.5, 3, W * 0.48), CF(0, 0.7, -L * 0.46) * CFrame.Angles(0, math.rad(45), 0), paint, M.Wood, false)
		box("Pole", V(0.7, L * 0.8, 0.7), CF(0, L * 0.4, -1.5), DARK, M.Wood, false)
		box("Sail", V(L * 0.48, L * 0.46, 0.2), CF(0, L * 0.5, -2.4), SAIL, M.Fabric, false)
	end

	for i, spot in ipairs(cfg.Seats) do
		local seat = (if i == 1 then Instance.new("VehicleSeat") else Instance.new("Seat")) :: any
		seat.Size = V(2.4, 0.5, 2)
		add(seat, if i == 1 then "DriverSeat" else "Seat" .. i, CF(spot.At - down), DARK, M.Wood, false)
		if i == 1 then
			seat.HeadsUpDisplay = false
			seat.MaxSpeed, seat.Torque, seat.TurnSpeed = 0, 0, 0 -- quem move o barco é o BoatClient
		end
		local prompt = Instance.new("ProximityPrompt")
		if cfg.Creature then
			seat.Transparency = 1 -- a sela é a do modelo
		end
		prompt.ActionText = spot.Action or (if i == 1 then "Pilotar" else "Ir de carona")
		prompt.ObjectText = cfg.Name
		prompt.KeyboardKeyCode = Enum.KeyCode.T
		prompt.MaxActivationDistance = if i == 1 or spot.Foot or #cfg.Seats < 5 then BoatConfig.PromptDistance else 7 -- navio: cada banco com o seu lugar
		prompt.RequiresLineOfSight = false
		if spot.Foot then -- o botão fica no pé do mastro
			local foot = Instance.new("Attachment")
			foot.Name = "Foot"
			foot.Position = spot.Foot - spot.At
			foot.Parent = seat
			prompt.Parent = foot
			seat:SetAttribute("Reach", (spot.Foot - spot.At).Magnitude)
		else
			prompt.Parent = seat
		end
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
