--!strict
-- VehiclePhysics (ModuleScript) — ReplicatedStorage > Modules > VehiclePhysics
-- A física do carro: em cada roda, um raio para baixo mede o chão e vira força de mola, tração e aderência.
-- `forces` é conta pura (dá para testar fora do Roblox). `apply` lê o carro e entrega as forças aos 4 VectorForce.
-- Quem dirige roda isto no próprio computador; quando o motorista sai, o servidor roda até o carro parar.

local VehicleConfig = require(script.Parent:WaitForChild("VehicleConfig"))

local VehiclePhysics = {}

export type Input = { throttle: number, steer: number, handbrake: boolean } -- steer em radianos, + = direita
export type Cast = (origin: Vector3, direction: Vector3) -> (number?, Vector3?)

local SAG = 0.35 -- quanto da mola o peso do carro ocupa, parado

-- Pontos das molas no chassi: 1 e 2 na frente (esquerda, direita), 3 e 4 atrás
function VehiclePhysics.mounts(cfg: VehicleConfig.Vehicle): { Vector3 }
	local x, z = cfg.Width / 2 - 0.7, cfg.Length * 0.31
	return { Vector3.new(-x, -0.3, -z), Vector3.new(x, -0.3, -z), Vector3.new(-x, -0.3, z), Vector3.new(x, -0.3, z) }
end

-- altura do centro do chassi acima do chão, com o carro parado
function VehiclePhysics.rideHeight(cfg: VehicleConfig.Vehicle): number
	return 0.3 + cfg.SuspensionRest * (1 - SAG) + cfg.WheelRadius
end

-- ângulo das rodas da frente: menor em alta velocidade, para o carro não rodar
function VehiclePhysics.steerAngle(cfg: VehicleConfig.Vehicle, steer: number, speed: number): number
	local k = math.clamp(math.abs(speed) / cfg.MaxSpeed, 0, 1)
	return math.rad(cfg.SteerAngle + (cfg.SteerAngleFast - cfg.SteerAngle) * math.sqrt(k)) * math.clamp(steer, -1, 1)
end

function VehiclePhysics.forces(cfg: VehicleConfig.Vehicle, cf: CFrame, centerOfMass: Vector3, velocity: Vector3, spin: Vector3, mass: number, gravity: number, input: Input, cast: Cast): ({ Vector3 }, { number })
	local forces, lengths = {}, {}
	local up = cf.UpVector
	local quarter = mass / 4
	local reach = cfg.SuspensionRest + cfg.WheelRadius
	local stiffness = quarter * gravity / (cfg.SuspensionRest * SAG)
	local damping = 2 * cfg.SuspensionDamping * math.sqrt(stiffness * quarter)
	for i, mount in ipairs(VehiclePhysics.mounts(cfg)) do
		local origin = cf:PointToWorldSpace(mount)
		local distance, normal = cast(origin, up * -reach)
		if not distance or not normal then
			forces[i], lengths[i] = Vector3.zero, cfg.SuspensionRest
			continue
		end
		local front = i <= 2
		local pointVelocity = velocity + spin:Cross(origin - centerOfMass)
		-- mola + amortecedor (só empurra, nunca puxa)
		local compression = reach - distance
		local load = math.clamp(stiffness * compression - damping * pointVelocity:Dot(up), 0, quarter * gravity * 3.5)
		-- direção da roda, deitada no chão
		local heading = if front then cf * CFrame.Angles(0, -input.steer, 0) else cf
		local forward = heading.LookVector
		forward = (forward - normal * forward:Dot(normal)).Unit
		local right = forward:Cross(normal)
		local speed = pointVelocity:Dot(forward)
		-- motor, ré e freio
		local push: number
		if input.handbrake and not front then
			push = -math.clamp(speed, -1, 1) * cfg.BrakePower
		elseif math.abs(input.throttle) < 0.05 then
			push = -math.clamp(speed / 4, -1, 1) * 9 -- sem acelerar, vai parando
		elseif input.throttle * speed < -3 then
			push = -math.clamp(speed, -1, 1) * cfg.BrakePower -- pedal contrário = freio
		else
			local top = if input.throttle > 0 then cfg.MaxSpeed else cfg.ReverseSpeed
			push = input.throttle * cfg.Acceleration * math.clamp((1 - math.abs(speed) / top) * 4, 0, 1)
		end
		-- aderência: segura o carro de lado, até o limite do pneu
		local slip = -pointVelocity:Dot(right) * quarter * 12
		local grip = cfg.Grip * load * (if input.handbrake and not front then 0.4 else 1)
		local tyre = forward * (push * quarter) + right * slip
		if tyre.Magnitude > grip then
			tyre = tyre.Unit * grip
		end
		forces[i] = up * load + tyre
		lengths[i] = math.clamp(distance - cfg.WheelRadius, 0, cfg.SuspensionRest)
	end
	return forces, lengths
end

-- Raio que ignora o próprio carro e quem estiver nele
function VehiclePhysics.caster(ignore: { Instance }): Cast
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local function cast(origin: Vector3, direction: Vector3): (number?, Vector3?)
		local hit = workspace:Raycast(origin, direction, params)
		if hit then
			return (hit.Position - origin).Magnitude, hit.Normal
		end
		return nil, nil
	end
	return cast :: any
end

function VehiclePhysics.apply(car: Model, cfg: VehicleConfig.Vehicle, input: Input, cast: Cast)
	local chassis = car.PrimaryPart
	if not chassis then
		return
	end
	local forces = VehiclePhysics.forces(cfg, chassis.CFrame, chassis.AssemblyCenterOfMass, chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity,
		chassis.AssemblyMass, workspace.Gravity, input, cast)
	for i, force in ipairs(forces) do
		local actuator = chassis:FindFirstChild("Suspension" .. i) :: VectorForce?
		if actuator then
			actuator.Force = force
		end
	end
end

return VehiclePhysics
