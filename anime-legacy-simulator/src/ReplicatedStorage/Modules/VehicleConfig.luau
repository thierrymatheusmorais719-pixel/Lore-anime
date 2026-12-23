--!strict
-- VehicleConfig (ModuleScript) — ReplicatedStorage > Modules > VehicleConfig
-- Todos os números dos carros. Nada aqui depende dos poderes nem do combate.

local VehicleConfig = {}

export type Vehicle = {
	Id: string,
	Name: string,
	Body: "Compacto" | "Esportivo" | "Picape",
	Length: number,
	Width: number,
	WheelRadius: number,
	Axle: number, -- do centro do carro até cada eixo
	Track: number, -- do centro do carro até o meio da roda
	Belt: number, -- altura das portas, a partir do chão
	Height: number, -- altura total
	Seat: Vector3, -- banco do motorista (X = lado, Y = altura do chão, Z = para trás)
	PassengerSeat: Vector3,
	MaxSpeed: number, -- studs por segundo
	ReverseSpeed: number,
	Acceleration: number, -- studs/s²
	BrakePower: number,
	SteerAngle: number, -- graus, parado
	SteerAngleFast: number, -- graus, na velocidade máxima
	Grip: number, -- 1 = normal; maior = derrapa menos
	SuspensionRest: number, -- curso da mola (studs)
	SuspensionDamping: number, -- 0.3 mole, 0.8 firme
	Colors: { Color3 },
}

local rgb = Color3.fromRGB
VehicleConfig.Vehicles = {
	{ Id = "Brisa", Name = "Brisa", Body = "Compacto", Length = 15.6, Width = 8, WheelRadius = 1.5, Axle = 4.75, Track = 3.45, Belt = 3.75, Height = 6.5,
		Seat = Vector3.new(-1.75, 1.6, 0.3), PassengerSeat = Vector3.new(1.75, 1.6, 0.3), MaxSpeed = 80, ReverseSpeed = 28, Acceleration = 34, BrakePower = 70,
		SteerAngle = 34, SteerAngleFast = 8, Grip = 1.5, SuspensionRest = 1.6, SuspensionDamping = 0.55, Colors = { rgb(240, 190, 70), rgb(92, 170, 190), rgb(232, 232, 226) } },
	{ Id = "Cometa", Name = "Cometa", Body = "Esportivo", Length = 18.7, Width = 9.6, WheelRadius = 1.65, Axle = 6.02, Track = 4.2, Belt = 3.6, Height = 4.95,
		Seat = Vector3.new(0, 0.9, -1), PassengerSeat = Vector3.new(2.1, 0.9, 2.4), MaxSpeed = 125, ReverseSpeed = 32, Acceleration = 52, BrakePower = 95,
		SteerAngle = 32, SteerAngleFast = 6, Grip = 1.9, SuspensionRest = 1.3, SuspensionDamping = 0.7, Colors = { rgb(200, 30, 44), rgb(40, 44, 56) } },
	{ Id = "Bigorna", Name = "Bigorna", Body = "Picape", Length = 19.6, Width = 9, WheelRadius = 2, Axle = 6.05, Track = 3.95, Belt = 4.75, Height = 7.7,
		Seat = Vector3.new(-1.9, 2.4, -0.3), PassengerSeat = Vector3.new(1.9, 2.4, -0.3), MaxSpeed = 72, ReverseSpeed = 26, Acceleration = 30, BrakePower = 65,
		SteerAngle = 34, SteerAngleFast = 8, Grip = 1.6, SuspensionRest = 2, SuspensionDamping = 0.5, Colors = { rgb(58, 104, 84), rgb(150, 84, 52) } },
} :: { Vehicle }

VehicleConfig.ReturnTime = 60 -- segundos vazio e fora da vaga até o carro voltar
VehicleConfig.PromptDistance = 11
VehicleConfig.EnterKey = Enum.KeyCode.T -- E, F, R, Q, X e G são dos poderes
VehicleConfig.HandbrakeKey = Enum.KeyCode.LeftShift

function VehicleConfig.get(id: any): Vehicle?
	for _, v in ipairs(VehicleConfig.Vehicles) do
		if v.Id == id then
			return v
		end
	end
	return nil
end

return VehicleConfig
