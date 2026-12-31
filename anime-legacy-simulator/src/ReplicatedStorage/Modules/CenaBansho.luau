--!strict
-- CenaBansho (ModuleScript) — ReplicatedStorage > Modules > CenaBansho
-- AS DUAS CENAS DE DESPERTAR DO SHINRA, sem nome nem título na tela.
--   azul (2,1 s) — PRESSÃO DA MORTE: o corpo vira um vulto preto e o fogo azul estoura de dentro dele.
--   play (17,6 s) — SHINRA BANSHOMAN: 0,0 a mãe e o Sho dão as mãos para ele, um de cada lado · 2,3 os três viram vulto na coluna dourada · 3,5 tinta e a tela dividida
--     com o rosto dos três · 5,9 a ressonância das almas: três esferas se fundem · 7,1 o ovo de três cores gira e racha · 9,8 ele nasce de dentro (a roupa troca aqui)
--     10,4 o rosto falando, cortado com o sorriso aceso e as fitas · 14,0 a câmera sobe pelo corpo · 15,7 o sorriso · 17,0 cai de pé e o chão responde
-- Os dois ao lado são do AtoresBansho, o que cobre a tela é do TelaBansho, o ovo é do OvoBansho e o céu é do CeuBansho.
-- A roupa é do Lutas (atributo Banshoman), as fitas do FitasBansho e a boca do RostoBansho. Todos em volta veem; a câmera é só de quem despertou. A proteção e o corpo
-- parado são do servidor. Roda só no CLIENTE.

