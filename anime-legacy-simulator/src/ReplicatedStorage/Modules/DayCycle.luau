--!strict
-- DayCycle (ModuleScript) — ReplicatedStorage > Modules > DayCycle
-- O relógio do mundo. O servidor só guarda "que horas eram e quando" (atributos DayFrom e DayAt do Workspace); a hora de agora
-- sai da mesma conta em todos os clientes, então ninguém precisa receber a hora pela rede a cada instante.
-- Cada fase diz a cor do céu, da névoa e da sombra; o Scenery mistura a fase com as cores próprias de cada ilha.

local DayCycle = {
	Enabled = true, -- false = cada ilha volta a ter hora fixa (Scenery.Moods[...].Clock)
	Start = 9, -- hora em que o servidor abre
	DayMinutes = 14, -- minutos reais das 6h às 18h
	NightMinutes = 6, -- minutos reais das 18h às 6h
	LampsOn = 17.7, -- as lanternas acendem uma a uma a partir daqui...
	LampsOff = 5.7, -- ...e apagam a partir daqui
	LampsSpread = 0.8, -- horas entre a primeira e a última
	-- botões do menu ADM
	Presets = { { Id = "Amanhecer", Hour = 6.2 }, { Id = "MeioDia", Hour = 12 }, { Id = "PorDoSol", Hour = 17.6 }, { Id = "Noite", Hour = 22 } },
}

export type Phase = {
	At: number, -- hora
	Mix: number, -- quanto a fase manda nas cores (0 = só as da ilha, 1 = só as da fase)
	Night: number, -- 0 = dia, 1 = noite fechada
	Brightness: number, -- Lighting.Brightness com céu limpo
	Exposure: number, -- Lighting.ExposureCompensation
	Rays: number, -- SunRaysEffect.Intensity
	Haze: Color3, -- Atmosphere.Color
	Decay: Color3, -- Atmosphere.Decay
	Shade: Color3, -- Lighting.OutdoorAmbient
	Ambient: Color3, -- Lighting.Ambient (dentro das casas)
	Tint: Color3, -- ColorCorrection.TintColor
	Cloud: Color3,
}
local rgb = Color3.fromRGB
local NIGHT = { Mix = 0.88, Night = 1, Brightness = 1.35, Exposure = 0.3, Rays = 0, Haze = rgb(62, 84, 142), Decay = rgb(24, 30, 66), Shade = rgb(84, 100, 156), Ambient = rgb(52, 54, 88), Tint = rgb(222, 232, 255), Cloud = rgb(56, 66, 104) }
local function night(at: number): Phase
	local p = table.clone(NIGHT) :: any
	p.At = at
	return p
end
DayCycle.Phases = {
	night(0),
	night(4.7),
	{ At = 6.1, Mix = 0.72, Night = 0.25, Brightness = 1.7, Exposure = 0.18, Rays = 0.12, Haze = rgb(255, 186, 164), Decay = rgb(112, 96, 168), Shade = rgb(140, 128, 170), Ambient = rgb(74, 64, 96), Tint = rgb(255, 238, 230), Cloud = rgb(255, 206, 196) }, -- amanhecer rosado
	{ At = 8, Mix = 0.35, Night = 0, Brightness = 2.7, Exposure = 0.15, Rays = 0.08, Haze = rgb(255, 232, 206), Decay = rgb(118, 134, 196), Shade = rgb(144, 150, 180), Ambient = rgb(72, 66, 92), Tint = rgb(255, 250, 242), Cloud = rgb(255, 248, 240) },
	{ At = 12, Mix = 0.55, Night = 0, Brightness = 3.1, Exposure = 0.12, Rays = 0.05, Haze = rgb(208, 230, 252), Decay = rgb(104, 140, 204), Shade = rgb(150, 160, 184), Ambient = rgb(78, 78, 98), Tint = rgb(255, 254, 250), Cloud = rgb(255, 255, 255) }, -- meio-dia limpo
	{ At = 15.5, Mix = 0, Night = 0, Brightness = 3, Exposure = 0.15, Rays = 0.09, Haze = rgb(255, 214, 190), Decay = rgb(120, 100, 170), Shade = rgb(135, 140, 175), Ambient = rgb(70, 60, 90), Tint = rgb(255, 246, 236), Cloud = rgb(255, 240, 232) }, -- tarde: as cores de cada ilha
	{ At = 17.6, Mix = 0.7, Night = 0.12, Brightness = 2.3, Exposure = 0.17, Rays = 0.14, Haze = rgb(255, 146, 104), Decay = rgb(112, 60, 128), Shade = rgb(142, 112, 156), Ambient = rgb(74, 56, 88), Tint = rgb(255, 232, 216), Cloud = rgb(255, 176, 146) }, -- pôr do sol
	{ At = 18.6, Mix = 0.8, Night = 0.6, Brightness = 1.4, Exposure = 0.24, Rays = 0, Haze = rgb(150, 104, 148), Decay = rgb(56, 46, 108), Shade = rgb(108, 104, 160), Ambient = rgb(60, 54, 90), Tint = rgb(238, 230, 250), Cloud = rgb(150, 112, 148) }, -- hora azul
	night(19.8),
	night(24),
} :: { Phase }

local DAY_START, DAY_END = 6, 18
local dayLength, nightLength = DayCycle.DayMinutes * 60, DayCycle.NightMinutes * 60
local full = dayLength + nightLength

-- hora do relógio <-> segundos desde as 6h (a noite passa mais depressa que o dia)
local function toSeconds(hour: number): number
	local h = (hour - DAY_START) % 24
	local day = DAY_END - DAY_START
	return if h < day then h / day * dayLength else dayLength + (h - day) / (24 - day) * nightLength
end
local function toHour(seconds: number): number
	local s = seconds % full
	local day = DAY_END - DAY_START
	return (DAY_START + (if s < dayLength then s / dayLength * day else day + (s - dayLength) / nightLength * (24 - day))) % 24
end

-- hora de agora (0 a 24)
function DayCycle.clock(now: number?): number
	local from, at = workspace:GetAttribute("DayFrom"), workspace:GetAttribute("DayAt")
	if type(from) ~= "number" or type(at) ~= "number" then
		return DayCycle.Start
	end
	return toHour(toSeconds(from) + (now or workspace:GetServerTimeNow()) - at)
end

-- só o servidor chama
function DayCycle.set(hour: number)
	workspace:SetAttribute("DayFrom", hour % 24)
	workspace:SetAttribute("DayAt", workspace:GetServerTimeNow())
end

-- mistura suave entre as duas fases vizinhas
function DayCycle.phase(hour: number): Phase
	local h = hour % 24
	local list = DayCycle.Phases
	for i = 2, #list do
		local a, b = list[i - 1], list[i]
		if h <= b.At then
			local k = (h - a.At) / (b.At - a.At)
			k = k * k * (3 - 2 * k)
			local out: any = {}
			for key, from in pairs(a :: any) do
				local to = (b :: any)[key]
				out[key] = if type(from) == "number" then from + (to - from) * k else from:Lerp(to, k)
			end
			out.At = h
			return out
		end
	end
	return list[1]
end

-- a lanterna número `luck` (0 a 1) está acesa a esta hora?
function DayCycle.lampOn(hour: number, luck: number): boolean
	local late = luck * DayCycle.LampsSpread
	return hour >= DayCycle.LampsOn + late or hour < DayCycle.LampsOff + late
end

return DayCycle
