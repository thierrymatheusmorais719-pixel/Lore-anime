--!strict
-- BoatService (Script) — ServerScriptService > Boats > BoatService
-- Um barco por jogador, chamado no barqueiro dos cais. Quem pilota controla a física (sem atraso); o servidor decide
-- quem senta, confere velocidade e limites do mar e recolhe barcos abandonados.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BoatConfig = require(Modules:WaitForChild("BoatConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local DataManager = require(ServerScriptService:WaitForChild("DataManager"))
local BoatFactory = require(script.Parent:WaitForChild("BoatFactory"))

type Boat = { cfg: BoatConfig.Boat, model: Model, chassis: BasePart, driver: VehicleSeat, seats: { any }, owner: Player, emptySince: number, strikes: number }
local boats: { [Player]: Boat } = {}
local lastCall: { [Player]: number } = {}
local RED = Color3.fromRGB(255, 120, 120)

local folder = Instance.new("Folder")
folder.Name = "Boats"
folder.Parent = workspace

local function occupied(boat: Boat): boolean
	for _, seat in ipairs(boat.seats) do
		if seat.Occupant then
			return true
		end
	end
	return false
end

local function remove(boat: Boat)
	for _, seat in ipairs(boat.seats) do
		if seat.Occupant then
			seat.Occupant.Sit = false
		end
	end
	boats[boat.owner] = nil
	boat.model:Destroy()
end

-- para e nivela na água (fica preso, sem gastar física)
local function moor(boat: Boat, at: Vector3?)
	local p = at or boat.chassis.Position
	local look = boat.chassis.CFrame.LookVector * Vector3.new(1, 0, 1)
	local dir = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local spot = Vector3.new(p.X, SeaConfig.Water + boat.cfg.Float, p.Z)
	boat.chassis.AssemblyLinearVelocity = Vector3.zero
	boat.chassis.AssemblyAngularVelocity = Vector3.zero
	boat.chassis.Anchored = true
	boat.model:PivotTo(CFrame.lookAt(spot, spot + dir))
end

local function onDriver(boat: Boat)
	local humanoid = boat.driver.Occupant
	local player = humanoid and humanoid.Parent and Players:GetPlayerFromCharacter(humanoid.Parent)
	boat.driver.ProximityPrompt.Enabled = humanoid == nil
	boat.strikes = 0
	if player then
		boat.chassis.Anchored = false
		boat.chassis:SetNetworkOwner(player)
	else
		boat.emptySince = os.clock()
		if not boat.chassis.Anchored then
			boat.chassis:SetNetworkOwner(nil)
			moor(boat)
		end
	end
end

local function sit(boat: Boat, seat: any, player: Player)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 or humanoid.SeatPart or seat.Occupant then
		return
	end
	if (root.Position - seat.Position).Magnitude > BoatConfig.PromptDistance + 10 + (seat:GetAttribute("Reach") or 0) then -- folga: na tela o barco parado sobe com a onda
		return
	end
	if seat == boat.driver and player ~= boat.owner then
		DataManager.notify(player, "Este barco é de " .. boat.owner.DisplayName .. ". Chame o seu no barqueiro.", RED)
		return
	end
	seat:Sit(humanoid)
end

local function freeBerth(dock: Instance, out: Vector3, length: number): Vector3?
	for i = 1, 4 do
		local spot = dock:GetAttribute("Berth" .. i)
		if typeof(spot) == "Vector3" then
			local free = true
			for _, other in pairs(boats) do
				local gap = (other.chassis.Position - spot) * Vector3.new(1, 0, 1)
				local along = math.abs(gap:Dot(out)) -- ao longo do píer; o outro lado do píer é sempre livre
				local across = (gap - out * gap:Dot(out)).Magnitude
				free = free and (along > (length + other.cfg.Length) / 2 + 3 or across > 24)
			end
			if free then
				return spot
			end
		end
	end
	return nil
end

local function call(player: Player, dock: Instance, post: BasePart, cfg: BoatConfig.Boat)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local now = os.clock()
	if not root or (root.Position - post.Position).Magnitude > 26 or now - (lastCall[player] or -60) < BoatConfig.Cooldown then
		return
	end
	lastCall[player] = now
	local old = boats[player]
	if old then
		if occupied(old) then
			DataManager.notify(player, "Tem gente no seu barco agora.", RED)
			return
		end
		remove(old)
	end
	local out = dock:GetAttribute("Out")
	local spot = if typeof(out) == "Vector3" then freeBerth(dock, out, cfg.Length) else nil
	if not spot then
		DataManager.notify(player, "Cais cheio: espere uma vaga.", RED)
		return
	end
	local model = BoatFactory.build(cfg, CFrame.lookAt(spot, spot + out), BoatConfig.Colors[player.UserId % #BoatConfig.Colors + 1])
	model:SetAttribute("Owner", player.UserId)
	local seats = {}
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("VehicleSeat") or d:IsA("Seat") then
			table.insert(seats, d)
		end
	end
	local boat: Boat = { cfg = cfg, model = model, chassis = model.PrimaryPart :: BasePart, driver = model:FindFirstChild("DriverSeat") :: VehicleSeat, seats = seats, owner = player, emptySince = now, strikes = 0 }
	boats[player] = boat
	for _, seat in ipairs(seats) do
		seat:FindFirstChildWhichIsA("ProximityPrompt", true).Triggered:Connect(function(who: Player)
			sit(boat, seat, who)
		end)
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			boat.emptySince = os.clock()
			if seat == boat.driver and boats[player] == boat then
				onDriver(boat)
			end
		end)
	end
	model.Parent = folder
	DataManager.notify(player, cfg.Name .. " está no cais. W/S anda, A/D vira, Shift corre, M abre o mapa.", Color3.fromRGB(140, 220, 255))
end

local sea = workspace:WaitForChild("Sea", 180)
local docks = sea and sea:WaitForChild("Docks", 30)
for _, dock in ipairs(docks and docks:GetChildren() or {}) do
	local post = dock:FindFirstChild("Boatman")
	for _, prompt in ipairs(post and post:GetChildren() or {}) do
		if prompt:IsA("ProximityPrompt") then -- um botão para cada barco
			prompt.Triggered:Connect(function(player: Player)
				call(player, dock, post :: BasePart, BoatConfig.get(prompt.Name))
			end)
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	local boat = boats[player]
	if boat then
		remove(boat)
	end
	lastCall[player] = nil
end)

while true do
	task.wait(0.5)
	for _, boat in pairs(boats) do
		local p = boat.chassis.Position
		local limit = SeaConfig.Half
		if occupied(boat) then
			boat.emptySince = os.clock()
		elseif os.clock() - boat.emptySince > BoatConfig.EmptyTime then
			remove(boat)
			continue
		end
		if not boat.chassis.Anchored then
			local flat = boat.chassis.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			boat.strikes = if flat.Magnitude > boat.cfg.TurboSpeed * 1.4 + 20 then boat.strikes + 1 else 0
			local lost = math.abs(p.X) > limit + 60 or math.abs(p.Z) > limit + 60 or math.abs(p.Y - SeaConfig.Water) > 40
			if lost or boat.strikes >= 3 then -- saiu do mar ou velocidade impossível: tira do volante e segura o barco
				boat.strikes = 0
				if boat.driver.Occupant then
					(boat.driver.Occupant :: Humanoid).Sit = false
				end
				moor(boat, Vector3.new(math.clamp(p.X, -limit + 80, limit - 80), 0, math.clamp(p.Z, -limit + 80, limit - 80)))
			end
		end
	end
end
