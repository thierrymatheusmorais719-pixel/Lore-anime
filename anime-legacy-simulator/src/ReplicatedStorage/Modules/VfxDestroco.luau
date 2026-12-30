--!strict
-- VfxDestroco (ModuleScript) — ReplicatedStorage > Modules > VfxDestroco
-- O estrago que um golpe de GIGANTE faz no chão: rolos de poeira que correm e ficam no ar, lajes arrancadas em volta do buraco e pedaços que voam, quicam e afundam.
-- A cor é a do chão daquele lugar. Só desenho, no CLIENTE: árvores e pedras derrubadas são do servidor (Crateras.trample). Quem usa: guardiões, Colosso, Vigia e a Enko.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Formas = require(script.Parent:WaitForChild("VfxFormas"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit
local TEX, V, rand = kit.TEX, Vector3.new, Formas.rand
local TAU = math.pi * 2
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local VfxDestroco = {}
VfxDestroco.Most = 3 -- estragos na tela ao mesmo tempo; passou disso, o novo fica só com a poeira
VfxDestroco.Life = 6 -- segundos até as lajes afundarem
local active = 0

-- `radius` = raio do golpe em studs; `power` = 1 num golpe comum, 1.5 ou mais numa queda ou explosão
function VfxDestroco.smash(ground: Vector3, radius: number, power: number)
	if not kit.visible(ground) then
		return
	end
	local low = Graphics.Current.Effects < 0.6
	local size = math.clamp(radius, 8, 70)
	local soil = kit.soil(ground)
	local pale = Color3.fromRGB(176, 152, 124):Lerp(soil.color, 0.5)
	if soil.material == Enum.Material.Snow or soil.material == Enum.Material.Glacier then
		pale = Color3.fromRGB(236, 242, 250) -- na neve sobe neve
	end
	local host = kit.anchor(CFrame.new(ground + V(0, size * 0.08, 0)), 8)
	-- os rolos que correm rente ao chão
	local rolls = kit.emitter(kit.at(host), TEX.smoke, pale, { Color = ColorSequence.new(pale:Lerp(BLACK, 0.25), pale:Lerp(WHITE, 0.15)), Rate = 0, Lifetime = NumberRange.new(1.6, 3), Speed = NumberRange.new(size * 0.9, size * 2.4), Drag = 2.1,
		EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(9, 180), Acceleration = V(0, size * 0.07, 0), RotSpeed = NumberRange.new(-26, 26), Size = kit.seq(0, size * 0.2, 0.3, size * 0.55, 1, size * 0.95),
		Transparency = kit.seq(0, 0.05, 0.4, 0.3, 0.75, 0.7, 1, 1), LightEmission = 0, LightInfluence = 1 })
	rolls:Emit(math.ceil((if low then 9 else 20) * math.min(power, 1.6)))
	-- a parede de poeira: bolas densas que nascem em volta da batida, sobem e se juntam
	-- (golpe comum: metade e mais rala, para a luta continuar à vista)
	local heavy = power > 1.1
	local wall = if low or not heavy then 4 else 8
	local veil = if heavy then 0 else 0.4
	local first = rand(0, TAU)
	for i = 1, wall do
		local a = first + i / wall * TAU
		local out = V(math.cos(a), 0, math.sin(a))
		local at = kit.at(host, out * size * 0.42)
		at.CFrame = CFrame.lookAt(at.Position, at.Position + out + V(0, 0.55, 0))
		kit.emitter(at, TEX.smoke, pale, { Color = ColorSequence.new(pale:Lerp(BLACK, if i % 2 == 0 then 0.3 else 0.12), pale), Rate = 0, Lifetime = NumberRange.new(1.5, 2.9), Speed = NumberRange.new(size * 0.25, size * 1.1), Drag = 1.8,
			EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(26, 26), Acceleration = V(0, size * 0.05, 0), RotSpeed = NumberRange.new(-30, 30), Size = kit.seq(0, size * 0.3, 0.25, size * 0.62, 1, size * 1.05),
			Transparency = kit.seq(0, veil, 0.45, 0.12 + veil, 0.75, 0.55 + veil * 0.8, 1, 1), LightEmission = 0, LightInfluence = 1 }):Emit(if low or not heavy then 4 else 8)
	end
	-- a terra que sobe e a névoa que demora a baixar
	local plume = kit.emitter(kit.at(host), TEX.smoke, pale:Lerp(BLACK, 0.12), { Rate = 0, Lifetime = NumberRange.new(1.4, 2.6), Speed = NumberRange.new(size * 0.4, size * 1.5 * power), Drag = 1.4, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(34, 34),
		RotSpeed = NumberRange.new(-20, 20), Size = kit.seq(0, size * 0.16, 1, size * 0.62), Transparency = kit.seq(0, 0.05, 0.5, 0.35, 1, 1), LightEmission = 0, LightInfluence = 1 })
	plume:Emit(if low then 5 else 12)
	if not low then
		kit.emitter(kit.at(host, V(0, size * 0.15, 0)), TEX.smoke, pale:Lerp(WHITE, 0.1), { Rate = 0, Lifetime = NumberRange.new(3.6, 5.6), Speed = NumberRange.new(size * 0.06, size * 0.3), SpreadAngle = Vector2.new(180, 40), Drag = 0.6, RotSpeed = NumberRange.new(-8, 8),
			Size = kit.seq(0, size * 0.6, 1, size * 1.5), Transparency = kit.seq(0, 1, 0.2, 0.82, 0.6, 0.88, 1, 1), LightEmission = 0, LightInfluence = 1 }):Emit(7)
	end
	if active >= VfxDestroco.Most then
		return
	end
	active += 1
	local life = VfxDestroco.Life
	local dirt = Color3.fromRGB(104, 80, 58):Lerp(soil.color, 0.45)
	-- as lajes arrancadas em volta, inclinadas para fora
	type Slab = { p: Part, from: CFrame, to: CFrame, late: number }
	local slabs: { Slab } = {}
	local n = if low then 6 else 11
	local spin = rand(0, TAU)
	for i = 1, n do
		local a = spin + i / n * TAU + rand(-0.26, 0.26)
		local s = size * (if i % 3 == 0 then rand(0.17, 0.25) else rand(0.07, 0.14)) * math.min(power, 1.4)
		local foot = ground + V(math.cos(a), 0, math.sin(a)) * size * rand(0.42, 0.72)
		local face = CFrame.lookAt(foot, foot + V(math.cos(a), 0, math.sin(a)))
		local lean = face * CFrame.Angles(math.rad(rand(18, 72)), math.rad(rand(-30, 30)), math.rad(rand(-24, 24)))
		local p = kit.solid(Enum.PartType.Block, soil.material, soil.color:Lerp(dirt, rand(0, 0.7)), V(s * rand(1, 1.5), s * rand(0.35, 0.6), s * rand(1, 1.5)), face * CFrame.new(0, -s, 0), life + 0.6)
		table.insert(slabs, { p = p, from = face * CFrame.new(0, -s, 0), to = lean * CFrame.new(0, s * 0.22, 0), late = rand(0, 0.06) })
	end
	-- os pedaços que voam
	type Bit = { p: Part, at: Vector3, v: Vector3, turn: CFrame, spin: Vector3, half: number }
	local bits: { Bit } = {}
	for i = 1, if low then 7 else 20 do
		local a = i * 2.39996
		local s = size * (if i % 4 == 0 then rand(0.07, 0.12) else rand(0.025, 0.055))
		local at = ground + V(math.cos(a), 0, math.sin(a)) * size * rand(0.1, 0.4) + V(0, 1, 0)
		local p = kit.solid(Enum.PartType.Block, if i % 3 == 0 then soil.material else Enum.Material.Slate, dirt:Lerp(BLACK, rand(0, 0.3)), V(s, s * rand(0.6, 1), s * rand(0.7, 1.3)), CFrame.new(at), life + 0.6)
		table.insert(bits, { p = p, at = at, v = V(math.cos(a), 0, math.sin(a)) * size * rand(0.4, 1.3) + V(0, size * rand(0.9, 2) * math.min(power, 1.4), 0), turn = CFrame.identity, spin = V(rand(-5, 5), rand(-4, 4), rand(-5, 5)), half = s * 0.4 })
	end
	task.spawn(function()
		Formas.animate(life, function(k, dt)
			local t = k * life
			local sink = math.max(0, t - life + 1) -- no último segundo tudo afunda
			for _, b in ipairs(slabs) do
				local up = math.clamp((t - b.late) / 0.14, 0, 1)
				if up < 1 or sink > 0 then
					b.p.CFrame = b.from:Lerp(b.to, 1 - (1 - up) ^ 3) - V(0, sink * size * 0.3, 0)
				end
			end
			for _, b in ipairs(bits) do
				if b.v ~= Vector3.zero then
					b.v -= V(0, size * 2.6 * dt, 0)
					b.at += b.v * dt
					b.turn *= CFrame.Angles(b.spin.X * dt, b.spin.Y * dt, b.spin.Z * dt)
					if b.at.Y < ground.Y + b.half and b.v.Y < 0 then
						b.at = V(b.at.X, ground.Y + b.half, b.at.Z)
						b.v = if b.v.Y < -size * 0.45 then V(b.v.X * 0.4, -b.v.Y * 0.24, b.v.Z * 0.4) else Vector3.zero -- quica e para
						b.spin *= 0.4
					end
					b.p.CFrame = CFrame.new(b.at) * b.turn
				elseif sink > 0 then
					b.p.CFrame = CFrame.new(b.at - V(0, sink * size * 0.14, 0)) * b.turn
				end
			end
		end)
		active -= 1
	end)
end

return VfxDestroco
