--!strict
-- SeaConfig (ModuleScript) — ReplicatedStorage > Modules > SeaConfig
-- Mar 1: tamanho do oceano e as ilhas de terreno natural que você visita de barco (as 4 ilhas principais ficam em
-- GameConfig.Islands e a cidade em MapConfig). Para mover, aumentar ou criar uma ilha, mexa só aqui.
-- As medidas da lista são multiplicadas por SeaConfig.Grow quando o jogo abre: para aumentar ou diminuir todas as
-- ilhas do mar de uma vez, mude só esse número.
-- As medidas são em studs. Y de Pads é a altura acima da água; X e Z são contados a partir do centro da ilha.

local SeaConfig = {}

export type Pad = { X: number, Z: number, R: number, Y: number } -- área plana (construções e lutas)
export type Camp = { Enemy: string, X: number, Z: number, R: number, Count: number }
export type Isle = {
	Id: string,
	Name: string,
	Center: Vector3,
	Radius: number,
	Style: string, -- Praia, Bosque, Selva, Arena, Dunas, Neve, Forte, Ceu, Magma, Folhas, Toca ou Wano
	Seed: number,
	Hill: number, -- altura dos morros
	Dock: number, -- lado do cais, em graus (0 = +X, 90 = +Z)
	KiMultiplier: number, -- bônus de treino na ilha
	Pads: { Pad },
	Camps: { Camp },
	Peak: { X: number, Z: number, R: number, H: number, Crater: number }?, -- montanha ou vulcão
	Float: { Y: number, R: number }?, -- ilha flutuante acima da ilha de baixo
	Cliff: { X: number, Z: number, W: number, D: number, H: number }?, -- paredão de pedra: a frente fica em Z e olha para -Z; D = fundo do platô
}

SeaConfig.Name = "Mar 1"
SeaConfig.Water = -34 -- altura da superfície da água
SeaConfig.Depth = 94 -- fundura do mar aberto (30 + um múltiplo de 4, para casar com a grade do terreno)
SeaConfig.Bed = SeaConfig.Water - SeaConfig.Depth + 1 -- altura do chão de areia
SeaConfig.Sand = Color3.fromRGB(226, 204, 150)
-- cores da água: o mar 3D, a água do Terrain, os lagos e as fontes usam estas mesmas cores
-- (meio e crista do WaterSystemV5; Deep é um tom mais fundo do mesmo azul)
SeaConfig.Deep = Color3.fromRGB(27, 62, 98)
SeaConfig.Mid = Color3.fromRGB(46, 89, 118)
SeaConfig.Crest = Color3.fromRGB(155, 255, 255)
SeaConfig.Pond = Color3.fromRGB(18, 62, 118)
SeaConfig.Ripple = 0.3 -- marola da água do Terrain em dia calmo (a tempestade aumenta)
SeaConfig.Half = 5200 -- o mar vai de -Half a +Half em X e em Z

SeaConfig.Grow = 1.5 -- 1 = tamanho antigo; 1.5 = ilhas com mais que o dobro da área

