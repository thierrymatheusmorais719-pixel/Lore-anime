--!strict
-- WeatherClient (LocalScript) — StarterPlayer > StarterPlayerScripts > WeatherClient
-- Desenha o tempo que o servidor escolheu: chuva que respeita telhados, respingos no chão e no mar, neve no pico, areia
-- nas dunas, vento, raios com trovão atrasado e sons. A luz e a névoa são misturadas com o clima da ilha (Scenery).
-- Tudo acontece só em volta da câmera, então o custo é o mesmo em qualquer tamanho de mapa.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local WeatherConfig = require(Modules:WaitForChild("WeatherConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaWaves = require(Modules:WaitForChild("SeaWaves"))
local Scenery = require(Modules:WaitForChild("Scenery"))

local V, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local TEX = "rbxasset://textures/particles/" -- já vêm no Roblox
local LIGHT = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 0.5 else 1 -- celular: metade das gotas
local random = Random.new()
local weather = WeatherConfig.get(WeatherConfig.First)

local folder = Instance.new("Folder")
folder.Name = "WeatherFx"
folder.Parent = workspace

local function ghost(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Transparency = 1
	p.Anchored, p.CastShadow = true, false
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Parent = folder
	return p
end
local function range(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

--------------------------------------------------------------------------------
-- CHUVA, NEVE E AREIA: um tabuleiro de nuvenzinhas em volta da câmera. A que tem telhado embaixo não pinga.
--------------------------------------------------------------------------------
local CELL, TOP = 30, 46
type Cell = { part: Part, x: number, z: number, open: boolean, rain: ParticleEmitter, snow: ParticleEmitter, sand: ParticleEmitter }
local cells: { Cell } = {}
for x = -2, 2 do
	for z = -2, 2 do
		if math.abs(x) + math.abs(z) < 4 then
			local part = ghost("Cloudlet", V(CELL, 1, CELL))
			local rain = Instance.new("ParticleEmitter")
			rain.Name = "Rain"
			rain.Texture = TEX .. "smoke_main.dds"
			rain.Color = ColorSequence.new(rgb(196, 214, 236))
			rain.Size = NumberSequence.new(0.62)
			rain.Squash = NumberSequence.new(3) -- fina e comprida: risco de chuva
			rain.Transparency = range(0.35, 0.5)
			rain.Orientation = Enum.ParticleOrientation.VelocityParallel
			rain.EmissionDirection = Enum.NormalId.Bottom
			rain.Speed = NumberRange.new(92, 112)
			rain.Lifetime = NumberRange.new(0.75, 0.85)
			rain.SpreadAngle = Vector2.new(1.5, 1.5)
			rain.LightInfluence = 0.7
			rain.Rate = 0
			rain.Parent = part
			local snow = Instance.new("ParticleEmitter")
			snow.Name = "Snow"
			snow.Texture = TEX .. "smoke_main.dds"
			snow.Color = ColorSequence.new(rgb(248, 251, 255))
			snow.Size = NumberSequence.new(0.42, 0.3)
			snow.Transparency = range(0.05, 0.3)
			snow.EmissionDirection = Enum.NormalId.Bottom
			snow.Speed = NumberRange.new(9, 14)
			snow.Lifetime = NumberRange.new(4.5, 5.5)
			snow.SpreadAngle = Vector2.new(24, 24)
			snow.RotSpeed = NumberRange.new(-60, 60)
			snow.LightInfluence = 0.8
			snow.Rate = 0
			snow.Parent = part
			local sand = Instance.new("ParticleEmitter")
			sand.Name = "Sand"
			sand.Texture = TEX .. "smoke_main.dds"
			sand.Color = ColorSequence.new(rgb(222, 184, 126))
			sand.Size = range(7, 13)
			sand.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.82), NumberSequenceKeypoint.new(1, 1) })
			sand.EmissionDirection = Enum.NormalId.Bottom
			sand.Speed = NumberRange.new(12, 20)
			sand.Lifetime = NumberRange.new(2.4, 3.4)
			sand.Rotation = NumberRange.new(0, 360)
			sand.LightInfluence = 1
			sand.Rate = 0
			sand.Parent = part
			table.insert(cells, { part = part, x = x * CELL, z = z * CELL, open = true, rain = rain, snow = snow, sand = sand })
		end
	end
end

local cast = RaycastParams.new()
cast.FilterType = Enum.RaycastFilterType.Exclude
cast.FilterDescendantsInstances = { folder }

local splashes: { { part: Part, ring: ParticleEmitter, drop: ParticleEmitter } } = {}
for i = 1, 10 do
	local part = ghost("Splash", V(1, 0.1, 1))
	local ring = Instance.new("ParticleEmitter")
	ring.Name = "Ring"
	ring.Texture = TEX .. "explosion01_shockwave_main.dds"
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular -- deitado no chão
	ring.Color = ColorSequence.new(rgb(214, 228, 244))
	ring.Size = range(0.15, 1.5)
	ring.Transparency = range(0.45, 1)
	ring.Speed = NumberRange.new(0.02)
	ring.Lifetime = NumberRange.new(0.28, 0.4)
	ring.LightInfluence = 0.8
	ring.Rate = 0
	ring.Parent = part
	local drop = Instance.new("ParticleEmitter")
	drop.Name = "Drop"
	drop.Texture = TEX .. "smoke_main.dds"
	drop.Color = ColorSequence.new(rgb(214, 228, 244))
	drop.Size = range(0.22, 0.08)
	drop.Transparency = range(0.25, 0.8)
	drop.Speed = NumberRange.new(4, 8)
	drop.SpreadAngle = Vector2.new(50, 50)
	drop.Acceleration = V(0, -40, 0)
	drop.Lifetime = NumberRange.new(0.2, 0.34)
	drop.LightInfluence = 0.8
	drop.Rate = 0
	drop.Parent = part
	splashes[i] = { part = part, ring = ring, drop = drop }
end

--------------------------------------------------------------------------------
-- SONS
--------------------------------------------------------------------------------
local function sound(name: string, id: string, looped: boolean): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Looped = looped
	s.Volume = 0
	s.Parent = SoundService
	return s
end
local rainSound = sound("RainLoop", WeatherConfig.Sounds.Rain, true)
local muffle = Instance.new("EqualizerSoundEffect") -- debaixo de telhado a chuva fica abafada
muffle.HighGain, muffle.MidGain, muffle.LowGain = 0, 0, 0
muffle.Parent = rainSound
local thunders: { Sound } = {}
for i, id in ipairs(WeatherConfig.Sounds.Thunder) do
	thunders[i] = sound("Thunder" .. i, id, false)
end

--------------------------------------------------------------------------------
-- RAIOS: a hora e o lugar saem do relógio do servidor, então todos veem o mesmo raio
--------------------------------------------------------------------------------
local flash = Instance.new("ColorCorrectionEffect")
flash.Name = "LightningFlash"
flash.Parent = Lighting

local function bolt(from: Vector3, to: Vector3, width: number, steps: number, parent: Instance)
	local last = from
	local spread = (to - from).Magnitude * 0.055
	for i = 1, steps do
		local at = from:Lerp(to, i / steps)
		if i < steps then
			at += V(random:NextNumber(-1, 1), random:NextNumber(-0.4, 0.4), random:NextNumber(-1, 1)) * spread
		end
		local p = Instance.new("Part")
		p.Name = "Bolt"
		p.Material = Enum.Material.Neon
		p.Color = rgb(224, 232, 255)
		p.Anchored, p.CastShadow = true, false
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Size = V(width, width, (at - last).Magnitude + width * 0.4)
		p.CFrame = CFrame.lookAt((at + last) / 2, at)
		p.Parent = parent
		if width > 1.6 and i > 1 and i < steps - 1 and random:NextNumber() < 0.45 then -- galho
			local side = V(random:NextNumber(-1, 1), -random:NextNumber(0.4, 1), random:NextNumber(-1, 1)).Unit
			bolt(at, at + side * (to - from).Magnitude * 0.3, width * 0.45, 5, parent)
		end
		last = at
	end
end

local function strike(slot: number, camera: Vector3)
	local dice = Random.new(slot)
	if dice:NextNumber() > WeatherConfig.LightningChance then
		return
	end
	local a, d = dice:NextNumber(0, 2 * math.pi), dice:NextNumber(420, 1300)
	-- quadras de 600 studs: jogadores próximos veem o raio no mesmo lugar
	local base = V(math.round(camera.X / 600) * 600, SeaConfig.Water, math.round(camera.Z / 600) * 600)
	local ground = base + V(math.cos(a) * d, 0, math.sin(a) * d)
	local holder = Instance.new("Folder")
	holder.Name = "Lightning"
	holder.Parent = folder
	bolt(ground + V(dice:NextNumber(-120, 120), 520, dice:NextNumber(-120, 120)), ground, 3.2, 13, holder)
	-- clarão suave em dois pulsos (sem piscar forte na tela)
	task.spawn(function()
		for _, power in ipairs({ 0.16, 0.09 }) do
			flash.Brightness = power
			TweenService:Create(flash, TweenInfo.new(0.32, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
			task.wait(0.14)
		end
		for _, p in ipairs(holder:GetChildren()) do
			TweenService:Create(p, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		end
		task.wait(0.32)
		holder:Destroy()
	end)
	local distance = (ground - camera).Magnitude
	task.delay(distance / WeatherConfig.ThunderSpeed, function()
		local s = thunders[dice:NextInteger(1, #thunders)]
		s.Volume = math.clamp(1 - distance / 2200, 0.25, 0.9)
		s.PlaybackSpeed = dice:NextNumber(0.8, 1)
		s:Play()
	end)
end

--------------------------------------------------------------------------------
-- TROCA DE TEMPO
--------------------------------------------------------------------------------
local calmWave = workspace.Terrain.WaterWaveSize
local function change(slow: boolean)
	weather = WeatherConfig.get(workspace:GetAttribute("Weather"))
	Scenery.setWeather(weather, if slow then 10 else 0.5)
	workspace.GlobalWind = WeatherConfig.wind(weather.Wind)
	TweenService:Create(workspace.Terrain, TweenInfo.new(if slow then 20 else 1), { WaterWaveSize = math.min(1, calmWave * weather.Waves ^ 2) }):Play()
end
workspace:GetAttributeChangedSignal("Weather"):Connect(function()
	change(true)
end)
change(false)

local power = 0 -- chuva de agora: sobe e desce devagar
local shelter = 0
local scan, splashClock, nextSplash, lastSlot = 0, 0, 1, 0
RunService.Heartbeat:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	power += math.clamp(weather.Rain - power, -dt / 9, dt / 9)
	local style = Scenery.current()
	local snowing, sandy = style == "Neve", style == "Dunas"
	local always = if snowing then 0.35 else 0 -- no pico sempre cai uma nevinha
	local fall = math.max(power, always)

	if weather.Lightning and power > 0.5 then
		local slot = workspace:GetServerTimeNow() // WeatherConfig.LightningSlot
		if slot ~= lastSlot then
			lastSlot = slot
			strike(slot, eye)
		end
	end

	scan += dt
	if scan > 0.15 then
		local covered = workspace:Raycast(eye, V(0, 90, 0), cast) ~= nil
		shelter += ((if covered then 1 else 0) - shelter) * math.min(1, scan * 5)
		scan = 0
		local wet = power > 0.02 and not snowing and not sandy
		if wet and not rainSound.IsPlaying then
			rainSound:Play()
		elseif not wet and rainSound.IsPlaying then
			rainSound:Stop()
		end
		rainSound.Volume = if wet then (0.15 + power * 0.5) * (1 - shelter * 0.45) else 0
		muffle.HighGain, muffle.MidGain = -22 * shelter, -7 * shelter
		if fall > 0.02 then
			local wind = WeatherConfig.wind(weather.Wind)
			local look = camera.CFrame.LookVector * V(1, 0, 1)
			local center = eye + look * 26 -- mais gotas para onde se olha
			for _, c in ipairs(cells) do
				-- a nuvem fica contra o vento, para a gota chegar no lugar certo
				local ground = center + V(c.x, 0, c.z)
				local lean = if snowing then wind * 1.4 else wind * 0.42
				local top = ground + V(0, TOP, 0) - lean
				c.part.CFrame = CF(top)
				-- começa bem alto: telhado, copa ou pedra entre a nuvem e a altura dos olhos segura a chuva
				local hit = workspace:Raycast(ground + V(0, 90, 0), V(0, -88, 0), cast)
				c.open = hit == nil
				local rate = if c.open then fall * LIGHT else 0
				c.rain.Rate = if snowing or sandy then 0 else rate * 95
				c.rain.Acceleration = lean * 2.4
				c.snow.Rate = if snowing then rate * 34 else 0
				c.snow.Acceleration = wind * 0.5
				c.sand.Rate = if sandy then rate * 5 else 0
				c.sand.Acceleration = wind * 1.6
			end
		else
			for _, c in ipairs(cells) do
				c.rain.Rate, c.snow.Rate, c.sand.Rate = 0, 0, 0
			end
		end
	end

	-- respingos: onde a gota realmente bate (chão, telhado ou onda)
	if power > 0.05 and not snowing and not sandy then
		splashClock += dt * power * LIGHT * 70
		local count = math.min(4, splashClock // 1)
		splashClock -= splashClock // 1
		for _ = 1, count do
			local a, d = random:NextNumber(0, 6.28), 4 + 52 * math.sqrt(random:NextNumber())
			local from = eye + camera.CFrame.LookVector * V(1, 0, 1) * 18 + V(math.cos(a) * d, 60, math.sin(a) * d)
			local hit = workspace:Raycast(from, V(0, -150, 0), cast)
			if hit then
				local at = hit.Position
				if hit.Material == Enum.Material.Water and SeaWaves.On then
					at = V(at.X, SeaConfig.Water + SeaWaves.height(at.X, at.Z, workspace:GetServerTimeNow()), at.Z)
				end
				local s = splashes[nextSplash]
				nextSplash = nextSplash % #splashes + 1
				s.part.CFrame = CF(at + V(0, 0.08, 0))
				s.ring:Emit(1)
				s.drop:Emit(2)
			end
		end
	end
end)
