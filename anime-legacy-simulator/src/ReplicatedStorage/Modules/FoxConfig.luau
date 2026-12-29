--!strict
-- FoxConfig (ModuleScript) — ReplicatedStorage > Modules > FoxConfig
-- ENKO, A RAPOSA DAS NOVE CHAMAS: tamanho, arena e golpes. Vida e recompensa ficam em GameConfig.Enemies (BossRaposa).
-- Fase 1 (100% a 50% da vida): garra frontal, rugido de choque, salto esmagador e três jeitos de soltar a Bijudama: a esfera carregada, a rajada e a chuva.
-- Fase 2 (abaixo de 50%): tudo mais rápido, mais o raio que varre o chão e as investidas em cadeia.
-- Ela reveza: depois de um golpe de corpo vem uma Bijudama, e nunca o mesmo golpe duas vezes seguidas se houver outro pronto.
-- Warning = segundos entre o aviso no chão e o golpe; distâncias em studs.

local FoxConfig = {}

FoxConfig.Id = "BossRaposa"
FoxConfig.Isle = "Toca" -- a ilha dela (SeaConfig)
FoxConfig.Size = 85 / 0.28 / 85 -- 85 metros do focinho à garupa, como no arquivo do dono do jogo (1 stud = 0,28 m; a malha está em metros)
FoxConfig.Body = Vector3.new(25, 24, 62) -- corpo que recebe os golpes dos jogadores (vezes Size)
FoxConfig.BodyHeight = 62 -- altura do meio do corpo
FoxConfig.Mouth = Vector3.new(0, 50, -186) -- de onde sai a esfera (frente = -Z)
FoxConfig.Tails = 9
FoxConfig.TailSegments = 9

FoxConfig.Arena = 440 -- raio em que ela luta
FoxConfig.Wake = 400 -- acorda com alguém a esta distância do centro
FoxConfig.Forget = 10 -- segundos sem ninguém na arena até voltar para casa e se curar
FoxConfig.Walk = 36
FoxConfig.Run = 54 -- na fúria
FoxConfig.Turn = 1.3 -- radianos por segundo
FoxConfig.Near = 150 -- para de andar a esta distância do alvo
FoxConfig.RageAt = 0.5
FoxConfig.RageTime = 2.4 -- a entrada na fúria (ela não ataca nesse tempo)

export type Hit = { Warning: number, Rest: number, Radius: number, Damage: number, Push: number, Lift: number }
FoxConfig.Claw = { Warning = 1.5, Rest = 1.2, Radius = 62, Reach = 150, Damage = 26, Push = 90, Lift = 40, Range = 215 }
FoxConfig.Roar = { Warning = 2.6, Rest = 1.5, Radius = 230, Damage = 12, Push = 170, Lift = 65, Every = 16 }
FoxConfig.Leap = { Warning = 2.4, Rest = 1.7, Radius = 88, Damage = 36, Push = 130, Lift = 80, Crouch = 0.9, Height = 130, Every = 11 }
FoxConfig.Sphere = { Charge = 3.2, Lock = 2.1, Speed = 300, Range = 700, Core = 30, Rest = 1.8, Radius = 105, Damage = 48, Push = 160, Lift = 95, Every = 13, Crater = 26, Min = 150 } -- Lock = quando a mira trava
-- a rajada: Count bolinhas, uma atrás da outra; cada uma mira de novo e avisa no chão Lock segundos antes de sair
FoxConfig.Volley = { Charge = 1.3, Count = 5, Gap = 0.5, Lock = 0.75, Speed = 330, Core = 14, Rest = 1.2, Radius = 44, Damage = 15, Push = 80, Lift = 50, Every = 12, Crater = 5, Min = 110 }
-- a chuva: uma esfera sobe, estoura no céu e cai em pedaços; Fall = segundos entre o aviso e o impacto de cada um
FoxConfig.Rain = { Charge = 2.2, Up = 0.6, Count = 9, Rage = 13, Gap = 0.2, Fall = 1.6, Spread = 150, Core = 16, Rest = 0.8, Radius = 46, Damage = 16, Push = 80, Lift = 50, Every = 18, Crater = 5, Min = 0 }
-- o raio: varre um arco em volta dela; Points = as explosões ao longo do arco
FoxConfig.Beam = { Charge = 1.9, Sweep = 1.5, Arc = 100, Points = 7, Width = 13, Rest = 1.4, Radius = 42, Damage = 26, Push = 95, Lift = 60, Every = 16, Crater = 5, Min = 200, Far = 420 }
FoxConfig.Breath = 1.8 -- segundos andando entre uma Bijudama e outra
FoxConfig.Dash = { Count = 3, Warning = 1.25, Time = 0.55, Rest = 1.1, Length = 260, Width = 74, Damage = 24, Push = 110, Lift = 55, Every = 13 }
FoxConfig.RagePace = 0.72 -- na fúria, avisos e descansos encurtam para esta fração
FoxConfig.MinShare = 0.01 -- parte mínima do dano para entrar na divisão do prêmio

return FoxConfig