local AtoresBansho = require(script.Parent:WaitForChild("AtoresBansho"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local CeuBansho = require(script.Parent:WaitForChild("CeuBansho"))
local FitasBansho = require(script.Parent:WaitForChild("FitasBansho"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local MaeBansho = require(script.Parent:WaitForChild("MaeBansho"))
local OvoBansho = require(script.Parent:WaitForChild("OvoBansho"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local RostoBansho = require(script.Parent:WaitForChild("RostoBansho"))
local TelaBansho = require(script.Parent:WaitForChild("TelaBansho"))
local VfxFaisca = require(script.Parent:WaitForChild("VfxFaisca"))
local VfxRastro = require(script.Parent:WaitForChild("VfxRastro"))
local kit, Formas, V, CF, ANG, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.TAU
local BLUE, STAR = VfxRastro.Blue, VfxRastro.Star
local WHITE, INK, UP = Color3.new(1, 1, 1), Color3.fromRGB(6, 6, 10), V(0, 1, 0)
local SUNRISE = Color3.fromRGB(255, 190, 72)

local CenaBansho = {}
CenaBansho.Azul = GameConfig.Awakening.AzulScene
CenaBansho.Time = GameConfig.Banshoman.Scene
CenaBansho.Swap = GameConfig.Banshoman.Swap
CenaBansho.Speak, CenaBansho.SpeakTime = 10.5, 6.2 -- segundo em que ele começa a falar, e quanto tempo a boca fica no rosto
CenaBansho.Line = { { 0.05, 0.85 }, { 1.2, 2.1 }, { 3.7, 5.1 } } -- sem voz, as sílabas caem nestes trechos
CenaBansho.Lift = 3 -- studs que ele flutua (o mesmo da pose BanshoCena)
CenaBansho.Land = 17
type Lens = { shake: (number, number) -> (), flash: (Color3, number) -> (), cine: boolean? } -- cine = a câmera de cinema está valendo (e com ela a tela dividida)

local function pose(char: Model, id: string, time: number)
	local sample, total, legs = PosePoderes.get(GameConfig.Banshoman.Power, id, time)
	if sample then
		HeroMoves.play(char, sample, total, legs)
	end
end
-- o corpo inteiro numa cor só; devolve como tirar
local function silhouette(char: Model, rim: Color3, life: number): (number) -> ()
	local h = Instance.new("Highlight")
	h.Name = "VultoBansho"
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.FillColor, h.FillTransparency, h.OutlineColor, h.OutlineTransparency = INK, 1, rim, 1
	h.Parent = char
	kit.tween(h, 0.25, { FillTransparency = 0, OutlineTransparency = 0 })
	game:GetService("Debris"):AddItem(h, life)
	return function(time: number)
		kit.tween(h, time, { FillTransparency = 1, OutlineTransparency = 1 })
		task.delay(time, h.Destroy, h)
	end
end
-- clarão atrás do corpo, para o vulto aparecer contra a luz
local function backlight(at: Vector3, color: Color3, size: number, life: number)
	local host = kit.anchor(CF(at), life + 0.1)
	kit.emitter(kit.at(host), kit.TEX.glow, color, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(0), Size = kit.seq(0, size * 0.3, 0.3, size, 1, size * 1.1), Transparency = kit.seq(0, 1, 0.2, 0.25, 0.8, 0.3, 1, 1), LightEmission = 0.9, ZOffset = -3 }):Emit(2)
	kit.light(host, color, size * 1.4, life)
end

local function setup(who: Player, char: Model): (BasePart?, CFrame, (number, () -> ()) -> ())
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil, CFrame.identity, function() end
	end
	local base = K.aim(root.Position, root.CFrame.LookVector * V(1, 0, 1))
	return root, base, function(time: number, fn: () -> ())
		task.delay(time, function()
			if char.Parent and who.Character == char and who:GetAttribute("Awakened") == true then
				fn()
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- PRESSÃO DA MORTE
--------------------------------------------------------------------------------
function CenaBansho.azul(who: Player, char: Model, mine: Lens?)
	local root, base, at = setup(who, char)
	if not root then
		return
	end
	local ground = K.floor(base.Position)
	local hear = if mine then nil else base.Position
	char:SetAttribute("EmCena", true)
	task.delay(CenaBansho.Azul, function()
		if char.Parent then
			char:SetAttribute("EmCena", nil)
		end
	end)
	pose(char, "AzulCena", 1.6)
	local clear = silhouette(char, BLUE.c, 3)
	Audio.play("RegentePortal", 0.9, 0.7, hear)
	VfxRastro.flames(BLUE, { n = K.many(12), size = 2.4, tall = 1.5, life = 0.72, at = function(i, t) -- fiapos azuis sugados para o vulto
		local a = i * 2.399 + t * 4
		return K.aim(base.Position + K.polar(a, 9 * (1 - t ^ 1.6) + 0.6, (i % 5 - 2) * 1.2 * (1 - t)), K.polar(a, 1)) * ANG(math.rad(-90), 0, 0)
	end })
	at(0.7, function()
		clear(0.35)
		Audio.play("Blast", 0.9, 1.1, hear)
		Audio.play("Fogo", 1, 1.3, hear)
		if mine then
			mine.flash(BLUE.hot, 0.12)
			mine.shake(1.3, 0.5)
		end
		local n = K.many(20)
		K.swarm({ n = n, mesh = "Lanca", life = 0.7, size = function(i) return V(0.8, 0.8, 5 + i % 4 * 2) end, color = function(i) return if i % 3 == 0 then WHITE elseif i % 3 == 1 then BLUE.hot else BLUE.c end, fade = 0.5, at = function(i, t)
			local way = (K.polar(i * 2.399, 1) + UP * (0.1 + (i * 0.37) % 0.9)).Unit
			return K.aim(base.Position + way * (2 + 17 * K.out(t)), way)
		end })
		VfxRastro.flames(BLUE, { n = K.many(12), size = function(i) return 2.4 + i % 3 * 0.8 end, tall = 1.5, life = 1.3, at = function(i, t)
			local a = i / 12 * TAU
			return CF(ground + K.polar(a, 2.4 + 5 * K.out(t))) * ANG(0, -a - math.pi / 2, 0) * ANG(math.rad(-22), 0, 0)
		end })
		kit.groundRing(ground + V(0, 0.3, 0), BLUE.hot, 22, 0.6, 1.8)
		kit.cracks(ground, 12, BLUE.c, 10, 2.6)
		ImpactoSolo.play({ Position = ground, Radius = 8, Intensity = 1.3, Duration = 3, Glow = BLUE.c })
		kit.embers(base.Position, BLUE.hot, 26, 9, 14)
	end)
end
function CenaBansho.azulShots(body: CFrame): { any }
	local function shot(time: number, eye: Vector3, look: Vector3, fov: number, roll: number, cut: boolean?): any
		return { At = time, Eye = body * eye, Look = body * look, Fov = fov, Roll = roll, Cut = cut }
	end
	return {
		shot(0, V(-2.2, 0.4, -5.4), V(0, 1.2, 0), 48, -4, true), shot(0.68, V(-1.6, 0.7, -4.4), V(0, 1.4, 0), 42, -2),
		shot(0.7, V(6, -1.4, -14), V(0, 2.4, 0), 66, 4, true), shot(2, V(8, 0.6, -18), V(0, 3, 0), 72, 2),
	}
end

--------------------------------------------------------------------------------
-- SHINRA BANSHOMAN: os três corações, a ressonância das almas, o ovo e o corpo novo
--------------------------------------------------------------------------------
local SIDE = 5.7 -- a que distância os outros dois ficam: as mãos se encontram no meio
local GOLD, RED = Color3.fromRGB(255, 206, 60), Color3.fromRGB(255, 70, 60)
local SKY = Color3.fromRGB(150, 236, 255)
local FROST = { c = Color3.fromRGB(96, 206, 255), hot = Color3.fromRGB(226, 250, 255), deep = Color3.fromRGB(40, 130, 240) }
local SOULS = { Color3.fromRGB(250, 226, 30), Color3.fromRGB(240, 120, 228), Color3.fromRGB(70, 226, 240) } -- a mãe, o Sho e o Shinra

-- o corpo some por um tempo (vira as almas e depois está dentro do ovo)
local function vanish(char: Model, time: number)
	local born, list = os.clock(), {}
	while os.clock() - born < time and char.Parent do
		table.clear(list)
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = 1
				table.insert(list, d)
			end
		end
		task.wait()
	end
	for _, d in ipairs(list) do
		d.LocalTransparencyModifier = 0
	end
end

function CenaBansho.play(who: Player, char: Model, mine: Lens?)
	local root, base, at = setup(who, char)
	if not root then
		return
	end
	local ground = K.floor(base.Position)
	local hear = if mine then nil else base.Position
	local middle = base.Position + V(0, CenaBansho.Lift, 0)
	local heart = middle + V(0, 0.4, 0) -- o meio das almas e do ovo
	local talk: any, voice: Sound?, egg: OvoBansho.Egg?, screen: any = nil, nil, nil, nil
	local cast: { AtoresBansho.Actor } = {}
	local skies: { () -> () } = {}
	local function sky(name: string, spot: Vector3, spin: number) -- um céu de cada vez, e só para quem está na cena
		for _, close in ipairs(skies) do
			close()
		end
		table.clear(skies)
		if mine and mine.cine and char:GetAttribute("EmCena") and name ~= "" then
			skies[1] = CeuBansho.open(name, spot, kit.folder(), spin)
		end
	end
	local over = false
	char:SetAttribute("EmCena", true)
	if mine and mine.cine then
		screen = TelaBansho.open()
	end
	local function drop() -- os dois saem de cena
		for _, a in ipairs(cast) do
			a.destroy()
		end
		table.clear(cast)
	end
	task.spawn(function() -- caiu no meio ou acabou: nada da cena fica para trás
		local born = os.clock()
		while os.clock() - born < CenaBansho.Time and char.Parent and who.Character == char and who:GetAttribute("Awakened") == true do
			task.wait(0.1)
		end
		over = true
		if talk then
			talk.stop()
		end
		if voice and os.clock() - born < CenaBansho.Time then
			voice:Destroy()
		end
		if screen then
			screen.close()
		end
		if egg then
			egg.destroy()
		end
		sky("", ground, 0)
		drop()
		if char.Parent then
			char:SetAttribute("EmCena", nil)
		end
	end)
	task.spawn(RostoBansho.preload)
	task.spawn(OvoBansho.preload)
	task.spawn(MaeBansho.preload)
	pose(char, "BanshoCena", CenaBansho.Time)
	local function jolt(power: number, time: number)
		if mine then
			mine.shake(power, time)
		end
	end

	-- 0,0 AS MÃOS: a mãe já segura a esquerda dele; o Sho chega e bate a mão na direita
	local sho, mae = AtoresBansho.sho(kit.folder()), AtoresBansho.mae(kit.folder())
	cast[1], cast[2] = sho, mae
	local torso = char:FindFirstChild("Torso")
	task.spawn(function()
		local born = os.clock()
		local rest = if torso and torso:IsA("BasePart") then K.limb(torso).Position.Y else 0
		while #cast == 2 and not over do
			local t = os.clock() - born
			local up = if torso and torso:IsA("BasePart") then K.limb(torso).Position.Y - rest else 0 -- sobem junto com ele
			local come = K.out(math.clamp((t - 0.95) / 0.33, 0, 1))
			sho.stand(base * CF(SIDE + 1.1 * (1 - come), up, 0) * ANG(0, 0.12, 0))
			mae.stand(base * CF(-SIDE, up, 0) * ANG(0, -0.12, 0))
			local float = math.clamp((t - 2.4) / 1.1, 0, 1)
			sho.arm("Left Arm", 14 + 64 * come + 8 * float, 24 * (1 - come))
			sho.arm("Right Arm", 10 + 40 * float, -10 * float)
			mae.arm("Right Arm", 78 + 8 * float, 0)
			mae.arm("Left Arm", 12 + 40 * float, -10 * float)
			sho.look(12 - 12 * float, 14 * float)
			mae.look(-12 + 12 * float, 14 * float)
			task.wait()
		end
	end)
	Audio.play("RegentePortal", 0.9, 0.5, hear)
	VfxRastro.flames(BLUE, { n = K.many(10), size = 2.6, tall = 1.5, life = 0.8, at = function(i, t) -- as chamas azuis se apagam nele
		local a = i / 10 * TAU + t * 5
		return CF(ground + K.polar(a, 4.4 * (1 - t * 0.6))) * ANG(0, -a, 0) * ANG(math.rad(-24), 0, 0)
	end, scale = function(t) return (1 - t) ^ 0.7 end })
	kit.embers(base.Position, RED, 22, 6, 9)
	if mine and mine.cine then
		CeuBansho.preload()
		sky("Aurora", ground + V(0, 0.35, 0), 0.05)
	end
	at(1.28, function()
		local hands = base * V(2.9, 0.75, -0.2)
		Audio.play("Slam", 0.8, 1.5, hear)
		kit.flash(hands, WHITE, 0.6)
		kit.embers(hands, GOLD, 12, 3, 5)
		jolt(0.8, 0.25)
	end)

	-- 2,4 A LUZ: os três viram vulto dentro de uma coluna dourada, com ondas vermelhas e lascas pretas
	at(2.3, function()
		if mine then
			mine.flash(Color3.fromRGB(120, 14, 10), 0.2)
		end
		Audio.play("Blast", 0.9, 0.8, hear)
		Audio.play("Energia", 0.9, 0.7, hear)
		silhouette(char, GOLD, 1.7)
		for _, a in ipairs(cast) do
			silhouette(a.model, GOLD, 1.7)
		end
		backlight(middle - base.LookVector * 7, SUNRISE, 15, 1.5)
		K.swarm({ n = K.many(46), mesh = "Lanca", life = 1.55, size = function(i) return V(1.3 + i % 4 * 0.8, 1.3 + i % 4 * 0.8, 14 + i % 5 * 7) end, color = function(i) return if i % 4 == 0 then WHITE elseif i % 3 == 0 then Color3.fromRGB(255, 240, 130) else GOLD end, alpha = 0.12, fade = 0.8, at = function(i, t)
			local a, r = i * 2.399, 4 + (i * 0.37) % 1 * 8
			local spot = K.polar(a, r)
			if spot:Dot(base.LookVector) > -1.5 then -- na frente deles ficam só os de fora, para dar para ver os três
				spot = K.polar(a, r + 9)
			end
			return K.aim(ground + spot + UP * (-10 + ((t * 2.2 + i * 0.29) % 1) * 38), UP)
		end })
		K.swarm({ n = K.many(12), mesh = function(i) return "FogoLuz" .. (i % 3 + 1) end, life = 1.4, size = function(i) return V(0.9, 4 + i % 3 * 1.6, 0.9) end, color = INK, matte = true, fade = 0.7, at = function(i, t)
			local q = K.out(t)
			return CF(middle + K.polar(i * 2.399 + t, 6 + 13 * q, (i % 5 - 2) * 3 * q)) * ANG(q * 5 + i, i * 1.3, q * 3)
		end })
		kit.groundRing(ground + V(0, 0.3, 0), GOLD, 30, 1.1, 2)
		kit.cracks(ground, 14, GOLD, 12, 5)
		ImpactoSolo.play({ Position = ground, Radius = 11, Intensity = 1.3, Duration = 4, Glow = GOLD })
		jolt(1.4, 1.1)
	end)
	for k = 0, 2 do -- as ondas vermelhas que passam por eles
		at(2.45 + k * 0.32, function()
			local right, y = base.RightVector, 1 + k * 2.4
			K.swarm({ n = 1, mesh = "Esfera", life = 0.6, size = 0.3, color = RED, trail = 1.5, glow = RED, at = function(_i, t)
				return CF(middle + right * (if k % 2 == 0 then 1 else -1) * (-26 + 52 * t) + V(0, y - 3 + math.sin(t * 13 + k) * 1.5, 0) - base.LookVector * 5)
			end })
		end)
	end
	-- 3,5 quadros de tinta e a TELA DIVIDIDA com os rostos dos três
	local function cut(time: number, fn: (any) -> ())
		at(time, function()
			if screen then
				fn(screen)
			end
		end)
	end
	for i, n in ipairs({ 1, 2, 1 }) do
		cut(3.5 + (i - 1) * 0.12, function(s) s.ink(n) end)
	end
	cut(3.86, function(s) s.faces(false) end)
	at(4.4, function()
		if screen then
			screen.faces(true)
		end
		Audio.play("Blast", 1, 1.2, hear)
		jolt(1, 0.4)
	end)
	cut(4.72, function(s) s.ink(2) end)
	at(4.82, function()
		if screen then
			screen.faces(true)
		end
		Audio.play("Blast", 0.9, 0.9, hear)
	end)
	cut(5.9, function(s) s.clear() end)

	-- 5,9 A RESSONÂNCIA DAS ALMAS: nasce uma, as outras saem de trás dela, giram coladas crescendo, com raio correndo pela pele, até estourar em branco
	at(5.86, function()
		drop()
		task.spawn(vanish, char, CenaBansho.Swap - 5.86)
		Audio.play("Energia", 1, 1.1, hear)
		Audio.play("Raio", 0.8, 1.2, hear)
		sky("Alma", ground + V(0, 0.4, 0), 0.5)
		if mine then
			mine.flash(WHITE, 0.16)
		end
		local LIFE = 1.24
		local function soul(i: number, t: number): (Vector3, number)
			local size = 1.25 + 1.75 * t ^ 1.5 + (if i == 3 then 0.9 * t ^ 5 else 0) -- a do Shinra cobre as outras no fim
			local a = (i - 1) / 3 * TAU + math.pi / 2 + (t * 0.55 + t * t * 0.75) * TAU
			local far = size * 0.92 * math.clamp((t - 0.06) / 0.16, 0, 1) * (1 - 0.6 * t ^ 5)
			return heart + base:VectorToWorldSpace(V(math.cos(a) * far, math.sin(a * 2 + i) * 0.12 * far, -math.sin(a) * far)), size
		end
		local function now(i: number, born: number): (Vector3, number)
			return soul(i, math.min(1, (os.clock() - born) / LIFE))
		end
		local born = os.clock()
		local skins: { BasePart } = {}
		for i = 1, 3 do
			local ball = OvoBansho.piece("alma", i, 0, kit.folder())
			if not ball then -- sem malha: bola lisa
				ball = kit.solid(Enum.PartType.Ball, Enum.Material.Neon, SOULS[i], V(1, 1, 1), CF(heart), LIFE + 0.2)
			end
			(ball :: BasePart).Color = SOULS[i]
			skins[i] = ball :: BasePart
		end
		task.spawn(function()
			while not over and os.clock() - born < LIFE do
				local t = (os.clock() - born) / LIFE
				for i, ball in ipairs(skins) do
					local spot, size = soul(i, t)
					ball.CFrame, ball.Size = CF(spot) * ANG(t * 4 + i, t * 7, 0), V(2, 2, 2) * size * math.clamp(t * 14, 0.02, 1)
				end
				task.wait()
			end
			for _, ball in ipairs(skins) do
				ball:Destroy()
			end
		end)
		local front = base.LookVector
		for k = 1, 13 do
			task.delay(0.1 + k * 0.083, function()
				if over then
					return
				end
				for q = 1, 2 do -- raio que corre pela pele da alma, sempre do lado de quem olha
					local i = (k + q) % 3 + 1
					local roll = k * 2.399 + q * 1.7
					local function skin(turn: number): () -> Vector3
						local way = (front + base:VectorToWorldSpace(V(math.cos(roll + turn), math.sin(roll + turn), 0)) * (0.55 + 0.35 * math.sin(turn * 2.3 + k))).Unit
						return function()
							local spot, size = now(i, born)
							return spot + way * size * 1.05
						end
					end
					for piece = 0, 2 do -- em três pedaços curtos: um só cortaria por dentro dela
						VfxFaisca.bolt(skin(piece * 0.75), skin(piece * 0.75 + 0.75), 0.3, 0.17, { body = WHITE, core = WHITE })
					end
				end
				local spot, size = now(k % 3 + 1, born) -- e um que escapa para fora
				local a = k * 2.1
				local out = base:VectorToWorldSpace(V(math.cos(a), math.sin(a), 0))
				VfxFaisca.bolt(spot + out * size, spot + out * (size + 1.6 + k % 3) + UP * 0.7, 0.3, 0.16, { body = SKY, core = WHITE })
			end)
		end
		task.delay(0.55, function() -- fachos de ouro que saem do meio delas
			if over then
				return
			end
			K.swarm({ n = 11, mesh = "Lanca", life = 0.72, size = function(i) return V(0.35 + i % 3 * 0.4, 0.35 + i % 3 * 0.4, 26) end, color = function(i) return if i % 4 == 0 then WHITE else Color3.fromRGB(255, 220, 74) end, alpha = 0.1, at = function(i, t)
				local a = i * 2.399 + t * 0.5
				local way = base:VectorToWorldSpace(V(math.cos(a), math.sin(a) * 0.8, 0.12)).Unit
				return K.aim(heart + way * (14 + 5 * t), way)
			end, scale = function(t) return math.min(1, t * 6) end })
		end)
	end)

	-- 7,1 A ESFERA: estoura em branco e ela já está lá, tombando em todos os eixos enquanto cresce e a faixa magenta alarga aos trancos
	at(7.1, function()
		if over then
			return
		end
		sky("Aurora", ground + V(0, 0.35, 0), 0.06)
		Formas.starburst(heart, 5, WHITE, 0.32)
		if mine then
			mine.flash(WHITE, 0.34)
		end
		Audio.play("Blast", 0.9, 1.4, hear)
		Audio.play("Vento", 0.8, 0.8, hear)
		kit.groundRing(ground + V(0, 0.6, 0), WHITE, 24, 0.7, 1.2)
		local shell = OvoBansho.new(kit.folder())
		egg = shell
		local extras: { any } = {}
		for i = 1, 6 do -- arcos brancos em órbita, cada um num plano
			extras[i] = { part = OvoBansho.piece("arco", i, 0.25 + i % 3 * 0.2, shell.model.Parent :: Instance), tilt = ANG(i * 1.13, i * 0.7, i * 0.9), speed = (7 + i % 3 * 2.4) * (if i % 2 == 0 then -1 else 1), far = 1.3 + i % 4 * 0.22 }
		end
		local smoke: { any } = {}
		for i = 1, K.many(16) do -- fumaça preta em gancho que sobe da neblina
			smoke[i] = OvoBansho.piece("gancho", i, 1, shell.model.Parent :: Instance)
		end
		task.spawn(function()
			local born, dark, last = os.clock(), false, 0
			while not over and egg == shell do
				local t = os.clock() - born
				local when = t + 7.1
				local radius = 5
				if when < CenaBansho.Swap then
					local turn, size, step = OvoBansho.tumble(math.clamp(t / 2.62, 0, 1))
					radius = size
					if step > last then -- cada passo da rachadura: estalo, tranco e um pulo de tamanho
						if last > 0 then
							Audio.play("Break", 0.7, 1.35 - step * 0.09, hear)
							jolt(0.25 + step * 0.08, 0.22)
							for q = 1, 3 do
								local a, b = turn * ANG(0, q * 2 + step, 0), turn * ANG(0, q * 2 + step + 0.7, 0)
								VfxFaisca.bolt(heart + base:VectorToWorldSpace(a.LookVector) * size * 1.04, heart + base:VectorToWorldSpace(b.LookVector) * size * 1.04, 0.36, 0.2, { body = Color3.fromRGB(255, 140, 210), core = WHITE })
							end
						end
						last = step
					end
					shell.move(CF(heart) * base.Rotation * turn, size + math.sin(t * 26) * 0.03 * step, step)
				else
					if not dark then
						dark = true
						shell.night()
					end
					shell.part(CF(heart) * base.Rotation, 4.9, 0.75 + 0.6 * K.out(math.clamp((when - CenaBansho.Swap) / 0.5, 0, 1)))
				end
				for _, e in ipairs(extras) do
					if e.part then
						e.part.Transparency = if dark then 1 else e.part.Transparency
						local far = radius * e.far + 0.6
						e.part.Size = V(2.2, 2.2, 2.2) * far
						e.part.CFrame = CF(heart) * e.tilt * ANG(math.sin(t * 1.7) * 0.4, t * e.speed, 0)
					end
				end
				for i, p in ipairs(smoke) do
					local u = (t * 0.62 + i * 0.37) % 1
					local side, tall = (i / #smoke * 2 - 1) * 15 + math.sin(t * 2 + i) * 0.5, 3 + i % 4 * 0.9
					local back = 3.5 + i % 3 * 2.5
					p.Size = V(tall * (0.8 + 0.2 * math.sin(t * 5 + i)), tall * (0.5 + u * 0.9), 0.1) * 1.1
					p.CFrame = CF(ground + V(0, 0.4 + u * 6, 0)) * base.Rotation * CF(side, 0, if i % 4 == 0 then -6.5 else back) * ANG(0, if i % 2 == 0 then 0 else math.pi, math.sin(t * 3 + i * 2) * 0.35)
					p.Transparency = 1 - math.sin(u * math.pi) ^ 0.6 * 0.88
				end
				task.wait()
			end
			for _, e in ipairs(extras) do
				if e.part then
					e.part:Destroy()
				end
			end
			for _, p in ipairs(smoke) do
				p:Destroy()
			end
		end)
	end)

	-- 9,8 O NASCIMENTO: a casca vira noite, abre como uma boca, e ele aparece dentro da luz
	cut(CenaBansho.Swap - 0.12, function(s) s.ink(2) end)
	at(CenaBansho.Swap, function() -- o Lutas veste a roupa da loja neste instante
		if screen then
			screen.clear()
		end
		Audio.play("Blast", 1, 0.7, hear)
		FitasBansho.on(char, true)
		silhouette(char, Color3.fromRGB(255, 120, 40), 0.75)
		backlight(heart - base.LookVector * 2.4, Color3.fromRGB(255, 86, 30), 9, 0.72)
		backlight(heart - base.LookVector * 2.2, Color3.fromRGB(255, 226, 150), 5, 0.72)
		VfxRastro.flames(FROST :: any, { n = K.many(18), size = function(i) return 5 + i % 3 * 2 end, tall = 2.6, life = 0.85, at = function(i, _t)
			local a = math.rad(4 + i / 18 * 172) -- só atrás: na frente taparia ele
			return base * CF(V(0, -3, 0) + K.polar(a, 13 + i % 3 * 2)) * ANG(0, -a, 0)
		end })
		jolt(1.4, 0.6)
	end)
	at(10.43, function()
		if egg then
			egg.destroy()
			egg = nil
		end
		sky("Fala", ground + V(0, 0.4, 0), 2.4)
		at(3.6, function()
			sky("Aurora", ground + V(0, 0.35, 0), 0.06)
		end)
		at(6.4, function() -- cai de volta no mapa
			sky("", ground, 0)
		end)
		if mine then
			mine.flash(Color3.fromRGB(255, 150, 40), 0.3)
		end
	end)
	-- 10,45 ELE FALA, cortado com o sorriso aceso no preto e as fitas
	at(CenaBansho.Speak, function() -- com a voz do dono do jogo a boca segue o som dela
		voice = Audio.voice("ShinraBanshoVoz", char:FindFirstChild("Head"), mine ~= nil)
		talk = RostoBansho.speak(char, CenaBansho.SpeakTime, CenaBansho.Line, voice)
	end)
	for _, c in ipairs({ { 11.4, 11.64 }, { 12.65, 13.05 }, { 13.65, 14.05 } }) do
		cut(c[1], function(s) s.smile(false) end)
		if c[1] < 12 then
			cut(c[1] + 0.12, function(s) s.smile(true) end)
		end
		cut(c[2], function(s) s.clear() end)
	end
	-- 14,05 a câmera sobe pelo corpo: chamas claras atrás e fios de ouro cruzando
	at(14, function()
		Audio.play("Energia", 0.8, 0.8, hear)
		VfxRastro.flames(FROST :: any, { n = K.many(20), size = function(i) return 6 + i % 3 * 2.4 end, tall = 2.6, life = 2.7, at = function(i, _t)
			local a = math.rad(8 + i / 20 * 164)
			return base * CF(V(0, -3, 0) + K.polar(a, 15 + i % 3 * 2)) * ANG(0, -a, 0)
		end })
		for k = 0, 4 do
			task.delay(k * 0.42, function()
				if not over then
					K.swarm({ n = 1, mesh = "Esfera", life = 0.7, size = 0.16, color = GOLD, trail = 0.5, glow = GOLD, at = function(_i, t)
						local s = if k % 2 == 0 then 1 else -1
						return base * CF(s * (-7 + 14 * t), -1 + k * 0.8 + 5 * t * (if k % 3 == 0 then 1 else 0.4) + math.sin(t * 5) * 0.8, -1.7 - k % 2)
					end })
				end
			end)
		end
	end)
	at(CenaBansho.Land, function() -- desce e o chão responde
		Audio.play("Slam", 1, 0.7, hear)
		Audio.play("Blast", 0.8, 0.8, hear)
		ImpactoSolo.play({ Position = ground, Radius = 13, Intensity = 1.8, Duration = 5, Glow = STAR.c })
		for k = 0, 2 do
			task.delay(k * 0.09, kit.groundRing, ground + V(0, 0.3, 0), if k == 1 then WHITE else STAR.c, 20 + k * 9, 0.7, 1.8)
		end
		kit.dust(ground, 12, kit.soil(ground).color)
		kit.debris(ground, 6, 12, 48, 1.2)
		Formas.windDome(ground, 20, 9, 0.7, STAR.hot, 0.6)
		jolt(1.8, 0.6)
	end)
end

function CenaBansho.shots(body: CFrame, char: Model?): { any }
	local h = CenaBansho.Lift
	local function shot(time: number, eye: Vector3, look: Vector3, fov: number, roll: number, cut: boolean?): any
		return { At = time, Eye = body * eye, Look = body * look, Fov = fov, Roll = roll, Cut = cut }
	end
	local head = char and char:FindFirstChild("Head")
	local function follow(part: Instance?, else_: Vector3, from: Vector3, to: Vector3, fov: number, roll: number, down: number): (number) -> (Vector3, Vector3, number?, number?)
		return function(u: number) -- ele se mexe com a pose: a câmera acompanha a peça de verdade
			local spot = if part and part:IsA("BasePart") then K.limb(part).Position else body * else_
			return spot + body:VectorToWorldSpace(from:Lerp(to, u)), spot - V(0, down, 0), fov, roll
		end
	end
	local function close(time: number, from: Vector3, to: Vector3, fov: number, roll: number): any
		local top = V(0, h + 1.5, 0)
		return { At = time, Eye = body * (top + from), Look = body * top, Fov = fov, Roll = roll, Cut = true, Move = follow(head, top, from, to, fov, roll, 0.16) }
	end
	local function ribbon(time: number): any -- de perto numa das fitas, por trás
		return { At = time, Eye = body * V(3, h, 7), Look = body * V(1, h - 1, 1.5), Fov = 40, Roll = -6, Cut = true, Move = function(u: number)
			local bands = char and FitasBansho.points(char)
			local band = bands and bands[4]
			local spot = if band and band[5] then band[5] else body * V(1.6, h - 0.6, 1.6)
			return spot + body:VectorToWorldSpace(V(2.2 - u * 1.6, 1.1, 4.6 - u * 0.6)), spot, 40, -6 + u * 4
		end }
	end
	local up = h + 0.4
	return {
		shot(0, V(-3, 1.5, -5.6), V(-2.5, 0.75, 0), 40, 3, true), shot(0.85, V(-2.7, 1.2, -4.7), V(-2.6, 0.72, 0), 36, 1), -- a mão da mãe
		shot(0.88, V(3.6, 0.3, -5.4), V(3, 0.6, 0), 42, -4, true), shot(1.62, V(3.1, 0.6, -4.7), V(2.8, 0.7, 0), 38, -1), -- a do Sho chega e bate
		shot(1.65, V(0, 0.2, -12.4), V(0, 0.7, 0), 56, 0, true), shot(2.28, V(0, 0.5, -10.4), V(0, 0.7, 0), 54, 0), -- os três juntos, ele no meio
		shot(2.3, V(3, -1.4, -27), V(0, 3.6, 0), 62, 3, true), shot(3.9, V(-1, -1, -22), V(0, 4, 0), 58, -2), -- vultos na coluna de luz
		shot(5.8, V(0, up, -15), V(0, up, 0), 46, 0, true), shot(7.08, V(0, up, -12.5), V(0, up, 0), 46, 4), -- as três almas
		shot(7.1, V(0, up + 0.6, -17), V(0, up, 0), 50, 0, true), shot(9.75, V(0, up + 0.4, -15), V(0, up + 0.1, 0), 50, 0), -- o ovo
		shot(9.8, V(0, up + 2.4, -25), V(0, up + 0.6, 0), 52, 0, true), shot(10.4, V(0, up + 1.8, -21), V(0, up + 0.4, 0), 50, 0), -- ele dentro da casca aberta
		close(10.43, V(-0.5, -0.62, -3.5), V(-0.3, -0.5, -3), 40, -3), close(11.64, V(0.7, -0.4, -3.3), V(0.5, -0.35, -2.8), 40, 3), -- o rosto falando
		ribbon(13.05), shot(13.65, V(0, h - 2.4, -6), V(0, h - 2.4, 0), 50, 0, true),
		shot(14.05, V(0.8, h - 2.6, -6.2), V(0, h - 2.4, 0), 48, 2, true), shot(15.7, V(0, h + 0.7, -6.6), V(0, h + 1.1, 0), 50, 0), -- dos pés à cabeça
		close(15.75, V(0.15, -0.3, -3.4), V(0, -0.2, -2.7), 42, 0), -- o sorriso
		shot(16.7, V(9, 1.4, -17), V(0, h, 0), 58, 3, true), shot(17, V(9, 1.2, -17.4), V(0, 1.4, 0), 58, 2), shot(17.6, V(8, 2, -16), V(0, 1, 0), 60, 0), -- cai de pé
	}
end

return CenaBansho
