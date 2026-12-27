--!strict
-- VehicleService (Script) — ServerScriptService > World > Vehicles > VehicleService
-- Carros só nos mapas com VehiclesEnabled no MapConfig. Não conhece poderes, Ki nem combate.
-- O motorista controla a física do carro (fica sem atraso); o servidor decide quem senta e confere
-- velocidade, limites do mapa e carro virado. Se algo não bate, o carro volta para a vaga.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local MapConfig = require(Modules:WaitForChild("MapConfig"))
local Terras = require(Modules:WaitForChild("Terras"))
local VehicleConfig = require(Modules:WaitForChild("VehicleConfig"))
local VehiclePhysics = require(Modules:WaitForChild("VehiclePhysics"))
local VehicleFactory = require(script.Parent:WaitForChild("VehicleFactory"))

type Car = {
	model: Model,
	chassis: BasePart,
	seat: VehicleSeat,
	passenger: Seat,
	cfg: VehicleConfig.Vehicle,
	map: MapConfig.Map,
	home: CFrame,
	emptySince: number,
	flippedSince: number?,
	strikes: number, -- leituras seguidas de velocidade impossível
	turn: number, -- só a última parada vale
}
local cars: { Car } = {}
local IDLE: VehiclePhysics.Input = { throttle = 0, steer = 0, handbrake = true }

local function setLights(car: Car, on: boolean)
	for _, d in ipairs(car.model:GetDescendants()) do
		if d:IsA("SpotLight") then
			d.Enabled = on
		end
	end
end

local function park(car: Car)
	car.turn += 1
	for _, d in ipairs(car.chassis:GetChildren()) do
		if d:IsA("VectorForce") then
			d.Force = Vector3.zero
		end
	end
	car.chassis.AssemblyLinearVelocity = Vector3.zero
	car.chassis.AssemblyAngularVelocity = Vector3.zero
	car.chassis.Anchored = true
end

local function sendHome(car: Car)
	for _, seat in ipairs({ car.seat :: any, car.passenger :: any }) do
		if seat.Occupant then
			seat.Occupant.Sit = false
		end
	end
	park(car)
	car.model:PivotTo(car.home)
	car.strikes, car.flippedSince, car.emptySince = 0, nil, os.clock()
end

-- sem motorista: o servidor freia o carro e, quando ele para, prende no lugar
local function coast(car: Car)
	car.turn += 1
	local turn, started = car.turn, os.clock()
	local cast = VehiclePhysics.caster({ car.model })
	local link: RBXScriptConnection
	link = RunService.Stepped:Connect(function()
		if car.turn ~= turn or not car.model.Parent then
			link:Disconnect()
			return
		end
		VehiclePhysics.apply(car.model, car.cfg, IDLE, cast)
		local still = car.chassis.AssemblyLinearVelocity.Magnitude < 1 and os.clock() - started > 0.6
		if still or os.clock() - started > 8 then
			link:Disconnect()
			park(car)
		end
	end)
end

local function onOccupant(car: Car)
	local humanoid = car.seat.Occupant
	local player = humanoid and humanoid.Parent and Players:GetPlayerFromCharacter(humanoid.Parent)
	car.seat.ProximityPrompt.Enabled = humanoid == nil
	setLights(car, player ~= nil)
	if player then
		car.turn += 1
		car.strikes, car.flippedSince = 0, nil
		car.chassis.Anchored = false
		car.chassis:SetNetworkOwner(player)
	else
		car.emptySince = os.clock()
		if not car.chassis.Anchored then
			car.chassis:SetNetworkOwner(nil)
			coast(car)
		end
	end
end

-- quem sai aparece ao lado da porta, e não dentro da lataria
local function stepOut(car: Car, humanoid: Humanoid)
	local char = humanoid.Parent
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid.Health <= 0 or humanoid.SeatPart or not root or (root.Position - car.chassis.Position).Magnitude > 14 then
		return -- morreu, sentou de novo ou já viajou para outro lugar
	end
	local cf = car.chassis.CFrame
	local reach = car.cfg.Width / 2 + 2.5
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { car.model, char :: Instance }
	local spot = cf.Position + Vector3.new(0, 7, 0) -- os dois lados fechados: em cima do carro
	for _, side in ipairs({ -1, 1 }) do
		local out = cf.RightVector * side * reach
		if not workspace:Raycast(cf.Position, out * 1.2, params) then
			spot = cf.Position + out + Vector3.new(0, 1.5, 0)
			break
		end
	end
	local look = cf.LookVector * Vector3.new(1, 0, 1)
	;(char :: Model):PivotTo(if look.Magnitude > 0.1 then CFrame.lookAt(spot, spot + look) else CFrame.new(spot))
