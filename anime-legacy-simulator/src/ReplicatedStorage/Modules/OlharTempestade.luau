--!strict
-- OlharTempestade (ModuleScript) — ReplicatedStorage > Modules > OlharTempestade
-- O OLHAR DA TEMPESTADE (GameConfig.OlharTempestade), a habilidade que acende os olhos. Em ordem: olhos fechados, de perto; as mãos vão ao rosto e
-- uma fumaça preta e vermelha sobe; o corpo se torce de dor e a fumaça estoura em duas asas; de pé, os traços de dois olhos se desenham dos lados
-- da tela; eles abrem de uma vez, com a estrela de seis lâminas (desenho original deste jogo); por fim o rosto, com os olhos acesos e o sangue descendo.
-- Aqui ficam o que é pintado na tela (`scene`), o rosto (`mask`) e a pose do corpo (`pose`). Fumaça, sangue que pinga, som e câmera: OlharCena.
-- Tudo é pintado com EditableImage: nada para subir no Roblox. Sem imagens liberadas ficam só as cores na tela. Só no CLIENTE.

local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local OlharTempestade = {}
OlharTempestade.Hands = 0.8 -- segundo em que as mãos chegam ao rosto
OlharTempestade.Burst = 4.6 -- a fumaça estoura
OlharTempestade.Lines = 5.35 -- os traços aparecem
OlharTempestade.Open = 5.95 -- os olhos abrem
OlharTempestade.Fade = 6.95 -- somem, e a câmera vai para o rosto
OlharTempestade.Bleed = 6.5 -- o sangue começa a descer
OlharTempestade.Time = 8.4 -- a cena inteira

type Pose = { [string]: Vector3 }
local rgb, V = Color3.fromRGB, Vector3.new
local exp, sin, cos, abs, max, clamp, sqrt, rad = math.exp, math.sin, math.cos, math.abs, math.max, math.clamp, math.sqrt, math.rad
local INK = { 10, 6, 12 }

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

--------------------------------------------------------------------------------
-- O CORPO (graus de cada junta, como em BanditPose)
--------------------------------------------------------------------------------
local function stand(p: Pose, bend: number, wide: number)
	for side, s in pairs({ Right = 1, Left = -1 }) do
		p[side .. "Hip"], p[side .. "Knee"], p[side .. "Ankle"] = V(bend, 0, wide * s), V(-bend * 2, 0, 0), V(bend, 0, -wide * s)
	end
	p.Move = V(0, -1.7 * (1 - cos(rad(bend))), 0)
end
-- uma onda que sobe e desce em volta do segundo `at`
local function bump(t: number, at: number, wide: number): number
	return smooth(1 - abs(t - at) / wide)
end
function OlharTempestade.pose(t: number): Pose
	local O = OlharTempestade
	local hands = smooth((t - 0.45) / 0.35) * (1 - smooth((t - O.Burst + 0.06) / 0.12)) -- as mãos no rosto
	local fold = max(bump(t, 2.8, 0.75), smooth((t - 3.5) / 0.5) * (1 - smooth((t - O.Burst + 0.06) / 0.14))) -- dobra o corpo, com a cabeça baixa
	local lean = bump(t, 2.15, 0.7) - bump(t, 3.35, 0.6) -- torce para um lado e depois para o outro
	local burst = smooth((t - O.Burst + 0.04) / 0.12) * (1 - smooth((t - O.Burst - 0.4) / 0.45))
	local tired = smooth((t - O.Burst - 0.3) / 0.4) * (1 - smooth((t - O.Open + 0.12) / 0.16)) -- de pé, de cabeça baixa, até os olhos abrirem
	local shiver = sin(t * 47) * hands * (0.9 + fold)
	local breath = sin(t * 5.2) * hands * (1 - fold)
	local p: Pose = {}
	stand(p, 5 + 10 * hands + 24 * fold + 4 * burst, 6 + 7 * hands + 7 * burst)
	p.Root = V(0, 26 * lean, 7 * lean + breath * 2)
	p.Waist = V(-2 - 12 * hands - 38 * fold + 20 * burst - 7 * tired + shiver * 0.5, 22 * lean, 15 * lean + breath * 3)
	p.Neck = V(-3 - 10 * hands - 22 * fold + 20 * burst - 30 * tired + shiver, -10 * lean + sin(t * 9) * 5 * smooth(t / 0.3) * (1 - smooth((t - 0.45) / 0.3)), 12 * lean)
	for side, s in pairs({ Right = 1, Left = -1 }) do
		local lag = sin(t * 6.1 + s) * 5 * hands
		p[side .. "Shoulder"] = V(2 + 138 * hands + lag * 0.6 + 88 * burst + 3 * tired - 8 * lean * s, 0, s * (9 - 49 * hands + 74 * burst + 9 * tired))
		p[side .. "Elbow"] = V(8 + 4 * hands + 10 * burst + 6 * tired, 0, 0)
		p[side .. "Wrist"] = V(0, 0, 0)
	end
	return p
