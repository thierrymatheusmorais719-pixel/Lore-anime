--!strict
-- WeatherClient (LocalScript) — StarterPlayer > StarterPlayerScripts > World > WeatherClient
-- Desenha o tempo que o servidor escolheu: chuva que respeita telhados, respingos no chão e no mar, neve no pico, areia
-- nas dunas, vento, raios (canal quebrado com galhos, descargas repetidas e clarão nas nuvens) com trovão atrasado e sons. A luz e a névoa são misturadas com o clima da ilha (Scenery).
-- Tudo acontece só em volta da câmera, então o custo é o mesmo em qualquer tamanho de mapa.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Ajustes = require(Modules:WaitForChild("Ajustes"))
local Audio = require(Modules:WaitForChild("Audio"))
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

-- NEVE DE CHÃO: oito nascentes baixas em volta da câmera. O vento vem em rajadas: riscos de neve correm rente ao chão e um véu branco passa devagar mais atrás
type Drift = { part: Part, a: number, far: number, open: boolean, streak: ParticleEmitter, veil: ParticleEmitter }
local drifts: { Drift } = {}
for i = 1, if LIGHT < 1 then 5 else 8 do
	local part = ghost("Drift", V(26, 0.4, 26))
	local function blow(name: string, props: { [string]: any }): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Texture = TEX .. "smoke_main.dds"
		e.Color = ColorSequence.new(rgb(206, 220, 242), rgb(232, 240, 252)) -- mais azul que o chão, senão some no branco
		e.LightInfluence = 0.85
		e.Rate = 0
		for key, value in pairs(props) do
			(e :: any)[key] = value
		end
		e.Parent = part
		return e
	end
	drifts[i] = { part = part, a = i * 2.4, far = 14 + i * 7, open = false, streak = blow("Streak", { Size = range(2.4, 6.5), Squash = NumberSequence.new(-1.3), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.25), NumberSequenceKeypoint.new(1, 1) }),
		Speed = NumberRange.new(1, 3), Lifetime = NumberRange.new(0.9, 1.6), SpreadAngle = Vector2.new(20, 20) }),
		veil = blow("Veil", { Size = range(16, 30), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.68), NumberSequenceKeypoint.new(1, 1) }),
		Speed = NumberRange.new(0.5, 2), Lifetime = NumberRange.new(4, 6), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-6, 6), SpreadAngle = Vector2.new(30, 30) }) }
end
local driftTurn, blowing = 0, false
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
	s.SoundGroup = Audio.Buses.Efeitos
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

local WHITE, GLOW = rgb(236, 240, 255), rgb(128, 156, 255)
local ZIG = 0.15 -- quanto o canal entorta, em relação ao comprimento

-- caminho quebrado de um raio: parte ao meio várias vezes, cada vez com um desvio menor
local function zigzag(from: Vector3, to: Vector3, times: number): { Vector3 }
	local points = { from, to }
	local bend = (to - from).Magnitude * ZIG
	for _ = 1, times do
		local finer = { points[1] }
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			table.insert(finer, (a + b) / 2 + V(random:NextNumber(-1, 1), random:NextNumber(-0.35, 0.35), random:NextNumber(-1, 1)) * bend)
			table.insert(finer, b)
		end
		points, bend = finer, bend * 0.52
	end
	return points
end

type Stroke = { part: BasePart, main: boolean, at: number } -- at: quando acende, de 0 (nuvem) a 1 (chão)
type Halo = { beam: Beam, at: number, full: number }

local function pin(holder: Part, at: Vector3): Attachment -- o suporte não gira: a posição local é só a diferença
	local a = Instance.new("Attachment")
	a.Position = at - holder.Position
	a.Parent = holder
	return a
end

