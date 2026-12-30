--!strict
-- VfxBijudama (ModuleScript) — ReplicatedStorage > Modules > VfxBijudama
-- A BIJUDAMA do Modo Rikudou, do começo ao fim: a esfera rachada cresce enquanto a tecla é segurada (na boca da Kurama, se ela estiver em campo),
-- voa rasgando o ar, para no lugar, encolhe e estoura por 4 SEGUNDOS: clarão, a cúpula negra rachada, a cúpula de luz que continua crescendo com a coluna subindo ao céu,
-- o chão tremendo do começo ao fim e uma parede de poeira que sai da explosão e passa por cima de tudo em volta.
-- Só desenho, no CLIENTE: o tempo segurando, o raio e o dano são do servidor (Combat.Carga e Combat.Elementos).

local K = require(script.Parent:WaitForChild("LutaKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local OrbeRachada = require(script.Parent:WaitForChild("OrbeRachada"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local AudioConfig = require(script.Parent:WaitForChild("AudioConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local kit, Formas, V, CF, ANG, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.TAU
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local VIOLET, BLOOD, PALE, DEEP = rgb(150, 70, 255), rgb(255, 40, 70), rgb(240, 220, 255), rgb(84, 20, 190)

local VfxBijudama = {}
VfxBijudama.Last = 4 -- segundos de explosão
VfxBijudama.Id = "VendavalRikudouC"
VfxBijudama.Mouths = {} :: { [Model]: () -> Vector3 } -- quem está com a Kurama em campo: a frente da boca dela (GuardiaoCliente)

-- diâmetro da esfera com a carga `k` (0 a 1): na boca da Kurama ela é enorme
local function sizeOf(k: number, giant: boolean): number
	return if giant then 18 + 42 * k else 6 + 13 * k
end
-- a carga com que o golpe saiu, tirada do tamanho dele
local function chargeOf(ability: any): number
	local base: any = PowerConfig.ability("Vendaval", VfxBijudama.Id)
	return if base then math.clamp(ability.Size / base.Size - 1, 0, 1) else 0
end
-- onde fica o meio da esfera: na frente da boca, ou acima da cabeça de quem usa. Quanto maior, mais longe
local function spot(model: Model?, body: CFrame, size: number): Vector3
	local mouth = model and VfxBijudama.Mouths[model]
	if mouth then
		return mouth() + body.LookVector * size * 0.42
	end
	return body.Position + V(0, 4.2 + size * 0.55, 0) + body.LookVector * 1.5
end
local function near(p: Vector3, far: number, power: number, time: number)
	local cam = workspace.CurrentCamera
	local d = if cam then (cam.CFrame.Position - p).Magnitude else far
	if d < far then
		local CameraCine = require(script.Parent:WaitForChild("CameraCine")) -- só na hora: a câmera precisa do jogador já na tela
		CameraCine.shake(power * (1 - 0.7 * d / far), time)
		if CameraCine.Tremble and not CameraCine.Active then
			CameraCine.Tremble(power * (1 - 0.7 * d / far), time)
		end
	end
end

-- ENQUANTO SEGURA (SegurarPoder): a esfera cresce com a carga; pingos roxos e vermelhos entram nela, anéis se fecham em volta e o chão treme e solta pedras
function VfxBijudama.hold(root: BasePart, life: number, keep: (thing: any) -> ()): (t: number, k: number) -> ()
	local model = root.Parent :: Model
	local orb: OrbeRachada.Orbe?, over = nil, false
	task.spawn(function() -- na primeira vez a malha ainda pode estar chegando: o resto do efeito não espera por ela
		local made = OrbeRachada.new(kit.folder())
		if over then
			made.destroy()
		else
			orb = made
		end
	end)
	keep(function()
		over = true
		if orb then
			orb.destroy()
			orb = nil
		end
	end)
	local drops = {}
	for i = 1, K.many(22) do
		local piece = K.piece("Gota", root.CFrame, V(0.1, 0.1, 0.1), if i % 2 == 0 then VIOLET else BLOOD, life, false)
		keep(piece.part)
		drops[i] = piece
	end
	local ringAt, stoneAt, full = 0.25, 0.3, false
	return function(t, k)
		local giant = VfxBijudama.Mouths[model] ~= nil
		local size = sizeOf(k, giant) * math.min(1, 0.2 + t * 2.2) * (1 + (if k >= 1 then 0.035 * math.sin(t * 26) else 0.015 * math.sin(t * 19)))
		local at = spot(model, root.CFrame, size)
		if orb then
			orb.set(at, size, Vector3.zero)
		end
		for i, piece in ipairs(drops) do
			local close = (i / #drops + t * (1.3 + k)) % 1 -- vêm de todos os lados e somem dentro dela
			local far = size * (0.45 + 1.7 * (1 - close) ^ 1.4)
			local s = size * 0.085 * math.min(1, close * 5) * (1.2 - 0.6 * close)
			piece.move(CF(at) * ANG(i * 1.9, i * 2.4 + t * 2.6, 0) * CF(0, 0, far) * ANG(math.rad(90), 0, 0), V(s, s * 2.6, s))
		end
		local ground = K.floor(root.Position)
		if t > ringAt then
			ringAt = t + 0.5 - 0.22 * k
			kit.groundRing(ground + V(0, 0.4, 0), if k >= 1 then BLOOD else VIOLET, (if giant then 46 else 14) * (0.7 + 0.6 * k), 0.45, 1 + k)
			near(at, 420, 0.25 + 0.55 * k, 0.3)
		end
		if t > stoneAt then
			stoneAt = t + 0.4
			kit.debris(ground, if giant then 26 else 6, 3 + math.floor(4 * k), 26 + 22 * k, 1)
		end
		if k >= 1 and not full then -- cheia: um estalo de luz avisa que é a hora
			full = true
			kit.flash(at, VIOLET, size * 0.35)
			Formas.windDome(at, size * 0.9, 7, size * 0.05, PALE, 0.4)
			kit.cracks(ground, if giant then 40 else 12, VIOLET, 8, 2)
		end
	end
end

-- O RESTO DA PREPARAÇÃO depois de soltar: sem segurar, ela nasce aqui mesmo; segurando, já vem do tamanho em que estava e só estremece
function VfxBijudama.cast(s: K.Scene, body: CFrame, time: number)
	local k = chargeOf(s.ability)
	local model = s.model
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local orb = OrbeRachada.new(kit.folder())
	local size = sizeOf(k, model ~= nil and VfxBijudama.Mouths[model] ~= nil)
	K.swarm({ n = K.many(16), mesh = "Gota", size = size * 0.09, life = time, color = function(i) return if i % 2 == 0 then VIOLET else BLOOD end, at = function(i, t)
		local close = (i / 16 + t * 2.6) % 1
		return CF(orb.Position) * ANG(i * 1.9, i * 2.4 + t * 4, 0) * CF(0, 0, size * (0.5 + 1.6 * (1 - close)))
	end })
	task.spawn(function()
		local born = os.clock()
		while os.clock() - born < time do
			local t = (os.clock() - born) / time
			local now = size * (if k > 0.02 then 1 - 0.22 * t * t else 0.15 + 0.85 * t ^ 0.7) -- segurada, ela se aperta antes de sair
			orb.set(spot(model, if root and root:IsA("BasePart") then root.CFrame else body, now), now, Vector3.zero)
			task.wait()
		end
		orb.destroy()
	end)
end

function VfxBijudama.fly(s: K.Scene, along: (t: number) -> CFrame, time: number)
	local model = s.model
	local giant = model ~= nil and VfxBijudama.Mouths[model] ~= nil
	local size = sizeOf(chargeOf(s.ability), giant)
	local orb = OrbeRachada.new(kit.folder())
	local from = if giant then spot(model, K.aim(s.pos, s.dir), size) else along(0).Position + V(0, size * 0.4, 0)
	local goal = along(1).Position + V(0, size * 0.2, 0)
	local way = if (goal - from).Magnitude > 1 then (goal - from).Unit else s.dir
	kit.flash(from, VIOLET, size * 0.4)
	Formas.thrust(from, way, size * 4, size * 0.8, VIOLET, 0.35)
	Formas.windDome(from, size * 1.6, 9, size * 0.06, PALE, 0.45)
	Audio.play("Blast", 0.7, 1.25, from)
	near(from, 420, 1.4, 0.4)
	task.spawn(function()
		local born, ringAt = os.clock(), 0
		while os.clock() - born < time do
			local k = (os.clock() - born) / time
			local p = from:Lerp(goal, math.min(1, k / 0.8))
			orb.set(p, size * (1 - 0.6 * math.clamp((k - 0.8) / 0.2, 0, 1)), if k < 0.8 then -way else Vector3.zero) -- no alvo ela é sugada para dentro: um respiro antes do estouro
			if k >= ringAt and k < 0.8 then -- o ar se abre em anéis atrás dela
				ringAt = k + 0.22
				kit.ring(K.aim(p, way) * ANG(math.rad(90), 0, 0), PALE, size * 1.5, size * 1.38, 0.4, 0.35)
				kit.dust(K.floor(p), size * 0.6, kit.soil(p).color)
			end
			task.wait()
		end
		orb.destroy()
	end)
end

-- o chão embaixo deste ponto, medido um pouco de cima para acompanhar morro; sem chão ali, fica na altura do próprio ponto
local function land(p: Vector3): Vector3
	local top = p + UP * 14
	local g = K.floor(top)
	return if math.abs(g.Y - (top.Y + kit.GROUND.Y)) < 0.01 then p else g
end
-- uma bola de luz lisa que cresce e se apaga
local function shine(at: Vector3, color: Color3, from: number, to: number, time: number, alpha: number)
	local ball = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, color, Vector3.one * from, CF(at), time + 0.1)
	ball.Transparency = alpha
	kit.tween(ball, time, { Size = Vector3.one * to, Transparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
end

-- CLARÃO: no instante do toque tudo fica branco e volta aos poucos; raios de luz saem rente ao chão e um facho sobe. Um só por explosão, sem piscar.
-- `force` = 0 a 1: quanto a tela clareia para quem está perto (menos com "Reduzir movimento" ou efeitos no mínimo)
local grade: ColorCorrectionEffect?, serial = nil, 0
function VfxBijudama.glare(ground: Vector3, radius: number, force: number)
	local cam = workspace.CurrentCamera
	local d = if cam then (cam.CFrame.Position - ground).Magnitude else 0
	local reach = 160 + radius * 6
	if d < reach then
		if GuiService.ReducedMotionEnabled or Graphics.Current.Effects < 0.6 then
			force *= 0.4
		end
		local g = grade
		if not g or not g.Parent then
			g = Instance.new("ColorCorrectionEffect")
			g.Name = "ClaraoBijudama"
			g.Parent = Lighting
			grade = g
		end
		serial += 1
		local mine, light = serial, g :: ColorCorrectionEffect
		local top = force * (1 - 0.6 * d / reach)
		task.spawn(function()
			Formas.animate(1.1, function(t)
				if mine == serial then
					local k = if t < 0.05 then t / 0.05 elseif t < 0.14 then 1 else (1 - (t - 0.14) / 0.86) ^ 2.6
					light.Brightness, light.Contrast, light.Saturation = 0.62 * top * k, 0.25 * top * k, -0.5 * top * k
				end
			end)
			if mine == serial then
				light:Destroy()
				grade = nil
			end
		end)
	end
	shine(ground + UP * radius * 0.15, Color3.new(1, 1, 1), radius * 0.5, radius * 3.2, 0.5, 0)
	local lit = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, Color3.new(1, 1, 1), V(0.3, radius, radius), CF(ground + UP * 0.3) * ANG(0, 0, math.rad(90)), 0.75) -- o chão aceso
	lit.Transparency = 0.1
	kit.tween(lit, 0.7, { Size = V(0.3, radius * 6, radius * 6), Transparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	Formas.spikes(ground + UP * radius * 0.2, Color3.new(1, 1, 1), 14, radius * 0.3, radius * 4.4, radius * 0.26, 0.5)
	Formas.thrust(ground, UP, radius * 7, radius * 0.3, PALE, 0.6)
	kit.light(kit.anchor(CF(ground + UP * radius * 0.5), 0.9), Color3.new(1, 1, 1), 60, 0.8)
end

-- O TREMOR: começa forte e vai baixando até a explosão acabar. Quem está longe sente menos
function VfxBijudama.quake(ground: Vector3, reach: number, power: number, time: number)
	local cam = workspace.CurrentCamera
	local d = if cam then (cam.CFrame.Position - ground).Magnitude else 0
	if d >= reach then
		return
	end
	power *= (1 - 0.7 * d / reach) * (if GuiService.ReducedMotionEnabled then 0.25 else 1)
	local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
	CameraCine.shake(power, time) -- durante uma cena
	CameraCine.earthquake(power, time) -- com a câmera normal
end

-- A ONDA DE POEIRA: uma parede de rolos de poeira sai da explosão, rente ao chão, e corre para todos os lados até sumir lá longe
function VfxBijudama.wave(ground: Vector3, from: number, to: number, soil: Color3, time: number)
	local n = K.many(22)
	local size = math.clamp(from * 0.55, 10, 58)
	local tint = soil:Lerp(Color3.new(1, 1, 1), 0.22)
	local hosts: { BasePart }, emitters: { ParticleEmitter }, heights = {}, {}, table.create(n, ground.Y)
	local function place(i: number, k: number): Vector3
		local a = i / n * TAU
		return V(ground.X, heights[i], ground.Z) + V(math.cos(a), 0, math.sin(a)) * (from + (to - from) * k)
	end
	for i = 1, n do
		local host = kit.anchor(CF(place(i, 0)), time + 2.6)
		host.Name = "OndaDePoeira"
		local out = V(math.cos(i / n * TAU), 0, math.sin(i / n * TAU))
		local e = kit.emitter(kit.at(host), kit.TEX.smoke, if i % 3 == 0 then tint:Lerp(soil, 0.7) else tint, { Rate = 11, Lifetime = NumberRange.new(1, 1.7), Speed = NumberRange.new(size * 0.3, size * 0.95), SpreadAngle = Vector2.new(30, 30),
			Acceleration = out * size * 0.5 + V(0, size * 0.12, 0), Drag = 1.2, Size = kit.seq(0, size * 0.45, 0.35, size, 1, size * 1.35), RotSpeed = NumberRange.new(-50, 50), Rotation = NumberRange.new(-180, 180),
			Transparency = kit.seq(0, 0.4, 0.12, 0.08, 0.55, 0.4, 1, 1), LightEmission = 0, LightInfluence = 1 })
		hosts[i], emitters[i] = host, e
	end
	local cam, passed, turn = workspace.CurrentCamera, false, 0
	task.spawn(function()
		Formas.animate(time, function(t)
			local k = 1 - (1 - t) ^ 1.7 -- sai com tudo e vai perdendo força
			turn = turn % n + 1 -- o chão é medido em um rolo por quadro: barato, e a poeira acompanha morro e ladeira
			heights[turn] = land(place(turn, k)).Y
			for i, host in ipairs(hosts) do
				host.CFrame = CF(place(i, k) + UP * size * 0.2)
			end
			if cam and not passed and ((cam.CFrame.Position - ground) * K.FLAT).Magnitude < from + (to - from) * k then
				passed = true
				if t > 0.02 then -- a parede chega em quem está olhando: um tranco
					near(cam.CFrame.Position, 10, 1.5, 0.45)
					Audio.play("Vento", 0.8, 0.6)
				end
			end
		end)
		for _, e in ipairs(emitters) do
			e.Enabled = false
		end
	end)
end

-- A CÚPULA DE LUZ: fica no lugar da explosão até o fim, crescendo sempre e perdendo a cor; a coluna atravessa o céu e ondas saem do pé dela
local function sustain(ground: Vector3, radius: number, time: number)
	local center = ground + UP * radius * 0.1
	local layers = { { rgb(255, 250, 255), 1.15, 1.75, 0.1 }, { rgb(206, 130, 255), 1.4, 2.3, 0.35 }, { DEEP, 1.6, 2.8, 0.55 } } -- do miolo para fora: cor, diâmetro no começo e no fim, transparência
	local balls = {}
	for i, l in ipairs(layers) do
		balls[i] = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, l[1] :: Color3, Vector3.one * radius * (l[2] :: number), CF(center), time + 0.2)
	end
	local pillar = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, PALE, V(radius * 7, 1, 1), CF(ground + UP * radius * 3.5) * ANG(0, 0, math.rad(90)), time + 0.2)
	local halo = kit.solid(Enum.PartType.Cylinder, Enum.Material.Neon, VIOLET, V(radius * 7, 1, 1), pillar.CFrame, time + 0.2)
	local beatAt, beat = 0.1, 0
	Formas.animate(time, function(t)
		local fade = math.clamp((t - 0.62) / 0.38, 0, 1) ^ 1.5
		for i, l in ipairs(layers) do
			local a, b, alpha = l[2] :: number, l[3] :: number, l[4] :: number
			balls[i].Size = Vector3.one * radius * (a + (b - a) * K.out(t)) * (1 + 0.012 * math.sin(t * 60 + i))
			balls[i].Transparency = alpha + (1 - alpha) * fade
		end
		local wide = radius * (0.34 + 0.2 * math.sin(math.min(1, t * 1.4) * math.pi)) * (1 - fade)
		pillar.Size, halo.Size = V(radius * 7, wide, wide), V(radius * 7, wide * 1.7, wide * 1.7)
		pillar.Transparency, halo.Transparency = 0.1 + 0.9 * fade, 0.6 + 0.4 * fade
		if t >= beatAt and t < 0.8 then -- a cada batida, uma onda, fogo na beira e pedras para o alto
			beat += 1
			beatAt = t + 0.12
			local r = radius * (1.1 + 0.16 * beat)
			kit.groundRing(ground + V(0, 0.6, 0), if beat % 2 == 0 then BLOOD else PALE, r * 1.5, 0.8, 4)
			for i = 1, 5 do
				local at = land(ground + K.polar(beat * 1.3 + i * TAU / 5, r * 0.8))
				kit.pack("Explosao", at + UP * radius * 0.2, { Scale = radius * 0.11, Color = if i % 2 == 0 then DEEP else rgb(214, 130, 255), Hot = PALE })
				kit.debris(at, radius * 0.2, 3, 60, 2)
			end
			Formas.swirl(CF(ground + UP * radius * (0.3 + 0.25 * beat)), radius * (1.25 - 0.06 * beat), 5, radius * 0.05, if beat % 2 == 0 then VIOLET else PALE, 0.7)
		end
	end)
end

function VfxBijudama.boom(s: K.Scene, _goal: Vector3, ground: Vector3, radius: number)
	local big = chargeOf(s.ability)
	local soil = kit.soil(ground).color
	radius *= 1.12 + 0.2 * big -- o clarão passa um pouco do círculo do dano
	local swell = 0.42 + 0.2 * big -- segundos em que a cúpula cresce
	-- 0. o clarão, assim que ela toca o chão
	VfxBijudama.glare(ground, radius, 0.85 + 0.15 * big)
	-- 1. a cúpula negra rachada brota do chão e engole tudo; o chão abre e as ondas correm
	local cam = workspace.CurrentCamera
	local heard = if cam then 1 - (cam.CFrame.Position - ground).Magnitude / 1400 else 1 -- ouvida de muito longe, mais baixa
	if heard > 0 then
		Audio.play("BijudamaExplode", 1.1 * heard)
		if (AudioConfig.Proprios.BijudamaExplode or "") == "" then
			Audio.play("BijudamaAnime", 0.9 * heard)
		end
		Audio.duck()
	end
	local last = VfxBijudama.Last
	VfxBijudama.quake(ground, 1100, 2.6 + big, last)
	VfxBijudama.wave(ground, radius * 0.9, radius * (4.6 + big), soil, last - 0.3)
	shine(ground + UP * radius * 0.1, PALE, radius * 0.3, radius * 2.1, 0.3, 0.1)
	Formas.crater(ground, radius * 0.5, VIOLET, 9)
	kit.cracks(ground, radius * 1.05, VIOLET, 14, 6)
	for i = 0, 3 do
		task.delay(i * 0.13, kit.groundRing, ground + V(0, 0.6, 0), if i % 2 == 0 then PALE else (if i == 1 then VIOLET else BLOOD), radius * (1.05 + i * 0.35), 0.8, 3 + big * 2)
	end
	kit.debris(ground, radius * 0.5, 24, 84, 2.2)
	kit.rocks(ground, radius * 0.6, 18, 3.4)
	kit.dust(ground, radius * 1.4, soil)
	local dome = OrbeRachada.new(kit.folder())
	Formas.animate(swell, function(k)
		local grown = 1 - (1 - k) ^ 3
		dome.set(ground + UP * radius * 0.12, radius * (0.25 + 1.45 * grown) * (1 + 0.012 * math.sin(k * 60)), Vector3.zero)
	end)
	dome.destroy()
	-- 2. a cúpula se parte: clarão, fogo roxo em coroa, e a coluna de luz sobe ao céu
	task.spawn(sustain, ground, radius, last - swell)
	Formas.starburst(ground + UP * radius * 0.35, radius * 0.4, VIOLET, 0.3)
	Formas.windDome(ground + UP * 2, radius * 1.5, 16, 1.6 + big, PALE, 0.9)
	Formas.thrust(ground, UP, radius * 5, radius * 0.55, VIOLET, 0.95)
	Formas.meteors(ground + UP * radius * 0.4, VIOLET, 12, radius * 2.2, 1.6 + big, ground.Y)
	K.loose(ground + UP * radius * 0.3, { mesh = "Rocha", n = 16, size = radius * 0.07, spread = radius * 1.2, up = 70, life = 1.8, color = rgb(26, 18, 34), matte = true }) -- os cacos da casca
	kit.embers(ground + UP * 6, VIOLET, 70, 80, -8)
	local function fire(at: Vector3, size: number, color: Color3)
		kit.pack("Explosao", at, { Scale = size / 10, Color = color, Hot = PALE })
	end
	fire(ground + UP * radius * 0.35, radius * 1.25, rgb(214, 130, 255))
	local crown = K.many(8)
	for i = 1, crown do
		local a = i / crown * TAU
		task.delay(0.05 + i * 0.02, fire, ground + V(math.cos(a) * radius * 0.7, radius * 0.16, math.sin(a) * radius * 0.7), radius * 0.72, if i % 2 == 0 then DEEP else BLOOD:Lerp(VIOLET, 0.35))
	end
	for i = 1, 4 do -- o cogumelo: sobe estreito e abre em cima
		task.delay(0.08 + i * 0.09, fire, ground + UP * radius * (0.35 + i * 0.4), radius * (if i == 4 then 1.5 else 0.85), if i % 2 == 0 then rgb(196, 96, 255) else VIOLET)
	end
	local high = ground + UP * radius * 1.7
	task.delay(0.42, kit.ring, CF(high), PALE, radius * 1.5, radius * 1.38, 0.7, 0.3) -- o anel de nuvem em volta da coluna
	kit.light(kit.anchor(CF(ground + UP * radius * 0.4), 1.4), VIOLET, 60, 1.2)
	task.delay(0.35, kit.dust, ground, radius * 1.7, soil)
	-- 3. a parede de poeira corre pelo chão muito além da explosão, e estouros menores acompanham
	local far = K.many(12)
	K.swarm({ n = far, mesh = "Rocha", size = function() return radius * K.rand(0.05, 0.11) end, matte = true, color = soil, life = 1.3, at = function(i, t)
		local a, go = i / far * TAU + 0.2, K.out(t)
		return CF(ground + V(math.cos(a), 0, math.sin(a)) * radius * (0.8 + 1.7 * go) + UP * radius * 0.7 * math.sin(math.min(1, t * 1.05) * math.pi)) * ANG(t * 9 + i, i, t * 7)
	end })
	for ring = 1, 3 do
		task.delay(0.12 * ring, function()
			local r = radius * (1 + ring * 0.45)
			kit.groundRing(ground + V(0, 0.6, 0), if ring == 2 then BLOOD else PALE, r * 1.25, 0.7, 4)
			for i = 1, 6 do
				local at = land(ground + V(math.cos(i * 1.05 + ring), 0, math.sin(i * 1.05 + ring)) * r)
				kit.dust(at, radius * 0.5, soil)
			end
		end)
	end
end

return VfxBijudama
