--!strict
-- LevelConfig (ModuleScript) — ReplicatedStorage > Modules > LevelConfig
-- Nível do jogador, XP e pontos de atributo. O nível NÃO zera no Rebirth. Só números: quem dá XP e guarda os pontos é o servidor.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local LevelConfig = {}

LevelConfig.MaxLevel = 500
LevelConfig.PointsPerLevel = 3
LevelConfig.MaxPerStat = 400 -- pontos em um só atributo
LevelConfig.Key = Enum.KeyCode.K -- abre a Árvore de Habilidades
LevelConfig.DamagePerLevel = 0.01 -- cada nível dá +1% de dano, além dos atributos

export type Stat = { Id: string, Name: string, Icon: string, Color: Color3, Per: number, Text: string }
LevelConfig.Stats = {
	{ Id = "Forca", Name = "Força", Icon = "👊", Color = Color3.fromRGB(224, 78, 60), Per = 0.015, Text = "dano dos socos" },
	{ Id = "Espirito", Name = "Espírito", Icon = "🌀", Color = Color3.fromRGB(150, 96, 236), Per = 0.015, Text = "dano dos poderes" },
	{ Id = "Vitalidade", Name = "Vitalidade", Icon = "❤️", Color = Color3.fromRGB(70, 190, 110), Per = 5, Text = "de vida" },
	{ Id = "Folego", Name = "Fôlego", Icon = "💨", Color = Color3.fromRGB(70, 160, 235), Per = 3, Text = "de fôlego" },
} :: { Stat }

local byId: { [string]: Stat } = {}
for _, s in ipairs(LevelConfig.Stats) do
	byId[s.Id] = s
end
function LevelConfig.stat(id: any): Stat?
	return if type(id) == "string" then byId[id] else nil
end

-- XP para sair do nível `level`
function LevelConfig.need(level: number): number
	return math.floor(45 + 28 * level ^ 1.55)
end
-- XP por derrotar um inimigo: cresce com a vida dele, sem explodir
function LevelConfig.reward(config: GameConfig.EnemyConfig): number
	return math.floor(9 * config.MaxHealth ^ 0.3 * (if config.IsBoss then 3 else 1))
end
function LevelConfig.points(level: number): number
	return (level - 1) * LevelConfig.PointsPerLevel
end

-- ÁRVORE DE HABILIDADES: cada atributo é um galho. Chegando em `At` pontos no atributo a habilidade acende e soma `Bonus`
-- (na mesma unidade de Stat.Per: parte do dano, pontos de vida ou de fôlego), além do que cada ponto já dá
export type Node = { At: number, Name: string, Bonus: number }
LevelConfig.Tree = {
	Forca = { { At = 5, Name = "Punho Firme", Bonus = 0.05 }, { At = 20, Name = "Ossos de Ferro", Bonus = 0.1 }, { At = 50, Name = "Quebra-Pedra", Bonus = 0.15 }, { At = 120, Name = "Mão Pesada", Bonus = 0.25 }, { At = 250, Name = "Força do Titã", Bonus = 0.5 } },
	Espirito = { { At = 5, Name = "Foco", Bonus = 0.05 }, { At = 20, Name = "Fluxo Interior", Bonus = 0.1 }, { At = 50, Name = "Mente Aberta", Bonus = 0.15 }, { At = 120, Name = "Maré de Ki", Bonus = 0.25 }, { At = 250, Name = "Alma Infinita", Bonus = 0.5 } },
	Vitalidade = { { At = 5, Name = "Pele Grossa", Bonus = 25 }, { At = 20, Name = "Sangue Quente", Bonus = 60 }, { At = 50, Name = "Coração Forte", Bonus = 120 }, { At = 120, Name = "Corpo de Aço", Bonus = 250 }, { At = 250, Name = "Imortal", Bonus = 600 } },
	Folego = { { At = 5, Name = "Pulmão Limpo", Bonus = 15 }, { At = 20, Name = "Passo Leve", Bonus = 35 }, { At = 50, Name = "Corredor", Bonus = 70 }, { At = 120, Name = "Vento nas Costas", Bonus = 140 }, { At = 250, Name = "Sem Descanso", Bonus = 300 } },
} :: { [string]: { Node } }
-- valor total de um atributo: os pontos mais as habilidades acesas. É a conta que o servidor usa
function LevelConfig.value(stat: Stat, amount: number): number
	local total = stat.Per * amount
	for _, node in ipairs(LevelConfig.Tree[stat.Id] or {}) do
		if amount >= node.At then
			total += node.Bonus
		end
	end
	return total
end
local function words(stat: Stat, value: number): string
	return if stat.Per < 1 then string.format("+%d%% %s", math.floor(value * 100 + 0.5), stat.Text) else string.format("+%d %s", value, stat.Text)
end
-- textos do bônus, para as janelas
function LevelConfig.bonus(stat: Stat, amount: number): string
	return words(stat, LevelConfig.value(stat, amount))
end
function LevelConfig.nodeText(stat: Stat, node: Node): string
	return words(stat, node.Bonus)
end

-- escolhas da janela Ajustes, guardadas com os dados. A primeira de cada lista é o padrão
LevelConfig.Options = {
	Graphics = { "Auto", "Baixo", "Medio", "Alto", "Ultra" },
	Music = { "Baixa", "Alta", "Muda" },
	Shake = { "Total", "Metade", "Zero" }, -- tremor da câmera e clarão de impacto
	Particles = { "Total", "Metade", "Poucas" }, -- quantidade de partículas, além da qualidade
	Effects = { "Alto", "Medio", "Baixo", "Mudo" }, -- volume dos golpes, da chuva e do mar
	Flash = { "Total", "Fracos", "Zero" }, -- clarões que cobrem a tela
	Scenes = { "Completa", "Simples" }, -- Simples = sem cenas de câmera nem zoom nos golpes
	HudSize = { "Normal", "Pequena", "Grande" },
	Mouse = { "Normal", "Baixa", "Alta" },
} :: { [string]: { string } }

return LevelConfig