SeaConfig.Isles = {
	{ Id = "Naufragio", Name = "Enseada do Naufrágio", Center = Vector3.new(-3500, 0, -700), Radius = 270, Style = "Praia", Seed = 3, Hill = 16, Dock = -36, KiMultiplier = 1.1,
		Pads = {}, Camps = { { Enemy = "Pirata", X = -70, Z = -80, R = 34, Count = 6 }, { Enemy = "Pirata", X = 10, Z = 110, R = 34, Count = 6 } } },
	{ Id = "Bosque", Name = "Bosque Selvagem", Center = Vector3.new(-3500, 0, -2050), Radius = 290, Style = "Bosque", Seed = 73, Hill = 24, Dock = 19, KiMultiplier = 1.12,
		Pads = { { X = 0, Z = 10, R = 40, Y = 15 }, { X = -222, Z = 10, R = 38, Y = 13 }, { X = 96, Z = 146, R = 30, Y = 9 } },
		Camps = { { Enemy = "LoboSelvagem", X = 70, Z = -130, R = 36, Count = 5 }, { Enemy = "Cacador", X = -34, Z = 172, R = 34, Count = 6 }, { Enemy = "TigreListrado", X = -118, Z = -118, R = 36, Count = 4 },
			{ Enemy = "UrsoPardo", X = -146, Z = 104, R = 38, Count = 4 }, { Enemy = "BossUrso", X = -210, Z = 10, R = 0, Count = 1 } } },
	{ Id = "Selva", Name = "Selva dos Ancestrais", Center = Vector3.new(-1400, 0, 3720), Radius = 370, Style = "Selva", Seed = 11, Hill = 44, Dock = -72, KiMultiplier = 1.15,
		Pads = { { X = 0, Z = 40, R = 66, Y = 18 }, { X = -80, Z = 200, R = 34, Y = 12 } },
		Camps = { { Enemy = "GuardiaoSelva", X = -170, Z = -20, R = 36, Count = 6 }, { Enemy = "GuardiaoSelva", X = 170, Z = 30, R = 36, Count = 6 } } },
	{ Id = "Arena", Name = "Arena dos Campeões", Center = Vector3.new(-900, 0, -3500), Radius = 260, Style = "Arena", Seed = 19, Hill = 14, Dock = 70, KiMultiplier = 1.2,
		Pads = { { X = -40, Z = -60, R = 88, Y = 10 } }, Camps = { { Enemy = "Gladiador", X = -40, Z = -60, R = 30, Count = 9 } } },
	{ Id = "Dunas", Name = "Dunas de Âmbar", Center = Vector3.new(-3820, 0, 900), Radius = 430, Style = "Dunas", Seed = 27, Hill = 30, Dock = -12, KiMultiplier = 1.25,
		Pads = { { X = -130, Z = 40, R = 100, Y = 14 }, { X = 100, Z = 170, R = 46, Y = 7 } },
		Camps = { { Enemy = "Saqueador", X = 90, Z = -190, R = 38, Count = 6 }, { Enemy = "Saqueador", X = -90, Z = -210, R = 38, Count = 6 } } },
	{ Id = "Pico", Name = "Pico Branco", Center = Vector3.new(600, 0, -3900), Radius = 410, Style = "Neve", Seed = 35, Hill = 26, Dock = 98, KiMultiplier = 1.3,
		Pads = { { X = 90, Z = 230, R = 40, Y = 9 } }, Peak = { X = 40, Z = -110, R = 240, H = 200, Crater = 0 },
		Camps = { { Enemy = "GuerreiroGlacial", X = -230, Z = 90, R = 38, Count = 6 }, { Enemy = "GuerreiroGlacial", X = 240, Z = 100, R = 38, Count = 6 } } },
	{ Id = "Forte", Name = "Fortaleza da Maré", Center = Vector3.new(3400, 0, 2600), Radius = 320, Style = "Forte", Seed = 43, Hill = 12, Dock = -142, KiMultiplier = 1.35,
		Pads = { { X = 55, Z = 45, R = 125, Y = 12 } },
		Camps = { { Enemy = "SoldadoMare", X = -165, Z = 90, R = 34, Count = 6 }, { Enemy = "SoldadoMare", X = 90, Z = -160, R = 34, Count = 6 }, { Enemy = "BossAlmirante", X = 35, Z = 25, R = 0, Count = 1 } } },
	{ Id = "Jardins", Name = "Jardins do Céu", Center = Vector3.new(-3400, 0, -3600), Radius = 150, Style = "Ceu", Seed = 51, Hill = 10, Dock = 47, KiMultiplier = 1.4,
		Pads = { { X = 10, Z = -90, R = 46, Y = 0 } }, Float = { Y = 250, R = 270 },
		Camps = { { Enemy = "SentinelaCeleste", X = -120, Z = 20, R = 36, Count = 6 }, { Enemy = "SentinelaCeleste", X = 110, Z = -40, R = 36, Count = 6 } } },
	{ Id = "Caldeira", Name = "Caldeira Rubra", Center = Vector3.new(3900, 0, 300), Radius = 400, Style = "Magma", Seed = 59, Hill = 18, Dock = 176, KiMultiplier = 1.5,
		Pads = { { X = -190, Z = -120, R = 34, Y = 11 } }, Peak = { X = 80, Z = -20, R = 260, H = 190, Crater = 46 },
		Camps = { { Enemy = "ForjadorMagma", X = -90, Z = 230, R = 38, Count = 6 }, { Enemy = "ForjadorMagma", X = -60, Z = -270, R = 38, Count = 6 } } },
	{ Id = "Folhas", Name = "Aldeia das Mil Folhas", Center = Vector3.new(1500, 0, 3750), Radius = 430, Style = "Folhas", Seed = 67, Hill = 26, Dock = -90, KiMultiplier = 1.28,
		Pads = { { X = 0, Z = -110, R = 215, Y = 12 }, { X = 268, Z = 30, R = 122, Y = 12 }, { X = -92, Z = 76, R = 32, Y = 12 }, { X = 92, Z = 76, R = 32, Y = 12 }, { X = 0, Z = -358, R = 42, Y = 11 } }, Cliff = { X = 0, Z = 95, W = 215, D = 62, H = 104 },
		Camps = { { Enemy = "NinjaErrante", X = -235, Z = -30, R = 38, Count = 6 }, { Enemy = "NinjaErrante", X = 215, Z = -160, R = 38, Count = 6 } } },
	-- a ilha da raposa: um campo aberto do tamanho dela
	{ Id = "Toca", Name = "Toca da Raposa", Center = Vector3.new(4300, 0, 4350), Radius = 470, Style = "Toca", Seed = 81, Hill = 14, Dock = -90, KiMultiplier = 1.45,
		Pads = { { X = 0, Z = 0, R = 350, Y = 9 } }, Camps = { { Enemy = "BossRaposa", X = 0, Z = 40, R = 0, Count = 1 } } },
	-- o mapa enviado pelo dono do jogo (módulo Wano): o relevo e as construções vêm do arquivo, no canto mais longe da ilha inicial
	{ Id = "Wano", Name = "Wano", Center = Vector3.new(-4500, 0, 4500), Radius = 334, Style = "Wano", Seed = 91, Hill = 0, Dock = -91.15, KiMultiplier = 1.6,
		Pads = {}, Camps = { { Enemy = "SamuraiErrante", X = -74, Z = -117, R = 24, Count = 6 }, { Enemy = "SamuraiErrante", X = 112, Z = -31, R = 24, Count = 6 }, { Enemy = "SamuraiErrante", X = -202, Z = 62, R = 24, Count = 6 }, { Enemy = "SamuraiErrante", X = 40, Z = 169, R = 24, Count = 6 } } },
} :: { Isle }

