--!strict
-- CameraFov (ModuleScript) — ReplicatedStorage > Modules > CameraFov
-- Um lugar só para o campo de visão: corrida, esquiva, carga e soco de câmera se somam, e no fim volta sempre ao valor original.
-- Enquanto a câmera de cinema (CameraCine) ou a viagem do vazio (VoidTravel) manda, este módulo espera. Roda só no CLIENTE.

local RunService = game:GetService("RunService")
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local VoidTravel = require(script.Parent:WaitForChild("VoidTravel"))

local Olhar = require(script.Parent:WaitForChild("Olhar"))

local Ajustes = require(script.Parent:WaitForChild("Ajustes"))
local CameraFov = {}
type Layer = { goal: number, now: number, speed: number }
local layers: { [string]: Layer } = {}
local base: number? = nil -- o valor de antes de qualquer efeito; nil = nada ligado
local kick, kickFrom, kickAt, kickTime = 0, 0, 0, 1

-- o campo de visão sem efeitos
function CameraFov.rest(): number
	local camera = workspace.CurrentCamera
	return base or (if CameraCine.Active then CameraCine.RestFov elseif camera and not Olhar.At then camera.FieldOfView else 70)
end

-- efeito que fica ligado (corrida, carga). offset = 0 desliga; speed = rapidez da transição
function CameraFov.set(name: string, offset: number, speed: number?)
	if Ajustes.calm() then
		offset = 0
	end
	local layer = layers[name]
	if not layer then
		if offset == 0 then
			return
		end
		layer = { goal = 0, now = 0, speed = 8 }
		layers[name] = layer
	end
	(layer :: Layer).goal = offset
	;(layer :: Layer).speed = speed or 8
	base = CameraFov.rest()
	CameraCine.Base = base
end

-- soco de câmera: abre de uma vez e volta em `time` segundos
function CameraFov.punch(amount: number, time: number)
	if Ajustes.calm() then
		return
	end
	base = CameraFov.rest()
	CameraCine.Base = base
	kickFrom, kick, kickAt, kickTime = kick, amount, os.clock(), time
end

local function punchNow(): number
	local t = os.clock() - kickAt
	if t < 0.08 then
		return kickFrom + (kick - kickFrom) * (t / 0.08)
	end
	return kick * (1 - math.clamp((t - 0.08) / kickTime, 0, 1)) ^ 4 -- quartica: volta rápido e assenta devagar
end

RunService.RenderStepped:Connect(function(dt: number)
	local rest = base
	local camera = workspace.CurrentCamera
	if not rest or not camera or CameraCine.Active or VoidTravel.Active or Olhar.At then
		return
	end
	local total, alive = 0, false
	for name, layer in pairs(layers) do
		layer.now += (layer.goal - layer.now) * (1 - math.exp(-dt * layer.speed))
		if layer.goal == 0 and math.abs(layer.now) < 0.05 then
			layers[name] = nil
		else
			total += layer.now
			alive = true
		end
	end
	local punch = punchNow()
	if math.abs(punch) > 0.02 or os.clock() - kickAt < 0.08 then
		total += punch
		alive = true
	else
		kick = 0
	end
	camera.FieldOfView = math.clamp(rest + total, 20, 118)
	if not alive then
		camera.FieldOfView = rest
		base = nil
		CameraCine.Base = nil
	end
end)

return CameraFov
