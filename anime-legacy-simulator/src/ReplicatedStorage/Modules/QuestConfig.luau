--!strict
-- QuestConfig (ModuleScript) — ReplicatedStorage > Modules > QuestConfig
-- Quem dá missão em cada ilha e o que pede. Para criar uma missão, copie uma linha de Quests; para criar um NPC, copie um
-- bloco de Npcs. O prêmio é calculado pelo inimigo: (Ienes e Ki dele) x quantidade x Bonus.
-- Os itens de roupa são os mesmos do GameConfig.EnemySkins (já conferidos no catálogo do Roblox), combinados de outro jeito.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

local QuestConfig = {}

export type Quest = { Id: string, Name: string, Enemy: string, Count: number }
export type Npc = {
	Id: string,
	Name: string,
	Role: string,
	Place: string, -- ilha (GameConfig.Islands ou SeaConfig.Isles) ou mapa (MapConfig)
	Talk: string,
	Quests: { Quest },
	Skin: GameConfig.EnemySkin,
}

QuestConfig.Distance = 16 -- studs: até onde dá para conversar
QuestConfig.Bonus = 1.5 -- prêmio da missão em relação a só derrotar os inimigos
QuestConfig.FirstTime = 2 -- na primeira vez que completa uma missão, o prêmio é multiplicado por isto
QuestConfig.Cooldown = 0.4 -- segundos entre pedidos aceitos
QuestConfig.Key = Enum.KeyCode.T

local rgb = Color3.fromRGB
local HERO, KNIGHT, NINJA, PIRATE = 616111295, 657595757, 656117400, 750781874 -- animações paradas oficiais do Roblox
local WALK = 616122287
local SMIRK, BLUE_FACE, SERIOUS = 96296240695607, 118500795911769, 96378158776724
local BROWN_HAIR, BLACK_HAIR, WHITE_HAIR, SPIKY = 8035045018, 11203098913, 16070013526, 14282300628

local function look(skin: Color3, idle: number, items: { [string]: number }): GameConfig.EnemySkin
	return { SkinColor = skin, IdleAnimation = idle, WalkAnimation = WALK, Items = items }
end

