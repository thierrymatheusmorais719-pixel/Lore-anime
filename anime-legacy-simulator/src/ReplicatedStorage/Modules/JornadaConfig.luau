--!strict
-- JornadaConfig (ModuleScript) — ReplicatedStorage > Modules > JornadaConfig
-- Presente diário, desafios do dia, conquistas e títulos. Só números e textos: quem conta, confere e paga é o JornadaService.
-- Títulos são só enfeite: nenhum deles aumenta dano, vida ou ganho.

local JornadaConfig = {}

export type Challenge = { Id: string, Name: string, Key: string, Goal: number, Yen: number }
export type Feat = { Id: string, Name: string, Text: string, Key: string, Goal: number, Yen: number, Title: string? }

JornadaConfig.Key = Enum.KeyCode.O
JornadaConfig.DaySeconds = 86400 -- o dia vira à meia-noite UTC, no relógio do servidor
JornadaConfig.PerLevel = 0.05 -- cada nível soma 5% aos Ienes dos prêmios
JornadaConfig.TitleDistance = 70 -- studs: até onde dá para ler o título dos outros

-- sete dias seguidos; depois do sétimo volta ao primeiro. Faltar um dia recomeça a contagem
JornadaConfig.Gifts = { 150, 200, 260, 340, 440, 560, 900 }

-- o que o servidor conta. Kills, Bosses, Quests, Skills, Aerials, Finishers somam; Combo guarda o maior
JornadaConfig.Records = {
	{ Key = "Kills", Name = "Inimigos derrotados" },
	{ Key = "Bosses", Name = "Chefes derrotados" },
	{ Key = "Combo", Name = "Maior combo" },
	{ Key = "Quests", Name = "Missões completas" },
	{ Key = "Aerials", Name = "Quedas certeiras" },
	{ Key = "Finishers", Name = "Finalizações" },
	{ Key = "Skills", Name = "Golpes de poder acertados" },
	{ Key = "Minutes", Name = "Minutos jogados" },
}
JornadaConfig.Best = { Combo = true } -- estes guardam o maior valor, não a soma

-- três destes são sorteados por dia, iguais para todos
JornadaConfig.PerDay = 3
JornadaConfig.Challenges = {
	{ Id = "Limpeza", Name = "Derrote 25 inimigos", Key = "Kills", Goal = 25, Yen = 220 },
	{ Id = "Patrulha", Name = "Derrote 60 inimigos", Key = "Kills", Goal = 60, Yen = 460 },
	{ Id = "Cacada", Name = "Derrote 2 chefes", Key = "Bosses", Goal = 2, Yen = 420 },
	{ Id = "Palavra", Name = "Complete 2 missões", Key = "Quests", Goal = 2, Yen = 320 },
	{ Id = "Ritmo", Name = "Faça um combo de 40", Key = "Combo", Goal = 40, Yen = 260 },
	{ Id = "Queda", Name = "Acerte 12 quedas do alto", Key = "Aerials", Goal = 12, Yen = 260 },
	{ Id = "Ultimo", Name = "Faça 8 finalizações", Key = "Finishers", Goal = 8, Yen = 280 },
	{ Id = "Tecnica", Name = "Acerte 50 golpes de poder", Key = "Skills", Goal = 50, Yen = 300 },
} :: { Challenge }

