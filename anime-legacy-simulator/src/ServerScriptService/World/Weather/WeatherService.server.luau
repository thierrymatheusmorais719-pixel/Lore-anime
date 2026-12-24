--!strict
-- WeatherService (Script) — ServerScriptService > World > Weather > WeatherService
-- Relógio do tempo: quando um acaba, sorteia o próximo. Todos os jogadores do servidor veem o mesmo tempo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WeatherConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("WeatherConfig"))
local WeatherControl = require(script.Parent:WaitForChild("WeatherControl"))

WeatherControl.set(WeatherConfig.First)
while WeatherConfig.Enabled do
	task.wait(2)
	if os.clock() >= WeatherControl.Until then
		WeatherControl.next()
	end
end
