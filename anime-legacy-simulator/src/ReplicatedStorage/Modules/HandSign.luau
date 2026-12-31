--!strict
-- HandSign (ModuleScript) — ReplicatedStorage > Modules > HandSign
-- Mãos com DEDOS para os sinais. A mão do avatar R15 é um bloco só: durante o sinal ela some (só nesta tela) e entram uma palma e
-- cinco dedos quadrados, no jeito do avatar, cada um com três pedaços e juntas que dobram de verdade. Tudo na cor da pele do
-- jogador. No R15 as duas saem do punho direito, que na pose encosta no esquerdo; no R6 cada mão nasce do SEU braço (`follow`). Cada sinal é uma tabela de ângulos (SHAPES): trocar de sinal é dobrar os dedos de um para o outro.
-- A pose dos braços é o HeroPose.sign / HeroPose.seals.

local RunService = game:GetService("RunService")
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local kit = Vfx.kit

local HandSign = {}
export type Kind = "Cruzados" | "Selo" | "Cobra" | "Carneiro" | "Palmas" | "Cavalo" | "Passaro"

local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
-- Eixos da mão direita: dedos para +Y, palma para -X, polegar do lado +Z. No avatar os dedos apontam para -Y
local TURN = ANG(math.pi, 0, 0)
local BIG = 1.12 -- um pouco maior que a mão original: os dedos precisam aparecer

-- medidas para uma mão de 1 stud
local PALM = V(0.36, 0.64, 0.86) -- grossura, altura, largura
local THICK, PITCH = 0.19, 0.213
local BONES = { { 0.33, 0.25, 0.2 }, { 0.35, 0.28, 0.21 }, { 0.33, 0.25, 0.2 }, { 0.27, 0.2, 0.17 }, { 0.3, 0.27, 0.2 } } -- indicador, médio, anelar, mínimo, polegar

-- Um sinal: os quatro dedos = { dobra 1, dobra 2, dobra 3, abertura para os lados }; Thumb = { para fora, para dentro da palma, junta 2, junta 3 }
-- Hold = onde fica a palma direita (X = distância do meio, Y = altura, Z = passo para o lado, em graus: Lean = inclinação para dentro)
-- Left = dedos da mão esquerda quando são diferentes: nos sinais entrelaçados eles passam POR CIMA dos da direita
type Shape = { Fingers: { { number } }, Left: { { number } }?, Thumb: { number }, Hold: { number } }
local FOLD, OVER, FIST = { 84, 4, 78, 0 }, { 48, 40, 80, 0 }, { 84, 92, 62, 0 }
local SHAPES: { [string]: Shape } = {
	Aberta = { Fingers = { { 6, 8, 6, 7 }, { 3, 6, 5, 2 }, { 5, 8, 6, -3 }, { 9, 10, 8, -9 } }, Thumb = { 46, 8, 14, 14 }, Hold = { 0.42, 0, 0, 0 } },
	-- dedos entrelaçados, as duas mãos fechadas uma na outra
	Cobra = { Fingers = { FOLD, FOLD, FOLD, FOLD }, Left = { OVER, OVER, OVER, OVER }, Thumb = { 16, 12, 20, 24 }, Hold = { 0.19, 0, 0.053, 0 } },
	-- indicador e médio em pé, o resto entrelaçado
	Carneiro = { Fingers = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, FOLD, FOLD }, Left = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, OVER, OVER }, Thumb = { 12, 6, 8, 10 }, Hold = { 0.19, 0, 0.053, 0 } },
	-- o mesmo, com as mãos um pouco abertas embaixo: os dedos em pé formam uma ponta
	Selo = { Fingers = { { 5, 2, 0, 0 }, { 5, 2, 0, 0 }, FOLD, FOLD }, Left = { { 5, 2, 0, 0 }, { 5, 2, 0, 0 }, OVER, OVER }, Thumb = { 14, 12, 10, 12 }, Hold = { 0.33, 0, 0.053, 3 } },
	-- só os indicadores em pé, encostados na ponta; o resto em punho
	Cavalo = { Fingers = { { 16, 4, 2, 0 }, FIST, FIST, FIST }, Thumb = { 8, 34, 26, 20 }, Hold = { 0.46, 0, 0, 2 } },
	-- mãos afastadas: indicadores e médios se tocam no alto, em triângulo
	Passaro = { Fingers = { { 14, 6, 4, 2 }, { 12, 6, 4, 0 }, { 58, 62, 30, 0 }, { 62, 66, 34, 0 } }, Thumb = { 40, 30, 4, 6 }, Hold = { 0.62, 0, 0, 8 } },
	-- palmas juntas
	Palmas = { Fingers = { { 0, 0, 0, 1 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, -1 } }, Thumb = { 16, 0, 6, 6 }, Hold = { 0.181, 0, 0, 0 } },
	-- uma mão só: médio cruzado por trás do indicador, anelar e mínimo presos pelo polegar
	Cruzados = { Fingers = { { 2, 6, 4, -9 }, { 13, 4, 2, 15 }, { 82, 88, 50, 0 }, { 82, 88, 50, 0 } }, Thumb = { 4, 58, 26, 18 }, Hold = { 0, 0, 0, 0 } },
}
HandSign.Shapes = SHAPES

