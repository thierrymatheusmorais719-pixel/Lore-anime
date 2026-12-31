--!strict
-- VfxBijudama (ModuleScript) — ReplicatedStorage > Modules > VfxBijudama
-- A BIJUDAMA do Modo Rikudou, do começo ao fim: a esfera cresce enquanto a tecla é segurada (na boca da Kurama, se ela estiver em campo),
-- voa rasgando o ar, para no lugar, encolhe e estoura por 4 SEGUNDOS: clarão, a cúpula de luz que abre de uma vez, segura fervendo e rompe em fogo (VfxDomoLuz),
-- o chão tremendo do começo ao fim e uma parede de poeira que sai da explosão e passa por cima de tudo em volta.
-- Só desenho, no CLIENTE: o tempo segurando, o raio e o dano são do servidor (Combat.Carga e Combat.Elementos).

local K = require(script.Parent:WaitForChild("LutaKit"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local OrbeRachada = require(script.Parent:WaitForChild("OrbeRachada"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local VfxDomoLuz = require(script.Parent:WaitForChild("VfxDomoLuz"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local AudioConfig = require(script.Parent:WaitForChild("AudioConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))
local CargaConfig = require(script.Parent:WaitForChild("CargaConfig"))
local kit, Formas, V, CF, ANG, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.TAU
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local VIOLET, BLOOD, PALE = rgb(150, 70, 255), rgb(255, 40, 70), rgb(240, 220, 255)
local LIGHT, GOLD = rgb(255, 240, 178), rgb(255, 206, 110) -- as cores da explosão no anime: luz amarela bem clara e o brilho dourado em volta

local VfxBijudama = {}
VfxBijudama.Last = 7 -- segundos de explosão
VfxBijudama.Id = "VendavalRikudouC"
VfxBijudama.Mouths = {} :: { [Model]: () -> Vector3 } -- quem está com a Kurama em campo: a frente da boca dela (GuardiaoCliente)
-- quem está na forma de Quatro Caudas (QuatroCaudas): a boca, o aviso de que a esfera está na frente dela (com o lugar e o diâmetro) e o de que ela saiu
VfxBijudama.Snouts = {} :: { [Model]: { mouth: () -> Vector3, hold: (at: Vector3, size: number) -> (), fire: () -> () } }
local START: { [string]: number } = { VendavalRikudouC = 6, VendavalCaudasC = 2.4 } -- diâmetro da esfera sem carga nenhuma

-- o chakra que ela puxa para se formar: o negativo em bolas vermelhas, o positivo em bolhas azuis de luz, de vários tamanhos
local function tint(i: number): Color3
	return if i % 2 == 0 then (if i % 4 == 0 then rgb(136, 6, 20) else rgb(84, 3, 14)) else rgb(70, 150, 255)
end
local function bulk(i: number): number
	return 0.55 + (i * 7 % 11) * 0.11
end
-- diâmetro da esfera com a carga `k` (0 a 1): cheia, ela tem dez vezes o tamanho do começo (PowerConfig: Esfera). Na boca da Kurama tudo é o dobro
local function sizeOf(k: number, giant: boolean, id: string): number
	return (if giant then 13 else START[id] or 6) * CargaConfig.shown(k, PowerConfig.ability("Vendaval", id))
end
-- a carga com que o golpe saiu, tirada do tamanho dele
local function chargeOf(ability: any): number
	local base: any = PowerConfig.ability("Vendaval", ability.Id)
	return if base then CargaConfig.chargeOf(ability, base) else 0
end
VfxBijudama.charge = chargeOf -- 0 a 1: quanto a tecla foi segurada
-- onde fica o meio da esfera: na frente da boca, ou acima da cabeça de quem usa. Quanto maior, mais longe
local function spot(model: Model?, body: CFrame, size: number): Vector3
	local mouth = model and VfxBijudama.Mouths[model]
	if mouth then
		local at = mouth() + body.LookVector * math.max(size * 0.42, size * 0.5 - 6) -- encosta na boca sem engolir a cabeça
		if size > 40 then -- muito grande, ela sobe em vez de afundar no chão
			local ground = Formas.land(at, 200)
			if ground ~= at then
				at = V(at.X, math.max(at.Y, ground.Y + size * 0.53), at.Z)
			end
		end
		return at
	end
	local snout = model and VfxBijudama.Snouts[model]
	if snout then
		local at = snout.mouth() + body.LookVector * (size * 0.5 + 0.35)
		at = V(at.X, math.max(at.Y, K.floor(body.Position).Y + size * 0.53), at.Z) -- grande, ela sobe em vez de afundar no chão
		snout.hold(at, size)
		return at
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

-- ENQUANTO SEGURA (SegurarPoder): a esfera cresce com a carga; gotas pretas, brancas e roxas entram nela, anéis se fecham em volta e o chão treme e solta pedras
function VfxBijudama.hold(root: BasePart, life: number, keep: (thing: any) -> (), id: string?): (t: number, k: number) -> ()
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
	for i = 1, K.many(46) do
		local piece = K.piece("Esfera", root.CFrame, V(0.1, 0.1, 0.1), tint(i), life, false, if i % 2 == 0 then 0 else 0.45)
		keep(piece.part)
		drops[i] = piece
	end
	local ringAt, stoneAt, full = 0.25, 0.3, false
	return function(t, k)
		local giant = VfxBijudama.Mouths[model] ~= nil
		local size = sizeOf(k, giant, id or VfxBijudama.Id) * math.min(1, 0.2 + t * 2.2) * (1 + (if k >= 1 then 0.035 * math.sin(t * 26) else 0.015 * math.sin(t * 19)))
		local at = spot(model, root.CFrame, size)
		if orb then
			orb.set(at, size, Vector3.zero)
		end
		for i, piece in ipairs(drops) do
			local close = (i * 0.618 + t * (0.8 + 0.7 * k)) % 1 -- vêm de todos os lados e somem dentro dela
			local far = size * (0.45 + 1.5 * (1 - close) ^ 1.4)
			local s = size * bulk(i) * (0.17 - 0.105 * k) * math.min(1, close * 5) * (1.2 - 0.6 * close)
			piece.move(CF(at) * ANG(i * 1.9, i * 2.4 + t * 2.6, 0) * CF(0, 0, far), V(s, s, s))
		end
		local ground = K.floor(root.Position)
		if t > ringAt then
			ringAt = t + 0.5 - 0.22 * k
			kit.groundRing(ground + V(0, 0.4, 0), if k >= 1 then BLOOD else VIOLET, math.max((if giant then 33 else 14) * (0.7 + 0.6 * k), size * 0.75), 0.45, 1 + k)
			near(at, 420, 0.25 + 0.55 * k, 0.3)
		end
		if t > stoneAt then
			stoneAt = t + 0.4
			kit.debris(ground, math.max(if giant then 19 else 6, size * 0.35), 3 + math.floor(4 * k), 26 + 22 * k, 1)
		end
		if k >= 1 and not full then -- cheia: um estalo de luz avisa que é a hora
			full = true
			kit.flash(at, VIOLET, size * 0.35)
			Formas.windDome(at, size * 0.9, 7, size * 0.05, PALE, 0.4)
			kit.cracks(ground, math.max(if giant then 29 else 12, size * 0.4), VIOLET, 8, 2)
		end
	end
end

-- O RESTO DA PREPARAÇÃO depois de soltar: sem segurar, ela nasce aqui mesmo; segurando, já vem do tamanho em que estava e só estremece
function VfxBijudama.cast(s: K.Scene, body: CFrame, time: number)
	local k = chargeOf(s.ability)
	local model = s.model
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local orb = OrbeRachada.new(kit.folder())
	local size = sizeOf(k, model ~= nil and VfxBijudama.Mouths[model] ~= nil, s.ability.Id)
	K.swarm({ n = K.many(28), mesh = "Esfera", alpha = 0.2, size = function(i) return size * 0.1 * bulk(i) end, life = time, color = tint, at = function(i, t)
		local close = (i * 0.618 + t * 2.6) % 1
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
	local size = sizeOf(chargeOf(s.ability), giant, s.ability.Id)
	local orb = OrbeRachada.new(kit.folder())
	local snout = model and VfxBijudama.Snouts[model]
	local from = if giant or snout then spot(model, K.aim(s.pos, s.dir), size) else along(0).Position + V(0, size * 0.4, 0)
	local goal = Formas.land(along(1).Position, 40) + V(0, size * 0.52, 0) -- encosta no chão sem afundar
	local way = if (goal - from).Magnitude > 1 then (goal - from).Unit else s.dir
	if snout then
		snout.fire()
	end
	kit.flash(from, VIOLET, size * 0.4)
	Formas.thrust(from, way, size * 4, size * 0.8, VIOLET, 0.35)
	Formas.windDome(from, size * 1.6, 9, size * 0.06, PALE, 0.45)
	Audio.play("Blast", 0.7, 1.25, from)
	near(from, 420, 1.4, 0.4)
	local tail = kit.anchor(CF(from), time + 1.3) -- o rastro: fumaça roxa que fica para trás
	local smoke = kit.emitter(kit.at(tail), kit.TEX.smoke, rgb(96, 36, 170), { Rate = 34, Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(size * 0.05, size * 0.2), SpreadAngle = Vector2.new(180, 180),
		Size = kit.seq(0, size * 0.42, 1, size * 0.12), Rotation = NumberRange.new(-180, 180), Transparency = kit.seq(0, 0.35, 1, 1), LightEmission = 0.4 })
	task.spawn(function()
		local born, ringAt = os.clock(), 0
		while os.clock() - born < time do
			local k = (os.clock() - born) / time
			local p = from:Lerp(goal, math.min(1, k / 0.8))
			local suck = math.clamp((k - 0.8) / 0.2, 0, 1)
			p -= V(0, size * 0.32 * suck, 0) -- encolhendo, ela desce junto
			orb.set(p, size * (1 - 0.6 * suck), if k < 0.8 then -way else Vector3.zero) -- no alvo ela é sugada para dentro: um respiro antes do estouro
			if k >= ringAt and k < 0.8 then -- o ar se abre em anéis atrás dela
				ringAt = k + 0.22
				kit.ring(K.aim(p, way) * ANG(math.rad(90), 0, 0), PALE, size * 1.5, size * 1.38, 0.4, 0.35)
				kit.dust(K.floor(p), size * 0.6, kit.soil(p).color)
			end
			tail.CFrame = CF(p - way * size * 0.3)
			task.wait()
		end
		smoke.Enabled = false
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

-- CLARÃO: no instante do toque tudo fica claro e, na mesma hora, o ambiente inteiro se tinge de ROXO e volta aos poucos; raios de luz saem rente ao chão e um facho sobe. Um só por explosão, sem piscar.
-- `force` = 0 a 1: quanto a tela clareia para quem está perto (menos com "Reduzir movimento" ou efeitos no mínimo)
local WHITE, HAZE = Color3.new(1, 1, 1), rgb(206, 146, 255) -- o tom do ambiente
local grade: ColorCorrectionEffect?, serial = nil, 0
function VfxBijudama.glare(ground: Vector3, radius: number, force: number, tone: Color3?)
	local hue = tone or VIOLET
	local cam = workspace.CurrentCamera
	local d = if cam then (cam.CFrame.Position - ground).Magnitude else 0
	local reach = 1200 + radius * 6 -- a luz tinge o céu inteiro: quem está em cima da Kurama, bem longe, também vê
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
		local hold = if tone then 0.08 else 0.17
		local rest = if tone then 0.55 else 1 -- com a explosão dourada o roxo é mais leve: carregado, ele deixava a luz dela marrom
		task.spawn(function()
			Formas.animate(2.6, function(t)
				if mine == serial then
					local k = if t < 0.02 then t / 0.02 elseif t < 0.05 then 1 else (1 - (t - 0.05) / 0.95) ^ 6 -- o estalo claro
					local dye = if t < 0.03 then t / 0.03 elseif t < hold then 1 else (1 - (t - hold) / (1 - hold)) ^ 3 -- o roxo: cheio enquanto a cúpula abre; depois sai, para o fogo aparecer na cor dele
					light.Brightness, light.Contrast = (0.42 * k - 0.09 * dye) * top, (0.2 * k + 0.18 * dye) * top -- passado o estalo, tudo em volta escurece em roxo e a cúpula é a única luz
					light.Saturation, light.TintColor = 0.15 * dye * top, WHITE:Lerp(HAZE, math.min(1, dye * top * rest))
				end
			end)
			if mine == serial then
				light:Destroy()
				grade = nil
			end
		end)
	end
	shine(ground + UP * radius * 0.15, WHITE, radius * 0.5, radius * 3.2, 0.5, 0)
	shine(ground + UP * radius * 0.15, hue, radius * 1.4, radius * 7, 1.1, 0.55) -- a luz roxa que corre para fora
	kit.emitter(kit.at(kit.anchor(CF(ground + UP * 0.6), 0.9)), kit.TEX.glow, hue:Lerp(WHITE, 0.45), { Lifetime = NumberRange.new(0.8), Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, EmissionDirection = Enum.NormalId.Top, -- o chão aceso, sem borda
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Size = kit.seq(0, radius * 2, 0.4, radius * 6, 1, radius * 7), Transparency = kit.seq(0, 0, 0.3, 0.25, 1, 1), LightEmission = 1, Brightness = 3 }):Emit(1)
	Formas.spikes(ground + UP * radius * 0.2, Color3.new(1, 1, 1), 14, radius * 0.3, radius * 4.4, radius * 0.26, 0.5)
	Formas.thrust(ground, UP, radius * 7, radius * 0.3, PALE, 0.6)
	kit.light(kit.anchor(CF(ground + UP * radius * 0.5), 1.5), hue:Lerp(WHITE, 0.3), 60, 1.4)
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
		return V(ground.X, heights[math.floor(i)], ground.Z) + V(math.cos(a), 0, math.sin(a)) * (from + (to - from) * k)
	end
	for i = 1, n do
		local host = kit.anchor(CF(place(i, 0)), time + 2.6)
		host.Name = "OndaDePoeira"
		local out = V(math.cos(i / n * TAU), 0, math.sin(i / n * TAU))
		local e = kit.emitter(kit.at(host), kit.TEX.smoke, if i % 3 == 0 then tint:Lerp(soil, 0.7) else tint, { Rate = 9, Lifetime = NumberRange.new(1, 1.7), Speed = NumberRange.new(size * 0.3, size * 0.95), SpreadAngle = Vector2.new(30, 30),
			Acceleration = out * size * 0.5 + V(0, size * 0.12, 0), Drag = 1.2, Size = kit.seq(0, size * 0.45, 0.35, size, 1, size * 1.35), RotSpeed = NumberRange.new(-50, 50), Rotation = NumberRange.new(-180, 180),
			Transparency = kit.seq(0, 0.4, 0.12, 0.08, 0.55, 0.4, 1, 1), LightEmission = 0, LightInfluence = 1 })
		hosts[i], emitters[i] = host, e
	end
	local light: { any } = {}
	local crest: { any } = {} -- a crista: tufos esculpidos que rolam para a frente, no meio da poeira solta
	if VfxMalha.has("Nuvem1") then
		for i = 1, n do
			-- também em duas tintas chapadas: o corpo e as manchas claras
			local kind = i % 3 + 1
			crest[i] = VfxMalha.new("Nuvem" .. kind, CF(place(i, 0)), Vector3.one, { Color = tint:Lerp(K.BLACK, 0.1 + 0.05 * kind), Life = time + 0.3 })
			light[i] = VfxMalha.new("Miolo" .. kind, CF(place(i, 0)), Vector3.one, { Color = tint:Lerp(K.WHITE, 0.06), Life = time + 0.3 })
		end
	end
	local cam, passed, turn, grown = workspace.CurrentCamera, false, 0, 0
	task.spawn(function()
		Formas.animate(time, function(t)
			local k = 1 - (1 - t) ^ 1.7 -- sai com tudo e vai perdendo força
			turn = turn % n + 1 -- o chão é medido em um rolo por quadro: barato, e a poeira acompanha morro e ladeira
			heights[turn] = land(place(turn, k)).Y
			for i, host in ipairs(hosts) do
				host.CFrame = CF(place(i, k) + UP * size * 0.2)
				local lump = crest[i]
				if lump then
					local s = size * (0.42 + 0.75 * k + 0.12 * math.sin(i * 2.7)) * math.min(1, t * 9) * (1 - math.clamp((t - 0.6) / 0.4, 0, 1) ^ 2)
					local cf, bulk = CF(place(i + 0.5, k * (0.97 + 0.03 * math.sin(i * 5))) + UP * s * 0.18) * ANG(0, -(i + 0.5) / n * TAU, 0) * ANG(0, 0, -k * 5), V(1, 0.62, 1.55) * math.max(0.05, s)
					lump.move(cf, bulk)
					if light[i] then
						light[i].move(cf, bulk * 1.03)
					end
				end
			end
			if k > grown + 0.2 then -- quanto mais longe, mais larga a nuvem: a parede não abre buracos
				grown = k
				local wide = size * (1 + 1.1 * k)
				for _, e in ipairs(emitters) do
					e.Size = kit.seq(0, wide * 0.45, 0.35, wide, 1, wide * 1.35)
				end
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

function VfxBijudama.boom(s: K.Scene, _goal: Vector3, ground: Vector3, radius: number)
	local big = chargeOf(s.ability)
	local soil = kit.soil(ground).color
	radius *= 1.12 + 0.2 * big -- o clarão passa um pouco do círculo do dano
	-- 0. o clarão, assim que ela toca o chão
	VfxBijudama.glare(ground, radius, 0.85 + 0.15 * big, if VfxDomoLuz.pink() then GOLD else nil)
	-- 1. a explosão abre e engole tudo; o chão racha e as ondas correm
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
	VfxBijudama.wave(ground, radius * 0.9, radius * (4.6 + big), soil, last - 2)
	VfxDomoLuz.erupt(ground, radius, last, land)
	Formas.crater(ground, radius * 0.5, VIOLET, 9)
	kit.cracks(ground, radius * 1.05, VIOLET, 14, last + 2)
	for i = 0, 1 do
		task.delay(i * 0.16, kit.groundRing, ground + V(0, 0.6, 0), if i == 0 then PALE else BLOOD, radius * (1.05 + i * 0.5), 0.8, 3 + big * 2)
	end
	kit.debris(ground, radius * 0.5, 24, 84, 2.2)
	kit.rocks(ground, radius * 0.6, 18, 3.4)
	kit.dust(ground, radius * 1.4, soil)
	kit.light(kit.anchor(CF(ground + UP * radius * 0.4), 2.6), LIGHT, 60, 2.4)
	-- 2. o momento mais forte: a coluna de luz sobe, e com ela brasas e meteoros
	task.wait(VfxDomoLuz.open(last))
	VfxBijudama.quake(ground, 700, 1.2 + big, 1.2)
	if VfxDomoLuz.pink() then -- a explosão do arquivo já traz os próprios anéis, ventos e fumaça
		Formas.meteors(ground + UP * radius * 0.4, LIGHT, 12, radius * 2.2, 1.6 + big, ground.Y)
		kit.embers(ground + UP * 6, LIGHT, 60, 80, -8)
		kit.light(kit.anchor(CF(ground + UP * radius * 0.4), last * 0.5), LIGHT, 60, 2.4)
		return
	end
	Formas.windDome(ground + UP * 2, radius * 1.7, 14, 1.6 + big, PALE, 0.8)
	Formas.meteors(ground + UP * radius * 0.4, VIOLET, 12, radius * 2.2, 1.6 + big, ground.Y)
	kit.embers(ground + UP * 6, VIOLET, 60, 80, -8)
	kit.pack("Explosao", ground + UP * radius * 0.35, { Scale = radius * 0.125, Color = rgb(214, 130, 255), Hot = PALE })
end

return VfxBijudama
