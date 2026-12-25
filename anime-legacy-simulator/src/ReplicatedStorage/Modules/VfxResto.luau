--!strict
-- VfxResto (ModuleScript) — ReplicatedStorage > Modules > VfxResto
-- O que sobra de uma explosão: a forma dela fica parada no ar, girando devagar, e EVAPORA. Estica para cima, afina, solta fiapos e pontos de
-- luz e some, em até 15 segundos. Fica cada vez mais transparente, para não esconder quem luta por perto. Só desenho, no CLIENTE.
-- No máximo 6 restos ao mesmo tempo (3 na qualidade baixa): o mais antigo se apaga depressa quando chega outro.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit
local TEX = kit.TEX
local V = Vector3.new
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local VfxResto = {}
VfxResto.Longest = 15 -- segundos: nenhum resto passa disso
VfxResto.Many, VfxResto.Few = 6, 3

export type Look = {
	Position: Vector3, -- centro da explosão
	Ground: Vector3, -- chão embaixo dela
	Radius: number,
	Color: Color3,
	Hot: Color3,
	Time: number, -- segundos até sumir
	Form: string?, -- Coroa (padrão), Espiral, Fogo, Rede, Sombra ou Bruma
}

-- cada camada: malha, tamanho (em raios), quanto cresce até o fim, quanto sobe, giro por segundo, transparência no começo, em que parte do
-- tempo já sumiu, cor (0 = Color, 1 = Hot, 2 = escura) e se fica deitada no chão
type Layer = { name: string, size: Vector3, grow: number, lift: number, turn: number, alpha: number, last: number, tone: number, low: boolean? }
local FORMS: { [string]: { Layer } } = {
	Coroa = {
		{ name = "Coroa", size = V(0.95, 0.95, 0.95), grow = 0.3, lift = 0.3, turn = 0.1, alpha = 0.22, last = 0.85, tone = 0 },
		{ name = "Coroa", size = V(0.99, 0.99, 0.99), grow = 0.3, lift = 0.3, turn = 0.13, alpha = 0.45, last = 0.7, tone = 2 },
		{ name = "Rede", size = V(0.82, 0.82, 0.82), grow = 0.35, lift = 0.5, turn = -0.3, alpha = 0.45, last = 0.8, tone = 1 },
		{ name = "Onda", size = V(1.15, 0.7, 1.15), grow = 0.35, lift = 0.05, turn = 0.16, alpha = 0.15, last = 0.9, tone = 0, low = true },
	},
	Espiral = {
		{ name = "Vortice", size = V(1.05, 1.5, 1.05), grow = 0.2, lift = 0.25, turn = 0.9, alpha = 0.12, last = 1, tone = 0 },
		{ name = "Vortice", size = V(1.1, 1.5, 1.1), grow = 0.2, lift = 0.25, turn = 0.8, alpha = 0.45, last = 0.7, tone = 2 },
		{ name = "Redemoinho", size = V(0.6, 0.6, 0.6), grow = 0.5, lift = 0.5, turn = 1.3, alpha = 0.1, last = 0.95, tone = 1 },
		{ name = "Onda", size = V(1.1, 0.5, 1.1), grow = 0.3, lift = 0.05, turn = -0.2, alpha = 0.2, last = 0.85, tone = 1, low = true },
	},
	Fogo = {}, -- só chamas (ver play)
	Rede = {
		{ name = "Rede", size = V(0.9, 0.9, 0.9), grow = 0.2, lift = 0.3, turn = 0.5, alpha = 0.1, last = 1, tone = 1 },
		{ name = "Redemoinho", size = V(0.7, 0.7, 0.7), grow = 0.3, lift = 0.35, turn = -0.7, alpha = 0.2, last = 0.85, tone = 0 },
	},
	Sombra = {
		{ name = "Coroa", size = V(0.8, 0.8, 0.8), grow = 0.35, lift = 0.35, turn = 0.12, alpha = 0.35, last = 0.85, tone = 2 },
		{ name = "Rede", size = V(0.8, 0.8, 0.8), grow = 0.35, lift = 0.45, turn = -0.35, alpha = 0.15, last = 1, tone = 0 },
	},
	Bruma = {
		{ name = "Rede", size = V(0.85, 0.5, 0.85), grow = 0.35, lift = 0.25, turn = 0.2, alpha = 0.4, last = 1, tone = 1 },
	},
}

