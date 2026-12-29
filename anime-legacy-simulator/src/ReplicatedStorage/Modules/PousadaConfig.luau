--!strict
-- PousadaConfig (ModuleScript) — ReplicatedStorage > Modules > PousadaConfig
-- Uma pousada em cada ilha: descansar recupera vida e o dono conta uma dica. Para criar outra, copie um bloco de Inns.
-- Os donos usam o corpo R15 normal do Roblox, com rosto animado, cabelo e roupa da loja (nome, tipo e criador conferidos).

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

local PousadaConfig = {}

export type Inn = {
	Place: string, -- ilha (GameConfig.Islands ou SeaConfig.Isles)
	Name: string,
	Host: string,
	Roof: Color3,
	Tip: string,
	At: Vector3, -- X e Z contados da chegada (ilhas altas) ou do meio da ilha (ilhas do mar)
	Turn: number, -- graus: 0 = porta virada para a chegada
	Skin: GameConfig.EnemySkin,
}

PousadaConfig.Distance = 13 -- studs: até onde dá para falar com o dono
PousadaConfig.Clear = 36 -- raio em volta da pousada onde a mata sorteada não nasce
PousadaConfig.Heal = 0.35 -- parte da vida máxima que o descanso devolve
PousadaConfig.Cooldown = 45 -- segundos entre dois descansos, somando todas as pousadas
PousadaConfig.Key = Enum.KeyCode.T

local V, rgb = Vector3.new, Color3.fromRGB
local WALK = 616122287
local WAVE, POINT, CHEER, LAUGH = 507770239, 507770453, 507770677, 507770818 -- gestos oficiais do R15

local function look(tone: Color3, idle: number, glance: number, greet: number, height: number, width: number, items: { [string]: number }): GameConfig.EnemySkin
	return { SkinColor = tone, IdleAnimation = idle, LookAnimation = glance, Greet = greet, WalkAnimation = WALK, Build = { Height = height, Width = width }, Items = items }
end

