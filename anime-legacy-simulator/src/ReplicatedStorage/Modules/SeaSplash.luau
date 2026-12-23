--!strict
-- SeaSplash (ModuleScript) — ReplicatedStorage > Modules > SeaSplash
-- Água espirrada: quedas, saltos, golpes do Kraken e o sopro da baleia. Reaproveita sempre as mesmas peças (cliente).

local SeaSplash = {}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- já vem no Roblox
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

return SeaSplash
