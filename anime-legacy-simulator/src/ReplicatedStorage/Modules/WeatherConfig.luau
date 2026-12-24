--!strict
-- WeatherConfig (ModuleScript) — ReplicatedStorage > Modules > WeatherConfig
-- Os tempos do jogo: o que cada um muda no céu, na luz, na chuva, no vento e no mar. O servidor sorteia (WeatherService)
-- e cada cliente desenha (WeatherClient). Para um tempo novo, copie um item e mude os números.

export type Weather = {
	Id: string,
	Name: string,
	Chance: number, -- peso no sorteio (0 = só pelo menu ADM)
	Time: NumberRange, -- segundos de duração
	Cover: number, -- céu coberto por nuvens (0 a 1)
	CloudShade: number, -- 0 = nuvem branca, 1 = nuvem de chuva cor de chumbo
	Sun: number, -- força da luz do sol
	Gray: number, -- quanto as cores ficam cinzentas e frias
	Fog: number, -- névoa a mais (Atmosphere.Density)
	Rain: number, -- 0 = seco, 1 = temporal. Na ilha de neve vira neve e nas dunas vira vento de areia
	Wind: number, -- studs por segundo
	Waves: number, -- altura das ondas em mar aberto (1 = normal)
	Lightning: number, -- chance de raio a cada LightningSlot segundos (0 = nunca)
	Notice: string?, -- aviso para todos quando chega
}

local WeatherConfig = {
	Enabled = true,
	First = "Sol",
	WindAngle = 24, -- para onde o vento sopra, em graus (o mesmo das ondas)
	LightningSlot = 5, -- a cada tantos segundos pode cair um raio (a chance fica em cada tempo)
	LightningNear = 220, -- distância mínima da câmera, em studs
	LightningFar = 1200,
	SheetChance = 0.25, -- parte dos raios que só acende as nuvens por dentro
	ThunderSpeed = 900, -- studs por segundo: raio longe, trovão atrasado
	-- sons oficiais da conta Roblox na Creator Store
	Sounds = { Rain = "rbxassetid://1516791621", Thunder = { "rbxassetid://12222030", "rbxassetid://9120031442" } },
	List = {
		{ Id = "Sol", Name = "Sol", Chance = 40, Time = NumberRange.new(180, 300), Cover = 0.52, CloudShade = 0, Sun = 1, Gray = 0, Fog = 0, Rain = 0, Wind = 6, Waves = 1, Lightning = 0 },
		{ Id = "Nublado", Name = "Nublado", Chance = 20, Time = NumberRange.new(120, 200), Cover = 0.9, CloudShade = 0.62, Sun = 0.62, Gray = 0.4, Fog = 0.05, Rain = 0, Wind = 12, Waves = 1.15, Lightning = 0 },
		{ Id = "Chuva", Name = "Chuva", Chance = 20, Time = NumberRange.new(120, 200), Cover = 0.95, CloudShade = 0.78, Sun = 0.4, Gray = 0.65, Fog = 0.1, Rain = 0.55, Wind = 16, Waves = 1.25, Lightning = 0.45 },
		{ Id = "Tempestade", Name = "Tempestade", Chance = 10, Time = NumberRange.new(100, 160), Cover = 1, CloudShade = 1, Sun = 0.2, Gray = 0.85, Fog = 0.14, Rain = 1, Wind = 34, Waves = 1.6, Lightning = 0.85, Notice = "Tempestade chegando: ondas maiores no mar!" },
		{ Id = "Neblina", Name = "Neblina", Chance = 10, Time = NumberRange.new(90, 150), Cover = 0.8, CloudShade = 0.4, Sun = 0.6, Gray = 0.5, Fog = 0.24, Rain = 0, Wind = 3, Waves = 0.7, Lightning = 0 },
	} :: { Weather },
}

function WeatherConfig.get(id: any): Weather
	for _, w in ipairs(WeatherConfig.List) do
		if w.Id == id then
			return w
		end
	end
	return WeatherConfig.List[1]
end

function WeatherConfig.wind(speed: number): Vector3
	local a = math.rad(WeatherConfig.WindAngle)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * speed
end

return WeatherConfig