local function blend(a: Shape, b: Shape, k: number): Shape
	local function row(p: { number }, q: { number }): { number }
		local out = table.create(4)
		for i = 1, 4 do
			out[i] = p[i] + (q[i] - p[i]) * k
		end
		return out
	end
	local fingers, left = {}, {}
	for i = 1, 4 do
		fingers[i] = row(a.Fingers[i], b.Fingers[i])
		left[i] = row((a.Left or a.Fingers)[i], (b.Left or b.Fingers)[i])
	end
	return { Fingers = fingers, Left = left, Thumb = row(a.Thumb, b.Thumb), Hold = row(a.Hold, b.Hold) }
end

-- posição de cada peça da mão (a esquerda ainda sem espelhar): 1 = palma, depois três por dedo. `s` = escala
local function layout(shape: Shape, s: number, left: boolean): { CFrame }
	local h = shape.Hold
	local palm = CF(V(h[1], h[2], h[3]) * s) * ANG(0, 0, rad(h[4]))
	local fingers = if left then shape.Left or shape.Fingers else shape.Fingers
	local out = { palm * CF(0, PALM.Y / 2 * s, 0) }
	for f = 1, 5 do
		local bends = if f == 5 then shape.Thumb else fingers[f]
		local at: CFrame
		if f == 5 then -- polegar: sai do lado da palma e arqueia
			at = palm * CF(V(-0.06, 0.2, PALM.Z / 2 - 0.06) * s) * ANG(rad(bends[1]), 0, 0) * ANG(0, 0, rad(bends[2]))
		else
			at = palm * CF(V(THICK / 2 - PALM.X / 2, PALM.Y - 0.03, (2.5 - f) * PITCH) * s) * ANG(rad(bends[4]), 0, 0) * ANG(0, 0, rad(bends[1]))
		end
		for b = 1, 3 do
			local long = BONES[f][b] * s
			table.insert(out, at * CF(0, long / 2 - THICK * 0.14 * s, 0))
			at *= CF(0, long, 0)
			if b < 3 then
				local turn = rad(if f == 5 then bends[b + 2] else bends[b + 1])
				at *= if f == 5 then ANG(-turn, 0, turn * 0.35) else ANG(0, 0, turn)
			end
		end
	end
	return out
end

-- a mesma posição do outro lado (mão esquerda)
local function mirror(cf: CFrame): CFrame
	local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	return CF(-x, y, z, a, -b, -c, -d, e, f, -g, h, i)
end

type Hand = { weld: Weld, left: boolean, base: CFrame, spot: CFrame, tip: BasePart } -- a palma; os dedos se prendem nela
-- Arms = só no R6: a junta e o tamanho de cada braço
type Arms = { right: Motor6D, left: Motor6D, size: Vector3 }
type Rig = { palm: BasePart, hands: { Hand }, welds: { { weld: Weld, index: number, left: boolean } }, scale: number, shape: Shape, arms: Arms?, parts: { BasePart } }

local function pose(rig: Rig, shape: Shape)
	rig.shape = shape
	local spots, other = layout(shape, rig.scale, false), layout(shape, rig.scale, true)
	for _, h in ipairs(rig.hands) do
		h.spot = if h.left then mirror(other[1]) else spots[1]
		h.weld.C0 = h.base * h.spot
	end
	for _, w in ipairs(rig.welds) do -- os dedos ficam em volta da própria palma
		w.weld.C0 = if w.left then mirror(spots[1]:Inverse() * other[w.index]) else spots[1]:Inverse() * spots[w.index]
	end
end

