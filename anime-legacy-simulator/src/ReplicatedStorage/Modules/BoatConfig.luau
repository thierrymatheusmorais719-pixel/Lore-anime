--!strict
-- BoatConfig (ModuleScript) — ReplicatedStorage > Modules > BoatConfig
-- Números do barco (studs e segundos). Um barco por jogador, chamado no barqueiro de qualquer cais.

local BoatConfig = {
	Id = "Veleiro", -- nome da malha em CarMeshes
	Name = "Vento Norte",
	Length = 24,
	Width = 8.4,
	MaxSpeed = 120,
	TurboSpeed = 190, -- segurando Shift
	ReverseSpeed = 30,
	Acceleration = 45,
	TurnRate = 1.15, -- radianos por segundo
	Float = 1.1, -- altura do centro do casco acima da água
	Cooldown = 5, -- segundos entre dois pedidos de barco
	EmptyTime = 240, -- some depois deste tempo vazio
	PromptDistance = 14,
	TurboKey = Enum.KeyCode.LeftShift,
	Colors = { Color3.fromRGB(196, 52, 46), Color3.fromRGB(44, 92, 168), Color3.fromRGB(40, 132, 104), Color3.fromRGB(226, 160, 46), Color3.fromRGB(122, 70, 160) },
}

return BoatConfig