PousadaConfig.Inns = {
	{ Place = "Vila", Name = "Lótus", Host = "Mika", Roof = rgb(168, 58, 48), At = V(-62, 0, -46), Turn = -53.4,
		Tip = "Aperte H para ver as montarias. A baleia é de graça!",
		Skin = look(rgb(248, 214, 188), 910004836, 910009958, WAVE, 0.93, 0.88, { Head = 123650325173624, Hair = 81688919, Shirt = 6279861907, Pants = 6279912649 }) },
	{ Place = "Floresta", Name = "Cedro", Host = "Jun", Roof = rgb(24, 106, 82), At = V(-178, 0, -42), Turn = 0,
		Tip = "Ctrl esquerdo avança num piscar de olhos. Use na hora em que o golpe vem.",
		Skin = look(rgb(224, 176, 140), 656117400, 656118341, POINT, 1, 0.94, { Head = 14548294031, Hair = 21635620, Shirt = 182766522, Pants = 182766810 }) },
	{ Place = "Templo", Name = "Nimbo", Host = "Lian", Roof = rgb(82, 99, 171), At = V(-154, 0, -34), Turn = -45,
		Tip = "Segure T para defender. Um golpe defendido dói bem menos.",
		Skin = look(rgb(240, 200, 168), 707742142, 707855907, WAVE, 1.02, 0.9, { Head = 14570374131, Hair = 12819326, Shirt = 6880097910, Pants = 6880099275 }) },
	{ Place = "Palacio", Name = "Âmbar", Host = "Rin", Roof = rgb(121, 42, 69), At = V(-154, 0, 54), Turn = 0,
		Tip = "Saia da marca vermelha antes que ela se encha: é ali que o golpe cai.",
		Skin = look(rgb(255, 224, 200), 616136790, 616138447, WAVE, 0.98, 0.86, { Head = 14692090044, Hair = 151313206, Shirt = 5822080588, Pants = 5822081229 }) },
	{ Place = "Naufragio", Name = "Concha", Host = "Kiri", Roof = rgb(38, 133, 144), At = V(243, 0, -245), Turn = 90,
		Tip = "Longe da praia tem tubarão. Se vir a barbatana, volte para o barco.",
		Skin = look(rgb(198, 142, 106), 742637544, 742638445, LAUGH, 0.95, 0.92, { Head = 14527403119, Hair = 12519986, Shirt = 8292171266, Pants = 5326312860 }) },
	{ Place = "Bosque", Name = "Raízes", Host = "Tao", Roof = rgb(67, 99, 45), At = V(262, 0, 22), Turn = 0,
		Tip = "O Urso Ancião mora na toca de pedra, do outro lado da mata. Vá preparado.",
		Skin = look(rgb(176, 120, 86), 845397899, 845400520, POINT, 1.04, 1.12, { Head = 107149502146344, Hair = 12270145, Shirt = 3905867740, Pants = 4524823150 }) },
	{ Place = "Selva", Name = "Bambu", Host = "Mei", Roof = rgb(77, 116, 66), At = V(-43, 0, -387), Turn = -90,
		Tip = "Quer ficar mais forte? Aperte K e gaste os seus pontos de atributo.",
		Skin = look(rgb(214, 160, 122), 782841498, 782845736, CHEER, 0.9, 0.9, { Head = 14884459025, Hair = 80274239, Shirt = 5158277521, Pants = 5158280158 }) },
	{ Place = "Arena", Name = "Bronze", Host = "Mara", Roof = rgb(184, 77, 39), At = V(50, 0, 306), Turn = -45,
		Tip = "As caixas de madeira se quebram com as artes da Tripulação. Experimente!",
		Skin = look(rgb(150, 98, 70), 616111295, 616113536, CHEER, 1.08, 1.04, { Head = 133345802828839, Hair = 7193455510, Shirt = 6602162100, Pants = 6704522238 }) },
	{ Place = "Dunas", Name = "Sol", Host = "Ilan", Roof = rgb(175, 119, 53), At = V(531, 0, -77), Turn = 0,
		Tip = "Segure Shift para correr. A areia é grande demais para ir andando.",
		Skin = look(rgb(168, 114, 80), 750781874, 750782770, WAVE, 1.03, 0.98, { Head = 14564326398, Hair = 27171262, Shirt = 7695760062, Pants = 7272828318 }) },
	{ Place = "Pico", Name = "Neve", Host = "Yui", Roof = rgb(93, 126, 158), At = V(-135, 0, 505), Turn = -90,
		Tip = "Lá do alto a vista é linda. Com o dragão, você chega voando.",
		Skin = look(rgb(255, 230, 214), 910004836, 910009958, WAVE, 0.92, 0.86, { Head = 14548814641, Hair = 2588168421, Shirt = 462731741, Pants = 462731765 }) },
	{ Place = "Forte", Name = "Maré", Host = "Kael", Roof = rgb(38, 65, 108), At = V(-288, 0, -280), Turn = 45,
		Tip = "Aperte B para ver os barcos. O mar é grande: escolha um rápido.",
		Skin = look(rgb(206, 152, 116), 657595757, 657568135, LAUGH, 1.1, 1.08, { Head = 14780319853, Hair = 915265974, Shirt = 3905867740, Pants = 182766810 }) },
	{ Place = "Jardins", Name = "Íris", Host = "Suri", Roof = rgb(144, 100, 184), At = V(123, 0, 147), Turn = 0,
		Tip = "Aqui em cima, cuidado com a beirada. O dragão ajuda quem cai.",
		Skin = look(rgb(190, 134, 104), 891621366, 891633237, WAVE, 1, 0.88, { Head = 123650325173624, Hair = 878922157, Shirt = 183863495, Pants = 183863567 }) },
	{ Place = "Caldeira", Name = "Forja", Host = "Dara", Roof = rgb(83, 48, 53), At = V(-456, 0, 96), Turn = 0,
		Tip = "Não encoste na lava! Descanse aqui antes de enfrentar o chefe.",
		Skin = look(rgb(140, 92, 68), 1083195517, 1083214717, POINT, 1.06, 1.06, { Head = 107149502146344, Hair = 9244150641, Shirt = 5822080588, Pants = 5822081229 }) },
	{ Place = "Folhas", Name = "Mil Folhas", Host = "Noa", Roof = rgb(196, 92, 44), At = V(3, 0, -513), Turn = 0,
		Tip = "Fale com a Hanae. Dizem que a raposa de nove chamas acordou.",
		Skin = look(rgb(236, 196, 164), 742637544, 742638445, CHEER, 0.96, 0.92, { Head = 14527403119, Hair = 9244148336, Shirt = 8292171266, Pants = 5326312860 }) },
	{ Place = "Toca", Name = "Brasa Mansa", Host = "Yori", Roof = rgb(150, 62, 40), At = V(-90, 0, -640), Turn = 0,
		Tip = "Ela é grande demais para enfrentar parado. Saia do círculo vermelho e volte.",
		Skin = look(rgb(224, 184, 150), 1014390418, 1014398616, WAVE, 1.02, 0.98, { Head = 15170581959, Hair = 16070013526, Shirt = 101613121151124, Pants = 97080270281766 }) },
	{ Place = "Wano", Name = "Cerejeira", Host = "Emi", Roof = rgb(40, 84, 104), At = V(-132, 0, -4), Turn = 0,
		Tip = "Caiu no canal? Procure a escada de mão encostada na beirada.",
		Skin = look(rgb(244, 208, 178), 10921301576, 10921302207, WAVE, 0.94, 0.9, { Head = 14557487475, Hair = 878922157, Shirt = 6279861907, Pants = 6279912649 }) },
} :: { Inn }

return PousadaConfig
