--!strict
-- VfxRugido (ModuleScript) — ReplicatedStorage > Modules > VfxRugido
-- O RUGIDO da Kurama quando ela é chamada: o som sai da boca em ondas de ar que abrem em cone, com o bafo quente, brasas e riscos de vento; o chão na
-- frente dela é varrido e treme. Na tela do dono a câmera abre até 100 de campo de visão e volta macia quando ela fecha a boca.
-- Só desenho e câmera, no CLIENTE.

local K = require(script.Parent:WaitForChild("LutaKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local CameraFov = require(script.Parent:WaitForChild("CameraFov"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit, Formas, V, CF, ANG, rand = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand
local rad = math.rad

local VfxRugido = {}
VfxRugido.Fov = 100 -- campo de visão do dono enquanto ela ruge
VfxRugido.Shake = 0.55 -- tremor: leve

-- uma onda de ar: nasce do tamanho da boca, corre para a frente e abre, cada vez mais fina
local function wave(from: Vector3, dir: Vector3, size: number, reach: number, color: Color3, time: number, roll: number)
	local frame = CFrame.lookAt(from, from + dir)
	local host = kit.anchor(frame, time + 0.1)
	local body = VfxMalha.new("Sopro" .. math.random(1, 2), frame, V(1, 1, 1), { Color = color:Lerp(Color3.new(1, 1, 1), 0.3), Life = time + 0.2, Alpha = 0.25, Matte = true }) -- o ar empurrado, com volume
	local hoop = Formas.hoop(host, ANG(rad(90), 0, roll), size, size * rand(0.08, 0.14), color, 0.35)
	local spin = rand(-2, 2)
	task.spawn(function()
		Formas.animate(time, function(t)
			local k = 1 - (1 - t) ^ 1.9
			local wide = 0.5 + 5.6 * k
			host.CFrame = frame * CF(0, 0, -reach * k)
			hoop.size(wide)
			hoop.fade((1 - t) ^ 1.3)
			if body then
				local w = size * wide
				body.move(host.CFrame * ANG(0, 0, roll + spin * t), V(w, w, w * (1.5 - 0.7 * t)))
				body.part.Transparency = 0.25 + 0.75 * t ^ 1.1
			end
		end)
	end)
end

-- `mouth` = onde está a boca agora; `way` = para onde ela aponta; `ground` = altura do chão; `tall` = altura do bicho; `alive` = ainda está em campo
function VfxRugido.play(mouth: () -> Vector3, way: () -> Vector3, ground: number, tall: number, time: number, color: Color3, pale: Color3, mine: boolean, alive: () -> boolean)
	local at = mouth()
	local size, rich = tall * 0.13, Graphics.Current.Effects >= 0.6
	Audio.play("RugidoRaposa", 1, 1, if mine then nil else at)
	local host = kit.anchor(CFrame.lookAt(at, at + way()), time + 2)
	local spout = kit.at(host)
	local cone = Vector2.new(16, 16)
	local breath = kit.emitter(spout, kit.TEX.smoke, color:Lerp(pale, 0.4), { Rate = if rich then 26 else 12, Lifetime = NumberRange.new(0.7, 1.2), Speed = NumberRange.new(tall * 0.9, tall * 1.5), Drag = 1.4, EmissionDirection = Enum.NormalId.Front, SpreadAngle = cone,
		Size = kit.seq(0, size * 0.6, 1, size * 3), Rotation = NumberRange.new(-180, 180), RotSpeed = NumberRange.new(-50, 50), Transparency = kit.seq(0, 0.35, 0.3, 0.6, 1, 1), LightEmission = 0.4, LightInfluence = 0.5 })
	local streaks = kit.emitter(spout, kit.TEX.glow, color:Lerp(pale, 0.3), { Rate = if rich then 60 else 24, Lifetime = NumberRange.new(0.3, 0.55), Speed = NumberRange.new(tall * 1.6, tall * 2.7), EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(24, 24),
		Size = kit.seq(0, size * 0.2, 0.3, size * 0.5, 1, 0), Squash = kit.seq(0, 4, 1, 7), Rotation = NumberRange.new(0), Orientation = Enum.ParticleOrientation.VelocityParallel, Transparency = kit.seq(0, 0.5, 0.5, 0.3, 1, 1), LightEmission = 1, Brightness = 2 })
	local embers = kit.emitter(spout, kit.TEX.glow, color, { Rate = if rich then 34 else 12, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(tall * 0.5, tall * 1.1), Drag = 1, Acceleration = V(0, -14, 0), EmissionDirection = Enum.NormalId.Front,
		SpreadAngle = Vector2.new(30, 30), Size = kit.seq(0, size * 0.2, 1, 0), LightEmission = 1, Brightness = 4 })
	kit.light(host, color, 60, time, true).Brightness = 2.4
	if mine then
		CameraFov.set("Rugido", VfxRugido.Fov - CameraFov.rest(), 5)
		CameraCine.earthquake(VfxRugido.Shake, time + 0.5)
	end
	local start, due, swept, n = os.clock(), 0, 0, 0
	while alive() and os.clock() - start < time do
		local t = os.clock() - start
		local dir = way()
		at = mouth()
		host.CFrame = CFrame.lookAt(at, at + dir)
		if t >= due then -- as ondas saem em rajadas, nunca iguais
			n += 1
			due = t + (if n % 4 == 0 then 0.2 else rand(0.075, 0.12))
			wave(at + dir * size * 0.6, dir, size * rand(0.8, 1.15), tall * rand(1, 1.5), if n % 2 == 0 then color else pale, rand(0.55, 0.8), rand(0, 6))
		end
		if t >= swept then -- o chão na frente dela é varrido em leque
			swept = t + 0.24
			local flat = (dir * V(1, 0, 1)).Unit
			local far = tall * rand(0.35, 1.1)
			local spot = Formas.land(at * V(1, 0, 1) + V(0, ground, 0) + CFrame.Angles(0, rand(-0.55, 0.55), 0) * flat * far, 30)
			kit.dust(spot, tall * 0.2, kit.soil(spot).color)
			if n % 2 == 0 then
				kit.debris(spot, tall * 0.1, 6, 44, 1.8)
			end
		end
		task.wait()
	end
	breath.Enabled, streaks.Enabled, embers.Enabled = false, false, false
	if mine then
		CameraFov.set("Rugido", 0, 2.6)
	end
end

return VfxRugido