-- Level, Rebirths, Powers e Islands vêm direto dos dados do jogador
JornadaConfig.Feats = {
	{ Id = "Kills1", Name = "Primeira centena", Text = "Derrote 100 inimigos", Key = "Kills", Goal = 100, Yen = 400, Title = "Andarilho" },
	{ Id = "Kills2", Name = "Mil batalhas", Text = "Derrote 1 000 inimigos", Key = "Kills", Goal = 1000, Yen = 2500, Title = "Veterano" },
	{ Id = "Kills3", Name = "Sem descanso", Text = "Derrote 10 000 inimigos", Key = "Kills", Goal = 10000, Yen = 15000, Title = "Tempestade Viva" },
	{ Id = "Boss1", Name = "Trono vazio", Text = "Derrote um chefe", Key = "Bosses", Goal = 1, Yen = 500 },
	{ Id = "Boss2", Name = "Quebra-tronos", Text = "Derrote 25 chefes", Key = "Bosses", Goal = 25, Yen = 6000, Title = "Quebra-Tronos" },
	{ Id = "Combo1", Name = "Mãos rápidas", Text = "Faça um combo de 50", Key = "Combo", Goal = 50, Yen = 600 },
	{ Id = "Combo2", Name = "Sem respirar", Text = "Faça um combo de 200", Key = "Combo", Goal = 200, Yen = 4000, Title = "Punho Incessante" },
	{ Id = "Quest1", Name = "Palavra cumprida", Text = "Complete 10 missões", Key = "Quests", Goal = 10, Yen = 1200, Title = "Mensageiro" },
	{ Id = "Quest2", Name = "Nome conhecido", Text = "Complete 100 missões", Key = "Quests", Goal = 100, Yen = 9000, Title = "Herói das Ilhas" },
	{ Id = "Aereo1", Name = "Senhor da queda", Text = "Acerte 100 quedas do alto", Key = "Aerials", Goal = 100, Yen = 2000, Title = "Estrela Cadente" },
	{ Id = "Final1", Name = "Último golpe", Text = "Faça 50 finalizações", Key = "Finishers", Goal = 50, Yen = 2000, Title = "Ponto Final" },
	{ Id = "Skill1", Name = "Energia afiada", Text = "Acerte 1 000 golpes de poder", Key = "Skills", Goal = 1000, Yen = 3000, Title = "Mestre das Artes" },
	{ Id = "Nivel1", Name = "Aprendiz", Text = "Chegue ao nível 10", Key = "Level", Goal = 10, Yen = 800 },
	{ Id = "Nivel2", Name = "Mestre", Text = "Chegue ao nível 50", Key = "Level", Goal = 50, Yen = 8000, Title = "Mestre" },
	{ Id = "Rebirth1", Name = "De novo", Text = "Faça um Rebirth", Key = "Rebirths", Goal = 1, Yen = 1000, Title = "Renascido" },
	{ Id = "Poder1", Name = "Coleção", Text = "Tenha 5 poderes", Key = "Powers", Goal = 5, Yen = 2500, Title = "Colecionador" },
	{ Id = "Ilha1", Name = "Horizonte", Text = "Libere 3 ilhas", Key = "Islands", Goal = 3, Yen = 1500, Title = "Navegante" },
} :: { Feat }

function JornadaConfig.feat(id: any): Feat?
	for _, f in ipairs(JornadaConfig.Feats) do
		if f.Id == id then
			return f
		end
	end
	return nil
end

-- o dia de hoje (número inteiro que sobe um por dia)
function JornadaConfig.day(now: number): number
	return math.floor(now / JornadaConfig.DaySeconds)
end

-- os desafios de um dia: sempre os mesmos para o mesmo dia, sem repetir o que contam
function JornadaConfig.today(day: number): { Challenge }
	local rng = Random.new(day * 7919) -- dias vizinhos com sorteios bem diferentes
	local pool, out, used = table.clone(JornadaConfig.Challenges), {}, {}
	while #out < JornadaConfig.PerDay and #pool > 0 do
		local c = table.remove(pool, rng:NextInteger(1, #pool)) :: Challenge
		if not used[c.Key] then
			used[c.Key] = true
			table.insert(out, c)
		end
	end
	return out
end

-- posição do presente (1 a 7) depois de `streak` dias já recebidos
function JornadaConfig.giftOf(streak: number): number
	return streak % #JornadaConfig.Gifts + 1
end

function JornadaConfig.yen(base: number, level: number): number
	return math.floor(base * (1 + (level - 1) * JornadaConfig.PerLevel))
end

return JornadaConfig
