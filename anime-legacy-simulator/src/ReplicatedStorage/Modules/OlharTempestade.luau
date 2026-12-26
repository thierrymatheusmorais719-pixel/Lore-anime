--!strict
-- OlharTempestade (ModuleScript) — ReplicatedStorage > Modules > OlharTempestade
-- Os DOIS OLHOS antes de o Vigia da Tempestade nascer: o rosto na sombra, as pálpebras abrem, a íris preta fica vermelha com três gotas, gira
-- cada vez mais depressa e, no estalo, vira a estrela de seis lâminas (desenho original deste jogo). A câmera mergulha neles e a cena 3D começa.
-- Tudo é pintado aqui mesmo com EditableImage: nada para subir no Roblox. Sem imagens liberadas, ficam discos e faixas. Só no CLIENTE.

local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local OlharTempestade = {}
OlharTempestade.Open = 0.42 -- segundo em que as pálpebras abrem
OlharTempestade.Red = 0.82 -- a íris fica vermelha
OlharTempestade.Snap = 1.72 -- o estalo: a estrela se abre
OlharTempestade.Time = 2.6 -- a cena inteira

local rgb = Color3.fromRGB
local exp, sin, cos, abs, max, clamp, sqrt = math.exp, math.sin, math.cos, math.abs, math.max, math.clamp, math.sqrt
local SKIN, LID, INK, HAIR = { 92, 70, 92 }, { 47, 34, 53 }, { 10, 6, 12 }, { 15, 13, 26 } -- pele na sombra, pálpebra, traço e cabelo
local BAND = 16 / 7 -- a faixa do rosto: 16 de largura por 7 de altura
local EYE = { x = 3.3, y = -0.35, half = 2.1 } -- centro e meia largura de cada olho, nas medidas da faixa

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

--------------------------------------------------------------------------------
-- PINTURA. Medidas de um olho: u = -1 no canto de dentro, 1 no de fora; v para cima
--------------------------------------------------------------------------------
type Paint = (x: number, y: number, px: number) -> (number, number, number, number) -- vermelho, verde, azul (0 a 255) e força (0 a 1)
local function upper(u: number): number
	return -0.05 + 0.25 * u + 0.53 * (1 - abs(u) ^ 2.3) * (1 + 0.2 * u)
end
local function lower(u: number): number
	return -0.05 + 0.25 * u - 0.37 * (1 - abs(u) ^ 2.1) * (1 - 0.12 * u)
end
local function lash(u: number): number -- grossura do traço de cima: cresce até o canto de fora
	return 0.07 + 0.07 * smooth((u + 1) / 2)
end

-- pálpebra de cima: cobre tudo acima da curva; traço grosso na beira, dobra fina e a sombra que cai no olho
local function lidUp(u: number, v: number, px: number): (number, number, number, number)
	local edge = upper(clamp(u, -1, 1)) + (if u > 1 then (u - 1) * 0.5 elseif u < -1 then (u + 1) * 0.5 else 0)
	local d = v - edge
	local wing = if abs(u) > 1 then max(0, 1 - (abs(u) - 1) / (if u > 0 then 0.2 else 0.08)) else 1
	local thick = lash(clamp(u, -1, 1)) * wing
	if abs(u) <= 1 and d < 0 then
		return INK[1], INK[2], INK[3], clamp(1 + d / px, 0, 1) + (1 - clamp(1 + d / px, 0, 1)) * 0.62 * clamp(1 + d / 0.24, 0, 1) ^ 1.6
	end
	local line = clamp((thick - abs(d)) / px + 0.5, 0, 1)
	local fold = clamp((0.016 - abs(d - 0.24 - 0.04 * u)) / px + 0.5, 0, 1) * smooth((1.02 - abs(u)) / 0.3) * 0.75
	local lit = 1 + 0.16 * smooth((d - thick) / 0.1) * smooth(1 - (d - 0.1) / 0.16) -- um fio de luz em cima do traço
	local k = max(line, fold)
	return LID[1] * lit * (1 - k) + INK[1] * k, LID[2] * lit * (1 - k) + INK[2] * k, LID[3] * lit * (1 - k) + INK[3] * k, 1
