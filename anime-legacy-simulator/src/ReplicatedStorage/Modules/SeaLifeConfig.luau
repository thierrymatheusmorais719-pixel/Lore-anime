--!strict
-- SeaLifeConfig (ModuleScript) — ReplicatedStorage > Modules > SeaLifeConfig
-- Vida marinha e Boss Kraken: quantidade, tamanho, comportamento e golpes. Vida e recompensas ficam em GameConfig.Enemies.
-- As malhas estão em Modules.SeaMeshes (geradas por tools/fauna); as juntas abaixo são os pontos onde cada peça dobra.

local SeaConfig = require(script.Parent:WaitForChild("SeaConfig"))
local V = Vector3.new

export type Animal = {
	Name: string,
	Size: number, -- multiplica o tamanho da malha
	Count: number, -- quantos (ou quantos cardumes) existem em volta de cada jogador
	Group: number, -- animais por grupo
	Speed: number, -- studs por segundo
	Coast: number, -- distância mínima da costa
	Near: number, -- nasce entre Near e Far studs da câmera
	Far: number,
	Joints: { [string]: Vector3 },
}

local SeaLifeConfig = {}

-- animais mansos: só enfeitam, cada jogador vê os seus (não pesam no servidor)
SeaLifeConfig.Animals = {
	Palhaco = { Name = "Peixe-palhaço", Size = 1.5, Count = 2, Group = 8, Speed = 7, Coast = 80, Near = 35, Far = 170, Joints = { Tail = V(0, 0, 1.5) } },
	Cirurgiao = { Name = "Peixe-cirurgião", Size = 1.6, Count = 1, Group = 8, Speed = 8, Coast = 80, Near = 35, Far = 170, Joints = { Tail = V(0, 0, 1.6) } },
	Tartaruga = { Name = "Tartaruga-verde", Size = 1.1, Count = 2, Group = 1, Speed = 5, Coast = 25, Near = 50, Far = 220,
		Joints = { FinL = V(-3, -0.35, -2.9), FinR = V(3, -0.35, -2.9), LegL = V(-2.5, -0.4, 3.2), LegR = V(2.5, -0.4, 3.2) } },
	Polvo = { Name = "Polvo", Size = 1.05, Count = 2, Group = 1, Speed = 2.5, Coast = 95, Near = 60, Far = 200, Joints = {} },
	Baleia = { Name = "Baleia-jubarte", Size = 1.35, Count = 1, Group = 1, Speed = 16, Coast = 260, Near = 170, Far = 420,
		Joints = { Tail = V(0, 0.6, 9), FinL = V(-4.6, -2.6, -9.6), FinR = V(4.6, -2.6, -9.6) } },
} :: { [string]: Animal }
-- recifes no fundo de areia: cada jogador monta os seus em volta da câmera, sempre nos mesmos lugares
SeaLifeConfig.Reef = {
	Cell = 84, -- lado do quadrado; cada quadrado tem no máximo um recife
	Chance = 0.7, -- parte dos quadrados que tem recife; o resto é areia com algas soltas
	View = 160, -- distância em que o recife aparece
	Coast = 95, -- mais perto da ilha o chão já sobe
	Radius = 24,
	Corals = 12, -- corais por recife
}
SeaLifeConfig.Forget = 1.5 -- o animal some quando fica a mais de Far * Forget da câmera

-- tubarões: inimigos de verdade (o servidor manda); nadam em volta de um ponto e perseguem quem estiver nadando
SeaLifeConfig.Shark = {
	Size = 0.85,
	Joints = { Tail = V(0, 0.3, 6.2), Jaw = V(0, -1.15, -8.1) },
	Patrol = 70, -- raio da ronda
	PatrolSpeed = 15,
	ChaseSpeed = 25, -- mais rápido que nadar; mais lento que barco
	Turn = 1.7, -- radianos por segundo
	Sight = 130,
	Leash = 260, -- não se afasta mais do que isto de casa
	CircleBoat = 34, -- em volta de barcos ele só ronda
	BiteRange = 13,
	BiteDamage = 12,
	BiteInterval = 2.6,
	Coast = 60,
	Homes = {
		V(620, 0, -420), V(-560, 0, 620), V(-640, 0, -560), V(150, 0, 900), V(1250, 0, -250), V(1500, 0, -900), V(-1500, 0, -1400), V(-300, 0, 1700),
		V(-2100, 0, 1500), V(2300, 0, 900), V(2900, 0, -1500), V(1300, 0, -2900), V(-2300, 0, -700), V(2400, 0, 2500),
	},
}

-- BOSS KRAKEN
SeaLifeConfig.Kraken = {
	Lair = V(700, SeaConfig.Water, -1250), -- mar aberto, ao norte da vila
	Rock = V(700, SeaConfig.Water, -1068), -- rochedo onde dá para ficar em pé
	Size = 1,
	Body = 25, -- raio do corpo que segura os barcos
	Lift = 4, -- altura da base acima da linha d'água
	Wake = 430, -- acorda com alguém a esta distância
	Sleep = 700, -- volta para o fundo quando todos passam disto por SleepTime segundos
	SleepTime = 12,
	RiseTime = 3.6, -- subindo ele não leva dano
	Depth = 135,
	Arms = 8, ArmStart = 24, ArmHeight = 3, Segments = 15, SegmentLength = 14.5, Shrink = 0.89,
	Slam = { Interval = 5.5, Warning = 1.7, Radius = 24, MinReach = 48, MaxReach = 112, Damage = 30, Push = 85 },
	Ink = { Interval = 9, Warning = 1.9, Radius = 17, Range = 330, Balls = 3, Damage = 18, Push = 45 },
	Roar = { Interval = 15, Warning = 1.9, Trigger = 95, Radius = 135, Damage = 14, Push = 120 },
	Rage = 0.6, -- com metade da vida os intervalos encurtam para esta fração
}
export type Hit = { Warning: number, Radius: number, Damage: number, Push: number }

return SeaLifeConfig
