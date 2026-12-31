--!strict
-- AparenciaConfig (ModuleScript) — ReplicatedStorage > Modules > AparenciaConfig
-- Tudo o que o jogador pode escolher na página APARÊNCIA da tela inicial. As peças, os rostos e as cores são do arquivo do dono do jogo
-- (Character_Customization): os modelos moram em ReplicatedStorage > Modelos > Aparencia, uma pasta por tipo e um modelo por opção.
-- 0 = fica o que já é do avatar do Roblox. Nada aqui dá força: é só visual e é de graça.
-- Os cabelos, as roupas e os acessórios de `Items` são itens da loja do Roblox e as imagens de olhos de fora do arquivo são decalques públicos: cada número foi conferido lá.
-- Olhos, sobrancelhas e bocas de `Meshes` são modelos próprios (tools/fauna/rosto.py), lisos e colados na cabeça, como desenho. Os olhos têm o mesmo contorno e a mesma íris do olhar que acende
-- (OlharTempestade): quando ele entra, só muda o desenho de dentro.
-- O que o jogador escolheu é salvo pela posição na lista: opção nova entra sempre no FIM.

local rgb = Color3.fromRGB
local AparenciaConfig = {}

export type Slot = {
	Id: string,
	Name: string,
	Group: string, -- aba da página
	Kind: string, -- "Peca" (modelo ou item da loja), "Rosto" (imagem ou desenho na cabeça) ou "Cor"
	None: string?, -- o que se lê na opção 0; sem isto, não existe opção 0
	Models: { string }?, -- nome do modelo de cada opção, na pasta com o nome do Id
	Items: { number }?, -- itens da loja do Roblox, contados depois dos Models
	Icons: { number }?, -- imagem de cada opção do rosto
	Meshes: { string }?, -- desenhos (malhas lisas) da espécie AparenciaConfig.Relief (SeaMesh), contadas depois das imagens
	Tones: { Color3 }?, -- a cor da íris de cada desenho quando o jogador não escolhe outra
	Lids: { { number } }?, -- onde ficam os olhos em cada imagem: { centro do da esquerda, centro do da direita, altura, largura, alto }, numa folha de 240 x 240
	Colors: { Color3 }?,
	New: number?, -- a página mostra desta opção em diante primeiro
	Grid: number?, -- altura da grade na página; sem isto, é uma fileira que corre para o lado
}
AparenciaConfig.Groups = { { Id = "Cabelo", Name = "CABELO" }, { Id = "Olhos", Name = "OLHOS" }, { Id = "Boca", Name = "BOCA" }, { Id = "Rosto", Name = "ROSTO" }, { Id = "Roupa", Name = "CAMISA" }, { Id = "Calca", Name = "CALÇA" }, { Id = "Extras", Name = "EXTRAS" }, { Id = "Corpo", Name = "CORPO" } }
AparenciaConfig.Slots = {
	{ Id = "Cabelo", Name = "CABELO", Group = "Cabelo", Kind = "Peca", None = "Meu", New = 5, Grid = 173, Models = { "1", "2", "3", "4" }, Items = {
		74833836590761, 127913498519334, 17886186638, 105230931440034, 110448127856669, 76561931830904, -- Naruto, sem bandana
		14457857134, 112759616576356, 12931583808, 126936794825011, 17452311954, 7173351709, 81242894063126, -- Sasuke, Ituchi e Kakashi, sem bandana
		98764580784680, 127237784860673, 17725698022, 135962260698071, 109316378330291, 71388693611057, 11442395338, -- Madara, Hashirama, Pain, Gaara, Shikamaru e Zabuza
		103663309886831, 7097396284, 14353700008, 109352481644395, 125458993102445, -- Hinata, Sakura, Temari e Ino
		104983408214946, 14144052869, 14019245915, 13928295993, 124903972510159, 18870000112, 79011853178927, -- outros animes
		138660845101255, 99303719807812, 99743816635140, 14649809834, 15005912746, 110718698226154, 92918558410975, 15005839792, 91826099210981, 96107090556455, 106376333682296, -- espetados e compridos
		102617606174849, 13458505764, 17168308070, 12297241202, 102674209786986, 98120587985658, 18571634599, 79890826982237, 8923165409, 97998636550303, 15187806468, 102997352480620, 16999318497, 13196447695, -- de vários estilos
	} },
	{ Id = "CorCabelo", Name = "COR DO CABELO, DA BARBA E DA SOBRANCELHA", Group = "Cabelo", Kind = "Cor", None = "Natural", Colors = {
		rgb(20, 20, 20), rgb(60, 40, 20), rgb(110, 70, 40), rgb(220, 160, 60), rgb(255, 240, 200), rgb(180, 60, 40), rgb(240, 240, 240), rgb(120, 120, 120), rgb(50, 80, 180), rgb(255, 100, 150), rgb(100, 255, 100), rgb(150, 50, 200),
		rgb(255, 205, 40), rgb(240, 110, 20), rgb(200, 24, 30), rgb(30, 40, 90), rgb(70, 190, 230), rgb(30, 130, 70), rgb(232, 170, 190), rgb(176, 184, 200),
	} },
	{ Id = "Olhos", Name = "OLHOS", Group = "Olhos", Kind = "Rosto", None = "Meu", New = 49, Grid = 173, Icons = { 9508618276, 9508619854, 9508623607, 9508625664, 9508627651, 9508638059, 9508658585, 9508660528, 9508662488, 9508664552, 9508666739, -- do arquivo
		8010643724, 10677499170, 7721380024, 11244636027, 8010647549, 8010648770, 7772111331, 7799233210, 10609616084, 10584388493, -- Naruto: comum, Modo Sábio e raposa
		5880634122, 9582027986, 5886393678, 9057470294, 13514166423, 8474347808, 7914788337, -- Sharingan
		10704054732, 7795965358, 7772245963, 9435300115, 9435303213, 10568481995, 7779217914, -- Rinnegan, Byakugan e Gaara
		8172910298, 6896999781, 6897002930, 7875959448, 7834449531, 8400865380, 8400286316, 7875619009, 5089398957, 9368747721, 8399419224, 5868734299, 15605346389, -- outros animes
	}, Lids = {
		{ 87, 149, 95, 40, 28 }, { 88, 149, 88, 32, 24 }, { 76, 167, 97, 50, 20 }, { 71, 169, 105, 50, 48 }, { 73, 167, 102, 48, 42 }, { 78, 166, 104, 50, 36 },
		{ 75, 168, 109, 48, 42 }, { 76, 163, 98, 54, 26 }, { 79, 166, 95, 50, 22 }, { 89, 150, 91, 36, 34 }, { 73, 167, 101, 48, 22 }, { 75, 165, 85, 58, 32 },
		{ 75, 165, 85, 58, 32 }, { 75, 159, 80, 56, 40 }, { 75, 165, 85, 58, 32 }, { 75, 165, 85, 58, 32 }, { 75, 165, 85, 58, 32 }, { 69, 171, 83, 66, 36 },
		{ 69, 171, 84, 80, 38 }, { 79, 163, 86, 62, 34 }, { 71, 169, 85, 66, 36 }, { 75, 167, 86, 56, 34 }, { 75, 165, 86, 58, 32 }, { 75, 165, 86, 58, 32 },
		{ 71, 169, 85, 68, 36 }, { 75, 164, 86, 58, 34 }, { 75, 164, 85, 58, 34 }, { 71, 170, 84, 70, 36 }, { 69, 170, 88, 74, 40 }, { 70, 170, 84, 62, 34 },
		{ 70, 170, 84, 62, 34 }, { 76, 165, 86, 56, 32 }, { 75, 165, 86, 58, 32 }, { 77, 164, 85, 62, 34 }, { 71, 170, 86, 88, 40 }, { 75, 165, 85, 58, 32 },
		{ 70, 172, 97, 62, 52 }, { 70, 172, 97, 62, 52 }, { 79, 165, 83, 50, 42 }, { 73, 167, 88, 66, 40 }, { 76, 163, 84, 58, 48 }, { 76, 167, 83, 74, 42 },
		{ 79, 163, 87, 68, 32 }, { 69, 167, 90, 62, 52 }, { 72, 168, 87, 66, 32 }, { 74, 166, 87, 68, 40 }, { 75, 165, 86, 62, 36 }, { 74, 165, 87, 64, 36 },
	}, Meshes = { "OlhosTempestade", "OlhosCalmo", "OlhosDecidido", "OlhosSonolento", "OlhosAfiado", "OlhosRedondo", "OlhosCilios", "OlhosFera", "OlhosEremita", "OlhosVazio", "OlhosPerolado", "OlhosAnel" }, Tones = {
		rgb(150, 30, 34), rgb(92, 58, 36), rgb(52, 128, 220), rgb(60, 150, 90), rgb(120, 70, 190), rgb(70, 170, 225), rgb(214, 92, 140), rgb(236, 150, 30), rgb(240, 186, 40), rgb(255, 255, 255), rgb(205, 208, 230), rgb(150, 160, 190),
	} },
	{ Id = "CorOlhos", Name = "COR DOS OLHOS (12 PRIMEIROS)", Group = "Olhos", Kind = "Cor", None = "Natural", Colors = {
		rgb(24, 20, 24), rgb(92, 58, 36), rgb(170, 112, 44), rgb(240, 186, 40), rgb(236, 110, 24), rgb(196, 24, 28), rgb(214, 92, 140), rgb(120, 70, 190), rgb(40, 80, 200), rgb(70, 170, 225), rgb(60, 190, 170), rgb(60, 150, 90), rgb(150, 210, 60), rgb(150, 160, 190), rgb(236, 238, 246),
	} },
	{ Id = "Boca", Name = "BOCA", Group = "Boca", Kind = "Rosto", None = "Sem", New = 13, Grid = 270, Icons = { 9508428078, 9508618129, 9508619686, 9508623341, 9508625513, 9508627299, 9508637788, 9508658405, 9508660230, 9508662225, 9508664359, 9508666514 },
		Meshes = { "BocaSorrisao", "BocaDentesFechados", "BocaConfiante", "BocaGrito", "BocaRangendo", "BocaPresas", "BocaCanino", "BocaLingua", "BocaSerio", "BocaBravo", "BocaEspanto", "BocaGato", "BocaTubarao", "BocaPerverso", "BocaNervoso", "BocaBico", "BocaLabios", "BocaGargalhada", "BocaPalito", "BocaSangue", "BocaCosturada", "BocaCantoDentes" } },
	{ Id = "Sobrancelha", Name = "SOBRANCELHA", Group = "Rosto", Kind = "Rosto", None = "Sem", Meshes = { "SobrancelhaFirme", "SobrancelhaReta", "SobrancelhaGrossa", "SobrancelhaFina", "SobrancelhaBrava", "SobrancelhaTriste", "SobrancelhaArqueada", "SobrancelhaDesafio", "SobrancelhaCurta", "SobrancelhaRiscada", "SobrancelhaRelampago", "SobrancelhaDupla" } },
	{ Id = "Nariz", Name = "NARIZ", Group = "Rosto", Kind = "Rosto", None = "Sem", Icons = { 9508617933, 9508619489, 9508623147, 9508625342, 9508626974, 9508637540, 9508658253, 9508659912, 9508661999, 9508666335 } },
	{ Id = "Barba", Name = "BARBA", Group = "Rosto", Kind = "Peca", None = "Sem", Models = { "1", "2", "3", "4", "5", "6", "7" } },
	{ Id = "Camisa", Name = "CAMISA", Group = "Roupa", Kind = "Peca", None = "Minha", New = 5, Grid = 173, Models = { "1", "2", "3", "4" }, Items = {
		14723964438, 9735009082, 5354414651, 9059490767, 7271671205, 13322043082, -- Naruto
		80744261896924, 5923861475, 5140449508, 2198745572, 13355523173, -- Sasuke
		9620281125, 139354659425198, 4868153366, 5318628719, 14875826611, 11761282638, -- Akatsuki, Ituchi e Pain
		117779671362649, 5517284700, 5110481706, 493998925, 5757366539, 84572020733047, -- Kakashi, Anbu e Shisui
		14991227718, 6398612812, 738281925, 17085738771, 6559599786, 113213934104061, 14556534874, -- Madara, Obito e Minato
		2209839723, 6357529021, 5090324497, 6861702200, 5140378892, 1041822793, 11555451511, 4802272816, 6728071201, -- Sakura, Hinata, Gaara, Lee, Boruto e Shikamaru
		106327005251133, 6484306153, 6506717696, 2497976839, -- Goku e Vegeta
		13270982207, 122461055739256, 86779744094671, 15417479111, -- Gojo e Sukuna
		11647159612, 5315501271, 6783959244, 10225642764, -- Luffy e Zoro
		135963555478164, 6496431531, 11807059394, 11648130621, -- caçadores de demônios
		114462665897456, 4576142033, 137423123259542, 89120478437765, -- Ichigo e Jinwoo
		7835464374, 8399310617, 96410272894486, 7191723379, 5185456787, 3662109735, 11826795453, 12064902109, 4534997240, -- quimonos e ninjas
	} },
	{ Id = "Calca", Name = "CALÇA", Group = "Calca", Kind = "Peca", None = "Minha", New = 3, Grid = 270, Models = { "1", "2" }, Items = {
		6001814325, 5354415744, 6144072221, 6510178614, 6151205182, -- Naruto
		7586428964, 117459909331949, 5140510951, 5923862292, 126473424327997, -- Sasuke
		5848645859, 6256383480, 6989310139, 14875830059, 5919325044, 7127910482, -- Akatsuki, Ituchi e Pain
		97465465995219, 3578543169, 16261315446, 5757374058, -- Kakashi, Anbu e Shisui
		14991230638, 1367607208, 6871617897, 6861393729, 4584646790, -- Madara, Obito e Minato
		4591288191, 9974381851, 4767703667, 12308906866, 10431147507, 12709915915, 5059143011, -- Sakura, Hinata, Gaara, Lee, Boruto e Shikamaru
		6076284562, 15863486908, 11401208393, -- Goku e Vegeta
		74719484994500, 14691817846, 15147315250, -- Gojo e Sukuna
		12473690592, 7387345451, 10641653863, -- Luffy e Zoro
		4765112138, 6286234318, 9266196833, -- caçadores de demônios
		12276958540, 97215153165355, -- Ichigo e Jinwoo
		10171769104, 13143860710, 14001872393, 784543820, 5839114155, -- quimonos e ninjas
	} },
	{ Id = "Costas", Name = "CAPA E COSTAS", Group = "Extras", Kind = "Peca", None = "Minha", New = 4, Models = { "1", "2", "3" }, Items = {
		99704123826968, 89567598583898, 18676131650, 16151406348, 112576078097599, -- Akatsuki
		16395048994, 92134270175398, 72894007579804, 118941510337906, -- mantos de Hokage
		133305368652552, 17713980087, 18404884161, 17477653483, 18404900602, 99698804226687, -- haoris
		100702805655239, 86245789533528, 130878053388670, 18963654032, 98223635982841, 115304616344871, 17563630511, 14986650005, -- capas
		94053885596250, 132588905880627, 103033846671579, 92739849554882, 15825564113, 132624091628141, 18892197707, -- leque, cabaça, pergaminho e corvos
		8614601213, 111842601634176, 128613525396793, 101641664387318, 15233836233, 110430906403764, -- espadas
	} },
	{ Id = "Mascara", Name = "MÁSCARA", Group = "Extras", Kind = "Peca", None = "Minha", Items = {
		140303005027285, 13894601332, 12492504872, 14498737206, 118907799205117, -- pano
		76549742922803, 89950236379025, 75749198199192, -- Anbu
		14194512385, 12369449268, 14194577842, 72618833085975, 74970669, 13327405558, 15042748626, -- vendas e tapa-olhos
		15990926277, 108587973911095, 13716590852, 111141954116264, -- raposa
		84359238282312, 15099074650, 95044939308986, 15097014609, 140716646005034, 124794344270891, -- oni
		139669946803055, 12579972399, 107005344210715, 17771051336, -- hollow
		15228411104, 13582681410, -- gás
	} },
	{ Id = "Cabeca", Name = "BANDANA, CHAPÉU E CHIFRES", Group = "Extras", Kind = "Peca", None = "Meu", Items = {
		130140825811059, 13948108233, 13969123400, 97123769610272, 81679902674806, 100108223951417, 103033163661038, 91246363806050, 118221669013633, 12599269068, -- bandanas
		17851330971, 17417000395, 109079925598760, 13013859123, 131721213154579, 14052959892, 135778857451639, -- chapéus de palha e da Akatsuki
		93479051247887, 117370446900420, 121999253966356, -- Hokage
		9299798376, 8261789087, 95484542421857, 8937494639, -- samurai
		73043426906022, 80030931146150, 137082276664383, 106189263908032, 14339774050, -- chifres
		18446943569, 18446978333, 13753948822, -- kasas
	} },
	{ Id = "Pele", Name = "COR DA PELE", Group = "Corpo", Kind = "Cor", None = "Minha", Colors = {
		rgb(255, 223, 196), rgb(237, 194, 158), rgb(209, 168, 129), rgb(173, 126, 89), rgb(120, 80, 50), rgb(80, 50, 30), rgb(200, 200, 255), rgb(100, 200, 100), rgb(200, 80, 80), rgb(80, 80, 100),
	} },
	{ Id = "Raca", Name = "RAÇA (ORELHAS E CHIFRES)", Group = "Corpo", Kind = "Peca", None = "Humano", Models = { "Elf", "Demon", "Beast" } },
	{ Id = "Chapeu", Name = "GOLA, CACHECOL E COLAR", Group = "Roupa", Kind = "Peca", None = "Meu", New = 2, Models = { "1" }, Items = {
		88193484414201, 16756754569, 753986964, 2544503690, 74513963368621, 14501509753, 16020652106, 15801993159, 106988391191839, 15968661868, -- cachecóis
		18453905523, 140330443643017, 136130905427180, 107115315597622, -- colares
	} },
} :: { Slot }
AparenciaConfig.Face = { "Olhos", "Boca", "Nariz", "Sobrancelha" } -- as partes do rosto, cada uma escolhida sozinha
AparenciaConfig.Relief = "Rosto" -- a espécie dos desenhos em SeaMeshes
AparenciaConfig.Dark = rgb(20, 20, 20) -- "Natural" no que não tem cor própria: barba, sobrancelha e os cabelos do arquivo

