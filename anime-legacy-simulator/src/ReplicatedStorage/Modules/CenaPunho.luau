--!strict
-- CenaPunho (ModuleScript) — ReplicatedStorage > Modules > CenaPunho
-- As duas cenas do braço de borracha no Despertar do Luffy (MolaRubra):
--   combo()  Z: o braço incha para trás, soca reto, volta por cima da cabeça e a mão desce abrindo uma cratera
--   final()  V: salta, junta a energia no peito, sobe entre riscos de luz, o céu fica vermelho, o punho cresce acima das nuvens, esquenta até
--            ficar em brasa e desce. O golpe bate em CastTime segundos (o servidor dá o dano nesse instante)
-- Só desenho e câmera: dano, tempo e alcance são do servidor (Elementos). Roda só no CLIENTE.

local Lighting = game:GetService("Lighting")
local K = require(script.Parent:WaitForChild("LutaKit"))
local Borracha = require(script.Parent:WaitForChild("Borracha"))
local VfxMalha = require(script.Parent:WaitForChild("VfxMalha"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local kit, Formas, V, CF, ANG, rand, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.rand, K.TAU
local rad, sin, cos = math.rad, math.sin, math.cos
local rgb = Color3.fromRGB

local CenaPunho = {}
CenaPunho.Jump = 26 -- altura do salto do golpe final, a mesma da pose (PosePoderes)
local WHITE, CREAM, RED, EMBER, GOLD, IRON = Color3.new(1, 1, 1), rgb(255, 240, 214), rgb(255, 52, 44), rgb(255, 112, 36), rgb(255, 206, 84), rgb(104, 48, 54)
local DUSK = { rgb(160, 36, 40), rgb(206, 62, 44), rgb(112, 24, 40) }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- caminho por pontos: { segundo, lugar, jeito de chegar } — "in" acelera até bater, "out" sai num estalo, nada = suave
type Key = { any }
local function track(keys: { Key }, now: number): Vector3
	local a = keys[1]
	for i = 2, #keys do
		local b = keys[i]
		if now < b[1] then
			local k = math.clamp((now - a[1]) / math.max(0.01, b[1] - a[1]), 0, 1)
			k = if b[3] == "in" then k ^ 3 elseif b[3] == "out" then 1 - (1 - k) ^ 3 else smooth(k)
			return a[2]:Lerp(b[2], k)
		end
		a = b
	end
	return a[2]
end
local function grow(keys: { Key }, now: number): number -- o mesmo, para um número só
	local list = keys
	local a = list[1]
	for i = 2, #list do
		local b = list[i]
		if now < b[1] then
			return a[2] + (b[2] - a[2]) * smooth((now - a[1]) / math.max(0.01, b[1] - a[1]))
		end
		a = b
	end
	return a[2]
end
local function alive(model: Model): () -> boolean
	local hum = model:FindFirstChildOfClass("Humanoid")
	return function()
		return model.Parent ~= nil and (hum == nil or hum.Health > 0)
	end
end

--------------------------------------------------------------------------------
-- Z: SOCO E PANCADA
--------------------------------------------------------------------------------
function CenaPunho.combo(s: K.Scene)
	local a: any = s.ability
	local model = s.model
	if not model then
		return
	end
	local living = alive(model)
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local big = if type(s.more) == "number" then s.more / a.Size else 1
	local fly = a.Range / a.Speed
	local slam = cast + a.Queda.Wait
	local face = K.aim(s.pos, s.dir)
	local ground = K.floor(s.pos + s.dir * a.Queda.Range)
	local size = 4.6 * math.clamp(big, 1, 1.7)
	local function at(x: number, y: number, z: number): Vector3
		return face:PointToWorldSpace(V(x, y, z))
	end
	local low = ground + V(0, size * 0.55, 0)
	local where = if s.mine then nil else s.pos
	task.spawn(Borracha.arm, model, { limb = "Right Arm", life = slam + 0.62, alive = living, lag = 13,
		at = function(now, from)
			return track({ { 0, from }, { cast * 0.55, at(3.4, -0.4, 11), "out" }, { cast * 0.86, at(2, 1.6, 17) }, { cast, at(1.6, 1.4, 15) }, { cast + fly, at(0.4, 0.8, -a.Range), "out" },
				{ cast + fly + 0.3, at(0.4, 1, -a.Range - 1) }, { slam - 0.44, at(1, 3.6, -9) }, { slam - 0.28, at(3, 13, 12) }, { slam - 0.14, at(1, 32, 3), "out" }, { slam, low, "in" },
				{ slam + 0.4, low }, { slam + 0.62, from, "in" } }, now)
		end,
		size = function(now)
			return grow({ { 0, 1 }, { cast * 0.7, size * 0.8 }, { cast + fly, size }, { slam - 0.4, size * 0.62 }, { slam - 0.1, size * 1.25 }, { slam + 0.4, size * 1.1 }, { slam + 0.62, 1 } }, now)
		end })
	Audio.play("Borracha", 0.7, 0.8, where)
	-- o soco: riscos de ar rentes ao braço e argolas que ele fura
	task.delay(cast, function()
		if not living() then
			return
		end
		Audio.play("Mola", 0.7, 0.8, where)
		kit.dust(K.floor(s.pos), 3, kit.soil(s.pos).color)
		for i = 1, K.many(7) do
			Formas.thrust(at(cos(i * 2.2) * 2.6, 0.8 + sin(i * 2.2) * 1.9, -rand(6, a.Range * 0.5)), s.dir, a.Range * rand(0.35, 0.55), 0.8, WHITE, rand(0.2, 0.34))
		end
		for i = 1, 3 do
			task.delay(fly * i / 3, function()
				local host = kit.anchor(face * CF(0.4, 0.9, -a.Range * i / 3.2), 0.5)
				Formas.hoop(host, ANG(rad(90), 0, 0), 3 + i * 1.7, 0.45, if i == 2 then s.hot else WHITE, 0.2)
				kit.tween(host, 0.4, { CFrame = host.CFrame * CF(0, 0, -5) })
			end)
		end
		task.wait(fly)
		local tip = at(0.4, 0.9, -a.Range - size * 0.7)
		VfxMalha.burst("Coroa", CFrame.lookAt(tip, tip + s.dir) * ANG(rad(-90), 0, 0), { Color = WHITE, Life = 0.32, From = V(1, 1, 1), To = V(6, 5, 6), Turn = 0.4 })
		K.hit(s, 0.7, tip)
	end)
	-- a mão sobe por cima da cabeça
	task.delay(slam - 0.3, function()
		if living() then
			Audio.play("Dash", 0.6, 0.7, where)
			kit.dust(K.floor(s.pos), 4, kit.soil(s.pos).color)
		end
	end)
	task.delay(slam, function()
		if not living() then
			return
		end
		local r = a.Queda.Size * big
		Audio.play("Slam", 0.9, 0.85, if s.mine then nil else ground)
		ImpactoSolo.play({ Position = ground, Radius = r * 0.62, Intensity = 1.5, Duration = 2.6 })
		kit.scorch(ground, r * 0.7, 3.4)
		VfxMalha.burst("Coroa", CF(ground), { Color = WHITE, Life = 0.42, From = V(3, 1, 3), To = V(r * 0.75, r * 0.5, r * 0.75), Turn = 0.3 })
		VfxMalha.burst("Onda", CF(ground + V(0, 1, 0)), { Color = CREAM, Life = 0.55, From = V(2, 1, 2), To = V(r, r * 0.35, r), Turn = 1.2 })
		kit.groundRing(ground + V(0, 0.2, 0), WHITE, r, 0.5, 1)
		for i = 1, K.many(6) do -- meias-luas de ar que sobem em volta
			local q = i / 6 * TAU
			kit.slash(CF(ground + K.polar(q, r * 0.45, rand(1.5, 4))) * ANG(rand(-0.4, 0.4), -q, rad(90) + rand(-0.5, 0.5)), WHITE, r * rand(0.4, 0.6), 0.6, rand(0.25, 0.38))
		end
		K.hit(s, 1.5, ground)
	end)
end

--------------------------------------------------------------------------------
-- V: O PUNHO EM BRASA
--------------------------------------------------------------------------------
-- céu vermelho: uma camada de cor para quem está perto e, para quem usou, nuvens de fim de tarde fechando em volta
local tint: ColorCorrectionEffect?
local tints = 0
local function redden(center: Vector3, time: number, living: () -> boolean)
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - center).Magnitude > 170 then
		return
	end
	tints += 1
	local mine = tints
	local g = tint
	if not g or not g.Parent then
		g = Instance.new("ColorCorrectionEffect")
		g.Name = "PunhoLuz"
		g.Parent = Lighting
		tint = g
	end
	kit.tween(g :: Instance, 0.4, { TintColor = rgb(255, 204, 196), Contrast = 0.14, Saturation = 0.12 })
	local t0 = os.clock()
	while os.clock() - t0 < time and living() and mine == tints do
		task.wait(0.1)
	end
	if mine == tints and tint then
		kit.tween(tint, 0.6, { TintColor = WHITE, Contrast = 0, Saturation = 0 })
		task.wait(0.7)
		if mine == tints and tint then
			tint:Destroy()
			tint = nil
		end
	end
end

-- "BOOM!" de gibi: uma estrela de pontas e a palavra, que nasce com um tranco e treme
local function word(at: Vector3, text: string, wide: number, life: number)
	local host = kit.anchor(CF(at), life + 0.2)
	local board = Instance.new("BillboardGui")
	board.Name = "Onomatopeia"
	board.Size = UDim2.fromScale(wide, wide * 0.72)
	board.MaxDistance, board.LightInfluence, board.AlwaysOnTop = 260, 0, true
	local all = Instance.new("Frame")
	all.BackgroundTransparency, all.AnchorPoint, all.Position, all.Size = 1, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.05, 0.05)
	all.Rotation = -8
	all.Parent = board
	for layer, color in ipairs({ rgb(120, 10, 16), RED, GOLD }) do
		for i = 0, 3 do -- quadrados girados formam as pontas
			local f = Instance.new("Frame")
			f.BorderSizePixel, f.BackgroundColor3, f.AnchorPoint, f.Position = 0, color, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			local k = 0.74 - layer * 0.07 - (i % 2) * 0.08
			f.Size, f.SizeConstraint = UDim2.fromScale(k, k), Enum.SizeConstraint.RelativeYY
			f.Rotation, f.ZIndex = i * 22.5, layer
			f.Parent = all
		end
	end
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.AnchorPoint, label.Position, label.Size = 1, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.46)
	label.Font, label.Text, label.TextScaled, label.TextColor3, label.ZIndex = Enum.Font.Bangers, text, true, WHITE, 5
	local edge = Instance.new("UIStroke")
	edge.Color, edge.Thickness = rgb(60, 6, 12), 4
	edge.Parent = label
	label.Parent = all
	board.Parent = host
	kit.tween(all, 0.16, { Size = UDim2.fromScale(1, 1), Rotation = 5 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	task.delay(0.2, kit.tween, all, life - 0.45, { Rotation = -3 }, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out)
	task.delay(life - 0.2, kit.tween, all, 0.2, { Size = UDim2.fromScale(0.05, 0.05) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
end

local function sparks(at: () -> Vector3, reach: number, time: number, gap: number, living: () -> boolean) -- raios de brasa que escapam
	local t0 = os.clock()
	while os.clock() - t0 < time and living() do
		local p = at()
		for i = 1, if Graphics.Current.Effects >= 0.6 then 2 else 1 do
			kit.bolt(p + kit.randomDir() * reach * 0.3, p + kit.randomDir() * reach * rand(0.7, 1.2), if i == 1 then RED else GOLD, reach * 0.035, 0.14, 1)
		end
		task.wait(gap)
	end
end

function CenaPunho.final(s: K.Scene)
	local a: any = s.ability
	local model = s.model
	if not model then
		return
	end
	local living = alive(model)
	local hit = if type(s.time) == "number" then s.time else a.CastTime -- o instante da batida
	local after = a.Cena.After
	local start = s.pos - s.dir * a.Range -- s.pos é o alvo no chão
	local face = K.aim(start, s.dir)
	local ground, feet = K.floor(s.pos), K.floor(start)
	local r = math.min(a.Size * (if type(s.more) == "number" then s.more / a.Size else 1), 46)
	local up = CenaPunho.Jump
	local where = if s.mine then nil else s.pos
	local function at(x: number, y: number, z: number): Vector3
		return face:PointToWorldSpace(V(x, y, z))
	end
	local function on(time: number, fn: () -> ())
		task.delay(time, function()
			if living() then
				fn()
			end
		end)
	end
	-- momentos da cena, em partes do tempo até a batida
	local leap, gather, climb, open, wide, drop = 0.07 * hit, 0.22 * hit, 0.33 * hit, 0.44 * hit, 0.6 * hit, 0.86 * hit
	if s.mine then
		CameraCine.play({
			{ At = 0, Eye = at(5, -1.6, -9), Look = at(0, 0, 0), Fov = 58, Roll = -6, Cut = true }, -- rente ao chão: ele encolhe e dispara
			{ At = leap, Eye = at(5.4, -1.7, -9.6), Look = at(0, 0.4, 0), Fov = 54, Roll = -6 },
			{ At = gather - 0.12, Eye = at(6, -1.4, -11), Look = at(0, up - 2, 0), Fov = 72, Roll = 3 },
			{ At = gather - 0.1, Eye = at(-5.6, up - 0.2, -7.4), Look = at(0, up - 0.2, -0.6), Fov = 54, Roll = 7, Cut = true }, -- no ar: a energia no peito
			{ At = climb, Eye = at(-3.4, up + 0.2, -7.6), Look = at(0, up, -0.6), Fov = 46, Roll = 2 },
			{ At = climb + 0.02, Eye = at(1.6, up - 15, -3), Look = at(0, up + 1, 0), Fov = 62, Cut = true }, -- por baixo: os riscos passam por ele
			{ At = open, Eye = at(-1.6, up - 13, -4), Look = at(0, up + 1.5, 0), Fov = 74, Roll = 12 },
			{ At = open + 0.02, Eye = at(-6.4, up + 1, 1.8), Look = at(1.2, up + 0.8, 0.6), Fov = 48, Roll = -5, Cut = true }, -- o braço para trás esquenta
			{ At = wide, Eye = at(-5.2, up + 0.4, -4.6), Look = at(1.4, up + 2.4, 1.6), Fov = 56, Roll = -2 },
			{ At = wide + 0.02, Eye = at(-3, up - 8, -27), Look = at(9, up + 6, 2), Fov = 66, Cut = true }, -- de longe: ele pequeno, o punho nas nuvens
			{ At = drop, Eye = at(0, up - 8, -26), Look = at(12, up + 9, 4), Fov = 68, Roll = 2 },
			{ At = drop + 0.02, Eye = at(-7, 0, -a.Range - 21), Look = at(8, up + 12, 0), Fov = 74, Roll = -6, Cut = true }, -- do chão, de frente: o punho vem na direção da tela
			{ At = hit - 0.02, Eye = at(-9, 0, -a.Range - 25), Look = ground + V(0, 9, 0), Fov = 84, Roll = -2 },
			{ At = hit, Eye = at(-41, 9, -4), Look = at(0, 9, -16), Fov = 66, Roll = -5, Cut = true }, -- de lado: o braço inteiro cravado no chão
			{ At = hit + after - 0.35, Eye = at(-46, 12, -1), Look = at(0, 10, -15), Fov = 68, Roll = -2 },
			{ At = hit + after, Eye = at(-30, 9, 14), Look = at(0, 4, -8), Fov = 70 },
		}, hit + after)
	end
	local cinema = s.mine ~= nil and CameraCine.Active
	-- o braço: some atrás dele, cresce acima das nuvens, esquenta e desce
	local size = 11
	local low = ground + V(0, size * 0.55, 0)
	local fist = at(0, up, 0)
	local glow = kit.anchor(CF(fist), hit + after * 0.8)
	local lamp = kit.light(glow, EMBER, 34, hit + after * 0.8, true)
	lamp.Brightness = 0
	on(wide - 0.2, function()
		kit.tween(lamp, 0.6, { Brightness = 2.4 })
	end)
	task.spawn(function()
		task.wait(climb)
		if not living() then
			return
		end
		local d = climb
		Borracha.arm(model, { limb = "Right Arm", life = hit + after * 0.78 - d, alive = living, lag = 9, hot = IRON, veins = EMBER, fist = 2,
			at = function(now, from)
				fist = track({ { 0, from }, { open - d, at(4, up + 1, 7), "out" }, { wide - d, at(13, up + 10, 10) }, { drop - d - 0.18, at(23, up + 19, 6) }, { drop - d, at(24, up + 24, 13) }, { hit - d, low, "in" },
					{ hit + after * 0.55 - d, low }, { hit + after * 0.78 - d, from, "in" } }, now)
				glow.CFrame = CF(fist + s.dir * 3 - V(0, 8, 0))
				return fist
			end,
			size = function(now)
				return grow({ { 0, 1 }, { open - d, 2.2 }, { wide - d, 4.6 }, { drop - d - 0.2, size }, { hit + after * 0.5 - d, size }, { hit + after * 0.78 - d, 1 } }, now)
			end,
			tint = function(now)
				return grow({ { 0, 0 }, { open - d, 0.1 }, { wide - d + 0.35, 1 }, { hit + after * 0.5 - d, 1 }, { hit + after * 0.75 - d, 0 } }, now)
			end })
	end)
	Audio.play("Borracha", 0.8, 0.8, where)
	on(leap, function() -- o salto
		Audio.play("Mola", 0.8, 0.7, where)
		kit.dust(feet, 7, kit.soil(feet).color)
		ImpactoSolo.play({ Position = feet, Radius = 5, Intensity = 0.7, Duration = 1.4 })
		for k = 0, 3 do
			task.delay(k * 0.06, function()
				kit.groundRing(feet + V(0, 1 + k * 5, 0), if k % 2 == 0 then WHITE else s.hot, 6 - k, 0.4, 0.5)
			end)
		end
		if s.mine then
			s.mine.shake(0.9, 0.3)
		end
	end)
	on(gather - 0.06, function() -- a energia no peito: um núcleo vivo com fitas em volta, puxando faíscas
		local time = climb - gather + 0.1
		local core = at(0, up - 0.1, -1.7)
		task.spawn(redden, start, hit + after - gather - 0.5, living)
		Audio.play("Awaken", 0.7, 0.8, where)
		local host = kit.anchor(CF(core), time)
		kit.light(host, RED, 12, time, true).Brightness = 1.2
		K.swarm({ n = 3, mesh = function(i) return ({ "Nucleo", "Rede", "Redemoinho" })[i] end, size = function(i) return ({ 0.42, 0.75, 1 })[i] end, color = function(i) return ({ CREAM, RED, IRON })[i] end, life = time,
			at = function(i, t) return CF(core) * ANG(t * 5 * i, t * 7 * (if i == 2 then -1 else 1), i) end, scale = function(t) return K.rise(math.min(1, t * 1.6)) * (0.9 + 0.12 * sin(t * 40)) end })
		sparks(function() return core end, 1.7, time, 0.06, living)
	end)
	on(climb, function() -- a subida: riscos de luz passam por ele de cima para baixo
		Audio.play("Dash", 0.7, 0.5, where)
		local time = open - climb + 0.08
		local n = K.many(26)
		local lane = {}
		for i = 1, n do
			lane[i] = { p = K.polar(i * 2.4, rand(3, 9), 0), y = rand(0, 1), l = rand(10, 22), w = rand(0.12, 0.4) }
		end
		K.swarm({ n = n, mesh = "Risco", size = function(i) return V(lane[i].w, lane[i].w, lane[i].l) end, life = time, color = function(i) return if i % 4 == 0 then RED elseif i % 3 == 0 then GOLD else WHITE end,
			at = function(i, t)
				local q = lane[i]
				return CF(at(0, up, 0) + q.p + V(0, 26 - ((q.y + t * 1.7) % 1) * 52, 0)) * ANG(rad(-90), 0, 0)
			end, scale = function(t) return math.min(1, t * 8, (1 - t) * 8) end })
	end)
	on(climb - 0.08, function() -- o céu fecha
		local time = hit + after * 0.6 - climb
		if cinema and VfxMalha.has("Poente") then
			K.swarm({ n = 1, mesh = "Poente", size = 170, matte = false, life = time, fade = 1 - 0.4 / time, color = WHITE, scale = function() return 1 end, at = function(_, t) return face * CF(0, up * 0.4, 0) * ANG(0, t * 0.2, 0) end })
		end
		if cinema and VfxMalha.has("Nuvem1") then
			local n = K.many(20)
			K.swarm({ n = n, mesh = function(i) return "Nuvem" .. i % 3 + 1 end, matte = true, life = time, fade = 1 - 0.4 / time, color = function(i) return DUSK[i % 3 + 1] end,
				size = function(i) return V(1, if i % 4 == 0 then 0.3 else 0.42, 1) * (30 + i * 7 % 17) end, scale = function(t) return smooth(t * time / 0.35) end,
				at = function(i, t)
					local q = i / n * TAU + t * 0.25
					return face * CF(cos(q) * (92 + i % 3 * 14), up + 8 + (i * 11 % 5) * 11 + (if i % 2 == 0 then 22 else 0), sin(q) * (92 + i % 3 * 14)) * ANG(0, i, 0)
				end })
			K.swarm({ n = K.many(9), mesh = function(i) return "Miolo" .. i % 3 + 1 end, life = time, fade = 1 - 0.4 / time, color = function(i) return if i % 2 == 0 then EMBER else RED end, alpha = 0.35, -- clarões de brasa entre elas
				size = function(i) return V(1, 0.22, 1) * (26 + i * 5 % 13) end, scale = function(t) return smooth(t * time / 0.35) end,
				at = function(i, t)
					local q = i / 9 * TAU + 0.4 + t * 0.25
					return face * CF(cos(q) * 118, up + 2 + i % 3 * 12, sin(q) * 118) * ANG(0, i * 2, 0)
				end })
		end
	end)
	on(open, function() -- o ombro esquenta
		local shoulder = at(1.4, up + 0.8, 1)
		kit.light(kit.anchor(CF(shoulder), wide - open), EMBER, 18, wide - open, true).Brightness = 1.4
		sparks(function() return shoulder end, 3.4, wide - open, 0.09, living)
	end)
	on(wide, function() -- o punho gigante esquenta lá em cima
		Audio.play("Roar", 0.5, 0.5, where)
		if s.mine then
			s.mine.shake(0.5, drop - wide)
		end
		sparks(function() return fist end, 13, drop - wide, 0.09, living)
	end)
	on(drop - 0.06, function()
		Audio.play("Dash", 0.9, 0.45, where)
		kit.flash(fist, EMBER, 7)
		if s.mine then
			s.mine.impact(1, fist, RED)
		end
		for i = 1, K.many(6) do -- o ar abre em volta do punho que desce
			task.delay(i * 0.07, function()
				if living() then
					Formas.thrust(fist + kit.randomDir() * 6, low - fist, 18, 1.4, if i % 2 == 0 then GOLD else WHITE, 0.24)
				end
			end)
		end
	end)
	on(hit, function() -- a batida
		Audio.play("Blast", 1, 0.8, where)
		Audio.play("Slam", 1, 0.7, where)
		ImpactoSolo.play({ Position = ground, Radius = r * 0.62, Intensity = 2, Duration = 3.4, Glow = EMBER })
		kit.scorch(ground, r * 0.75, 6)
		kit.cracks(ground, r * 0.9, EMBER, 12, 3)
		VfxMalha.burst("Coroa", CF(ground), { Color = EMBER, Life = 0.75, From = V(4, 2, 4), To = V(r * 0.7, r * 0.6, r * 0.7), Turn = 0.4, Shade = true })
		VfxMalha.burst("Onda", CF(ground + V(0, 1.2, 0)), { Color = GOLD, Life = 0.8, From = V(3, 2, 3), To = V(r * 1.1, r * 0.4, r * 1.1), Turn = -1.3 })
		kit.groundRing(ground + V(0, 0.2, 0), CREAM, r, 0.6, 1.6)
		kit.rocks(ground, r * 0.5, 10, 2.4)
		kit.dust(ground, r, kit.soil(ground).color)
		word(ground + V(0, 23, 0) + s.dir * 13, "BOOM!", 30, after * 0.8)
		K.hit(s, 2, ground)
		for k = 1, 4 do -- a força continua empurrando: ondas e raios de brasa em volta do punho
			task.delay(k * 0.17, function()
				if living() then
					kit.groundRing(ground + V(0, 0.2, 0), if k % 2 == 0 then GOLD else RED, r * (0.45 + k * 0.14), 0.4, 0.9)
					if s.mine then
						s.mine.shake(1.1 - k * 0.2, 0.2)
					end
				end
			end)
		end
		sparks(function() return ground + V(0, 5, 0) end, 15, after * 0.55, 0.07, living)
	end)
	on(hit + after * 0.8, function() -- o braço volta e ele cai de pé
		Audio.play("Mola", 0.6, 1.1, where)
		kit.dust(feet, 4, kit.soil(feet).color)
	end)
end

return CenaPunho
