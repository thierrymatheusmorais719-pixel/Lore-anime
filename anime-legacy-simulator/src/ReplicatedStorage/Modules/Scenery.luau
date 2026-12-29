--!strict
-- Scenery (ModuleScript) — ReplicatedStorage > Modules > Scenery
-- O que o servidor (MapWonders) e o cliente (SceneryLife) precisam saber igual: o caminho por onde o dragão e as
-- carpas espirituais voam, e o "clima" (luz, névoa e cores) de cada ilha.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local WeatherConfig = require(script.Parent:WaitForChild("WeatherConfig"))
local DayCycle = require(script.Parent:WaitForChild("DayCycle"))

local Scenery = {}

local TAU = math.pi * 2

--------------------------------------------------------------------------------
-- CAMINHOS FECHADOS: posição em torno de `center` na fração `u` (0 a 1) do percurso
--------------------------------------------------------------------------------
type Path = { Length: number, Speed: number, Point: (u: number) -> Vector3 }
Scenery.Paths = {
	-- dá duas voltas no castelo: sobe numa e desce na outra
	Dragon = { Length = 690, Speed = 20, Point = function(u: number): Vector3
		local a = u * TAU
		local r = 52 + 8 * math.cos(a)
		return Vector3.new(math.cos(a * 2) * r, 52 + 13 * math.sin(a) + 3 * math.sin(a * 7), math.sin(a * 2) * r)
	end },
	-- círculo em volta do orbe do Templo
	SpiritKoi = { Length = 126, Speed = 9, Point = function(u: number): Vector3
		local a = u * TAU
		return Vector3.new(math.cos(a) * 20, 4 * math.sin(a * 2), math.sin(a) * 20)
	end },
} :: { [string]: Path }

-- CFrame no caminho, `studs` depois do começo, olhando para a frente (-Z)
function Scenery.pathCFrame(name: string, center: Vector3, studs: number): CFrame
	local path = Scenery.Paths[name]
	local u = studs / path.Length
	local here = center + path.Point(u % 1)
	return CFrame.lookAt(here, center + path.Point((u + 0.004) % 1))
end

