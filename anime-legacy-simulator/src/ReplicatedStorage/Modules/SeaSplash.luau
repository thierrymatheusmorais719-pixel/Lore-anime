--!strict
-- SeaSplash (ModuleScript) — ReplicatedStorage > Modules > SeaSplash
-- Água espirrada: quedas, saltos, golpes do Kraken e o sopro da baleia. Reaproveita sempre as mesmas peças (cliente).

local TweenService = game:GetService("TweenService")
local Audio = require(script.Parent:WaitForChild("Audio"))
local WeatherConfig = require(script.Parent:WaitForChild("WeatherConfig"))

local SeaSplash = {}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- já vêm no Roblox
local DROP = "rbxasset://textures/particles/sparkles_main.dds"
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local Key, NS = NumberSequenceKeypoint.new, NumberSequence.new

type Burst = { part: BasePart, spray: ParticleEmitter, mist: ParticleEmitter }
local pool: { Burst } = {}
local nextOne = 1

local function emitter(parent: Instance, name: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = SMOKE
	e.Rate = 0
	e.LightInfluence = 1
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Parent = parent
	return e
end

local function take(): Burst
	if #pool < 14 then
		local p = Instance.new("Part")
		p.Name = "Splash"
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Parent = workspace
		local burst = { part = p, spray = emitter(p, "Spray"), mist = emitter(p, "Mist") }
		table.insert(pool, burst)
		return burst
	end
	nextOne = nextOne % #pool + 1
	return pool[nextOne]
end

local WHITE = Color3.fromRGB(240, 250, 255)
-- coluna de água: `size` = raio em studs, `count` = quantidade
function SeaSplash.at(pos: Vector3, size: number, count: number, color: Color3?)
	local b = take()
	local tint = ColorSequence.new(color or WHITE)
	local up = math.sqrt(size) * 13 -- quanto maior, mais alto
	b.part.Size = Vector3.new(size * 1.3, 0.4, size * 1.3)
	b.part.CFrame = CFrame.new(pos)
	b.spray.Color, b.mist.Color = tint, tint
	b.spray.Size = NS({ Key(0, size * 0.18), Key(0.5, size * 0.42), Key(1, size * 0.5) })
	b.spray.Transparency = NS({ Key(0, 0.15), Key(0.6, 0.45), Key(1, 1) })
	b.spray.Lifetime = NumberRange.new(up / 60, up / 36)
	b.spray.Speed = NumberRange.new(up * 0.5, up)
	b.spray.SpreadAngle = Vector2.new(24, 24)
	b.spray.Acceleration = Vector3.new(0, -62, 0)
	b.mist.Size = NS({ Key(0, size * 0.5), Key(1, size * 1.5) })
	b.mist.Transparency = NS({ Key(0, 1), Key(0.15, 0.55), Key(1, 1) })
	b.mist.Lifetime = NumberRange.new(0.9, 1.7)
	b.mist.Speed = NumberRange.new(size * 0.3, size * 0.9)
	b.mist.SpreadAngle = Vector2.new(80, 80)
	b.mist.Acceleration = Vector3.new(0, -4, 0)
	b.spray:Emit(count)
	b.mist:Emit(math.ceil(count * 0.4))
end

-- sopro da baleia: um jato fino de vapor
function SeaSplash.blow(pos: Vector3, size: number)
	local b = take()
	b.part.Size = Vector3.new(1.4, 0.2, 1.4) * size
	b.part.CFrame = CFrame.new(pos)
	b.mist.Color = ColorSequence.new(WHITE)
	b.mist.Size = NS({ Key(0, 1.4 * size), Key(0.4, 4 * size), Key(1, 8 * size) })
	b.mist.Transparency = NS({ Key(0, 0.35), Key(0.4, 0.6), Key(1, 1) })
	b.mist.Lifetime = NumberRange.new(1, 1.9)
	b.mist.Speed = NumberRange.new(16 * size, 27 * size)
	b.mist.SpreadAngle = Vector2.new(9, 9)
	b.mist.Acceleration = Vector3.new(3, -12, 0)
	b.mist:Emit(20)
end

--------------------------------------------------------------------------------
-- TOMBO DA BALEIA: toneladas de água pelos ares. Coroa em volta do corpo, colunas altas, gotas pesadas, névoa, o jato que
-- sobe no meio quando o buraco na água fecha, anéis de espuma e a chuva que cai depois. São duas armações reaproveitadas.
--------------------------------------------------------------------------------
type Giant = { base: BasePart, rain: BasePart, crown: { Attachment }, foam: ParticleEmitter, ring: ParticleEmitter, fog: ParticleEmitter, shower: ParticleEmitter, sounds: { Sound } }
local giants: { Giant } = {}
local lastGiant = 0
local FALL = -58 -- queda da água (um pouco mais lenta que a real: dá peso e tamanho)
local ROUND = 14 -- jatos da coroa

local function sheet(e: ParticleEmitter, texture: string, spread: number, shine: number)
	e.Texture = texture
	e.SpreadAngle = Vector2.new(spread, spread)
	e.LightEmission = shine
	e.Color = ColorSequence.new(WHITE)
end

local function giant(): Giant
	if #giants >= 2 then
		lastGiant = lastGiant % 2 + 1
		return giants[lastGiant]
	end
	local function ghost(name: string): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Transparency = 1
		p.Anchored = true
		p.Size = Vector3.one
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Parent = workspace
		return p
	end
	local g: Giant = { base = ghost("GiantSplash"), rain = ghost("GiantRain"), crown = {}, foam = nil :: any, ring = nil :: any, fog = nil :: any, shower = nil :: any, sounds = {} }
	for i = 1, ROUND + 2 do -- os dois últimos são as colunas do meio
		local a = Instance.new("Attachment")
		a.Name = "Jet" .. i
		a.Parent = g.base
		sheet(emitter(a, "Wall"), SMOKE, 9, 0.12) -- lençol de água branca
		sheet(emitter(a, "Drops"), DROP, 15, 0.25) -- gotas que brilham no sol
		table.insert(g.crown, a)
	end
	g.fog = emitter(g.base, "Fog")
	sheet(g.fog, SMOKE, 80, 0.05)
	g.foam = emitter(g.base, "Foam")
	sheet(g.foam, SMOKE, 6, 0.1)
	g.foam.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	g.ring = emitter(g.base, "Ring")
	sheet(g.ring, RING, 0, 0.1)
	g.ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	g.shower = emitter(g.rain, "Shower")
	sheet(g.shower, DROP, 6, 0.2)
	g.shower.EmissionDirection = Enum.NormalId.Bottom
	for i, id in ipairs({ WeatherConfig.Sounds.Rain, WeatherConfig.Sounds.Thunder[1] }) do -- chiado da água e o baque
		local s = Instance.new("Sound")
		s.SoundId = id
		s.PlaybackSpeed = if i == 1 then 0.8 else 0.55
		s.RollOffMinDistance, s.RollOffMaxDistance = 70, 700
		s.SoundGroup = Audio.Buses.Efeitos
		s.Parent = g.base
		table.insert(g.sounds, s)
	end
	table.insert(giants, g)
	return g
end

-- `size` = 1 para uma baleia de uns 40 studs; `yaw` = para onde ela está virada; `force` = 1 no tombo, menos na saída
function SeaSplash.big(pos: Vector3, size: number, yaw: number, force: number)
	local g = giant()
	local turn = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local tall = 106 * math.sqrt(size) * force -- velocidade para cima, em studs por segundo
	g.base.Size = Vector3.new(16 * size, 0.4, 34 * size)
	g.base.CFrame = turn
	local function jet(a: Attachment, speed: number, wide: number, walls: number, drops: number)
		local wall, drop = a:FindFirstChild("Wall") :: ParticleEmitter, a:FindFirstChild("Drops") :: ParticleEmitter
		local life = 2 * speed / -FALL
		wall.Acceleration, drop.Acceleration = Vector3.new(0, FALL, 0), Vector3.new(0, FALL, 0)
		wall.Speed, wall.Lifetime = NumberRange.new(speed * 0.35, speed), NumberRange.new(life * 0.55, life * 0.95)
		wall.Size = NS({ Key(0, wide * 0.5), Key(0.25, wide * 1.1), Key(0.7, wide * 1.9), Key(1, wide * 2.3) })
		wall.Transparency = NS({ Key(0, 0.05), Key(0.45, 0.12), Key(0.8, 0.5), Key(1, 1) })
		drop.Orientation, drop.Rotation, drop.RotSpeed = Enum.ParticleOrientation.VelocityParallel, NumberRange.new(0), NumberRange.new(0)
		drop.Speed, drop.Lifetime = NumberRange.new(speed * 0.6, speed * 1.3), NumberRange.new(life * 0.8, life * 1.2)
		drop.Size = NS({ Key(0, wide * 0.16), Key(1, wide * 0.09) })
		drop.Squash = NS(1.4)
		drop.Transparency = NS({ Key(0, 0), Key(0.8, 0.15), Key(1, 1) })
		wall:Emit(walls)
		drop:Emit(drops)
	end
	for i = 1, ROUND do -- coroa: um anel comprido como o corpo, abrindo para fora
		local a = i / ROUND * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local lean = math.rad(24 + (i % 3) * 7)
		local at = g.crown[i]
		at.CFrame = CFrame.fromMatrix(Vector3.new(out.X * 8 * size, 0, out.Z * 17 * size), out:Cross(Vector3.yAxis), Vector3.yAxis * math.cos(lean) + out * math.sin(lean))
		jet(at, tall * (0.62 + (i * 7 % 5) * 0.09), 7.4 * size, 13, 14)
	end
	for i = 1, 2 do -- colunas altas, uma na cabeça e outra no meio do corpo
		local at = g.crown[ROUND + i]
		at.CFrame = CFrame.new(0, 0, (if i == 1 then -11 else 5) * size) * CFrame.Angles((if i == 1 then -0.16 else 0.1), 0, 0)
		jet(at, tall * (if i == 1 then 1.2 else 1), 10 * size, 30, 24)
	end
	g.fog.Size = NS({ Key(0, 12 * size), Key(1, 34 * size) })
	g.fog.Transparency = NS({ Key(0, 1), Key(0.12, 0.35), Key(0.5, 0.65), Key(1, 1) })
	g.fog.Lifetime = NumberRange.new(2.4, 4.6)
	g.fog.Speed = NumberRange.new(8 * size, 24 * size)
	g.fog.Drag = 0.9
	g.fog.Acceleration = WeatherConfig.wind(5) - Vector3.new(0, 1.5, 0) -- a névoa vai embora com o vento
	g.fog:Emit(math.ceil(28 * force))
	g.foam.Size = NS({ Key(0, 14 * size), Key(0.3, 30 * size), Key(1, 46 * size) })
	g.foam.Transparency = NS({ Key(0, 0.15), Key(0.5, 0.5), Key(1, 1) })
	g.foam.Lifetime, g.foam.Speed = NumberRange.new(4, 7), NumberRange.new(0.05)
	g.foam:Emit(math.ceil(7 * force))
	g.ring.Size = NS({ Key(0, 16 * size), Key(1, 120 * size * force) })
	g.ring.Transparency = NS({ Key(0, 0.35), Key(0.6, 0.7), Key(1, 1) })
	g.ring.Lifetime, g.ring.Speed = NumberRange.new(2.6), NumberRange.new(0.05)
	g.ring:Emit(1)
	g.sounds[1].TimePosition = 1
	g.sounds[1].Volume, g.sounds[2].Volume = 1.6 * force, 1.3 * force
	g.sounds[1]:Play()
	g.sounds[2]:Play()
	TweenService:Create(g.sounds[1], TweenInfo.new(3.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Volume = 0 }):Play()
	task.delay(3.5, function()
		g.sounds[1]:Stop()
	end)
	if force < 0.8 then
		return
	end
	task.delay(0.5, function() -- o buraco fecha e cospe um jato reto, mais alto que tudo
		local at = g.crown[ROUND + 2]
		at.CFrame = CFrame.new(0, 0, 0)
		jet(at, tall * 1.3, 8 * size, 38, 24)
		g.ring:Emit(1)
	end)
	task.delay(1.2, function() -- a água que subiu volta como chuva grossa
		g.rain.Size = Vector3.new(58 * size, 1, 70 * size)
		g.rain.CFrame = turn * CFrame.new(0, 70 * size, 0)
		g.shower.Speed, g.shower.Acceleration = NumberRange.new(20, 34), Vector3.new(0, FALL, 0)
		g.shower.Lifetime = NumberRange.new(1, 1.35)
		g.shower.Size, g.shower.Squash = NS(0.8 * size), NS(2.4)
		g.shower.Orientation, g.shower.Rotation, g.shower.RotSpeed = Enum.ParticleOrientation.VelocityParallel, NumberRange.new(0), NumberRange.new(0)
		g.shower.Transparency = NS({ Key(0, 0.7), Key(0.3, 0.15), Key(1, 0.4) })
		g.shower.Rate = 260
	end)
	task.delay(3.4, function()
		g.shower.Rate = 0
	end)
end

-- água escorrendo do corpo no ar: um fio de gotas onde a pele passa
function SeaSplash.drip(pos: Vector3, size: number, speed: Vector3)
	local b = take()
	b.part.Size = Vector3.new(7, 5, 9) * size
	b.part.CFrame = CFrame.new(pos)
	b.spray.Color = ColorSequence.new(WHITE)
	b.spray.Size = NS({ Key(0, 1.1 * size), Key(0.5, 2.6 * size), Key(1, 3.2 * size) })
	b.spray.Transparency = NS({ Key(0, 0.35), Key(0.6, 0.65), Key(1, 1) })
	b.spray.Lifetime = NumberRange.new(0.7, 1.2)
	b.spray.Speed = NumberRange.new(0, 3)
	b.spray.SpreadAngle = Vector2.new(180, 180)
	b.spray.Acceleration = Vector3.new(speed.X, FALL * 0.8, speed.Z)
	b.spray:Emit(9)
end

return SeaSplash
