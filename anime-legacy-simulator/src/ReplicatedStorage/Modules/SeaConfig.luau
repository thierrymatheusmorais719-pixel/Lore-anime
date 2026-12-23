--!strict
-- SeaConfig (ModuleScript) — ReplicatedStorage > Modules > SeaConfig
-- Mar 1: tamanho do oceano e as ilhas de terreno natural que você visita de barco (as 4 ilhas principais ficam em
-- GameConfig.Islands e a cidade em MapConfig). Para mover, aumentar ou criar uma ilha, mexa só aqui.
-- As medidas são em studs. Y de Pads é a altura acima da água; X e Z são contados a partir do centro da ilha.

local SeaConfig = {}

export type Pad = { X: number, Z: number, R: number, Y: number } -- área plana (construções e lutas)
export type Camp = { Enemy: string, X: number, Z: number, R: number, Count: number }
export type Isle = {
	Id: string,
	Name: string,
	Center: Vector3,
	Radius: number,
	Style: string, -- Praia, Selva, Arena, Dunas, Neve, Forte, Ceu ou Magma
	Seed: number,
	Hill: number, -- altura dos morros
	Dock: number, -- lado do cais, em graus (0 = +X, 90 = +Z)
	KiMultiplier: number, -- bônus de treino na ilha
	Pads: { Pad },
	Camps: { Camp },
	Peak: { X: number, Z: number, R: number, H: number, Crater: number }?, -- montanha ou vulcão
	Float: { Y: number, R: number }?, -- ilha flutuante acima da ilha de baixo
}

SeaConfig.Name = "Mar 1"
SeaConfig.Water = -34 -- altura da superfície da água
SeaConfig.Half = 5200 -- o mar vai de -Half a +Half em X e em Z

SeaConfig.Isles = {
	{ Id = "Naufragio", Name = "Enseada do Naufrágio", Center = Vector3.new(-1250, 0, 900), Radius = 270, Style = "Praia", Seed = 3, Hill = 16, Dock = -36, KiMultiplier = 1.1,
		Pads = {}, Camps = { { Enemy = "Pirata", X = -70, Z = -80, R = 34, Count = 5 }, { Enemy = "Pirata", X = 10, Z = 110, R = 34, Count = 5 } } },
	{ Id = "Selva", Name = "Selva dos Ancestrais", Center = Vector3.new(-900, 0, 2700), Radius = 370, Style = "Selva", Seed = 11, Hill = 44, Dock = -72, KiMultiplier = 1.15,
		Pads = { { X = 0, Z = 40, R = 66, Y = 18 }, { X = -80, Z = 200, R = 34, Y = 12 } },
		Camps = { { Enemy = "GuardiaoSelva", X = -170, Z = -20, R = 36, Count = 5 }, { Enemy = "GuardiaoSelva", X = 170, Z = 30, R = 36, Count = 5 } } },
	{ Id = "Arena", Name = "Arena dos Campeões", Center = Vector3.new(-600, 0, -1700), Radius = 260, Style = "Arena", Seed = 19, Hill = 14, Dock = 70, KiMultiplier = 1.2,
		Pads = { { X = -40, Z = -60, R = 88, Y = 10 } }, Camps = { { Enemy = "Gladiador", X = -40, Z = -60, R = 30, Count = 8 } } },
	{ Id = "Dunas", Name = "Dunas de Âmbar", Center = Vector3.new(-3300, 0, 700), Radius = 430, Style = "Dunas", Seed = 27, Hill = 30, Dock = -12, KiMultiplier = 1.25,
		Pads = { { X = -130, Z = 40, R = 100, Y = 14 }, { X = 100, Z = 170, R = 46, Y = 7 } },
		Camps = { { Enemy = "Saqueador", X = 90, Z = -190, R = 38, Count = 6 }, { Enemy = "Saqueador", X = -90, Z = -210, R = 38, Count = 5 } } },
	{ Id = "Pico", Name = "Pico Branco", Center = Vector3.new(600, 0, -3900), Radius = 410, Style = "Neve", Seed = 35, Hill = 26, Dock = 98, KiMultiplier = 1.3,
		Pads = { { X = 90, Z = 230, R = 40, Y = 9 } }, Peak = { X = 40, Z = -110, R = 240, H = 200, Crater = 0 },
		Camps = { { Enemy = "GuerreiroGlacial", X = -230, Z = 90, R = 38, Count = 5 }, { Enemy = "GuerreiroGlacial", X = 240, Z = 100, R = 38, Count = 5 } } },
	{ Id = "Forte", Name = "Fortaleza da Maré", Center = Vector3.new(3400, 0, 2600), Radius = 320, Style = "Forte", Seed = 43, Hill = 12, Dock = -142, KiMultiplier = 1.35,
		Pads = { { X = 55, Z = 45, R = 125, Y = 12 } },
		Camps = { { Enemy = "SoldadoMare", X = -165, Z = 90, R = 34, Count = 5 }, { Enemy = "SoldadoMare", X = 90, Z = -160, R = 34, Count = 5 }, { Enemy = "BossAlmirante", X = 35, Z = 25, R = 0, Count = 1 } } },
	{ Id = "Jardins", Name = "Jardins do Céu", Center = Vector3.new(-3400, 0, -3600), Radius = 150, Style = "Ceu", Seed = 51, Hill = 10, Dock = 47, KiMultiplier = 1.4,
		Pads = { { X = 10, Z = -90, R = 46, Y = 0 } }, Float = { Y = 250, R = 270 },
		Camps = { { Enemy = "SentinelaCeleste", X = -120, Z = 20, R = 36, Count = 5 }, { Enemy = "SentinelaCeleste", X = 110, Z = -40, R = 36, Count = 5 } } },
	{ Id = "Caldeira", Name = "Caldeira Rubra", Center = Vector3.new(3900, 0, 300), Radius = 400, Style = "Magma", Seed = 59, Hill = 18, Dock = 176, KiMultiplier = 1.5,
		Pads = { { X = -190, Z = -120, R = 34, Y = 11 } }, Peak = { X = 80, Z = -20, R = 260, H = 190, Crater = 46 },
		Camps = { { Enemy = "ForjadorMagma", X = -90, Z = 230, R = 38, Count = 5 }, { Enemy = "ForjadorMagma", X = -60, Z = -270, R = 38, Count = 5 } } },
} :: { Isle }

-- cais das ilhas principais: elas são altas, então o caminho sai por uma ponte e desce uma rampa.
-- Dock = lado em graus, escolhido onde não há pedra nem casa no caminho (o teste sim_sea.luau confere).
SeaConfig.CliffDocks = {
	{ Id = "Vila", Dock = 85 },
	{ Id = "Floresta", Dock = 180 },
	{ Id = "Templo", Dock = 150 },
	{ Id = "Palacio", Dock = 180 },
}

local byId: { [string]: Isle } = {}
for _, isle in ipairs(SeaConfig.Isles) do
	byId[isle.Id] = isle
end

function SeaConfig.get(id: any): Isle?
	return byId[id]
end

return SeaConfig