--------------------------------------------------------------------------------
-- CLIMA DE CADA ILHA
--------------------------------------------------------------------------------
export type Mood = {
	Clock: number, -- hora fixa da ilha, usada só com DayCycle.Enabled = false
	Haze: Color3, -- cor da névoa
	Decay: Color3, -- cor da névoa do lado oposto ao sol
	Density: number,
	Tint: Color3, -- filtro geral
	Shade: Color3, -- cor das sombras
	Cloud: Color3,
}
local rgb = Color3.fromRGB
Scenery.Moods = {
	-- fim de tarde dourado
	Vila = { Clock = 16.2, Haze = rgb(255, 214, 190), Decay = rgb(120, 100, 170), Density = 0.3, Tint = rgb(255, 246, 236), Shade = rgb(135, 140, 175), Cloud = rgb(255, 240, 232) },
	-- mata úmida e verde
	Floresta = { Clock = 15.2, Haze = rgb(196, 236, 208), Decay = rgb(70, 120, 130), Density = 0.36, Tint = rgb(240, 255, 240), Shade = rgb(112, 146, 142), Cloud = rgb(236, 252, 244) },
	-- azul sereno
	Templo = { Clock = 14.4, Haze = rgb(196, 216, 255), Decay = rgb(110, 110, 210), Density = 0.33, Tint = rgb(238, 244, 255), Shade = rgb(142, 154, 206), Cloud = rgb(240, 244, 255) },
	-- pôr do sol vermelho
	Palacio = { Clock = 17.4, Haze = rgb(255, 150, 116), Decay = rgb(112, 50, 112), Density = 0.36, Tint = rgb(255, 234, 226), Shade = rgb(146, 104, 146), Cloud = rgb(255, 188, 168) },
	-- cidade: hora azul, com as luzes já acesas
	PortoAurora = { Clock = 17.9, Haze = rgb(255, 184, 150), Decay = rgb(84, 82, 150), Density = 0.3, Tint = rgb(255, 242, 232), Shade = rgb(142, 138, 176), Cloud = rgb(255, 206, 190) },
	-- mar aberto e ilhas do SeaConfig (pelo Style de cada uma)
	Mar = { Clock = 15.4, Haze = rgb(206, 230, 250), Decay = rgb(92, 126, 186), Density = 0.24, Tint = rgb(250, 252, 255), Shade = rgb(140, 154, 186), Cloud = rgb(255, 252, 248) },
	Praia = { Clock = 15, Haze = rgb(224, 236, 244), Decay = rgb(96, 140, 180), Density = 0.24, Tint = rgb(255, 250, 240), Shade = rgb(144, 156, 180), Cloud = rgb(255, 252, 248) },
	Bosque = { Clock = 15.8, Haze = rgb(214, 226, 190), Decay = rgb(92, 116, 82), Density = 0.33, Tint = rgb(255, 250, 234), Shade = rgb(122, 138, 116), Cloud = rgb(250, 246, 234) },
	Selva = { Clock = 14.6, Haze = rgb(190, 232, 200), Decay = rgb(60, 116, 110), Density = 0.34, Tint = rgb(242, 255, 238), Shade = rgb(110, 146, 132), Cloud = rgb(240, 252, 244) },
	Arena = { Clock = 16.6, Haze = rgb(255, 222, 176), Decay = rgb(140, 104, 120), Density = 0.28, Tint = rgb(255, 246, 230), Shade = rgb(150, 138, 150), Cloud = rgb(255, 240, 220) },
	Dunas = { Clock = 16.4, Haze = rgb(255, 214, 156), Decay = rgb(170, 110, 90), Density = 0.36, Tint = rgb(255, 244, 222), Shade = rgb(164, 138, 134), Cloud = rgb(255, 234, 208) },
	Neve = { Clock = 13.6, Haze = rgb(222, 236, 255), Decay = rgb(130, 150, 210), Density = 0.38, Tint = rgb(240, 247, 255), Shade = rgb(152, 168, 210), Cloud = rgb(244, 248, 255) },
	Forte = { Clock = 14.8, Haze = rgb(214, 230, 250), Decay = rgb(90, 116, 180), Density = 0.26, Tint = rgb(250, 252, 255), Shade = rgb(140, 152, 184), Cloud = rgb(252, 252, 255) },
	Ceu = { Clock = 16, Haze = rgb(255, 224, 236), Decay = rgb(150, 140, 220), Density = 0.26, Tint = rgb(255, 248, 252), Shade = rgb(166, 156, 200), Cloud = rgb(255, 246, 250) },
	Folhas = { Clock = 15.6, Haze = rgb(212, 230, 206), Decay = rgb(108, 128, 96), Density = 0.26, Tint = rgb(255, 250, 238), Shade = rgb(134, 146, 132), Cloud = rgb(255, 250, 240) },
	Toca = { Clock = 17.2, Haze = rgb(212, 230, 206), Decay = rgb(108, 128, 96), Density = 0.26, Tint = rgb(255, 250, 238), Shade = rgb(134, 146, 132), Cloud = rgb(255, 250, 240) },
	Wano = { Clock = 15.2, Haze = rgb(255, 226, 232), Decay = rgb(140, 130, 190), Density = 0.2, Tint = rgb(255, 250, 250), Shade = rgb(146, 148, 176), Cloud = rgb(255, 248, 250) },
	Magma = { Clock = 17.6, Haze = rgb(255, 140, 96), Decay = rgb(96, 44, 70), Density = 0.4, Tint = rgb(255, 232, 220), Shade = rgb(140, 96, 110), Cloud = rgb(196, 132, 128) },
} :: { [string]: Mood }

-- o tempo (sol, chuva, tempestade) se mistura com o clima da ilha; quem manda é o WeatherClient
local place = "Vila"
local sky: WeatherConfig.Weather = WeatherConfig.get(WeatherConfig.First)
local STORM = rgb(96, 108, 128)

-- Nuvens: brancas e soltas no sol, um teto cinza fechado quando nubla e quase chumbo na tempestade
local RAINCLOUD = rgb(82, 90, 104)
function Scenery.clouds(id: string, weather: WeatherConfig.Weather, hour: number?): (Color3, number, number)
	local mood = Scenery.Moods[id] or Scenery.Moods.Vila
	local color, rain = mood.Cloud:Lerp(rgb(255, 255, 255), 0.35), RAINCLOUD
	if hour then
		local phase = DayCycle.phase(hour)
		color, rain = color:Lerp(phase.Cloud, phase.Mix), rain:Lerp(rgb(24, 28, 46), phase.Night * 0.85)
	end
	return color:Lerp(rain, weather.CloudShade), weather.Cover, 0.42 + weather.CloudShade * 0.5
end

export type Look = { Lighting: { [string]: any }, Atmosphere: { [string]: any }, Grade: { [string]: any }, Rays: { [string]: any }, Clouds: { [string]: any } }

