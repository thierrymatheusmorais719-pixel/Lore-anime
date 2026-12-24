--!strict
-- SeaLifeConfig (ModuleScript) — ReplicatedStorage > Modules > SeaLifeConfig
-- Vida marinha e Boss Kraken: quantidade, tamanho, comportamento e golpes. Vida e recompensas ficam em GameConfig.Enemies.
-- As malhas estão em Modules.SeaMeshes (geradas por tools/fauna) e já trazem os pontos onde cada peça dobra; o jeito de nadar está em SeaPose.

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
}

local SeaLifeConfig = {}

-- animais mansos: só enfeitam, cada jogador vê os seus (não pesam no servidor)
SeaLifeConfig.Animals = {
	Palhaco = { Name = "Peixe-palhaço", Size = 1.5, Count = 2, Group = 8, Speed = 7, Coast = 80, Near = 35, Far = 170 },
	Cirurgiao = { Name = "Peixe-cirurgião", Size = 1.6, Count = 1, Group = 8, Speed = 8, Coast = 80, Near = 35, Far = 170 },
	Tartaruga = { Name = "Tartaruga-verde", Size = 1.1, Count = 2, Group = 1, Speed = 5, Coast = 25, Near = 50, Far = 220 },
	Polvo = { Name = "Polvo", Size = 1.05, Count = 2, Group = 1, Speed = 2.5, Coast = 95, Near = 60, Far = 200 },
	Orca = { Name = "Orca", Size = 0.85, Count = 1, Group = 3, Speed = 19, Coast = 170, Near = 110, Far = 330 },
	Golfinho = { Name = "Golfinho", Size = 0.95, Count = 1, Group = 4, Speed = 23, Coast = 110, Near = 70, Far = 270 },
	PeixeEspada = { Name = "Peixe-espada", Size = 1, Count = 1, Group = 2, Speed = 27, Coast = 140, Near = 70, Far = 280 },
	AguaViva = { Name = "Água-viva", Size = 0.85, Count = 1, Group = 6, Speed = 1.4, Coast = 90, Near = 30, Far = 130 },
	CavaloMarinho = { Name = "Cavalo-marinho", Size = 0.7, Count = 2, Group = 3, Speed = 1.6, Coast = 95, Near = 25, Far = 110 },
	ArraiaManta = { Name = "Arraia-manta", Size = 0.95, Count = 1, Group = 2, Speed = 10, Coast = 130, Near = 60, Far = 230 },
	Baleia = { Name = "Baleia-jubarte", Size = 1.35, Count = 1, Group = 1, Speed = 16, Coast = 260, Near = 170, Far = 420 },
} :: { [string]: Animal }
-- fundo do mar: todo quadrado do mapa tem recife, sempre igual. Só existe em volta da câmera, mas fica pronto antes de entrar na
-- vista e aparece aos poucos com a distância, então ninguém vê nada surgir
SeaLifeConfig.Reef = {
	Cell = 84, -- lado do quadrado
	Far = 340, -- até aqui se veem as peças grandes: montes, corais e algumas algas gigantes
	Near = 160, -- até aqui se vê tudo: capim, algas, plantas que brilham, estrelas-do-mar
	FarPhone = 220, NearPhone = 105, -- no celular
	Fade = 70, -- nos últimos studs de cada alcance a peça vai de invisível a inteira
	Ready = 60, -- fica montado esta distância antes de começar a aparecer
	Budget = 45, -- peças postas por quadro
	Wake = 200, -- começa a montar com a câmera até esta altura acima da água
	Coast = 100, -- distância das ilhas principais e da cidade
	Slope = 36, -- nas ilhas de terreno os corais descem pela encosta a partir daqui
	Radius = 24,
	Corals = 12, -- corais no recife do meio
	Loose = 7, -- corais soltos pelo resto do quadrado
	-- plantas por quadrado (além dos corais)
	Forest = 0.4, -- parte dos quadrados com floresta de algas gigantes
	Kelp = 8, -- algas gigantes numa floresta (fora dela aparece uma ou outra)
	Grass = 22, -- tufos de capim-marinho
	Ferns = 7, -- algas vermelhas
	Weeds = 10, -- algas de fita
	Lamps = 3, -- plantas que brilham no escuro
	Mobile = 0.5, -- no celular planta só esta parte
}
SeaLifeConfig.Forget = 1.5 -- o animal some quando fica a mais de Far * Forget da câmera

-- tubarões: inimigos de verdade (o servidor manda); nadam em volta de um ponto e perseguem quem estiver nadando
SeaLifeConfig.Shark = {
	Size = 0.85,
	Skins = { "TubaraoBranco", "TubaraoMartelo", "Tubarao" }, -- malhas de SeaMeshes; os pontos de ronda se alternam entre elas
	Patrol = 70, -- raio da ronda
	PatrolSpeed = 15,
	ChaseSpeed = 25, -- mais rápido que nadar; mais lento que barco
	Turn = 1.7, -- radianos por segundo
	Sight = 130,
	Leash = 260, -- não se afasta mais do que isto de casa
	CircleBoat = 34, -- em volta de barcos ele só ronda
	-- o bote: para, mostra uma faixa vermelha na água e só então dispara em linha reta; quem sair da faixa escapa
	Strike = { Range = 46, Warning = 1.05, Time = 0.42, Length = 62, Width = 15, Damage = 16, Push = 55, Rest = 1.5, Every = 4 },
	-- contra barcos: depois de rondar um pouco, uma cabeçada no casco (dano pequeno e empurrão)
	Ram = { After = 5, Every = 9, Damage = 7, Push = 42, Length = 84 },
	Heal = 25, -- de volta ao território, chegando a esta distância da ronda, recupera a vida
	Coast = 60,
	Homes = {
		V(620, 0, -420), V(-560, 0, 620), V(-640, 0, -560), V(150, 0, 900), V(1250, 0, -250), V(1500, 0, -900), V(-1500, 0, -1400), V(-300, 0, 1700),
		V(-2100, 0, 1500), V(2300, 0, 900), V(2900, 0, -1500), V(1300, 0, -2900), V(-2900, 0, -1300), V(2400, 0, 2500),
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
	Depth = 200, -- dorme enterrado abaixo da areia
	Arms = 8, ArmStart = 24, ArmHeight = 3, Segments = 15, SegmentLength = 14.5, Shrink = 0.89,
	Slam = { Interval = 5.5, Warning = 1.7, Radius = 24, MinReach = 48, MaxReach = 112, Damage = 30, Push = 85 },
	Ink = { Interval = 9, Warning = 1.9, Radius = 17, Range = 330, Balls = 3, Damage = 18, Push = 45 },
	Roar = { Interval = 15, Warning = 1.9, Trigger = 95, Radius = 135, Damage = 14, Push = 120 },
	Rage = 0.6, -- com metade da vida os intervalos encurtam para esta fração
}
export type Hit = { Warning: number, Radius: number, Damage: number, Push: number }

return SeaLifeConfig
