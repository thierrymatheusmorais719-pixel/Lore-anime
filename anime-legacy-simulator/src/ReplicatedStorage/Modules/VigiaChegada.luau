--!strict
-- VigiaChegada (ModuleScript) — ReplicatedStorage > Modules > VigiaChegada
-- A CHEGADA do Vigia da Tempestade, só na primeira vez de cada Despertar. A ordem:
--   1. o despertar do olhar (OlharTempestade): dor, fumaça preta, e os dois olhos na tela de quem chamou   2. a energia roxa explode do chão e as costelas de osso fecham em volta dele
--   3. raios caem e o gigante nasce encolhido e cresce até 120 metros, com o mundo escuro e vermelho   4. o rosto dele, de perto: os olhos acendem vermelhos
--   5. as asas abrem de uma vez, a luz volta e o vento varre a ilha                  6. as espadas acendem nas mãos e vem o primeiro corte (LutasMarcas)
-- Todos os tempos saem de GameConfig.Vigia (Arrive e Birth), iguais aos do servidor. Só desenho, no CLIENTE; tudo some sozinho.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Modules = script.Parent
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Vigia = require(Modules:WaitForChild("VigiaAlado"))
local VigiaArtes = require(Modules:WaitForChild("VigiaArtes"))
local VigiaCliente = require(Modules:WaitForChild("VigiaCliente"))
local GuardiaoOsso = require(Modules:WaitForChild("GuardiaoOsso"))
local OlharTempestade = require(Modules:WaitForChild("OlharTempestade"))
local Ajustes = require(Modules:WaitForChild("Ajustes"))
local Audio = require(Modules:WaitForChild("Audio"))
local CameraCine = require(Modules:WaitForChild("CameraCine"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local VfxFormas = require(Modules:WaitForChild("VfxFormas"))
local VfxMalha = require(Modules:WaitForChild("VfxMalha"))
local kit = require(Modules:WaitForChild("Vfx")).kit
local V, CF, UP = Vector3.new, CFrame.new, Vector3.yAxis
local LILAC, PALE, DEEP = Vigia.Lilac, Vigia.Pale, Vigia.Deep
local SOOT, GORE, BLOOD = Color3.fromRGB(14, 7, 9), Color3.fromRGB(48, 6, 10), Color3.fromRGB(122, 10, 16) -- a fumaça do despertar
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
local rand, clouds = VfxFormas.rand, VigiaArtes.clouds

-- o mundo escuro e vermelho enquanto ele nasce, só para quem chamou. Volta ao normal quando as asas abrem
local function dusk(from: number, till: number)
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "VigiaCrepusculo"
	grade.Parent = Lighting
	task.delay(from, function()
		TweenService:Create(grade, TweenInfo.new(0.16), { TintColor = Color3.fromRGB(255, 84, 92), Brightness = -0.16, Contrast = 0.28, Saturation = -0.35 }):Play()
	end)
	task.delay(till, function()
		TweenService:Create(grade, TweenInfo.new(0.3), { TintColor = Color3.new(1, 1, 1), Brightness = 0, Contrast = 0, Saturation = 0 }):Play()
	end)
	task.delay(till + 0.4, grade.Destroy, grade)
end

local VigiaChegada = {}
VigiaChegada.Rise = 1.7 -- segundos crescendo

local function around(center: Vector3, i: number, count: number, radius: number): Vector3
	local a = i / count * math.pi * 2 + rand(-0.2, 0.2)
	return center + V(math.cos(a), 0, math.sin(a)) * radius
end

-- `finish` = segundo da última batida do golpe que encerra a chegada
function VigiaChegada.play(model: Model, mine: boolean, pos: Vector3, dir: Vector3, finish: number)
	local rule = GameConfig.Vigia
	local T, B, unit = rule.Arrive, rule.Birth, Vigia.Scale
	local span = T - B -- do nascimento até o primeiro corte
	local EYES, WINGS, SWORDS = B + span * 0.44, B + span * 0.67, B + span * 0.8 -- iguais às poses de VigiaAlado.strike
	local feet = VfxFormas.land(pos + kit.GROUND, 40)
	local side = V(-dir.Z, 0, dir.X)
	local where = if mine then nil else pos
	local low = Graphics.Current.Effects < 0.6
	local cine = mine and not Ajustes.calm()
	local function at(time: number, fn: () -> ())
		task.delay(time, function()
			if Vigia.active(model) then
				fn()
			end
		end)
	end
	local function shake(power: number, time: number)
		if mine then
			CameraCine.shake(power, time)
		end
	end

	-- 1. O DESPERTAR DO OLHAR
	local O = OlharTempestade
	if cine then
		task.spawn(O.scene)
	end
	O.mask(model, B - 0.05)
	Audio.play("Sombra", 0.6, 0.8, where)
	local function head(): Vector3
		local h = model:FindFirstChild("Head")
		return if h and h:IsA("BasePart") then h.Position else feet + UP * 4.5
	end
	at(O.Hands, function()
		Audio.play("RegenteCarga", 0.6, 0.75, where)
		for i = 0, if low then 8 else 20 do -- a dor: fumaça preta com vermelho por dentro sobe da cabeça
			task.delay(i * (O.Burst - O.Hands - 0.35) / (if low then 8 else 20), function()
				if Vigia.active(model) then
					local top = head() + V(rand(-0.5, 0.5), rand(-0.2, 0.4), rand(-0.3, 0.3))
					local lean = side * rand(-1.5, 1.5)
					strand(top, top + UP * rand(2, 3.4) + lean, lean * -1.6, 0.34, if i % 3 == 0 then BLOOD else SOOT, rand(0.7, 1))
				end
			end)
		end
	end)
	for i = 0, 3 do -- cada batida do coração
		at(O.Hands + 0.25 + i * 0.42, function()
			Audio.play("Impact", 0.3 + 0.06 * i, 0.5, where)
			shake(0.12 + 0.05 * i, 0.2)
		end)
	end
	at(O.Burst - 0.04, function() -- estoura em duas asas de fumaça
		Audio.play("Blast", 0.7, 1.15, where)
		Audio.play("Vento", 0.8, 0.8, where)
		local back = feet - dir * 0.8 + UP * 3.4
		for k = -1, 1, 2 do
			local count = if low then 9 else 20
			for f = 1, count do -- cada asa é um leque de fios: os de cima compridos, os de baixo curtos
				local u = f / count
				local angle = math.rad(58 - 88 * u + rand(-5, 5))
				local way = side * k * math.cos(angle) + UP * math.sin(angle) - dir * rand(0, 0.3)
				local bend = (UP * math.cos(angle) - side * k * math.sin(angle)) * rand(1, 2.4)
				strand(back + way * 0.5, back + way * (11.5 - 6 * u + rand(-0.8, 0.8)), bend, rand(0.5, 0.85), if f % 6 == 0 then BLOOD elseif f % 3 == 1 then GORE else SOOT, rand(0.55, 0.8))
			end
		end
		kit.groundRing(feet + UP * 0.2, Color3.fromRGB(255, 244, 240), 22, 0.45, 0.8)
		kit.dust(feet, 9, Color3.fromRGB(206, 188, 160))
		shake(1.2, 0.45)
	end)
	at(O.Lines, function()
		Audio.play("Lamina", 0.35, 1.5, where)
	end)
	at(O.Open - 0.1, function() -- o corte do som cai no instante em que os olhos abrem
		Audio.play("OlhoAtiva", 1, 0.9, where)
		shake(0.35, 0.25)
	end)

	-- 2. A ENERGIA E AS COSTELAS
	local gather = O.Time - 0.25
	at(gather, function()
		Audio.play("Awaken", 0.9, 0.7, where)
		kit.flash(feet + UP * 4, PALE, 8)
		kit.groundRing(feet + UP * 0.3, LILAC, 46, 0.7, 1.6)
		kit.cracks(feet, 34, LILAC, 9, 2.6)
		kit.rocks(feet, 15, if low then 6 else 12, 2.4)
		kit.blaze(feet, 13, 20, LILAC, PALE, 1.1)
		VfxFormas.windDome(feet + UP * 8, 26, if low then 4 else 7, 5, PALE, 0.9)
		VfxMalha.burst("Onda", CF(feet + UP), { Color = LILAC, Life = 0.7, From = V(4, 6, 4), To = V(42, 14, 42), Turn = 1.4, Hold = 0.2, Shade = true })
		shake(1, 0.5)
		GuardiaoOsso.show(function()
			return if Vigia.active(model) then CFrame.lookAt(feet, feet + dir) * CF(0, 0, 3) else nil
		end, 1.35, 0.9, B - gather + 0.35)
	end)
	for i = 1, 4 do -- a energia que ele puxa do chão, em raios, cada vez mais perto
		at(gather + 0.25 + i * 0.17, function()
			local from = around(feet, i * 2, 7, 44 - i * 6)
			kit.bolt(from, feet + UP * rand(6, 22), if i % 2 == 0 then PALE else LILAC, 1.4, 0.24, 2)
			Audio.play("Raio", 0.4, 1.1, where)
		end)
	end

	-- 3. ELE NASCE
	at(B - 0.12, function()
		for i = 1, if low then 4 else 7 do -- raios do céu fecham um círculo
			local spot = VfxFormas.land(around(feet, i, if low then 4 else 7, 74), 40)
			kit.bolt(spot + V(rand(-60, 60), 330, rand(-60, 60)), spot, if i % 2 == 0 then PALE else LILAC, 5, 0.4, 3)
		end
		Audio.play("Raio", 1, 0.6, where)
	end)
	at(B, function()
		Audio.play("Blast", 1, 0.6, where)
		Audio.play("Ultimate", 0.8, 0.7, where)
		kit.flash(feet + UP * 14, PALE, 24)
		kit.dome(feet + UP * 6, LILAC, 96, 0.8)
		kit.pillar(feet, LILAC, PALE, 60, 420)
		kit.pit(feet, 46, Color3.fromRGB(34, 26, 40), 6)
		kit.cracks(feet, 120, LILAC, 14, 4)
		kit.debris(feet, 34, if low then 8 else 18, 74, 3)
		clouds(feet, 110, 10)
		VfxMalha.burst("Onda", CF(feet + UP * 2), { Color = PALE, Life = 0.9, From = V(16, 24, 16), To = V(170, 60, 170), Turn = 1.3, Hold = 0.3, Shade = true })
		kit.sigil(feet, DEEP, PALE, 118, 3.2)
		shake(2.6, 0.9)
	end)
	for i = 1, 5 do -- enquanto cresce, o chão treme e a energia sobe pelo corpo
		at(B + 0.25 * i, function()
			local tall = unit * 2.1 * i
			VfxFormas.swirl(CF(feet + UP * tall * 0.8), 70 + 14 * i, if low then 4 else 7, 9, if i % 2 == 0 then PALE else LILAC, 0.55)
			local a, b = around(feet, i * 3, 8, 90), feet + UP * tall
			kit.bolt(a, b + side * rand(-40, 40), if i % 2 == 0 then LILAC else PALE, 3.4, 0.28, 2)
			if i % 2 == 1 then
				clouds(feet, 90 + i * 14, 5)
				Audio.play("Slam", 0.5, 0.5 + 0.05 * i, where)
			end
			shake(1.1, 0.35)
		end)
	end

	-- 4. OS OLHOS DELE
	at(EYES, function()
		Audio.play("OlhoAtiva", 0.9, 0.62, where)
	end)

	-- 5. AS ASAS
	at(WINGS, function()
		Audio.play("Vento", 1, 0.5, where)
		Audio.play("Roar", 0.75, 0.6, where)
		for i = 1, if low then 1 else 3 do -- o vento roda em volta das pernas e do peito, sem tapar o rosto
			VfxFormas.swirl(CF(feet + UP * unit * (0.6 + 1.7 * i)), 250 - 30 * i, 6, 12, if i == 2 then LILAC else PALE, 0.85)
		end
		kit.groundRing(feet + UP * 0.4, PALE, 210, 0.9, 2.4)
		for i = 1, if low then 4 else 8 do
			clouds(VfxFormas.land(around(feet, i, if low then 4 else 8, 120), 40), 56, 2)
		end
		shake(2.4, 0.8)
		if mine then
			VigiaCliente.title("VIGIA DA TEMPESTADE", "Aperte 7 para pegar as espadas", DEEP)
		end
	end)

	-- 6. AS ESPADAS
	at(SWORDS + 0.12, function()
		Audio.play("Lamina", 1, 0.55, where)
		Audio.play("Energia", 0.8, 0.8, where)
		VigiaArtes.kindle(model)
		shake(0.8, 0.3)
	end)

	if not cine then
		return
	end
	dusk(B - 0.12, WINGS)
	at(B, function() -- ele se forma como um vulto vermelho; a cor de verdade aparece quando a câmera chega no rosto
		local body = Vigia.body(model)
		if not body then
			return
		end
		local ghost = Instance.new("Highlight")
		ghost.Name = "VigiaVulto"
		ghost.FillColor, ghost.OutlineColor = Color3.fromRGB(196, 14, 30), Color3.fromRGB(255, 96, 90)
		ghost.FillTransparency, ghost.OutlineTransparency, ghost.DepthMode = 0.05, 0.2, Enum.HighlightDepthMode.Occluded
		ghost.Parent = body
		task.delay(EYES - B - 0.55, function()
			TweenService:Create(ghost, TweenInfo.new(0.5), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
		end)
		task.delay(EYES - B + 0.05, ghost.Destroy, ghost)
	end)
	-- CÂMERA. `spot` = medidas da escultura (o gigante inteiro); `near` = studs em volta do jogador. Frente, lado, altura
	local function spot(f: number, s: number, y: number): Vector3
		return feet + (dir * f + side * s + UP * y) * unit
	end
	local function near(f: number, s: number, y: number): Vector3
		return feet + dir * f + side * s + UP * y
	end
	-- o rosto dele, de frente, enquanto ainda cresce: a câmera anda junto e vai chegando perto dos olhos
	local function close(u: number): (Vector3, Vector3)
		local face, size = Vigia.face(model)
		if not face then
			return near(24, -9, 6), near(0, 0, 12)
		end
		local k = u * u * (3 - 2 * u)
		local ahead = CFrame.lookAt(face.Position, face.Position + dir)
		return ahead:PointToWorldSpace(V(-1.5 + 1.2 * k, -1.5 + 0.8 * k, -4.4 + 1.4 * k) * size), ahead:PointToWorldSpace(V(0, 0.1 - 0.2 * k, 0) * size)
	end
	CameraCine.play({
		{ At = 0, Eye = near(4.6, 0.3, 4.7), Look = near(0, 0, 4.5), Fov = 42, Cut = true }, -- o rosto, de olhos fechados
		{ At = 0.55, Eye = near(4.3, 0, 4.7), Look = near(0, 0, 4.5), Fov = 42 },
		{ At = O.Hands + 0.5, Eye = near(13.5, 1.5, 6.2), Look = near(0, 0, 3.2), Fov = 48 }, -- recua com a dor
		{ At = O.Curl, Eye = near(13, -1.8, 5.8), Look = near(0, 0, 3), Fov = 48, Roll = 2 },
		{ At = O.Burst - 0.05, Eye = near(11, -1, 5), Look = near(0, 0, 2.4), Fov = 46 },
		{ At = O.Burst + 0.2, Eye = near(16, 0, 5.6), Look = near(0, 0, 3.4), Fov = 54 }, -- o estouro empurra a câmera
		{ At = O.Lines, Eye = near(15, 0, 5), Look = near(0, 0, 3.4), Fov = 48 }, -- ele no meio, os olhos dos lados
		{ At = O.Fade, Eye = near(14, 0, 4.8), Look = near(0, 0, 3.6), Fov = 48 },
		{ At = O.Fade + 0.42, Eye = near(4.8, 0.7, 4.6), Look = near(0, 0, 4.5), Fov = 42 }, -- corre para o rosto: olhos acesos
		{ At = gather - 0.02, Eye = near(4, 0.3, 4.6), Look = near(0, 0, 4.5), Fov = 40 },
		{ At = gather, Eye = near(17, 6, 3), Look = near(0, 0, 6), Fov = 58, Roll = -4, Cut = true }, -- a energia explode e as costelas sobem
		{ At = B - 0.15, Eye = near(46, 16, 3), Look = near(0, 0, 14), Fov = 66, Roll = -2 },
		{ At = B - 0.12, Eye = near(150, 62, 7), Look = near(0, 0, 46), Fov = 62, Cut = true }, -- do chão, de longe: ele nasce e toma o céu
		{ At = B + VigiaChegada.Rise * 0.9, Eye = near(268, 118, 10), Look = near(0, 0, 226), Fov = 74 },
		{ At = B + span * 0.375, Eye = feet, Look = feet, Fov = 50, Roll = 6, Cut = true, Move = close }, -- o rosto
		{ At = B + span * 0.635, Eye = feet, Look = feet, Fov = 38, Move = function()
			return close(1)
		end },
		{ At = B + span * 0.64, Eye = spot(10.5, 2.4, 1.1), Look = spot(0, 0, 6.6), Fov = 70, Cut = true }, -- as asas abrem
		{ At = B + span * 0.8, Eye = spot(12.5, 5.6, 2.2), Look = spot(0, 0, 6), Fov = 74 },
		{ At = T - 0.1, Eye = spot(14, -6.4, 3), Look = spot(0, 0, 5.6), Fov = 68 }, -- as espadas acendem e a câmera corre para o outro lado
		{ At = finish + 0.7, Eye = spot(16, -6, 4), Look = spot(0.6, 0, 4.8), Fov = 64 },
	}, finish + 0.85)
end

return VigiaChegada
