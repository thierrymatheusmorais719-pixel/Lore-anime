--!strict
-- OlharTempestade (ModuleScript) — ReplicatedStorage > Modules > OlharTempestade
-- O DESPERTAR DO OLHAR, antes de o Vigia da Tempestade nascer. Em ordem: olhos fechados, de perto; as mãos vão ao rosto e uma fumaça preta e
-- vermelha sobe; o corpo se encolhe e a fumaça estoura em duas asas; de pé, os traços de dois olhos se desenham dos lados da tela; eles abrem
-- de uma vez, com a estrela de seis lâminas (desenho original deste jogo); por fim o rosto de quem chamou, com os olhos acesos.
-- Aqui ficam o que é pintado na tela (`scene`), o rosto (`mask`) e a pose do corpo (`pose`). A fumaça e a câmera estão na VigiaChegada.
-- Tudo é pintado com EditableImage: nada para subir no Roblox. Sem imagens liberadas ficam só as cores na tela. Só no CLIENTE.

local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local OlharTempestade = {}
OlharTempestade.Hands = 0.75 -- segundo em que as mãos chegam ao rosto
OlharTempestade.Curl = 2.1 -- encolhe
OlharTempestade.Burst = 2.75 -- a fumaça estoura
OlharTempestade.Lines = 3.4 -- os traços aparecem
OlharTempestade.Open = 4.05 -- os olhos abrem
OlharTempestade.Fade = 5.1 -- somem, e a câmera vai para o rosto
OlharTempestade.Time = 6.1 -- a cena inteira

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
function OlharTempestade.pose(t: number): Pose
	local O = OlharTempestade
	local hands = smooth((t - 0.45) / 0.35) * (1 - smooth((t - O.Burst + 0.06) / 0.12)) -- as mãos no rosto
	local curl = smooth((t - O.Curl) / 0.4) * (1 - smooth((t - O.Burst + 0.06) / 0.14))
	local burst = smooth((t - O.Burst + 0.04) / 0.12) * (1 - smooth((t - O.Burst - 0.35) / 0.5))
	local tired = smooth((t - O.Burst - 0.3) / 0.4) * (1 - smooth((t - O.Open + 0.12) / 0.16)) -- de pé, de cabeça baixa, até os olhos abrirem
	local pain = hands * (1 - curl)
	local shiver = sin(t * 47) * (hands * 1.6 + curl * 1.6)
	local sway, twist = sin(t * 5.2), sin(t * 3.7 + 1)
	local p: Pose = {}
	stand(p, 5 + 9 * hands + 42 * curl + 4 * burst, 6 + 5 * hands + 6 * burst)
	p.Root = V(0, twist * 9 * pain, sway * 5 * pain)
	p.Waist = V(-2 - 17 * pain - 46 * curl + 20 * burst - 9 * tired + shiver * 0.5, twist * 20 * pain, sway * 11 * pain)
	p.Neck = V(-3 - 14 * pain - 22 * curl + 22 * burst - 26 * tired + shiver, -twist * 12 * pain + sin(t * 9) * 5 * smooth(t / 0.3) * (1 - smooth((t - 0.45) / 0.3)), sway * 9 * pain)
	for side, s in pairs({ Right = 1, Left = -1 }) do
		local lag = sin(t * 6.1 + s) * 5 * pain
		p[side .. "Shoulder"] = V(2 + 118 * hands + lag - 24 * burst + 3 * tired, -26 * s * hands, s * (9 - 22 * hands + 62 * burst + 8 * tired))
		p[side .. "Elbow"] = V(8 + 112 * hands + 18 * burst + 6 * tired, 0, 0)
		p[side .. "Wrist"] = V(0, 0, 0)
	end
	return p
end

--------------------------------------------------------------------------------
-- PINTURA. Medidas de um olho: u = -1 no canto de dentro, 1 no de fora; v para cima
--------------------------------------------------------------------------------
type Paint = (x: number, y: number, px: number) -> (number, number, number, number) -- vermelho, verde, azul (0 a 255) e força (0 a 1)
local function upper(u: number): number
	return -0.03 + 0.17 * u + 0.62 * (1 - abs(u) ^ 2.5) * (1 + 0.14 * u)
end
local function lower(u: number): number
	return -0.03 + 0.17 * u - 0.45 * (1 - abs(u) ^ 2.3) * (1 - 0.1 * u)
end
-- traço de pincel: 1 dentro da linha de meia grossura `thick`
local function stroke(d: number, thick: number, px: number): number
	return clamp((thick - abs(d)) / px + 0.5, 0, 1)
