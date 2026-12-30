--!strict
-- VfxCogumelo (ModuleScript) — ReplicatedStorage > Modules > VfxCogumelo
-- O corpo da explosão da Bijudama, feito de formas esculpidas em vez de partículas (aprendido no laboratório de VFX: uma forma vale mais que mil pontos).
--   1. a casca negra em cacos incha com a luz vazando pelas frestas   2. ela arrebenta e os cacos voam girando
--   3. a nuvem sobe em cogumelo e ROLA sobre si mesma, indo do claro ao roxo e ao carvão   4. o chão se ergue em ondas de laje
-- Um laço só move tudo, e tudo some afinando. Só desenho, no CLIENTE. Usada pela Bijudama do Naruto (VfxBijudama) e pela da raposa (FoxClient).

local K = require(script.Parent:WaitForChild("LutaKit"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local OrbeRachada = require(script.Parent:WaitForChild("OrbeRachada"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit, Formas, V, CF, ANG, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.TAU
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local VIOLET, PALE, SHELL = rgb(150, 70, 255), rgb(246, 226, 255), rgb(38, 24, 60)
local EMBER = rgb(255, 84, 140)

local INK = { rgb(150, 70, 235), rgb(84, 30, 160), rgb(44, 22, 82) } -- a tinta do corpo: quente, morna e fria
local SPOT = { rgb(250, 232, 255), rgb(184, 104, 255), rgb(104, 62, 168) } -- a tinta das manchas

local VfxCogumelo = {}
VfxCogumelo.Swell = 0.45 -- segundos em que a casca incha antes de arrebentar

type Form = { move: (cf: CFrame, size: Vector3) -> (), part: BasePart }
local function form(name: string, color: Color3, life: number, matte: boolean): Form
	local made = VfxMalha.new(name, CF(0, -500, 0), Vector3.one * 0.1, { Color = color, Life = life, Matte = matte })
	if made then
		return made
	end
	local p = kit.solid(Enum.PartType.Ball, if matte then Enum.Material.SmoothPlastic else Enum.Material.Neon, color, Vector3.one * 0.1, CF(0, -500, 0), life) -- sem a malha: uma bola do mesmo tamanho
	return { part = p, move = function(cf: CFrame, s: Vector3)
		p.CFrame, p.Size = cf, s * 1.8
	end }
end
local function ramp(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
-- DESENHO 2D: a nuvem não recebe luz nem sombra do jogo. São duas tintas chapadas, a do corpo e a das manchas claras, e as duas escurecem juntas
local function fade(k: number, a: Color3, b: Color3, c: Color3): Color3
	return if k < 0.4 then a:Lerp(b, k / 0.4) else b:Lerp(c, (k - 0.4) / 0.6)
end

-- 1 e 2: a casca. Devolve o passo de cada quadro, com o tempo em segundos
local function shell(center: Vector3, radius: number): (now: number) -> ()
	local swell = VfxCogumelo.Swell
	local fall = 1.35
	local glow = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, PALE, Vector3.one, CF(center), swell + 0.6)
	local shards: { { f: Form, mid: Vector3, out: Vector3, spin: Vector3, speed: number } } = {}
	local orb: OrbeRachada.Orbe? = nil
	if VfxMalha.has("Caco1") then
		for i = 1, 32 do
			local f = VfxMalha.new("Caco" .. i, CF(center), Vector3.one, { Color = SHELL, Life = swell + fall + 0.2, Matte = true })
			if f then
				local mid = f.part.Position - center
				local out = (mid * V(1, 0.75, 1) + V(0, 0.12, 0)).Unit
				table.insert(shards, { f = f, mid = mid, out = out, spin = V(K.rand(-5, 5), K.rand(-5, 5), K.rand(-5, 5)), speed = K.rand(2.2, 4.2) })
			end
		end
	else
		orb = OrbeRachada.new(kit.folder())
	end
	local full = radius * 1.18
	return function(now)
		local k = ramp(now, 0, swell)
		local r = full * (0.18 + 0.82 * K.out(k))
		local shiver = if k > 0.6 and k < 1 then radius * 0.02 * math.sin(now * 95) else 0 -- treme antes de ceder
		local at = CF(center + V(shiver, 0, shiver * 0.6)) * ANG(0, now * 0.5, 0)
		if k < 1 then
			glow.Size, glow.CFrame = Vector3.one * r * 1.86, at
			glow.Color = VIOLET:Lerp(PALE, k * k)
			if orb then
				orb.set(center, r * 2, Vector3.zero)
			end
			for _, s in ipairs(shards) do
				s.f.move(at * CF(s.out * r * (0.03 + 0.13 * k ^ 3)), Vector3.one * r * 0.98) -- as frestas abrem cada vez mais
			end
			return
		end
		if orb then
			orb.destroy()
			orb = nil
		end
		local e = now - swell
		glow.Size, glow.Transparency = Vector3.one * r * (1.86 + 0.5 * K.out(math.min(1, e / 0.35))), math.min(1, e / 0.35)
		local thin = 1 - ramp(e, fall * 0.55, fall) ^ 2
		for _, s in ipairs(shards) do
			local go = full * s.speed * (1 - math.exp(-2.2 * e)) / 1.6
			local mid = at * (s.mid * r) + at:VectorToWorldSpace(s.out) * go + V(0, radius * 0.55 * e - radius * 1.5 * e * e, 0)
			local size = Vector3.one * r * 0.98 * math.max(0.01, thin * (1 - 0.55 * K.out(math.min(1, e / 0.5))))
			s.f.move(CF(mid) * at.Rotation * ANG(s.spin.X * e, s.spin.Y * e, s.spin.Z * e) * CF(-s.mid * size), size) -- gira em volta do próprio meio
		end
	end
end

-- 3: a nuvem. `time` = segundos do nascimento até sumir
local function cloud(ground: Vector3, radius: number, time: number): (now: number) -> ()
	type Puff = { body: Form, hot: Form, seed: number, at: (k: number, now: number) -> (Vector3, number, number) } -- lugar, tamanho e quanto já rolou
	local puffs: { Puff } = {}
	local function puff(at: (k: number, now: number) -> (Vector3, number, number))
		local kind = #puffs % 3 + 1
		table.insert(puffs, { body = form("Nuvem" .. kind, INK[1], time + 1, false), hot = form("Miolo" .. kind, PALE, time + 1, false), seed = #puffs * 2.4, at = at })
	end
	local function height(k: number): number
		return radius * (0.45 + 2.1 * K.out(k))
	end
	local around = K.many(7)
	for i = 1, around * 2 do -- o chapéu: uma rosca que sobe pelo meio, abre por cima e desce por fora
		local a, turn = i / around * TAU + (if i > around then math.pi / around else 0), if i > around then math.pi else 0.4
		puff(function(k, now)
			local roll = turn - now * 1.5 * (1 - 0.5 * k)
			local wide, thick = radius * (0.32 + 0.78 * K.out(k)), radius * (0.24 + 0.2 * K.out(k))
			return ground + UP * (height(k) + math.sin(roll) * thick * 0.85) + K.polar(a + now * 0.12, wide + math.cos(roll) * thick), radius * (0.3 + 0.3 * K.out(k)), roll
		end)
	end
	puff(function(k, now) -- o alto do chapéu
		return ground + UP * (height(k) + radius * 0.32), radius * (0.42 + 0.46 * K.out(k)), now * 0.6
	end)
	local stem = K.many(9)
	for i = 1, stem do -- o caule: sobe sem parar e afina no meio
		puff(function(k, now)
			local u = (i / stem + now * 0.55) % 1
			return ground + UP * (height(k) * u) + K.polar(i * 2.4 + now, radius * 0.08), radius * (0.6 - 0.2 * math.sin(u * math.pi)) * math.min(1, (1 - u) * 6 + 0.2, u * 6 + 0.35), now + i
		end)
	end
	local skirt = K.many(13)
	for i = 1, skirt do -- a saia: escorre pelo chão em volta
		local a = i / skirt * TAU + 0.3
		puff(function(k, now)
			return ground + UP * radius * 0.12 + K.polar(a, radius * (0.42 + 0.78 * K.out(k))), radius * (0.42 + 0.1 * math.sin(i * 1.9)) * (0.55 + 0.45 * K.out(k)), -now * 1.2
		end)
	end
	local heart = form("Nucleo", PALE, time + 1, false) -- o miolo em brasa, no pé do caule
	local ribbons = form("Redemoinho", VIOLET, time + 1, false) -- fitas de energia girando em volta do caule
	return function(now)
		local k = math.min(1, now / time)
		local born = math.min(1, now / 0.22)
		for i, p in ipairs(puffs) do
			local late = (i * 7 % 10) * 0.012
			local gone = ramp(k, 0.6 + late * 1.6, 0.8 + late * 1.6) -- some como em desenho: cada tufo encolhe até virar uma bolinha, um depois do outro
			local spot, size, roll = p.at(k, now)
			local s = size * born * (1 - gone ^ 1.6) * (1 + 0.05 * math.sin(now * 5 + p.seed))
			local cf = CF(spot) * ANG(roll * 0.35, p.seed + now * 0.25, roll * 0.25)
			local cold = math.clamp(k * 1.35 + 0.12 * math.sin(p.seed * 3), 0, 1)
			p.body.move(cf, Vector3.one * math.max(0.05, s))
			local tone = 0.8 + 0.2 * (i * 5 % 4) / 3 -- cada tufo num tom, para um não se misturar com o do lado
			p.body.part.Color, p.body.part.Transparency = K.BLACK:Lerp(fade(cold, INK[1], INK[2], INK[3]), tone), if gone >= 1 then 1 else 0
			p.hot.move(cf, Vector3.one * math.max(0.04, s * (1.03 - 0.02 * cold))) -- as manchas ficam até o fim, encolhendo só um pouco
			p.hot.part.Transparency = p.body.part.Transparency
			local spot2 = fade(cold, SPOT[1], SPOT[2], SPOT[3])
			p.hot.part.Color = if i % 7 == 0 then spot2:Lerp(EMBER, 0.5 * (1 - cold)) else spot2
		end
		local burn = born * (1 - ramp(k, 0.12, 0.5))
		heart.move(CF(ground + UP * radius * 0.25) * ANG(now, now * 1.7, 0), V(1, 1.1, 1) * math.max(0.05, radius * 0.72 * burn * (1 + 0.04 * math.sin(now * 23))))
		heart.part.Color = PALE:Lerp(VIOLET, ramp(k, 0.15, 0.6))
		local spin = born * (1 - ramp(k, 0.35, 0.65))
		ribbons.move(CF(ground + UP * height(k) * 0.5) * ANG(0, -now * 5, 0), V(radius * 0.8 * spin, height(k) * 0.55 * spin, radius * 0.8 * spin) + Vector3.one * 0.05)
	end
end

-- 4: lajes de terra que se erguem quando a onda passa e voltam para o chão
local function upheaval(ground: Vector3, radius: number, time: number, land: (Vector3) -> Vector3): (now: number) -> ()
	local soil = kit.soil(ground)
	local slabs: { { f: Form, cf: CFrame, size: Vector3, born: number } } = {}
	for ring = 0, 2 do
		local n = K.many(9 + ring * 3)
		for i = 1, n do
			local a = (i + K.rand(-0.3, 0.3)) / n * TAU + ring * 0.5
			local far, tall = radius * (1.05 + ring * 0.42) * K.rand(0.94, 1.06), radius * (0.3 - ring * 0.06) * K.rand(0.6, 1.25)
			local f = form("Rocha", soil.color:Lerp(K.BLACK, K.rand(0.15, 0.45)), time + 0.4, true)
			table.insert(slabs, { f = f, cf = CF(land(ground + K.polar(a, far))) * ANG(0, -a, 0) * ANG(0, 0, -K.rand(0.35, 0.75)), size = V(tall * 0.36, tall, tall * K.rand(0.5, 0.85)), born = 0.06 + ring * 0.14 + K.rand(0, 0.05) })
		end
	end
	return function(now)
		for _, s in ipairs(slabs) do
			local up = K.rise(ramp(now, s.born, s.born + 0.2)) * (1 - ramp(now, time * 0.62, time) ^ 2)
			s.f.move(s.cf * CF(0, s.size.Y * (up * 1.1 - 1), 0), s.size)
		end
	end
end

-- 5: o fogo do arquivo: a bola de lava, as chamas em volta, as colunas de luz para cima e as ondas no chão. `late` = segundos até a casca ceder,
-- `time` = quanto tempo queima. As chamas do arquivo demoram a aparecer: aqui elas correm FAST vezes mais rápido e acendem um pouco antes, dentro da casca
local FLAME = "rbxassetid://400367266"
local FAST, WIDE = 1.7, 10 -- WIDE = diâmetro da bola no arquivo
local function resized(seq: NumberSequence, k: number): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)
	end
	return NumberSequence.new(list)
end
local function faster(r: NumberRange, k: number): NumberRange
	return NumberRange.new(r.Min * k, r.Max * k)
end
function VfxCogumelo.fire(ground: Vector3, radius: number, late: number, time: number)
	local model = Modelos.copy("FogoBijudama", 2)
	if not model or not model:IsA("Model") then
		return
	end
	local balls: { { p: BasePart, alpha: number, wide: number, spin: number } } = {}
	local clouds: { { e: ParticleEmitter, size: NumberSequence, speed: NumberRange, push: Vector3, z: number } } = {}
	local beams: { { b: Beam, a: number, z: number, c0: number, c1: number } } = {}
	local points: { { a: Attachment, at: CFrame } } = {}
	local rate = math.min(1, Graphics.Current.Effects) * 0.7 -- cada chama aqui é enorme: menos delas enchem o mesmo lugar
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local skin = d:FindFirstChildOfClass("Attachment") ~= nil -- a pele acesa, por fora; a lava, por dentro
			table.insert(balls, { p = d, alpha = d.Transparency, wide = if skin then 0.84 else 0.8, spin = if skin then 0 else 1 }) -- só a lava gira: a pele leva as chamas. Um pouco menores que no arquivo, para o fogo aparecer por cima delas
		elseif d:IsA("ParticleEmitter") then
			if d.Name == "InnerFire" then -- as chamas coladas na bola: pequenas, ficam todas e somam luz até o amarelo, como no arquivo
				d.Rate *= math.min(1, Graphics.Current.Effects) * FAST -- vivem menos tempo aqui: nascem mais, para a bola ficar coberta
			else
				d.Rate *= rate
			end
			if d.Name == "Trail" or d.Name == "Fire" then
				d.LightEmission *= 0.15 -- na frente do céu claro do jogo a chama toda somada à luz virava branco: assim ela fica laranja de dia
			end
			d.Lifetime, d.Drag, d.RotSpeed = faster(d.Lifetime, 1 / FAST), d.Drag * FAST, faster(d.RotSpeed, FAST)
			table.insert(clouds, { e = d, size = d.Size, speed = faster(d.Speed, FAST), push = d.Acceleration * FAST * FAST, z = d.ZOffset })
		elseif d:IsA("Beam") then
			if string.find(d.Texture, "5228741725", 1, true) then -- as colunas de fogo: a imagem delas tem fundo preto e só serve somada à luz, que some no céu claro.
				d.Texture, d.LightEmission = FLAME, 0.2 -- no lugar, a outra chama do mesmo efeito, que tem fundo transparente
				d.Color = ColorSequence.new(rgb(255, 214, 150), rgb(255, 120, 50))
			end
			table.insert(beams, { b = d, a = d.Width0, z = d.Width1, c0 = d.CurveSize0, c1 = d.CurveSize1 })
		elseif d:IsA("Attachment") then
			table.insert(points, { a = d, at = d.CFrame })
		elseif d:IsA("PointLight") then
			d.Brightness *= 1.5
		end
	end
	local full = radius * 2.6 / WIDE
	local last, lit, dying = 0, false, false
	local center = ground + UP * radius * 0.85
	local function grow(k: number)
		if math.abs(k - last) < last * 0.05 then
			return -- as partículas só são refeitas quando o tamanho muda de verdade
		end
		last = k
		for _, q in ipairs(points) do
			q.a.CFrame = CF(q.at.Position * k) * q.at.Rotation
		end
		for _, q in ipairs(clouds) do
			q.e.Size, q.e.Speed = resized(q.size, k), faster(q.speed, k)
			q.e.Acceleration, q.e.ZOffset = q.push * k, q.z * k
		end
	end
	local born = os.clock()
	local function hot(on: boolean)
		for _, q in ipairs(clouds) do
			q.e.Enabled = on
		end
	end
	for _, b in ipairs(balls) do
		b.p.CFrame, b.p.Size = CF(center), Vector3.one * 0.1
	end
	model.Parent = kit.folder()
	task.delay(late + time + 2, model.Destroy, model) -- aconteça o que acontecer, não fica nada para trás
	Formas.animate(late + time, function()
		local now = os.clock() - born - late
		local open = math.clamp((now + 0.25) / 0.6, 0, 1)
		local gone = ramp(now, time * 0.62, time) -- o fim: a bola murcha e as colunas afinam
		if now > -0.25 and not lit then
			lit = true
			hot(true)
		end
		if gone > 0.35 and not dying then
			dying = true
			hot(false) -- as últimas chamas terminam sozinhas
		end
		grow(full * math.max(0.05, K.rise(open)))
		local size = full * WIDE * math.max(0.002, K.rise(open) * (1 - gone) ^ 0.6 * (1 + 0.025 * math.sin(now * 31)))
		for _, b in ipairs(balls) do
			b.p.Size, b.p.CFrame = Vector3.one * size * b.wide, CF(center) * ANG(now * 0.7 * b.spin, now * 1.3 * b.spin, 0)
			b.p.Transparency = if now < 0 then 1 else b.alpha + (1 - b.alpha) * gone
		end
		local wide = full * ramp(now, 0, 0.18) * (1 - gone) ^ 1.5
		for _, q in ipairs(beams) do
			q.b.Enabled = wide > 0.01
			q.b.Width0, q.b.Width1 = q.a * wide, q.z * wide
			q.b.CurveSize0, q.b.CurveSize1 = q.c0 * full, q.c1 * full
		end
	end)
	for _, b in ipairs(balls) do
		b.p.Transparency = 1
	end
	hot(false)
	task.wait(1) -- tempo das chamas que ainda estão no ar
	model:Destroy()
end

-- a explosão inteira. Não segura quem chama
function VfxCogumelo.erupt(ground: Vector3, radius: number, time: number, land: (Vector3) -> Vector3)
	local swell = VfxCogumelo.Swell
	local rise = swell + (time - swell) * 0.36 -- primeiro o fogo, inteiro à vista; depois a nuvem sobe de dentro dele
	local crust, earth = shell(ground + UP * radius * 0.04, radius), upheaval(ground, radius, time, land)
	local smoke: ((number) -> ())? = nil
	local bolts = { 0.55, 0.95, 1.4, 1.9 }
	task.spawn(function()
		Formas.animate(time, function(t)
			local now = t * time
			crust(now)
			earth(now)
			if now >= rise then
				local live = smoke or cloud(ground, radius, time - rise)
				smoke = live
				live(now - rise)
			end
			if bolts[1] and now > swell + bolts[1] and t < 0.7 then -- raios do chapéu até o chão
				table.remove(bolts, 1)
				local a = K.rand(0, TAU)
				kit.bolt(ground + UP * radius * 2.3 + K.polar(a, radius * 0.8), land(ground + K.polar(a + 0.4, radius * 1.4)), if #bolts % 2 == 0 then EMBER else PALE, radius * 0.035, 0.28, 2)
			end
		end)
	end)
	task.spawn(VfxCogumelo.fire, ground, radius, swell, (time - swell) * 0.56)
	-- o instante em que a casca cede
	task.delay(swell, function()
		Formas.starburst(ground + UP * radius * 0.5, radius * 0.45, VIOLET, 0.25)
		Formas.thrust(ground, UP, radius * 6, radius * 0.5, VIOLET, 0.8)
		VfxMalha.burst("Onda", CF(ground + UP * 0.8), { Color = PALE, Life = 0.9, From = V(0.8, 0.5, 0.8) * radius, To = V(3.1, 0.9, 3.1) * radius, Turn = 0.5, Hold = 0.15, Shade = true })
		task.delay(0.45, VfxMalha.burst, "Onda", CF(ground + UP * radius * 2.1), { Color = PALE, Life = 0.9, From = V(0.5, 0.25, 0.5) * radius, To = V(2.1, 0.3, 2.1) * radius, Turn = -0.6, Hold = 0.1, Alpha = 0.25 }) -- o anel que a nuvem deixa no ar
	end)
end

return VfxCogumelo
