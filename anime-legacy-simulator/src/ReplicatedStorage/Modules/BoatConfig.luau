--!strict
-- BoatConfig (ModuleScript) — ReplicatedStorage > Modules > BoatConfig
-- Números dos barcos (studs e segundos). Um barco por jogador, chamado no barqueiro de qualquer cais.
-- Para criar outro barco: uma malha em CarMeshes com o mesmo Id e mais um item em BoatConfig.Boats.

export type Spot = { At: Vector3, Action: string?, Foot: Vector3? } -- Foot: onde fica o botão, se o banco for longe (gávea)
export type Block = { Name: string, Size: Vector3, At: Vector3, Dark: boolean?, Ramp: boolean? } -- peças de colisão
export type Boat = {
	Id: string, -- nome da malha em CarMeshes
	Name: string,
	Key: Enum.KeyCode, -- tecla no barqueiro
	About: string, -- frase do menu
	Length: number,
	Width: number,
	MaxSpeed: number,
	TurboSpeed: number, -- segurando Shift
	ReverseSpeed: number,
	Acceleration: number,
	TurnRate: number, -- radianos por segundo
	Lean: number, -- quanto deita na curva
	Rock: number, -- balanço próprio, além das ondas
	Float: number, -- altura do centro do casco acima da água
	Hull: Vector3, -- caixa principal (flutua e bate nas pedras)
	Seats: { Spot }, -- o primeiro é o de quem pilota; medidos a partir da linha d'água
	Blocks: { Block },
	Creature: string?, -- montaria viva: espécie desenhada pelo MountClient em vez de um casco
	Size: number?, -- tamanho da espécie
	Leap: { Height: number, Time: number, Every: number, MinSpeed: number }?, -- salto para fora da água
}

local V, T, G = Vector3.new, Enum.KeyCode.T, Enum.KeyCode.G

