--!strict
-- CenaBansho (ModuleScript) — ReplicatedStorage > Modules > CenaBansho
-- AS DUAS CENAS DE DESPERTAR DO SHINRA, sem nome nem título na tela.
--   azul (2,1 s) — PRESSÃO DA MORTE: o corpo vira um vulto preto e o fogo azul estoura de dentro dele.
--   play (9,4 s) — SHINRA BANSHOMAN: 0,0 as chamas azuis se apagam · 1,4 a luz nasce do chão e ele sobe · 2,6 vulto contra o clarão, as fitas rasgam das costas
--     3,7 a roupa troca no estouro branco · 3,9 o rosto de perto, falando (a boca mexe) · 6,2 a câmera sobe pelo corpo · 7,6 de longe, ele desce e o chão responde
-- A roupa é do Lutas (atributo Banshoman), as fitas do FitasBansho e a boca do RostoBansho. Todos em volta veem; a câmera é só de quem despertou. A proteção e o corpo
-- parado são do servidor. Roda só no CLIENTE.

local Audio = require(script.Parent:WaitForChild("Audio"))
local FitasBansho = require(script.Parent:WaitForChild("FitasBansho"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local ImpactoSolo = require(script.Parent:WaitForChild("ImpactoSolo"))
local K = require(script.Parent:WaitForChild("LutaKit"))
local PosePoderes = require(script.Parent:WaitForChild("PosePoderes"))
local RostoBansho = require(script.Parent:WaitForChild("RostoBansho"))
local VfxRastro = require(script.Parent:WaitForChild("VfxRastro"))
local kit, Formas, V, CF, ANG, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.TAU
local BLUE, STAR = VfxRastro.Blue, VfxRastro.Star
local WHITE, INK, UP = Color3.new(1, 1, 1), Color3.fromRGB(6, 6, 10), V(0, 1, 0)
local SUNRISE = Color3.fromRGB(255, 190, 72)

local CenaBansho = {}
CenaBansho.Azul = GameConfig.Awakening.AzulScene
CenaBansho.Time = GameConfig.Banshoman.Scene
CenaBansho.Swap = GameConfig.Banshoman.Swap
CenaBansho.Speak, CenaBansho.SpeakTime = 3.95, 2.3 -- segundo em que ele começa a falar, e quanto tempo a boca fica no rosto
CenaBansho.Line = { { 0.1, 0.62 }, { 0.8, 1.7 } } -- sem voz, as sílabas caem nestes trechos
CenaBansho.Lift = 3 -- studs que ele flutua (o mesmo da pose BanshoCena)
CenaBansho.Land = 8.1
type Lens = { shake: (number, number) -> (), flash: (Color3, number) -> () }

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
-- SHINRA BANSHOMAN
--------------------------------------------------------------------------------
function CenaBansho.play(who: Player, char: Model, mine: Lens?)
	local root, base, at = setup(who, char)
	if not root then
		return
	end
	local ground = K.floor(base.Position)
	local hear = if mine then nil else base.Position
	local middle = base.Position + V(0, CenaBansho.Lift, 0)
	local talk: any, voice: Sound? = nil, nil
	char:SetAttribute("EmCena", true)
	task.spawn(function() -- caiu no meio ou acabou: nada da cena fica para trás
		local born = os.clock()
		while os.clock() - born < CenaBansho.Time and char.Parent and who.Character == char and who:GetAttribute("Awakened") == true do
			task.wait(0.1)
		end
		if talk then
			talk.stop()
		end
		if voice and os.clock() - born < CenaBansho.Time then
			voice:Destroy()
		end
		if char.Parent then
			char:SetAttribute("EmCena", nil)
		end
	end)
	task.spawn(RostoBansho.preload)
	pose(char, "BanshoCena", 9)

	-- as chamas azuis correm para dentro e se apagam
	Audio.play("RegentePortal", 0.9, 0.5, hear)
	VfxRastro.flames(BLUE, { n = K.many(12), size = 3.6, tall = 1.5, life = 1.35, at = function(i, t)
		local a = i / 12 * TAU + t * 5
		return CF(ground + K.polar(a, 6 * (1 - t * 0.7))) * ANG(0, -a, 0) * ANG(math.rad(-24), 0, 0)
	end, scale = function(t) return (1 - t) ^ 0.7 end })
	-- a luz nasce do chão: anel e hastes finas de luz que sobem em volta dele
	at(1.4, function()
		Audio.play("Energia", 0.9, 0.7, hear)
		kit.groundRing(ground + V(0, 0.3, 0), SUNRISE, 12, 1.1, 1.6)
		kit.cracks(ground, 11, SUNRISE, 11, 6)
		local n = K.many(26)
		K.swarm({ n = n, mesh = "Lanca", life = 2.4, size = function(i) return V(0.28 + i % 3 * 0.12, 0.28 + i % 3 * 0.12, 9 + i % 4 * 4) end, color = function(i) return if i % 3 == 0 then STAR.hot else SUNRISE end, fade = 0.7, at = function(i, t)
			local late = (i * 0.618) % 1 * 0.3
			local up = math.max(0, t - late)
			return K.aim(ground + K.polar(i * 2.399, 6 + (i * 0.37) % 1 * 7, -9 + 34 * up), UP)
		end })
		K.swarm({ n = K.many(10), mesh = "Rocha", life = 2.3, size = function(i) return 0.24 + i % 3 * 0.16 end, color = kit.soil(ground).color, matte = true, fade = 0.8, at = function(i, t)
			return CF(ground + base:VectorToWorldSpace(K.polar(math.rad(10 + i * 16), 4 + i % 4 * 1.6, t * (3 + i % 3 * 2)))) * ANG(t * 3 + i, i, t * 2)
		end })
	end)
	at(2.35, function()
		local clear = silhouette(char, SUNRISE, 2.5)
		backlight(middle - base.LookVector * 5, SUNRISE, 24, 0.62) -- some no corte para a câmera de trás
		task.delay(CenaBansho.Swap - 2.35, clear, 0.4)
	end)
	at(2.6, function() -- as fitas
		Audio.play("Vento", 1, 0.7, hear)
		Audio.play("Lamina", 0.7, 0.6, hear)
		FitasBansho.on(char, true)
		Formas.spikes(middle + V(0, 1, 0) - base.LookVector * 0.8, STAR.deep, 9, 1, 11, 0.4, 0.35)
		if mine then
			mine.shake(0.8, 0.3)
		end
	end)
	at(CenaBansho.Swap - 0.04, function() -- o Lutas veste a roupa da loja no mesmo instante, atrás do estouro
		Audio.play("Blast", 0.9, 1.3, hear)
		Formas.starburst(middle, 3.4, STAR.c, 0.3)
		K.swarm({ n = K.many(16), mesh = "Petala", life = 1.5, size = 0.9, matte = true, color = function(i) return if i % 3 == 0 then WHITE elseif i % 3 == 1 then Color3.fromRGB(255, 170, 196) else STAR.deep end, at = function(i, t)
			local q = K.out(t)
			return CF(middle + K.polar(i * 2.399 + q * 2, 2 + 9 * q, (i % 5 - 2) * 1.6 * q - 3 * t * t)) * ANG(q * 8 + i, i, q * 5)
		end })
		if mine then
			mine.flash(WHITE, 0.3)
			mine.shake(1, 0.35)
		end
	end)
	at(CenaBansho.Speak, function() -- fala: com a voz do dono do jogo a boca segue o som dela
		voice = Audio.voice("ShinraBanshoVoz", char:FindFirstChild("Head"), mine ~= nil)
		talk = RostoBansho.speak(char, CenaBansho.SpeakTime, CenaBansho.Line, voice)
	end)
	for k = 0, 2 do -- enquanto a câmera sobe, brasas claras passam por ele
		at(6.2 + k * 0.45, function()
			kit.embers(ground + V(0, 1, 0), if k % 2 == 0 then STAR.hot else SUNRISE, 9, 5, 9)
		end)
	end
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
		if mine then
			mine.shake(1.8, 0.6)
		end
	end)
end

function CenaBansho.shots(body: CFrame, char: Model?): { any }
	local h = CenaBansho.Lift
	local function shot(time: number, eye: Vector3, look: Vector3, fov: number, roll: number, cut: boolean?): any
		return { At = time, Eye = body * eye, Look = body * look, Fov = fov, Roll = roll, Cut = cut }
	end
	local head = char and char:FindFirstChild("Head")
	local function face(from: Vector3, to: Vector3, fov: number, roll: number): (number) -> (Vector3, Vector3, number?, number?)
		return function(u: number) -- o rosto se mexe com a pose: a câmera acompanha a cabeça de verdade
			local spot = if head and head:IsA("BasePart") then K.limb(head).Position else body * V(0, h + 1.5, 0)
			return spot + body:VectorToWorldSpace(from:Lerp(to, u)), spot - V(0, 0.12, 0), fov, roll
		end
	end
	local function close(time: number, from: Vector3, to: Vector3, fov: number, roll: number): any
		return { At = time, Eye = body * (V(0, h + 1.5, 0) + from), Look = body * V(0, h + 1.5, 0), Fov = fov, Roll = roll, Cut = true, Move = face(from, to, fov, roll) }
	end
	return {
		shot(0, V(4.6, -1.2, -9), V(0, 0.4, 0), 52, 3, true), shot(1.38, V(2.6, -0.6, -6.6), V(0, 1, 0), 46, 1), -- as chamas se apagam
		shot(1.4, V(-8, 9, -11), V(0, 0.6, 0), 60, -5, true), shot(2.33, V(-6, 6, -12), V(0, h, 0), 56, -2), -- a luz no chão, de cima
		shot(2.35, V(0.6, 0.4, -13), V(0, h + 0.4, 0), 50, 0, true), shot(2.95, V(0.2, 0.8, -11.6), V(0, h + 0.6, 0), 48, 0), -- vulto contra o clarão
		shot(2.97, V(6.4, h + 2.4, 8.4), V(0, h - 0.2, 0.6), 58, 6, true), shot(3.68, V(8, h + 2, 5), V(0, h, 0.6), 54, 3), -- as fitas, por trás
		close(3.7, V(-1.5, -0.35, -4.4), V(-1.1, -0.3, -3.7), 40, -3), close(5, V(0.9, 0.05, -3.2), V(0.6, 0.02, -2.8), 36, 2), -- o rosto falando
		shot(6.2, V(-3.4, h - 2.6, -4.6), V(0, h - 2.2, 0), 46, -3, true), shot(7.55, V(-3, h + 2.2, -5.2), V(0, h + 1.3, 0), 48, 2), -- sobe pelo corpo
		shot(7.6, V(12, 2.4, -20), V(0, h, 0), 58, 3, true), shot(8.05, V(12, 2.2, -20.4), V(0, 1.4, 0), 58, 2), shot(9.3, V(9, 3, -17), V(0, 1, 0), 60, 0), -- de longe
	}
end

return CenaBansho
