--!strict
-- VehicleSkin (LocalScript) — StarterPlayer > StarterPlayerScripts > Controllers > VehicleSkin
-- Troca os carros e barcos simples de peças pelo modelo 3D (CarMesh) quando você chega perto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local VehicleConfig = require(Modules:WaitForChild("VehicleConfig"))
local VehiclePhysics = require(Modules:WaitForChild("VehiclePhysics"))
local CarMesh = require(Modules:WaitForChild("CarMesh"))

local RANGE = 700
local maps = workspace:WaitForChild("Maps", 60)

local function ready(car: Instance): boolean
	if car:GetAttribute("SkinHeight") then -- barco
		return car:FindFirstChild("Chassis") ~= nil and car:FindFirstChild("DriverSeat") ~= nil
	end
	return car:FindFirstChild("Chassis") ~= nil and car:FindFirstChild("PassengerSeat") ~= nil and car:FindFirstChild("Wheel4") ~= nil
end

while true do
	local camera = workspace.CurrentCamera
	local all: { Instance } = {}
	for _, map in ipairs(maps and maps:GetChildren() or {}) do
		local folder = map:FindFirstChild("Vehicles")
		for _, car in ipairs(folder and folder:GetChildren() or {}) do
			table.insert(all, car)
		end
	end
	local boats = workspace:FindFirstChild("Boats")
	for _, boat in ipairs(boats and boats:GetChildren() or {}) do
		table.insert(all, boat)
	end
	for _, car in ipairs(all) do
		local cfg = VehicleConfig.get(car:GetAttribute("VehicleId"))
		local height: number? = car:GetAttribute("SkinHeight") or (if cfg then VehiclePhysics.rideHeight(cfg) else nil)
		if height and camera and not car:FindFirstChild("Skin") and ready(car) and ((car:FindFirstChild("Chassis") :: BasePart).Position - camera.CFrame.Position).Magnitude < RANGE then
			local ok, message = pcall(CarMesh.dress, car :: Model, height)
			if not ok and car.Parent then
				warn("[VehicleSkin] usando os modelos simples: " .. tostring(message) .. ". No jogo publicado, ligue Experience Settings > Security > Allow Mesh / Image APIs.")
				return
			end
			task.wait()
		end
	end
	task.wait(1)
end