end
local function lidLow(u: number, v: number, px: number): (number, number, number, number)
	local d = lower(clamp(u, -1, 1)) + (if u > 1 then (u - 1) * 0.2 elseif u < -1 then (u + 1) * 0.2 else 0) - v
	if d < 0 then
		return INK[1], INK[2], INK[3], clamp(1 + d / px, 0, 1)
	end
	local line = clamp((0.034 + 0.02 * u - d) / px + 0.5, 0, 1) * smooth((1.06 - abs(u)) / 0.1)
	local bag = clamp((0.013 - abs(d - 0.2 + 0.05 * u)) / px + 0.5, 0, 1) * smooth((0.8 - abs(u - 0.05)) / 0.5) * 0.55
	local k = max(line, bag)
	return LID[1] * (1 - k) + INK[1] * k, LID[2] * (1 - k) + INK[2] * k, LID[3] * (1 - k) + INK[3] * k, 1
end

type Kind = "Negra" | "Gotas" | "Estrela"
-- tinta preta no ponto da íris (-1 a 1)?
local function ink(x: number, y: number, kind: Kind): boolean
	local r, a = sqrt(x * x + y * y), math.atan2(y, x)
	if r > 0.93 then
		return true
	elseif kind == "Negra" then
		return r < 0.36
	elseif kind == "Gotas" then -- três gotas de rabo curvo em volta da pupila
		if r < 0.2 then
			return true
		end
		for k = 0, 2 do
			local at = k * 2 * math.pi / 3
			if (x - cos(at) * 0.56) ^ 2 + (y - sin(at) * 0.56) ^ 2 < 0.135 ^ 2 then
				return true
			end
			local behind = (a - at) % (2 * math.pi) -- o rabo segue a volta e afina
			if behind < 0.95 and abs(r - 0.6 - 0.13 * behind) < 0.1 * (1 - behind / 0.95) then
				return true
			end
		end
		return false
	end
	-- ESTRELA: seis lâminas tortas saem de um disco preto, com uma fenda vermelha no meio de cada uma, e um sol miúdo dentro da pupila
	if r < 0.075 then
		return true
	end
	local slice = math.pi / 3
	local turn = (a + r * 0.62) % slice - slice / 2
	if r < 0.36 then
		return r > 0.12 + 0.15 * max(0, 1 - abs(turn) / 0.34) -- o miolo: seis pontas vermelhas
	end
	local side = abs(turn) * r -- distância até o meio da lâmina
	local tip = clamp((0.9 - r) / 0.56, 0, 1)
	local body = 0.25 * tip ^ 0.75 * (0.7 + 0.62 * sin(clamp((r - 0.34) / 0.56, 0, 1) * math.pi))
	if side < body then
		return not (r > 0.46 and r < 0.74 and side < 0.03 * sin((r - 0.46) / 0.28 * math.pi)) -- a fenda
	end
	return false
end
-- fibras finas do centro para a borda, claras no meio e escuras no fim
local function flesh(x: number, y: number, kind: Kind): (number, number, number)
	local r, a = sqrt(x * x + y * y), math.atan2(y, x)
	local thread = 0.5 + 0.5 * sin(a * 52 + sin(a * 7) * 3) * sin(a * 21 - r * 8)
	local light = clamp(1.15 - abs(r - 0.55) * 1.25, 0, 1) * (0.78 + 0.22 * thread)
	if kind == "Negra" then
		return 14 + 40 * light, 12 + 34 * light, 20 + 46 * light
	end
	local hot = max(0, light - 0.8) * 1.5
	return 96 + 142 * light, 2 + 14 * light + 90 * hot, 10 + 18 * light + 60 * hot