end
local function wing(u: number, out: number, inner: number): number -- as pontas passam um pouco dos cantos e afinam
	return if u > 1 then max(0, 1 - (u - 1) / out) elseif u < -1 then max(0, 1 - (-1 - u) / inner) else 1
end
-- o olho aberto: branco, sombra da pálpebra, traço grosso em cima, fino embaixo e a dobra
local function open(u: number, v: number, px: number): (number, number, number, number)
	local c = clamp(u, -1, 1)
	local up, low = upper(c) + (u - c) * 0.5, lower(c) + (u - c) * 0.3
	local white = if abs(u) < 1 then clamp((up - v) / px, 0, 1) * clamp((v - low) / px, 0, 1) else 0
	local shade = 1 - 0.34 * clamp(1 - (up - v) / 0.2, 0, 1) ^ 1.4 - 0.1 * smooth((abs(u) - 0.6) / 0.4)
	local line = max(
		stroke(v - up - 0.02, (0.052 + 0.05 * smooth((u + 1) / 2)) * wing(u, 0.17, 0.12), px),
		stroke(v - low, (0.018 + 0.03 * smooth((u + 0.5) / 1.4)) * wing(u, 0.05, 0.04), px),
		stroke(v - up - 0.2 - 0.05 * u, 0.012 * smooth((1.05 - abs(u)) / 0.4), px) * 0.9
	)
	local alpha = max(white, line)
	local k = if alpha > 0 then line / alpha else 0
	return 250 * shade * (1 - k) + INK[1] * k, 246 * shade * (1 - k) + INK[2] * k, 248 * shade * (1 - k) + INK[3] * k, alpha
end
-- fechado: a pálpebra descida e a dobra
local function closed(u: number, v: number, px: number): (number, number, number, number)
	local c = clamp(u, -1, 1)
	local low = lower(c) + (u - c) * 0.35
	local line = max(stroke(v - low, (0.03 + 0.035 * smooth((u + 1) / 2)) * wing(u, 0.2, 0.12), px), stroke(v - low - 0.13 + 0.03 * u, 0.012 * smooth((0.9 - abs(u)) / 0.5), px))
	return INK[1], INK[2], INK[3], line
end
-- sobrancelha: lâmina que desce até o nariz
local function brow(u: number, v: number, px: number): (number, number, number, number)
	local t = clamp((u + 1.15) / 2.45, 0, 1)
	return INK[1], INK[2], INK[3], stroke(v - (0.5 + 0.62 * t ^ 0.8), 0.06 * smooth(t / 0.16) * (1 - t) ^ 0.7, px)
end

