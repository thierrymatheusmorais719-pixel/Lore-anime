--!strict
-- CrewConfig (ModuleScript) — ReplicatedStorage > Modules > CrewConfig
-- Tripulação: os três personagens que o jogador escolhe na tela inicial, as duas artes de cada um (teclas J e U) e os passes da
-- loja. Servidor e cliente leem daqui, então o desenho do golpe e a área do dano são sempre os mesmos.

export type Hero = { Name: string, Style: string, Tag: string, Color: Color3, Shape: "Round" | "Lane", Moves: { [string]: { Name: string, Label: string, Icon: string } } }
export type Art = { Id: string, Slot: string, Key: Enum.KeyCode, Cooldown: number, Multiplier: number, Delay: number, Push: number, Kind: string }
export type Pass = { Id: number, Key: string, Name: string }

local CrewConfig = {}
local rgb = Color3.fromRGB

CrewConfig.Heroes = {
	{ Name = "KAORI", Style = "Chama solar", Tag = "Fire", Color = rgb(255, 121, 64), Shape = "Round",
		Moves = { Arte = { Name = "Órbita", Label = "Órbita", Icon = "☀️" }, Final = { Name = "Supernova", Label = "Supernova", Icon = "🔆" } } },
	{ Name = "NILO", Style = "Gelo abissal", Tag = "Ice", Color = rgb(89, 217, 255), Shape = "Round",
		Moves = { Arte = { Name = "Prisma", Label = "Prisma", Icon = "💎" }, Final = { Name = "Geada", Label = "Geada", Icon = "❄️" } } },
	{ Name = "YUNA", Style = "Trovão violeta", Tag = "Storm", Color = rgb(199, 144, 255), Shape = "Lane",
		Moves = { Arte = { Name = "Fagulha", Label = "Fagulha", Icon = "⚡" }, Final = { Name = "Tempestade", Label = "Tempestade", Icon = "🌩️" } } },
} :: { Hero }

CrewConfig.Colors = { rgb(255, 121, 64), rgb(89, 217, 255), rgb(199, 144, 255) } -- cor da faixa, escolhida à parte

CrewConfig.Arts = {
	{ Id = "Arte", Slot = "J", Key = Enum.KeyCode.J, Cooldown = 5, Multiplier = 5, Delay = 0.24, Push = 5, Kind = "skill" },
	{ Id = "Final", Slot = "U", Key = Enum.KeyCode.U, Cooldown = 11, Multiplier = 12, Delay = 0.62, Push = 12, Kind = "ult" },
} :: { Art }
CrewConfig.FreezeTime = 1.1 -- segundos que o gelo do NILO segura um inimigo comum

-- para vender um passe: crie o Game Pass na página do seu jogo e troque o 0 pelo número dele. Com 0 aparece "Indisponível".
-- São só enfeites: nenhum dá força.
CrewConfig.Passes = {
	{ Id = 0, Key = "Rastro", Name = "Rastro dourado" },
	{ Id = 0, Key = "Coroa", Name = "Coroa celeste" },
} :: { Pass }

function CrewConfig.art(id: any): Art?
	for _, art in ipairs(CrewConfig.Arts) do
		if art.Id == id then
			return art
		end
	end
	return nil
end

function CrewConfig.hero(index: any): (Hero, number)
	local n = if type(index) == "number" and CrewConfig.Heroes[index] then index else 1
	return CrewConfig.Heroes[n], n
end

-- onde a arte acerta. Round: círculo em `center`; Lane: faixa de `from` até `to`, com `radius` para cada lado
function CrewConfig.area(hero: number, art: Art, from: Vector3, dir: Vector3): (Vector3, Vector3, number)
	local big = art.Id == "Final"
	local to = from + dir * (if big then 42 else 26)
	if hero == 1 then
		return to, from + dir * 8, if big then 23 else 15
	elseif hero == 2 then
		return to, from + dir * (if big then 21 else 12), if big then 22 else 14
	end
	return to, to, if big then 10 else 6
end

return CrewConfig
