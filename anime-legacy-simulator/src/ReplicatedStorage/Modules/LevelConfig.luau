--!strict
-- LevelConfig (ModuleScript) — ReplicatedStorage > Modules > LevelConfig
-- Nível do jogador, XP e pontos de atributo. O nível NÃO zera no Rebirth. Só números: quem dá XP e guarda os pontos é o servidor.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local LevelConfig = {}

LevelConfig.MaxLevel = 500
LevelConfig.PointsPerLevel = 3
LevelConfig.MaxPerStat = 400 -- pontos em um só atributo
LevelConfig.Key = Enum.KeyCode.K -- abre a janela Atributos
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
-- texto do bônus, para a janela
function LevelConfig.bonus(stat: Stat, amount: number): string
	return if stat.Per < 1 then string.format("+%d%% %s", math.floor(stat.Per * amount * 100 + 0.5), stat.Text) else string.format("+%d %s", stat.Per * amount, stat.Text)
end

-- escolhas da janela Gráficos, guardadas com os dados. A primeira de cada lista é o padrão
LevelConfig.Options = {
	Graphics = { "Auto", "Baixo", "Medio", "Alto" },
	Music = { "Baixa", "Alta", "Muda" },
	Shake = { "Total", "Metade", "Zero" }, -- tremor da câmera e clarão de impacto
} :: { [string]: { string } }

return LevelConfig
