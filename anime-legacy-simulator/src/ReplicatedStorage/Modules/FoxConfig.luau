--!strict
-- FoxConfig (ModuleScript) — ReplicatedStorage > Modules > FoxConfig
-- ENKO, A RAPOSA DAS NOVE CHAMAS: tamanho, arena e golpes. Vida e recompensa ficam em GameConfig.Enemies (BossRaposa).
-- Fase 1 (100% a 50% da vida): garra frontal, rugido de choque e salto esmagador.
-- Fase 2 (abaixo de 50%): tudo mais rápido, esfera carregada e investidas em cadeia.
-- Warning = segundos entre o aviso no chão e o golpe; distâncias em studs.

local FoxConfig = {}

FoxConfig.Id = "BossRaposa"
FoxConfig.Size = 1.56 -- multiplica a malha: perto de 110 studs de altura até a ponta das caudas
FoxConfig.Body = Vector3.new(17, 26, 44) -- corpo que recebe os golpes dos jogadores (vezes Size)
FoxConfig.BodyHeight = 25 -- altura do meio do corpo
FoxConfig.Mouth = Vector3.new(0, 25, -54) -- de onde sai a esfera (frente = -Z)
FoxConfig.Tails = 9
FoxConfig.TailSegments = 9

FoxConfig.Arena = 140 -- raio em que ela luta
FoxConfig.Wake = 125 -- acorda com alguém a esta distância do centro
FoxConfig.Forget = 10 -- segundos sem ninguém na arena até voltar para casa e se curar
FoxConfig.Walk = 17
FoxConfig.Run = 25 -- na fúria
FoxConfig.Turn = 2.4 -- radianos por segundo
FoxConfig.Near = 46 -- para de andar a esta distância do alvo
FoxConfig.RageAt = 0.5
FoxConfig.RageTime = 2.4 -- a entrada na fúria (ela não ataca nesse tempo)

export type Hit = { Warning: number, Rest: number, Radius: number, Damage: number, Push: number, Lift: number }
FoxConfig.Claw = { Warning = 1.0, Rest = 1.1, Radius = 27, Reach = 42, Damage = 26, Push = 60, Lift = 30, Range = 69 }
FoxConfig.Roar = { Warning = 1.35, Rest = 1.4, Radius = 72, Damage = 12, Push = 125, Lift = 55, Every = 14 }
FoxConfig.Leap = { Warning = 1.7, Rest = 1.5, Radius = 32, Damage = 36, Push = 95, Lift = 70, Crouch = 0.7, Height = 62, Every = 9 }
FoxConfig.Sphere = { Charge = 2.9, Lock = 1.9, Speed = 170, Range = 290, Core = 13, Rest = 1.6, Radius = 56, Damage = 48, Push = 130, Lift = 85, Every = 13, Crater = 14 } -- Lock = quando a mira trava e o chão avisa; Core = tamanho da bola; Radius = alcance da explosão; Crater = segundos
FoxConfig.Dash = { Count = 3, Warning = 0.75, Time = 0.34, Rest = 0.9, Length = 84, Width = 23, Damage = 24, Push = 80, Lift = 45, Every = 11 }
FoxConfig.RagePace = 0.72 -- na fúria, avisos e descansos encurtam para esta fração
FoxConfig.MinShare = 0.01 -- parte mínima do dano para entrar na divisão do prêmio

return FoxConfig
