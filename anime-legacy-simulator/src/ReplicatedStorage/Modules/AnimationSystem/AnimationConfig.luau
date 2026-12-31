--!strict
-- AnimationConfig (ModuleScript) — ReplicatedStorage > Modules > AnimationSystem > AnimationConfig
-- Todos os ajustes das animações R6 do jogador. Mude os números aqui; não precisa mexer nos outros módulos.
-- As poses em si são feitas no Blender: tools/anim/clipes.py.

local Config = {}

Config.Ativo = true -- false = volta para a animação padrão do Roblox (o script Animate só é desligado, nunca apagado)

-- PACOTE R6 do dono do jogo: em cada estado, qual animação do pacote toca no lugar da nossa.
-- Parado, andar, correr e pular usam as poses desenhadas para este jogo (tools/anim/clipes.py), como o dono pediu; o gesto de apontar é do
-- pacote. Para voltar a andar e correr com o pacote, mude CorridaDoPacote para true: as animações dele continuam guardadas
Config.Pacote = true
Config.CorridaDoPacote = false
Config.Troca = { Point = "PackPoint" } :: { [string]: string }
if Config.CorridaDoPacote then
	Config.Troca = {
		Idle = "PackIdle", IdleAjusta = "PackIdle2", IdlePeso = "PackIdle2", Walk = "PackWalk", Run = "PackRun", Back = "PackBack",
		WalkStop = "PackStop", Jump = "PackJump", Rise = "PackFall", Apex = "PackFall", Fall = "PackFall", Point = "PackPoint",
	}
end
-- PACOTE DE MOVIMENTO do dono do jogo ("35+ General Movement"): é a animação atual do jogador. O que o pacote não tem (queda,
-- andar de costas, arrancada, freada, golpes, nado, sentar) continua com as poses do jogo. false = volta tudo ao que era antes
Config.MovimentoPack = true
if Config.MovimentoPack then
	for state, name in pairs({
		Idle = "MovIdle", IdleAjusta = "MovIdle", IdlePeso = "MovIdle", CombatIdle = "MovGuard", -- parado e em guarda
		Walk = "MovWalk2", Jog = "MovJog", Run = "MovRun3", RunNinja = "MovRun3", -- também há MovWalk, MovRun1 e MovRun2: basta trocar o nome (o pé escorrega mais nelas)
		 SideR = "MovSideR", SideL = "MovSideL", WalkStop = "MovStop",
		Jump = "MovJump", Climb = "MovClimb", LandSoft = "MovLand1", LandSoftB = "MovLand3", LandHard = "MovLand2", LandRoll = "MovRollR", LandRollB = "MovRollL",
		DashB = "MovDashB", DashR = "MovDashR1", DashL = "MovDashL1",
	}) do
		Config.Troca[state] = name
	end
end
Config.Varia = (if Config.MovimentoPack then { DashR = { "MovDashR1", "MovDashR2", "MovDashR3" }, DashL = { "MovDashL1", "MovDashL2", "MovDashL3" } } else {}) :: { [string]: { string } } -- a cada vez, uma
-- DASH do dono do jogo ("dash system"): as cinco animações dele. false = volta às esquivas do pacote de movimento
Config.DashPack = true
if Config.DashPack then
	Config.Troca.DashF, Config.Troca.DashR, Config.Troca.DashL, Config.Troca.DashB = "DashFrente1", "DashDireita", "DashEsquerda", "DashTras"
	Config.Varia = { DashF = { "DashFrente1", "DashFrente2" } } -- para a frente são duas, que se revezam
end
-- MOVIMENTO V2 do dono do jogo (OS_Movement_V2.rbxl): parado, andar, trote, corrida, pulo, queda e pouso. É a animação atual do jogador. O que ele não tem
-- (em guarda, arrancada, esquiva, nado) continua com as de cima. false = volta ao pacote anterior. Os movimentos novos (deslizar, parede...) estão em Modules > MovimentoV2
Config.MovimentoV2 = true
if Config.MovimentoV2 then
	for state, name in pairs({
		Idle = "V2Parado", IdleAjusta = "V2Parado", IdlePeso = "V2Parado", Walk = "V2Anda", Jog = "V2Trote", Run = "V2Corre", RunNinja = "V2Corre", Back = "V2Tras", SideR = "V2LadoD", SideL = "V2LadoE",
		WalkStop = "V2Para", RunStop = "V2ParaCorrida", Jump = "V2Pula", Rise = "V2Cai", Apex = "V2Cai", Fall = "V2Cai", FallFast = "V2CaiCorrendo", LandSoft = "V2Pousa", LandSoftB = "V2Pousa",
		LandRoll = "V2PousaCorrendo", LandRollB = "V2PousaCorrendo", Climb = "V2Escala",
	}) do
		Config.Troca[state] = name
	end