type Rest = { look: Look, start: number, time: number, bits: { { shape: VfxMalha.Shape, layer: Layer, spin: number } }, puffs: { Puff }, host: Part, fumes: { ParticleEmitter }, rates: { number }, light: PointLight, glare: number }
-- as nuvens da explosão: cada uma encolhe, sobe e some na sua hora (de cima para baixo e de fora para dentro)
type Puff = { body: VfxMalha.Shape, hot: VfxMalha.Shape, out: Vector3, size: number, wait: number, last: number, turn: number, spin: number }
local CLOUDY: { [string]: number } = { Coroa = 9, Espiral = 7, Fogo = 0, Sombra = 7, Rede = 5, Bruma = 6 }
local alive: { Rest } = {}
local running = false

local function clear(r: Rest)
	for _, bit in ipairs(r.bits) do
		bit.shape.part:Destroy()
	end
	for _, q in ipairs(r.puffs) do
		q.body.part:Destroy()
		q.hot.part:Destroy()
	end
	r.host:Destroy()
end

local function step(r: Rest, now: number): boolean
	local t = math.min(1, (now - r.start) / r.time)
	local open = 1 - (1 - math.min(1, (now - r.start) / 0.45)) ^ 3 -- nasce de dentro do clarão
	local look = r.look
	for _, bit in ipairs(r.bits) do
		local q = bit.layer
		local k = math.min(1, t / q.last)
		local part = bit.shape.part
		if k >= 1 then
			part.Transparency = 1
			continue
		end
		local tall = 1 + 0.55 * k * k -- estica para cima enquanto se desfaz
		local s = look.Radius * open * (1 + q.grow * k)
		local spin = CFrame.Angles(0, bit.spin + q.turn * (now - r.start), 0)
		local at = (if q.low then look.Ground + V(0, 0.4, 0) else look.Position) + V(0, look.Radius * q.lift * k ^ 1.5, 0)
		bit.shape.move(CFrame.new(at) * spin, V(q.size.X * s, q.size.Y * s * tall, q.size.Z * s))
		part.Transparency = q.alpha + (1 - q.alpha) * k ^ 1.35
	end
	local full = if look.Form == "Sombra" then look.Color:Lerp(BLACK, 0.8) else look.Color
	local dark = full:Lerp(BLACK, 0.5)
	for _, q in ipairs(r.puffs) do
		local k = math.clamp((t - q.wait) / (q.last - q.wait), 0, 1) -- 0 = inteira, 1 = evaporou
		local s = look.Radius * q.size * open * (1 + 0.12 * math.sin((now - r.start) * 1.4 + q.spin)) * (1 - k * k * 0.92)
		local rise = look.Radius * (0.1 * t + 0.75 * k * k)
		local at = CFrame.new(look.Position + q.out * look.Radius * open * (1 + 0.25 * t) + V(0, rise, 0)) * CFrame.Angles(0, q.spin + q.turn * (now - r.start), 0)
		q.body.move(at, V(s, s * (1 + 0.25 * k), s))
		local glow = s * (1 - 0.2 * math.min(1, t * 1.1 + k * 0.5)) -- as manchas claras afundam no corpo: a nuvem esfria
		q.hot.move(at, V(glow, glow * (1 + 0.25 * k), glow))
		q.body.part.Color = full:Lerp(dark, math.min(1, t * 1.1))
		q.hot.part.Color = look.Hot:Lerp(WHITE, 0.6 * (1 - math.min(1, t * 3)))
		local thin = 0.08 + 0.36 * t + 0.56 * math.max(0, k - 0.35) / 0.65
		q.body.part.Transparency = math.min(1, thin)
		q.hot.part.Transparency = math.min(1, thin + 0.1 * k)
	end
	local left = 1 - t
	for i, e in ipairs(r.fumes) do
		e.Rate = r.rates[i] * math.max(0, left - 0.15)
	end
	r.light.Brightness = r.glare * left * left
	return t < 1
