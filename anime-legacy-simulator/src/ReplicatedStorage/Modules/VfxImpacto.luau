--!strict
-- VfxImpacto (ModuleScript) — ReplicatedStorage > Modules > VfxImpacto
-- A batida do meteoro, sem fogo: o chão se parte e voa em pedaços para todos os lados, uma parede de poeira corre rente ao chão e
-- uma coluna de poeira sobe do buraco. Cor e material são os do chão daquele lugar. Roda só no CLIENTE.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local kit = Vfx.kit
local TEX = kit.TEX
local V, rand = Vector3.new, Formas.rand
local TAU = 2 * math.pi
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local VfxImpacto = {}
export type Soil = { color: Color3, material: Enum.Material }

-- guarda a cor do chão ANTES da batida (depois só há o buraco)
function VfxImpacto.soil(ground: Vector3): Soil
	return kit.soil(ground)
end

type Bit = { part: BasePart, skin: BasePart?, half: number, at: Vector3, v: Vector3, spin: Vector3, turn: CFrame, low: number, dust: ParticleEmitter? }

-- placas grandes, blocos médios e pedrinhas. As placas levam junto a camada de cima do chão
local function pieces(ground: Vector3, radius: number, soil: Soil, low: boolean)
	local list: { Bit } = {}
	local dirt = Color3.fromRGB(104, 80, 58):Lerp(soil.color, 0.35)
	local count = if low then 28 else 84
	for i = 1, count do
		local kind = if i % 6 == 0 then 1 elseif i % 2 == 0 then 2 else 3
		local s = radius * (if kind == 1 then rand(0.13, 0.22) elseif kind == 2 then rand(0.055, 0.1) else rand(0.02, 0.045))
		local a = i * 2.39996 + rand(-0.2, 0.2)
		local dir = V(math.cos(a), 0, math.sin(a))
		local size = if kind == 1 then V(s * 1.3, s * 0.5, s * rand(0.9, 1.4)) else V(s, s * rand(0.6, 1), s * rand(0.7, 1.3))
		local at = ground + dir * radius * rand(0.12, 0.5) + V(0, 1, 0)
		local part = kit.solid(Enum.PartType.Block, if kind == 3 then Enum.Material.Slate else Enum.Material.Ground, dirt:Lerp(BLACK, rand(0, 0.35)), size, CFrame.new(at), 5)
		part.CastShadow = kind == 1
		local skin: BasePart? = nil
		if kind == 1 and kit.stony() then -- pedra esculpida: leva a cor do chão, sem a tampa reta de grama
			part.Material, part.Color = soil.material, soil.color:Lerp(BLACK, rand(0.05, 0.3))
		elseif kind == 1 then
			skin = kit.solid(Enum.PartType.Block, soil.material, soil.color, V(size.X * 1.02, size.Y * 0.28, size.Z * 1.02), part.CFrame, 5)
		end
		local dust: ParticleEmitter? = nil
		if kind == 1 and not low then -- rastro de terra
			dust = kit.emitter(kit.at(part), TEX.smoke, dirt:Lerp(WHITE, 0.3), { Rate = 16, Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(0, 2), Size = kit.seq(0, s * 0.8, 1, s * 2), Transparency = kit.seq(0, 0.35, 1, 1), LightEmission = 0, LightInfluence = 1 })
		end
		local up = if kind == 1 then rand(0.9, 1.6) else rand(0.8, 2.1)
		table.insert(list, { part = part, skin = skin, half = size.Y / 2, at = at, v = dir * radius * rand(0.5, if kind == 1 then 1.25 else 1.9) + V(0, radius * up, 0), spin = V(rand(-4, 4), rand(-3, 3), rand(-4, 4)) * (if kind == 1 then 0.8 else 2), turn = CFrame.Angles(rand(-0.4, 0.4), rand(0, 6), rand(-0.4, 0.4)), low = ground.Y + s * 0.2, dust = dust })
	end
	task.spawn(function()
		Formas.animate(4.6, function(k, dt)
			local t = k * 4.6
			for _, b in ipairs(list) do
				b.v -= V(0, radius * 1.9 * dt, 0)
				b.at += b.v * dt
				b.turn *= CFrame.Angles(b.spin.X * dt, b.spin.Y * dt, b.spin.Z * dt)
				if b.at.Y < b.low and b.v.Y < 0 then -- cai, quica pouco e para
					b.at = V(b.at.X, b.low, b.at.Z)
					b.v = V(b.v.X * 0.35, if b.v.Y < -radius * 0.5 then -b.v.Y * 0.22 else 0, b.v.Z * 0.35)
					b.spin *= 0.3
					if b.dust then
						b.dust:Emit(4)
						b.dust.Enabled = false
						b.dust = nil
					end
				end
				local cf = CFrame.new(b.at - V(0, math.max(0, t - 3.5) * radius * 0.2, 0)) * b.turn -- no fim afunda no chão
				b.part.CFrame = cf
				if b.skin then
					b.skin.CFrame = cf * CFrame.new(0, b.half, 0)
				end
			end
		end)
	end)