local function armsOf(model: Model): Arms?
	local torso, right, left = model:FindFirstChild("Torso"), model:FindFirstChild("Right Arm"), model:FindFirstChild("Left Arm")
	if not torso or not right or not left or not right:IsA("BasePart") or not model:FindFirstChild("LeftHand") then
		return nil
	end
	local found: { [Instance]: Motor6D } = {}
	for _, m in ipairs(torso:GetChildren()) do
		if m:IsA("Motor6D") and m.Part1 then
			found[m.Part1] = m
		end
	end
	return if found[right] and found[left] then { right = found[right], left = found[left], size = right.Size } else nil
end
local function inTorso(m: Motor6D): CFrame
	return m.C0 * m.Transform * m.C1:Inverse()
end
-- R6: com os braços juntos na frente do peito as mãos se fecham no meio, cada uma saindo do seu braço; se os braços se afastam, cada mão vai com o dela.
-- As contas são no espaço do tronco. Só duas soldas mudam por quadro
local function follow(rig: Rig)
	local arms = rig.arms
	if not arms or #rig.hands < 2 then
		return
	end
	local r, l, tip = inTorso(arms.right), inTorso(arms.left), V(0, -arms.size.Y / 2, 0)
	local er, el = r * tip, l * tip
	local apart = math.clamp(((er - el).Magnitude / arms.size.X - 1.45) / 0.8, 0, 1)
	local out = -(r.UpVector + l.UpVector) -- para onde os dois braços apontam juntos
	local ahead = V(0, math.max(0, out.Y), out.Z)
	ahead = if ahead.Magnitude > 0.1 then ahead.Unit else V(0, 0, -1)
	local up = (V(0, 1, 0) + ahead * 0.4).Unit -- os dedos sobem um pouco inclinados para a frente
	local clasp = CFrame.fromMatrix((er + el) / 2 + ahead * 0.34 * arms.size.X + V(0, 0.2 * arms.size.X, 0), V(1, 0, 0), up)
	for _, h in ipairs(rig.hands) do
		local arm, own = if h.left then l else r, if h.left then el else er
		local weld = h.tip:FindFirstChildOfClass("Weld")
		local grip = if weld then arm * weld.C0 else arm * CF(tip)
		h.base = grip:Inverse() * clasp:Lerp(CF(own) * arm.Rotation * TURN, apart)
		h.weld.C0 = h.base * h.spot
	end
end

local function build(model: Model, right: BasePart, both: boolean): Rig?
	local pieces = SeaMesh.pieces("Dedos")
	if not pieces.Palma or not pieces.Falange or not model.Parent then
		return nil
	end
	local s = math.clamp(right.Size.X, 0.6, 3) * BIG
	local arms = if both then armsOf(model) else nil
	local rig: any = { welds = {}, hands = {}, parts = {}, scale = s, shape = SHAPES.Aberta, arms = arms }
	for side = 1, if both then 2 else 1 do
		local home: Instance = model
		local tip: BasePart = if side == 2 and arms then model:FindFirstChild("LeftHand") :: any else right
		for i = 1, 16 do
			local palm = i == 1
			local p = SeaMesh.clone(if palm then pieces.Palma else pieces.Falange, s, home)
			if palm then
				p.Name = if side == 1 then "SignHand" else "SignHandLeft"
				p.Size = PALM * s
				home = p -- os dedos ficam dentro da palma: some a palma, some tudo
				rig.palm = rig.palm or p
			else
				local f, b = (i - 2) // 3 + 1, (i - 2) % 3 + 1
				local wide = THICK * (if f == 5 then 1.12 elseif f == 4 then 0.92 else 1) * s
				p.Name = "SignFinger"
				p.Size = V(wide, (BONES[f][b] + THICK * 0.28) * s, wide * 1.04)
			end
			p.Color = (if arms then (if side == 2 then arms.left else arms.right).Part1 :: BasePart else right).Color
			p.Anchored, p.Massless = false, true
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = if palm then tip else home :: any, p
			weld.Parent = p
			table.insert(rig.parts, p)
			if palm then
				table.insert(rig.hands, { weld = weld, left = side == 2, base = CF(0, right.Size.Y * 0.5, 0) * TURN, spot = CF(), tip = tip })
			else
				table.insert(rig.welds, { weld = weld, index = i, left = side == 2 })
			end
		end
	end
	return rig
end