end
-- JEITO DE ANDAR DE UM PERSONAGEM: as animações dele no lugar das de todos, só fora do Despertar. O Ichigo segura a Zangetsu (ZangetsuPack, do dono
-- do jogo): parado e em guarda, andando e correndo. `Saca` = toca quando a espada aparece na mão. Tire a linha do Umbral para voltar ao que era
Config.Estilos = {
	Umbral = { Idle = "ZangetsuParado", Walk = "ZangetsuAnda", Jog = "ZangetsuCorre", Run = "ZangetsuCorre", Saca = "ZangetsuSaca" },
} :: { [string]: { Idle: string, Walk: string, Jog: string, Run: string, Saca: string } }
Config.PassoTrote = 0.84 -- na velocidade normal o trote dá passos um pouco mais rápidos que o exato, para não parecer câmera lenta
Config.TroteComeca, Config.TroteCheio = 8, 13 -- studs/s: devagar é o andar do pacote; na velocidade normal (16), o trote dele

Config.Espelha = { "Jump", "Rise", "Apex", "Fall", "WalkStop", "Punch1", "Punch2", "Punch3", "Punch4", "SukunaCorte" } -- estes também têm a versão espelhada: o pulo não sai
-- sempre com a mesma perna, e uma sequência de socos começa pela esquerda e a outra pela direita
Config.EstiloBracos = 0.7 -- só na corrida do pacote: quanto os braços vão mais para trás nos personagens rápidos
Config.CorridaNinja = { Vendaval = true, ArcoVoltaico = true, Trovoada = true, Miragem = true, Corvos = true } :: { [string]: boolean } -- estes correm com os braços para trás

-- velocidade (studs/s)
Config.Parado = 1.2 -- abaixo disto está parado
Config.CorridaComeca, Config.CorridaCheia = 17.5, 24 -- entre as duas, a caminhada vai virando corrida. Até lá é o andar (ou o trote)
Config.EstadoCorrida = 20 -- a partir daqui o estado se chama "Run"
Config.CicloMin, Config.CicloMax = 0.55, 2.7 -- voltas da passada por segundo (uma volta = dois passos)
Config.CicloCaminhada, Config.CicloCorrida = 1, 1 -- multiplica a velocidade da passada (1 = o pé não escorrega)

-- tamanho dos movimentos (1 = como foi desenhado)
Config.Bracos, Config.Pernas, Config.Inclinacao, Config.Lateral = 1, 1, 1, 1

-- corpo que responde
Config.CurvaMax = 15 -- graus que o corpo deita na curva
Config.Curva = 0.19 -- graus por (giro em rad/s x velocidade)
Config.ArrancoMax, Config.Arranco = 9, 0.09 -- inclinação extra ao acelerar ou frear
Config.CabecaNaCurva = 16 -- a cabeça olha para onde vai virar
Config.Respiracao, Config.RespiracaoTempo = 1.1, 2.6 -- graus e segundos
Config.SuaveDirecao = 11 -- quanto maior, mais rápido troca de direção
Config.FolgaDirecao = 0.16 -- ignora desvios pequenos, para a diagonal não tremer

-- ar e pouso (velocidade vertical, studs/s)
Config.Subindo, Config.Caindo, Config.CaindoRapido = 16, -14, -72
Config.PousoLeve, Config.PousoForte = 20, 78
Config.PousoCancela, Config.PousoForteCancela = 0.07, 0.34 -- segundos até andar cortar a recuperação
Config.RolaCorrendo = 5 -- caiu de alto a mais que isto (studs/s): rola em vez de apoiar as mãos
Config.Mergulho = -18 -- caindo na água mais rápido que isto, entra de mergulho
Config.FolgaChao = 0.1 -- degrau ou lombada: só vira "no ar" depois disto

Config.Combate = 5 -- segundos em guarda depois do último golpe
Config.Variacao = { 9, 17 } -- de quantos em quantos segundos o parado faz um gesto

-- segundos para entrar em cada estado
Config.Transicao = {
	Idle = 0.22, CombatIdle = 0.18, IdleAjusta = 0.2, IdlePeso = 0.25, Move = 0.15, RunStart = 0.07, RunStop = 0.08,
	WalkStop = 0.1, WalkStopB = 0.1, JumpB = 0.045, RiseB = 0.12, ApexB = 0.16, FallB = 0.18,
	Jump = 0.045, Rise = 0.12, Apex = 0.16, Fall = 0.18, FallFast = 0.2, LandSoft = 0.05, LandHard = 0.09,
	LandSoftB = 0.05, LandRoll = 0.05, LandRollB = 0.05,
	Swim = 0.2, SwimIdle = 0.25, Dive = 0.1, Climb = 0.14, Sit = 0.15, Ride = 0.18,
} :: { [string]: number }

-- quem manda quando duas animações pedem o corpo ao mesmo tempo (maior ganha; empate = a mais nova)
Config.Prioridade = { Dano = 2, Bloqueio = 3, Ataque = 4, Esquiva = 5, Habilidade = 5, Atordoado = 6, Morte = 9 }

Config.Efeitos = true -- poeira na curva fechada e no pouso forte dos outros jogadores
Config.Longe, Config.MuitoLonge = 160, 420 -- studs: anima em um a cada três quadros; depois disto, não anima

return Config
