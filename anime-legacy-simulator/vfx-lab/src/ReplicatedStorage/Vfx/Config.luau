--!strict
-- Config (ModuleScript) — ReplicatedStorage > Vfx > Config. Lido pelo SERVIDOR e pelo CLIENTE.
-- Tudo o que dá para mudar sem abrir o código dos efeitos: nomes, cores, tempos, dano e alcance.
-- O servidor usa `Golpes` para decidir dano; o cliente usa os MESMOS tempos para o desenho cair na hora certa.

local Config = {}

export type Golpe = { t: number, frente: number, comprido: number, largo: number, dano: number }
export type Som = { t: number, id: string, volume: number, tom: number, ate: number? }
export type Ficha = {
	Nome: string, Tipo: string, Categoria: string, Nivel: number, Frase: string, Ordem: number,
	Duracao: number?, Recarga: number?, Alcance: number?, Golpes: { Golpe }?, Sons: { Som }?, Cores: { { Nome: string, Lista: { Color3 } } },
}

local rgb = Color3.fromRGB

-- sons: arquivos que vêm com o Roblox e sons públicos já usados (e conferidos) no Anime Legacy Simulator
local CORTE, ESTOCADA = "rbxasset://sounds/swordslash.wav", "rbxasset://sounds/swordlunge.wav"
local GRAVE, FUNDO, BATIDA = "rbxassetid://1837830263", "rbxassetid://1837830248", "rbxassetid://9043338036"
local VIDRO, BRILHO = "rbxassetid://12222005", "rbxassetid://1841209502"
local function som(t: number, id: string, volume: number, tom: number, ate: number?): Som
	return { t = t, id = id, volume = volume, tom = tom, ate = ate } -- ate: corta o som depois de tantos segundos
end

