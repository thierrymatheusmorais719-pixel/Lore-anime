--!strict
-- VfxDomoLuz (ModuleScript) — ReplicatedStorage > Modules > VfxDomoLuz
-- O corpo da explosão da Bijudama: a explosão rosa do arquivo do dono do jogo (VfxExplosaoRosa), com o chão se erguendo e as pedras flutuando em volta.
-- Se esse modelo ainda não chegou no aparelho do jogador, entra no lugar a CÚPULA DE LUZ de antes, feita por código:
--   1. um ponto branco com um risco de luz para cima e para os lados   2. a cúpula abre de uma vez, branca por dentro e roxa na borda, com línguas de energia girando
--   3. ela SEGURA aberta: ferve, solta raios, o chão se ergue em volta e as pedras flutuam   4. rompe num clarão, o fogo do pacote queima lá dentro e a poeira varre tudo
-- Um laço só move tudo, e tudo some afinando. Só desenho, no CLIENTE. Usada pela Bijudama do Naruto (VfxBijudama) e pela da raposa (FoxClient).

local K = require(script.Parent:WaitForChild("LutaKit"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local VfxExplosaoRosa = require(script.Parent:WaitForChild("VfxExplosaoRosa"))
local kit, Formas, V, CF, ANG, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.TAU
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local LILAC, DEEP = rgb(196, 112, 255), rgb(116, 40, 236)
local VIOLET, PALE = rgb(150, 70, 255), rgb(246, 226, 255)
local EMBER = rgb(255, 84, 140)

local VfxDomoLuz = {}
VfxDomoLuz.Wide = 1.75 -- raio da cúpula aberta, em raios da explosão
-- a explosão do arquivo já pode tocar?
function VfxDomoLuz.pink(): boolean
	return VfxExplosaoRosa.ready()
end
-- segundos até o momento mais forte, para uma explosão de `time` segundos: a coluna de luz sobe (ou, na de reserva, a cúpula rompe)
function VfxDomoLuz.open(time: number): number
	return time * (if VfxDomoLuz.pink() then VfxExplosaoRosa.Beam else 0.5)
end

type Form = { move: (cf: CFrame, size: Vector3) -> (), part: BasePart }
local function form(name: string, color: Color3, life: number, matte: boolean): Form?
	return VfxMalha.new(name, CF(0, -500, 0), Vector3.one * 0.1, { Color = color, Life = life, Matte = matte })
end
local function ramp(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

-- 1 a 4: a cúpula. Devolve o passo de cada quadro, com o tempo em segundos
local function dome(ground: Vector3, radius: number, time: number): (now: number) -> ()
	local open = VfxDomoLuz.open(time)
	local full = radius * VfxDomoLuz.Wide
	local life = time + 0.5
	local function glow(name: string, color: Color3): BasePart
		local p = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, color, Vector3.one, CF(ground), life)
		p.Name = name
		return p
	end
	-- três bolas de luz, uma dentro da outra: miolo branco, corpo lilás e a borda roxa, mais transparente. É a borda que dá volume
	local core, body, rim = glow("DomoMiolo", Color3.new(1, 1, 1)), glow("DomoCorpo", LILAC), glow("DomoBorda", DEEP)
	local licks, strands, fringe = form("Luz1", VIOLET, life, false), form("Luz2", PALE, life, false), form("Luz3", PALE, life, false)
	-- o miolo aceso: um brilho macio sempre virado para a câmera, na frente das bolas. Do branco no meio ao roxo na beira, sem risco nenhum
	local heart = kit.emitter(kit.at(core), kit.TEX.glow, Color3.new(1, 1, 1), { Rate = 16, Lifetime = NumberRange.new(0.2), Speed = NumberRange.new(0.01), Size = kit.seq(0, 1, 1, 1), Transparency = kit.seq(0, 1, 0.4, 0.45, 0.6, 0.45, 1, 1),
		LightEmission = 0.6, LightInfluence = 0, Brightness = 2, Rotation = NumberRange.new(-180, 180), LockedToPart = true })
	local lit = 0
	return function(now)
		local out = ramp(now, open, open + 0.55) -- 0 fechada, 1 já rompeu
		local grow = 0.06 + 0.94 * K.out(ramp(now, 0.12, 0.8)) -- um instante parada no ponto, e abre de uma vez
		local boil = 1 + 0.012 * math.sin(now * 37) + 0.008 * math.sin(now * 61)
		local r = full * grow * (1 + 0.22 * ramp(now, 0.8, open)) * boil
		local pull = 1 - 0.1 * math.sin(math.pi * ramp(now, open - 0.28, open + 0.02)) -- encolhe um pouco antes de romper
		r *= pull
		local mid = ground + UP * r * 0.16
		local at = CF(mid)
		core.Size, core.CFrame = Vector3.one * r * 1.72 * (1 - 0.35 * out), at
		core.Transparency = out ^ 0.6
		if math.abs(r - lit) > lit * 0.06 then -- a partícula só é refeita quando o tamanho muda de verdade
			lit = r
			heart.Size, heart.ZOffset = NumberSequence.new(r * 2.1), r * 1.1
		end
		if out > 0 and heart.Enabled then
			heart.Enabled = false
		end
		body.Size, body.CFrame = Vector3.one * r * (1.9 + 0.3 * out), at
		body.Transparency = 0.35 + 0.65 * out ^ 0.7
		rim.Size, rim.CFrame = Vector3.one * r * (2.1 + 1.1 * out), at
		rim.Transparency = 0.5 + 0.5 * out ^ 0.7
		local thin = 1 - out ^ 2
		if licks then
			licks.move(at * ANG(0, -now * 1.5, 0), V(1, thin, 1) * r * (0.92 + 0.03 * math.sin(now * 9) + 0.75 * out) + Vector3.one * 0.05)
			licks.part.Color = VIOLET:Lerp(PALE, 0.25 + 0.2 * math.sin(now * 5)) -- mergulhadas na luz: só as pontas aparecem, como labaredas na borda
			licks.part.Transparency = out ^ 1.5
		end
		if strands then
			strands.move(at * ANG(0, now * 2.4, 0), V(1, thin, 1) * r * (0.9 + 1.0 * out) + Vector3.one * 0.05)
			strands.part.Color = PALE:Lerp(LILAC, 0.4 + 0.3 * math.sin(now * 7 + 1))
			strands.part.Transparency = out ^ 1.5
		end
		if fringe then -- a franja: a luz que escapa por baixo e corre pelo chão, pulsando
			local beat = 1 + 0.09 * math.sin(now * 13)
			fringe.move(CF(ground + UP * 0.4) * ANG(0, now * 0.5, 0), V(beat * (1 + 0.9 * out), thin * (0.8 + 0.4 * beat), beat * (1 + 0.9 * out)) * r + Vector3.one * 0.05)
			fringe.part.Color = PALE:Lerp(VIOLET, 0.3 + 0.5 * out)
			fringe.part.Transparency = out ^ 1.5
		end
	end
end

-- as pedras arrancadas do chão flutuam em volta da cúpula enquanto ela segura; quando rompe, são jogadas para longe
local function floating(ground: Vector3, radius: number, time: number)
	local open, dark = VfxDomoLuz.open(time), kit.soil(ground).color:Lerp(K.BLACK, 0.35)
	local n, life = K.many(16), open + 1.3
	K.swarm({ n = n, mesh = "Rocha", size = function(i) return radius * (0.05 + 0.03 * (i * 7 % 5)) end, life = life, matte = true, color = dark, scale = function(t)
		return math.min(1, t * 5) * (1 - ramp(t, 0.85, 1) ^ 2)
	end, at = function(i, t)
		local now, a = t * life, i * 2.39996
		local up = radius * (0.2 + 0.09 * (i * 3 % 7)) * K.out(ramp(now, 0.45 + 0.05 * (i % 5), open))
		local e = math.max(0, now - open)
		local far = radius * VfxDomoLuz.Wide * (1.3 + 0.06 * (i % 4)) + radius * 2.6 * (1 - math.exp(-1.6 * e))
		return CF(ground + K.polar(a + now * 0.25, far, up + radius * 1.1 * e - radius * 1.7 * e * e)) * ANG(now * 1.7 + i, now * 1.1, i)
	end })
end

-- lajes de terra que se erguem quando a onda passa e voltam para o chão
local function upheaval(ground: Vector3, radius: number, time: number, land: (Vector3) -> Vector3): (now: number) -> ()
	local soil = kit.soil(ground)
	local slabs: { { f: Form, cf: CFrame, size: Vector3, born: number } } = {}
	for ring = 0, 2 do
		local n = K.many(9 + ring * 3)
		for i = 1, n do
			local a = (i + K.rand(-0.3, 0.3)) / n * TAU + ring * 0.5
			local far, tall = radius * (1.95 + ring * 0.42) * K.rand(0.94, 1.06), radius * (0.3 - ring * 0.06) * K.rand(0.6, 1.25)
			local f = form("Rocha", soil.color:Lerp(K.BLACK, K.rand(0.15, 0.45)), time + 0.4, true)
			if not f then
				break -- a malha ainda não chegou: fica sem as lajes
			end
			table.insert(slabs, { f = f, cf = CF(land(ground + K.polar(a, far))) * ANG(0, -a, 0) * ANG(0, 0, -K.rand(0.35, 0.75)), size = V(tall * 0.36, tall, tall * K.rand(0.5, 0.85)), born = 0.3 + ring * 0.14 + K.rand(0, 0.05) })
		end
	end
	return function(now)
		for _, s in ipairs(slabs) do
			local up = K.rise(ramp(now, s.born, s.born + 0.2)) * (1 - ramp(now, time * 0.62, time) ^ 2)
			s.f.move(s.cf * CF(0, s.size.Y * (up * 1.1 - 1), 0), s.size)
		end
	end
end

-- o fogo do arquivo: a bola de lava, as chamas em volta, as colunas de luz para cima e as ondas no chão. `late` = segundos até a cúpula romper,
-- `time` = quanto tempo queima. As chamas do arquivo demoram a aparecer: aqui elas correm FAST vezes mais rápido e acendem um pouco antes, dentro da cúpula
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
function VfxDomoLuz.fire(ground: Vector3, radius: number, late: number, time: number)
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
	local full = radius * 3.3 / WIDE
	local last, lit, dying = 0, false, false
	local center = ground + UP * radius * 0.25 -- meio enterrada: o que se vê é um clarão de fogo saindo do chão, não uma bola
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
			b.p.Transparency = if now < 0 then 1 else b.alpha + (1 - b.alpha) * ramp(now, 0.15, time * 0.45) -- a bola se desfaz logo; quem fica são as chamas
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
function VfxDomoLuz.erupt(ground: Vector3, radius: number, time: number, land: (Vector3) -> Vector3)
	local open = VfxDomoLuz.open(time)
	if VfxDomoLuz.pink() then
		local earth = upheaval(ground, radius, time, land)
		floating(ground, radius, time)
		task.spawn(Formas.animate, time, function(t)
			earth(t * time)
		end)
		task.spawn(VfxExplosaoRosa.play, ground, radius, time)
		return
	end
	local light, earth = dome(ground, radius, time), upheaval(ground, radius, time, land)
	-- o risco de luz do primeiro instante: para cima e deitado, atravessando o ponto do impacto
	Formas.thrust(ground, UP, radius * 7, radius * 0.16, Color3.new(1, 1, 1), 0.45)
	VfxMalha.burst("Onda", CF(ground + UP * 0.8), { Color = PALE, Life = 0.8, From = V(0.3, 0.2, 0.3) * radius, To = V(4.4, 0.7, 4.4) * radius, Turn = 0.4, Hold = 0.15, Alpha = 0.2 })
	floating(ground, radius, time)
	local nextBolt = 0.75
	task.spawn(function()
		Formas.animate(time, function(t)
			local now = t * time
			light(now)
			earth(now)
			if now > nextBolt and now < open then -- raios saem da cúpula e batem no chão em volta
				nextBolt = now + 0.2
				local a = K.rand(0, TAU)
				local top = ground + UP * radius * K.rand(0.5, 1.15) + K.polar(a, radius * VfxDomoLuz.Wide * 0.8)
				kit.bolt(top, land(ground + K.polar(a + K.rand(-0.35, 0.35), radius * K.rand(2.2, 3))), if math.random() < 0.4 then EMBER else VIOLET, radius * 0.03, 0.24, 2)
			end
		end)
	end)
	task.spawn(VfxDomoLuz.fire, ground, radius, open - 0.1, time - open + 0.1)
	-- o instante em que a cúpula rompe
	task.delay(open, function()
		Formas.starburst(ground + UP * radius * 0.5, radius * 0.45, VIOLET, 0.25)
		Formas.thrust(ground, UP, radius * 6, radius * 0.5, VIOLET, 0.8)
		VfxMalha.burst("Onda", CF(ground + UP * 0.8), { Color = PALE, Life = 0.9, From = V(1.7, 0.5, 1.7) * radius, To = V(5, 0.9, 5) * radius, Turn = 0.5, Hold = 0.15, Shade = true })
		VfxMalha.burst("Coroa", CF(ground + UP * radius * 0.2), { Color = VIOLET, Life = 0.6, From = V(1.4, 1.3, 1.4) * radius, To = V(3.2, 2.3, 3.2) * radius, Turn = 0.3, Hold = 0.05, Alpha = 0.25 })
	end)
end

return VfxDomoLuz