-- desenha um canal: núcleo branco e fino que afina até a ponta, com brilho azulado em volta
local function channel(points: { Vector3 }, width: number, from: number, to: number, main: boolean, holder: Part, strokes: { Stroke }, halos: { Halo })
	local n = #points - 1
	local last: Attachment? = nil
	for i = 1, n do
		local a, b = points[i], points[i + 1]
		local k = i / n
		local w = width * (if main then 1 - 0.35 * k else 1 - 0.8 * k)
		local p = Instance.new("Part")
		p.Name = "Bolt"
		p.Material = Enum.Material.Neon
		p.Color = WHITE
		p.Transparency = 1
		p.Anchored, p.CastShadow = true, false
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Size = V(w, w, (b - a).Magnitude + w * 0.5)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
		p.Parent = holder
		table.insert(strokes, { part = p, main = main, at = from + (to - from) * k })
		if i % 2 == 0 or not main then
			continue -- o brilho acompanha de dois em dois trechos; os galhos usam só um
		end
		local start = last or pin(holder, a)
		local finish = pin(holder, points[math.min(i + 2, n + 1)])
		last = finish
		local beam = Instance.new("Beam")
		beam.Name = "Halo"
		beam.Texture = TEX .. "smoke_main.dds"
		beam.Attachment0, beam.Attachment1 = start, finish
		beam.FaceCamera, beam.Segments = true, 1
		beam.Width0, beam.Width1 = width * 9, width * 9
		beam.Color = ColorSequence.new(GLOW)
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 2.5
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = holder
		table.insert(halos, { beam = beam, at = from + (to - from) * k, full = 0.72 })
	end
end

local function cloudGlow(at: Vector3, eye: Vector3, holder: Part, halos: { Halo }) -- a nuvem acende por dentro
	local side = ((at - eye) * V(1, 0, 1)).Unit:Cross(Vector3.yAxis)
	for i, size in ipairs({ 420, 210 }) do
		local a, b = pin(holder, at - side * size * 0.8), pin(holder, at + side * size * 0.8)
		local beam = Instance.new("Beam")
		beam.Name = "CloudGlow"
		beam.Texture = TEX .. "smoke_main.dds"
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera, beam.Segments = true, 1
		beam.Width0, beam.Width1 = size, size
		beam.Color = ColorSequence.new(if i == 1 then GLOW else WHITE)
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 1, 0, 1.6
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = holder
		table.insert(halos, { beam = beam, at = 0, full = if i == 1 then 0.62 else 0.5 })
	end
end

local function impact(ground: Vector3) -- clarão, faíscas e vapor onde o raio bate
	local spot = ghost("LightningHit", V(1, 1, 1))
	spot.CFrame = CF(ground + V(0, 1, 0))
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = GLOW, 60, 12
	light.Parent = spot
	TweenService:Create(light, TweenInfo.new(0.5), { Brightness = 0 }):Play()
	local function burst(name: string, texture: string, color: Color3, count: number, change: (ParticleEmitter) -> ())
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Rate, e.Texture, e.Color = name, 0, TEX .. texture, ColorSequence.new(color)
		e.EmissionDirection = Enum.NormalId.Top
		change(e)
		e.Parent = spot
		e:Emit(count)
	end
	burst("Flare", "sparkles_main.dds", WHITE, 2, function(e)
		e.Size, e.Transparency = range(34, 10), range(0, 1)
		e.Speed, e.Lifetime = NumberRange.new(0.01), NumberRange.new(0.22, 0.4)
		e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, 4
	end)
	burst("Sparks", "sparkles_main.dds", rgb(255, 232, 190), 26, function(e)
		e.Size, e.Transparency = range(1.1, 0.2), range(0, 0.6)
		e.Speed, e.Lifetime, e.SpreadAngle = NumberRange.new(26, 70), NumberRange.new(0.5, 1.1), Vector2.new(70, 70)
		e.Acceleration, e.LightEmission, e.LightInfluence = V(0, -80, 0), 1, 0
	end)
	burst("Steam", "smoke_main.dds", rgb(196, 204, 220), 12, function(e)
		e.Size, e.Transparency = range(5, 20), range(0.55, 1)
		e.Speed, e.Lifetime, e.SpreadAngle = NumberRange.new(5, 18), NumberRange.new(1.2, 2.4), Vector2.new(40, 40)
		e.Drag, e.LightInfluence = 2, 1
	end)
	task.delay(2.6, function()
		spot:Destroy()
	end)
end