end

--------------------------------------------------------------------------------
-- PINTURA. Medidas de um olho: u = -1 no canto de dentro, 1 no de fora; v para cima
--------------------------------------------------------------------------------
type Paint = (x: number, y: number, px: number) -> (number, number, number, number) -- vermelho, verde, azul (0 a 255) e força (0 a 1)
local function upper(u: number): number
	return -0.17 + 0.2 * u + 0.64 * (1 - abs(u) ^ 2.7) * (1 + 0.16 * u)
end
local function lower(u: number): number
	return -0.17 + 0.2 * u - 0.37 * (1 - abs(u) ^ 2.4) * (1 + 0.1 * u)
end
-- traço de pincel: 1 dentro da linha de meia grossura `thick`
local function stroke(d: number, thick: number, px: number): number
	return clamp((thick - abs(d)) / px + 0.5, 0, 1)
end
local function wing(u: number, out: number, inner: number): number -- as pontas passam um pouco dos cantos e afinam
	return if u > 1 then max(0, 1 - (u - 1) / out) elseif u < -1 then max(0, 1 - (-1 - u) / inner) else 1
end
-- o olho aberto: branco limpo, traço fino que engrossa só no canto de fora, e duas dobras da grossura de um fio
local function open(u: number, v: number, px: number): (number, number, number, number)
	local c = clamp(u, -1, 1)
	local up, low = upper(c) + (u - c) * 0.45, lower(c) + (u - c) * 0.3
	local white = if abs(u) < 1 then clamp((up - v) / px, 0, 1) * clamp((v - low) / px, 0, 1) else 0
	local shade = 1 - 0.16 * clamp(1 - (up - v) / 0.12, 0, 1)
	local line = max(
		stroke(v - up, (0.024 + 0.026 * smooth((u + 0.2) / 1.2)) * wing(u, 0.12, 0.07), px),
		stroke(v - low, (0.017 + 0.012 * smooth((u + 0.5) / 1.4)) * wing(u, 0.04, 0.05), px),
		stroke(v - up - 0.12 - 0.05 * u, 0.008 * smooth((0.95 - abs(u - 0.1)) / 0.4), px) * 0.85,
		stroke(v - up - 0.2 - 0.09 * u, 0.006 * smooth((0.7 - abs(u - 0.25)) / 0.4), px) * 0.6
	)
	local alpha = max(white, line)
	local k = if alpha > 0 then line / alpha else 0
	return 255 * shade * (1 - k) + INK[1] * k, 253 * shade * (1 - k) + INK[2] * k, 254 * shade * (1 - k) + INK[3] * k, alpha
end
-- fechado: a pálpebra descida, com um fio de dobra em cima e outro embaixo
local function closed(u: number, v: number, px: number): (number, number, number, number)
	local c = clamp(u, -1, 1)
	local low = lower(c) + 0.12 + (u - c) * 0.35
	local line = max(
		stroke(v - low, (0.012 + 0.028 * smooth((u + 1) / 1.6)) * wing(u, 0.22, 0.12), px),
		stroke(v - low - 0.1 + 0.03 * u, 0.007 * smooth((0.8 - abs(u + 0.15)) / 0.5), px) * 0.8,
		stroke(v - low + 0.09 - 0.05 * u, 0.006 * smooth((0.5 - abs(u + 0.3)) / 0.4), px) * 0.6
	)
	return INK[1], INK[2], INK[3], line
end
-- sobrancelha: um traço comprido e quase reto, fino nas duas pontas
local function brow(u: number, v: number, px: number): (number, number, number, number)
	local t = clamp((u + 1.2) / 2.5, 0, 1)
	return INK[1], INK[2], INK[3], stroke(v - (0.3 + 0.66 * t ^ 0.86), 0.034 * smooth(t / 0.3) * (1 - t) ^ 0.75, px)
end