end

local function watchExit(car: Car, seat: any)
	local last: Humanoid? = nil
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local before = last
		last = seat.Occupant
		if before and not last then
			task.wait() -- espera o Roblox soltar o assento
			stepOut(car, before)
		end
	end)
end

local function hookPrompt(seat: any)
	seat.ProximityPrompt.Triggered:Connect(function(player: Player)
		local char = player.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not root or humanoid.Health <= 0 or humanoid.SeatPart or seat.Occupant then
			return
		end
		if (root.Position - seat.Position).Magnitude <= VehicleConfig.PromptDistance + 6 then
			seat:Sit(humanoid)
		end
	end)
end

local function spawnCar(map: MapConfig.Map, pad: BasePart, folder: Instance)
	local slot = pad:GetAttribute("VehicleSlot") :: number
	local cfg = VehicleConfig.Vehicles[(slot - 1) % #VehicleConfig.Vehicles + 1]
	local paint = cfg.Colors[math.floor((slot - 1) / #VehicleConfig.Vehicles) % #cfg.Colors + 1]
	local model = VehicleFactory.build(cfg, pad.CFrame, paint)
	model.Parent = folder
	local car: Car = { model = model, chassis = model.PrimaryPart :: BasePart, seat = model:FindFirstChild("DriverSeat") :: VehicleSeat, passenger = model:FindFirstChild("PassengerSeat") :: Seat,
		cfg = cfg, map = map, home = (model.PrimaryPart :: BasePart).CFrame, emptySince = os.clock(), flippedSince = nil, strikes = 0, turn = 0 }
	table.insert(cars, car)
	hookPrompt(car.seat)
	hookPrompt(car.passenger)
	watchExit(car, car.seat)
	watchExit(car, car.passenger)
	car.seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		onOccupant(car)
	end)
end

local maps = workspace:WaitForChild("Maps", 60)
for _, map in ipairs(MapConfig.Maps) do
	local root = maps and maps:WaitForChild(map.Id, 30)
	if map.VehiclesEnabled and root then
		local folder = root:FindFirstChild("Vehicles") or Instance.new("Folder")
		folder.Name = "Vehicles"
		folder.Parent = root
		for _, pad in ipairs(root:WaitForChild("Spawns"):GetChildren()) do
			if pad:IsA("BasePart") and pad:GetAttribute("VehicleSlot") then
				spawnCar(map, pad, folder)
			end
		end
	end
end

local function check(car: Car, now: number)
	local cf = car.chassis.CFrame
	local rel = cf.Position - car.map.Center
	local limit = MapConfig.half(car.map) + 12
	-- os carros também andam pela terra grande da ilha inicial
	local outside = (math.abs(rel.X) > limit or math.abs(rel.Z) > limit) and not Terras.contains(cf.Position.X, cf.Position.Z)
	if outside or rel.Y < -12 or rel.Y > 160 then
		sendHome(car) -- caiu no mar ou saiu do mapa
		return
	end
	if car.seat.Occupant then
		local fast = car.chassis.AssemblyLinearVelocity.Magnitude > car.cfg.MaxSpeed * 1.6 + 20
		car.strikes = if fast then car.strikes + 1 else 0
		if car.strikes >= 3 then
			sendHome(car)
			return
		end
		if cf.UpVector.Y > 0.3 then
			car.flippedSince = nil
		else
			car.flippedSince = car.flippedSince or now
			if now - (car.flippedSince :: number) > 2 then -- virou: põe em pé no mesmo lugar
				car.flippedSince = nil
				local look = cf.LookVector * Vector3.new(1, 0, 1)
				local dir = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
				local spot = cf.Position + Vector3.new(0, 4, 0)
				car.model:PivotTo(CFrame.lookAt(spot, spot + dir))
				car.chassis.AssemblyLinearVelocity = Vector3.zero
				car.chassis.AssemblyAngularVelocity = Vector3.zero
			end
		end
	elseif not car.passenger.Occupant and car.chassis.Anchored and now - car.emptySince > VehicleConfig.ReturnTime and (cf.Position - car.home.Position).Magnitude > 4 then
		sendHome(car)
	end
end

task.spawn(function()
	while true do
		task.wait(0.5)
		for _, car in ipairs(cars) do
			check(car, os.clock())
		end
	end
end)
