--!strict
-- WeatherControl (ModuleScript) — ServerScriptService > World > Weather > WeatherControl
-- Troca o tempo do servidor. Só o servidor usa: o WeatherService (sorteio) e o AdminService (menu ADM).
-- O resultado vai em atributos do Workspace: Weather (qual tempo) e WaveFrom/WaveTo/WaveAt (força do mar, ver SeaWaves).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local WeatherConfig = require(Modules:WaitForChild("WeatherConfig"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))
local DataManager = require(ServerScriptService:WaitForChild("Core"):WaitForChild("DataManager"))

local WeatherControl = { Until = 0 }
local random = Random.new()

function WeatherControl.set(id: string): WeatherConfig.Weather?
	local weather: WeatherConfig.Weather? = nil
	for _, w in ipairs(WeatherConfig.List) do
		if w.Id == id then
			weather = w
		end
	end
	if not weather then
		return nil
	end
	local now = workspace:GetServerTimeNow()
	workspace:SetAttribute("WaveFrom", SeaWaves.power(now)) -- parte da força que o mar tem agora: sem pulo
	workspace:SetAttribute("WaveTo", weather.Waves)
	workspace:SetAttribute("WaveAt", now)
	if workspace:GetAttribute("Weather") ~= id and weather.Notice then
		DataManager.notifyAll(weather.Notice, Color3.fromRGB(150, 190, 255))
	end
	workspace:SetAttribute("Weather", id)
	WeatherControl.Until = os.clock() + random:NextNumber(weather.Time.Min, weather.Time.Max)
	return weather
end

-- sorteia pelo peso, sem repetir o tempo atual
function WeatherControl.next()
	local current, total = workspace:GetAttribute("Weather"), 0
	for _, w in ipairs(WeatherConfig.List) do
		total += if w.Id == current then 0 else w.Chance
	end
	local pick = random:NextNumber(0, total)
	for _, w in ipairs(WeatherConfig.List) do
		if w.Id ~= current and w.Chance > 0 then
			pick -= w.Chance
			if pick <= 0 then
				WeatherControl.set(w.Id)
				return
			end
		end
	end
	WeatherControl.set(WeatherConfig.First)
end

return WeatherControl