-- vermelho no ponto da íris (-1 a 1)? O resto do disco é preto
local function petal(x: number, y: number): boolean
	local r, a = sqrt(x * x + y * y), math.atan2(y, x)
	if r > 0.88 or r < 0.12 then
		return false
	end
	if r < 0.4 then -- o miolo vermelho, com um anel fino e a pupila de seis pontas
		local slice = math.pi / 3
		local turn = abs((a + r * 0.9) % slice - slice / 2)
		return abs(r - 0.33) > 0.022 and r > 0.17 + 0.07 * max(0, 1 - turn / 0.3)
	end
	-- ESTRELA: seis lâminas tortas saem do miolo e afinam até a borda, cada uma com um risco preto no meio
	local slice = math.pi / 3
	local turn = (a + r * 0.95) % slice - slice / 2
	local side = abs(turn) * r
	local tip = clamp((0.88 - r) / 0.48, 0, 1)
	return side < 0.24 * tip ^ 0.8 and not (side < 0.016 and r > 0.46 and r < 0.74)
end
-- desenho chapado e limpo: preto e vermelho, só um pouco mais aceso no meio
local function iris(x: number, y: number, px: number): (number, number, number, number)
	local red, alpha = 0, 0
	for s = 0, 8 do -- nove amostras por ponto: borda lisa
		local sx, sy = (x + ((s % 3) - 1) / 3 * px) * 1.02, (y + ((s // 3) - 1) / 3 * px) * 1.02
		if sx * sx + sy * sy < 1 then
			alpha += 1 / 9
			red += if petal(sx, sy) then 1 / 9 else 0
		end
	end
	if alpha == 0 then
		return 0, 0, 0, 0
	end
	local r, k = sqrt(x * x + y * y), red / alpha
	return (226 - 34 * r) * k + 8 * (1 - k), (24 - 12 * r) * k + 4 * (1 - k), (36 - 12 * r) * k + 8 * (1 - k), alpha
end
-- parado por cima da íris: só a sombra da pálpebra. O desenho gira por baixo dela
local function gloss(x: number, y: number): (number, number, number, number)
	return 6, 0, 8, if x * x + y * y < 1 then 0.32 * smooth((y - 0.45) / 0.5) else 0
end
-- brilho redondo macio
local function glow(x: number, y: number): (number, number, number, number)
	return 255, 255, 255, max(0, 1 - sqrt(x * x + y * y)) ^ 2.2
end
-- a borda da tela, que escurece para fora
local function edge(x: number, y: number): (number, number, number, number)
	return 255, 255, 255, smooth((sqrt((x * 0.8) ^ 2 + y ^ 2) - 0.62) / 0.55)
end
-- o ROSTO de quem chamou (x de -1 a 1, y de FACE[3] a FACE[4]; y = 0 fica no meio dos olhos): pele por cima dos olhos do avatar, na cor da cabeça
local FACE = { -1, 1, -0.92, 0.5 }
local function patch(x: number, y: number): (number, number, number, number)
	return 255, 255, 255, max(smooth((1 - sqrt(((abs(x) - 0.4) / 0.46) ^ 2 + ((y - 0.1) / 0.42) ^ 2)) / 0.3), smooth((1 - sqrt((x / 0.4) ^ 2 + ((y + 0.6) / 0.34) ^ 2)) / 0.3))
end
-- o que não muda: o nariz (um risco de lado, com a base) e a boca pequena e reta
local function plain(x: number, y: number, px: number): number
	local nose = max(stroke(x - 0.05 + 0.1 * (y + 0.26), 0.011 * smooth((y + 0.46) / 0.05) * smooth((-0.24 - y) / 0.16), px), stroke(y + 0.45 + 0.1 * x, 0.009 * smooth((0.06 - abs(x)) / 0.05), px))
	return max(nose, stroke(y + 0.74, 0.013 * smooth((0.125 - abs(x)) / 0.03), px), stroke(y + 0.82, 0.006 * smooth((0.05 - abs(x)) / 0.03), px) * 0.6)
end
-- sobrancelha reta e pesada, cortada na ponta de fora; `drop` = quanto ela desce
local function bar(side: number, y: number, drop: number, px: number): number
	local t = (side - 0.1) / 0.6
	return stroke(y - 0.235 - 0.17 * t + drop, 0.036 * clamp(t * 1.5, 0, 1) * (if t < 1 then 1 else 0), px)
end
-- olhos fechados: dois traços e as sobrancelhas franzidas
local function shut(x: number, y: number, px: number): (number, number, number, number)
	local side = abs(x)
	local t = (side - 0.1) / 0.6
	local lid = stroke(y + 0.09 - 0.12 * t + 0.09 * sin(clamp(t, 0, 1) * math.pi), 0.02 * smooth(t / 0.3) * smooth((1.06 - t) / 0.2), px)
	return 14, 9, 14, max(lid, bar(side, y, 0.07, px), plain(x, y, px))
end
-- olhos acesos: canto de dentro baixo e pontudo, pálpebra de cima grossa, e o vermelho brilhando com o desenho da íris quase apagado
local function lids(side: number): (number, number)
	local t = clamp((side - 0.09) / 0.62, 0, 1)
	local up = if t < 0.66 then -0.14 + 0.35 * (1 - (1 - t / 0.66) ^ 2) else 0.21 - 0.04 * (t - 0.66) / 0.34
	local low = if t < 0.8 then -0.14 + 0.045 * t / 0.8 - 0.02 * sin(t / 0.8 * math.pi) else -0.095 + 0.265 * (t - 0.8) / 0.2
	return up, low
end
local function lit(x: number, y: number, px: number): (number, number, number, number)
	local side = abs(x)
	local t = (side - 0.09) / 0.62
	local up, low = lids(side)
	local inside = if t > 0 and t < 1 then clamp((up - y) / px, 0, 1) * clamp((y - low) / px, 0, 1) else 0
	local line = max(
		if t > -0.04 and t < 1.03 then stroke(y - up, 0.02 + 0.016 * clamp(t, 0, 1), px) else 0,
		if t > 0 and t < 0.8 then stroke(y - low, 0.01, px) else 0,
		if t >= 0.78 and t < 1.02 then stroke((y - low) * 0.42, 0.013, px) else 0,
		bar(side, y, 0, px),
		stroke(y + 0.225 - 0.05 * (side - 0.36), 0.008 * smooth((0.15 - abs(side - 0.37)) / 0.12), px) * 0.85, -- o risco embaixo do olho
		plain(x, y, px)
	)
	local alpha = max(inside, line)
	if alpha == 0 then
		return 0, 0, 0, 0
	end
	local k = line / alpha
	local cx, cy = side - 0.42, y - 0.045
	local r = sqrt(cx * cx + cy * cy) / 0.15
	local a = math.atan2(cy, cx) * 6 + r * 3
	local mark = clamp(1 - abs(r - 1) / 0.09, 0, 1) * 0.5 + (if r < 0.9 and r > 0.3 then 0.32 * clamp(sin(a) * 2, 0, 1) else 0) + clamp((0.22 - r) / 0.06, 0, 1) * 0.6 -- a íris, só insinuada
	local glowing = exp(-r * r * 0.32) -- o meio puxa para o rosa claro
	local shade = clamp((up - y) / 0.1, 0, 1)
	local red, green, blue = 214 + 41 * shade, 10 + (74 * glowing + 14) * shade, 34 + (84 * glowing + 20) * shade
	return (red - 70 * mark) * (1 - k) + 14 * k, (green * (1 - mark * 0.7)) * (1 - k) + 6 * k, (blue * (1 - mark * 0.5)) * (1 - k) + 10 * k, alpha
end
-- SANGUE: a poça borrada na pálpebra de baixo e os fios que escorrem até o queixo. Fio grosso e fino, escuro nas beiras, com um reflexo molhado
local function trail(d: number, y: number, top: number, stop: number, wide: number, seed: number): (number, number) -- quanto cobre e onde está no fio (-1 a 1)
	if y > top or y < stop - 0.03 then
		return 0, 0
	end
	local down = clamp((top - y) / (top - stop), 0, 1)
	local bead = 0.5 + 0.5 * sin(y * 46 + seed) * sin(y * 19 + seed * 2.3)
	local w = wide * (0.62 + 0.5 * bead + 0.75 * smooth((down - 0.9) / 0.08)) -- a gota cheia na ponta
	if y < stop + 0.01 then
		w *= sqrt(max(0, 1 - ((stop + 0.01 - y) / 0.04) ^ 2))
	end
	return w, if w > 0 then d / w else 2
end
local function blood(x: number, y: number, px: number): (number, number, number, number)
	local side, s = abs(x), if x > 0 then 1 else -1
	local best, where, thick = 0, 0, 0
	local function add(d: number, top: number, stop: number, wide: number, seed: number)
		local w, u = trail(d, y, top, stop, wide, seed)
		local cover = if w > 0 then clamp((w - abs(d)) / px + 0.5, 0, 1) else 0
		if cover > best then
			best, where, thick = cover, u, 1
		end
	end
	add(side - 0.35 - 0.07 * (y + 0.1) - 0.006 * sin(y * 21 + s), -0.1, if s > 0 then -0.84 else -0.88, 0.026, s) -- o fio principal
	add(side - 0.47 - 0.03 * (y + 0.1) - 0.005 * sin(y * 26 + s), -0.08, if s > 0 then -0.44 else -0.34, 0.016, s + 3) -- um mais curto do lado de fora
	-- a poça: rente à pálpebra, com a beira de baixo rasgada
	local t = (side - 0.17) / 0.4
	if t > 0 and t < 1 then
		local _, low = lids(side)
		local depth = 0.095 * sin(t * math.pi) ^ 0.7 * (0.7 + 0.3 * sin(side * 61 + s * 2) * sin(side * 23))
		local cover = clamp((low + 0.012 - y) / px + 0.5, 0, 1) * clamp((y - low + depth) / px + 0.5, 0, 1)
		if cover > best then
			best, where, thick = cover, (low - depth * 0.5 - y) / max(depth, 0.01) * 1.3, 0.7
		end
	end
	if best <= 0 then
		return 0, 0, 0, 0
	end
	local round = sqrt(max(0, 1 - clamp(where, -1, 1) ^ 2))
	local wet = clamp(1 - abs(where + 0.35) / 0.22, 0, 1) * thick * (0.4 + 0.6 * clamp(sin(y * 33 + s), 0, 1)) -- o brilho molhado aparece em alguns trechos
	return 48 + 92 * round + 80 * wet, 1 + 5 * round + 74 * wet, 5 + 11 * round + 74 * wet, best * 0.97
end

local images: { [string]: Content } = {}
local state: { [string]: string } = {} -- "Rosto" e "Tela": pintando, pronto, falhou
local function paint(name: string, wide: number, high: number, box: { number }, how: Paint, twin: string?)
	local pixels = buffer.create(wide * high * 4)
	local other = if twin then buffer.create(wide * high * 4) else nil
	local px = (box[2] - box[1]) / wide
	local since = os.clock()
	for j = 0, high - 1 do
		local y = box[4] - (j + 0.5) / high * (box[4] - box[3])
		for i = 0, wide - 1 do
			local r, g, b, a = how(box[1] + (i + 0.5) * px, y, px)
			if a > 0 then
				local at = (j * wide + i) * 4
				local word = clamp(r, 0, 255) // 1 + clamp(g, 0, 255) // 1 * 256 + clamp(b, 0, 255) // 1 * 65536 + clamp(a, 0, 1) * 255 // 1 * 16777216
				buffer.writeu32(pixels, at, word)
				if other then
					buffer.writeu32(other, (j * wide + wide - 1 - i) * 4, word)
				end
			end
		end
		if os.clock() - since > 0.004 then
			task.wait() -- pinta aos poucos, sem travar a tela
			since = os.clock()
		end
	end
	local size = Vector2.new(wide, high)
	for id, data in pairs({ [name] = pixels, [twin or name] = other or pixels }) do
		local img = AssetService:CreateEditableImage({ Size = size })
		if not img then
			error("sem memória para a imagem")
		end
		img:WritePixelsBuffer(Vector2.zero, size, data)
		images[id] = Content.fromObject(img)
	end
end
local EYE = { -1.25, 1.35, -0.72, 1.12 } -- o quadro de um olho, nas medidas dele
local function make(group: string, how: () -> ())
	if state[group] == nil then
		state[group] = "pintando"
		state[group] = if pcall(how) then "pronto" else "falhou"
	end
end
-- o rosto serve para qualquer jogador; os dois olhos grandes, só para quem tem o poder
function OlharTempestade.preload(mine: boolean?)
	make("Rosto", function()
		paint("Pele", 128, 91, FACE, patch)
		paint("Fechados", 512, 364, FACE, shut)
		paint("Acesos", 512, 364, FACE, lit)
		paint("Sangue", 512, 364, FACE, blood)
	end)
	if mine then
		make("Tela", function()
			paint("AbertoD", 640, 453, EYE, open, "AbertoE")
			paint("FechadoD", 640, 453, EYE, closed, "FechadoE")
			paint("TracoD", 640, 453, EYE, brow, "TracoE")
			paint("Estrela", 320, 320, { -1, 1, -1, 1 }, iris)
			paint("Reflexo", 96, 96, { -1, 1, -1, 1 }, gloss)
			paint("Brilho", 96, 96, { -1, 1, -1, 1 }, glow)
			paint("Borda", 160, 160, { -1, 1, -1, 1 }, edge)
		end)
	end
end
function OlharTempestade.ready(): boolean
	return state.Tela == "pronto" and state.Rosto == "pronto"
end

--------------------------------------------------------------------------------
-- O ROSTO: uma folha transparente na frente da cabeça. Primeiro olhos fechados, depois acesos, com o sangue descendo
--------------------------------------------------------------------------------
local function picture(parent: Instance, name: string, order: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name = name
	l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	l.BackgroundTransparency, l.BorderSizePixel, l.ZIndex = 1, 0, order
	if images[name] then
		l.ImageContent = images[name]
	end
	l.Parent = parent
	return l
end
type Mask = { sheet: Part, face: Decal?, clear: number, shut: ImageLabel, lit: ImageLabel, blood: Frame, red: ImageLabel, gui: SurfaceGui, lamp: PointLight }
local masks: { [Model]: Mask } = {}
local WIDTH, HEIGHT = 512, 364
function OlharTempestade.unmask(model: Model)
	local m = masks[model]
	if m then
		masks[model] = nil
		m.sheet:Destroy()
		if m.face then
			m.face.Transparency = m.clear
		end
	end
end
function OlharTempestade.masked(model: Model): boolean
	local m = masks[model]
	return m ~= nil and m.sheet.Parent ~= nil
end
local function light(m: Mask)
	m.shut.Visible, m.lit.Visible, m.gui.LightInfluence, m.lamp.Brightness = false, true, 0, 1.2
end
-- `scene` = true: começa de olhos fechados e segue os tempos da cena. Sem ela: já acesos. Fica no rosto até `unmask`
function OlharTempestade.mask(model: Model, scene: boolean)
	local head = model:FindFirstChild("Head")
	if state.Rosto ~= "pronto" or not head or not head:IsA("BasePart") then
		return
	end
	OlharTempestade.unmask(model)
	local tall = head.Size.Y
	local front = head:FindFirstChild("FaceFrontAttachment")
	local z = if front and front:IsA("Attachment") then front.Position.Z - 0.04 elseif head:FindFirstChildOfClass("SpecialMesh") then -tall * 0.625 - 0.02 else -head.Size.Z * 0.5 - 0.04
	local at = CFrame.new(0, tall * (0.04 + 0.51 * (FACE[3] + FACE[4]) / 2), z)
	local sheet = Instance.new("Part")
	sheet.Name = "OlharRosto"
	sheet.Size, sheet.Transparency = V(tall * 1.02, tall * 0.51 * (FACE[4] - FACE[3]), 0.02), 1
	sheet.CanCollide, sheet.CanTouch, sheet.CanQuery, sheet.CastShadow, sheet.Massless = false, false, false, false, true
	sheet.CFrame = head.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = head, sheet, at
	weld.Parent = sheet
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize, gui.LightInfluence = Enum.NormalId.Front, Vector2.new(WIDTH, HEIGHT), 0.6
	gui.Parent = sheet
	-- o rosto do avatar sai de cena enquanto a folha está na frente; cabeça sem desenho separado recebe pele por cima dos olhos
	local own = head:FindFirstChild("face") or head:FindFirstChildOfClass("Decal")
	local face: Decal? = if own and own:IsA("Decal") then own else nil
	local clear = if face then face.Transparency else 0
	if face then
		face.Transparency = 1
	else
		local under = gui:Clone() -- a pele recebe a luz do lugar, como a cabeça; só os olhos brilham
		under.LightInfluence, under.ZOffset = 1, -1
		under.Parent = sheet
		picture(under, "Pele", 1).ImageColor3 = head.Color
	end
	local shutEyes = picture(gui, "Fechados", 2)
	local hold = Instance.new("Frame") -- a janela que desce mostrando o sangue
	hold.Name = "Fio"
	hold.BackgroundTransparency, hold.BorderSizePixel, hold.ClipsDescendants, hold.ZIndex = 1, 0, true, 3
	hold.Size = UDim2.fromScale(1, 0)
	hold.Parent = gui
	local red = picture(hold, "Sangue", 3)
	red.AnchorPoint, red.Position, red.Size = Vector2.zero, UDim2.fromScale(0, 0), UDim2.fromOffset(WIDTH, HEIGHT)
	local litEyes = picture(gui, "Acesos", 4)
	litEyes.Visible = false
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = rgb(255, 40, 40), 5, 0, false
	lamp.Parent = sheet
	sheet.Parent = head
	local m: Mask = { sheet = sheet, face = face, clear = clear, shut = shutEyes, lit = litEyes, blood = hold, red = red, gui = gui, lamp = lamp }
	masks[model] = m
	if not scene then
		light(m)
		return
	end
	local function still(): boolean
		return masks[model] == m
	end
	task.delay(OlharTempestade.Open, function()
		if still() then
			light(m)
		end
	end)
	task.delay(OlharTempestade.Bleed, function() -- primeiro a poça, depois os fios descem devagar até o queixo; bem mais tarde, seca e some
		if still() then
			TweenService:Create(hold, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(1, 0.46) }):Play()
			task.wait(0.35)
			TweenService:Create(hold, TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Size = UDim2.fromScale(1, 1) }):Play()
			task.wait(22)
			if still() then
				TweenService:Create(red, TweenInfo.new(4), { ImageTransparency = 1 }):Play()
			end
		end
	end)
end
-- por onde o sangue pinga: a ponta dos dois fios, no queixo
function OlharTempestade.chin(model: Model, side: number): Vector3?
	local m = masks[model]
	return if m then m.sheet.CFrame * V(side * m.sheet.Size.X * 0.15, -m.sheet.Size.Y * 0.47, 0) else nil
end

--------------------------------------------------------------------------------
-- A TELA
--------------------------------------------------------------------------------
local function frame(parent: Instance, color: Color3, clear: number, order: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel, f.ZIndex = color, clear, 0, order
	f.Parent = parent
	return f
end

type Eye = { box: Frame, open: ImageLabel, shut: ImageLabel, brow: ImageLabel, iris: Frame, star: ImageLabel, shine: ImageLabel, halo: ImageLabel, glint: ImageLabel, sweep: UIGradient, sweep2: UIGradient }
local WIDE = 0.42 -- largura do quadro de um olho, em partes da tela
local RING = 0.9 -- largura da íris, em meias larguras do olho
local function eye(gui: Instance, side: number): Eye
	local mark = if side > 0 then "D" else "E"
	local box = frame(gui, rgb(0, 0, 0), 1, 5)
	box.Name = "Olho" .. mark
	local white, line, above = picture(box, "Aberto" .. mark, 5), picture(box, "Fechado" .. mark, 9), picture(box, "Traco" .. mark, 9)
	local hold = frame(box, rgb(0, 0, 0), 1, 6)
	hold.Name = "Iris"
	local middle = (0 - EYE[1]) / (EYE[2] - EYE[1])
	hold.Position = UDim2.fromScale(if side > 0 then middle else 1 - middle, (EYE[4] + 0.05) / (EYE[4] - EYE[3]))
	hold.Size = UDim2.fromScale(RING / (EYE[2] - EYE[1]), RING / (EYE[4] - EYE[3]))
	local star, shine = picture(hold, "Estrela", 7), picture(hold, "Reflexo", 8)
	local halo, glint = picture(hold, "Brilho", 10), picture(hold, "Brilho", 11)
	halo.ImageColor3, halo.Size = rgb(255, 36, 46), UDim2.fromScale(2.9, 2.9)
	glint.ImageColor3, glint.Size = rgb(255, 70, 74), UDim2.fromScale(5, 0.12)
	local sweeps = {}
	for i, l in ipairs({ line, above }) do -- o traço corre de fora para dentro
		local g = Instance.new("UIGradient")
		g.Rotation = if side > 0 then 180 else 0
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0), NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = l
		sweeps[i] = g
	end
	return { box = box, open = white, shut = line, brow = above, iris = hold, star = star, shine = shine, halo = halo, glint = glint, sweep = sweeps[1], sweep2 = sweeps[2] }
end

local playing = 0
-- toca a cena e espera ela acabar. Uma nova cena substitui a anterior
function OlharTempestade.scene()
	local me = Players.LocalPlayer
	local home = me and me:FindFirstChild("PlayerGui")
	if not home then
		return
	end
	playing += 1
	local mine = playing
	local old = home:FindFirstChild("OlharTempestade")
	if old then
		old:Destroy()
	end
	local started = os.clock()
	local gui = Instance.new("ScreenGui")
	gui.Name = "OlharTempestade"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = true, false, 72
	local dark, red = frame(gui, rgb(8, 4, 8), 1, 1), frame(gui, rgb(190, 26, 30), 1, 2)
	local border = picture(gui, "Borda", 3)
	border.ImageTransparency = 1
	local eyes = if OlharTempestade.ready() then { eye(gui, -1), eye(gui, 1) } else {}
	local flash = frame(gui, rgb(255, 255, 255), 1, 30)
	gui.Parent = home

	local calm = GuiService.ReducedMotionEnabled
	local O = OlharTempestade
	local spin, before = 0, started
	while gui.Parent and mine == playing do
		local now = os.clock()
		local t, dt = now - started, now - before
		before = now
		if t >= O.Time then
			break
		end
		-- a dor pulsa em vermelho; no encolher, tudo escurece; no estouro, um clarão
		local pain = smooth((t - O.Hands) / 0.7) * (1 - smooth((t - O.Burst) / 0.5))
		local beat = if calm then 0.5 else 0.5 + 0.5 * sin((t - O.Hands) * 6.5)
		local curl = smooth((t - O.Burst + 0.75) / 0.5) * (1 - smooth((t - O.Burst) / 0.06))
		local after, seen = t - O.Open, 1 - smooth((t - O.Fade) / 0.3)
		local stare = smooth((t - O.Lines + 0.1) / 0.35) * seen
		red.BackgroundTransparency = 1 - pain * (0.12 + 0.16 * beat)
		dark.BackgroundTransparency = 1 - max(curl * 0.5, stare * 0.36)
		border.ImageColor3 = rgb(150, 14, 22)
		border.ImageTransparency = 1 - max(pain * (0.35 + 0.3 * beat), stare * 0.7)
		flash.BackgroundTransparency = 1 - (if t > O.Burst then 0.55 * exp(-(t - O.Burst) * 12) else 0) - (if after > 0 then 0.4 * exp(-after * 16) else 0)
		flash.BackgroundColor3 = if after > 0 then rgb(255, 170, 170) else rgb(255, 236, 232)

		local camera = workspace.CurrentCamera
		local screen = if camera then camera.ViewportSize else Vector2.zero
		local ratio = if screen.X > 0 and screen.Y > 0 then screen.X / screen.Y else 16 / 9
		local wide = if ratio < 1 then 0.5 else WIDE
		local high = wide * ratio * (EYE[4] - EYE[3]) / (EYE[2] - EYE[1])
		local draw = smooth((t - O.Lines) / 0.3)
		-- fecha um pouco mais antes de abrir de uma vez, passa do ponto e assenta
		local squeeze = smooth((t - O.Open + 0.16) / 0.14)
		local lift = if after > 0 then 1 + (if calm then 0 else 0.22 * exp(-after * 11) * cos(after * 30)) - exp(-after * 40) else 0
		spin += (if after > 0 then 6 + 900 * exp(-after * 5) else 0) * (if calm then 0.2 else 1) * dt
		for i, e in ipairs(eyes) do
			local side = i * 2 - 3
			local drift = if after > 0 and not calm then 0.006 * after else 0
			e.box.Visible = t >= O.Lines and seen > 0
			e.box.Position = UDim2.fromScale(0.5 + side * (0.5 - wide * 0.42 + drift), 0.42)
			e.box.Size = UDim2.fromScale(wide * (1 + drift * 2), high * (1 + drift * 2))
			e.sweep.Offset, e.sweep2.Offset = Vector2.new(draw * 1.15 - 0.6, 0), Vector2.new(draw * 1.15 - 0.6, 0)
			e.shut.ImageTransparency = if after > 0 then 1 else 0
			e.brow.ImageTransparency = 1 - seen
			e.brow.Position = UDim2.fromScale(0.5, 0.5 + 0.1 * (1 - max(0, lift)) + 0.06 * squeeze * (if after > 0 then 0 else 1))
			e.open.Visible, e.iris.Visible = after > 0, after > 0
			e.open.Size, e.open.ImageTransparency = UDim2.fromScale(1, max(0.05, lift)), 1 - seen
			e.star.ImageTransparency, e.shine.ImageTransparency = 1 - seen, 1 - seen
			e.star.Rotation = side * spin
			local pop = max(0.05, math.min(lift, 1.08))
			e.iris.Size = UDim2.fromScale(RING / (EYE[2] - EYE[1]) * pop, RING / (EYE[4] - EYE[3]) * pop)
			local spark = if after > 0 then exp(-after * 2.6) else 0
			e.halo.ImageTransparency, e.glint.ImageTransparency = 1 - 0.7 * spark * seen, 1 - spark * seen
			e.glint.Size = UDim2.fromScale(2.6 + 1.2 * spark, 0.05 + 0.07 * spark)
		end
		task.wait()
	end
	gui:Destroy()
end

return OlharTempestade
