--!strict
-- CrewConfig (ModuleScript) — ReplicatedStorage > Modules > CrewConfig
-- Tripulação: os três personagens que o jogador escolhe na tela inicial (mudam a pose e a cor, não têm golpe), a cor da faixa e os passes da loja.

export type Hero = { Name: string, Style: string, Color: Color3 }
export type Pass = { Id: number, Key: string, Name: string }

local CrewConfig = {}
local rgb = Color3.fromRGB

CrewConfig.Heroes = {
	{ Name = "KAORI", Style = "Chama solar", Color = rgb(255, 121, 64) },
	{ Name = "NILO", Style = "Gelo abissal", Color = rgb(89, 217, 255) },
	{ Name = "YUNA", Style = "Trovão violeta", Color = rgb(199, 144, 255) },
} :: { Hero }

CrewConfig.Colors = { rgb(255, 121, 64), rgb(89, 217, 255), rgb(199, 144, 255) } -- cor da faixa, escolhida à parte

-- para vender um passe: crie o Game Pass na página do seu jogo e troque o 0 pelo número dele. Com 0 aparece "Indisponível".
-- São só enfeites: nenhum dá força.
CrewConfig.Passes = {
	{ Id = 0, Key = "Rastro", Name = "Rastro dourado" },
	{ Id = 0, Key = "Coroa", Name = "Coroa celeste" },
} :: { Pass }

function CrewConfig.hero(index: any): (Hero, number)
	local n = if type(index) == "number" and CrewConfig.Heroes[index] then index else 1
	return CrewConfig.Heroes[n], n
end

return CrewConfig
