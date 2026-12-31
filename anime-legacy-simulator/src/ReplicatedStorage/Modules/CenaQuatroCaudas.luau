--!strict
-- CenaQuatroCaudas (ModuleScript) — ReplicatedStorage > Modules > CenaQuatroCaudas
-- A CENA da transformação em Quatro Caudas (tecla 4 do Vendaval), com `CenaQuatroCaudas.Time` segundos:
--   0,0  ele cai de quatro; o chakra vermelho borbulha, as pedras sobem e o mundo vai ficando vermelho
--   1,5  a câmera cola no rosto DELE: os olhos azuis, desenhados na própria cabeça (OlharTempestade.paper), tremem, fecham e abrem vermelhos; os riscos do rosto engrossam e
--        as veias sobem
--   3,0  o fogo sai do rosto e toma a tela
--   3,4  a coluna de chakra negro, com o casulo fervendo no pé dela e o anel vermelho correndo pelo chão; lá dentro o corpo já é o da fera
--   4,4  o casulo se rompe com a pata no alto, e ela esmaga o chão
--   5,1  a câmera passa rente às costas enquanto as quatro caudas nascem, e chega ao rosto
--   6,45 só os dois olhos acendem; 6,9 um clarão, e a boca aparece e se abre
--   7,4  o rugido, de boca toda aberta: o vermelho estoura e o mundo volta à cor
-- Todos em volta veem o corpo e os efeitos; a câmera, as barras e a cor da tela são só de quem se transforma. Quem segura o jogador parado e protegido é o SERVIDOR
-- (SabioCampo); se ele cair ou a cena for interrompida, tudo daqui se desfaz sozinho.

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local K = require(script.Parent:WaitForChild("LutaKit"))
local Ajustes = require(script.Parent:WaitForChild("Ajustes"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local CameraCine = require(script.Parent:WaitForChild("CameraCine"))
local OlharTempestade = require(script.Parent:WaitForChild("OlharTempestade"))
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
local EYES, MOUTH = 6.45, 6.9 -- quando acendem os olhos da fera, e quando a boca aparece
local BORN = { 5.5, 5.2, 5.8, 6.1 } -- quando nasce cada cauda

local function ease(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function span(t: number, a: number, b: number): number
	return ease((t - a) / (b - a))
end

--------------------------------------------------------------------------------
-- O ROSTO DELE (desenho 2D na própria cabeça): olhos, traços e veias, pintados uma vez só, aos poucos
--------------------------------------------------------------------------------
local SIDE = 640 -- pontos de cada folha
local ASIDE, LEVEL, SCALE = 0.42, 0.02, 0.3 -- onde fica cada olho no rosto (x de -1 a 1) e o tamanho dele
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
-- a sobrancelha: grossa perto do nariz, com os fios soltos, e fina na ponta. Devolve cor, a força dela e a do contorno
local function brow(x: number, y: number, px: number): (number, number, number, number, number)
	local u = (x + 1.12) / 2.3
	if u <= 0 or u >= 1 then
		return 0, 0, 0, 0, 0
	end
	local thick = 0.13 * (1 - u) ^ 0.55 * clamp(u / 0.05, 0, 1) ^ 0.5
	local comb = 0.5 + 0.3 * sin(x * 31 + y * 22) + 0.2 * sin(x * 67 + y * 30 + 1) -- os fios
	local middle = 0.1 * (4 * u * (1 - u)) - 0.05
	local high, low = middle + thick * (0.9 + 0.2 * comb), middle - thick * (1.02 - 0.12 * comb)
	local light = 0.8 + 0.28 * clamp((y - low) / (thick * 2), 0, 1) - 0.1 * comb
	return 250 * light, 186 * light, 62 * light, clamp((high - y) / px + 0.5, 0, 1) * clamp((y - low) / px + 0.5, 0, 1), clamp((high + 0.045 - y) / px + 0.5, 0, 1) * clamp((y - low + 0.045) / px + 0.5, 0, 1)
end
-- um traço de pincel de (x0,y0) a (x1,y1): nasce fino, engrossa e acaba em ponta
local function stroke(x: number, y: number, x0: number, y0: number, x1: number, y1: number, wide: number, px: number): number
	local dx, dy = x1 - x0, y1 - y0
	local u = ((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy)
	if u <= 0 or u >= 1 then
		return 0
	end
	local w = wide * (4 * u * (1 - u)) ^ 0.7
	return clamp((w - abs((x - x0) * dy - (y - y0) * dx) / sqrt(dx * dx + dy * dy)) / px + 0.5, 0, 1) * math.min(1, w / px)
end
-- os traços do rosto: sobrancelha, ruga, nariz, os riscos da bochecha e a boca. `wild` = já tomado pelo chakra
local MARKS = { { 0.56, -0.2, 0.86, -0.13 }, { 0.54, -0.32, 0.87, -0.32 }, { 0.52, -0.44, 0.84, -0.51 } }
local function traits(x: number, y: number, px: number, wild: boolean): (number, number, number, number)
	local ax = abs(x)
	local r, g, b, a = 22, 8, 12, 0
	local tilt = math.rad(if wild then 21 else 7)
	local bx, by = ax - ASIDE - 0.01, y - (if wild then 0.25 else 0.33)
	local ux, uy = (bx * math.cos(tilt) + by * sin(tilt)) / SCALE, (by * math.cos(tilt) - bx * sin(tilt)) / SCALE
	if abs(uy) < 0.4 then
		local hr, hg, hb, hair, edge = brow(ux, uy, px / SCALE)
		if edge > 0 then
			r, g, b, a = 54 + (hr - 54) * hair, 24 + (hg - 24) * hair, 12 + (hb - 12) * hair, math.max(edge, hair)
		end
	end
	local ink = math.max(stroke(x, y, 0.015, -0.19, 0.06, -0.24, 0.011, px), stroke(x, y, -0.05, -0.255, 0.03, -0.262, 0.01, px))
	for _, m in ipairs(MARKS) do
		ink = math.max(ink, stroke(ax, y, m[1] - (if wild then 0.04 else 0), m[2], m[3], m[4], if wild then 0.028 else 0.013, px))
	end
	if wild then -- a testa franzida
		ink = math.max(ink, stroke(ax, y, 0.05, 0.13, 0.085, 0.33, 0.016, px), stroke(ax, y, 0.02, 0.05, 0.1, 0.1, 0.012, px))
	end
	-- a boca: os dentes cerrados; tomado, ela repuxa nos cantos e as presas crescem
	local wide, tall = if wild then 0.3 else 0.21, if wild then 0.085 else 0.05
	local u = ax / wide
	if u < 1.12 then
		local bend = -0.55 + (if wild then 0.075 else 0.015) * u * u
		local h = tall * math.max(0, 1 - u * u) ^ 0.45
		local d = abs(y - bend)
		local lip = clamp((h + 0.017 - d) / px + 0.5, 0, 1) * clamp((1.1 - u) / 0.06, 0, 1)
		local open = clamp((h - d) / px + 0.5, 0, 1) * (if h > 0 then 1 else 0)
		if lip > 0 then
			local tooth = abs((ax / (if wild then 0.062 else 0.05) + 0.5) % 1 - 0.5) * 2 -- 0 no meio do dente, 1 na emenda
			local bite = y - bend - (if wild then (0.5 - tooth) * 0.05 else 0) -- a linha em que os de cima encontram os de baixo
			local gap = math.max(clamp((0.007 - abs(bite)) / px + 0.5, 0, 1), if wild then 0 else clamp((tooth - 0.9) / 0.08, 0, 1) * 0.7)
			local bone = open * (1 - gap)
			r, g, b = 22 + 216 * bone, 8 + (if wild then 206 else 226) * bone, 12 + (if wild then 184 else 220) * bone
			a = math.max(a, lip)
			ink = 0
		end
	end
	if ink > 0 then
		r, g, b, a = r * (1 - ink) + (if wild then 60 else 74) * ink, g * (1 - ink) + (if wild then 0 else 26) * ink, b * (1 - ink) + (if wild then 6 else 20) * ink, math.max(a, ink)
	end
	return r, g, b, a
end
-- as veias de chakra: sobem do pescoço e das têmporas, e o rosto escurece nas bordas
local function veins(x: number, y: number, px: number): (number, number, number, number)
	local far = clamp((sqrt((x / 0.95) ^ 2 + ((y - 0.02) / 0.8) ^ 2) - 0.35) / 0.65, 0, 1)
	local bx, by = x + 0.09 * math.noise(x * 6, y * 6, 4), y + 0.09 * math.noise(x * 6, y * 6, 8)
	local a = clamp((0.012 + 0.03 * far - abs(math.noise(bx * 2.7, by * 2.7, 1.5))) / (px * 5) + 0.5, 0, 1)
	a = math.max(a, 0.8 * clamp((0.02 * far - abs(math.noise(bx * 6, by * 6, 5.5))) / (px * 8) + 0.5, 0, 1)) * clamp(far * 2.2, 0, 1)
	local wash = 0.12 + 0.5 * far ^ 1.5 -- a vermelhidão por baixo
	local fade = clamp((0.68 - y) / 0.22, 0, 1) * clamp((y + 0.93) / 0.25, 0, 1) * clamp((0.89 - abs(x)) / 0.12, 0, 1) -- some antes da beirada das tiras
	if y < -0.6 then
		fade *= clamp((0.62 - abs(x)) / 0.16, 0, 1)
	end
	return 176 * (1 - a) + 74 * a, 14 * (1 - a), 16 * (1 - a) + 8 * a, (a + wash * (1 - a)) * fade
end
-- uma folha quadrada do rosto, uma linha por vez, sem travar o jogo; os dois lados são espelhados. `mirror` = false: cada lado com o seu desenho
local function paint(name: string, high: number, low: number, mirror: boolean, draw: (number, number, number) -> (number, number, number, number))
	local pixels = buffer.create(SIDE * SIDE * 4)
	local px, since = 2 / SIDE, os.clock()
	for j = 0, SIDE - 1 do
		local y = OlharTempestade.Face[4] - (j + 0.5) * px
		if y < high and y > low then
			for i = 0, if mirror then SIDE // 2 - 1 else SIDE - 1 do
				local r, g, b, a = draw(1 - (i + 0.5) * px, y, px)
				if a > 0.004 then
					local word = clamp(r, 0, 255) // 1 + clamp(g, 0, 255) // 1 * 256 + clamp(b, 0, 255) // 1 * 65536 + math.min(a, 1) * 255 // 1 * 16777216
					buffer.writeu32(pixels, (j * SIDE + SIDE - 1 - i) * 4, word)
					if mirror then
						buffer.writeu32(pixels, (j * SIDE + i) * 4, word)
					end
				end
			end
			if os.clock() - since > 0.004 then
				task.wait()
				since = os.clock()
			end
		end
	end
	local size = Vector2.new(SIDE, SIDE)
	local img = AssetService:CreateEditableImage({ Size = size })
	if not img then
		error("sem memória para a imagem")
	end
	img:WritePixelsBuffer(Vector2.zero, size, pixels)
	images[name] = Content.fromObject(img)
end
function CenaQuatroCaudas.preload(): string
	if state == "" then
		state = "pintando"
		state = if pcall(function()
			for name, wild in pairs({ OlhoAzul = false, OlhoFera = true }) do
				paint(name, 0.42, -0.34, true, function(x, y, px)
					return eye((x - ASIDE) / SCALE, (y - LEVEL) / SCALE, px / SCALE, wild)
				end)
			end
			paint("TracoCalmo", 0.6, -0.8, true, function(x, y, px) return traits(x, y, px, false) end)
			paint("TracoFera", 0.6, -0.8, true, function(x, y, px) return traits(x, y, px, true) end)
			paint("Veias", 1, -1.1, false, veins)
		end) then "pronto" else "falhou"
	end
	return state
end
-- o rosto durante a cena. `t` = segundos da cena
local FACE_ON, SHUT, WILD = 1.2, 2.02, 2.2 -- quando o desenho entra, quando os olhos azuis se fecham e quando abrem vermelhos
local function acting(paper: OlharTempestade.Paper, t: number)
	local wild = t >= WILD
	-- azul: duas piscadas nervosas, fecha; vermelho: abre de uma vez, e ainda treme
	local open = if wild then ease((t - WILD) / 0.09) elseif t > SHUT then 1 - ease((t - SHUT) / 0.1) elseif t > 1.62 and t < 1.76 then abs(t - 1.69) / 0.07 else 1 - 0.08 * abs(sin(t * 23))
	if wild and t > 2.5 and t < 2.6 then
		open = 0.25 + 0.75 * abs(t - 2.55) / 0.05
	end
	paper.put(1, images[if t > SHUT then "TracoFera" else "TracoCalmo"], true)
	paper.put(2, images.Veias, t > 1.5, 1 - 0.95 * span(t, 1.5, 2.9))
	paper.put(3, images[if wild then "OlhoFera" else "OlhoAzul"], true)
	paper.lid(open, LEVEL + 0.01)
	paper.glow(if wild then 0.75 else 0)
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
local function screen(calm: boolean): Screen?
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
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "CenaQuatroCaudas"
	grade.Parent = Lighting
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
		-- os três clarões: o fogo que toma a tela, a boca que aparece e o rugido
		local blaze = if t < 3.02 then 0 elseif t < 3.38 then ease((t - 3.02) / 0.3) else 1 - ease((t - 3.38) / 0.3)
		local spark = if t > MOUTH - 0.06 then 1 - (t - MOUTH + 0.06) / 0.24 else 0
		local pop = math.max(blaze, 0.7 * spark, if roar > 0 then 1 - roar / 0.4 else 0)
		grade.Brightness = -0.06 * power + (if calm then 0.08 else 0.32) * clamp(pop, 0, 1) ^ 2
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
	local face = 48 * span(t, 1.05, 1.5) -- levanta o rosto para a câmera
	local arch = span(t, 2.95, 3.3) -- a cabeça joga para trás no fim
	local p: { [string]: Vector3 } = { Move = V(0, -1.05 * k, 0.2 * k), Root = V(-38 * k + shiver, 0, shiver), Waist = V(-26 * k - 24 * clutch, 0, 0), Neck = V(-14 * k - 18 * clutch + face + 26 * arch + shiver, 0, 0) }
	for side, s in pairs({ Right = 1, Left = -1 }) do
		p[side .. "Shoulder"], p[side .. "Elbow"], p[side .. "Wrist"] = V(72 * k + 44 * clutch + shiver, 0, s * (20 * k - 30 * clutch)), V(14 * k + 70 * clutch, 0, 0), V(-30 * k, 0, 0)
		p[side .. "Hip"], p[side .. "Knee"] = V(88 * k + 14 * clutch, 0, s * 16 * k), V(-84 * k - 22 * clutch, 0, 0)
	end
	return p
end
-- a fera durante a cena: encolhida no casulo, a pata que sobe e desce, a cabeça escondida e o rugido
local TURN = { "Tronco", "Quadril", "Cabeca", "Cauda1", "Cauda2", "Cauda3", "Cauda4" }
local function mold(t: number, m: { [string]: CFrame }, k: number)
	local leave = 1 - span(t, 8.2, 8.6)
	local curl, tuck = 1 - span(t, 4.75, 5.35), 1 - span(t, 6.2, 6.6)
	local raise = span(t, 4.2, 4.5) * (1 - clamp((t - 4.62) / 0.09, 0, 1) ^ 2)
	local thud = if t > 4.7 then math.exp(-(t - 4.7) * 7) else 0
	local dip = span(t, 7.12, 7.34) * (1 - span(t, 7.36, 7.5)) -- abaixa para tomar impulso
	local roar = span(t, 7.38, 7.52) * (1 - span(t, 8, 8.45))
	local shake = (0.012 * (1 - span(t, 6.2, 6.6)) + 0.035 * roar) * sin(t * 61)
	local center = m.Tronco.Position
	local turn = CF(center) * CF(0, (-0.42 * curl + 0.55 * raise - 0.3 * thud - 0.3 * dip + 0.34 * roar) * k, (0.3 * curl + 0.2 * dip - 0.25 * roar) * k)
		* ANG((0.34 * raise - 0.14 * curl - 0.12 * thud - 0.16 * dip + 0.36 * roar) * leave, shake, shake * 0.7) * CF(-center)
	for _, name in ipairs(TURN) do
		m[name] = turn * m[name]
	end
	local growl = span(t, MOUTH - 0.05, MOUTH + 0.2) * (1 - span(t, 7.3, 7.4)) -- a boca aparece com a cabeça de lado, rosnando
	m.Cabeca *= ANG(-0.85 * tuck - 0.3 * dip + 0.3 * roar, 0, shake * 1.5 + 0.16 * growl)
	m.MaoD = CF(0.1 * raise * k, 2.1 * raise * k, -0.5 * raise * k) * m.MaoD * ANG(0.5 * raise, 0, 0)
	for _, name in ipairs({ "MaoD", "MaoE" }) do -- no rugido, as patas da frente se cravam mais abertas
		m[name] = CF((if name == "MaoD" then 0.28 else -0.28) * roar * k, 0, -0.1 * roar * k) * m[name]
	end
end

-- a boca: fechada e invisível no escuro do rosto; aparece com o clarão, abre num rosnado e no rugido abre inteira
local function gape(t: number): number
	local growl = 0.52 * span(t, MOUTH, MOUTH + 0.22) + 0.05 * sin(t * 40) * span(t, MOUTH + 0.1, MOUTH + 0.2)
	local bite = 1 - 0.8 * span(t, 7.26, 7.36) -- morde antes de rugir
	local roar = span(t, 7.38, 7.48) * (1 - span(t, 8.1, 8.5))
	return math.max(growl * bite * (1 - span(t, 7.38, 7.4)), roar * (0.94 + 0.06 * sin(t * 53)))
end

--------------------------------------------------------------------------------
-- OS EFEITOS (as imagens são as do pacote do dono do jogo, só as de fundo transparente)
--------------------------------------------------------------------------------
local function id(n: number): string
	return "rbxassetid://" .. n
end
local ART = { column = id(1849531275), flame = id(250186345), streak = id(1882230139), crown = id(3071903961), rays = id(3071902048), wind = id(7356491644), whirl = id(7556077455), burst = id(7495617513), star = id(6149990816), hot = id(6255933390), ink = id(1771082037),
	fire = id(400367266), flare = id(5513790059), smoke = id(4976779930) }
local seq = kit.seq
local function many(n: number): number
	return math.max(1, K.many(n))
end
-- um desenho parado que estoura de `from` até `to` studs e some. `flat` = deitado no chão
local function print2d(at: Vector3, art: string, color: Color3, from: number, to: number, life: number, o: { flat: boolean?, clear: number?, light: number?, spin: number?, z: number?, count: number? }?)
	local q = o or {}
	local clear = q.clear or 0
	local host = kit.anchor(CF(at), life + 0.15)
	kit.emitter(kit.at(host), art, color, { Lifetime = NumberRange.new(life), Speed = NumberRange.new(if q.flat then 0.05 else 0), SpreadAngle = Vector2.zero, EmissionDirection = Enum.NormalId.Top,
		Orientation = if q.flat then Enum.ParticleOrientation.VelocityPerpendicular else Enum.ParticleOrientation.FacingCamera, RotSpeed = NumberRange.new(q.spin or 0),
		Size = seq(0, from, 0.25, from + (to - from) * 0.62, 1, to), Transparency = seq(0, clear, 0.45, clear + (1 - clear) * 0.12, 1, 1), LightEmission = q.light or 0, Brightness = 1.4, ZOffset = q.z or 0 }):Emit(q.count or 1)
end
-- a COLUNA de chakra negro: um miolo de fumaça que sobe, fios pretos e vermelhos em pé em volta, e línguas correndo para cima
local function pillar(ground: Vector3, life: number)
	local host = kit.anchor(CF(ground + V(0, 1, 0)), life + 1, V(5, 1, 5))
	local up = { SpreadAngle = Vector2.new(1, 1), EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.FacingCameraWorldUp, Rotation = NumberRange.new(0), LightEmission = 0 }
	local function rise(art: string, color: Color3, rate: number, more: { [string]: any })
		for key, value in pairs(up) do
			more[key] = if more[key] == nil then value else more[key]
		end
		local e = kit.emitter(host, art, color, more)
		e.Rate = rate * math.clamp(many(10) / 10, 0.4, 1)
		task.delay(life, function()
			e.Enabled = false
		end)
	end
	rise(ART.column, INK, 26, { Lifetime = NumberRange.new(0.5, 0.65), Speed = NumberRange.new(55, 75), Size = seq(0, 10, 0.4, 13, 1, 16), Transparency = seq(0, 0.2, 0.7, 0.1, 1, 1) })
	rise(ART.flame, INK, 30, { Lifetime = NumberRange.new(0.35, 0.5), Speed = NumberRange.new(45, 80), Size = seq(0, 5, 0.5, 8, 1, 4), Squash = seq(0, 1, 1, 2), Transparency = seq(0, 0.1, 0.7, 0.1, 1, 1), ZOffset = 0.5 })
	rise(ART.streak, RED, 16, { Lifetime = NumberRange.new(0.3, 0.45), Speed = NumberRange.new(50, 95), Size = seq(0, 4, 0.5, 7, 1, 3), Squash = seq(0, 1.2, 1, 2.2), Transparency = seq(0, 0.2, 0.7, 0.2, 1, 1), LightEmission = 0.3, ZOffset = 1 })
	local n = many(24)
	for i = 1, n do -- os fios em pé
		local r = K.rand(1.4, 4.4)
		local foot = K.polar(i / n * K.TAU + K.rand(-0.2, 0.2), r)
		local a, b = kit.at(host, foot), kit.at(host, foot * 1.15 + V(0, 2, 0))
		local wide = K.rand(0.3, 1.2)
		local line = kit.beam(host, a, b, ColorSequence.new(if i % 5 == 0 then RED else INK), wide, wide * 0.7, NumberSequence.new(0, 0.25))
		line.LightEmission, line.Segments = if i % 5 == 0 then 0.4 else 0, 1
		kit.tween(b, 0.16 + K.rand(0, 0.16), { Position = foot * 1.15 + V(0, K.rand(34, 52), 0) }, Enum.EasingStyle.Quart)
		task.delay(life - 0.12 + K.rand(0, 0.1), function()
			kit.tween(a, 0.2, { Position = foot + V(0, 30, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			kit.tween(line, 0.22, { Width0 = 0, Width1 = 0 })
		end)
	end
end

--------------------------------------------------------------------------------
-- A CENA
--------------------------------------------------------------------------------
-- `home` = quadro no chão, virado para onde ele olha
local function shots(home: CFrame, skip: number, model: Model): { CameraCine.Shot }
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
	-- colada no rosto dele: chega devagar, dá um tranco quando os olhos abrem vermelhos e continua entrando
	local head = model:FindFirstChild("Head")
	local function portrait(u: number): (Vector3, Vector3)
		local t = 1.5 + 1.86 * u
		local face = if head and head:IsA("BasePart") then K.limb(head) else CF(at(0, 2, -1.4)) * home.Rotation
		local far = 2.75 - 0.3 * span(t, 1.5, 2.2) - 0.62 * span(t, WILD, WILD + 0.1) - 0.12 * span(t, 2.3, 3)
		local pivot = face * V(0, 0.05, -0.5)
		return face * V(0.62 - 0.85 * span(t, 1.5, 3), 0.16, -far), pivot
	end
	-- rente às costas, das caudas até passar por cima da cabeça
	local function flight(u: number): (Vector3, Vector3)
		local q = 0.25 * u + 0.75 * ease(u)
		local v = 1 - q
		local eyeAt = V(-9, 1.6, 9.5) * (v ^ 3) + V(-8.5, 7, 5) * (3 * v * v * q) + V(-6.5, 5.6, -1.5) * (3 * v * q * q) + V(-3.4, 2.2, -5.8) * (q ^ 3)
		return home * eyeAt, home * (V(0, 3.4, 2.4):Lerp(V(0, 2.1, -1), ease(u * 1.1)))
	end
	-- em volta do focinho: perto dos olhos, recua quando a boca aparece e volta a entrar enquanto ela abre
	local function muzzle(u: number): (Vector3, Vector3)
		local t = 6.34 + 1.02 * u
		local spot = QuatroCaudas.head(model)
		local center = if spot then spot.Position else at(0, 2.1, -1.4)
		local a = math.rad(52 - 74 * ease(u))
		local r = 2.7 + 0.75 * span(t, MOUTH - 0.05, MOUTH + 0.12) - 0.5 * span(t, MOUTH + 0.12, 7.36)
		return center + home:VectorToWorldSpace(V(sin(a) * r, 0.25 - 0.55 * ease(u), -math.cos(a) * r)), center + home:VectorToWorldSpace(V(0, -0.05, -0.1))
	end
	local list: { CameraCine.Shot } = {
		{ At = 0, Eye = zero, Look = zero, Fov = 58, Roll = -5, Cut = true, Move = orbit(62, 18, 10, 7.4, 3.4, 0.9, 2.1) },
		{ At = 1.5, Eye = zero, Look = zero, Fov = 40, Roll = -3, Cut = true, Move = portrait },
		{ At = 3.36, Eye = zero, Look = zero, Fov = 64, Roll = 3, Cut = true, Move = orbit(-28, -62, 21, 27, 5, 11, 4.6) },
		{ At = 4.42, Eye = zero, Look = zero, Fov = 62, Roll = -7, Cut = true, Move = glide(V(4.4, 0.8, -6.4), V(4.1, 0.9, -6), V(1, 1.4, -1), V(1.1, 0.8, -1.4)) },
		{ At = 5.12, Eye = zero, Look = zero, Fov = 58, Cut = true, Move = flight },
		{ At = 6.34, Eye = zero, Look = zero, Fov = 40, Roll = 4, Cut = true, Move = muzzle },
		{ At = 7.36, Eye = zero, Look = zero, Fov = 72, Roll = -4, Cut = true, Move = glide(V(1.8, 0.8, -6.2), V(3.8, 1.7, -14), V(0, 2.2, -0.6), V(0, 3.2, 0)) },
		{ At = 8.6, Eye = at(3.8, 1.7, -14), Look = at(0, 3.2, 0), Fov = 70, Cut = true },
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
	local view = if mine then screen(calm) else nil
	local paper: OlharTempestade.Paper? = nil
	local lamp: Attachment? = nil
	local function bareFace()
		if paper then
			paper.done()
			paper = nil
		end
		if lamp then
			lamp:Destroy()
			lamp = nil
		end
	end
	local owner = -1
	if mine and not calm and time > 3 then
		CameraCine.play(shots(home, skip, model), time + 0.2)
		owner = CameraCine.Owner
	end

	local plan: { { at: number, run: () -> () } } = {
		{ at = 0, run = function()
			HeroMoves.play(model, function(t) return falling(t + skip) end, CenaQuatroCaudas.Body + 0.3 - skip, true, "ModoSabio")
			sound("RegenteCarga", 0.6, 0.7)
			K.swarm({ n = K.many(40), mesh = "Esfera", size = function(i) return 0.14 + i % 5 * 0.09 end, life = 3.4, color = function(i) return if i % 5 == 0 then HEAT elseif i % 2 == 0 then RED else GORE end,
				scale = function(t) return math.min(1, t * 3) end, at = function(i, t)
					local up = (i * 0.618 + t * 2.6) % 1 -- as bolhas nascem no chão e sobem coladas no corpo
					local near = span(t * 3.4 + skip, 1.2, 1.6) -- quando a câmera chega ao rosto, elas ficam só dos lados e atrás
					local a = (i * i * 0.73 + t * 3) % K.TAU
					a = a + (math.rad(50) + a * 260 / 360 - a) * near
					return CF(home * K.polar(-math.pi / 2 + a, (3.6 - 1.9 * up) * (1.15 - 0.4 * t) + 0.9 * near, up * 5 - 0.4))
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
		{ at = 2.98, run = function() -- o fogo sai do rosto e toma a tela
			local head = model:FindFirstChild("Head")
			local spot = if head and head:IsA("BasePart") then K.limb(head) * V(0, 0, -0.5) else ground + V(0, 2, 0)
			sound("Fogo", 0.9, 1.1)
			local host = kit.anchor(CF(spot), 0.9)
			local glare = { Lifetime = NumberRange.new(0.3, 0.45), Speed = NumberRange.new(1, 4), Drag = 2, LightEmission = 0.5, ZOffset = 1 }
			glare.Size, glare.Transparency = seq(0, 0.3, 0.6, 3.4, 1, 5), seq(0, 0.2, 0.6, 0, 1, 1)
			kit.emitter(kit.at(host), ART.fire, rgb(255, 120, 90), glare):Emit(many(12))
			print2d(spot, ART.burst, RED, 0.5, 5, 0.45, { light = 0.2, z = 1.5 })
			print2d(spot, ART.hot, WHITE, 0.3, 3.4, 0.4, { light = 0.5, z = 2 })
		end },
		{ at = CenaQuatroCaudas.Body, run = function() -- o casulo
			sound("Fogo", 1, 0.75)
			sound("Blast", 0.7, 1.1)
			jolt(1.3, 0.6)
			local middle = ground + V(0, 2.2, 0)
			local rest = math.max(0.3, CenaQuatroCaudas.Hatch - (os.clock() - born))
			pillar(ground, rest)
			VfxGolpes.hit("Escuro", CF(middle), 20)
			print2d(middle, ART.burst, INK, 6, 24, 0.35, { z = 1 })
			-- o anel vermelho que corre pelo chão, com a borda de labaredas
			kit.ring(CF(ground + V(0, 1.1, 0)), RED, 4, 27, 0.95, 1.5)
			print2d(ground + V(0, 0.7, 0), ART.crown, RED, 8, 62, 0.95, { flat = true, light = 0.25, spin = 40 })
			print2d(ground + V(0, 0.35, 0), ART.rays, rgb(255, 90, 60), 6, 46, 0.7, { flat = true, light = 0.4 })
			for n = 0, 3 do -- o vento em espiral rente ao chão
				task.delay(n * 0.2, print2d, ground + V(0, 0.5 + n * 0.25, 0), if n % 2 == 0 then ART.wind else ART.whirl, WHITE, 10, 34 + n * 5, 0.6, { flat = true, clear = 0.25, spin = 320, light = 0.2 })
			end
			kit.debris(ground, 5, 14, 46, 1.2)
			Formas.windDome(middle, 11, 8, 0.4, WHITE, 0.6)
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
					local s = late + t - EYES
					return if s < 0 or s > 0.07 and s < 0.15 then 0 else 1, if late + t < MOUTH then 0 else 1 -- os olhos piscam uma vez e ficam; a boca só depois
				end, jaw = function(t) return gape(late + t) end })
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
			print2d(spot + V(0, 1, 0), ART.hot, rgb(255, 170, 150), 3, 9, 0.12, { light = 0.3, z = 2 }) -- um quadro branco, um preto
			task.delay(0.06, print2d, spot + V(0, 1, 0), ART.burst, INK, 7, 22, 0.24, { z = 2.5 })
			print2d(spot + V(0, 0.2, 0), ART.ink, INK, 8, 15, 3.2, { flat = true })
			print2d(spot + V(0, 0.4, 0), ART.whirl, WHITE, 5, 30, 0.5, { flat = true, clear = 0.2, spin = 260, light = 0.2 })
			kit.cracks(spot, 13, RED, 10, 3.2)
			kit.debris(spot, 3, 16, 46, 1.3)
		end },
		{ at = EYES, run = function() sound("OlhoAtiva", 0.7, 1.1) end },
		{ at = MOUTH - 0.06, run = function() -- o clarão ao lado do rosto: quando ele passa, a boca está lá
			local spot = QuatroCaudas.head(model)
			if not spot then
				return
			end
			local mouth = spot * V(0, -0.27, -0.7)
			sound("FeraBate", 0.9, 0.8)
			sound("RugidoRaposa", 0.35, 0.7)
			jolt(0.7, 0.3)
			print2d(mouth, ART.hot, rgb(255, 214, 204), 0.8, 3.2, 0.18, { light = 0.6, z = 1.5 })
			print2d(mouth, ART.flare, rgb(255, 150, 130), 3, 9, 0.28, { light = 0.7, z = 1.6 })
			kit.embers(mouth, HEAT, 14, 9, 5)
			local host = kit.anchor(CF(mouth), 1)
			kit.emitter(kit.at(host), ART.smoke, INK, { Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(1.5, 3.5), Drag = 2, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(60, 60), Size = seq(0, 0.3, 1, 1.5),
				Transparency = seq(0, 0.55, 1, 1), LightEmission = 0, ZOffset = -0.6 }):Emit(many(6)) -- o bafo escuro
		end },
		{ at = CenaQuatroCaudas.Roar, run = function() -- o rugido
			local mouth, wave = home * V(0, 2.6, -2.4), ground + V(0, 0.3, 0)
			sound("RugidoRaposa", 1.1, 1.2)
			sound("Impact", 0.8, 0.7)
			jolt(2.2, 1.1)
			-- riscos vermelhos voam da boca para cima da câmera
			local ahead2 = home.LookVector
			K.swarm({ n = many(22), mesh = "Espinho", size = function(i) return V(0.18 + i % 3 * 0.1, 0.18 + i % 3 * 0.1, 3.4 + i % 4 * 1.3) end, life = 0.7, color = function(i) return if i % 6 == 0 then INK elseif i % 3 == 0 then HEAT else RED end,
				scale = function(t) return math.min(1, t * 6) * (1 - t * t) end, trail = 0.5, glow = RED, at = function(i, t)
					local a, open = i * 2.4, 0.42 + 0.6 * ((i * 0.618) % 1) -- em volta do rosto, nunca na frente dele
					local dir = (ahead2 + home:VectorToWorldSpace(V(math.cos(a) * open, 0.12 + 0.5 * abs(sin(a)) * open, 0))).Unit
					local go = clamp(t * 1.35 - 0.35 * ((i * 0.37) % 1), 0, 1)
					return K.aim(mouth + dir * (0.6 + 30 * K.out(go)), dir)
				end })
			print2d(mouth, ART.burst, RED, 3, 17, 0.4, { light = 0.25, z = -0.5 })
			print2d(ground + V(0, 0.5, 0), ART.crown, HEAT, 10, 74, 0.8, { flat = true, light = 0.3, spin = -50 })
			print2d(ground + V(0, 0.8, 0), ART.wind, WHITE, 12, 60, 0.7, { flat = true, clear = 0.15, spin = 300, light = 0.2 })
			K.swarm({ n = 1, mesh = "Esfera", size = 2, life = 0.42, color = rgb(255, 232, 226), alpha = 0.86, fade = 0.05, scale = function(t) return 4 + 26 * K.out(t) end, at = function() return CF(ground) end }) -- a cúpula do som
			kit.groundRing(wave, WHITE, 34, 0.6, 2.2)
			kit.groundRing(wave, RED, 22, 0.8, 1.6)
			kit.cracks(ground, 20, RED, 14, 3)
			kit.debris(ground, 6, 20, 60, 1.6)
			Formas.windDome(ground + V(0, 1, 0), 17, 8, 0.5, WHITE, 0.7)
			Formas.spikes(mouth, RED, 7, 3, 11, 0.4, 0.3)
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
			print2d(base, ART.star, if i % 2 == 0 then HEAT else WHITE, 1.5, 7, 0.22, { light = 0.5, z = 0.5 })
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
		-- o rosto dele: todos em volta veem, desde que as folhas já estejam pintadas
		if t >= FACE_ON and t < CenaQuatroCaudas.Body and state == "pronto" then
			if not paper then
				paper = OlharTempestade.paper(model)
				if paper and mine then -- um fio de luz na frente do rosto: contra o sol ele ficava no escuro
					local glim = Instance.new("PointLight")
					glim.Name, glim.Color, glim.Range, glim.Brightness, glim.Shadows = "LuzDoRosto", rgb(255, 226, 206), 7, 1.1, false
					local spot = Instance.new("Attachment")
					spot.Name, spot.Position = "LuzDoRosto", V(0.5, 0.5, -2.6)
					glim.Parent = spot
					spot.Parent = paper.head
					lamp = spot
				end
			end
			if paper then
				acting(paper, t)
			end
		elseif paper then
			bareFace()
		end
		if view then
			view.step(t)
		end
		task.wait()
	end
	bareFace()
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
