--!strict
-- QuestConfig (ModuleScript) — ReplicatedStorage > Modules > QuestConfig
-- Quem dá missão em cada ilha e o que pede. Para criar uma missão, copie uma linha de Quests; para criar um NPC, copie um
-- bloco de Npcs. O prêmio é calculado pelo inimigo: (Ienes e Ki dele) x quantidade x Bonus.
-- Todos usam o corpo R15 normal do Roblox; o que muda é rosto (cabeça animada da loja), cabelo, roupa, altura, largura e o
-- jeito de ficar parado (pacotes de animação oficiais do Roblox). Números conferidos no catálogo: nome, tipo e criador.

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
QuestConfig.Greet = 22 -- studs: até onde o personagem cumprimenta quem chega
QuestConfig.Bonus = 1.5 -- prêmio da missão em relação a só derrotar os inimigos
QuestConfig.FirstTime = 2 -- na primeira vez que completa uma missão, o prêmio é multiplicado por isto
QuestConfig.Cooldown = 0.4 -- segundos entre pedidos aceitos
QuestConfig.Key = Enum.KeyCode.T

local rgb = Color3.fromRGB
local WALK = 616122287
-- jeitos de ficar parado: { respirando, olhando em volta }, dos pacotes oficiais do Roblox
local STYLES = {
	Cartoon = { 742637544, 742638445 },
	Ninja = { 656117400, 656118341 },
	Knight = { 657595757, 657568135 },
	Elder = { 845397899, 845400520 },
	Pirate = { 750781874, 750782770 },
	Toy = { 782841498, 782845736 },
	Mage = { 707742142, 707855907 },
	Hero = { 616111295, 616113536 },
	Classic = { 507766388, 507766666 },
	Bubbly = { 910004836, 910009958 },
	Werewolf = { 1083195517, 1083214717 },
	Robot = { 616088211, 616089559 },
	Stylish = { 616136790, 616138447 },
	Astronaut = { 891621366, 891633237 },
	Vampire = { 1083445855, 1083450166 },
	Cowboy = { 1014390418, 1014398616 },
	Oldschool = { 10921230744, 10921232093 },
}
local WAVE, POINT, CHEER, LAUGH = 507770239, 507770453, 507770677, 507770818 -- gestos oficiais do R15

local function look(skin: Color3, style: string, greet: number, height: number, width: number, items: { [string]: number }): GameConfig.EnemySkin
	local moves = STYLES[style]
	return { SkinColor = skin, IdleAnimation = moves[1], LookAnimation = moves[2], Greet = greet, WalkAnimation = WALK, Build = { Height = height, Width = width }, Items = items }
end

