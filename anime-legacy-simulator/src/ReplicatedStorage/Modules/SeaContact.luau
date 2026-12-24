--!strict
-- SeaContact (ModuleScript) — ReplicatedStorage > Modules > SeaContact
-- O encontro do corpo com a água (cliente): espuma em volta de quem corta a superfície, água jogada pela frente quando vai
-- depressa e gotas escorrendo de quem acabou de sair. Também diz ao SeaWaves onde a água deve se afastar do corpo.

local SeaWaves = require(script.Parent:WaitForChild("SeaWaves"))

local SeaContact = {}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- já vêm no Roblox
local DROP = "rbxasset://textures/particles/sparkles_main.dds"
local WHITE = Color3.fromRGB(240, 250, 255)
local Key, NS = NumberSequenceKeypoint.new, NumberSequence.new
local RANGE = 330 -- studs da câmera
local FLAT = Vector3.new(1, 0, 1)

type Touch = { part: BasePart, sides: { ParticleEmitter }, bow: ParticleEmitter, drops: ParticleEmitter, last: Vector3, speed: number, wet: number }
local touches: { [any]: Touch } = {}

local function emitter(parent: Instance, name: string, texture: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = texture
	e.Color = ColorSequence.new(WHITE)
	e.LightInfluence = 1
	e.Rate = 0
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = parent
	return e
end

local function make(length: number, width: number, at: Vector3): Touch
	local p = Instance.new("Part")
	p.Name = "SeaContact"
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Size = Vector3.new(width * 0.7, 0.2, length * 0.55)
	local function spot(name: string, offset: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = offset
		a.Parent = p
		return a
	end
	local sides = {}
	for side = -1, 1, 2 do -- espuma deitada, uma linha de cada lado do corpo; fica para trás e vira rastro
		for _, z in ipairs({ -0.2, 0.18 }) do
			local e = emitter(spot("Side", Vector3.new(side * width * 0.42, 0.15, z * length)), "Foam", SMOKE)
			e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			e.Size = NS({ Key(0, width * 0.22), Key(0.3, width * 0.5), Key(1, width * 0.95) })
			e.Transparency = NS({ Key(0, 1), Key(0.12, 0.35), Key(0.5, 0.65), Key(1, 1) })
			e.Lifetime, e.Speed = NumberRange.new(1.3, 2.4), NumberRange.new(0.06)
			e.RotSpeed = NumberRange.new(-14, 14)
			table.insert(sides, e)
		end
	end
	local bow = emitter(spot("Bow", Vector3.new(0, 0.1, -length * 0.3)), "Spray", SMOKE)
	bow.Size = NS({ Key(0, width * 0.14), Key(1, width * 0.6) })
	bow.Transparency = NS({ Key(0, 0.3), Key(0.5, 0.6), Key(1, 1) })
	bow.Lifetime, bow.Speed = NumberRange.new(0.4, 0.8), NumberRange.new(5, 5 + width * 1.4)
	bow.SpreadAngle, bow.Acceleration = Vector2.new(50, 50), Vector3.new(0, -46, 0)
	local drops = emitter(p, "Drops", DROP)
	drops.Size = NS({ Key(0, 0.34), Key(1, 0.16) })
	drops.Transparency = NS({ Key(0, 0.1), Key(0.8, 0.3), Key(1, 1) })
	drops.Lifetime, drops.Speed = NumberRange.new(0.5, 0.9), NumberRange.new(0, 2)
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	drops.Rotation = NumberRange.new(0)
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.Acceleration = Vector3.new(0, -58, 0)
	p.Parent = workspace
	return { part = p, sides = sides, bow = bow, drops = drops, last = at, speed = 0, wet = 0 }
end

function SeaContact.drop(key: any)
	local t = touches[key]
	touches[key] = nil
	SeaWaves.Bodies[key] = nil
	if t then
		t.part:Destroy()
	end
end

-- chame a cada quadro. `sea` = altura da água ali; `low`/`high` = quanto o corpo desce e sobe a partir do centro
function SeaContact.touch(key: any, cf: CFrame, length: number, width: number, low: number, high: number, sea: number, dt: number)
	local camera = workspace.CurrentCamera
	local p = cf.Position
	if not camera or (camera.CFrame.Position - p).Magnitude > RANGE then
		if touches[key] then
			SeaContact.drop(key)
		end
		return
	end
	local t = touches[key]
	local top, bottom = p.Y + high, p.Y - low
	if not t then
		if top < sea - 1 then
			return -- fundo: nada a mostrar
		end
		t = make(length, width, p)
		touches[key] = t
	end
	local speed = ((p - t.last) * FLAT).Magnitude / math.max(dt, 1 / 240)
	t.last = p
	t.speed += (math.min(speed, 200) - t.speed) * math.min(1, dt * 5)
	-- 1 quando a superfície passa bem no meio do corpo, 0 quando ele está todo dentro ou todo fora
	local cut = math.clamp((top - sea) / (high * 0.6), 0, 1) * math.clamp((sea - bottom) / (low * 0.6), 0, 1)
	local air = bottom > sea
	t.wet = if top > sea + high * 0.4 then (if cut > 0 then 1 else math.max(0, t.wet - dt * 0.7)) else 0
	local look = cf.LookVector * FLAT
	look = if look.Magnitude > 0.05 then look.Unit else -Vector3.zAxis
	local spot = if air then p else Vector3.new(p.X, sea, p.Z)
	t.part.CFrame = CFrame.lookAt(spot, spot + look)
	local fast = math.clamp(t.speed / 30, 0, 1)
	for _, e in ipairs(t.sides) do
		e.Rate = cut * (3 + 9 * fast)
	end
	t.bow.Rate = cut * math.max(0, fast - 0.2) * 34
	t.drops.Rate = t.wet * (if air then 60 else 16)
	if cut > 0.05 then -- a água se afasta do corpo e faz um degrau na frente dele
		local body = SeaWaves.Bodies[key]
		if not body then
			body = { X = 0, Z = 0, LookX = 0, LookZ = 0, Length = length, Width = width, Depth = 0, Bow = 0 }
			SeaWaves.Bodies[key] = body
		end
		body.X, body.Z, body.LookX, body.LookZ = p.X, p.Z, look.X, look.Z
		body.Depth, body.Bow = cut * math.min(1.6, width * 0.14), cut * fast
	else
		SeaWaves.Bodies[key] = nil
	end
end

return SeaContact