local BoatConfig = {
	Cooldown = 5, -- segundos entre dois pedidos de barco
	EmptyTime = 240, -- some depois deste tempo vazio
	PromptDistance = 14,
	MenuKey = Enum.KeyCode.B, -- abre o menu Barcos
	DockReach = 240, -- com um cais a esta distância o barco encosta nele
	SummonReach = 170, -- sem cais: até onde procura água livre
	TurboKey = Enum.KeyCode.LeftShift,
	Colors = { Color3.fromRGB(196, 52, 46), Color3.fromRGB(44, 92, 168), Color3.fromRGB(40, 132, 104), Color3.fromRGB(226, 160, 46), Color3.fromRGB(122, 70, 160) },
	Boats = {
		{ Id = "Veleiro", Name = "Vento Norte", Key = T, About = "Veleiro leve: rápido e ágil nas curvas.", Length = 24, Width = 8.4, MaxSpeed = 120, TurboSpeed = 190, ReverseSpeed = 30, Acceleration = 45, TurnRate = 1.15, Lean = 0.16, Rock = 1, Float = 1.1,
			Hull = V(6.7, 1.8, 20.6),
			Seats = { { At = V(0, 2.1, 8) }, { At = V(-2.2, 2.1, 3.4) }, { At = V(2.2, 2.1, 3.4) }, { At = V(0, 2.1, -6) } },
			Blocks = {
				{ Name = "Side", Size = V(0.6, 3, 19.2), At = V(-3.9, 1.8, 0.8) }, { Name = "Side", Size = V(0.6, 3, 19.2), At = V(3.9, 1.8, 0.8) },
				{ Name = "Stern", Size = V(7.6, 3.4, 0.6), At = V(0, 2, 10.3), Dark = true },
			} },
		{ Id = "Navio", Name = "Corvo do Mar", Key = G, About = "Navio pirata: grande, firme e com gávea.", Length = 45, Width = 14, MaxSpeed = 105, TurboSpeed = 170, ReverseSpeed = 24, Acceleration = 30, TurnRate = 0.75, Lean = 0.1, Rock = 0.6, Float = 1,
			Hull = V(12, 4.4, 38), -- o topo da caixa é o convés
			Seats = { { At = V(0, 9.9, 13.8) }, { At = V(-3, 3.8, -4) }, { At = V(3, 3.8, 1.6) }, { At = V(-3, 3.8, 4.4) }, { At = V(-2.2, 5.3, -16.5) }, { At = V(2.2, 5.3, -16.5) }, { At = V(3.4, 9.9, 17) },
				{ At = V(0, 35.4, -0.2), Action = "Subir na gávea", Foot = V(0, 5.5, -0.3) } },
			Blocks = {
				{ Name = "Side", Size = V(0.7, 5.6, 26), At = V(-6.7, 2.9, -3.4) }, { Name = "Side", Size = V(0.7, 5.6, 26), At = V(6.7, 2.9, -3.4) },
				{ Name = "Foredeck", Size = V(11.4, 1.5, 9), At = V(0, 3.95, -14.1) }, { Name = "Bow", Size = V(9, 4.6, 0.8), At = V(0, 4.7, -20.2), Dark = true },
				{ Name = "Quarterdeck", Size = V(12.4, 6.1, 13.4), At = V(0, 6.25, 15.7) },
				{ Name = "Rail", Size = V(0.6, 3.6, 13), At = V(-6, 11.1, 15.8), Dark = true }, { Name = "Rail", Size = V(0.6, 3.6, 13), At = V(6, 11.1, 15.8), Dark = true },
				{ Name = "Rail", Size = V(11.6, 3.6, 0.6), At = V(0, 11.1, 22.3), Dark = true }, { Name = "Rail", Size = V(8.8, 2.6, 0.5), At = V(-1.7, 10.6, 9), Dark = true },
				{ Name = "Stairs", Size = V(2.7, 6.1, 6.2), At = V(4.6, 6.25, 5.9), Ramp = true },
				{ Name = "Mast", Size = V(1.2, 26, 1.2), At = V(0, 16, -13), Dark = true }, { Name = "Mast", Size = V(1.6, 30, 1.6), At = V(0, 18, -1.5), Dark = true },
				{ Name = "Mast", Size = V(1.1, 24, 1.1), At = V(0, 21, 15.4), Dark = true },
			} },
	} :: { Boat },
	-- montarias do mar: usam a mesma física e as mesmas conferências dos barcos (BoatService), mas quem aparece é um bicho vivo.
	-- A altura dos bancos vem da sela (tools/fauna/selas.py) vezes o Size.
	Mounts = {
		{ Id = "MontariaBaleia", Name = "Baleia-jubarte", Key = T, About = "Gigante mansa: leva dois, corre e salta para fora da água.", Length = 58, Width = 13, MaxSpeed = 95, TurboSpeed = 160, ReverseSpeed = 14, Acceleration = 34, TurnRate = 0.9, Lean = 0.2, Rock = 0.5,
			Float = -1, Hull = V(8, 7, 40), Creature = "Baleia", Size = 1.1, Leap = { Height = 25, Time = 2.3, Every = 7, MinSpeed = 45 },
			Seats = { { At = V(0, 4.15, -5.7), Action = "Montar" }, { At = V(0, 3.5, 0.9) } }, Blocks = {} },
	} :: { Boat },
	LeapKey = Enum.KeyCode.E, -- salto da montaria
}

local byId: { [string]: Boat } = {}
for _, list in ipairs({ BoatConfig.Boats, BoatConfig.Mounts }) do
	for _, boat in ipairs(list) do
		byId[boat.Id] = boat
	end
end

function BoatConfig.find(id: any): Boat?
	return byId[id]
end

-- ficha de um barco (pelo Id ou pelo modelo que está no mundo)
function BoatConfig.get(of: any): Boat
	local id = if typeof(of) == "Instance" then of:GetAttribute("VehicleId") else of
	return byId[id] or BoatConfig.Boats[1]
end

return BoatConfig
