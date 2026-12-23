--!strict
-- VehicleClient (LocalScript) — StarterPlayer > StarterPlayerScripts > VehicleClient
-- Direção: lê o acelerador e o volante do VehicleSeat (teclado, controle e celular já funcionam nele), aplica a
-- física no carro que você dirige, gira as rodas dos carros por perto e mostra o velocímetro.
-- W/S acelera e dá ré, A/D vira, Shift é o freio de mão, Espaço sai do carro.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local VehicleConfig = require(Modules:WaitForChild("VehicleConfig"))
local VehiclePhysics = require(Modules:WaitForChild("VehiclePhysics"))

local player = Players.LocalPlayer
local SHOW = 220 -- rodas só giram até esta distância da câmera

local gui = Instance.new("ScreenGui")
gui.Name = "VehicleHUD"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0)
panel.Position = UDim2.new(0.5, 0, 0, 14)
panel.Size = UDim2.fromOffset(250, 74)
panel.BackgroundColor3 = Color3.fromRGB(24, 26, 34)
panel.BackgroundTransparency = 0.25
panel.Parent = gui
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0, 14)
round.Parent = panel
local function text(name: string, y: number, h: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(8, y)
	t.Size = UDim2.new(1, -16, 0, h)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = ""
	t.Parent = panel
	return t
end
local speedText = text("Speed", 6, 40, Color3.new(1, 1, 1))
local hintText = text("Hint", 48, 18, Color3.fromRGB(255, 206, 150))
hintText.Text = "Shift: freio de mão   Espaço: sair"

type Driving = { car: Model, chassis: BasePart, seat: VehicleSeat, cfg: VehicleConfig.Vehicle, cast: VehiclePhysics.Cast, steer: number }
local driving: Driving? = nil

local function currentSeat(): VehicleSeat?
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return if seat and seat:IsA("VehicleSeat") then seat else nil
end

local function refresh()
	local seat = currentSeat()
	if driving and driving.seat == seat then
		return
	end
	driving = nil
	local car = seat and seat.Parent
	local cfg = car and VehicleConfig.get(car:GetAttribute("VehicleId"))
	local chassis = car and car:FindFirstChild("Chassis")
	if seat and car and cfg and chassis and chassis:IsA("BasePart") then
		driving = { car = car :: Model, chassis = chassis, seat = seat, cfg = cfg, cast = VehiclePhysics.caster({ car :: Instance, player.Character :: Instance }), steer = 0 }
	end
	gui.Enabled = driving ~= nil
end

RunService.Stepped:Connect(function(_, dt: number)
	refresh()
	local d = driving
	if not d or d.chassis.Anchored then
		return
	end
	local speed = d.chassis.AssemblyLinearVelocity:Dot(d.chassis.CFrame.LookVector)
	-- o volante leva um instante para virar: fica suave no teclado
	local target = VehiclePhysics.steerAngle(d.cfg, d.seat.SteerFloat, speed)
	d.steer += (target - d.steer) * math.min(1, dt * 9)
	VehiclePhysics.apply(d.car, d.cfg, { throttle = d.seat.ThrottleFloat, steer = d.steer, handbrake = UserInputService:IsKeyDown(VehicleConfig.HandbrakeKey) }, d.cast)
	speedText.Text = string.format("%d km/h", math.floor(math.abs(speed) + 0.5))
end)

--------------------------------------------------------------------------------
-- RODAS (só visual, na sua tela): giram com a velocidade, sobem e descem com a mola e viram com o volante
--------------------------------------------------------------------------------
type Wheels = { car: Model, chassis: BasePart, cfg: VehicleConfig.Vehicle, welds: { Weld }, mounts: { Vector3 }, cast: VehiclePhysics.Cast, roll: number }
local rigs: { [Instance]: Wheels } = {}

local function rigOf(car: Instance): Wheels?
	if rigs[car] then
		return rigs[car]
	end
	local cfg = VehicleConfig.get(car:GetAttribute("VehicleId"))
	local chassis = car:FindFirstChild("Chassis")
	if not cfg or not chassis then
		return nil
	end
	local welds = {}
	for i = 1, 4 do
		local wheel = car:FindFirstChild("Wheel" .. i)
		local weld = wheel and wheel:FindFirstChild("Mount")
		if not weld then
			return nil -- ainda chegando do servidor
		end
		welds[i] = weld :: Weld
	end
	local rig: Wheels = { car = car :: Model, chassis = chassis :: BasePart, cfg = cfg, welds = welds, mounts = VehiclePhysics.mounts(cfg), cast = VehiclePhysics.caster({ car }), roll = 0 }
	rigs[car] = rig
	return rig
end

RunService.RenderStepped:Connect(function(dt: number)
	local maps = workspace:FindFirstChild("Maps")
	local camera = workspace.CurrentCamera
	if not maps or not camera then
		return
	end
	for _, map in ipairs(maps:GetChildren()) do
		local folder = map:FindFirstChild("Vehicles")
		for _, car in ipairs(folder and folder:GetChildren() or {}) do
			local rig = rigOf(car)
			if rig and not rig.chassis.Anchored and (rig.chassis.Position - camera.CFrame.Position).Magnitude < SHOW then
				local cf = rig.chassis.CFrame
				local speed = rig.chassis.AssemblyLinearVelocity:Dot(cf.LookVector)
				rig.roll = (rig.roll - speed / rig.cfg.WheelRadius * dt) % (math.pi * 2)
				local steer = 0
				if driving and driving.car == rig.car then
					steer = driving.steer
				elseif math.abs(speed) > 4 then -- carro dos outros: calcula pela curva que ele faz
					steer = math.clamp(-rig.chassis.AssemblyAngularVelocity.Y * rig.cfg.Length * 0.62 / speed, -0.6, 0.6)
				end
				local reach = rig.cfg.SuspensionRest + rig.cfg.WheelRadius
				for i, weld in ipairs(rig.welds) do
					local mount = rig.mounts[i]
					local distance = rig.cast(cf:PointToWorldSpace(mount), cf.UpVector * -reach) or reach
					local drop = math.max(0, distance - rig.cfg.WheelRadius)
					local side = if mount.X < 0 then -0.4 else 0.4
					weld.C0 = CFrame.new(mount + Vector3.new(side, -drop, 0)) * CFrame.Angles(0, if i <= 2 then -steer else 0, 0) * CFrame.Angles(rig.roll, 0, 0)
				end
			end
		end
	end
	for car in pairs(rigs) do
		if not car.Parent then
			rigs[car] = nil
		end
	end
end)
