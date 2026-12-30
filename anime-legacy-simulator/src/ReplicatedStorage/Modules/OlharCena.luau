--!strict
-- OlharCena (ModuleScript) — ReplicatedStorage > Modules > OlharCena
-- A habilidade OLHAR DA TEMPESTADE (tecla Y do ArcoVoltaico, GameConfig.OlharTempestade; e a tecla Y do GuerraIndigo) vista no mundo: a fumaça da dor, o estouro, os sons, a
-- câmera e o SANGUE que sai dos olhos, pinga do queixo e mancha o chão. O que aparece na tela, o rosto e a pose são do OlharTempestade.
-- Quem liga e desliga os olhos é o SERVIDOR (atributo "Olho", ArtesGuerra). Só no CLIENTE; as manchas somem sozinhas.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Modules = script.Parent
local Olhar = require(Modules:WaitForChild("OlharTempestade"))
local HeroMoves = require(Modules:WaitForChild("HeroMoves"))
local Ajustes = require(Modules:WaitForChild("Ajustes"))
local Audio = require(Modules:WaitForChild("Audio"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local VfxFormas = require(Modules:WaitForChild("VfxFormas"))
local kit = require(Modules:WaitForChild("Vfx")).kit
local V, UP = Vector3.new, Vector3.yAxis
local rand = VfxFormas.rand
local SOOT, GORE, BLOOD = Color3.fromRGB(14, 7, 9), Color3.fromRGB(48, 6, 10), Color3.fromRGB(122, 10, 16) -- a fumaça
local WET, DRY = Color3.fromRGB(116, 4, 12), Color3.fromRGB(58, 3, 8) -- o sangue caindo e já no chão

local OlharCena = {}
OlharCena.Finals = { ArcoVoltaico = Olhar.Star, GuerraIndigo = Olhar.War } :: { [string]: number } -- de quem são estes olhos e como eles terminam
OlharCena.War = Olhar.War
OlharCena.Stains = 12 -- manchas no chão ao mesmo tempo (as mais velhas saem)
OlharCena.Dry = 14 -- segundos até uma mancha sumir
OlharCena.Pool = 3.4 -- até que tamanho uma poça cresce, em studs

-- um fio de fumaça: sai de `from`, corre até `to` com a curva `bend`, afina e se desfaz subindo
local function strand(from: Vector3, to: Vector3, bend: Vector3, width: number, color: Color3, life: number)
	local host = kit.anchor(CFrame.new(from), life + 0.1)
	local path = to - from
	local far, knee = path.Magnitude, path * 0.5 + bend * 0.5
	local a, m, b = kit.at(host), kit.at(host), kit.at(host)
	local function face(spot: Vector3, way: Vector3): CFrame -- o X do Attachment aponta para onde o fio corre
		return CFrame.lookAt(spot, spot + way) * CFrame.Angles(0, math.pi / 2, 0)
	end
	a.CFrame, m.CFrame, b.CFrame = face(Vector3.zero, path + bend * 1.5), face(path * 0.08, path), face(path * 0.16, path)
	kit.tween(m, life * 0.6, { CFrame = face(knee, path) })
	kit.tween(b, life, { CFrame = face(path + bend * -0.35 + UP * 0.5, path - bend * 1.8) })
	local tone = ColorSequence.new(color)
	for i, s in ipairs({ kit.beam(host, a, m, tone, width * 0.35, width, NumberSequence.new(0.25, 0.08)), kit.beam(host, m, b, tone, width, 0, NumberSequence.new(0.08, 0.75)) }) do
		s.CurveSize0, s.CurveSize1, s.Segments, s.LightEmission = far * 0.2, far * 0.2, 8, 0
		kit.tween(s, life, if i == 1 then { Width0 = 0, Width1 = 0 } else { Width0 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
end

--------------------------------------------------------------------------------
-- O SANGUE
--------------------------------------------------------------------------------
local stains: { Model } = {}
local function blob(parent: Instance, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Shape, p.Size, p.CFrame, p.Color = shape, size, cf, color
	p.Material, p.Reflectance = Enum.Material.SmoothPlastic, 0.12 -- molhado
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = parent
	return p
end
-- a mancha: o respingo pintado no OlharTempestade, deitado no chão. Sem imagens, discos chatos que se juntam
local function stain(spot: Vector3, size: number)
	for _, old in ipairs(stains) do -- caiu em cima de outra ainda fresca: a poça cresce em vez de empilhar manchas
		local p = old:FindFirstChildWhichIsA("BasePart")
		if p and p.Transparency == 1 and (p.Position - spot).Magnitude < p.Size.X * 0.3 and p.Size.X < OlharCena.Pool and os.clock() - ((old:GetAttribute("Nasceu") :: number?) or 0) < OlharCena.Dry - 3 then
			local wide = math.min(OlharCena.Pool, p.Size.X + size * 0.35)
			TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = V(wide, 0.02, wide) }):Play()
			return
		end
	end
	local group = Instance.new("Model")
	group.Name = "OlharMancha"
	local picture = Olhar.image("Respingo" .. math.random(1, 3))
	if picture then
		local wide = size * 2.1
		local p = blob(group, Enum.PartType.Block, V(wide * 0.3, 0.02, wide * 0.3), CFrame.new(spot + UP * rand(0.015, 0.035)) * CFrame.Angles(0, rand(0, 6.28), 0), WET)
		p.Transparency = 1
		local drawn = Instance.new("Decal")
		drawn.Face, drawn.TextureContent = Enum.NormalId.Top, picture
		drawn.Parent = p
		TweenService:Create(p, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Size = V(wide, 0.02, wide) }):Play()
	else
		for i = 0, 3 do
			local at = if i == 0 then spot else spot + V(rand(-0.42, 0.42), 0, rand(-0.42, 0.42)) * size
			local wide = if i == 0 then size else size * rand(0.4, 0.7)
			local p = blob(group, Enum.PartType.Cylinder, V(0.03, 0.05, 0.05), CFrame.new(at + UP * (0.03 + i * 0.004)) * CFrame.Angles(0, 0, math.pi / 2), DRY:Lerp(WET, rand(0, 0.7)))
			TweenService:Create(p, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { Size = V(0.03, wide, wide * rand(0.8, 1)) }):Play()
		end
	end
	group:SetAttribute("Nasceu", os.clock())
	group.Parent = kit.folder()
	table.insert(stains, group)
	if #stains > OlharCena.Stains then
		(table.remove(stains, 1) :: Model):Destroy()
	end
	task.delay(OlharCena.Dry - 2, function()
		for _, p in ipairs(group:GetDescendants()) do
			TweenService:Create(p, TweenInfo.new(1.8), { Transparency = 1 }):Play()
		end
		task.wait(2)
		local i = table.find(stains, group)
		if i then
			table.remove(stains, i)
		end
		group:Destroy()
	end)
end
-- uma gota no ar: nasce em `from`, segue `push` e cai em arco, esticada na direção em que voa. `done` recebe onde ela bateu
local function drop(from: Vector3, push: Vector3, wide: number, done: ((spot: Vector3) -> ())?)
	local ground = VfxFormas.land(from - UP * 6, 6) -- procura só daqui para baixo: um teto não conta
	local fall = from.Y - ground.Y
	if fall < 0.05 or math.abs(fall - 6) < 1e-3 then
		return -- no ar: nada embaixo
	end
	local G = 44
	local time = (push.Y + math.sqrt(push.Y * push.Y + 2 * G * fall)) / G
	local bead = blob(kit.folder(), Enum.PartType.Ball, V(1, 1, 1) * wide, CFrame.new(from), WET)
	bead.Name, bead.Reflectance = "OlharGota", 0.2
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Parent = Enum.MeshType.Sphere, bead
	task.spawn(function()
		local began = os.clock()
		while bead.Parent do
			local t = os.clock() - began
			if t >= time then
				break
			end
			local speed = push - UP * G * t
			local at = from + push * t - UP * (G * t * t / 2)
			local long = 1 + math.min(speed.Magnitude / 14, 1.6) -- quanto mais rápida, mais fina e comprida
			mesh.Scale = V(1 / math.sqrt(long), long, 1 / math.sqrt(long))
			bead.CFrame = CFrame.lookAt(at, at + speed + V(0.001, 0, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
			task.wait()
		end
		bead:Destroy()
		if done then
			done(V(from.X + push.X * time, ground.Y, from.Z + push.Z * time))
		end
	end)
end
-- bateu no chão: a coroa de pingos que salta em volta
local function crown(spot: Vector3, size: number)
	if Graphics.Current.Effects < 0.6 then
		return
	end
	for i = 1, 5 do
		local a = i * 1.26 + rand(-0.4, 0.4)
		drop(spot + UP * 0.12, V(math.cos(a) * rand(1.6, 3), rand(4, 6.5), math.sin(a) * rand(1.6, 3)), size * rand(0.05, 0.09), if i == 1 then function(at)
			stain(at, size * 0.35)
		end else nil)
	end
end
-- uma gota se solta do queixo, cai e mancha o chão
local function drip(model: Model, side: number, size: number)
	local from = Olhar.chin(model, side)
	if not from or not kit.visible(from) then
		return
	end
	from += V(rand(-0.05, 0.05), 0, rand(-0.05, 0.05))
	drop(from, Vector3.zero, size * 0.19, function(spot)
		stain(spot, size * rand(0.9, 1.5))
		if size > 0.7 then
			crown(spot, size)
		end
	end)
end
-- os olhos rompem: um jato curto e fino para a frente, dos dois lados
local function gush(model: Model, dir: Vector3, count: number)
	for side = -1, 1, 2 do
		local from = Olhar.chin(model, side)
		if from and kit.visible(from) then
			from += UP * 0.62
			for i = 1, count do
				task.delay(i * 0.035, drop, from, dir * rand(2, 6) + V(rand(-1.4, 1.4), rand(1, 4.5), rand(-1.4, 1.4)), rand(0.06, 0.15), if i % 2 == 0 then function(spot: Vector3)
					stain(spot, rand(0.35, 0.6))
				end else nil)
			end
		end
	end
end

--------------------------------------------------------------------------------
-- A CENA
--------------------------------------------------------------------------------
local since: { [Model]: number } = {} -- quem está no meio da cena
local lasts: { [Model]: number } = {} -- quantas vezes já acendeu: uma cena nova cala o que sobrou da anterior
local function on(model: Model): boolean
	local who = Players:GetPlayerFromCharacter(model)
	return who ~= nil and who:GetAttribute("Olho") == true and model.Parent ~= nil
end
-- a fase que o SERVIDOR diz: 0 = apagados, 1 a 3 = gotas (atributo "Gotas"), 4 = a estrela (atributo "Olho")
local function stageOf(who: Player): number
	local power = who:GetAttribute("EquippedPower")
	local final = if typeof(power) == "string" then OlharCena.Finals[power] else nil
	if not final then
		return 0
	end
	return if who:GetAttribute("Olho") == true then final elseif final ~= Olhar.Star then 0 else (who:GetAttribute("Gotas") or 0) :: number
end
-- mais uma gota: os olhos acendem no rosto, um sopro de fumaça sobe e, para quem usou, os dois olhos aparecem na tela
function OlharCena.awaken(model: Model?, mine: boolean, pos: Vector3, stage: number)
	if not model then
		return
	end
	local where = if mine then nil else pos
	Olhar.mask(model, false, math.max(1, stage - 1))
	Audio.play("Lamina", 0.3, 1.2 + 0.1 * stage, where)
	task.delay(Olhar.Step.New - 0.1, Audio.play, "Sharingan", 0.6 + 0.1 * stage, 1.08 - 0.04 * stage, where)
	task.delay(Olhar.Step.New, function()
		local who = Players:GetPlayerFromCharacter(model)
		if who and stageOf(who) == stage then
			Olhar.mask(model, false, stage)
		end
		if mine then
			CameraCine.shake(0.12 + 0.06 * stage, 0.2)
		end
	end)
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		for i = 1, 4 + 2 * stage do
			local a = i * 2.4
			local out = V(math.cos(a), 0, math.sin(a))
			local from = head.Position + out * 0.7 - UP * rand(0, 1)
			strand(from, from + UP * rand(1.2, 2.2) + out * rand(0.3, 1), out * -1, rand(0.18, 0.3), if i % 2 == 0 then BLOOD else SOOT, rand(0.5, 0.8))
		end
	end
	if mine and not Ajustes.calm() then
		task.spawn(Olhar.awaken, stage)
	end
end
function OlharCena.play(model: Model?, mine: boolean, pos: Vector3, dir: Vector3, last: number?)
	if not model then
		return
	end
	local body = model :: Model
	local O = Olhar
	local final = last or O.Star
	local started = os.clock()
	since[body] = started
	local feet = VfxFormas.land(pos + kit.GROUND, 40)
	local side = V(-dir.Z, 0, dir.X)
	local where = if mine then nil else pos
	local low = Graphics.Current.Effects < 0.6
	local turn = (lasts[body] or 0) + 1
	lasts[body] = turn
	local function at(time: number, fn: () -> ())
		task.delay(time, function()
			if lasts[body] == turn and on(body) then
				fn()
			end
		end)
	end
	local function shake(power: number, time: number)
		if mine then
			CameraCine.shake(power, time)
		end
	end
	local function head(): Vector3
		local h = body:FindFirstChild("Head")
		return if h and h:IsA("BasePart") then h.Position else feet + UP * 4.5
	end
	HeroMoves.play(body, O.pose, O.Time, true, "Olhar")
	O.mask(body, true, final)
	if not O.masked(body) then -- usou assim que entrou no jogo e as imagens ainda estão sendo pintadas: o rosto entra assim que der
		task.spawn(function()
			O.preload()
			while lasts[body] == turn and on(body) and not O.masked(body) and os.clock() - started < 40 do
				task.wait(0.25)
				O.mask(body, false, final)
			end
		end)
	end
	task.delay(O.Time + 0.2, function()
		if since[body] == started then
			since[body] = nil
		end
	end)
	Audio.play("Sombra", 0.6, 0.8, where)
	-- a dor: a fumaça preta e vermelha sobe em volta da cabeça e das costas e vai engrossando
	at(O.Hands, function()
		Audio.play("RegenteCarga", 0.6, 0.7, where)
	end)
	local count = if low then 16 else 46
	for i = 0, count do
		local u = i / count
		at(O.Hands + 0.2 + u * (O.Burst - O.Hands - 0.5), function()
			local a = rand(0, 6.28)
			local root = head() - UP * rand(0.2, 1.6) - dir * rand(0.2, 0.9) + side * math.cos(a) * rand(0.3, 1.1)
			local lean = side * math.cos(a) * rand(0.6, 2.4) - dir * rand(0, 0.8)
			strand(root, root + UP * rand(1.6, 2.6 + 1.4 * u) + lean, lean * -1.7 + UP * rand(-0.4, 0.4), rand(0.3, 0.5) + 0.3 * u, if i % 3 == 0 then BLOOD elseif i % 3 == 1 then GORE else SOOT, rand(0.6, 0.95))
		end)
	end
	-- a energia: raios finos correm pelo corpo e pelo chão, e pedrinhas se soltam e sobem tremendo
	local tone = if final == O.War then Color3.fromRGB(176, 70, 255) else Color3.fromRGB(255, 40, 52)
	local soil = kit.soil(feet).color
	for i = 0, if low then 5 else 13 do
		at(O.Hands + 0.4 + i * (O.Burst - O.Hands - 0.6) / (if low then 5 else 13), function()
			local a, b = rand(0, 6.28), rand(0, 6.28)
			local from = feet + V(math.cos(a) * 1.3, rand(1.5, 5), math.sin(a) * 1.3)
			kit.bolt(from, from + V(rand(-1.6, 1.6), rand(-2, 1.4), rand(-1.6, 1.6)), tone, 0.1, 0.22, 0)
			if i % 2 == 0 then
				kit.bolt(feet + V(math.cos(b), 0.15, math.sin(b)), feet + V(math.cos(b), 0.02, math.sin(b)) * rand(5, 9), tone, 0.16, 0.3, 1)
			end
		end)
	end
	local stones: { { part: Part, home: Vector3, wait: number, high: number, turn: number } } = {}
	at(O.Hands + 0.6, function()
		for i = 1, if low then 10 else 26 do
			local a, far = i * 2.4, rand(2.2, 7)
			local home = VfxFormas.land(feet + V(math.cos(a), 0, math.sin(a)) * far + UP, 6)
			local p = blob(kit.folder(), Enum.PartType.Block, V(rand(0.12, 0.38), rand(0.1, 0.28), rand(0.12, 0.34)), CFrame.new(home), soil:Lerp(SOOT, rand(0.15, 0.4)))
			p.Name, p.Material, p.Reflectance = "OlharPedra", Enum.Material.Slate, 0
			stones[i] = { part = p, home = home, wait = rand(0, 1.6), high = rand(1.5, 5.5), turn = rand(-2, 2) }
		end
		local began, blast = os.clock(), O.Burst - O.Hands - 0.6
		task.spawn(function()
			while true do
				local t = os.clock() - began
				if t > blast + 1.3 or lasts[body] ~= turn then
					break
				end
				local fly = math.max(0, t - blast)
				for _, s in ipairs(stones) do -- sobem devagar e, no estouro, são jogadas para longe
					local u = math.clamp((math.min(t, blast) - s.wait) / 2.2, 0, 1)
					local away = (s.home - feet) * V(1, 0, 1)
					local spot = s.home + UP * (s.high * u * u * (3 - 2 * u) + math.sin(t * 9 + s.wait * 7) * 0.12 * u) + away.Unit * fly * 26 + UP * (fly * 9 - 26 * fly * fly)
					s.part.CFrame = CFrame.new(V(spot.X, math.max(spot.Y, s.home.Y), spot.Z)) * CFrame.Angles(s.turn * (u + fly * 5), s.turn * t, 0)
				end
				task.wait()
			end
			for _, s in ipairs(stones) do
				kit.tween(s.part, 0.5, { Size = V(0.05, 0.05, 0.05) })
				task.delay(0.5, s.part.Destroy, s.part)
			end
		end)
	end)
	for i = 0, 6 do -- cada batida do coração, cada vez mais forte
		at(O.Hands + 0.25 + i * 0.55, function()
			Audio.play("Impact", 0.26 + 0.05 * i, 0.5, where)
			shake(0.1 + 0.04 * i, 0.2)
		end)
	end
	at(O.Burst - 0.04, function() -- estoura em duas asas de fumaça e poeira no chão
		Audio.play("Blast", 0.7, 1.15, where)
		Audio.play("Vento", 0.8, 0.8, where)
		local back = feet - dir * 0.8 + UP * 3.4
		for k = -1, 1, 2 do
			local fan = if low then 9 else 20
			for f = 1, fan do -- cada asa é um leque de fios: os de cima compridos, os de baixo curtos
				local u = f / fan
				local angle = math.rad(58 - 88 * u + rand(-5, 5))
				local way = side * k * math.cos(angle) + UP * math.sin(angle) - dir * rand(0, 0.3)
				local bend = (UP * math.cos(angle) - side * k * math.sin(angle)) * rand(1, 2.4)
				strand(back + way * 0.5, back + way * (11.5 - 6 * u + rand(-0.8, 0.8)), bend, rand(0.4, 0.7), if f % 6 == 0 then BLOOD elseif f % 3 == 1 then GORE else SOOT, rand(0.55, 0.8))
			end
		end
		kit.groundRing(feet + UP * 0.2, Color3.fromRGB(255, 244, 240), 22, 0.45, 0.8)
		kit.groundRing(feet + UP * 0.25, tone, 34, 0.6, 1.6)
		kit.dust(feet, 14, kit.soil(feet).color)
		kit.cracks(feet, 15, tone, 7, 3)
		kit.rocks(feet, 8, 8, 1.1)
		VfxFormas.windDome(feet + UP * 3, 15, 5, 1.6, tone, 0.5)
		for i = 1, if low then 4 else 8 do -- uma coroa de raios cai em volta, um depois do outro
			local a = i / (if low then 4 else 8) * math.pi * 2 + rand(-0.2, 0.2)
			task.delay(i * 0.035, function()
				local spot = VfxFormas.land(feet + V(math.cos(a), 0, math.sin(a)) * rand(9, 14) + UP * 2, 14)
				kit.bolt(spot + V(rand(-3, 3), rand(17, 24), rand(-3, 3)), spot, tone, 0.55, 0.42, 2)
				kit.flash(spot + UP * 0.5, tone, 2)
			end)
		end
		Audio.play("Slam", 0.7, 0.8, where)
		shake(1.7, 0.6)
	end)
	at(O.Lines, function()
		Audio.play("Lamina", 0.35, 1.5, where)
	end)
	at(O.Open - 0.1, function() -- o corte do som cai no instante em que os olhos abrem
		Audio.play("Sharingan", 0.9, 1, where)
		shake(0.35, 0.25)
		task.delay(O.Second, function()
			Audio.play("Lamina", 0.5, 1.25, where)
			shake(0.35, 0.25)
		end)
	end)
	at(O.Evolve - 0.1, function() -- e, mais grave, quando as gotas viram a estrela
		if final == O.War then
			Audio.play("MangekyouMadara", 1, 1, where)
			task.delay(0.35, Audio.play, "Rinnegan", 0.8, 1, where)
		else
			Audio.play("Mangekyou", 1, 1, where)
		end
		shake(0.5, 0.3)
	end)
	at(O.Bleed, function() -- o sangue rompe: um jato curto de cada olho antes de escorrer
		gush(body, dir, if low then 3 else 7)
		Audio.play("Lamina", 0.25, 0.6, where)
	end)
	-- o sangue pinga: rápido enquanto a câmera olha, depois cada vez mais raro, deixando o rastro de quem anda
	local wait, k = O.Bleed + 1.15, 0
	while wait < 26 do
		k += 1
		local n = k
		at(wait, function()
			drip(body, if n % 2 == 0 then 1 else -1, if n % 5 == 0 then 1.1 else rand(0.6, 0.85))
		end)
		wait += 0.24 + 0.1 * k
	end
	if not mine or Ajustes.calm() then
		return
	end
	task.spawn(O.scene, final)
	local function near(f: number, s: number, y: number): Vector3
		return feet + dir * f + side * s + UP * y
	end
	CameraCine.play({
		{ At = 0, Eye = near(5, 0.4, 4.8), Look = near(0, 0, 4.4), Fov = 42, Cut = true }, -- o rosto, de olhos fechados
		{ At = 0.6, Eye = near(5.4, 0.2, 4.8), Look = near(0, 0, 4.2), Fov = 42 },
		{ At = O.Hands + 0.45, Eye = near(14, 1.2, 6.4), Look = near(0, 0, 3), Fov = 46 }, -- recua com a dor e fica olhando de longe
		{ At = 2.7, Eye = near(8.6, 2.6, 2), Look = near(0, 0, 4.2), Fov = 48 }, -- desce e olha de baixo no grito
		{ At = 3.3, Eye = near(8.2, 2.2, 2.2), Look = near(0, 0, 4), Fov = 46 },
		{ At = O.Burst - 0.05, Eye = near(9.6, -0.8, 5), Look = near(0, 0, 2.4), Fov = 42 },
		{ At = O.Burst + 0.2, Eye = near(17.5, 0, 6.6), Look = near(0, 0, 4), Fov = 60 }, -- o estouro empurra a câmera
		{ At = O.Lines, Eye = near(15, 0, 5.8), Look = near(0, 0, 3.9), Fov = 48 }, -- a pessoa no meio, os olhos dos lados
		{ At = O.Fade, Eye = near(14.4, 0, 5.6), Look = near(0, 0, 3.9), Fov = 48 },
		{ At = O.Fade + 0.5, Eye = near(5, 0.5, 4.9), Look = near(0, 0, 4.2), Fov = 42 }, -- corre para o rosto: olhos acesos e o sangue descendo
		{ At = O.Time - 0.02, Eye = near(4.5, 0.1, 4.8), Look = near(0, 0, 4.2), Fov = 40 },
	}, O.Time)
end

-- os olhos ficam acesos no rosto enquanto o servidor disser; vale também para quem chegou depois da cena
local function check(who: Player)
	local model = who.Character
	if not model then
		return
	end
	local stage = stageOf(who)
	if stage == 0 then
		since[model] = nil
		Olhar.unmask(model)
	elseif not since[model] and (not Olhar.masked(model) or Olhar.stage(model) ~= stage) then
		Olhar.preload()
		if stageOf(who) == stage and model.Parent then
			Olhar.mask(model, false, stage)
		end
	end
end
function OlharCena.watch(who: Player)
	local function later() -- a cena, quando existe, chega logo depois do atributo
		if stageOf(who) > 0 then
			task.wait(0.7)
		end
		check(who)
	end
	who:GetAttributeChangedSignal("Olho"):Connect(later)
	who:GetAttributeChangedSignal("Gotas"):Connect(later)
	who:GetAttributeChangedSignal("EquippedPower"):Connect(later)
	who.CharacterRemoving:Connect(function(model: Model)
		since[model], lasts[model] = nil, nil
		Olhar.unmask(model)
	end)
	task.spawn(later)
end

return OlharCena