-- monta as malhas antes da primeira vez (demora alguns quadros)
function HandSign.preload()
	SeaMesh.pieces("Dedos")
end

local function glide(k: number): number -- rápido no começo, assenta no fim
	k = math.clamp(k, 0, 1)
	return 1 - (1 - k) ^ 3
end

local function veil(parts: { any }, on: boolean)
	for _, p in ipairs(parts) do -- a câmera do Roblox pode mexer nisto: repete a cada quadro
		if p and p:IsA("BasePart") then
			p.LocalTransparencyModifier = if on then 1 else 0
		end
	end
end

-- Mostra o sinal por `time` segundos: a mão chega aberta e os dedos se fecham nele. Devolve a palma (ou nil se o avatar não for R15)
function HandSign.show(model: Model?, kind: Kind, time: number, color: Color3): BasePart?
	local right, left = model and model:FindFirstChild("RightHand"), model and model:FindFirstChild("LeftHand")
	if not model or not right or not right:IsA("BasePart") or not SHAPES[kind] then
		return nil
	end
	local both = kind ~= "Cruzados"
	local rig = build(model, right, both)
	if not rig then
		return nil
	end
	local open, goal = table.clone(SHAPES.Aberta), SHAPES[kind]
	if not both then
		open.Hold = goal.Hold
	end
	pose(rig, open)
	follow(rig)
	local hidden: { any } = if both then { right, left } else { right }
	-- a energia do poder ilumina os dedos por trás
	local lamp = kit.light(rig.palm :: any, color, 7, time, true)
	lamp.Brightness = 0
	kit.tween(lamp, time * 0.6, { Brightness = 2.6 })
	local t0, done = os.clock(), false
	local link: RBXScriptConnection
	link = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local over = t > time or not rig.palm.Parent or not right.Parent
		veil(hidden, not over)
		if over then
			link:Disconnect()
			for _, p in ipairs(rig.parts) do
				p:Destroy()
			end
			return
		end
		if not done then
			local k = (t - 0.12) / 0.3
			pose(rig, blend(open, goal, glide(k)))
			done = k >= 1
		end
		follow(rig)
	end)
	return rig.palm
end

local SWITCH = 0.085 -- segundos que os dedos levam de um sinal para o outro
-- Sequência rápida de sinais com as duas mãos (invocação do meteoro). `steps` = { segundo, sinal }; cada troca chama onSign(número)
function HandSign.sequence(model: Model?, steps: { { any } }, time: number, color: Color3, onSign: (n: number) -> ())
	local right, left = model and model:FindFirstChild("RightHand"), model and model:FindFirstChild("LeftHand")
	local rig: Rig? = nil
	if model and right and right:IsA("BasePart") then
		rig = build(model, right, true)
		if rig then
			pose(rig, SHAPES.Aberta)
			follow(rig)
		end
	end
	local t0, n = os.clock(), 0
	local from, moving = SHAPES.Aberta, false
	local link: RBXScriptConnection
	link = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local over = t > time or not model or not model.Parent
		-- os dedos começam a dobrar um pouco antes: o sinal fecha junto com o som
		while not over and steps[n + 1] and t >= steps[n + 1][1] do
			n += 1
			if right and right:IsA("BasePart") and right.Parent then
				local spot = right.CFrame * V(0, -right.Size.Y * 2.2, 0) -- estalo de luz e ar entre as palmas a cada troca
				kit.flash(spot, color, if n == #steps then 1.3 else 0.5)
				kit.sparks(spot, color, if n == #steps then 14 else 4, 9)
			end
			onSign(n)
		end
		if rig and not over then
			local nextStep = steps[n + 1]
			if nextStep and t >= nextStep[1] - SWITCH then
				if not moving then
					from, moving = rig.shape, true
				end
				local k = glide((t - nextStep[1] + SWITCH) / SWITCH)
				local mid = blend(from, SHAPES[nextStep[2]], k)
				mid.Hold[1] += 0.16 * math.sin(k * math.pi) -- as mãos se soltam no meio da troca
				pose(rig, mid)
			elseif moving or n > 0 and rig.shape ~= SHAPES[steps[n][2]] then
				moving = false
				pose(rig, SHAPES[steps[n][2]])
			end
			follow(rig)
		end
		veil({ right, left }, rig ~= nil and not over)
		if over then
			link:Disconnect()
			if rig then
				for _, p in ipairs(rig.parts) do
					p:Destroy()
				end
			end
		end
	end)
end

return HandSign
