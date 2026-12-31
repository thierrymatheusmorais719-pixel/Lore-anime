--!strict
-- CenaQuatroCaudas (ModuleScript) — ReplicatedStorage > Modules > CenaQuatroCaudas
-- A CENA da transformação em Quatro Caudas (tecla 4 do Vendaval), com `CenaQuatroCaudas.Time` segundos:
--   0,0  ele cai de quatro; o chakra vermelho borbulha, as pedras sobem e o mundo vai ficando vermelho
--   1,5  os olhos: o azul treme, pisca, e abre vermelho com a pupila em risco (desenho 2D pintado aqui)
--   2,9  tudo apaga; um rasgo vermelho corta a tela
--   3,4  o casulo de chakra escuro, fervendo; lá dentro o corpo já é o da fera
--   4,4  o casulo se rompe com a pata no alto, e ela esmaga o chão
--   5,3  as quatro caudas nascem, uma de cada vez
--   7,0  a cabeça levanta e o rosto acende
--   7,4  o rugido: o vermelho estoura e o mundo volta à cor
-- Todos em volta veem o corpo e os efeitos; a câmera, as barras, os olhos e a cor da tela são só de quem se transforma. Quem segura o jogador parado e protegido é o SERVIDOR
-- (SabioCampo); se ele cair ou a cena for interrompida, tudo daqui se desfaz sozinho.

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local K = require(script.Parent:WaitForChild("LutaKit"))
local Ajustes = require(script.Parent:WaitForChild("Ajustes"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local QuatroCaudas = require(script.Parent:WaitForChild("QuatroCaudas"))
local VfxGolpes = require(script.Parent:WaitForChild("VfxGolpes"))
local VfxEstouroRubro = require(script.Parent:WaitForChild("VfxEstouroRubro"))
local kit, Formas, V, CF, ANG = K.kit, K.Formas, K.V, K.CF, K.ANG
local rgb = Color3.fromRGB
local RED, HEAT, GORE, INK, WHITE = rgb(224, 28, 30), rgb(255, 96, 72), rgb(58, 2, 10), Color3.new(0.04, 0, 0.01), Color3.new(1, 1, 1)
local sin, abs, clamp, sqrt = math.sin, math.abs, math.clamp, math.sqrt

local CenaQuatroCaudas = {}
CenaQuatroCaudas.Time = 8.6
CenaQuatroCaudas.Body = 3.4 -- quando a fera toma o lugar do corpo
CenaQuatroCaudas.Roar = 7.4
CenaQuatroCaudas.Hatch = 4.42 -- o casulo se rompe e a pata já está no alto
local BORN = { 5.7, 5.35, 6.05, 6.4 } -- quando nasce cada cauda

local function ease(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function span(t: number, a: number, b: number): number
	return ease((t - a) / (b - a))
end

--------------------------------------------------------------------------------
-- OS OLHOS (desenho 2D): o dele e o da fera, pintados uma vez só, aos poucos
--------------------------------------------------------------------------------
local WIDE, HIGH, HAIR = 520, 400, 130 -- olho: 520 x 400; sobrancelha: 520 x 130
local images: { [string]: Content } = {}
local state = ""
-- cor e força num ponto do olho direito de quem olha; x cresce para fora do rosto
local function eye(x: number, y: number, px: number, wild: boolean): (number, number, number, number)
	local side = clamp((x + 1.08) / 2.16, 0, 1)
	local arch = (4 * side * (1 - side)) ^ 0.62
	local top = (if wild then 0.1 + 0.2 * side else 0.02 + 0.13 * side) + arch * (if wild then 0.3 else 0.5) - (if wild then 0.26 * (1 - side) ^ 2 else 0)
	local low = (if wild then -0.16 + 0.44 * side else -0.03 + 0.17 * side) - arch * (if wild then 0.34 else 0.38)
	local function under(edge: number): number
		return clamp((edge - y) / px + 0.5, 0, 1)
	end
	local inside = if x > -1.08 and x < 1.08 then under(top) * (1 - under(low)) else 0
	-- as linhas da pálpebra: grossa em cima, fina embaixo, com a ponta para fora
	local out = clamp((x + 1.12) / 2.4, 0, 1)
	local lash = if x > -1.12 and x < 1.28 then (0.05 + 0.13 * out ^ 0.7) * clamp((x + 1.12) / 0.14, 0, 1) * clamp((1.28 - x) / 0.32, 0, 1) else 0
	local rise = if x > 1.02 then (x - 1.02) * 0.55 else 0
	local line = if lash > 0 then under(top + lash + rise) * (1 - under(top - 0.02 * clamp((1.2 - x) / 0.2, 0, 1) + rise)) else 0
	local function taper(from: number, to: number): number -- grossura do traço: nasce fino, engrossa e acaba fino
		local u = clamp((x - from) / (to - from), 0, 1)
		return (4 * u * (1 - u)) ^ 0.6
	end
	local thin = 0.055 * taper(-0.85, 1.12)
	line = math.max(line, if thin > 0 then under(low + 0.012) * (1 - under(low - thin)) else 0)
	local fold, crease = 0.03 * taper(-0.95, 1), top + (if wild then 0.24 else 0.31)
	line = math.max(line, if fold > 0 then 0.8 * under(crease + fold) * (1 - under(crease)) else 0) -- a dobra
	-- a sombra funda em volta do olho
	local round = (x / 1.28) ^ 2 + ((y - 0.12) / 0.78) ^ 2
	local gloom = if round < 1 then (1 - round) ^ 1.4 * (if wild then 0.75 else 0.34) else 0
	if inside <= 0 and line <= 0 then
		return if wild then 46 else 128, if wild then 0 else 58, if wild then 4 else 34, gloom
	end
	local shade = 0.62 + 0.38 * clamp((top - y) / 0.2, 0, 1)
	local r, g, b = 250, if wild then 226 else 250, if wild then 218 else 252
	local dx, dy = x + 0.02, y - (if wild then 0.02 else 0.05)
	local far = sqrt(dx * dx + dy * dy) / (if wild then 0.4 else 0.43)
	if wild then -- as veias saltadas
		local vein = abs(sin(math.atan2(dy, dx) * 9 + 1.6 * sin(far * 5)))
		local k = clamp((0.1 - vein) / 0.06, 0, 1) * clamp((far - 1.05) / 0.5, 0, 1) * 0.6
		r, g, b = r - 30 * k, g - 180 * k, b - 170 * k
	end
	local iris = clamp((1 - far) * 0.41 / px + 0.5, 0, 1)
	if iris > 0 then
		local ir, ig, ib
		local lift = clamp(0.5 - dy * 1.3, 0, 1) -- mais claro embaixo
		if wild then
			ir, ig, ib = 176 + 79 * lift, 8 + 62 * lift * lift, 10 + 16 * lift
			local slit = if abs(dy) < 0.37 then 0.078 * (1 - (dy / 0.37) ^ 2) else 0
			local k = clamp((slit - abs(dx)) / px + 0.5, 0, 1)
			local halo = clamp(1 - (abs(dx) - slit) / 0.07, 0, 1) * 0.45 * (if slit > 0 then 1 else 0)
			ir, ig, ib = ir * (1 - halo) * (1 - k) + 12 * k, ig * (1 - halo) * (1 - k), ib * (1 - halo) * (1 - k) + 4 * k
		else
			ir, ig, ib = 26 + 70 * lift, 96 + 110 * lift, 196 + 56 * lift
			local k = clamp((0.42 - far) * 0.43 / px + 0.5, 0, 1)
			ir, ig, ib = ir * (1 - k) + 10 * k, ig * (1 - k) + 18 * k, ib * (1 - k) + 44 * k
		end
		local rim = clamp((far - 0.86) / 0.05, 0, 1) * 0.8
		ir, ig, ib = ir * (1 - rim) + (if wild then 50 else 10) * rim, ig * (1 - rim) + (if wild then 0 else 30) * rim, ib * (1 - rim) + (if wild then 6 else 80) * rim
		local gloss = clamp((0.085 - sqrt((dx + 0.16) ^ 2 + (dy - 0.15) ^ 2)) / px + 0.5, 0, 1) * (if wild then 0.85 else 1)
		ir, ig, ib = ir + (255 - ir) * gloss, ig + (255 - ig) * gloss, ib + (255 - ib) * gloss
		r, g, b = r * (1 - iris) + ir * iris, g * (1 - iris) + ig * iris, b * (1 - iris) + ib * iris
	end
	r, g, b = r * shade, g * shade, b * shade
	local alpha = math.max(inside, line)
	local k = line / alpha
	r, g, b = r * (1 - k) + 16 * k, g * (1 - k) + 6 * k, b * (1 - k) + 10 * k
	local all = alpha + gloom * (1 - alpha) -- o traço por cima da sombra
	local over = alpha / all
	return r * over + (if wild then 46 else 128) * (1 - over), g * over + (if wild then 0 else 58) * (1 - over), b * over + (if wild then 4 else 34) * (1 - over), all
end
-- a sobrancelha: grossa perto do nariz, com os fios soltos, e fina na ponta
local function brow(x: number, y: number, px: number, _wild: boolean): (number, number, number, number)
	local u = (x + 1.12) / 2.3
	if u <= 0 or u >= 1 then
		return 0, 0, 0, 0
	end
	local thick = 0.12 * (1 - u) ^ 0.55 * clamp(u / 0.05, 0, 1) ^ 0.5
	local comb = 0.5 + 0.3 * sin(x * 31 + y * 22) + 0.2 * sin(x * 67 + y * 30 + 1) -- os fios
	local middle = 0.1 * (4 * u * (1 - u)) - 0.05
	local high, low = middle + thick * (0.9 + 0.2 * comb), middle - thick * (1.02 - 0.12 * comb)
	local a = clamp((high - y) / px + 0.5, 0, 1) * clamp((y - low) / px + 0.5, 0, 1)
	local light = 0.72 + 0.28 * clamp((y - low) / (thick * 2), 0, 1) - 0.1 * comb
	return 176 * light, 112 * light, 30 * light, a
end
-- pinta um desenho e o espelho dele, uma linha por vez, sem travar o jogo
local function paint(name: string, high: number, top: number, wild: boolean, draw: (number, number, number, boolean) -> (number, number, number, number))
	local right, left = buffer.create(WIDE * high * 4), buffer.create(WIDE * high * 4)
	local px, since = 2.6 / WIDE, os.clock()
	for j = 0, high - 1 do
		for i = 0, WIDE - 1 do
			local r, g, b, a = draw(-1.25 + (i + 0.5) * px, top - (j + 0.5) * px, px, wild)
			if a > 0.004 then
				local word = clamp(r, 0, 255) // 1 + clamp(g, 0, 255) // 1 * 256 + clamp(b, 0, 255) // 1 * 65536 + a * 255 // 1 * 16777216
				buffer.writeu32(right, (j * WIDE + i) * 4, word)
				buffer.writeu32(left, (j * WIDE + WIDE - 1 - i) * 4, word)
			end
		end
		if os.clock() - since > 0.004 then
			task.wait()
			since = os.clock()
		end
	end
	for side, pixels in pairs({ D = right, E = left }) do
		local size = Vector2.new(WIDE, high)
		local img = AssetService:CreateEditableImage({ Size = size })
		if not img then
			error("sem memória para a imagem")
		end
		img:WritePixelsBuffer(Vector2.zero, size, pixels)
		images[name .. side] = Content.fromObject(img)
	end
end
function CenaQuatroCaudas.preload(): string
	if state == "" then
		state = "pintando"
		state = if pcall(function()
			paint("Azul", HIGH, 1.25, false, eye)
			paint("Fera", HIGH, 1.25, true, eye)
			paint("Pelo", HAIR, 0.325, false, brow)
		end) then "pronto" else "falhou"
	end
	return state
end

--------------------------------------------------------------------------------
-- A TELA DE QUEM SE TRANSFORMA
--------------------------------------------------------------------------------
type Screen = { step: (t: number) -> (), done: () -> () }
local function frame(home: Instance, name: string, color: Color3, size: UDim2, at: UDim2, z: number): Frame
	local f = Instance.new("Frame")
	f.Name, f.BackgroundColor3, f.BorderSizePixel, f.Size, f.Position, f.ZIndex = name, color, 0, size, at, z
	f.Parent = home
	return f
end
local function screen(model: Model, calm: boolean): Screen?
	local home = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not home then
		return nil
	end
	local old = home:FindFirstChild("CenaQuatroCaudas")
	if old then
		old:Destroy()
	end
	local hidden: { ScreenGui } = {}
	if not calm then
		for _, g in ipairs(home:GetChildren()) do -- o resto da tela sai da frente e volta igual
			if g:IsA("ScreenGui") and g.Enabled then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "CenaQuatroCaudas", true, false, 80
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = home
	local up = frame(gui, "BarraCima", K.BLACK, UDim2.fromScale(1, 0), UDim2.fromScale(0, 0), 9)
	local down = frame(gui, "BarraBaixo", K.BLACK, UDim2.fromScale(1, 0), UDim2.fromScale(0, 1), 9)
	down.AnchorPoint = Vector2.new(0, 1)
	-- o rosto de perto
	local head = model:FindFirstChild("Head")
	local skin = if head and head:IsA("BasePart") then head.Color else rgb(244, 204, 160)
	local face = frame(gui, "Rosto", skin, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 2)
	face.Visible = false
	local pairsOf: { { l: ImageLabel, side: number, wild: boolean } } = {}
	for _, wild in ipairs({ false, true }) do
		for side, letter in pairs({ [1] = "D", [-1] = "E" }) do
			local l = Instance.new("ImageLabel")
			l.Name, l.BackgroundTransparency, l.AnchorPoint, l.ZIndex, l.Visible = "Olho" .. letter, 1, Vector2.new(0.5, 0.585), 3, false
			local art = images[(if wild then "Fera" else "Azul") .. letter]
			if art then
				l.ImageContent = art
			end
			l.Position, l.Size = UDim2.fromScale(0.5 + side * 0.235, 0.47), UDim2.fromScale(0.4, 0.4 * HIGH / WIDE)
			l.SizeConstraint = Enum.SizeConstraint.RelativeXX
			l.Parent = face
			table.insert(pairsOf, { l = l, side = side, wild = wild })
		end
	end
	local brows: { { l: ImageLabel, side: number } } = {}
	for side, letter in pairs({ [1] = "D", [-1] = "E" }) do
		local l = Instance.new("ImageLabel")
		l.Name, l.BackgroundTransparency, l.AnchorPoint, l.ZIndex = "Sobrancelha", 1, Vector2.new(0.5, 0.5), 4
		local art = images["Pelo" .. letter]
		if art then
			l.ImageContent = art
		end
		l.Size, l.SizeConstraint = UDim2.fromScale(0.36, 0.36 * HAIR / WIDE), Enum.SizeConstraint.RelativeXX
		l.Parent = face
		table.insert(brows, { l = l, side = side })
	end
	local veil = frame(face, "Sangue", rgb(190, 0, 8), UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 5) -- o vermelho que sobe de baixo
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(1, 0.1)
	fade.Parent = veil
	local night = frame(gui, "Escuro", K.BLACK, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 6)
	night.BackgroundTransparency = 1
	local cut = frame(gui, "Rasgo", RED, UDim2.fromScale(0, 0.012), UDim2.fromScale(0.5, 0.5), 7)
	cut.AnchorPoint, cut.Rotation, cut.Visible = Vector2.new(0.5, 0.5), -16, false
	local core = frame(cut, "Miolo", rgb(255, 214, 190), UDim2.fromScale(1, 0.36), UDim2.fromScale(0, 0.32), 8)
	core.BackgroundTransparency = 0
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "CenaQuatroCaudas"
	grade.Parent = Lighting
	local eyes = state == "pronto" and not calm
	local function step(t: number)
		local bar = if calm then 0 else 0.11 * math.min(ease(t / 0.35), ease((CenaQuatroCaudas.Time - t) / 0.4))
		up.Size, down.Size = UDim2.fromScale(1, bar), UDim2.fromScale(1, bar)
		-- a cor do mundo: vai ficando vermelha com as batidas do coração, e volta de uma vez no rugido
		local roar = t - CenaQuatroCaudas.Roar
		local deep = 0.25 * ease(t / 1.4) + 0.4 * span(t, 1, 3.2) + 0.12 * span(t, 3.3, 3.6)
		local beat = 0.16 * math.max(0, sin(t * (4 + t * 1.6))) ^ 6 * (if t < 2.9 then 1 else 0)
		local power = (deep + beat) * (if roar > 0 then 1 - ease(roar / 0.5) else 1) * (if calm then 0.5 else 1)
		grade.TintColor = WHITE:Lerp(rgb(255, 104, 92), power)
		grade.Contrast, grade.Saturation = 0.22 * power, -0.18 * power
		local pop = math.max(if t > 3.36 then 1 - (t - 3.36) / 0.3 else 0, if roar > 0 then 1 - roar / 0.4 else 0)
		grade.Brightness = -0.06 * power + (if calm then 0.08 else 0.32) * clamp(pop, 0, 1) ^ 2
		-- os olhos
		local on = eyes and t >= 1.5 and t < 2.92
		face.Visible = on
		if on then
			local e = t - 1.5
			local wild = e > 0.62
			local blink = if e < 0.5 then 1 elseif e < 0.6 then 1 - ease((e - 0.5) / 0.1) elseif e < 0.76 then 0 else ease((e - 0.76) / 0.09) -- fecha azul, abre vermelho
			local zoom = 1 + 0.05 * e + (if wild then 0.1 * ease((e - 0.76) / 0.12) else 0)
			local shiver = 0.0025 + 0.005 * (if wild then 1 - ease((e - 0.8) / 0.5) else e)
			local sx, sy = math.noise(t * 31, 2) * shiver * 2, math.noise(t * 37, 9) * shiver * 3
			for _, q in ipairs(pairsOf) do
				q.l.Visible = q.wild == wild
				q.l.Position = UDim2.fromScale(0.5 + q.side * 0.235 * zoom + sx, 0.47 + sy)
				q.l.Size = UDim2.fromScale(0.4 * zoom, 0.4 * zoom * HIGH / WIDE * math.max(0.03, blink))
			end
			for _, b in ipairs(brows) do
				b.l.Rotation = b.side * (if wild then -19 else 4 - 9 * e)
				b.l.Position = UDim2.fromScale(0.5 + b.side * 0.24 * zoom + sx, (if wild then 0.24 else 0.18) + sy)
			end
			face.BackgroundColor3 = skin:Lerp(rgb(120, 10, 14), if wild then 0.62 else 0.25 * e)
			veil.BackgroundTransparency = 1 - (if wild then 0.75 else 0.25 * e)
		end
		-- o escuro e o rasgo
		local dark = if t < 2.92 then 0 elseif t < 3.36 then 1 else 1 - ease((t - 3.36) / 0.08)
		night.BackgroundTransparency = if calm then 1 else 1 - dark
		cut.Visible = not calm and t > 3.04 and t < 3.42
		if cut.Visible then
			local q = ease((t - 3.04) / 0.14)
			cut.Size = UDim2.fromScale(1.5 * q, 0.01 + 0.5 * math.max(0, (t - 3.22) / 0.2) ^ 2)
		end
	end
	return { step = step, done = function()
		gui:Destroy()
		grade:Destroy()
		for _, g in ipairs(hidden) do
			if g.Parent then
				g.Enabled = true
			end
		end
	end }
end

--------------------------------------------------------------------------------
-- O CORPO
--------------------------------------------------------------------------------
-- ele aperta a barriga, cai de joelhos e depois de quatro, tremendo cada vez mais
local function falling(t: number): { [string]: Vector3 }
	local k, clutch = span(t, 0.45, 0.95), ease(t / 0.3) * (1 - span(t, 0.5, 0.85))
	local shiver = sin(t * 47) * (0.5 + t * 0.7)
	local arch = span(t, 2.7, 3.2) -- a cabeça joga para trás no fim
	local p: { [string]: Vector3 } = { Move = V(0, -1.05 * k, 0.2 * k), Root = V(-38 * k + shiver, 0, shiver), Waist = V(-26 * k - 24 * clutch, 0, 0), Neck = V(-14 * k - 18 * clutch + 56 * arch + shiver, 0, 0) }
	for side, s in pairs({ Right = 1, Left = -1 }) do
		p[side .. "Shoulder"], p[side .. "Elbow"], p[side .. "Wrist"] = V(72 * k + 44 * clutch + shiver, 0, s * (20 * k - 30 * clutch)), V(14 * k + 70 * clutch, 0, 0), V(-30 * k, 0, 0)
		p[side .. "Hip"], p[side .. "Knee"] = V(88 * k + 14 * clutch, 0, s * 16 * k), V(-84 * k - 22 * clutch, 0, 0)
	end
	return p
end
-- a fera durante a cena: encolhida no casulo, a pata que sobe e desce, a cabeça escondida e o rugido
local TURN = { "Tronco", "Cabeca", "Cauda1", "Cauda2", "Cauda3", "Cauda4" }
local function mold(t: number, m: { [string]: CFrame }, k: number)
	local leave = 1 - span(t, 8.2, 8.6)
	local curl, tuck = 1 - span(t, 4.75, 5.35), 1 - span(t, 6.75, 7.1)
	local raise = span(t, 4.2, 4.5) * (1 - clamp((t - 4.62) / 0.09, 0, 1) ^ 2)
	local thud = if t > 4.7 then math.exp(-(t - 4.7) * 7) else 0
	local dip = span(t, 7.12, 7.34) * (1 - span(t, 7.36, 7.5)) -- abaixa para tomar impulso
	local roar = span(t, 7.38, 7.52) * (1 - span(t, 8, 8.45))
	local shake = (0.02 * (1 - span(t, 7, 7.3)) + 0.035 * roar) * sin(t * 61)
	local center = m.Tronco.Position
	local turn = CF(center) * CF(0, (-0.42 * curl + 0.55 * raise - 0.3 * thud - 0.3 * dip + 0.34 * roar) * k, (0.3 * curl + 0.2 * dip - 0.25 * roar) * k)
		* ANG((0.34 * raise - 0.14 * curl - 0.12 * thud - 0.16 * dip + 0.36 * roar) * leave, shake, shake * 0.7) * CF(-center)
	for _, name in ipairs(TURN) do
		m[name] = turn * m[name]
	end
	m.Cabeca *= ANG(-0.85 * tuck - 0.3 * dip + 0.42 * roar, 0, shake * 1.5)
	m.Glow = m.Cabeca
	m.BracoD = CF(0.1 * raise * k, 2.1 * raise * k, -0.5 * raise * k) * m.BracoD
	for _, name in ipairs({ "BracoD", "BracoE" }) do -- no rugido, as patas da frente se cravam mais abertas
		m[name] = CF((if name == "BracoD" then 0.28 else -0.28) * roar * k, 0, -0.1 * roar * k) * m[name]
	end
end

--------------------------------------------------------------------------------
-- A CENA
--------------------------------------------------------------------------------
-- `home` = quadro no chão, virado para onde ele olha
local function shots(home: CFrame, skip: number): { CameraCine.Shot }
	local function at(x: number, y: number, z: number): Vector3
		return home * V(x, y, z)
	end
	local function glide(a: Vector3, b: Vector3, la: Vector3, lb: Vector3): (u: number) -> (Vector3, Vector3)
		return function(u)
			local q = ease(u)
			return at(0, 0, 0) + home:VectorToWorldSpace(a:Lerp(b, q)), at(0, 0, 0) + home:VectorToWorldSpace(la:Lerp(lb, q))
		end
	end
	local function orbit(a0: number, a1: number, r0: number, r1: number, h0: number, h1: number, look: number): (u: number) -> (Vector3, Vector3)
		return function(u)
			local a, r = math.rad(a0 + (a1 - a0) * u), r0 + (r1 - r0) * u
			return at(math.sin(a) * r, h0 + (h1 - h0) * ease(u), -math.cos(a) * r), at(0, look, 0)
		end
	end
	local zero = home.Position
	local list: { CameraCine.Shot } = {
		{ At = 0, Eye = zero, Look = zero, Fov = 58, Roll = -5, Cut = true, Move = orbit(62, 18, 10, 7.4, 3.4, 0.9, 2.1) },
		{ At = 1.5, Eye = zero, Look = zero, Fov = 40, Cut = true, Move = glide(V(0.4, 1, -5.6), V(0.1, 1.1, -4.6), V(0, 1.8, -1), V(0, 1.8, -1)) },
		{ At = 3.3, Eye = zero, Look = zero, Fov = 66, Roll = 4, Cut = true, Move = orbit(-35, -125, 17, 13, 1.6, 6, 3.4) },
		{ At = 4.42, Eye = zero, Look = zero, Fov = 62, Roll = -7, Cut = true, Move = glide(V(4, 0.8, -6), V(3.7, 0.9, -5.6), V(1, 1.4, -1), V(1.1, 0.7, -1.4)) },
		{ At = 5.2, Eye = zero, Look = zero, Fov = 60, Cut = true, Move = glide(V(-6.5, 1.5, 8), V(6, 9.5, 13), V(0, 2.4, 1), V(0, 3.6, 2.4)) },
		{ At = 6.72, Eye = zero, Look = zero, Fov = 44, Roll = 3, Cut = true, Move = glide(V(-2, 1.3, -6.4), V(-0.8, 1.5, -5.2), V(0, 1.7, -1.6), V(0, 2.1, -1.6)) },
		{ At = 7.36, Eye = zero, Look = zero, Fov = 72, Roll = -4, Cut = true, Move = glide(V(2.8, 0.9, -10.5), V(4.2, 2, -15.5), V(0, 2.8, 0), V(0, 3.6, 0)) },
		{ At = 8.6, Eye = at(4.2, 2, -15.5), Look = at(0, 3.6, 0), Fov = 70, Cut = true },
	}
	for _, s in ipairs(list) do
		s.At -= skip
	end
	list[1].At = 0
	return list
end

-- `time` = quanto falta para o modo começar, pela hora do servidor
function CenaQuatroCaudas.play(who: Player, root: BasePart, time: number)
	local model = root.Parent
	if not model or not model:IsA("Model") then
		return
	end
	local mine = who == Players.LocalPlayer
	local skip = math.max(0, CenaQuatroCaudas.Time - time)
	local born = os.clock() - skip
	local ground = root.Position + kit.GROUND
	local ahead = root.CFrame.LookVector * K.FLAT
	ahead = if ahead.Magnitude > 0.05 then ahead.Unit else V(0, 0, -1)
	local home = CFrame.lookAt(ground, ground + ahead)
	local soil = kit.soil(ground).color
	local function sound(name: string, volume: number, speed: number)
		Audio.play(name, volume, speed, if mine then nil else ground)
	end
	local function jolt(power: number, last: number)
		if mine then
			CameraCine.shake(power, last)
			CameraCine.earthquake(power, last)
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local function alive(): boolean
		return who.Parent ~= nil and who.Character == model and root.Parent ~= nil and (not hum or hum.Health > 0) and (who:GetAttribute("QuatroCaudasCarga") ~= 0 or who:GetAttribute("QuatroCaudas") == true)
	end
	local calm = Ajustes.calm()
	local view = if mine then screen(model, calm) else nil
	local owner = -1
	if mine and not calm and time > 3 then
		CameraCine.play(shots(home, skip), time + 0.2)
		owner = CameraCine.Owner
	end

	local plan: { { at: number, run: () -> () } } = {
		{ at = 0, run = function()
			HeroMoves.play(model, function(t) return falling(t + skip) end, CenaQuatroCaudas.Body + 0.3 - skip, true, "ModoSabio")
			sound("RegenteCarga", 0.6, 0.7)
			K.swarm({ n = K.many(40), mesh = "Esfera", size = function(i) return 0.14 + i % 5 * 0.09 end, life = 3.4, color = function(i) return if i % 5 == 0 then HEAT elseif i % 2 == 0 then RED else GORE end,
				scale = function(t) return math.min(1, t * 3) end, at = function(i, t)
					local up = (i * 0.618 + t * 2.6) % 1 -- as bolhas nascem no chão e sobem coladas no corpo
					return CF(ground) * ANG(0, i * i * 0.73 + t * 3, 0) * CF((3.6 - 1.9 * up) * (1.15 - 0.4 * t), up * 5 - 0.4, 0)
				end })
			K.swarm({ n = K.many(16), mesh = "Rocha", size = function(i) return 0.3 + i % 4 * 0.17 end, life = 7.4, matte = true, color = soil:Lerp(K.BLACK, 0.35), scale = function(t)
				return math.min(1, t * 9) * (1 - clamp((t - 0.97) / 0.03, 0, 1))
			end, at = function(i, t) -- as pedras se soltam do chão e ficam boiando até o rugido
				local s = t * 7.4
				local lift = ease((s - 0.5 - i % 5 * 0.22) / 2.6) * (1.6 + i % 6 * 0.9) + 0.2 * sin(s * 1.6 + i)
				return CF(home * K.polar(math.rad(-25 + i * 14.5) + s * 0.03, 7.5 + i % 4 * 1.5, lift - 0.3)) * ANG(s * 0.7 + i, s * 0.5, i)
			end })
		end },
		{ at = 0.92, run = function() -- as mãos batem no chão
			kit.cracks(ground, 8, RED, 8, 6)
			kit.debris(ground, 2, 6, 18, 0.7)
			sound("Slam", 0.4, 1.15)
			jolt(0.5, 0.3)
		end },
		{ at = 1.3, run = function() sound("FeraBate", 0.35, 0.55) end },
		{ at = 1.62, run = function() sound("FeraBate", 0.45, 0.55) end },
		{ at = 1.95, run = function() sound("FeraBate", 0.55, 0.6) end },
		{ at = 2.26, run = function() sound("OlhoAtiva", 0.8, 0.75) end },
		{ at = 2.6, run = function() sound("FeraBate", 0.7, 0.65) end },
		{ at = 3.06, run = function() sound("Lamina", 0.7, 0.7) end },
		{ at = CenaQuatroCaudas.Body, run = function() -- o casulo
			sound("Fogo", 1, 0.75)
			sound("Blast", 0.7, 1.1)
			jolt(1.3, 0.6)
			local middle = ground + V(0, 2.2, 0)
			kit.flash(middle, HEAT, 5)
			VfxGolpes.hit("FogoGrande", CF(middle), 17, RED)
			kit.groundRing(ground + V(0, 0.3, 0), HEAT, 24, 0.5, 1.8)
			kit.debris(ground, 5, 12, 40, 1.2)
			Formas.windDome(middle, 9, 10, 0.4, WHITE, 0.6)
			local shell = CenaQuatroCaudas.Hatch - (os.clock() - born)
			if shell > 0.3 then
				local boil = VfxEstouroRubro.ball(middle, 3.3, shell, INK, GORE, RED, 0.02)
				task.spawn(Formas.animate, shell + 0.1, function(t)
					boil(t * (shell + 0.1))
				end)
				for n = 0, 2 do -- fios de luz giram em volta dele, cada vez mais apertados
					task.delay(n * 0.36, Formas.swirl, CF(middle) * ANG(0.5 - n * 0.5, 0, 0.35 * n), 5.4 - n * 0.6, 4, 0.3, if n == 1 then HEAT else RED, 0.7)
				end
			end
			if QuatroCaudas.wear(model) and alive() then
				local late = os.clock() - born
				QuatroCaudas.act(model, { Time = CenaQuatroCaudas.Time - late, mold = function(t, m, k) mold(late + t, m, k) end, grow = function(i, t)
					local q = clamp((late + t - BORN[i]) / 0.42, 0, 1)
					return 1 - (1 - q) ^ 3
				end, face = function(t)
					local s = late + t - 7
					return if s < 0 or s > 0.06 and s < 0.13 then 0 else 1 -- pisca uma vez e fica
				end })
				HeroMoves.stop(model, "ModoSabio")
			elseif not alive() then
				QuatroCaudas.drop(model)
			end
		end },
		{ at = CenaQuatroCaudas.Hatch, run = function()
			sound("Break", 0.8, 0.8)
			jolt(0.8, 0.25)
			Formas.spikes(ground + V(0, 2.2, 0), RED, 9, 1.5, 9, 0.6, 0.3)
			K.swarm({ n = K.many(30), mesh = "Esfera", size = function(i) return 0.3 + i % 5 * 0.2 end, life = 0.8, color = function(i) return if i % 4 == 0 then HEAT elseif i % 2 == 0 then RED else GORE end, -- os pedaços do casulo
				scale = function(t) return 1 - t * t end, at = function(i, t)
					local y = 1 - (i - 0.5) / 30 * 1.6
					local flat, s = sqrt(math.max(0, 1 - y * y)), K.out(t)
					return CF(ground + V(0, 2.2 - 5 * t * t, 0) + K.polar(i * 2.4, flat * (3.2 + 7 * s), y * (3.2 + 5 * s)))
				end })
		end },
		{ at = 4.72, run = function() -- a pata
			local spot = home * V(1.5, 0, -1.6)
			sound("Slam", 1, 0.8)
			sound("FeraPedra", 0.9, 0.9)
			jolt(1.8, 0.5)
			kit.cracks(spot, 15, RED, 13, 3.6)
			kit.debris(spot, 3, 16, 46, 1.3)
		end },
		{ at = 6.98, run = function()
			sound("OlhoAtiva", 0.7, 1.1)
		end },
		{ at = CenaQuatroCaudas.Roar, run = function() -- o rugido
			local mouth, wave = home * V(0, 2.6, -2.4), ground + V(0, 0.3, 0)
			sound("RugidoRaposa", 1.1, 1.2)
			sound("Impact", 0.8, 0.7)
			jolt(2.2, 1.1)
			kit.groundRing(wave, WHITE, 34, 0.6, 2.2)
			kit.groundRing(wave, RED, 22, 0.8, 1.6)
			kit.cracks(ground, 20, RED, 14, 3)
			kit.debris(ground, 6, 20, 60, 1.6)
			kit.dust(home * V(0, 0, 9), 12, soil) -- a poeira sobe atrás dela, para o rosto continuar à vista
			Formas.windDome(ground + V(0, 1, 0), 15, 14, 0.7, WHITE, 0.7)
			Formas.spikes(mouth, INK, 12, 1.6, 15, 0.8, 0.5)
			Formas.spikes(mouth, RED, 10, 1.4, 11, 0.7, 0.4)
			for n = 0, 2 do -- o som da boca: três anéis para a frente
				task.delay(n * 0.14, kit.ring, CF(mouth) * home.Rotation * ANG(math.rad(80), 0, 0), WHITE, 1, 9 + n * 3, 0.5, 0.35)
			end
			kit.embers(ground + V(0, 2, 0), HEAT, 30, 34, 8)
		end },
	}
	for i, at in ipairs(BORN) do -- as caudas
		table.insert(plan, { at = at, run = function()
			sound("CorteAr", 1, 0.55)
			sound("Vento", 0.5, 1.1)
			jolt(0.6, 0.22)
			local base = home * V(if i <= 2 then 0.5 else -0.5, 2.1, 1.5)
			Formas.spikes(base, if i % 2 == 0 then RED else INK, 7, 0.5, 6, 0.5, 0.3)
			kit.embers(base, HEAT, 10, 16, 6)
		end })
	end
	table.sort(plan, function(a, b) return a.at < b.at end)
	local nextAt = 1
	while true do
		local t = os.clock() - born
		if t >= CenaQuatroCaudas.Time or not alive() then
			break
		end
		while plan[nextAt] and t >= plan[nextAt].at do
			if t - plan[nextAt].at < 0.5 or plan[nextAt].at == CenaQuatroCaudas.Body or nextAt == 1 then -- quem chegou no meio não ouve tudo de uma vez
				task.spawn(plan[nextAt].run)
			end
			nextAt += 1
		end
		if view then
			view.step(t)
		end
		task.wait()
	end
	if view then
		view.done()
	end
	if not alive() and owner == CameraCine.Owner and CameraCine.Active then
		CameraCine.stop()
		local cam = workspace.CurrentCamera
		if cam then
			cam.FieldOfView = CameraCine.RestFov
		end
	end
end

return CenaQuatroCaudas
