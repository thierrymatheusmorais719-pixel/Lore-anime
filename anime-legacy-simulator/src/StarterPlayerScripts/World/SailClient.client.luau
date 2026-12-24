--!strict
-- SailClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > SailClient
-- Dá vida às velas: os barcos mais perto trocam a vela parada por um pano de verdade (SailCloth), que enche, ondula e bate
-- com o vento do tempo atual, com a velocidade do barco e com o balanço do mar. De longe volta a vela parada, que é leve.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local CarMesh = require(Modules:WaitForChild("CarMesh"))
local SailCloth = require(Modules:WaitForChild("SailCloth"))
local WeatherConfig = require(Modules:WaitForChild("WeatherConfig"))

local RANGE, LEAVE = 240, 300 -- studs da câmera para ligar e para desligar
local MOST = 2 -- barcos com vela viva ao mesmo tempo
local STEP = 1 / 60
local PIECES: { [string]: { [string]: boolean } } = {
	Veleiro = { Sail = true, Accent = true },
	Navio = { Linen = true, Seam = true, Paint = true },
}

type Skin = { live: CarMesh.Live, bind: SailCloth.Binding }
type Rig = { boat: Model, chassis: BasePart, cloth: SailCloth.Cloth, skins: { Skin }, still: { BasePart }, last: Vector3, speed: Vector3, jolt: Vector3, late: number }
local rigs: { [Model]: Rig } = {}
local working = false
local allowed = true

local function drop(boat: Model)
	local rig = rigs[boat]
	rigs[boat] = nil
	if rig then
		for _, s in ipairs(rig.skins) do
			s.live.part:Destroy()
			s.live.mesh:Destroy()
		end
		for _, p in ipairs(rig.still) do
			p.Transparency = 0
		end
	end
end

local function raise(boat: Model, skin: Instance)
	local id = boat:GetAttribute("VehicleId") :: string
	local names = PIECES[id]
	local chassis = boat:FindFirstChild("Chassis") :: BasePart
	local cloth = SailCloth.new(id)
	if not names or not cloth then
		return
	end
	local list = CarMesh.live(id, names)
	local rig: Rig = { boat = boat, chassis = chassis, cloth = cloth, skins = {}, still = {}, last = chassis.Position, speed = Vector3.zero, jolt = Vector3.zero, late = 0 }
	local down = Vector3.new(0, boat:GetAttribute("SkinHeight") :: number, 0)
	for _, live in ipairs(list) do
		local rest = table.create(#live.points)
		for i, p in ipairs(live.points) do
			rest[i] = p + live.center
		end
		table.insert(rig.skins, { live = live, bind = SailCloth.bind(cloth, rest, live.normals) })
	end
	if not boat.Parent or not skin.Parent then
		for _, live in ipairs(list) do
			live.part:Destroy()
			live.mesh:Destroy()
		end
		return
	end
	for _, live in ipairs(list) do
		local p = live.part
		for _, old in ipairs(skin:GetChildren()) do -- some com a peça parada
			if old:IsA("BasePart") and old.Name == live.name then
				p.Color = old.Color
				old.Transparency = 1
				table.insert(rig.still, old)
			end
		end
		local offset = CFrame.new(live.center - down)
		p.CFrame = chassis.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = chassis, p, offset
		weld.Parent = p
		p:SetAttribute("Live", true)
		p.Parent = skin
	end
	rigs[boat] = rig
end

--------------------------------------------------------------------------------
-- QUEM ESTÁ PERTO
--------------------------------------------------------------------------------
local function scan()
	local camera = workspace.CurrentCamera
	local boats = workspace:FindFirstChild("Boats")
	if not camera or not boats then
		return
	end
	local eye = camera.CFrame.Position
	local near: { { boat: Model, far: number } } = {}
	for _, boat in ipairs(boats:GetChildren()) do
		local chassis = boat:FindFirstChild("Chassis")
		if boat:IsA("Model") and chassis and chassis:IsA("BasePart") and boat:FindFirstChild("Skin") then
			local far = (chassis.Position - eye).Magnitude
			if far < (if rigs[boat] then LEAVE else RANGE) then
				table.insert(near, { boat = boat, far = far })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.far < b.far
	end)
	local keep: { [Model]: boolean } = {}
	for i = 1, math.min(MOST, #near) do
		keep[near[i].boat] = true
	end
	for boat, rig in pairs(rigs) do
		if not keep[boat] or not rig.chassis.Parent then
			drop(boat)
		end
	end
	for i = 1, math.min(MOST, #near) do
		local boat = near[i].boat
		if not rigs[boat] and not working then
			working = true
			task.spawn(function()
				local ok, message = pcall(raise, boat, boat:FindFirstChild("Skin") :: Instance)
				if not ok then
					allowed = false -- sem permissão de malhas: fica a vela parada
					warn("[SailClient] velas paradas: " .. tostring(message))
				end
				working = false
			end)
		end
	end
end

--------------------------------------------------------------------------------
-- VENTO
--------------------------------------------------------------------------------
local timer = 0
RunService.Heartbeat:Connect(function(dt: number)
	if not allowed then
		return
	end
	timer -= dt
	if timer <= 0 then
		timer = 0.5
		scan()
	end
	if not next(rigs) then
		return
	end
	local wind = WeatherConfig.wind(WeatherConfig.get(workspace:GetAttribute("Weather")).Wind)
	for boat, rig in pairs(rigs) do
		local chassis = rig.chassis
		if not chassis.Parent then
			drop(boat)
			continue
		end
		local cf = chassis.CFrame
		local speed = (cf.Position - rig.last) / math.max(dt, 1e-3)
		rig.last = cf.Position
		if speed.Magnitude > 400 then -- teleporte
			speed = rig.speed
		end
		local before = rig.speed
		rig.speed = before:Lerp(speed, 1 - math.exp(-dt * 8))
		local jolt = (before - rig.speed) / math.max(dt, 1e-3) * 0.5
		rig.jolt = rig.jolt:Lerp(if jolt.Magnitude > 50 then jolt.Unit * 50 else jolt, 0.3)
		local ahead = cf.LookVector
		-- são as velas que empurram o barco: quanto mais rápido ele vai, mais vento por trás delas
		local drive = wind + ahead * math.max(0, rig.speed:Dot(ahead)) * 0.26 - cf.RightVector * rig.speed:Dot(cf.RightVector) * 0.6
		local toBoat = cf.Rotation:Inverse()
		rig.late = math.min(rig.late + dt, STEP * 4)
		local moved = false
		while rig.late >= STEP do
			rig.late -= STEP
			moved = true
			SailCloth.step(rig.cloth, STEP, toBoat * drive, toBoat * (wind - rig.speed * 0.5), toBoat * rig.jolt, toBoat * Vector3.new(0, -9, 0))
		end
		if moved then
			for _, s in ipairs(rig.skins) do
				local live = s.live
				SailCloth.write(s.bind, live.center, live.points, live.normals)
				live.mesh:BatchSetValues(live.pointIds, live.points)
				live.mesh:BatchSetValues(live.normalIds, live.normals)
			end
		end
	end
end)
