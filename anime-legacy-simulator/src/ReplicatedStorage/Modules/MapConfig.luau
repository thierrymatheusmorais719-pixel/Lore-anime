--!strict
-- MapConfig (ModuleScript) — ReplicatedStorage > Modules > MapConfig
-- Mapas extras (além das 4 ilhas). Cada um vira uma pasta em Workspace.Maps.<Id>, separada em
-- Terrain, Structures, Props, Spawns e Vehicles. Para mudar tamanho, ruas ou ligar/desligar carros, mexa só aqui.

local MapConfig = {}

export type Map = {
	Id: string,
	Name: string,
	Center: Vector3,
	Pitch: number, -- distância entre os centros de duas ruas vizinhas (studs)
	Road: number, -- largura da rua
	Sidewalk: number, -- largura da calçada
	Layout: { string }, -- uma letra por quadra: T torres, B tijolinho, S casas, P praça, G garagem, M mercado
	VehiclesEnabled: boolean, -- só nestes mapas aparecem carros
	GateIsland: string, -- ilha onde fica o portão que leva a este mapa
	GateOffset: Vector3, -- lugar do portão, a partir do centro da ilha
}

MapConfig.Maps = {
	{
		Id = "PortoAurora",
		Name = "Porto Aurora",
		Center = Vector3.new(1050, 0, 1350),
		Pitch = 136,
		Road = 44,
		Sidewalk = 9,
		Layout = {
			"TBTS",
			"BPGT",
			"TMTB",
			"STBT",
		},
		VehiclesEnabled = true,
		GateIsland = "Vila",
		GateOffset = Vector3.new(-104, 0, -30),
	},
} :: { Map }

function MapConfig.get(id: string): Map?
	for _, map in ipairs(MapConfig.Maps) do
		if map.Id == id then
			return map
		end
	end
	return nil
end

-- metade do lado da cidade (do centro até o fim da última rua)
function MapConfig.half(map: Map): number
	return (#map.Layout * map.Pitch + map.Road) / 2
end

return MapConfig
