--!strict
-- BoatService (Script) — ServerScriptService > World > Boats > BoatService
-- Um barco por jogador, chamado no barqueiro dos cais ou pelo menu Barcos (tecla B): perto de um cais ele encosta numa vaga;
-- na praia, nadando ou no mar aberto ele surge na água ao lado. Quem pilota controla a física (sem atraso); o servidor decide
-- quem senta, confere velocidade e limites do mar e recolhe barcos abandonados.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BoatConfig = require(Modules:WaitForChild("BoatConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaTerrain = require(Modules:WaitForChild("SeaTerrain"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))
local RemoteGuard = require(ServerScriptService:WaitForChild("Core"):WaitForChild("RemoteGuard"))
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
		DataManager.notify(player, if boat.cfg.Creature then "Esta montaria é de " .. boat.owner.DisplayName .. ". Chame a sua com H." else "Este barco é de " .. boat.owner.DisplayName .. ". Chame o seu no barqueiro.", RED)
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

-- põe o barco do jogador na água em `spot`, virado para `out`
local function launch(player: Player, cfg: BoatConfig.Boat, spot: Vector3, out: Vector3, color: Color3): Boat
	local model = BoatFactory.build(cfg, CFrame.lookAt(spot, spot + out), color)
	model:SetAttribute("Owner", player.UserId)
	local seats = {}
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("VehicleSeat") or d:IsA("Seat") then
			table.insert(seats, d)
		end
	end
	local boat: Boat = { cfg = cfg, model = model, chassis = model.PrimaryPart :: BasePart, driver = model:FindFirstChild("DriverSeat") :: VehicleSeat, seats = seats, owner = player, emptySince = os.clock(), strikes = 0 }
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
	return boat
end

-- pode trocar de barco agora? (o antigo é guardado)
local function putAway(player: Player): boolean
	local old = boats[player]
	if old then
		if occupied(old) then
			DataManager.notify(player, if old.cfg.Creature then "Tem gente na sua montaria agora." else "Tem gente no seu barco agora.", RED)
			return false
		end
		remove(old)
	end
	return true
end

local CONTROLS = " W/S anda, A/D vira, Shift corre, M abre o mapa."
local RIDE = " W/S nada, A/D vira, Shift corre, E salta."
local BLUE = Color3.fromRGB(140, 220, 255)
local function defaultColor(player: Player): Color3
	return BoatConfig.Colors[player.UserId % #BoatConfig.Colors + 1]
end

local function toBerth(player: Player, dock: Instance, cfg: BoatConfig.Boat, color: Color3): boolean
	local out = dock:GetAttribute("Out")
	local spot = if typeof(out) == "Vector3" then freeBerth(dock, out, cfg.Length) else nil
	if not spot then
		return false
	end
	launch(player, cfg, spot, out, color)
	return true
end

local function call(player: Player, dock: Instance, post: BasePart, cfg: BoatConfig.Boat)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local now = os.clock()
	if not root or (root.Position - post.Position).Magnitude > 26 or now - (lastCall[player] or -60) < BoatConfig.Cooldown then
		return
	end
	lastCall[player] = now
	if putAway(player) then
		if toBerth(player, dock, cfg, defaultColor(player)) then
			DataManager.notify(player, cfg.Name .. " está no cais." .. CONTROLS, BLUE)
		else
			DataManager.notify(player, "Cais cheio: espere uma vaga.", RED)
		end
	end
end

--------------------------------------------------------------------------------
-- MENU BARCOS: o cliente só diz qual barco e qual cor; o lugar é escolhido aqui
--------------------------------------------------------------------------------
-- água livre perto do jogador: longe da costa o bastante para o casco e sem outro barco em cima
local function openWater(at: Vector3, cfg: BoatConfig.Boat): (Vector3?, Vector3?)
	local reach = BoatConfig.SummonReach
	local shores = SeaTerrain.shoresNear(at.X, at.Z, reach)
	for d = cfg.Width + 8, reach, 14 do -- em anéis: pega a água mais perto
		for i = 0, 15 do
			local a = i / 16 * 2 * math.pi
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local spot = Vector3.new(at.X, SeaConfig.Water, at.Z) + dir * d
			local clear = math.abs(spot.X) < SeaConfig.Half - 60 and math.abs(spot.Z) < SeaConfig.Half - 60
				and SeaTerrain.coastDistance(spot.X, spot.Z, shores) > cfg.Length * 0.5 + 14
			for _, other in pairs(boats) do
				clear = clear and ((other.chassis.Position - spot) * Vector3.new(1, 0, 1)).Magnitude > (cfg.Length + other.cfg.Length) / 2 + 6
			end
			if clear and #workspace:GetPartBoundsInBox(CFrame.new(spot + Vector3.new(0, 8, 0)), Vector3.new(cfg.Length, 14, cfg.Length)) == 0 then
				-- a proa aponta para longe da costa
				local ahead = SeaTerrain.coastDistance(spot.X + dir.X * 40, spot.Z + dir.Z * 40, shores)
				local behind = SeaTerrain.coastDistance(spot.X - dir.X * 40, spot.Z - dir.Z * 40, shores)
				return spot, if ahead >= behind then dir else -dir
			end
		end
	end
	return nil, nil
end

local docks: Instance? = nil
local function summon(player: Player, cfg: BoatConfig.Boat, color: Color3)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	elseif humanoid.SeatPart then
		DataManager.notify(player, "Saia do veículo primeiro.", RED)
		return
	elseif not putAway(player) then
		return
	end
	local at = root.Position
	-- 1) um cais por perto
	local best, bestDist = nil, BoatConfig.DockReach
	for _, dock in ipairs(if docks then docks:GetChildren() else {}) do
		local post = dock:FindFirstChild("Boatman")
		local d = if post and post:IsA("BasePart") then (post.Position - at).Magnitude else math.huge
		if d < bestDist then
			best, bestDist = dock, d
		end
	end
	local swimming = at.Y < SeaConfig.Water + 6
	if best and not swimming and not cfg.Creature and toBerth(player, best, cfg, color) then
		DataManager.notify(player, cfg.Name .. " está no cais, a " .. math.floor(bestDist) .. " passos." .. CONTROLS, BLUE)
		return
	end
	-- 2) direto na água
	local spot, out = openWater(at, cfg)
	if not spot or not out or at.Y > SeaConfig.Water + 80 then
		DataManager.notify(player, if cfg.Creature then "Chegue mais perto do mar para chamar a montaria." else "Chegue mais perto do mar ou de um cais para chamar o barco.", RED)
		return
	end
	local boat = launch(player, cfg, spot, out, color)
	if swimming then -- já sobe no leme
		boat.driver:Sit(humanoid)
	end
	DataManager.notify(player, cfg.Name .. " chegou!" .. (if cfg.Creature then RIDE else CONTROLS), BLUE)
end

local BoatRequest = DataManager.remote("BoatRequest", "RemoteEvent") :: RemoteEvent
BoatRequest.OnServerEvent:Connect(function(player: Player, action: any, id: any, color: any)
	if not RemoteGuard.allow(player, "BoatRequest", action, id, color) then
		return
	end
	local now = os.clock()
	if not DataManager.get(player) or now - (lastCall[player] or -60) < BoatConfig.Cooldown then
		return
	end
	if action == "Store" then
		lastCall[player] = now
		if boats[player] and putAway(player) then
			DataManager.notify(player, "Guardado.", BLUE)
		end
	elseif action == "Summon" and type(id) == "string" then
		local cfg = BoatConfig.find(id)
		if cfg then
			lastCall[player] = now
			player:SetAttribute("BoatReadyAt", workspace:GetServerTimeNow() + BoatConfig.Cooldown)
			summon(player, cfg, if type(color) == "number" and BoatConfig.Colors[color] then BoatConfig.Colors[color] else defaultColor(player))
		end
	end
end)

local sea = workspace:WaitForChild("Sea", 180)
docks = sea and sea:WaitForChild("Docks", 30)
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