-- aparência completa: cores da ilha + hora do dia (nil = hora fixa da ilha) + tempo
function Scenery.look(id: string, weather: WeatherConfig.Weather, hour: number?): Look
	local mood = Scenery.Moods[id] or Scenery.Moods.Vila
	local gray = weather.Gray
	local haze, decay, shade, tint = mood.Haze, mood.Decay, mood.Shade, mood.Tint
	local storm, ambient = STORM, rgb(70, 60, 90)
	local brightness, exposure, rays, dark = 3, 0.15, 0.09, 0
	if hour then
		local p = DayCycle.phase(hour)
		haze, decay, shade, tint = haze:Lerp(p.Haze, p.Mix), decay:Lerp(p.Decay, p.Mix), shade:Lerp(p.Shade, p.Mix), tint:Lerp(p.Tint, p.Mix)
		brightness, exposure, rays, ambient, dark = p.Brightness, p.Exposure, p.Rays, p.Ambient, p.Night
		storm = STORM:Lerp(rgb(38, 46, 70), dark * 0.9) -- chuva de noite não clareia o céu
	end
	local color, cover, density = Scenery.clouds(id, weather, hour)
	return {
		Lighting = { Ambient = ambient, OutdoorAmbient = shade:Lerp(storm, gray * 0.6), Brightness = brightness * (weather.Sun + (1 - weather.Sun) * dark * 0.5), ExposureCompensation = exposure - gray * 0.1, ShadowSoftness = math.min(1, 0.25 + gray * 0.7 + dark * 0.2) },
		Atmosphere = { Color = haze:Lerp(storm, gray * 0.8), Decay = decay:Lerp(storm, gray * 0.7), Density = math.min(0.62, mood.Density * 0.86 + weather.Fog), Glare = 0.6 * (1 - gray) * (1 - dark), Haze = 0.9 + gray * 2 }, -- pouca névoa no sol: as nuvens ficam nítidas
		Grade = { TintColor = tint:Lerp(rgb(226, 234, 248), gray * 0.8), Saturation = 0.22 - gray * 0.26 - dark * 0.06 },
		Rays = { Intensity = rays * (1 - gray) },
		Clouds = { Color = color, Cover = cover, Density = density },
	}
end

local clock: number? = nil -- hora que o DayClient mandou
local busyUntil = 0 -- uma mudança de ilha ou de tempo está em andamento: a hora espera para não cortar

local held: Look? = nil -- a tela inicial tem luz própria

local function paint(seconds: number)
	local look = held or Scenery.look(place, sky, clock)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local function to(inst: Instance?, goal: { [string]: any })
		if inst then
			TweenService:Create(inst, info, goal):Play()
		end
	end
	if not clock and not held then
		look.Lighting.ClockTime = Scenery.Moods[place].Clock
	end
	to(Lighting, look.Lighting)
	to(Lighting:FindFirstChild("AnimeAtmosphere"), look.Atmosphere)
	to(Lighting:FindFirstChild("AnimeGrade"), look.Grade)
	to(Lighting:FindFirstChild("AnimeSunRays"), look.Rays)
	to(workspace.Terrain:FindFirstChild("AnimeClouds"), look.Clouds)
end

-- a hora mudou: repinta em linha com o relógio (chamado pelo DayClient)
function Scenery.setHour(hour: number, seconds: number)
	local first = clock == nil
	clock = hour
	if first or os.clock() >= busyUntil then
		paint(seconds)
	end
end

-- prende uma aparência (a da tela inicial) por cima da ilha, da hora e do tempo; nil devolve a do mundo
function Scenery.hold(look: Look?, seconds: number)
	held = look
	busyUntil = os.clock() + seconds
	if not look and clock then
		Lighting.ClockTime = clock
	end
	paint(seconds)
end

function Scenery.held(): boolean
	return held ~= nil
end

-- céu fechado de tempestade?
function Scenery.stormy(): boolean
	return sky.Gray >= 0.8
end

-- muda luz, névoa e nuvens aos poucos (chamado no cliente: cada jogador vê o clima de onde está)
function Scenery.applyMood(id: string)
	if Scenery.Moods[id] then
		place = id
		busyUntil = math.max(busyUntil, os.clock() + 2.5)
		paint(2.5)
	end
end

function Scenery.setWeather(weather: WeatherConfig.Weather, seconds: number)
	sky = weather
	busyUntil = os.clock() + seconds
	paint(seconds)
end

function Scenery.current(): string
	return place
end

return Scenery
