--!strict
-- LobbyConfig (ModuleScript) — ReplicatedStorage > Modules > LobbyConfig
-- Tudo o que se ajusta na tela inicial: onde fica o Santuário das Nove Marés, as tomadas da câmera, a luz, os tempos da entrada no
-- jogo e o texto das novidades. A cena é montada pelo LobbyCena, a tela pelo LobbyUi e quem manda nos dois é o MainMenu.

local V, rgb = Vector3.new, Color3.fromRGB
local LobbyConfig = {}

-- bem acima das ilhas: nenhum jogador chega lá e nada do mundo aparece atrás. Existe só na tela de quem está no menu
LobbyConfig.Place = CFrame.new(0, 6000, 0)

-- medidas a partir do Place; o portal olha para -Z e o personagem fica de costas para ele
LobbyConfig.Portal = V(0, 34, 0) -- meio da boca do portal (modelo PortalMenu)
LobbyConfig.Radius = 16 -- meia largura da boca
LobbyConfig.PortalColor = rgb(85, 170, 255) -- a cor das luzes que vieram no portal
LobbyConfig.Floor = V(0, 0.75, -110) -- onde o personagem pisa
LobbyConfig.Water = -1.6

export type Shot = { Eye: Vector3, Look: Vector3, Fov: number }
LobbyConfig.Shots = {
	Chegada = { Eye = V(3, 40, -34), Look = V(0, 33, 0), Fov = 74 }, -- a câmera nasce na boca do portal e recua
	Inicio = { Eye = V(0.4, 3.4, -125), Look = V(1, 5.7, -110), Fov = 45 },
	Personagem = { Eye = V(1.4, 3.5, -120.5), Look = V(2.5, 3.6, -110), Fov = 41 },
	Cabelo = { Eye = V(1.1, 5.3, -115.6), Look = V(1.7, 5, -110), Fov = 41 }, -- APARÊNCIA: uma tomada por aba
	Rosto = { Eye = V(1, 5.1, -114.6), Look = V(1.35, 4.9, -110), Fov = 41 },
	Olhos = { Eye = V(0.9, 5.05, -113.6), Look = V(1.12, 4.9, -110), Fov = 41 },
	Boca = { Eye = V(0.9, 5, -113.8), Look = V(1.14, 4.8, -110), Fov = 41 },
	Roupa = { Eye = V(1.4, 4.2, -118.6), Look = V(2.3, 3.7, -110), Fov = 41 },
	Calca = { Eye = V(1.4, 3, -119), Look = V(2.35, 2.5, -110), Fov = 41 },
	Extras = { Eye = V(1.3, 4.6, -118), Look = V(2.15, 4.2, -110), Fov = 41 },
	Corpo = { Eye = V(1.4, 3.9, -119.4), Look = V(2.4, 3.6, -110), Fov = 41 },
	Loja = { Eye = V(15, 6, -88), Look = V(9, 27, 0), Fov = 50 },
	Ajustes = { Eye = V(8, 5.5, -101), Look = V(6, 21, 0), Fov = 54 },
} :: { [string]: Shot }
LobbyConfig.Glide = 2.6 -- rapidez da câmera entre uma tomada e outra (maior = mais rápida)
LobbyConfig.Drift = 0.35 -- balanço da câmera parada, em studs
LobbyConfig.Parallax = V(1.1, 0.6, 0) -- quanto a câmera acompanha o mouse

-- JOGAR, em segundos: o personagem se vira, corre, salta para dentro do portal, e a câmera desce até ele na ilha
LobbyConfig.Leave = { Turn = 0.35, Jump = 1.15, Inside = 1.75, Land = 1.25, Patience = 12 }

LobbyConfig.Colors = {
	Night = rgb(8, 18, 38), Deep = rgb(12, 34, 62), Teal = rgb(84, 232, 222), Foam = rgb(214, 255, 247), Gold = rgb(255, 206, 118), Coral = rgb(255, 122, 92), White = rgb(244, 250, 252), Dim = rgb(156, 186, 204),
}

-- luz da cena (mesmos campos do Scenery.look): noite de lua com névoa verde-azulada
LobbyConfig.Look = {
	Lighting = { Ambient = rgb(54, 70, 108), OutdoorAmbient = rgb(74, 104, 150), Brightness = 1.9, ExposureCompensation = 0.22, ShadowSoftness = 0.5, ClockTime = 23.2 },
	Atmosphere = { Color = rgb(52, 104, 146), Decay = rgb(16, 24, 62), Density = 0.34, Glare = 0, Haze = 1.7 },
	Grade = { TintColor = rgb(238, 248, 255), Saturation = 0.2 },
	Rays = { Intensity = 0 },
	Clouds = { Color = rgb(56, 86, 128), Cover = 0, Density = 0 },
}

-- NOVIDADES: só o que já está no jogo. Para anunciar algo novo, ponha um item no começo da lista.
-- Icon: Heroi, Loja, Ajustes, Noticias, Mundo, Som, Lua, Sol, Nuvem, Chefe ou Certo
export type News = { Tag: string, Title: string, Text: string, Icon: string, Color: Color3 }
LobbyConfig.News = {
	{ Tag = "NOVO", Title = "Santuário das Nove Marés", Text = "Uma nova porta de entrada: seu personagem espera diante do grande portal.", Icon = "Mundo", Color = rgb(40, 168, 186) },
	{ Tag = "PODER", Title = "Noite da Lua Rubra", Text = "Os olhos despertam, a lua fica vermelha e o meteoro cai. Novo desenho e nova cena.", Icon = "Lua", Color = rgb(196, 48, 64) },
	{ Tag = "MUNDO", Title = "Golpes que marcam o chão", Text = "Os ataques fortes abrem crateras e derrubam casas e árvores inteiras.", Icon = "Chefe", Color = rgb(196, 104, 52) },
	{ Tag = "MUNDO", Title = "Grama e corais em toda parte", Text = "Campos com vento nas ilhas e recifes cheios de vida no fundo do mar.", Icon = "Sol", Color = rgb(64, 150, 92) },
	{ Tag = "MONTARIAS", Title = "A baleia-jubarte é sua", Text = "De graça para todos: leva duas pessoas, corre e salta para fora da água.", Icon = "Certo", Color = rgb(52, 98, 190) },
} :: { News }
LobbyConfig.NewsTime = 7 -- segundos de cada novidade

return LobbyConfig
