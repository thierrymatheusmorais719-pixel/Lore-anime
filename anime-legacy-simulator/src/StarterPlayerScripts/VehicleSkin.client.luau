--!strict
-- VehicleSkin (LocalScript) — StarterPlayer > StarterPlayerScripts > VehicleSkin
-- Troca o carro simples de peças pelo modelo 3D (CarMesh) quando você chega perto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local VehicleConfig = require(Modules:WaitForChild("VehicleConfig"))
local VehiclePhysics = require(Modules:WaitForChild("VehiclePhysics"))
local CarMesh = require(Modules:WaitForChild("CarMesh"))

local RANGE = 700
local maps = workspace:WaitForChild("Maps", 60)

local function ready(car: Instance): boolean
	return car:FindFirstChild("Chassis") ~= nil and car:FindFirstChild("PassengerSeat") ~= nil and car:FindFirstChild("Wheel4") ~= nil
end

while maps do
	local camera = workspace.CurrentCamera
	for _, map in ipairs(maps:GetChildren()) do
		local folder = map:FindFirstChild("Vehicles")
		for _, car in ipairs(folder and folder:GetChildren() or {}) do
			local cfg = VehicleConfig.get(car:GetAttribute("VehicleId"))
			if cfg and camera and not car:FindFirstChild("Skin") and ready(car) and ((car:FindFirstChild("Chassis") :: BasePart).Position - camera.CFrame.Position).Magnitude < RANGE then
				local ok, message = pcall(CarMesh.dress, car :: Model, VehiclePhysics.rideHeight(cfg))
				if not ok then
					warn("[VehicleSkin] usando os carros simples: " .. tostring(message) .. ". No jogo publicado, ligue Experience Settings > Security > Allow Mesh / Image APIs.")
					return
				end
				task.wait()
			end
		end
	end
	task.wait(1)
end
