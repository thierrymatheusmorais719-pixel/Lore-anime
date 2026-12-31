--!strict
-- VfxEstouroRubro (ModuleScript) — ReplicatedStorage > Modules > VfxEstouroRubro
-- A explosão da Bijudama das QUATRO CAUDAS (a do Modo Chakra, dourada, continua no VfxBijudama). Aqui tudo é vermelho e bruto: a esfera de chakra ferve cheia de pontas, os anéis brancos
-- atravessam o ar, e o chão inteiro se parte em blocos que se erguem do meio para fora, ficam de pé e depois afundam. As chamas são as do pacote do dono (VfxGolpes).
-- Um laço só move a esfera e os blocos. Só desenho, no CLIENTE: o dano é o do servidor, o mesmo de sempre.

local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local K = require(script.Parent:WaitForChild("LutaKit"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))
local VfxBijudama = require(script.Parent:WaitForChild("VfxBijudama"))
local kit, Formas, V, CF, ANG, TAU = K.kit, K.Formas, K.V, K.CF, K.ANG, K.TAU
local rgb = Color3.fromRGB
local RED, HOT, HEART, GORE, WHITE = rgb(226, 26, 16), rgb(255, 92, 30), rgb(255, 104, 36), rgb(74, 2, 8), Color3.new(1, 1, 1)
local UP = Vector3.yAxis

local VfxEstouroRubro = {}
VfxEstouroRubro.Last = 7 -- segundos até o último bloco voltar para o chão
VfxEstouroRubro.Ball = 2.5 -- quanto a esfera ferve antes de se desfazer
VfxEstouroRubro.Name = "BlocoRubro"