end

local function dust(ground: Vector3, radius: number, soil: Soil, low: boolean)
	local pale = Color3.fromRGB(176, 152, 124):Lerp(soil.color, 0.3)
	local tone = ColorSequence.new(pale:Lerp(BLACK, 0.18), pale:Lerp(WHITE, 0.2))
	local host = kit.anchor(CFrame.new(ground + V(0, 2, 0)), 9)
	-- parede de poeira que corre rente ao chão
	local n = if low then 9 else 20
	for i = 1, n do
		local a = i / n * TAU
		local spout = kit.at(host, V(math.cos(a), 0, math.sin(a)) * radius * 0.35)
		spout.CFrame = CFrame.lookAt(spout.Position, spout.Position + V(math.cos(a), 0.14, math.sin(a)) * 10) * CFrame.Angles(-math.pi / 2, 0, 0)
		kit.emitter(spout, TEX.smoke, pale, { Color = tone, Rate = 0, Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(radius * 1.1, radius * 2.7), Drag = 1.7, SpreadAngle = Vector2.new(14, 8), Acceleration = V(0, 2, 0),
			Size = kit.seq(0, radius * 0.25, 0.3, radius * 0.75, 1, radius * 1.3), Transparency = kit.seq(0, 0, 0.45, 0.12, 0.8, 0.55, 1, 1), RotSpeed = NumberRange.new(-30, 30), LightEmission = 0, LightInfluence = 1 }):Emit(if low then 3 else 8)
	end
	-- jatos de terra que sobem inclinados, em leque
	for i = 1, if low then 5 else 11 do
		local a = i * 2.39996
		local spout = kit.at(host, V(math.cos(a), 0, math.sin(a)) * radius * 0.22)
		local lean = rand(0.25, 0.75)
		spout.CFrame = CFrame.lookAt(spout.Position, spout.Position + V(math.cos(a) * lean, 1, math.sin(a) * lean) * 10, V(math.sin(a), 0, -math.cos(a))) * CFrame.Angles(-math.pi / 2, 0, 0)
		kit.emitter(spout, TEX.smoke, pale, { Color = ColorSequence.new(pale:Lerp(BLACK, 0.4), pale), Rate = 0, Lifetime = NumberRange.new(1.1, 2.4), Speed = NumberRange.new(radius * 0.6, radius * 3.6), Drag = 1.3, SpreadAngle = Vector2.new(5, 5), Acceleration = V(0, -radius * 0.35, 0),
			Size = kit.seq(0, radius * 0.14, 1, radius * 0.7), Transparency = kit.seq(0, 0, 0.6, 0.12, 1, 1), RotSpeed = NumberRange.new(-40, 40), LightEmission = 0, LightInfluence = 1 }):Emit(if low then 6 else 16)
	end
	-- coluna que sobe devagar e fica no ar
	local column = kit.emitter(kit.at(host), TEX.smoke, pale, { Color = tone, Rate = if low then 7 else 16, Lifetime = NumberRange.new(2.4, 4.4), Speed = NumberRange.new(radius * 0.3, radius * 1.5), Drag = 0.8, SpreadAngle = Vector2.new(17, 17), Acceleration = V(0, 3, 0),
		Size = kit.seq(0, radius * 0.5, 1, radius * 1.4), Transparency = kit.seq(0, 0, 0.55, 0.2, 0.85, 0.6, 1, 1), RotSpeed = NumberRange.new(-18, 18), LightEmission = 0, LightInfluence = 1 })
	column:Emit(if low then 8 else 26)
	task.delay(1.5, function()
		column.Enabled = false
	end)
end

-- `radius` = raio do dano em studs; `low` = aparelho fraco ou longe
function VfxImpacto.play(ground: Vector3, radius: number, soil: Soil, low: boolean?)
	pieces(ground, radius, soil, low == true)
	dust(ground, radius, soil, low == true)
end

return VfxImpacto
