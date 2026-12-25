--!strict
-- NadoConfig (ModuleScript) — ReplicatedStorage > Modules > NadoConfig
-- Números da natação livre: velocidade, giro, fôlego, bolhas e câmera. Para deixar mais rápido, mais fácil ou mais difícil, mexa só aqui.
-- Baseado no "FREE Swim System" (livre para usar em jogos, por @skaterstudios / @momentumcash), adaptado ao boneco R6 e ao mar deste jogo.

local NadoConfig = {}

NadoConfig.Move = {
	Speed = 20, -- studs por segundo com a velocidade normal do personagem (16); acompanha corrida, gelo e veneno
	Max = 24.5, -- teto: o tubarão persegue a 25
	Ascend = 14, -- segurando o pulo
	Leap = 62, -- salto para fora da água
	Accel = 2.2, Brake = 2.8, -- quanto maior, mais rápido ganha ou perde velocidade
	Turn = 12, SpinTurn = 70, -- rapidez com que o corpo vira
	Force = 100000,
	MaxPitch = math.rad(82), -- nunca aponta reto para cima ou para baixo, para o corpo não virar de uma vez
}

NadoConfig.Water = {
	Enter = 1, -- a cintura precisa estar este tanto abaixo da superfície para começar a nadar
	Float = 0.8, -- boiando: cintura a esta fundura
	Near = 2.2, -- a partir daqui o corpo já é da superfície
	Buoy = 12, BuoyRise = 3, -- parado a menos desta fundura, o corpo boia de volta devagar (olhando para baixo, fica onde está)
	Dive = -0.42, -- olhando para baixo mais que isto e nadando para a frente: mergulha
	Shallow = 3.5, -- raso: com menos fundura que isto volta a andar
	Plunge = 26, -- a água freia a queda: por mais alto que caia, entra no máximo a esta velocidade
	Splash = 14, -- velocidade de queda que levanta água
}

-- GIRO: dois toques no pulo enquanto nada
NadoConfig.Spin = { Time = 0.45, Rest = 1.2, TapHold = 0.25, TapGap = 0.3 }

-- FÔLEGO DEBAIXO D'ÁGUA (Attribute "Ar" do jogador, de 0 a 1). Quem conta e quem machuca é o SERVIDOR
NadoConfig.Breath = {
	Drain = 24, -- segundos de ar
	Recover = 4.5, -- segundos para encher de novo
	Under = 1.2, -- a cabeça conta como embaixo d'água a partir desta fundura
	Damage = 0.15, -- parte da vida máxima perdida por segundo sem ar
	Low = 0.25, -- daqui para baixo a tela avisa; e quem parar de nadar sobe sozinho
	Rise = 9, -- do fundo do mar dá tempo de chegar vivo em cima
	Tick = 0.2,
	Calm = Color3.fromRGB(86, 176, 255), Warning = Color3.fromRGB(255, 206, 74), Critical = Color3.fromRGB(226, 62, 52),
}

NadoConfig.Bubbles = {
	Max = 64, MaxLow = 22,
	Color = Color3.fromRGB(190, 228, 255),
	Rise = 2.2, RisePerStud = 3.4, Drag = 2.6, Life = 9,
	Breath = { Min = 4, Max = 8, Every = { 1.8, 4.4 }, Small = 0.09, Big = 0.4 },
	Trail = { Base = 1.2, PerStud = 0.45, Most = 11, Small = 0.07, Big = 0.28 },
	Entry = 22, Spin = 16,
}

NadoConfig.Camera = { Speed = 9, Ascend = -6, Strain = -12, SpinPunch = -10, EntryPunch = 6, Roll = math.rad(7) }

NadoConfig.Trails = { Texture = "rbxassetid://14885103730", Range = 140, Time = 0.35 }
NadoConfig.Vignette = "rbxassetid://5340755835"
NadoConfig.Sounds = {
	Ambience = { Id = "rbxassetid://391263180", Volume = 0.35 },
	Bubbles = { Id = "rbxassetid://9125409840", Volume = 0.4 },
	Splash = { Id = "rbxassetid://9120585252", Volume = 0.6 },
	Drowning = { Id = "rbxassetid://114387695653355", Volume = 0.6 },
}

return NadoConfig
