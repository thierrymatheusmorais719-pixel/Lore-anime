--!strict
-- MountClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > MountClient
-- Desenha as montarias vivas em volta do casco invisível que o servidor cria: corpo que nada, sela, sopro, salto com água
-- voando e as pernas de quem monta abertas em volta da sela.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local BoatConfig = require(Modules:WaitForChild("BoatConfig"))
local MountConfig = require(Modules:WaitForChild("MountConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaPose = require(Modules:WaitForChild("SeaPose"))
local SeaSplash = require(Modules:WaitForChild("SeaSplash"))
local SeaContact = require(Modules:WaitForChild("SeaContact"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))

local FLAT = Vector3.new(1, 0, 1)
local SHOW, HIDE = 620, 760 -- studs da câmera
local WATER = SeaConfig.Water

local folder = Instance.new("Folder")
folder.Name = "Mounts"
folder.Parent = workspace

type View = { chassis: BasePart, cfg: BoatConfig.Boat, rig: SeaPose.Rig?, last: Vector3, speed: number, air: boolean, blow: number }
local views: { [Instance]: View } = {}

local function drop(boat: Instance)
	local view = views[boat]
	views[boat] = nil
	if view and view.rig then
		SeaContact.drop(view.rig)
		SeaPose.destroy(view.rig)
	end
end

-- montar as malhas demora alguns quadros: enquanto isso a vaga fica guardada em `views`
local function raise(boat: Instance, chassis: BasePart)
	local cfg = BoatConfig.get(boat)
	local mount = MountConfig.get(cfg.Id)
	if not mount then
		return
	end
	local view: View = { chassis = chassis, cfg = cfg, rig = nil, last = chassis.Position, speed = 0, air = false, blow = 3 }
	views[boat] = view
	task.spawn(function()
		local rig = SeaPose.mount(mount, cfg.Size or 1, folder)
		if views[boat] == view then
			view.rig = rig
		else
			SeaPose.destroy(rig) -- sumiu enquanto era montada
		end
	end)
end

local function surface(p: Vector3, now: number): number
	return WATER + (if SeaWaves.On then SeaWaves.height(p.X, p.Z, now) else 0)
end

local function swim(view: View, rig: SeaPose.Rig, dt: number, now: number)
	local cf = view.chassis.CFrame
	local p = cf.Position
	local moved = ((p - view.last) * FLAT).Magnitude / math.max(dt, 1 / 240)
	view.last = p
	view.speed += (math.min(moved, 300) - view.speed) * math.min(1, dt * 5)
	local size = rig.Size
	local air = p.Y - surface(p, now) > 5 * size
	SeaPose.swim(rig, cf, dt, if air then 1.15 else 0.15 + 0.85 * math.clamp(view.speed / view.cfg.TurboSpeed, 0, 1))
	SeaContact.touch(rig, cf, view.cfg.Length * 0.8, view.cfg.Width * 0.85, 4.5 * size, 4.4 * size, surface(p, now), dt)
	if air ~= view.air then -- rompeu a água ou caiu de volta
		view.air = air
		local yaw = math.atan2(-cf.LookVector.X, -cf.LookVector.Z)
		SeaSplash.big(Vector3.new(p.X, surface(p, now), p.Z), size * (if air then 0.5 else 0.72), yaw, if air then 0.55 else 0.9)
	end
	view.blow -= dt
	if view.blow <= 0 and not air then
		view.blow = 9 + math.random() * 5
		SeaSplash.blow((cf * CFrame.new(0, 4.4 * size, -14 * size)).Position, size)
	end
end

RunService.RenderStepped:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	local boats = workspace:FindFirstChild("Boats")
	if not camera or not boats then
		return
	end
	local eye, now = camera.CFrame.Position, workspace:GetServerTimeNow()
	for _, boat in ipairs(boats:GetChildren()) do
		local chassis = if boat:GetAttribute("Creature") and not views[boat] then boat:FindFirstChild("Chassis") else nil
		if chassis and chassis:IsA("BasePart") and (chassis.Position - eye).Magnitude < SHOW then
			raise(boat, chassis)
		end
	end
	local any = false
	for boat, view in pairs(views) do
		if not boat.Parent or (view.chassis.Position - eye).Magnitude > HIDE then
			drop(boat)
		elseif view.rig then
			swim(view, view.rig, dt, now)
			any = true
		end
	end
	if any then
		SeaPose.flush()
	end
end)

-- quem está montado abre as pernas em volta da sela. Roda depois das animações do Roblox e só soma um pouco
local OPEN = math.rad(24)
RunService.Stepped:Connect(function()
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		local seat = humanoid and humanoid.SeatPart
		if char and seat and seat.Parent and views[seat.Parent] then
			for side, name in pairs({ [1] = "Right", [-1] = "Left" }) do
				local leg = char:FindFirstChild(name .. "UpperLeg")
				local hip = leg and leg:FindFirstChild(name .. "Hip")
				if hip and hip:IsA("Motor6D") then
					hip.Transform *= CFrame.Angles(0, 0, side * OPEN)
				end
			end
		end
	end
end)