local function ramp(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function soft(t: number): number
	return t * t * (3 - 2 * t)
end

-- a tela de quem está perto: um estalo claro, o mundo fica laranja e volta
local function tint(ground: Vector3, radius: number)
	local cam = workspace.CurrentCamera
	local d = if cam then (cam.CFrame.Position - ground).Magnitude else 0
	local power = (1 - d / (900 + radius * 6)) * (if GuiService.ReducedMotionEnabled or Graphics.Current.Effects < 0.6 then 0.4 else 1)
	if power <= 0 then
		return
	end
	local old = Lighting:FindFirstChild("ClaraoRubro")
	if old then
		old:Destroy()
	end
	local g = Instance.new("ColorCorrectionEffect")
	g.Name = "ClaraoRubro"
	g.Parent = Lighting
	task.spawn(function()
		Formas.animate(1.5, function(t)
			local snap = if t < 0.03 then t / 0.03 else (1 - ramp(t, 0.05, 0.3)) ^ 2
			local dye = math.min(1, t / 0.05) * (1 - ramp(t, 0.25, 1)) ^ 1.6
			g.Brightness, g.Contrast = (0.3 * snap - 0.03 * dye) * power, 0.16 * dye * power
			g.TintColor = WHITE:Lerp(rgb(255, 146, 96), dye * power * 0.85)
		end)
		g:Destroy()
	end)
end

-- O CHÃO EM BLOCOS: cada um sobe quando a onda chega nele, inclinado para fora, espera e afunda
type Block = { part: BasePart, up: CFrame, down: CFrame, born: number, gone: number, rest: boolean }
local function blocks(ground: Vector3, radius: number, time: number): (now: number) -> ()
	local soil = kit.soil(ground)
	local list: { Block } = {}
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local home = Instance.new("Folder")
	home.Name = "BlocosRubros"
	for ring = 1, 4 do
		local far = radius * (0.34 + 0.42 * ring)
		local n = K.many(6 + ring * 5)
		for i = 1, n do
			local a = (i + K.rand(-0.35, 0.35)) / n * TAU + ring
			local r = far * K.rand(0.88, 1.12)
			local size = radius * K.rand(0.17, 0.34) * (1.1 - 0.11 * ring)
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = VfxEstouroRubro.Name, true, false, false, false, ring <= 2
			p.Material = Enum.Material.Slate
			p.Color = soil.color:Lerp(if i % 4 == 0 then WHITE else K.BLACK, K.rand(0.06, 0.3))
			p.Size = V(size * K.rand(0.8, 1.5), size * K.rand(0.7, 1.2), size * K.rand(0.8, 1.4))
			local spot = Formas.land(ground + K.polar(a, r), 60)
			local up = CF(spot) * ANG(0, -a, 0) * ANG(0, 0, -K.rand(0.3, 1.05)) * ANG(K.rand(-0.3, 0.3), K.rand(-0.6, 0.6), 0) * CF(0, size * K.rand(0.05, 0.3), 0)
			local down = up - UP * size * 1.9
			p.CFrame = down
			p.Parent = home
			local born = 0.1 + r / (radius * 5)
			table.insert(list, { part = p, up = up, down = down, born = born, gone = time - 1 - 0.7 * math.random() - 0.2 * (4 - ring), rest = false })
		end
	end
	home.Parent = kit.folder()
	task.delay(time + 0.5, home.Destroy, home)
	return function(now)
		table.clear(parts)
		table.clear(frames)
		for _, b in ipairs(list) do
			local rise, sink = ramp(now, b.born, b.born + 0.24), ramp(now, b.gone, b.gone + 0.9)
			local still = rise == 1 and sink == 0
			if rise > 0 and not (still and b.rest) then -- parado não custa nada
				b.rest = still
				local hop = math.sin(rise * math.pi) * 0.35 * b.part.Size.Y -- passa do ponto e assenta
				table.insert(parts, b.part)
				table.insert(frames, b.down:Lerp(b.up, K.out(rise) * (1 - sink * sink)) + UP * hop)
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- O CASULO da transformação (CenaQuatroCaudas): miolo claro, casca vermelha e pontas que nascem e somem na casca, como tinta estourando
type Tongue = { piece: K.Piece, dir: CFrame, speed: number, seed: number, wide: number }
function VfxEstouroRubro.ball(center: Vector3, radius: number, time: number, core: Color3, skin: Color3, tip: Color3, rest: number?): (now: number) -> ()
	local heart = K.piece("Esfera", CF(center), Vector3.one * 0.05, core, time + (rest or 0.3))
	local shell = K.piece("Esfera", CF(center), Vector3.one * 0.05, skin, time + (rest or 0.3), false, 0.35)
	local tongues: { Tongue } = {}
	local n = K.many(30)
	for i = 1, n do
		local y = 1 - (i - 0.5) / n * 1.55 -- metade de baixo quase toda enterrada: poucas pontas lá
		local flat, a = math.sqrt(math.max(0, 1 - y * y)), i * 2.39996
		local dir = V(math.cos(a) * flat, y, math.sin(a) * flat)
		table.insert(tongues, { piece = K.piece("Espinho", CF(center), Vector3.one * 0.05, if i % 3 == 0 then tip elseif i % 7 == 0 then GORE else skin, time + (rest or 0.3)), dir = K.aim(Vector3.zero, dir), speed = K.rand(1.6, 3), seed = K.rand(0, 6), wide = K.rand(0.75, 1.3) })
	end
	return function(now)
		if now > time then
			return
		end
		local open, close = K.rise(ramp(now, 0, 0.34)), if rest then 0 else soft(ramp(now, time - 0.45, time)) -- com `rest` ela fica inteira até o fim e some em `rest` segundos
		local breath = 1 + 0.035 * math.sin(now * 23) + 0.05 * math.sin(now * 9)
		local r = radius * 0.92 * open * breath * (1 - close) + 0.02
		heart.move(CF(center), Vector3.one * r * 1.72)
		shell.move(CF(center) * ANG(now, now * 1.4, 0), Vector3.one * r * 2)
		for _, g in ipairs(tongues) do
			local life = (now * g.speed + g.seed) % 1
			local long = radius * (0.25 + 0.85 * math.sin(life * math.pi) ^ 0.7) * open * (1 - close) * g.wide
			local fat = radius * 0.3 * g.wide * (1 - life) ^ 0.5 * open * (1 - close)
			g.piece.move(CF(center) * g.dir * CF(0, 0, -(r * 0.86 + long * 0.45)), V(fat, fat, long) + Vector3.one * 0.02)
		end
	end
end

-- O CORPO DA EXPLOSÃO: fogo de verdade fervendo em volta de um miolo claro, com o contorno rasgado que troca de forma o tempo todo (imagens do pacote do dono, todas de fundo transparente).
-- As partículas nascem do meio e freiam na beirada: o corpo é redondo e vivo de qualquer lado que se olhe
local FIRE, SPLASH, RAGGED = "rbxassetid://400367266", "rbxassetid://7495617513", "rbxassetid://3071903961"
local ALL, FREE = Vector2.new(180, 180), NumberRange.new(0, 360)
local function blaze(center: Vector3, radius: number, time: number)
	local at = kit.at(kit.anchor(CF(center), time + 1.4))
	local few = math.clamp(Graphics.Current.Effects, 0.35, 1)
	local list = {
		-- as pontas de trás: vermelho-sangue, grandes, e as da frente, laranja
		kit.emitter(at, SPLASH, RED, { Rate = 13 * few, Lifetime = NumberRange.new(0.2, 0.34), Speed = NumberRange.new(0), Rotation = FREE, RotSpeed = NumberRange.new(-50, 50), Size = kit.seq(0, radius * 2.3, 0.3, radius * 3.2, 1, radius * 3.7), Transparency = kit.seq(0, 0.1, 0.6, 0.15, 1, 1), LightEmission = 0.25, Brightness = 1.6, ZOffset = -radius * 0.3 }),
		kit.emitter(at, RAGGED, HOT, { Rate = 9 * few, Lifetime = NumberRange.new(0.22, 0.36), Speed = NumberRange.new(0), Rotation = FREE, RotSpeed = NumberRange.new(-70, 70), Size = kit.seq(0, radius * 2.1, 1, radius * 3), Transparency = kit.seq(0, 0.1, 0.6, 0.2, 1, 1), LightEmission = 0.4, Brightness = 2, ZOffset = radius * 0.1 }),
		-- o fogo: laranja vivo no meio, vermelho-escuro quando chega na beirada
		kit.emitter(at, FIRE, RED, { Rate = 120 * few, Lifetime = NumberRange.new(0.5, 0.85), Speed = NumberRange.new(radius * 0.9, radius * 2.5), Drag = 3.2, SpreadAngle = ALL, Rotation = FREE, RotSpeed = NumberRange.new(-60, 60),
			Size = kit.seq(0, radius * 0.8, 0.4, radius * 1.4, 1, radius * 1.6), Transparency = kit.seq(0, 0.05, 0.6, 0.1, 1, 1), LightEmission = 0.3, Brightness = 2, ZOffset = radius * 0.45 }),
	}
	list[3].Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 176, 96)), ColorSequenceKeypoint.new(0.35, rgb(255, 104, 44)), ColorSequenceKeypoint.new(1, rgb(150, 10, 8)) })
	list[3]:Emit(math.floor(40 * few))
	task.delay(time - 0.25, function()
		for _, e in ipairs(list) do
			e.Enabled = false
		end
	end)