QuestConfig.Npcs = {
	{ Id = "Tomo", Name = "Tomo", Role = "Vigia da Vila", Place = "Vila", Talk = "Os bandidos não deixam ninguém dormir! Me ajuda a pôr ordem na Vila?",
		Quests = { { Id = "Vila1", Name = "Limpeza na Vila", Enemy = "Bandido", Count = 5 }, { Id = "Vila2", Name = "Fim do bando", Enemy = "Bandido", Count = 15 } },
		Skin = look(rgb(234, 184, 146), "Cartoon", WAVE, 0.94, 0.94, { Head = 134363087328689, Shirt = 144076436, Pants = 9212086304, Hair = 14282300628 }) },
	{ Id = "Kaede", Name = "Kaede", Role = "Sentinela da Floresta", Place = "Floresta", Talk = "Silêncio... os ninjas renegados ouvem tudo. Preciso de alguém rápido.",
		Quests = { { Id = "Floresta1", Name = "Sombras na mata", Enemy = "NinjaRenegado", Count = 6 }, { Id = "Floresta2", Name = "Caçada noturna", Enemy = "NinjaRenegado", Count = 15 } },
		Skin = look(rgb(255, 221, 190), "Ninja", POINT, 0.98, 0.9, { Head = 79558248950908, Shirt = 5981949759, Pants = 5839114155, Hair = 1708329071, Neck = 753986964, Back = 10076288934 }) },
	{ Id = "Ren", Name = "Ren", Role = "Guarda do Templo", Place = "Templo", Talk = "Os capitães espirituais perderam o caminho. Só a força os faz descansar.",
		Quests = { { Id = "Templo1", Name = "Espíritos inquietos", Enemy = "CapitaoEspiritual", Count = 5 }, { Id = "Templo2", Name = "Descanso eterno", Enemy = "CapitaoEspiritual", Count = 12 } },
		Skin = look(rgb(224, 172, 136), "Knight", WAVE, 1.05, 0.98, { Head = 96378158776724, Shirt = 12064902109, Pants = 8473029970, Hair = 343584973 }) },
	{ Id = "Akio", Name = "Akio", Role = "General sem trono", Place = "Palacio", Talk = "O Imperador traiu o seu povo. Derrube-o e o palácio será livre.",
		Quests = { { Id = "Palacio1", Name = "A queda do Imperador", Enemy = "BossImperador", Count = 1 }, { Id = "Palacio2", Name = "Que não volte mais", Enemy = "BossImperador", Count = 3 } },
		Skin = look(rgb(204, 142, 105), "Elder", POINT, 1.02, 1.06, { Head = 10725826963, Shirt = 12124747023, Pants = 12124768105, Hat = 8569514, FaceAccessory = 461493477 }) },
	{ Id = "Bento", Name = "Bento", Role = "Capitão sem navio", Place = "Naufragio", Talk = "Aqueles piratas afundaram o meu navio! Quero o troco.",
		Quests = { { Id = "Naufragio1", Name = "Troco do capitão", Enemy = "Pirata", Count = 6 }, { Id = "Naufragio2", Name = "Praia limpa", Enemy = "Pirata", Count = 15 } },
		Skin = look(rgb(196, 136, 100), "Pirate", LAUGH, 0.98, 1.12, { Head = 76789154080127, Shirt = 7430050158, Pants = 7430053304, Hat = 271015438, FaceAccessory = 158066137 }) },
	{ Id = "Jaci", Name = "Jaci", Role = "Guardiã do Bosque", Place = "Bosque", Talk = "As feras estão bravas e os caçadores só pioram tudo. Você tem coragem de entrar na mata?",
		Quests = { { Id = "Bosque1", Name = "A alcateia", Enemy = "LoboSelvagem", Count = 6 }, { Id = "Bosque2", Name = "Fora, caçadores", Enemy = "Cacador", Count = 10 }, { Id = "Bosque3", Name = "O dono da floresta", Enemy = "BossUrso", Count = 1 } },
		Skin = look(rgb(178, 120, 84), "Toy", WAVE, 0.95, 0.9, { Head = 109362407533230, Shirt = 1388992532, Pants = 1993185865, Hair = 7193454569, Back = 2042023834 }) },
	{ Id = "Iara", Name = "Iara", Role = "Voz da Selva", Place = "Selva", Talk = "Os guardiões enlouqueceram e atacam até os animais. Acalme-os.",
		Quests = { { Id = "Selva1", Name = "Guardiões em fúria", Enemy = "GuardiaoSelva", Count = 6 }, { Id = "Selva2", Name = "Paz nas ruínas", Enemy = "GuardiaoSelva", Count = 15 } },
		Skin = look(rgb(160, 104, 74), "Mage", WAVE, 1, 0.9, { Head = 14506610025, Shirt = 127795334197205, Pants = 14797404049, Hair = 1772372988 }) },
	{ Id = "Brutus", Name = "Brutus", Role = "Mestre da Arena", Place = "Arena", Talk = "A multidão quer espetáculo! Entre na areia e mostre do que é feito.",
		Quests = { { Id = "Arena1", Name = "Primeira luta", Enemy = "Gladiador", Count = 5 }, { Id = "Arena2", Name = "Campeão da areia", Enemy = "Gladiador", Count = 15 } },
		Skin = look(rgb(160, 104, 74), "Hero", CHEER, 1.14, 1.24, { Head = 135192215216156, Pants = 5840831803, Hair = 11203098913, Front = 135093713581151 }) },
	{ Id = "Zafir", Name = "Zafir", Role = "Guia das Dunas", Place = "Dunas", Talk = "As caravanas não passam mais. Os saqueadores tomaram a rota.",
		Quests = { { Id = "Dunas1", Name = "Rota segura", Enemy = "Saqueador", Count = 6 }, { Id = "Dunas2", Name = "Tempestade de areia", Enemy = "Saqueador", Count = 15 } },
		Skin = look(rgb(190, 130, 105), "Vampire", WAVE, 1.06, 0.94, { Head = 94883722045785, Shirt = 1993190167, Pants = 99385804690073, Hat = 177433015 }) },
	{ Id = "Hanae", Name = "Hanae", Role = "Guardiã das Mil Folhas", Place = "Folhas", Talk = "Os rostos do paredão protegem a aldeia. Mas a raposa cresceu demais, deixou a clareira e fez uma toca no mar do leste...",
		Quests = { { Id = "Folhas1", Name = "Ninjas sem aldeia", Enemy = "NinjaErrante", Count = 8 }, { Id = "Folhas2", Name = "As nove chamas", Enemy = "BossRaposa", Count = 1 } },
		Skin = look(rgb(244, 208, 178), "Bubbly", WAVE, 0.92, 0.88, { Head = 14557487475, Shirt = 5185456787, Pants = 18234652534, Hair = 12314127 }) },
	{ Id = "Tomoji", Name = "Tomoji", Role = "Vigia da Toca", Place = "Toca", Talk = "Sente o chão tremer? São os passos dela. Se for entrar, fique longe das patas.",
		Quests = { { Id = "Toca1", Name = "Domar as nove chamas", Enemy = "BossRaposa", Count = 3 } },
		Skin = look(rgb(224, 172, 136), "Cowboy", POINT, 1.05, 1, { Head = 14884459025, Shirt = 5158277521, Pants = 5158280158, Hair = 11203098913 }) },
	{ Id = "Sayo", Name = "Sayo", Role = "Guia de Wano", Place = "Wano", Talk = "Bem-vindo a Wano! Os samurais errantes tomaram as pontes. Atravesse a caveira e siga até o castelo.",
		Quests = { { Id = "Wano1", Name = "Pontes livres", Enemy = "SamuraiErrante", Count = 8 }, { Id = "Wano2", Name = "Paz em Wano", Enemy = "SamuraiErrante", Count = 20 } },
		Skin = look(rgb(244, 208, 178), "Oldschool", WAVE, 0.95, 0.88, { Head = 123650325173624, Shirt = 6221301633, Pants = 6221302570, Hair = 16070013526 }) },
	{ Id = "Freya", Name = "Freya", Role = "Caçadora do Pico", Place = "Pico", Talk = "O frio não me assusta. Já os guerreiros glaciais... esses eu quero longe.",
		Quests = { { Id = "Pico1", Name = "Gelo quebrado", Enemy = "GuerreiroGlacial", Count = 6 }, { Id = "Pico2", Name = "Avalanche", Enemy = "GuerreiroGlacial", Count = 15 } },
		Skin = look(rgb(236, 206, 190), "Werewolf", CHEER, 1.08, 1, { Head = 15090607958, Shirt = 17606802466, Pants = 11839450508, Hair = 2222561889, Neck = 562257932 }) },
	{ Id = "Marlon", Name = "Marlon", Role = "Desertor da Maré", Place = "Forte", Talk = "Eu servia aqui, até ver o que o Almirante faz. Vamos acabar com isso.",
		Quests = { { Id = "Forte1", Name = "Motim", Enemy = "SoldadoMare", Count = 8 }, { Id = "Forte2", Name = "Contra o Almirante", Enemy = "BossAlmirante", Count = 1 } },
		Skin = look(rgb(224, 172, 136), "Robot", POINT, 1.03, 1, { Head = 123586073746520, Shirt = 15929285770, Pants = 17749843411, Hair = 62692030, Hat = 117669487853458 }) },
	{ Id = "Celeste", Name = "Celeste", Role = "Cuida dos Jardins", Place = "Jardins", Talk = "As sentinelas esqueceram para quem estes jardins foram feitos.",
		Quests = { { Id = "Jardins1", Name = "Jardim fechado", Enemy = "SentinelaCeleste", Count = 6 }, { Id = "Jardins2", Name = "O céu é de todos", Enemy = "SentinelaCeleste", Count = 15 } },
		Skin = look(rgb(255, 226, 200), "Stylish", WAVE, 0.97, 0.88, { Head = 15170581959, Shirt = 101613121151124, Pants = 97080270281766, Hair = 16070013526 }) },
	{ Id = "Vulcan", Name = "Vulcan", Role = "Mestre da forja", Place = "Caldeira", Talk = "Os forjadores roubaram a minha lava! Traga o fogo de volta.",
		Quests = { { Id = "Caldeira1", Name = "Fogo roubado", Enemy = "ForjadorMagma", Count = 6 }, { Id = "Caldeira2", Name = "Coração do vulcão", Enemy = "ForjadorMagma", Count = 15 } },
		Skin = look(rgb(150, 84, 64), "Astronaut", LAUGH, 0.88, 1.24, { Head = 120045721030216, Pants = 8872131583, FaceAccessory = 461491285 }) },
	{ Id = "Lina", Name = "Capitã Lina", Role = "Caça aos monstros do mar", Place = "PortoAurora", Talk = "Quem tem barco e coragem? O mar anda cheio de dentes... e de tentáculos.",
		Quests = { { Id = "Mar1", Name = "Barbatanas à vista", Enemy = "Tubarao", Count = 3 }, { Id = "Mar2", Name = "O terror do abismo", Enemy = "BossKraken", Count = 1 } },
		Skin = look(rgb(204, 142, 105), "Classic", LAUGH, 1, 0.92, { Head = 10725626210, Shirt = 4534997240, Pants = 7430053304, Hair = 1513252656, Hat = 63648081 }) },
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