end
local function irisOf(kind: Kind): Paint
	return function(x, y, px)
		local dark, alpha = 0, 0
		for s = 0, 3 do -- quatro amostras por ponto: borda lisa
			local sx, sy = (x + ((s % 2) * 0.5 - 0.25) * px) * 1.02, (y + ((s // 2) * 0.5 - 0.25) * px) * 1.02
			if sx * sx + sy * sy < 1 then
				alpha += 0.25
				dark += if ink(sx, sy, kind) then 0.25 else 0
			end
		end
		if alpha == 0 then
			return 0, 0, 0, 0
		end
		local r, g, b = flesh(x, y, kind)
		local k = dark / alpha
		return r * (1 - k) + 8 * k, g * (1 - k) + 3 * k, b * (1 - k) + 8 * k, alpha
	end
end
-- parado por cima da íris: a sombra da pálpebra e os reflexos. O desenho gira por baixo deles
local function gloss(x: number, y: number, px: number): (number, number, number, number)
	local r = sqrt(x * x + y * y)
	local a = ((x + 0.36) / 0.2) ^ 2 + ((y - 0.34) / 0.13) ^ 2
	local b = ((x - 0.4) / 0.085) ^ 2 + ((y + 0.42) / 0.06) ^ 2
	local shine = max(clamp((1 - a) / (px * 6) + 0.5, 0, 1) * 0.9, clamp((1 - b) / (px * 12) + 0.5, 0, 1) * 0.6)
	if shine > 0 then
		return 255, 236, 240, shine * (if r < 1 then 1 else 0)
	end
	return 6, 0, 8, if r < 1 then 0.5 * smooth((y - 0.1) / 0.75) else 0
end
-- brilho redondo macio
local function glow(x: number, y: number): (number, number, number, number)
	local r = sqrt(x * x + y * y)
	return 255, 255, 255, max(0, 1 - r) ^ 2.2
end

-- mechas do cabelo: raiz no alto, ponta, meia largura e curva
local LOCKS = {
	{ -8.6, -7.0, -4.2, 1.7, 1.2 }, { 8.6, 7.1, -4.4, 1.7, 1.2 }, { -7.2, -5.6, -1.1, 1.15, 2 }, { 7.2, 5.9, -0.6, 1.1, 2 }, { -5.9, -4.6, 1.0, 1.1, 1.7 }, { 5.7, 4.9, 1.2, 1.1, 1.7 },
	{ -3.2, -1.15, -0.5, 0.95, 1.4 }, { -2.4, -0.1, 1.15, 0.9, 1.4 }, { 3.7, 1.9, 0.75, 1.0, 1.6 }, { 1.4, 0.75, 2.0, 0.85, 1.4 }, { -4.6, -3.3, 1.9, 0.95, 1.6 }, { 4.7, 3.5, 2.1, 0.9, 1.5 }, { 0.2, -0.6, 2.5, 0.9, 1.3 },
}
-- o rosto na sombra, com um buraco macio onde ficam os olhos. X de -8 a 8, Y de -3,5 a 3,5
local function face(x: number, y: number, px: number): (number, number, number, number)
	local side = abs(x)
	local u, v = (side - EYE.x) / EYE.half, (y - EYE.y) / EYE.half
	local ring = sqrt((u / 1.19) ^ 2 + (v / 0.94) ^ 2)
	-- pele em dois tons chapados, como desenho animado, com a luz roxa que vem de baixo
	local shade = 1 - 0.4 * smooth((side - 4.6) / 2.6) - 0.22 * smooth((y - 0.4) / 2)
	shade += 0.24 * clamp((0.36 - abs(x + 0.1) - 0.1 * (y + 1)) / px * 0.25 + 0.5, 0, 1) * smooth((0.9 - y) / 0.6) -- o osso do nariz
	shade -= 0.34 * clamp((0.42 - abs(x - 0.72 + 0.12 * y)) / px * 0.2 + 0.5, 0, 1) * smooth((0.7 - y) / 0.5) -- e a sombra ao lado dele
	local low = smooth((-1.2 - y) / 2.4)
	local r, g, b = SKIN[1] * shade + 34 * low, SKIN[2] * shade + 6 * low, SKIN[3] * shade + 62 * low
	local deep = smooth((1.62 - ring) / 0.52) -- a cova do olho: no buraco a cor é igual à da pálpebra
	r, g, b = r + (LID[1] - r) * deep, g + (LID[2] - g) * deep, b + (LID[3] - b) * deep
	local alpha = smooth((ring - 0.97) / 0.06)
	-- sobrancelha: lâmina preta que desce até o nariz
	local t = (side - 0.95) / 4.5
	local bow = 0.62 + 1.62 * clamp(t, 0, 1) ^ 0.82
	local thick = 0.27 * smooth((t + 0.05) / 0.12) * clamp(1.02 - t, 0, 1) ^ 0.55
	local brow = if t > -0.05 and t < 1.02 then clamp((thick - abs(y - bow)) / px + 0.5, 0, 1) else 0
	-- vincos de raiva entre as sobrancelhas
	local crease = clamp((0.05 - abs(side - 0.42 - 0.16 * (y - 0.9))) / px + 0.5, 0, 1) * smooth((0.55 - abs(y - 1)) / 0.35) * 0.7
	local k = max(brow, crease)
	r, g, b, alpha = r * (1 - k) + INK[1] * k, g * (1 - k) + INK[2] * k, b * (1 - k) + INK[3] * k, max(alpha, k)
	-- cabelo por cima de tudo, com fios de luz roxa
	for _, l in ipairs(LOCKS) do
		local down = (3.9 - y) / (3.9 - l[3])
		if down < 1 then
			local mid = l[1] + (l[2] - l[1]) * down ^ l[5]
			local off = (x - mid) / (l[4] * (1 - down) ^ 0.75 + 0.001)
			local wide = l[4] * (1 - down) ^ 0.75
			local on = clamp((wide - abs(x - mid)) / px + 0.5, 0, 1)
			if on > 0 then
				local strand = smooth((sin(off * 9 + l[1]) - 0.72) / 0.28) * 0.5 + smooth((abs(off) - 0.86) / 0.1) * 0.55 * (if off * x < 0 then 1 else 0.25)
				r += (HAIR[1] + 48 * strand - r) * on
				g += (HAIR[2] + 34 * strand - g) * on
				b += (HAIR[3] + 92 * strand - b) * on
				alpha = max(alpha, on)
			end
		end
	end
	local dim = 1 - 0.55 * smooth((side - 5.2) / 2.8)
	return r * dim, g * dim, b * dim, alpha
end

local images: { [string]: Content } = {}
local state = "vazio" -- vazio, pintando, pronto, falhou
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
function OlharTempestade.preload()
	if state ~= "vazio" then
		return
	end
	state = "pintando"
	state = if pcall(function()
			paint("Rosto", 896, 392, { -8, 8, -3.5, 3.5 }, face)
			paint("CimaD", 280, 360, { -1.25, 1.25, -1.1, 2.12 }, lidUp, "CimaE")
			paint("BaixoD", 280, 202, { -1.25, 1.25, -1.3, 0.5 }, lidLow, "BaixoE")
			paint("Negra", 220, 220, { -1, 1, -1, 1 }, irisOf("Negra"))
			paint("Gotas", 220, 220, { -1, 1, -1, 1 }, irisOf("Gotas"))
			paint("Estrela", 320, 320, { -1, 1, -1, 1 }, irisOf("Estrela"))
			paint("Reflexo", 160, 160, { -1, 1, -1, 1 }, gloss)
			paint("Brilho", 96, 96, { -1, 1, -1, 1 }, glow)
		end)
		then "pronto"
		else "falhou"
end
function OlharTempestade.ready(): boolean
	return state == "pronto"
end

--------------------------------------------------------------------------------
-- A CENA
--------------------------------------------------------------------------------
local function frame(parent: Instance, color: Color3, clear: number, order: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel, f.ZIndex = color, clear, 0, order
	f.Parent = parent
	return f
end
local function picture(parent: Instance, name: string, order: number, plain: Color3?): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name = name
	l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	l.BackgroundTransparency, l.BorderSizePixel, l.ZIndex = 1, 0, order
	if images[name] then
		l.ImageContent = images[name]
	elseif plain then -- sem imagens: um bloco da mesma cor
		l.BackgroundTransparency, l.BackgroundColor3 = 0, plain
	end
	l.Parent = parent
	return l
end
local function round(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = parent
end

type Eye = { box: Frame, iris: Frame, plain: ImageLabel, drops: ImageLabel, star: ImageLabel, up: ImageLabel, low: ImageLabel, halo: ImageLabel, ripple: Frame, line: UIStroke }
local OPEN = 2.2 -- altura da janela do olho, em meias larguras
local function eye(band: Frame, side: number): Eye
	local box = frame(band, rgb(206, 198, 212), 0, 2) -- o branco do olho
	box.Name = if side > 0 then "OlhoD" else "OlhoE"
	box.ClipsDescendants = true
	box.Position = UDim2.fromScale(0.5 + side * EYE.x / 16, 0.5 - EYE.y / 7)
	box.Size = UDim2.fromScale(2.5 * EYE.half / 16, OPEN * EYE.half / 7)
	local iris = frame(box, rgb(0, 0, 0), 1, 3)
	iris.Name = "Iris"
	iris.Position = UDim2.fromScale(0.5 - side * 0.03, 0.47)
	iris.Size = UDim2.fromScale(1.08 / 2.5, 1.08 / OPEN)
	local list = {}
	for i, name in ipairs({ "Negra", "Gotas", "Estrela" }) do
		local l = picture(iris, name, 3 + i, if i == 1 then rgb(30, 24, 36) else rgb(214, 16, 30))
		if not images[name] then
			round(l)
			local pupil = frame(l, rgb(8, 3, 8), 0, 3 + i)
			pupil.Size = UDim2.fromScale(0.4, 0.4)
			round(pupil)
		end
		list[i] = l
	end
	list[2].Visible, list[3].Visible = false, false
	if images.Reflexo then
		picture(iris, "Reflexo", 8)
	end
	local mark = if side > 0 then "D" else "E"
	local up, low = picture(box, "Cima" .. mark, 10, rgb(LID[1], LID[2], LID[3])), picture(box, "Baixo" .. mark, 11, rgb(LID[1], LID[2], LID[3]))
	up.AnchorPoint, up.Size = Vector2.new(0.5, 0), UDim2.fromScale(1, 3.22 / OPEN)
	low.AnchorPoint, low.Size = Vector2.new(0.5, 1), UDim2.fromScale(1, 1.8 / OPEN)
	local halo = picture(band, "Brilho", 14)
	halo.Position, halo.ImageColor3, halo.ImageTransparency = box.Position, rgb(255, 30, 40), 1
	halo.Size = UDim2.fromScale(0.44, 0.44 * BAND)
	local ripple = frame(band, rgb(0, 0, 0), 1, 15)
	ripple.Position = box.Position
	round(ripple)
	local line = Instance.new("UIStroke")
	line.Color, line.Thickness, line.Transparency = rgb(255, 96, 90), 4, 1
	line.Parent = ripple
	return { box = box, iris = iris, plain = list[1], drops = list[2], star = list[3], up = up, low = low, halo = halo, ripple = ripple, line = line }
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
	local dark = frame(gui, rgb(5, 2, 8), 1, 1)
	local hold = frame(gui, rgb(0, 0, 0), 1, 1) -- mantém a faixa 16:7 em qualquer tela
	local shape = Instance.new("UIAspectRatioConstraint")
	shape.AspectRatio, shape.AspectType, shape.DominantAxis = BAND, Enum.AspectType.ScaleWithParentSize, Enum.DominantAxis.Width
	shape.Parent = hold
	local band = frame(hold, rgb(LID[1], LID[2], LID[3]), 0, 1)
	band.Name = "Faixa"
	local eyes = { eye(band, -1), eye(band, 1) }
	picture(band, "Rosto", 12)
	local fire = frame(band, rgb(140, 70, 255), 0, 13) -- a luz roxa que sobe: ele já está vindo
	fire.AnchorPoint, fire.Position, fire.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.fromScale(1, 0.6)
	local fade = Instance.new("UIGradient")
	fade.Rotation, fade.Transparency = 90, NumberSequence.new(1, 0.25)
	fade.Parent = fire
	local sparks: { { f: Frame, x: number, speed: number, phase: number } } = {}
	for i = 1, 16 do -- brasas roxas subindo
		local f = frame(band, if i % 3 == 0 then rgb(236, 220, 255) else rgb(168, 104, 255), 1, 16)
		f.Size, f.Rotation = UDim2.fromScale(0.004 + 0.003 * (i % 3), (0.004 + 0.003 * (i % 3)) * BAND * 1.8), 45
		sparks[i] = { f = f, x = (i * 0.381) % 1, speed = 0.45 + 0.35 * ((i * 0.617) % 1), phase = (i * 0.271) % 1 }
	end
	local flash = frame(gui, rgb(255, 255, 255), 1, 30)
	local cover = frame(gui, rgb(5, 2, 8), 0, 31) -- entra e sai no preto
	gui.Parent = home

	local calm = GuiService.ReducedMotionEnabled
	local Open, Red, Snap, Time = OlharTempestade.Open, OlharTempestade.Red, OlharTempestade.Snap, OlharTempestade.Time
	local spin, before = 0, started
	while gui.Parent and mine == playing do
		local now = os.clock()
		local t, dt = now - started, now - before
		before = now
		if t >= Time then
			break
		end
		cover.BackgroundTransparency = clamp((t - 0.06) / 0.22, 0, 1)
		dark.BackgroundTransparency = 0
		-- pálpebras: fechadas, um tremor, e abrem de uma vez; no estalo arregalam
		local open = if t < Open then 0.06 * smooth((t - Open + 0.16) / 0.1) else 1 - exp(-(t - Open) * 16)
		local after = t - Snap
		local wide = if after > 0 then 0.03 * (1 - exp(-after * 20)) else 0
		local red = smooth((t - Red) / 0.14)
		-- gira devagar, dispara até o estalo e depois freia
		local speed = if t < Red + 0.1 then 0 elseif after < 0 then 1700 * ((t - Red - 0.1) / (Snap - Red - 0.1)) ^ 2 else 40 + 760 * exp(-after * 5)
		spin += speed * (if calm then 0.2 else 1) * dt
		local pulse = 0.5 + 0.5 * sin(t * 27)
		for i, e in ipairs(eyes) do
			local side = i * 2 - 3
			e.up.Position = UDim2.fromScale(0.5, -(2.12 - OPEN / 2) / OPEN + (1 - open - wide) * 1.25 / OPEN)
			e.low.Position = UDim2.fromScale(0.5, 1 + 0.2 / OPEN - (1 - open - wide) * 0.16 / OPEN)
			e.plain.Visible, e.drops.Visible, e.star.Visible = red < 1 and after < 0, red > 0 and after < 0, after >= 0
			e.drops.ImageTransparency = 1 - red
			e.drops.Rotation, e.star.Rotation = side * spin, side * spin
			local pop = if after > 0 and not calm then 1 + 0.24 * exp(-after * 9) else 1
			e.iris.Size = UDim2.fromScale(1.08 / 2.5 * pop, 1.08 / OPEN * pop)
			e.halo.ImageTransparency = 1 - red * (if after > 0 then 0.2 + 0.6 * exp(-after * 6) else 0.14 + 0.06 * pulse) * open
			if after > 0 then -- onda de luz que sai de cada olho
				local grow = 0.12 + after * 1.5
				e.ripple.Size = UDim2.fromScale(grow, grow * BAND)
				e.line.Transparency = clamp(0.1 + after * 2.6, 0, 1)
			end
		end
		local power = 0.2 * red + (if after > 0 then 0.55 else 0)
		fire.BackgroundTransparency = 1 - power * (0.85 + 0.15 * pulse)
		for _, s in ipairs(sparks) do
			local u = (t * s.speed + s.phase) % 1
			s.f.Position = UDim2.fromScale(s.x + 0.012 * sin(t * 5 + s.phase * 9), 1.02 - u * 0.95)
			s.f.BackgroundTransparency = 1 - (if after > 0 then 0.95 else 0.5 * red) * sin(u * math.pi)
		end
		-- a câmera chega perto devagar, treme no giro e mergulha no fim
		local dive = smooth((t - Time + 0.34) / 0.34)
		local close = 1.02 + 0.07 * t / Time + (if after > 0 and not calm then 0.05 * exp(-after * 7) else 0) + dive * dive * (if calm then 0.2 else 1.5)
		local jolt = if calm then 0 else (if after > 0 then 0.012 * exp(-after * 6) else 0.0035 * clamp((t - Red) / (Snap - Red), 0, 1) ^ 2)
		band.Size = UDim2.fromScale(close, close)
		band.Position = UDim2.fromScale(0.5 + sin(now * 71) * jolt, 0.5 + sin(now * 57 + 1) * jolt * BAND)
		flash.BackgroundColor3 = if after < 0.3 then rgb(255, 200, 200) else rgb(214, 184, 255)
		flash.BackgroundTransparency = 1 - max(if after > 0 then 0.7 * exp(-after * 13) else 0, dive ^ 3)
		task.wait()
	end
	-- o clarão roxo se desfaz por cima da cena 3D, que já começou
	if gui.Parent and mine == playing then
		hold.Visible, dark.Visible = false, false
		local t0 = os.clock()
		while gui.Parent and mine == playing and os.clock() - t0 < 0.35 do
			flash.BackgroundTransparency = clamp((os.clock() - t0) / 0.35, 0, 1)
			task.wait()
		end
	end
	gui:Destroy()
end

return OlharTempestade
