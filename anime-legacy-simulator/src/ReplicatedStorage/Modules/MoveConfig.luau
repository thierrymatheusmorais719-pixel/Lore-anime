--!strict
-- MoveConfig (ModuleScript) — ReplicatedStorage > Modules > MoveConfig
-- Números da movimentação (esquiva, pulo no ar, pouso), da defesa (bloqueio, quebra de guarda, defesa perfeita) e dos efeitos de
-- estado (queimadura, gelo, sangramento...). O servidor decide com estes valores; o cliente usa os mesmos só para desenhar.

local MoveConfig = {}

-- DASH: Q (ou dois toques em W, A, S ou D). É o sistema enviado pelo dono do jogo: Speed, Time, BackTime, Cooldown e Ghost são os do arquivo.
-- Do jogo: Cost = fôlego que gasta, Safe = segundos em que nenhum golpe acerta, no máximo uma vez a cada SafeEvery (quem confere é o servidor)
MoveConfig.Dash = { Key = Enum.KeyCode.Q, Cooldown = 0.2, Cost = 30, Speed = 92, Time = 0.5, BackTime = 0.52, Safe = 0.32, SafeEvery = 1.1, DoubleTap = 0.24, Ghost = 0.045, Fov = 18 }

-- PULO NO AR: espaço de novo, sem estar no chão
MoveConfig.AirJump = { Max = 3, Cost = 22, Gap = 0.2, Lift = 58 }

-- POUSO PESADO: caindo mais rápido que Speed (studs por segundo) levanta poeira e treme a câmera
MoveConfig.Landing = { Speed = 78, Heavy = 125 }

-- CORRIDA: o campo de visão abre
MoveConfig.SprintFov = 9

-- BLOQUEIO: segurar T. Pass = parte do dano que ainda entra; Posture = quanto a guarda aguenta
MoveConfig.Block = {
	Key = Enum.KeyCode.T,
	Pass = 0.25, HeavyPass = 0.45,
	Posture = 100, Light = 16, Heavy = 45, Regen = 18, RegenDelay = 1.2, -- quanto cada golpe gasta e quanto volta por segundo
	Slow = 0.45, -- anda devagar de guarda erguida
	ParryWindow = 0.22, -- segundos depois de erguer a guarda em que ela é perfeita
	ParryRest = 0.7, -- para valer de novo, a guarda precisa ter ficado baixa por este tempo
	ParryStun = 1.6, -- quem bateu fica atordoado
	ParryEnergy = 12, -- energia do Despertar
	BreakStun = 1.5, -- guarda quebrada: quem bloqueava fica atordoado
	Angle = -0.1, -- só segura golpes vindos da frente (produto escalar com o olhar)
}

-- GOLPE DOS INIMIGOS COMUNS: avisa Windup segundos antes de bater
MoveConfig.EnemySwing = { Every = 2.6, Windup = 0.55, Reach = 7, Damage = 4, BossDamage = 8, SlamDamage = 14, AutoFarmShare = 0.2 }

-- EFEITOS DE ESTADO. Share = parte do dano do golpe a cada Tick; Hold = segundos preso; Slow = velocidade enquanto dura
export type Status = { Name: string, Icon: string, Color: Color3, Duration: number, Tick: number, Share: number, Hold: number, Slow: number, Push: number }
MoveConfig.Status = {
	Queimadura = { Name = "Queimadura", Icon = "🔥", Color = Color3.fromRGB(255, 120, 30), Duration = 4, Tick = 0.5, Share = 0.06, Hold = 0, Slow = 1, Push = 0 },
	Congelamento = { Name = "Congelamento", Icon = "❄️", Color = Color3.fromRGB(150, 225, 255), Duration = 2.2, Tick = 0, Share = 0, Hold = 2.2, Slow = 1, Push = 0 },
	Sangramento = { Name = "Sangramento", Icon = "🩸", Color = Color3.fromRGB(200, 20, 36), Duration = 5, Tick = 1, Share = 0.08, Hold = 0, Slow = 1, Push = 0 }, -- o dobro em quem anda
	Atordoado = { Name = "Atordoado", Icon = "💫", Color = Color3.fromRGB(255, 226, 110), Duration = 1.3, Tick = 0, Share = 0, Hold = 1.3, Slow = 1, Push = 0 },
	Eletrificado = { Name = "Eletrificado", Icon = "⚡", Color = Color3.fromRGB(130, 170, 255), Duration = 3, Tick = 1, Share = 0.1, Hold = 0.35, Slow = 1, Push = 0 }, -- trava a cada choque
	Veneno = { Name = "Veneno", Icon = "☠️", Color = Color3.fromRGB(120, 210, 60), Duration = 8, Tick = 1, Share = 0.05, Hold = 0, Slow = 0.7, Push = 0 },
	Repulsao = { Name = "Repulsão", Icon = "💥", Color = Color3.fromRGB(230, 236, 255), Duration = 0.4, Tick = 0, Share = 0, Hold = 0.4, Slow = 1, Push = 24 },
} :: { [string]: Status }
MoveConfig.BossHold = 0.4 -- em bosses, quem prende dura menos...
MoveConfig.BossRest = 3 -- ...e só vale de novo depois destes segundos
MoveConfig.PlayerTick = 0.012 -- no PvP cada pulso tira esta parte da vida

return MoveConfig