end

-- s, goal, ground e radius como em VfxBijudama.boom
function VfxEstouroRubro.boom(s: K.Scene, _goal: Vector3, ground: Vector3, radius: number)
	local big = VfxBijudama.charge(s.ability)
	radius *= 1.05 + 0.2 * big
	local cam = workspace.CurrentCamera
	local heard = if cam then 1 - (cam.CFrame.Position - ground).Magnitude / 1400 else 1
	if heard > 0 then
		Audio.play("BijudamaExplode", heard, 1.12)
		Audio.play("FeraPedra", 0.9 * heard, 0.8)
		Audio.duck()
	end
	tint(ground, radius)
	VfxBijudama.quake(ground, 900, 2 + big, 3)
	local last, soil, middle = VfxEstouroRubro.Last, kit.soil(ground).color, ground + UP * radius * 0.42
	-- 1. o estalo: as pontas de tinta e os anéis brancos
	kit.flash(middle, WHITE, radius * 0.5)
	Formas.spikes(middle, RED, 16, radius * 0.5, radius * 2.7, radius * 0.24, 0.5)
	Formas.spikes(middle, Color3.new(0.04, 0, 0.01), 9, radius * 0.5, radius * 2.2, radius * 0.2, 0.36)
	local eye = if cam then cam.CFrame.Position else ground + V(0, 10, 40)
	local face = CF(middle) * CFrame.lookAt(Vector3.zero, (eye - middle).Unit).Rotation * ANG(math.pi / 2, 0, 0) -- de frente para quem olha
	kit.ring(face, WHITE, radius * 0.6, radius * 1.9, 0.75, radius * 0.07)
	task.delay(0.3, kit.ring, face, WHITE, radius * 0.7, radius * 2.6, 0.8, radius * 0.045)
	VfxGolpes.hit("FogoGrande", CF(middle), radius * 3.4, HOT)
	VfxGolpes.ride("Hiken", function(t) return CF(middle + UP * radius * 0.3 * t) * ANG(math.pi / 2, 0, 0) end, radius * 2.6, VfxEstouroRubro.Ball * 0.7, RED)
	-- 2. o chão: rachas, poeira que corre e os blocos
	Formas.crater(ground, radius * 0.6, RED, last)
	kit.cracks(ground, radius * 1.7, RED, 16, last - 1)
	VfxBijudama.wave(ground, radius * 0.8, radius * (3 + big), soil, 3)
	kit.debris(ground, radius * 0.5, 22, 80, 2.2)
	kit.embers(middle, HOT, 50, 70, -6)
	kit.light(kit.anchor(CF(middle), VfxEstouroRubro.Ball + 0.4), RED, 60, VfxEstouroRubro.Ball)
	blaze(middle, radius, VfxEstouroRubro.Ball)
	local heart, earth = K.piece("Esfera", CF(middle), Vector3.one * 0.05, HEART, VfxEstouroRubro.Ball + 0.1), blocks(ground, radius, last)
	task.spawn(Formas.animate, last, function(t)
		local now = t * last
		if now < VfxEstouroRubro.Ball then
			heart.move(CF(middle), Vector3.one * (radius * 0.95 * K.rise(ramp(now, 0, 0.3)) * (1 + 0.05 * math.sin(now * 21)) * (1 - soft(ramp(now, VfxEstouroRubro.Ball - 0.6, VfxEstouroRubro.Ball - 0.1))) + 0.02))
		end
		earth(now)
	end)
	-- 3. a esfera se desfaz: o último sopro
	task.wait(VfxEstouroRubro.Ball)
	kit.ring(face, WHITE, radius * 0.4, radius * 1.7, 0.6, radius * 0.05)
	Formas.spikes(middle, HOT, 10, radius * 0.2, radius * 1.6, radius * 0.14, 0.4)
	kit.embers(middle, RED, 40, 50, 6)
	kit.dust(ground, radius, soil)
end

-- a saída da boca: um jorro laranja para a frente, só desta forma; a esfera e o voo são os de sempre
function VfxEstouroRubro.fly(s: K.Scene, along: (t: number) -> CFrame, time: number)
	local mouth = s.model and VfxBijudama.Snouts[s.model]
	if mouth then
		local from = mouth.mouth()
		local way = K.aim(from, s.dir)
		VfxGolpes.hit("AcertoFogo", way, 13, HOT)
		Formas.spikes(from, HOT, 10, 1, 9, 0.8, 0.3)
		kit.ring(way * ANG(math.pi / 2, 0, 0), WHITE, 1, 7, 0.4, 0.4)
		local ground = K.floor(s.pos)
		kit.cracks(ground, 9, RED, 9, 1.8)
		kit.debris(ground, 3, 8, 34, 1)
	end
	VfxBijudama.fly(s, along, time)
end

return VfxEstouroRubro