local function strike(slot: number, camera: Vector3)
	local dice = Random.new(slot)
	if dice:NextNumber() > weather.Lightning then
		return
	end
	local near, far = WeatherConfig.LightningNear, WeatherConfig.LightningFar
	local a, d = dice:NextNumber(0, 2 * math.pi), near + (far - near) * dice:NextNumber() ^ 1.5
	-- quadras de 600 studs: jogadores próximos veem o raio no mesmo lugar
	local base = V(math.round(camera.X / 600) * 600, SeaConfig.Water, math.round(camera.Z / 600) * 600)
	local ground = base + V(math.cos(a) * d, 0, math.sin(a) * d)
	local gap = (ground - camera) * V(1, 0, 1)
	if gap.Magnitude < near then -- nunca em cima de quem joga
		ground += (if gap.Magnitude > 1 then gap.Unit else V(1, 0, 0)) * (near - gap.Magnitude)
	end
	local sheet = dice:NextNumber() < WeatherConfig.SheetChance
	local hit = if sheet then nil else workspace:Raycast(ground + V(0, 400, 0), V(0, -450, 0), cast) -- topo de árvore, telhado, morro ou mar
	if hit then
		ground = hit.Position
	end
	local top = V(ground.X, SeaConfig.Water + 560, ground.Z) + V(dice:NextNumber(-150, 150), 0, dice:NextNumber(-150, 150))
	local holder = ghost("Lightning", V(1, 1, 1))
	holder.CFrame = CF(top)
	local strokes: { Stroke }, halos: { Halo } = {}, {}
	cloudGlow(top, camera, holder, halos)
	if not sheet then
		local main = zigzag(top, ground, 5)
		channel(main, 2.1, 0, 1, true, holder, strokes, halos)
		local down = ground - top
		local branches = 0
		for i = 5, #main - 5 do
			if branches < 7 and random:NextNumber() < 0.34 then
				branches += 1
				local k = i / #main
				local out = V(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)).Unit
				local tip = main[i] + (down.Unit * random:NextNumber(0.55, 1) + out * random:NextNumber(0.5, 0.95)) * down.Magnitude * random:NextNumber(0.14, 0.34) * (1.1 - k * 0.6)
				local fork = zigzag(main[i], tip, 3)
				channel(fork, 0.95, k, k + 0.3, false, holder, strokes, halos)
				if random:NextNumber() < 0.6 then -- galho do galho
					local from = fork[4]
					local twig = from + (tip - from).Magnitude * (down.Unit * 0.7 + V(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * 0.7)
					channel(zigzag(from, twig, 2), 0.5, k + 0.12, k + 0.35, false, holder, strokes, halos)
				end
			end
		end
	end
	local distance = (ground - camera).Magnitude
	local glare = (if sheet then 0.07 else 0.2 * math.clamp(1.25 - distance / 1400, 0.4, 1)) * math.min(Ajustes.flash(), if GuiService.ReducedMotionEnabled then 0.4 else 1)
	-- o raio desce da nuvem, estoura no chão e repica no mesmo canal; os galhos só brilham na primeira descarga
	local LEADER, PULSES = 0.09, { { 0, 1 }, { 0.13, 0.62 }, { 0.27, 0.8 } }
	local started, struck, pulse = os.clock(), false, 0
	local run: RBXScriptConnection
	run = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t > 0.95 then
			run:Disconnect()
			holder:Destroy()
			flash.Brightness = 0
			return
		end
		local reach = t / LEADER
		local since = t - LEADER
		local bright = 0.45 -- descendo, ainda fraco
		if since >= 0 then
			if not struck then
				struck = true
				if hit and distance < 1100 then
					impact(ground)
				end
			end
			bright = 0
			for i, p in ipairs(PULSES) do
				local age = since - p[1]
				if age >= 0 then
					bright = math.max(bright, p[2] * math.exp(-age * (if i == #PULSES then 5 else 13)))
					pulse = math.max(pulse, i)
				end
			end
			flash.Brightness = glare * bright
		end
		for _, s in ipairs(strokes) do
			local power = if reach < s.at then 0 elseif s.main then bright elseif pulse > 1 then bright * 0.25 else bright * 0.85
			s.part.Transparency = 1 - math.clamp(power * 1.5, 0, 1)
		end
		for _, h in ipairs(halos) do
			h.beam.Transparency = NumberSequence.new(1 - (1 - h.full) * (if reach < h.at then 0 else bright))
		end
	end)
	task.delay(distance / WeatherConfig.ThunderSpeed, function()
		local s = thunders[dice:NextInteger(1, #thunders)]
		s.Volume = math.clamp(1.1 - distance / 1700, 0.25, 1) * (if sheet then 0.6 else 1)
		s.PlaybackSpeed = math.clamp(1.05 - distance / 3600, 0.7, 1) * dice:NextNumber(0.92, 1.05) -- longe: mais grave
		s:Play()
	end)
end

--------------------------------------------------------------------------------
-- TROCA DE TEMPO
--------------------------------------------------------------------------------
local function change(slow: boolean)
	weather = WeatherConfig.get(workspace:GetAttribute("Weather"))
	Scenery.setWeather(weather, if slow then 10 else 0.5)
	workspace.GlobalWind = WeatherConfig.wind(weather.Wind)
	TweenService:Create(workspace.Terrain, TweenInfo.new(if slow then 20 else 1), { WaterWaveSize = math.min(1, SeaConfig.Ripple * weather.Waves ^ 2) }):Play()
end
workspace:GetAttributeChangedSignal("Weather"):Connect(function()
	change(true)
end)
change(false)

local Olhar = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Olhar"))
local power = 0 -- chuva de agora: sobe e desce devagar
local shelter = 0
local scan, splashClock, nextSplash, lastSlot = 0, 0, 1, 0
RunService.Heartbeat:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = Olhar.of(camera)
	power += math.clamp(weather.Rain - power, -dt / 9, dt / 9)
	local style = Scenery.current()
	local snowing, sandy = style == "Neve", style == "Dunas"
	local always = if snowing then 0.35 else 0 -- no pico sempre cai uma nevinha
	local fall = math.max(power, always)

	if weather.Lightning > 0 and power > 0.35 then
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
		local wet = power > 0.02 and not Olhar.At and not snowing and not sandy
		if wet and not rainSound.IsPlaying then
			rainSound:Play()
		elseif not wet and rainSound.IsPlaying then
			rainSound:Stop()
		end
		rainSound.Volume = if wet then (0.15 + power * 0.5) * (1 - shelter * 0.45) else 0
		muffle.HighGain, muffle.MidGain = -22 * shelter, -7 * shelter
		if snowing then
			blowing = true
			-- a força da rajada sai do relógio do servidor: todo mundo sente a mesma
			local now = workspace:GetServerTimeNow() % 3600
			local gust = math.clamp(math.sin(now * 0.55) * 0.6 + math.sin(now * 0.21 + 1) * 0.6, 0, 1)
			local air = WeatherConfig.wind(math.max(weather.Wind, 9))
			driftTurn = driftTurn % #drifts + 1
			local d = drifts[driftTurn] -- uma por vez: um raio só a cada passada
			local look = camera.CFrame.LookVector * V(1, 0, 1)
			local spot = eye + look * 20 + V(math.cos(d.a), 0, math.sin(d.a)) * d.far
			local hit = workspace:Raycast(spot + V(0, 30, 0), V(0, -90, 0), cast)
			d.open = hit ~= nil and hit.Position.Y > SeaConfig.Water
			if hit then
				d.part.CFrame = CF(hit.Position + V(0, 0.7, 0))
			end
			for _, each in ipairs(drifts) do
				each.streak.Rate = if each.open then (8 + 34 * gust) * LIGHT * (1 - shelter) else 0
				each.streak.Acceleration = air * (1.4 + 2.4 * gust)
				each.veil.Rate = if each.open then (1 + 1.4 * math.max(gust, power)) * LIGHT * (1 - shelter) else 0
				each.veil.Acceleration = air * 0.22
			end
		elseif blowing then
			blowing = false
			for _, each in ipairs(drifts) do
				each.streak.Rate, each.veil.Rate = 0, 0
			end
		end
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
				c.rain.Rate = if snowing or sandy then 0 else rate * 160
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