-- a muralha de pedra da Aldeia: sai das duas pontas do paredão dos rostos e fecha a volta inteira. Medidas finais, em studs a
-- partir do centro da ilha. A curva é uma elipse "quadrada"; Gaps são as passagens (linha do meio e metade da largura).
SeaConfig.Wall = {
	Isle = "Folhas",
	Z = -199, -- meio da aldeia
	A = 208, Front = 342, Back = 420, -- do meio até a parede: para os lados, para o portão e para o paredão
	Power = 3,
	Height = 84, -- acima da água
	Face = 9, Top = 27, Outer = 40, -- a face sobe em 9 studs, o alto é plano até 27 e o lado de fora desce até 40
	Gaps = {
		{ X1 = 0, Z1 = -640, X2 = 0, Z2 = -480, Half = 43 }, -- portão
		{ X1 = 150, Z1 = -76, X2 = 270, Z2 = 12, Half = 15 }, -- clareira da raposa
		{ X1 = -150, Z1 = -84, X2 = -285, Z2 = -74, Half = 13 }, -- trilha do mirante
	},
}

-- rostos esculpidos no paredão da Aldeia (malhas de SeaMeshes/Guardioes; X em studs a partir do centro da ilha, Y acima da água)
SeaConfig.Faces = {
	{ Piece = "Rosto1", X = -81, Y = 74, Scale = 1.95 },
	{ Piece = "Rosto2", X = -27, Y = 76, Scale = 1.95 },
	{ Piece = "Rosto3", X = 27, Y = 76, Scale = 1.95 },
	{ Piece = "Rosto4", X = 81, Y = 74, Scale = 1.95 },
}

-- cais das ilhas principais: elas são altas, então o caminho sai por uma ponte e desce uma rampa.
-- Dock = lado em graus, escolhido onde não há pedra nem casa no caminho (o teste sim_sea.luau confere).
SeaConfig.CliffDocks = {
	{ Id = "Vila", Dock = 85 },
	{ Id = "Floresta", Dock = 180 },
	{ Id = "Templo", Dock = 150 },
	{ Id = "Palacio", Dock = 180 },
}

local byId: { [string]: Isle } = {}
local k = SeaConfig.Grow
for _, isle in ipairs(SeaConfig.Isles) do
	isle.Radius *= k
	isle.Hill *= 1.2
	for _, spot in ipairs(isle.Pads) do
		spot.X, spot.Z = spot.X * k, spot.Z * k
	end
	for _, camp in ipairs(isle.Camps) do
		camp.X, camp.Z = camp.X * k, camp.Z * k
	end
	local peak, float = isle.Peak, isle.Float
	if peak then
		peak.X, peak.Z, peak.R = peak.X * k, peak.Z * k, peak.R * k
		peak.H *= 1.35
		peak.Crater *= 1.3
	end
	if float then
		float.R *= k
	end
	local cliff = isle.Cliff
	if cliff then
		cliff.X, cliff.Z, cliff.W, cliff.D = cliff.X * k, cliff.Z * k, cliff.W * k, cliff.D * k
	end
	byId[isle.Id] = isle
end

function SeaConfig.get(id: any): Isle?
	return byId[id]
end

return SeaConfig