end

local function run()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while #alive > 0 do
			local now = os.clock()
			for i = #alive, 1, -1 do
				if not step(alive[i], now) then
					clear(table.remove(alive, i) :: Rest)
				end
			end
			task.wait()
		end
		running = false
	end)
end

function VfxResto.count(): number
	return #alive
end

function VfxResto.play(look: Look)
	if not kit.visible(look.Position) or look.Radius < 1 then
		return
	end
	local now = os.clock()
	local rich = Graphics.Current.Effects >= 0.6
	for _, r in ipairs(alive) do
		if now - r.start < 0.3 and (r.look.Position - look.Position).Magnitude < look.Radius * 0.6 then
			return -- rajada no mesmo lugar: um resto só
		end
	end
	local cap = if rich then VfxResto.Many else VfxResto.Few
	for i = 1, #alive - cap + 1 do -- cheio: os mais antigos terminam em meio segundo
		local r = alive[i]
		local t = math.min(1, (now - r.start) / r.time)
		if (1 - t) * r.time > 0.5 then
			r.time = 0.5 / math.max(0.02, 1 - t)
			r.start = now - t * r.time
		end
	end
	local time = math.min(look.Time, VfxResto.Longest) * (if rich then 1 else 0.6)
	local bits = {}
	for i, layer in ipairs(FORMS[look.Form or "Coroa"] or FORMS.Coroa) do
		if rich or layer.tone ~= 2 then
			local color = if layer.tone == 0 then look.Color elseif layer.tone == 1 then look.Hot else look.Color:Lerp(BLACK, 0.88)
			local shape = VfxMalha.new(layer.name, CFrame.new(look.Position), V(0.1, 0.1, 0.1), { Color = color, Life = time + 1, Alpha = layer.alpha, Matte = layer.tone == 2 })
			if shape then
				table.insert(bits, { shape = shape, layer = layer, spin = i * 1.7 + math.random() * 6 })
			end
		end
	end
	local puffs: { Puff } = {}
	local many = math.ceil((CLOUDY[look.Form or "Coroa"] or 7) * (if rich then 1 else 0.5))
	for i = 1, many do
		local kind = tostring(i % 3 + 1)
		local tone = if look.Form == "Sombra" then look.Color:Lerp(BLACK, 0.8) else look.Color
		local body = VfxMalha.new("Nuvem" .. kind, CFrame.new(look.Position), V(0.1, 0.1, 0.1), { Color = tone, Life = time + 1 })
		local hot = VfxMalha.new("Miolo" .. kind, CFrame.new(look.Position), V(0.1, 0.1, 0.1), { Color = look.Hot, Life = time + 1 })
		if body and hot then
			local a = i * 2.39996 + math.random() * 0.5
			local high = (i - 1) / math.max(1, many - 1) -- a primeira é a grande do meio
			local out = if i == 1 then V(0, -0.05, 0) else V(math.cos(a) * 0.42, 0.42 * high - 0.16, math.sin(a) * 0.42)
			local wait = 0.12 + 0.5 * (1 - high) * (0.7 + math.random() * 0.3)
			table.insert(puffs, { body = body, hot = hot, out = out, size = if i == 1 then 0.42 else 0.2 + math.random() * 0.12, wait = wait, last = math.min(1, wait + 0.38 + math.random() * 0.1),
				turn = (math.random() - 0.5) * 0.3, spin = math.random() * 6 })
		end
	end
	local size = look.Radius
	local host = kit.anchor(CFrame.new(look.Position), time + 3, V(size * 0.9, size * 0.5, size * 0.9))
	local rise = { SpreadAngle = Vector2.new(18, 18), EmissionDirection = Enum.NormalId.Top, Drag = 0.4 }
	local function fume(texture: string, color: Color3, props: { [string]: any }): ParticleEmitter
		for key, value in pairs(rise) do
			props[key] = value
		end
		return kit.emitter(host, texture, color, props)
	end
	local fumes = {
		-- fiapos de energia que se soltam e sobem
		fume(TEX.energy, look.Color, { Rate = 13, Lifetime = NumberRange.new(1.1, 2), Speed = NumberRange.new(2, 6), RotSpeed = NumberRange.new(-60, 60), Size = kit.seq(0, size * 0.12, 0.4, size * 0.3, 1, size * 0.1),
			Transparency = kit.seq(0, 1, 0.2, 0.55, 0.6, 0.72, 1, 1), Brightness = 2 }),
		-- vapor da mesma cor, mais escuro
		fume(TEX.smoke, look.Color, { Color = ColorSequence.new(look.Color:Lerp(BLACK, 0.25), look.Color:Lerp(BLACK, 0.7)), Rate = 7, Lifetime = NumberRange.new(1.8, 2.8), Speed = NumberRange.new(2, 5), RotSpeed = NumberRange.new(-25, 25),
			Size = kit.seq(0, size * 0.2, 1, size * 0.75), Transparency = kit.seq(0, 1, 0.25, 0.72, 0.7, 0.84, 1, 1), LightEmission = 0.25 }),
		-- pontos de luz
		fume(TEX.glow, look.Hot, { Rate = 16, Lifetime = NumberRange.new(1.4, 2.6), Speed = NumberRange.new(3, 9), Size = kit.seq(0, 0.12, 0.2, 0.45, 1, 0), LightEmission = 1, Brightness = 3, Transparency = kit.seq(0, 0, 0.7, 0.2, 1, 1) }),
	}
	if look.Form == "Fogo" then -- o que sobra de um golpe de fogo é fogo: o chão arde e as chamas vão morrendo
		local heat = ColorSequence.new(look.Hot:Lerp(look.Color, 0.35), look.Color)
		local floor = kit.anchor(CFrame.new(look.Ground + V(0, size * 0.08, 0)), time + 3, V(size * 1.3, 0.3, size * 1.3))
		floor.Parent = host -- some junto com o resto
		local up = { SpreadAngle = Vector2.new(8, 8), EmissionDirection = Enum.NormalId.Top }
		local function burn(texture: string, props: { [string]: any })
			for key, value in pairs(up) do
				props[key] = value
			end
			props.Color = heat
			table.insert(fumes, kit.emitter(floor, texture, look.Color, props))
		end
		burn(TEX.fireball, { Rate = 30, Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(size * 0.15, size * 0.6), RotSpeed = NumberRange.new(-30, 30), Size = kit.seq(0, size * 0.3, 0.3, size * 0.5, 1, size * 0.2), Transparency = kit.seq(0, 0.05, 0.65, 0.15, 1, 1) })
		burn(TEX.flame, { Rate = 34, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(size * 0.3, size * 0.9), RotSpeed = NumberRange.new(-60, 60), Size = kit.seq(0, size * 0.12, 0.3, size * 0.2, 1, 0), Transparency = kit.seq(0, 0, 0.7, 0.1, 1, 1), ZOffset = 0.4 })
	end
	local rates = {}
	for i, e in ipairs(fumes) do
		rates[i] = e.Rate
	end
	local light = kit.light(host, look.Color, math.min(size * 1.6, 25), time, true)
	light.Brightness = 3
	kit.scorch(look.Ground, size * 0.55, time * 0.8)
	kit.cracks(look.Ground, size * 0.6, look.Color, 5, time * 0.6)
	table.insert(alive, { look = look, start = now, time = time, bits = bits, puffs = puffs, host = host, fumes = fumes, rates = rates, light = light, glare = 3 })
	run()
end

return VfxResto
