--!strict
-- VoidTravel (ModuleScript) — ReplicatedStorage > Modules > VoidTravel
-- A viagem para dentro do vazio, para quem está dentro da expansão do Infinito Celeste: o campo de visão prende a respiração,
-- estica cada vez mais rápido até quase 120 graus enquanto as estrelas viram riscos passando pelos lados, e estoura em branco
-- na chegada. Quem ligou "menos movimento" no Roblox pula a viagem.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local kit = Vfx.kit
local TEX = kit.TEX

local VoidTravel = { Active = false, Time = 1.9, Peak = 119 }
local NAME = "VoidTravel"
local LAND = 1.1 -- segundos até o campo de visão voltar ao normal
local WHITE = Color3.new(1, 1, 1)

-- quanto do caminho já foi (0 a 1): quase parado no começo, arrancando no fim
local function rush(k: number): number
	return k ^ 2.6
end

function VoidTravel.fov(base: number, t: number): number
	local time = VoidTravel.Time
	if t < 0.22 then -- aperta antes de arrancar
		return base - 10 * math.sin(t / 0.22 * math.pi / 2)
	elseif t < time then
		return base - 10 + (VoidTravel.Peak - base + 10) * rush((t - 0.22) / (time - 0.22))
	end
	local back = math.clamp((t - time) / LAND, 0, 1)
	return base + (VoidTravel.Peak - base) * (1 - back) ^ 3.2
end

function VoidTravel.stop(base: number)
	if VoidTravel.Active then
		VoidTravel.Active = false
		RunService:UnbindFromRenderStep(NAME)
		local camera = workspace.CurrentCamera
		if camera then
			camera.FieldOfView = base
		end
	end
end

-- `alive()` diz se o domínio continua aberto; `arrive()` é chamado no estouro branco
function VoidTravel.play(base: number, alive: () -> boolean, arrive: () -> ())
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if GuiService.ReducedMotionEnabled then
		arrive()
		return
	end
	VoidTravel.stop(base)
	VoidTravel.Active = true
	local time = VoidTravel.Time
	-- a fonte dos riscos anda na frente da câmera e atira as estrelas para trás dela
	local far = kit.anchor(camera.CFrame, time + 1, Vector3.new(84, 56, 0.2))
	local tunnel: { ParticleEmitter } = {}
	for i, tone in ipairs({ WHITE, Color3.fromRGB(150, 200, 255), Color3.fromRGB(196, 120, 255) }) do
		table.insert(tunnel, kit.emitter(far, TEX.glow, tone, { Rate = 0, EmissionDirection = Enum.NormalId.Back, SpreadAngle = Vector2.new(3, 3), Lifetime = NumberRange.new(0.35, 0.6), Speed = NumberRange.new(70, 130), Rotation = NumberRange.new(0),
			Size = kit.seq(0, 0.1, 0.3, 0.5, 1, 0.8), Squash = kit.seq(0, 2, 0.4, 9, 1, 14), Orientation = Enum.ParticleOrientation.VelocityParallel, Transparency = kit.seq(0, 1, 0.15, 0.1, 1, 0.2), LightEmission = 1, Brightness = 4, ZOffset = i * 0.1 }))
	end
	local veil = kit.emitter(far, TEX.energy, Color3.fromRGB(110, 70, 255), { Rate = 0, EmissionDirection = Enum.NormalId.Back, SpreadAngle = Vector2.new(14, 14), Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(40, 70),
		Size = kit.seq(0, 3, 1, 14), Transparency = kit.seq(0, 1, 0.3, 0.72, 1, 1), Brightness = 2, RotSpeed = NumberRange.new(-40, 40) }) -- véus de nebulosa
	local rings: { ParticleEmitter } = {} -- as paredes do túnel: anéis de energia que nascem longe e passam por fora da tela
	for i, tone in ipairs({ Color3.fromRGB(120, 70, 255), Color3.fromRGB(80, 170, 255) }) do
		table.insert(rings, kit.emitter(kit.at(far), if i == 1 then TEX.vortex else TEX.energy, tone, { Rate = 0, EmissionDirection = Enum.NormalId.Back, SpreadAngle = Vector2.zero, Lifetime = NumberRange.new(0.5), Speed = NumberRange.new(56),
			Size = kit.seq(0, 2, 0.5, 26, 1, 60), Transparency = kit.seq(0, 1, 0.25, 0.45, 0.8, 0.6, 1, 1), RotSpeed = NumberRange.new(120), LightEmission = 1, Brightness = 2 }))
	end
	local door = kit.emitter(kit.at(far), TEX.glow, WHITE, { Rate = 20, Lifetime = NumberRange.new(0.14), Speed = NumberRange.new(0), Size = NumberSequence.new(0.6), Transparency = kit.seq(0, 0.15, 1, 0.5), LightEmission = 1, Brightness = 5 }) -- a luz no fim do túnel
	local t0, landed = os.clock(), false
	local step = 0
	RunService:BindToRenderStep(NAME, Enum.RenderPriority.Camera.Value + 8, function()
		local t = os.clock() - t0
		if not alive() or t > time + LAND then
			for _, e in ipairs(tunnel) do
				e.Enabled = false
			end
			for _, e in ipairs(rings) do
				e.Enabled = false
			end
			veil.Enabled, door.Enabled = false, false
			VoidTravel.stop(base)
			return
		end
		camera.FieldOfView = math.clamp(VoidTravel.fov(base, t), 20, 120)
		local k = math.clamp(t / time, 0, 1)
		local speed = rush(k)
		far.CFrame = camera.CFrame * CFrame.new(0, 0, -38)
		local on = t < time
		for _, e in ipairs(tunnel) do
			e.Rate = if on then 25 + 330 * speed else 0
			e.TimeScale = 0.35 + 0.65 * speed
		end
		for _, e in ipairs(rings) do
			e.Rate = if on then 2 + 12 * speed else 0
		end
		veil.Rate = if on then 4 + 14 * speed else 0
		local now = math.floor(k * 12)
		if now ~= step then
			step = now
			door.Size = NumberSequence.new(0.6 + 26 * speed ^ 2)
		end
		if on then -- o corpo treme com a velocidade
			camera.CFrame *= CFrame.Angles(math.noise(t * 17, 3) * 0.02 * speed, math.noise(t * 19, 9) * 0.02 * speed, math.noise(t * 9, 5) * 0.07 * speed)
		elseif not landed then
			landed = true
			door.Enabled = false
			arrive()
		end
	end)
end

return VoidTravel