-- tinta preta no ponto da íris (-1 a 1)?
local function ink(x: number, y: number): boolean
	local r, a = sqrt(x * x + y * y), math.atan2(y, x)
	if r > 0.93 then
		return true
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
local function iris(x: number, y: number, px: number): (number, number, number, number)
	local dark, alpha = 0, 0
	for s = 0, 3 do -- quatro amostras por ponto: borda lisa
		local sx, sy = (x + ((s % 2) * 0.5 - 0.25) * px) * 1.02, (y + ((s // 2) * 0.5 - 0.25) * px) * 1.02
		if sx * sx + sy * sy < 1 then
			alpha += 0.25
			dark += if ink(sx, sy) then 0.25 else 0
		end
	end
	if alpha == 0 then
		return 0, 0, 0, 0
	end
	local r, a = sqrt(x * x + y * y), math.atan2(y, x)
	local thread = 0.5 + 0.5 * sin(a * 52 + sin(a * 7) * 3) * sin(a * 21 - r * 8)
	local light = clamp(1.15 - abs(r - 0.55) * 1.25, 0, 1) * (0.78 + 0.22 * thread)
	local hot = max(0, light - 0.8) * 1.5
	local k = dark / alpha
	return (96 + 142 * light) * (1 - k) + 8 * k, (2 + 14 * light + 90 * hot) * (1 - k) + 3 * k, (10 + 18 * light + 60 * hot) * (1 - k) + 8 * k, alpha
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
	return 255, 255, 255, max(0, 1 - sqrt(x * x + y * y)) ^ 2.2
end
-- a borda da tela, que escurece para fora
local function edge(x: number, y: number): (number, number, number, number)
	return 255, 255, 255, smooth((sqrt((x * 0.8) ^ 2 + y ^ 2) - 0.62) / 0.55)
end
-- o ROSTO de quem chamou (x de -1 a 1, y de -0,62 a 0,62): pele por cima dos olhos do avatar, na cor da cabeça
local function patch(x: number, y: number): (number, number, number, number)
	return 255, 255, 255, smooth((1 - sqrt(((abs(x) - 0.42) / 0.42) ^ 2 + ((y - 0.17) / 0.4) ^ 2)) / 0.3)
end
local function mouth(x: number, y: number, px: number): number
	return stroke(y + 0.38 - 0.02 * cos(x * 8), 0.014 * smooth((0.17 - abs(x)) / 0.06), px)
end
-- olhos fechados: dois traços e as sobrancelhas franzidas
local function shut(x: number, y: number, px: number): (number, number, number, number)
	local u = (abs(x) - 0.42) / 0.26
	local lid = stroke(y - 0.12 - 0.05 * u + 0.06 * (1 - u * u), 0.022 * smooth((1.15 - abs(u)) / 0.4), px)
	local bow = stroke(y - 0.36 - 0.07 * u, 0.034 * smooth((1.2 - abs(u)) / 0.7), px)
	return 14, 9, 14, max(lid, bow, mouth(x, y, px))
end
-- olhos acesos e os dois fios vermelhos que descem deles
local function lit(x: number, y: number, px: number): (number, number, number, number)
	local side = abs(x)
	local u = (side - 0.42) / 0.27
	local up, low = 0.15 + 0.06 * u + 0.12 * (1 - abs(clamp(u, -1, 1)) ^ 2.2), 0.15 + 0.06 * u - 0.09 * (1 - abs(clamp(u, -1, 1)) ^ 2)
	local inside = if abs(u) < 1 then clamp((up - y) / px, 0, 1) * clamp((y - low) / px, 0, 1) else 0
	local line = max(stroke(y - up, 0.028 * smooth((1.15 - abs(u)) / 0.3), px), stroke(y - low, 0.012 * smooth((1.05 - abs(u)) / 0.3), px), stroke(y - 0.37 - 0.08 * u, 0.036 * smooth((1.2 - abs(u)) / 0.7), px), mouth(x, y, px))
	local down = clamp((low - y) / 0.5, 0, 1)
	local tear = if y < low then stroke(side - 0.38 - 0.012 * sin(y * 24), 0.017 * (1 - 0.6 * down), px) * smooth((0.98 - down) / 0.1) else 0
	local r = sqrt((side - 0.42) ^ 2 + (y - 0.17) ^ 2)
	local hot = clamp(1 - abs(r - 0.075) / 0.03, 0, 1) * 0.5 + clamp(1 - r / 0.03, 0, 1)
	local alpha = max(inside, line, tear)
	if alpha == 0 then
		return 0, 0, 0, 0
	end
	local k = line / alpha
	return (if inside > tear then 255 else 150) * (1 - k) + 14 * k, (24 + 190 * hot * inside) * (1 - k) * (if inside > tear then 1 else 0.1) + 6 * k, (44 + 160 * hot * inside) * (1 - k) * (if inside > tear then 1 else 0.3) + 10 * k, alpha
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
local EYE = { -1.25, 1.35, -0.6, 1.12 } -- o quadro de um olho, nas medidas dele
function OlharTempestade.preload()
	if state ~= "vazio" then
		return
	end
	state = "pintando"
	state = if pcall(function()
			paint("AbertoD", 520, 344, EYE, open, "AbertoE")
			paint("FechadoD", 520, 344, EYE, closed, "FechadoE")
			paint("TracoD", 520, 344, EYE, brow, "TracoE")
			paint("Estrela", 320, 320, { -1, 1, -1, 1 }, iris)
			paint("Reflexo", 160, 160, { -1, 1, -1, 1 }, gloss)
			paint("Brilho", 96, 96, { -1, 1, -1, 1 }, glow)
			paint("Borda", 160, 160, { -1, 1, -1, 1 }, edge)
			paint("Pele", 128, 80, { -1, 1, -0.62, 0.62 }, patch)
			paint("Fechados", 400, 248, { -1, 1, -0.62, 0.62 }, shut)
			paint("Acesos", 400, 248, { -1, 1, -0.62, 0.62 }, lit)
		end)
		then "pronto"
		else "falhou"
end
function OlharTempestade.ready(): boolean
	return state == "pronto"
end

--------------------------------------------------------------------------------
-- O ROSTO: uma folha transparente na frente da cabeça. Primeiro olhos fechados, depois acesos com os fios vermelhos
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
function OlharTempestade.mask(model: Model, time: number)
	local head = model:FindFirstChild("Head")
	if state ~= "pronto" or not head or not head:IsA("BasePart") or head:FindFirstChild("OlharRosto") then
		return
	end
	local tall = head.Size.Y
	local front = head:FindFirstChild("FaceFrontAttachment")
	local z = if front and front:IsA("Attachment") then front.Position.Z - 0.04 elseif head:FindFirstChildOfClass("SpecialMesh") then -tall * 0.625 - 0.02 else -head.Size.Z * 0.5 - 0.04
	local sheet = Instance.new("Part")
	sheet.Name = "OlharRosto"
	sheet.Size, sheet.Transparency = V(tall * 1.02, tall * 0.632, 0.02), 1
	sheet.CanCollide, sheet.CanTouch, sheet.CanQuery, sheet.CastShadow, sheet.Massless = false, false, false, false, true
	sheet.CFrame = head.CFrame * CFrame.new(0, tall * 0.04, z)
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = head, sheet, CFrame.new(0, tall * 0.04, z)
	weld.Parent = sheet
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize, gui.LightInfluence = Enum.NormalId.Front, Vector2.new(400, 248), 0.6
	gui.Parent = sheet
	-- o rosto do avatar sai de cena enquanto a folha está na frente; cabeça sem desenho separado recebe pele por cima dos olhos
	local own = head:FindFirstChild("face") or head:FindFirstChildOfClass("Decal")
	local face: Decal? = if own and own:IsA("Decal") then own else nil
	local clear = if face then face.Transparency else 0
	if face then
		face.Transparency = 1
	else
		picture(gui, "Pele", 1).ImageColor3 = head.Color
	end
	local shutEyes, litEyes = picture(gui, "Fechados", 2), picture(gui, "Acesos", 3)
	litEyes.Visible = false
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = rgb(255, 40, 40), 6, 0, false
	lamp.Parent = sheet
	sheet.Parent = head
	task.delay(OlharTempestade.Open, function()
		if sheet.Parent then
			shutEyes.Visible, litEyes.Visible, gui.LightInfluence, lamp.Brightness = false, true, 0, 1.4
		end
	end)
	task.delay(time, function()
		sheet:Destroy()
		if face then
			face.Transparency = clear
		end
	end)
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
local RING = 0.96 -- largura da íris, em meias larguras do olho
local function eye(gui: Instance, side: number): Eye
	local mark = if side > 0 then "D" else "E"
	local box = frame(gui, rgb(0, 0, 0), 1, 5)
	box.Name = "Olho" .. mark
	local white, line, above = picture(box, "Aberto" .. mark, 5), picture(box, "Fechado" .. mark, 9), picture(box, "Traco" .. mark, 9)
	local hold = frame(box, rgb(0, 0, 0), 1, 6)
	hold.Name = "Iris"
	local middle = (0 - EYE[1]) / (EYE[2] - EYE[1])
	hold.Position = UDim2.fromScale(if side > 0 then middle else 1 - middle, (EYE[4] - 0.03) / (EYE[4] - EYE[3]))
	hold.Size = UDim2.fromScale(RING / (EYE[2] - EYE[1]), RING / (EYE[4] - EYE[3]))
	local star, shine = picture(hold, "Estrela", 7), picture(hold, "Reflexo", 8)
	local halo, glint = picture(hold, "Brilho", 10), picture(hold, "Brilho", 11)
	halo.ImageColor3, halo.Size = rgb(255, 30, 40), UDim2.fromScale(3.4, 3.4)
	glint.ImageColor3, glint.Size = rgb(255, 120, 110), UDim2.fromScale(5, 0.16)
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
		local curl = smooth((t - O.Curl) / 0.35) * (1 - smooth((t - O.Burst) / 0.06))
		local after, seen = t - O.Open, 1 - smooth((t - O.Fade) / 0.3)
		local stare = smooth((t - O.Lines + 0.1) / 0.35) * seen
		red.BackgroundTransparency = 1 - pain * (0.16 + 0.16 * beat)
		dark.BackgroundTransparency = 1 - max(curl * 0.55, stare * 0.4)
		border.ImageColor3 = rgb(150, 14, 22)
		border.ImageTransparency = 1 - max(pain * (0.45 + 0.3 * beat), stare * 0.75)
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
		spin += (if after > 0 then 18 + 900 * exp(-after * 4.5) else 0) * (if calm then 0.2 else 1) * dt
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
			local spark = if after > 0 then exp(-after * 4) else 0
			e.halo.ImageTransparency, e.glint.ImageTransparency = 1 - (0.1 + 0.75 * spark) * seen, 1 - spark * seen
			e.glint.Size = UDim2.fromScale(3 + 5 * (1 - spark), 0.05 + 0.2 * spark)
		end
		task.wait()
	end
	gui:Destroy()
end

return OlharTempestade
