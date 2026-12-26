--!strict
-- VigiaArtes (ModuleScript) — ReplicatedStorage > Modules > VigiaArtes
-- O desenho dos golpes próprios do Vigia da Tempestade (GameConfig.VigiaArsenal, teclas 1 a 6 com ele em campo): a pose do gigante, os
-- efeitos, os sons e a câmera. Só no CLIENTE: alvo, dano e recarga são do servidor (VigiaCampo). Tudo some sozinho em poucos segundos.

local Modules = script.Parent
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local VigiaAlado = require(Modules:WaitForChild("VigiaAlado"))
local VfxMalha = require(Modules:WaitForChild("VfxMalha"))
local VfxFormas = require(Modules:WaitForChild("VfxFormas"))
local VfxFlip = require(Modules:WaitForChild("VfxFlip"))
local Vfx = require(Modules:WaitForChild("Vfx"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local Audio = require(Modules:WaitForChild("Audio"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local kit = Vfx.kit
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local LILAC, PALE, DEEP = VigiaAlado.Lilac, VigiaAlado.Pale, VigiaAlado.Deep
local UP = Vector3.yAxis
local K = VigiaAlado.Meters / 120 -- as medidas abaixo foram desenhadas com ele em 120 metros
local CYAN, INK = Color3.fromRGB(150, 226, 255), Color3.fromRGB(34, 26, 104) -- o raio dele é azul-claro; a tinta que gira em volta é azul-escura

local VigiaArtes = {}
type Crash = (tip: Vector3, ground: Vector3, radius: number, heavy: boolean) -> ()
type Scene = {
	model: Model, mine: boolean, art: GameConfig.TitanArt, feet: Vector3, dir: Vector3, side: Vector3, crash: Crash,
	flash: ((color: Color3, power: number) -> ())?,
	where: Vector3?, -- de onde vem o som (nil = de quem usou: sem distância)
	at: (forward: number, side: number, up: number) -> Vector3, -- ponto a partir dos pés dele, em studs
	alive: () -> boolean,
}
local rand = VfxFormas.rand

-- quem está no peito dele vê tudo de 300 studs ou mais: o limite normal dos efeitos (350) apagaria os golpes dele
function VigiaArtes.visible(pos: Vector3): boolean
	local cam = workspace.CurrentCamera
	return cam == nil or (cam.CFrame.Position - pos).Magnitude < (if Graphics.Current.Effects < 0.6 then 900 else 1500)
end
-- rolos de poeira do tamanho dele, com a cor do chão, correndo para fora
function VigiaArtes.clouds(ground: Vector3, radius: number, count: number)
	local tint = kit.soil(ground).color:Lerp(Color3.fromRGB(206, 194, 214), 0.4)
	local spin = rand(0, 6)
	for i = 1, if Graphics.Current.Effects < 0.6 then math.ceil(count / 2) else count do
		local a = spin + i / count * math.pi * 2
		local out = V(math.cos(a), 0, math.sin(a))
		local size = math.clamp(radius * rand(0.5, 0.75), 14, 60)
		VfxFlip.play("Fumaca", ground + out * radius * 0.45 + UP * size * 0.3, { Size = size, Color = tint, Hot = tint:Lerp(Color3.new(1, 1, 1), 0.4), Life = rand(0.9, 1.3), From = 0.4,
			Move = out * radius * 0.85 + UP * size * 0.25, Turn = rand(-14, 14), Lit = true, Delay = rand(0, 0.06) })
	end
end
local clouds = VigiaArtes.clouds

local function shake(s: Scene, power: number, time: number)
	if s.mine then
		CameraCine.shake(power, time)
		if CameraCine.Tremble and not CameraCine.Active then
			CameraCine.Tremble(power, time)
		end
	end
end
-- o chão de verdade naquele ponto (ladeira, praia, telhado)
local function floor(p: Vector3): Vector3
	return VfxFormas.land(p, 40)
end
-- lua de luz deitada, com a barriga virada para `dir`
local function crescent(center: Vector3, dir: Vector3, roll: number, radius: number, width: number, time: number)
	kit.slash(CFrame.lookAt(center, center + dir) * ANG(0, 0, roll) * ANG(0, rad(90), 0), LILAC, radius, width, time)
end
-- três aros brancos e finos que correm pelo chão, um atrás do outro
local function rings(ground: Vector3, radius: number)
	for i = 1, if Graphics.Current.Effects < 0.6 then 1 else 3 do
		task.delay((i - 1) * 0.11, function()
			local host = kit.anchor(CF(ground + UP * (3 + i * 2)), 1)
			local hoop = VfxFormas.hoop(host, ANG(rad(rand(-5, 5)), 0, rad(rand(-5, 5))), 1, 1.6, if i == 2 then LILAC else PALE, 0.1)
			VfxFormas.animate(0.75, function(t)
				hoop.size(radius * (1.05 - 0.2 * i) * (1 - (1 - t) ^ 3))
				hoop.fade(math.max(0, t - 0.35) / 0.65)
			end)
		end)
	end
end
-- o que fica no ar depois do golpe: bolas de luz que flutuam devagar, pétalas de energia e névoa clara
local function linger(center: Vector3, radius: number, color: Color3, petals: boolean?)
	if not VigiaArtes.visible(center) then
		return
	end
	local k = if Graphics.Current.Effects < 0.6 then 0.4 else 1
	local host = kit.anchor(CF(center), 3.4, V(radius * 1.5, radius * 0.7, radius * 1.5))
	local function orb(tint: Color3, size: number, count: number, alpha: number, bright: number)
		kit.emitter(host, kit.TEX.glow, tint, { Lifetime = NumberRange.new(1.3, 2.8), Speed = NumberRange.new(2, 12), Drag = 1, Acceleration = V(0, 5, 0), LightEmission = 1, Brightness = bright,
			Size = kit.seq(0, 0, 0.12, size, 0.7, size * 0.8, 1, 0), Transparency = kit.seq(0, alpha, 0.75, alpha, 1, 1) }):Emit(math.ceil(count * k))
	end
	orb(color, 24, 16, 0.3, 3)
	orb(PALE, 9, 22, 0, 4)
	kit.emitter(host, kit.TEX.star, color, { Lifetime = NumberRange.new(0.9, 2), Speed = NumberRange.new(4, 18), Drag = 1, Rotation = NumberRange.new(0), Brightness = 3, -- o brilho em cruz, como numa lente
		Size = kit.seq(0, 0, 0.3, 28, 1, 0), Transparency = kit.seq(0, 0.2, 0.6, 0.35, 1, 1) }):Emit(math.ceil(7 * k))
	kit.emitter(host, kit.TEX.smoke, PALE:Lerp(LILAC, 0.25), { Lifetime = NumberRange.new(1, 2.2), Speed = NumberRange.new(radius * 0.1, radius * 0.4), Drag = 2, Acceleration = V(0, 3, 0), LightEmission = 0.4,
		Size = kit.seq(0, radius * 0.25, 0.4, radius * 0.6, 1, radius * 0.85), RotSpeed = NumberRange.new(-20, 20), Transparency = kit.seq(0, 0.7, 0.5, 0.82, 1, 1) }):Emit(math.ceil(12 * k))
	if petals then
		kit.emitter(host, kit.TEX.glow, Color3.fromRGB(186, 96, 255), { Lifetime = NumberRange.new(1, 2.4), Speed = NumberRange.new(radius * 0.2, radius * 0.7), Drag = 1.4, Acceleration = V(6, -9, 0), LightEmission = 0.7, Brightness = 3,
			Size = kit.seq(0, 4.5, 0.6, 3.4, 1, 0), Squash = kit.seq(0, -0.75, 0.5, 0.6, 1, -0.75), RotSpeed = NumberRange.new(-260, 260), Transparency = kit.seq(0, 0, 0.7, 0.1, 1, 1) }):Emit(math.ceil(34 * k))
	end
end
-- pinceladas de tinta azul-escura girando em volta do ponto
local function ink(center: Vector3, radius: number)
	for i = 1, 2 do
		VfxFormas.swirl(CF(center) * ANG(rad(rand(-24, 24)), rand(0, 6), rad(rand(-24, 24))), radius * (0.7 + 0.3 * i), if Graphics.Current.Effects < 0.6 then 3 else 6, radius * 0.12, if i == 1 then INK else DEEP, 0.7)
	end
end
-- o núcleo escuro: sombra roxa que ferve, com o miolo branco aceso, labaredas saindo e um aro em volta. Cresce até `size` e se desfaz
local function orbDark(center: Vector3, size: number, time: number)
	local low = Graphics.Current.Effects < 0.6
	local host = kit.anchor(CF(center), time + 1.2)
	local shell = kit.anchor(CF(center), time + 0.1)
	shell.Shape, shell.Material, shell.Color, shell.Transparency = Enum.PartType.Ball, Enum.Material.ForceField, Color3.fromRGB(96, 34, 190), 0
	kit.emitter(host, kit.TEX.smoke, Color3.fromRGB(46, 14, 92), { Lifetime = NumberRange.new(time * 0.6, time), Speed = NumberRange.new(0, size * 0.2), Drag = 2, LightEmission = 0, -- o corpo escuro
		Size = kit.seq(0, size * 0.3, 0.25, size * 0.85, 0.75, size * 0.8, 1, size * 0.2), RotSpeed = NumberRange.new(-120, 120), Transparency = kit.seq(0, 0.5, 0.2, 0.15, 0.75, 0.3, 1, 1) }):Emit(if low then 6 else 14)
	local glow = { { LILAC, 1.1, 0.35, 2 }, { PALE, 0.55, 0.05, 4 }, { Color3.new(1, 1, 1), 0.28, 0, 6 } }
	for order, g in ipairs(glow) do -- o miolo aceso, por cima da sombra
		kit.emitter(host, kit.TEX.glow, g[1] :: Color3, { Lifetime = NumberRange.new(time), Speed = NumberRange.new(0), LightEmission = 1, Brightness = g[4], ZOffset = size * 0.3 + order,
			Size = kit.seq(0, 0, 0.2, size * (g[2] :: number), 0.75, size * (g[2] :: number) * 0.9, 1, 0), Transparency = kit.seq(0, g[3] :: number, 0.8, g[3] :: number, 1, 1) }):Emit(2)
	end
	kit.emitter(host, kit.TEX.energy, Color3.fromRGB(150, 60, 255), { Lifetime = NumberRange.new(time * 0.4, time * 0.8), Speed = NumberRange.new(size * 0.35, size * 0.8), Drag = 2, Acceleration = V(0, size * 0.3, 0),
		Size = kit.seq(0, size * 0.2, 0.4, size * 0.34, 1, 0), RotSpeed = NumberRange.new(-160, 160), Transparency = kit.seq(0, 0.2, 0.6, 0.4, 1, 1), Brightness = 4 }):Emit(if low then 8 else 22)
	local hoop = VfxFormas.hoop(kit.anchor(CF(center), time + 0.1), ANG(rad(18), 0, rad(-14)), 1, size * 0.05, PALE, 0.05)
	VfxFormas.animate(time, function(t)
		local k = math.min(1, t / 0.22) ^ 0.5 * (1 - math.max(0, t - 0.72) / 0.28 * 0.98)
		shell.Size = V(1, 1, 1) * size * k
		hoop.size(size * 0.82 * k)
		hoop.fade(math.max(0, t - 0.6) / 0.4)
	end)
end
-- dois feixes enormes de luz que descem cruzados do céu
local function beams(center: Vector3, side: Vector3, height: number, wide: number)
	for k = -1, 1, 2 do
		local host = kit.anchor(CF(center), 1.5)
		local a, b = kit.at(host), kit.at(host, side * k * height * 0.62 + UP * height)
		for order, layer in ipairs({ { 2.6, LILAC, 0.45 }, { 1.2, PALE, 0.1 }, { 0.45, Color3.new(1, 1, 1), 0 } }) do
			local w, alpha = wide * (layer[1] :: number), layer[3] :: number
			local ray = kit.beam(host, a, b, ColorSequence.new(layer[2] :: Color3), 0, 0, kit.seq(0, alpha, 0.7, alpha, 1, 1), kit.TEX.glow)
			ray.ZOffset = order * 0.2
			kit.tween(ray, 0.12, { Width0 = w, Width1 = w * 1.5 })
			task.delay(0.75, function()
				kit.tween(ray, 0.5, { Width0 = 0, Width1 = 0 })
			end)
		end
	end
end
-- raios baixos que correm pelo chão, do centro para fora
local function crawl(center: Vector3, radius: number, count: number)
	local spin = rand(0, 6)
	for i = 1, count do
		local a = spin + i / count * math.pi * 2
		local out = V(math.cos(a), 0, math.sin(a))
		kit.bolt(center + out * radius * 0.12 + UP * 3, floor(center + out * radius * rand(0.75, 1)) + UP * 2, if i % 2 == 0 then PALE else LILAC, 3.6, rand(0.35, 0.6), 2)
	end
end

-- raio pequeno pulando nas lâminas
local function charge(s: Scene, names: { string })
	for i, name in ipairs(names) do
		local blade = VigiaAlado.spot(s.model, name)
		if blade then
			kit.bolt(blade + kit.randomDir() * rand(40, 75), blade, if i % 2 == 0 then PALE else CYAN, 3, 0.18, 1)
			kit.flash(blade, PALE, 6)
		end
	end
end
-- o estouro pontudo de luz: agulhas em todas as direções e raios soltos em volta
local function burst(s: Scene, center: Vector3, size: number)
	VfxFormas.spikes(center + UP * 12, PALE, if Graphics.Current.Effects < 0.6 then 7 else 14, size * 0.12, size * 0.75, size * 0.07, 0.34)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2 + rand(-0.4, 0.4)
		local out = center + V(math.cos(a), 0, math.sin(a)) * size * rand(0.4, 0.7)
		task.delay(0.08 + i * 0.05, kit.bolt, out + UP * rand(30, 70), floor(out + kit.randomDir() * 20), if i % 2 == 0 then PALE else LILAC, 3.4, 0.3, 2)
	end
	kit.embers(center + UP * 10, CYAN, 40, 90, 24)
	rings(center, size * 0.9)
	linger(center + UP * size * 0.22, size * 0.6, if math.random() < 0.5 then CYAN else LILAC)
	shake(s, 1, 0.3)
end
-- a saída do chão num salto: anel de vento e poeira
local function leap(s: Scene, time: number, radius: number)
	task.delay(time, function()
		if s.alive() then
			kit.groundRing(s.feet, PALE, radius * 0.75, 0.6, 1.4)
			rings(s.feet, radius * 1.5)
			clouds(s.feet, radius * 0.8, 9)
			VfxFormas.swirl(CF(s.feet + UP * radius * 0.5), radius, 9, 14, PALE, 0.8)
			Audio.play("Impact", 0.8, 0.6, s.where)
			shake(s, 1, 0.4)
		end
	end)
end

local PLAY: { [string]: (s: Scene) -> () } = {}

-- CRUZ DA TORMENTA: as duas espadas se cruzam na frente dele
function PLAY.CruzTormenta(s)
	local dir, hit = s.dir, s.art.Charge
	Audio.play("Lamina", 0.8, 0.5, s.where)
	task.spawn(function() -- o raio se junta nas lâminas enquanto ele segura o golpe
		local t0 = os.clock()
		task.wait(0.35)
		while s.alive() and os.clock() - t0 < hit - 0.25 do
			charge(s, { "ERaio", "DRaio" })
			Audio.play("Raio", 0.4, 1.1, s.where)
			task.wait(0.13)
		end
	end)
	VigiaAlado.perform(s.model, s.art.Id, dir, hit, function(_, tip)
		for k = -1, 1, 2 do
			crescent(s.at(10, 0, 120 * K), dir, rad(32 * k), 250 * K, 34 * K, 0.6)
			local cross = (dir + s.side * 0.75 * k).Unit
			local start = s.at(190 * K, 0, 0) - cross * 85 * K
			kit.gash(floor(start), cross, 170 * K, 18 * K, Color3.fromRGB(28, 14, 44), PALE, LILAC, 3)
			s.crash(start + cross * 150 * K, s.feet, 56 * K, false)
		end
		s.crash(tip, s.feet, 70 * K, true)
		local heart = floor(s.at(190 * K, 0, 0))
		kit.flash(heart + UP * 8, PALE, 14)
		burst(s, heart, 150 * K)
		VfxMalha.burst("Coroa", CF(heart + UP * 14), { Color = PALE, Life = 0.45, From = V(1, 1, 1) * 16, To = V(1, 1, 1) * 74 * K, Turn = 0.3, Hold = 0.1, Shade = true })
		crawl(heart, 110 * K, 7)
		kit.flash(s.at(120 * K, 0, 110 * K), Color3.new(1, 1, 1), 34) -- o clarão branco dos dois cortes se encontrando
		VfxFormas.swirl(CF(s.at(0, 0, 130 * K)), 190 * K, 7, 12, PALE, 0.5) -- o rastro do giro
		Audio.play("Slam", 1, 0.7, s.where)
		Audio.play("Raio", 0.7, 0.7, s.where)
		shake(s, 1.5, 0.45)
	end)
end

-- PISADA DO TROVÃO: um pé desce e a onda sai em volta dele
function PLAY.PisadaTrovao(s)
	local hit = s.art.Charge
	VigiaAlado.perform(s.model, s.art.Id, s.dir, hit, function()
		local foot = floor(s.at(30 * K, 24 * K, 0))
		local wide = s.art.Width
		kit.flash(foot + UP * 4, PALE, 14)
		clouds(foot, 90 * K, 9)
		kit.pit(foot, 44 * K, Color3.fromRGB(34, 26, 40), 6)
		kit.cracks(foot, 110 * K, LILAC, 12, 2.4)
		kit.groundRing(foot, PALE, wide, 0.7, 1.8)
		kit.dust(foot, 44, kit.soil(foot).color)
		kit.debris(foot, 30, 14, 60, 2.4)
		rings(foot, wide * 1.15)
		linger(foot + UP * 30, wide * 0.6, CYAN)
		VfxMalha.burst("Onda", CF(foot + UP * 2), { Color = LILAC, Life = 0.75, From = V(16, 20, 16), To = V(wide, 44, wide), Turn = 1.1, Hold = 0.3, Shade = true })
		task.delay(0.16, function()
			VfxMalha.burst("Onda", CF(foot + UP * 2), { Color = PALE, Life = 0.6, From = V(12, 14, 12), To = V(wide * 0.68, 26, wide * 0.68), Turn = -1, Hold = 0.25 })
			crawl(foot, wide * 0.9, 9)
		end)
		Audio.play("Slam", 1, 0.55, s.where)
		Audio.play("Blast", 0.7, 0.8, s.where)
		shake(s, 2.2, 0.6)
	end)
end

-- VENDAVAL DAS ASAS: duas batidas de asa empurram tudo para longe
function PLAY.VendavalAsas(s)
	local dir, hit = s.dir, s.art.Charge
	local function gust(power: number)
		if not s.alive() then
			return
		end
		Audio.play("Vento", 1, 0.55 + 0.1 * power, s.where)
		Audio.play("Impact", 0.5 * power, 0.7, s.where)
		shake(s, 1.1 * power, 0.5)
		local steps = if Graphics.Current.Effects < 0.6 then 3 else 5
		for i = 1, steps do
			task.delay((i - 1) * 0.07, function()
				local far = s.art.Range * i / (steps + 0.4)
				local wide = 56 * K + far * 0.36
				local mid = floor(s.at(far, 0, 0))
				VfxFormas.swirl(CFrame.lookAt(mid + UP * wide * 0.45, mid + UP * wide * 0.45 + dir) * ANG(rad(90), 0, 0), wide, 8, 15 * power, if i % 2 == 0 then PALE else Color3.new(1, 1, 1), 0.6)
				for k = -1, 1, 2 do
					local spot = floor(mid + s.side * k * wide * 0.55)
					clouds(spot, 46, 3)
				end
			end)
		end
		crescent(s.at(20 * K, 0, 90 * K), dir, rand(-0.12, 0.12), 190 * K, 24 * power, 0.55)
		linger(s.at(s.art.Range * 0.45, 0, 50 * K), 120 * K, LILAC, true)
		ink(s.at(s.art.Range * 0.4, 0, 60 * K), 90 * K)
	end
	VigiaAlado.perform(s.model, s.art.Id, dir, hit, function()
		gust(1)
		task.delay(0.5, gust, 0.7)
	end)
end

-- LANÇA RELÂMPAGO: a mão livre junta uma lança de raio e a atira pela ilha
function PLAY.LancaRelampago(s)
	local art, dir, hit = s.art, s.dir, s.art.Charge
	Audio.play("Raio", 0.9, 0.6, s.where)
	leap(s, 0.26, 70 * K)
	VigiaAlado.perform(s.model, art.Id, dir, hit)
	local flight = art.Range / art.Speed
	local function hand(): Vector3
		return VigiaAlado.spot(s.model, "DMao") or s.at(0, 40 * K, 200 * K)
	end
	task.spawn(function()
		local goal = floor(s.at(art.Range, 0, 0))
		local from = hand()
		local glow = VfxMalha.new("Lanca", CF(from), V(1, 1, 1), { Color = LILAC, Life = hit + flight + 0.3, Alpha = 0.25 })
		local core = VfxMalha.new("Lanca", CF(from), V(1, 1, 1), { Color = PALE, Life = hit + flight + 0.3 })
		local t0, spark = os.clock(), 0
		while s.alive() do -- cresce na mão, já apontada
			local t = os.clock() - t0
			if t >= hit then
				break
			end
			from = hand()
			local k = math.clamp((t - 0.15) / (hit * 0.6), 0.02, 1)
			local cf = CFrame.lookAt(from, from + dir * 5 - UP * 0.9)
			if glow and core then
				glow.move(cf, V(80, 80, 190) * k * K)
				core.move(cf, V(42, 42, 204) * k * K)
			end
			if t > spark then
				spark = t + 0.12
				kit.bolt(from + kit.randomDir() * 60, from, if math.random() < 0.5 then PALE else CYAN, 3, 0.2, 1)
			end
			task.wait()
		end
		if not s.alive() then
			if glow and core then
				glow.part:Destroy()
				core.part:Destroy()
			end
			return
		end
		Audio.play("Ultimate", 0.8, 0.8, s.where)
		Audio.play("Raio", 1, 0.8, s.where)
		shake(s, 1.3, 0.4)
		kit.flash(from, PALE, 16)
		VfxFormas.swirl(CFrame.lookAt(from, from + dir) * ANG(rad(90), 0, 0), 40, 7, 8, PALE, 0.5)
		local aim = CFrame.lookAt(from, goal)
		local wake = 40
		VfxFormas.animate(flight, function(t)
			local at = from:Lerp(goal, t)
			if glow and core then
				glow.move(aim - aim.Position + at, V(80, 80, 200) * K)
				core.move(aim - aim.Position + at, V(42, 42, 215) * K)
			end
			while wake < art.Range * t do -- por onde ela passa o chão levanta poeira e leva raio
				local spot = floor(s.at(wake, 0, 0))
				clouds(spot, 40, 3)
				if wake % 120 < 60 then
					kit.bolt(at, spot + s.side * rand(-24, 24), LILAC, 3.4, 0.3, 1)
				end
				wake += 60
			end
		end)
		if glow and core then
			glow.part:Destroy()
			core.part:Destroy()
		end
		if VigiaArtes.visible(goal) then
			s.crash(goal, goal, 70 * K, true)
			kit.dome(goal + UP * 10, LILAC, 80 * K, 0.7)
			crawl(goal, 110 * K, 7)
			burst(s, goal, 170 * K)
			task.delay(0.32, function() -- a segunda explosão, maior e mais escura
				orbDark(goal + UP * 36 * K, 84 * K, 0.8)
				ink(goal + UP * 36 * K, 84 * K)
				kit.energy(goal + UP * 20, LILAC, 24, 80, 16, 12)
				Audio.play("Blast", 0.7, 0.7, if s.mine then nil else goal)
			end)
		end
		Audio.play("Blast", 0.9, 0.95, if s.mine then nil else goal)
		shake(s, 1.4, 0.5)
	end)
end

-- MERGULHO ALADO: ele sobe batendo as asas e cai com as duas espadas
function PLAY.MergulhoAlado(s)
	local art, hit = s.art, s.art.Charge
	Audio.play("Vento", 0.9, 0.6, s.where)
	leap(s, 0.36, 110 * K)
	task.delay(hit * 0.62, function() -- no alto, a energia escura cresce entre as pontas das duas espadas
		if not s.alive() then
			return
		end
		Audio.play("Energia", 0.9, 0.6, s.where)
		ink(VigiaAlado.spot(s.model, "Cabeca") or s.at(0, 0, 400 * K), 120 * K)
		linger(VigiaAlado.spot(s.model, "Tronco") or s.at(0, 0, 330 * K), 130 * K, LILAC, true)
		local core = VfxMalha.new("Coroa", CF(s.at(0, 0, 400 * K)), V(1, 1, 1), { Color = DEEP, Life = hit * 0.38 + 0.15 })
		VfxFormas.animate(hit * 0.38 + 0.04, function(u)
			local a, b = VigiaAlado.spot(s.model, "ERaio"), VigiaAlado.spot(s.model, "DRaio")
			if core and a and b then
				core.move(CF((a + b) / 2 + UP * 60 * (1 - math.max(0, u - 0.6) / 0.4)) * ANG(0, u * 9, u * 4), V(1, 1, 1) * (12 + 60 * u) * K) -- cresce no alto e desce com as lâminas
			end
		end)
		charge(s, { "ERaio", "DRaio" })
	end)
	VigiaAlado.perform(s.model, art.Id, s.dir, hit, function()
		local center = floor(s.at(art.Range, 0, 0))
		s.crash(center, center, 85 * K, true)
		burst(s, center, 170 * K)
		task.delay(0.3, function() -- a energia escura estoura depois da batida
			orbDark(center + UP * 46 * K, 104 * K, 0.95)
			ink(center + UP * 46 * K, 105 * K)
			linger(center + UP * 50 * K, 130 * K, LILAC, true)
			kit.energy(center + UP * 20, LILAC, 26, 90, 16, 12)
			Audio.play("Blast", 0.7, 0.6, s.where)
		end)
		kit.pit(center, 52 * K, Color3.fromRGB(34, 26, 40), 7)
		kit.cracks(center, art.Width, LILAC, 12, 2.6)
		kit.dome(center + UP * 8, LILAC, 88 * K, 0.75)
		VfxMalha.burst("Onda", CF(center + UP * 2), { Color = PALE, Life = 0.8, From = V(16, 20, 16), To = V(art.Width * 1.1, 46, art.Width * 1.1), Turn = 1.2, Hold = 0.3, Shade = true })
		for k = -1, 1, 2 do
			crescent(center + UP * 60 * K - s.dir * 110 * K, s.dir, rad(66 * k), 150 * K, 26, 0.55)
		end
		crawl(center, art.Width, 9)
		Audio.play("Slam", 1, 0.55, s.where)
		Audio.play("Blast", 1, 0.75, s.where)
		shake(s, 2.4, 0.7)
	end)
end

-- JUÍZO DA TEMPESTADE: as espadas chamam os raios do céu; quando descem, a tempestade inteira cai na frente dele
function PLAY.JuizoTempestade(s)
	local art, hit = s.art, s.art.Charge
	local unit = VigiaAlado.Scale
	local center = floor(s.at(art.Range, 0, 0))
	Audio.play("Awaken", 0.8, 0.6, s.where)
	leap(s, 0.36, 90 * K)
	if s.mine then
		local function eye(f: number, side: number, up: number): Vector3
			return s.at(f * unit, side * unit, up * unit)
		end
		CameraCine.play({ -- de baixo, com os raios nas espadas; de perto; e de lado, a queda inteira
			{ At = 0, Eye = eye(8.5, -5, 0.5), Look = eye(0, 0, 7), Fov = 66, Cut = true },
			{ At = 1.7, Eye = eye(10.5, -6.5, 0.7), Look = eye(0, 0, 9), Fov = 72 },
			{ At = 1.75, Eye = eye(5.5, 3.4, 10.4), Look = eye(0, 0, 10.8), Fov = 60, Roll = -4, Cut = true },
			{ At = hit - 0.75, Eye = eye(4.4, 2.6, 10.2), Look = eye(0, 0, 10.6), Fov = 54, Roll = -4 },
			{ At = hit - 0.7, Eye = eye(9, 15, 4.4), Look = eye(4.4, 0, 5), Fov = 70, Cut = true },
			{ At = hit + 1.3, Eye = eye(10, 17, 5.4), Look = eye(5, 0, 3.6), Fov = 74 },
		}, hit + 1.35)
	end
	task.spawn(function() -- os raios descem até as espadas, cada vez mais depressa
		local t0, n = os.clock(), 0
		task.wait(0.8)
		while s.alive() and os.clock() - t0 < hit - 0.35 do
			n += 1
			for _ = 1, if n % 3 == 0 then 2 else 1 do
				local blade = VigiaAlado.spot(s.model, "DRaio") -- a espada erguida
				if blade then
					kit.bolt(blade + V(rand(-36, 36), 260, rand(-36, 36)), blade, if n % 3 == 0 then PALE else CYAN, 7, 0.34, 3)
					kit.flash(blade, PALE, 9)
				end
			end
			if n % 3 == 1 then -- a cada três raios, os aros no chão e as bolas de luz em volta dele
				rings(s.feet, 150 * K)
				linger(s.at(0, 0, 210 * K), 150 * K, CYAN)
			end
			Audio.play("Raio", 0.45 + 0.04 * math.min(n, 8), 0.9, s.where)
			task.wait(math.max(0.16, 0.42 - n * 0.03))
		end
	end)
	task.delay(hit - 1, function()
		if s.alive() then
			kit.sigil(center, DEEP, PALE, art.Width * 0.9, 1.2) -- onde vai cair
		end
	end)
	VigiaAlado.perform(s.model, art.Id, s.dir, hit, function()
		if s.flash then
			s.flash(PALE, 0.6)
		end
		s.crash(center, center, 110 * K, true)
		beams(center, s.side, 640 * K, 62 * K)
		orbDark(center + UP * 58 * K, 128 * K, 1.3)
		ink(center + UP * 50 * K, 130 * K)
		rings(center, art.Width * 1.3)
		linger(center + UP * 70, art.Width * 0.9, CYAN, true)
		kit.pit(center, 74 * K, Color3.fromRGB(30, 22, 38), 8)
		kit.cracks(center, art.Width, PALE, 14, 3)
		VfxMalha.burst("Onda", CF(center + UP * 2), { Color = PALE, Life = 1, From = V(20, 30, 20), To = V(art.Width * 1.1, 70, art.Width * 1.1), Turn = 1.3, Hold = 0.3, Shade = true })
		for i = 1, 8 do
			task.delay(rand(0, 0.55), function()
				local a = i / 8 * math.pi * 2
				local spot = floor(center + V(math.cos(a), 0, math.sin(a)) * art.Width * rand(0.45, 0.95))
				kit.bolt(spot + V(rand(-40, 40), 260, rand(-40, 40)), spot, if i % 2 == 0 then PALE else CYAN, 6.5, 0.38, 3)
				clouds(spot, 40, 3)
			end)
		end
		crawl(center, art.Width, 8)
		Audio.play("Blast", 1, 0.6, s.where)
		Audio.play("Slam", 1, 0.5, s.where)
		Audio.play("Raio", 1, 0.6, s.where)
		shake(s, 3.2, 1.1)
	end)
end

-- SOCO (sem espadas): 1 e 2 empurram o ar até o chão lá na frente; no 3 as duas mãos batem no chão e a onda corre
-- A PISADA dele andando: o pé afunda o chão, a terra racha em volta, fica queimada e o fogo roxo arde na pegada por uns segundos
local EMBER, SOOT = Color3.fromRGB(118, 44, 226), Color3.fromRGB(8, 3, 16)
-- as cores e o tamanho de outro gigante que use a mesma pisada (k = metros dele / 120)
export type Tint = { fire: Color3, pale: Color3, soot: Color3, k: number }
function VigiaArtes.tread(pos: Vector3, power: number, mine: boolean, tint: Tint?)
	local EMBER, LILAC, SOOT, K = if tint then tint.fire else EMBER, if tint then tint.pale else LILAC, if tint then tint.soot else SOOT, if tint then tint.k else K
	local cam = workspace.CurrentCamera
	local far = if cam then (cam.CFrame.Position - pos).Magnitude else 0
	-- o dono está na testa dele, longe do pé: sente sempre; os outros, conforme a distância
	local feel = if mine then 1 else math.clamp(1 - far / 700, 0, 1)
	if feel > 0.05 and not CameraCine.Active then
		CameraCine.shake((0.6 + power * 0.9) * feel, 0.4)
		if CameraCine.Tremble then
			CameraCine.Tremble((0.6 + power * 0.9) * feel, 0.4)
		end
	end
	if not VigiaArtes.visible(pos) then
		return
	end
	local low = Graphics.Current.Effects < 0.6
	local ground = floor(pos)
	Audio.play("Slam", 0.35 + 0.5 * power, 0.5, if mine then nil else ground)
	local size = 56 * K * (0.8 + power * 0.4) -- meia pegada, em studs
	local soil = kit.soil(ground).color
	kit.pit(ground + UP * 0.05, size, soil:Lerp(Color3.fromRGB(14, 8, 20), 0.75), 6)
	kit.cracks(ground, size * 2.8, EMBER, 10, 4)
	kit.scorch(ground, size, 6)
	kit.groundRing(ground + UP * 0.4, LILAC, size * 2.8, 0.5, 1.3)
	kit.dust(ground, size, soil)
	kit.debris(ground, size * 0.8, if low then 4 else 9, 44, 1.8)
	kit.rocks(ground, size * 1.15, if low then 4 else 8, 4.5)
	-- o fogo: nasce forte em volta do pé e vai baixando em cinco levas
	local spots = if low then 4 else 8
	local host = kit.anchor(CF(ground + UP * 1.5), 4.5)
	local turn = rand(0, 6)
	local fires: { ParticleEmitter } = {}
	for i = 1, spots do
		local a = turn + i / spots * math.pi * 2
		local out = V(math.cos(a), 0, math.sin(a)) * size * rand(0.85, 1.4)
		if i % 2 == 0 then -- labaredas altas entre as chamas baixas
			task.delay(i * 0.06, kit.blaze, ground + out, size * 0.22, size * 0.75, EMBER, LILAC, 1.6)
		end
		local spot = kit.at(host, out)
		for n, color in ipairs({ SOOT, EMBER }) do
			table.insert(fires, kit.emitter(spot, kit.TEX.energy, color, { Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(18 * K, 58 * K), SpreadAngle = Vector2.new(14, 14), LightEmission = if n == 1 then 0 else 0.25, LightInfluence = 0, ZOffset = n - 1,
				Size = kit.seq(0, 14 * K, 0.3, (34 - n * 5) * K, 1, 0), Transparency = kit.seq(0, 0.15, 0.6, 0.35, 1, 1) }))
		end
	end
	for wave = 0, if low then 2 else 4 do
		task.delay(wave * 0.55, function()
			if host.Parent then
				for _, fire in ipairs(fires) do
					fire:Emit(math.max(2, 6 - wave))
				end
			end
		end)
	end
	if not low then
		kit.embers(ground + UP * 4, LILAC, 18, 40, 16)
	end
end
function VigiaArtes.punch(fist: Vector3, feet: Vector3, dir: Vector3, step: number, crash: Crash)
	local rule = GameConfig.Vigia.Fist
	if step == 3 then
		local ground = floor(V(fist.X, feet.Y, fist.Z))
		crash(ground, feet, 60 * K, true)
		VfxMalha.burst("Onda", CF(ground + UP * 2), { Color = PALE, Life = 0.7, From = V(14, 18, 14), To = V(rule.Reach * 0.6, 48 * K, rule.Reach * 0.6), Turn = 1.1, Hold = 0.3, Shade = true })
		crawl(ground, 90 * K, 6)
		return
	end
	local goal = floor(feet + dir * (rule.Reach - 53 * K))
	local way = goal - fist
	for i = 1, 3 do -- anéis de ar que descem com o soco
		task.delay((i - 1) * 0.05, function()
			VfxFormas.swirl(CFrame.lookAt(fist + way * i * 0.27, goal) * ANG(rad(90), 0, 0), (35 + i * 16) * K, 6, 9, if i == 2 then LILAC else PALE, 0.4)
		end)
	end
	task.delay(0.08, function()
		crash(goal, feet, 40 * K, false)
		clouds(goal, 60 * K, 5)
	end)
end
-- depois de cada corte: brasas roxas soltas e um risco de vento por onde a lâmina passou
function VigiaArtes.petals(tip: Vector3, dir: Vector3)
	if VigiaArtes.visible(tip) then
		kit.embers(tip + UP * 18 * K, LILAC, 26, 60, 14)
		linger(tip + UP * 34 * K, 93 * K, LILAC, true)
		rings(floor(tip), 98 * K)
		VfxFormas.swirl(CFrame.lookAt(tip + UP * 40 * K, tip + UP * 40 * K + dir) * ANG(rad(70), 0, rad(rand(-20, 20))), 93 * K, 5, 7, PALE, 0.4)
	end
end
-- as espadas se acendem nas mãos: faíscas e um raio curto de cada lado
function VigiaArtes.kindle(model: Model)
	for _, name in ipairs({ "EMao", "DMao" }) do
		local hand = VigiaAlado.spot(model, name)
		if hand and VigiaArtes.visible(hand) then
			kit.flash(hand, PALE, 14)
			kit.embers(hand, LILAC, 26, 70, 20)
			for _ = 1, 3 do
				kit.bolt(hand + kit.randomDir() * rand(50, 80), hand, if math.random() < 0.5 then PALE else LILAC, 3, 0.26, 1)
			end
		end
	end
end

function VigiaArtes.play(model: Model?, mine: boolean, art: GameConfig.TitanArt, pos: Vector3, dir: Vector3, crash: Crash, flash: ((color: Color3, power: number) -> ())?)
	local draw = PLAY[art.Id]
	if not model or not draw then
		return
	end
	local flat = dir * V(1, 0, 1)
	local face = if flat.Magnitude > 0.05 then flat.Unit else V(0, 0, -1)
	local side = V(-face.Z, 0, face.X)
	local feet = pos + kit.GROUND
	draw({
		model = model, mine = mine, art = art, feet = feet, dir = face, side = side, crash = crash, flash = flash, where = if mine then nil else pos,
		at = function(forward: number, aside: number, up: number): Vector3
			return feet + face * forward + side * aside + UP * up
		end,
		alive = function(): boolean
			return VigiaAlado.active(model)
		end,
	})
end

return VigiaArtes
