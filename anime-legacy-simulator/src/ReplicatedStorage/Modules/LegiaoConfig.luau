--!strict
-- LegiaoConfig (ModuleScript) — ReplicatedStorage > Modules > LegiaoConfig
-- Os guerreiros do poder Regente do Crepúsculo: tamanho, velocidade e golpes de cada um. O servidor (Legiao) usa os tempos para dar o
-- dano e o cliente (LegiaoCorpo) usa os MESMOS tempos para animar, então o golpe sempre bate na hora em que a arma chega.
-- FORMAS de golpe: Arc = leque à frente (Width em graus); Round = círculo de raio Width; Far = raio Width em volta do alvo, à distância

local LegiaoConfig = {}

export type Move = {
	Name: string,
	Hits: { number }, -- segundos em que cada acerto bate
	Time: number, -- duração do golpe inteiro
	Damage: number, -- dano do golpe normal do dono x este valor, em cada acerto
	Shape: "Arc" | "Round" | "Far",
	Range: number, -- distância em que o golpe começa a valer a pena (e alcance do Arc)
	Width: number,
	Push: number,
	Dash: number, -- studs que o guerreiro avança até o primeiro acerto
	Cooldown: number, -- 0 = faz parte da sequência normal
	Heavy: boolean, -- impacto grande: rachadura, tremor e quadro de impacto
}
export type Unit = { Name: string, Scale: number, Speed: number, Rest: number, Rise: number, Moves: { Move } }

local function move(name: string, hits: { number }, time: number, damage: number, shape: any, range: number, width: number, extra: { [string]: any }?): Move
	local m: any = { Name = name, Hits = hits, Time = time, Damage = damage, Shape = shape, Range = range, Width = width, Push = 3, Dash = 0, Cooldown = 0, Heavy = false }
	for k, v in pairs(extra or {} :: any) do
		m[k] = v
	end
	return m
end

-- Rest = descanso entre golpes; Rise = segundos da chegada (não luta nem anda antes disso)
LegiaoConfig.Units = {
	Sentinela = { Name = "Sentinela", Scale = 1.1, Speed = 27, Rest = 0.35, Rise = 1.1, Moves = {
		move("Corte da Tarde", { 0.36 }, 0.72, 2, "Arc", 8, 130),
		move("Volta do Ponteiro", { 0.34, 0.58 }, 0.95, 1.3, "Round", 7, 8),
		move("Estocada Longa", { 0.42 }, 0.9, 3.4, "Arc", 16, 60, { Dash = 12, Push = 6, Cooldown = 4 }),
	} },
	Punho = { Name = "Punho", Scale = 1.3, Speed = 23, Rest = 0.3, Rise = 1.1, Moves = {
		move("Gancho de Ferro", { 0.32 }, 0.68, 2.2, "Arc", 6.5, 120),
		move("Sino de Baixo", { 0.34 }, 0.74, 2.6, "Arc", 6.5, 110, { Push = 7 }),
		move("Badalada", { 0.6 }, 1.15, 4.2, "Round", 9, 13, { Push = 12, Cooldown = 6, Heavy = true }),
	} },
	Baluarte = { Name = "Baluarte", Scale = 1.25, Speed = 21, Rest = 0.45, Rise = 1.3, Moves = {
		move("Lança do Horizonte", { 0.42 }, 0.85, 2.8, "Arc", 11, 60),
		move("Batida de Escudo", { 0.36 }, 0.8, 2, "Arc", 7, 140, { Push = 12 }),
		move("Carga do Meio-Dia", { 0.5 }, 1.1, 4.4, "Arc", 22, 80, { Dash = 17, Push = 14, Cooldown = 6, Heavy = true }),
	} },
	Augure = { Name = "Áugure", Scale = 1.22, Speed = 22, Rest = 0.6, Rise = 1.3, Moves = {
		move("Fagulha", { 0.5 }, 0.95, 2.6, "Far", 34, 5),
		move("Haste em Giro", { 0.34, 0.6 }, 1, 1.5, "Round", 7, 9),
		move("Coluna de Luz", { 0.8 }, 1.4, 5, "Far", 40, 9, { Push = 5, Cooldown = 7, Heavy = true }),
	} },
	Vesper = { Name = "Vésper", Scale = 1.42, Speed = 30, Rest = 0.22, Rise = 3.6, Moves = {
		move("Primeira Hora", { 0.4 }, 0.72, 4, "Arc", 11, 140, { Push = 4 }),
		move("Segunda Hora", { 0.36 }, 0.7, 4, "Arc", 11, 140, { Push = 4 }),
		move("Terceira Hora", { 0.52 }, 1.05, 6.5, "Arc", 12, 90, { Push = 9, Heavy = true }),
		move("Zênite", { 0.78 }, 1.35, 9, "Round", 30, 14, { Dash = 26, Push = 16, Cooldown = 7, Heavy = true }),
		move("Ocaso", { 0.5, 0.8, 1.45 }, 2.1, 6, "Round", 12, 15, { Push = 10, Cooldown = 14, Heavy = true }), -- finalização: só em quem está quase caindo
	} },
} :: { [string]: Unit }
LegiaoConfig.Finisher = 5 -- número do golpe de finalização do Vésper
LegiaoConfig.FinisherHealth = 0.3 -- usado em inimigos com menos desta parte da vida

LegiaoConfig.Squad = { "Sentinela", "Baluarte", "Punho", "Augure" } -- tecla X
LegiaoConfig.Court = { "Sentinela", "Baluarte", "Punho", "Augure", "Sentinela", "Punho", "Vesper" } -- Soberania
LegiaoConfig.MaxPerPlayer = 7
LegiaoConfig.MaxInServer = 42 -- acima disso ninguém chama mais guerreiros até alguns partirem
LegiaoConfig.Sight = 62 -- distância do dono em que eles procuram inimigos
LegiaoConfig.Leash = 80 -- mais longe que isso, voltam para perto do dono pela sombra
LegiaoConfig.LeaveTime = 1.2 -- segundos da partida
LegiaoConfig.DiveTime = 0.4 -- mergulhar na sombra e sair em outro lugar

-- "Partir" = todos se desfazem quando a Soberania acaba; "Ficar" = continuam até o próprio tempo acabar
LegiaoConfig.AfterReign = "Partir"
LegiaoConfig.StayTime = 12 -- no modo "Ficar", segundos a mais em campo
LegiaoConfig.Arena = { Time = 10, Pillars = 12 } -- quanto dura o mostrador no chão e quantos pilares ele tem
LegiaoConfig.ReignDamage = 1.25 -- dano do dono durante a Soberania

LegiaoConfig.Folder = "Legiao" -- pasta em Workspace: uma peça invisível por guerreiro, movida pelo servidor

return LegiaoConfig