export type Look = { [string]: number }
local byId: { [string]: Slot } = {}
for _, slot in ipairs(AparenciaConfig.Slots) do
	byId[slot.Id] = slot
end
function AparenciaConfig.slot(id: any): Slot?
	return if type(id) == "string" then byId[id] else nil
end
function AparenciaConfig.count(slot: Slot): number
	return #((slot.Colors or slot.Models or slot.Icons or {}) :: { any }) + #(slot.Items or {}) + #(slot.Meshes or {})
end
-- o item da loja desta opção, ou nil se ela é uma peça do próprio jogo
function AparenciaConfig.item(slot: Slot, index: number): number?
	return if slot.Items then slot.Items[index - #(slot.Models or {})] else nil
end
-- o desenho desta opção, ou nil se ela é uma imagem
function AparenciaConfig.mesh(slot: Slot, index: number): string?
	return if slot.Meshes then slot.Meshes[index - #(slot.Icons or {})] else nil
end
-- a íris de um olho desenhado: a cor escolhida ou a dele
function AparenciaConfig.iris(look: { [string]: number }, slot: Slot, index: number): Color3
	local color = ((byId.CorOlhos :: Slot).Colors :: { Color3 })[look.CorOlhos or 0]
	return color or (slot.Tones :: { Color3 })[index - #(slot.Icons or {})]
end
-- a ordem em que a página mostra as opções: a de tirar, as novas e as do arquivo
function AparenciaConfig.order(slot: Slot): { number }
	local list: { number } = if slot.None then { 0 } else {}
	local count, new = AparenciaConfig.count(slot), slot.New or 1
	for i = new, count do
		table.insert(list, i)
	end
	for i = 1, new - 1 do
		table.insert(list, i)
	end
	return list
end
-- a escolha existe? Vale para o que chega do jogador e para o que está salvo
function AparenciaConfig.valid(id: any, index: any): boolean
	local slot = AparenciaConfig.slot(id)
	return slot ~= nil and type(index) == "number" and index % 1 == 0 and index >= (if slot.None then 0 else 1) and index <= AparenciaConfig.count(slot)
end
function AparenciaConfig.default(id: string): number
	return if byId[id].None then 0 else 1
end
function AparenciaConfig.icon(slot: Slot, index: number): string
	return "rbxassetid://" .. (slot.Icons :: { number })[index]
end

-- anota uma escolha já conferida. Os olhos desenhados não trazem sobrancelha (as imagens trazem): quem passa a usar um ganha a primeira, e pode tirar depois
function AparenciaConfig.choose(look: Look, id: string, index: number)
	local eyes = byId.Olhos
	if id == "Olhos" and AparenciaConfig.mesh(eyes, index) and not AparenciaConfig.mesh(eyes, look.Olhos or 0) and (look.Sobrancelha or 0) == 0 then
		look.Sobrancelha = 1
	end
	look[id] = index
end

-- as escolhas viajam num atributo do jogador, como texto: "Cabelo=2,Olhos=5"
function AparenciaConfig.encode(look: Look): string
	local list = {}
	for _, slot in ipairs(AparenciaConfig.Slots) do
		local v = look[slot.Id]
		if v and v ~= AparenciaConfig.default(slot.Id) then
			table.insert(list, slot.Id .. "=" .. v)
		end
	end
	return table.concat(list, ",")
end
function AparenciaConfig.decode(value: any): Look
	local look: Look = {}
	if type(value) == "string" then
		for id, index in string.gmatch(value, "(%a+)=(%d+)") do
			local n = tonumber(index)
			if AparenciaConfig.valid(id, n) then
				look[id] = n :: number
			end
		end
	end
	return look
end

return AparenciaConfig