-- Tipo: "Aura" fica ligada · "Golpe" toca e acaba, com dano · "Cena" toca e acaba, sem dano, com câmera
Config.Efeitos = {
	GelecaPop = { Ordem = 1, Nome = "Geleca Pop", Tipo = "Aura", Categoria = "Brainrot", Nivel = 2, Frase = "Doces pulando no ritmo, sem brilho nenhum: só cor.",
		Cores = {
			{ Nome = "Doceria", Lista = { rgb(255, 92, 168), rgb(255, 205, 60), rgb(80, 220, 150), rgb(70, 180, 255), rgb(170, 110, 255) } },
			{ Nome = "Azedinho", Lista = { rgb(140, 230, 50), rgb(255, 240, 80), rgb(255, 130, 40), rgb(60, 210, 190), rgb(255, 90, 120) } },
		} },
	MantoEclipse = { Ordem = 2, Nome = "Manto do Eclipse", Tipo = "Aura", Categoria = "Aura rara (RNG)", Nivel = 4, Frase = "Um eclipse nas costas e uma capa feita de constelações.",
		Cores = { -- { metal, estrela, céu escuro, coroa }
			{ Nome = "Ouro velho", Lista = { rgb(214, 170, 92), rgb(226, 236, 255), rgb(26, 20, 58), rgb(255, 214, 150) } },
			{ Nome = "Prata fria", Lista = { rgb(176, 192, 214), rgb(190, 246, 255), rgb(10, 34, 52), rgb(150, 226, 255) } },
		} },
	FioDaMare = { Ordem = 3, Nome = "Fio da Maré", Tipo = "Golpe", Categoria = "Combate com espada", Nivel = 3, Frase = "Três cortes curtos e secos; o último abre o chão.",
		Duracao = 2.6, Recarga = 3,
		Sons = { som(0.16, CORTE, 0.5, 1.1), som(0.48, CORTE, 0.5, 1.25), som(1.06, ESTOCADA, 0.6, 0.8), som(1.12, BATIDA, 0.45, 1.2, 1.2) },
		Golpes = { { t = 0.2, frente = 5, comprido = 9, largo = 11, dano = 8 }, { t = 0.52, frente = 5, comprido = 9, largo = 10, dano = 8 }, { t = 1.12, frente = 11, comprido = 24, largo = 6, dano = 20 } },
		Cores = { -- { tinta, cor, claro }
			{ Nome = "Maré", Lista = { rgb(12, 28, 54), rgb(34, 178, 190), rgb(236, 255, 252) } },
			{ Nome = "Ferrugem", Lista = { rgb(48, 14, 16), rgb(226, 74, 44), rgb(255, 244, 224) } },
		} },
	MandibulaObsidiana = { Ordem = 4, Nome = "Mandíbula de Obsidiana", Tipo = "Golpe", Categoria = "Poder especial (luta)", Nivel = 4, Frase = "O soco racha o chão, o vidro vulcânico morde e estilhaça.",
		Duracao = 5.6, Recarga = 7, Alcance = 45,
		Sons = { som(0.8, GRAVE, 0.6, 1.1, 2), som(1.3, BATIDA, 0.5, 0.75, 1.5), som(2.02, VIDRO, 0.6, 0.7), som(2.02, FUNDO, 0.7, 0.9, 3) },
		Golpes = { { t = 1.32, frente = 20, comprido = 13, largo = 13, dano = 18 }, { t = 2.02, frente = 20, comprido = 16, largo = 16, dano = 26 } },
		Cores = { -- { vidro, lava, miolo }
			{ Nome = "Vulcão", Lista = { rgb(52, 43, 68), rgb(255, 96, 22), rgb(255, 226, 130) } },
			{ Nome = "Geleira negra", Lista = { rgb(34, 52, 78), rgb(40, 170, 255), rgb(214, 246, 255) } },
		} },
	CrisalidaAurora = { Ordem = 5, Nome = "Crisálida da Aurora", Tipo = "Cena", Categoria = "Transformação de cinema", Nivel = 5, Frase = "Um casulo de vidro se fecha, racha de luz e abre em asas.",
		Duracao = 12.5, Recarga = 14,
		Sons = { som(3, GRAVE, 0.25, 0.6, 2.5), som(5.15, VIDRO, 0.6, 0.6), som(5.15, FUNDO, 0.7, 0.8, 4), som(5.9, BRILHO, 0.4, 1, 5) },
		Cores = { -- { vidro, luz, raiz da pena, ponta da pena }
			{ Nome = "Aurora", Lista = { rgb(38, 128, 146), rgb(255, 226, 170), rgb(255, 176, 96), rgb(255, 120, 168) } },
			{ Nome = "Boreal", Lista = { rgb(66, 74, 168), rgb(214, 255, 236), rgb(96, 240, 190), rgb(90, 150, 255) } },
		} },
	SeisPecados = { Ordem = 6, Nome = "Seis Lâminas do Abismo", Tipo = "Aura", Categoria = "Exemplo do método", Nivel = 4, Frase = "Pedido de uma linha: aura vermelha de demônio, seis espadas, raio preto.",
		Cores = { -- { sangue, brasa, preto }
			{ Nome = "Inferno", Lista = { rgb(176, 14, 26), rgb(255, 84, 52), rgb(14, 8, 12) } },
			{ Nome = "Veneno", Lista = { rgb(70, 150, 20), rgb(196, 255, 90), rgb(8, 14, 8) } },
		} },
} :: { [string]: Ficha }

-- Controles do painel (valem para todos os efeitos)
Config.Ajustes = {
	{ Nome = "Tamanho", Min = 0.6, Max = 1.8, Padrao = 1 },
	{ Nome = "Intensidade", Min = 0.2, Max = 1.6, Padrao = 1 }, -- quantidade de partículas
	{ Nome = "Velocidade", Min = 0.1, Max = 1.5, Padrao = 1 }, -- 0.1 = câmera lenta para estudar
}

function Config.padrao(id: string): { [string]: any }
	local p: { [string]: any } = { Cores = Config.Efeitos[id].Cores[1].Lista }
	for _, a in Config.Ajustes do
		p[a.Nome] = a.Padrao
	end
	return p
end

return Config