QuestConfig.Npcs = {
	{ Id = "Tomo", Name = "Tomo", Role = "Vigia da Vila", Place = "Vila", Talk = "Os bandidos não deixam ninguém dormir! Me ajuda a pôr ordem na Vila?",
		Quests = { { Id = "Vila1", Name = "Limpeza na Vila", Enemy = "Bandido", Count = 5 }, { Id = "Vila2", Name = "Fim do bando", Enemy = "Bandido", Count = 15 } },
		Skin = look(rgb(234, 184, 146), HERO, { Head = SMIRK, Shirt = 5981949759, Pants = 1993185865, Hair = SPIKY }) },
	{ Id = "Kaede", Name = "Kaede", Role = "Sentinela da Floresta", Place = "Floresta", Talk = "Silêncio... os ninjas renegados ouvem tudo. Preciso de alguém rápido.",
		Quests = { { Id = "Floresta1", Name = "Sombras na mata", Enemy = "NinjaRenegado", Count = 6 }, { Id = "Floresta2", Name = "Caçada noturna", Enemy = "NinjaRenegado", Count = 15 } },
		Skin = look(rgb(255, 221, 190), NINJA, { Head = BLUE_FACE, Shirt = 5981949759, Pants = 5839114155, Hair = BROWN_HAIR, Back = 10076288934 }) },
	{ Id = "Ren", Name = "Ren", Role = "Guarda do Templo", Place = "Templo", Talk = "Os capitães espirituais perderam o caminho. Só a força os faz descansar.",
		Quests = { { Id = "Templo1", Name = "Espíritos inquietos", Enemy = "CapitaoEspiritual", Count = 5 }, { Id = "Templo2", Name = "Descanso eterno", Enemy = "CapitaoEspiritual", Count = 12 } },
		Skin = look(rgb(224, 172, 136), KNIGHT, { Head = SERIOUS, Shirt = 101613121151124, Pants = 97080270281766, Hair = BLACK_HAIR }) },
	{ Id = "Akio", Name = "Akio", Role = "General sem trono", Place = "Palacio", Talk = "O Imperador traiu o seu povo. Derrube-o e o palácio será livre.",
		Quests = { { Id = "Palacio1", Name = "A queda do Imperador", Enemy = "BossImperador", Count = 1 }, { Id = "Palacio2", Name = "Que não volte mais", Enemy = "BossImperador", Count = 3 } },
		Skin = look(rgb(204, 142, 105), HERO, { Head = SERIOUS, Shirt = 12124747023, Pants = 12124768105, Hair = WHITE_HAIR }) },
	{ Id = "Bento", Name = "Bento", Role = "Capitão sem navio", Place = "Naufragio", Talk = "Aqueles piratas afundaram o meu navio! Quero o troco.",
		Quests = { { Id = "Naufragio1", Name = "Troco do capitão", Enemy = "Pirata", Count = 6 }, { Id = "Naufragio2", Name = "Praia limpa", Enemy = "Pirata", Count = 15 } },
		Skin = look(rgb(196, 136, 100), PIRATE, { Head = SMIRK, Shirt = 7430050158, Pants = 7430053304, Hair = BLACK_HAIR, Hat = 1098283 }) },
	{ Id = "Jaci", Name = "Jaci", Role = "Guardiã do Bosque", Place = "Bosque", Talk = "As feras estão bravas e os caçadores só pioram tudo. Você tem coragem de entrar na mata?",
		Quests = { { Id = "Bosque1", Name = "A alcateia", Enemy = "LoboSelvagem", Count = 6 }, { Id = "Bosque2", Name = "Fora, caçadores", Enemy = "Cacador", Count = 10 }, { Id = "Bosque3", Name = "O dono da floresta", Enemy = "BossUrso", Count = 1 } },
		Skin = look(rgb(178, 120, 84), NINJA, { Head = SMIRK, Shirt = 1388992532, Pants = 1993185865, Hair = BLACK_HAIR, Back = 10076288934 }) },
	{ Id = "Iara", Name = "Iara", Role = "Voz da Selva", Place = "Selva", Talk = "Os guardiões enlouqueceram e atacam até os animais. Acalme-os.",
		Quests = { { Id = "Selva1", Name = "Guardiões em fúria", Enemy = "GuardiaoSelva", Count = 6 }, { Id = "Selva2", Name = "Paz nas ruínas", Enemy = "GuardiaoSelva", Count = 15 } },
		Skin = look(rgb(178, 120, 84), NINJA, { Head = BLUE_FACE, Shirt = 1388992532, Pants = 8473029970, Hair = SPIKY, FaceAccessory = 129677237844140 }) },
	{ Id = "Brutus", Name = "Brutus", Role = "Mestre da Arena", Place = "Arena", Talk = "A multidão quer espetáculo! Entre na areia e mostre do que é feito.",
		Quests = { { Id = "Arena1", Name = "Primeira luta", Enemy = "Gladiador", Count = 5 }, { Id = "Arena2", Name = "Campeão da areia", Enemy = "Gladiador", Count = 15 } },
		Skin = look(rgb(160, 104, 74), KNIGHT, { Head = SERIOUS, Shirt = 1993190167, Pants = 5840831803, Hair = SPIKY, Front = 135093713581151 }) },
	{ Id = "Zafir", Name = "Zafir", Role = "Guia das Dunas", Place = "Dunas", Talk = "As caravanas não passam mais. Os saqueadores tomaram a rota.",
		Quests = { { Id = "Dunas1", Name = "Rota segura", Enemy = "Saqueador", Count = 6 }, { Id = "Dunas2", Name = "Tempestade de areia", Enemy = "Saqueador", Count = 15 } },
		Skin = look(rgb(190, 130, 105), HERO, { Head = SMIRK, Shirt = 127795334197205, Pants = 2784440540, Hat = 134830859388638 }) },
	{ Id = "Hanae", Name = "Hanae", Role = "Guardiã das Mil Folhas", Place = "Folhas", Talk = "Os rostos do paredão protegem a aldeia. Mas a raposa acordou na clareira sagrada...",
		Quests = { { Id = "Folhas1", Name = "Ninjas sem aldeia", Enemy = "NinjaErrante", Count = 8 }, { Id = "Folhas2", Name = "As nove chamas", Enemy = "BossRaposa", Count = 1 } },
		Skin = look(rgb(244, 208, 178), NINJA, { Head = BLUE_FACE, Shirt = 12124747023, Pants = 12124768105, Hair = BROWN_HAIR }) },
	{ Id = "Freya", Name = "Freya", Role = "Caçadora do Pico", Place = "Pico", Talk = "O frio não me assusta. Já os guerreiros glaciais... esses eu quero longe.",
		Quests = { { Id = "Pico1", Name = "Gelo quebrado", Enemy = "GuerreiroGlacial", Count = 6 }, { Id = "Pico2", Name = "Avalanche", Enemy = "GuerreiroGlacial", Count = 15 } },
		Skin = look(rgb(236, 206, 190), KNIGHT, { Head = BLUE_FACE, Shirt = 17606802466, Pants = 5840831803, Hair = BROWN_HAIR }) },
	{ Id = "Marlon", Name = "Marlon", Role = "Desertor da Maré", Place = "Forte", Talk = "Eu servia aqui, até ver o que o Almirante faz. Vamos acabar com isso.",
		Quests = { { Id = "Forte1", Name = "Motim", Enemy = "SoldadoMare", Count = 8 }, { Id = "Forte2", Name = "Contra o Almirante", Enemy = "BossAlmirante", Count = 1 } },
		Skin = look(rgb(224, 172, 136), HERO, { Head = SERIOUS, Shirt = 7430050158, Pants = 97080270281766, Hair = BROWN_HAIR, Hat = 117669487853458 }) },
	{ Id = "Celeste", Name = "Celeste", Role = "Cuida dos Jardins", Place = "Jardins", Talk = "As sentinelas esqueceram para quem estes jardins foram feitos.",
		Quests = { { Id = "Jardins1", Name = "Jardim fechado", Enemy = "SentinelaCeleste", Count = 6 }, { Id = "Jardins2", Name = "O céu é de todos", Enemy = "SentinelaCeleste", Count = 15 } },
		Skin = look(rgb(255, 226, 200), HERO, { Head = BLUE_FACE, Shirt = 101613121151124, Pants = 97080270281766, Hair = WHITE_HAIR }) },
	{ Id = "Vulcan", Name = "Vulcan", Role = "Mestre da forja", Place = "Caldeira", Talk = "Os forjadores roubaram a minha lava! Traga o fogo de volta.",
		Quests = { { Id = "Caldeira1", Name = "Fogo roubado", Enemy = "ForjadorMagma", Count = 6 }, { Id = "Caldeira2", Name = "Coração do vulcão", Enemy = "ForjadorMagma", Count = 15 } },
		Skin = look(rgb(150, 84, 64), KNIGHT, { Head = SMIRK, Shirt = 1993190167, Pants = 8872131583, Hair = SPIKY }) },
	{ Id = "Lina", Name = "Capitã Lina", Role = "Caça aos monstros do mar", Place = "PortoAurora", Talk = "Quem tem barco e coragem? O mar anda cheio de dentes... e de tentáculos.",
		Quests = { { Id = "Mar1", Name = "Barbatanas à vista", Enemy = "Tubarao", Count = 3 }, { Id = "Mar2", Name = "O terror do abismo", Enemy = "BossKraken", Count = 1 } },
		Skin = look(rgb(204, 142, 105), PIRATE, { Head = SMIRK, Shirt = 7430050158, Pants = 7430053304, Hair = WHITE_HAIR, Hat = 16333714206 }) },
} :: { Npc }

local npcs: { [string]: Npc } = {}
local quests: { [string]: Quest } = {}
local owner: { [string]: Npc } = {}
for _, npc in ipairs(QuestConfig.Npcs) do
	npcs[npc.Id] = npc
	for _, quest in ipairs(npc.Quests) do
		assert(not quests[quest.Id], "missão repetida: " .. quest.Id)
		quests[quest.Id] = quest
		owner[quest.Id] = npc
	end
end

function QuestConfig.npc(id: any): Npc?
	return npcs[id]
end
function QuestConfig.get(id: any): Quest?
	return quests[id]
end
function QuestConfig.ownerOf(questId: any): Npc?
	return owner[questId]
end

-- prêmio em Ienes e Ki, antes do multiplicador de Rebirth
function QuestConfig.reward(quest: Quest, first: boolean): (number, number)
	local enemy = GameConfig.getEnemy(quest.Enemy)
	if not enemy then
		return 0, 0
	end
	local k = quest.Count * QuestConfig.Bonus * (if first then QuestConfig.FirstTime else 1)
	return math.floor(enemy.YenReward * k), math.floor(enemy.KiReward * k)
end

return QuestConfig
