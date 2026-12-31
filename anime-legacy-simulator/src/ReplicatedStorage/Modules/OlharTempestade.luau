--!strict
-- OlharTempestade (ModuleScript) — ReplicatedStorage > Modules > OlharTempestade
-- O OLHAR DA TEMPESTADE (GameConfig.OlharTempestade), a habilidade que acende os olhos. Em ordem: olhos fechados, de perto; as mãos vão ao rosto e
-- uma fumaça preta e vermelha sobe; o corpo se torce de dor e a fumaça estoura em duas asas; de pé, os traços de dois olhos se desenham dos lados
-- da tela; eles abrem de uma vez, com três faíscas girando, que se fundem na ESTRELA DE RAIO (três raios em ziguezague); por fim o rosto, com o sangue descendo.
-- O poder GuerraIndigo usa a mesma cena e os mesmos olhos, com outro final (`War`): o SOL DE BRASA de um lado e o ECLIPSE violeta do outro. Os desenhos das íris são originais deste jogo.
-- Antes da cena vêm as FASES: cada toque na tecla acende mais uma gota (1, 2, 3) e só depois da terceira a estrela desperta (`awaken`).
-- Aqui ficam o que é pintado na tela (`scene`), o rosto (`mask`) e a pose do corpo (`pose`). Fumaça, sangue que pinga, som e câmera: OlharCena.
-- Tudo é pintado com EditableImage: nada para subir no Roblox. Sem imagens liberadas ficam só as cores na tela. Só no CLIENTE.

local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local OlhosSabio = require(script.Parent:WaitForChild("OlhosSabio"))

local OlharTempestade = {}
OlharTempestade.Hands = 0.8 -- segundo em que as mãos chegam ao rosto
OlharTempestade.Burst = 4.6 -- a fumaça estoura
OlharTempestade.Lines = 5.35 -- os traços aparecem
OlharTempestade.Open = 5.95 -- os olhos abrem
OlharTempestade.Second = 0.2 -- o segundo olho abre este tanto depois do primeiro
OlharTempestade.Evolve = 6.5 -- as três gotas viram a estrela
OlharTempestade.Fade = 7.4 -- somem, e a câmera vai para o rosto
OlharTempestade.Bleed = 6.95 -- o sangue começa a descer
OlharTempestade.Time = 8.8 -- a cena inteira
OlharTempestade.Star = 4 -- a última fase; de 1 a 3 são as gotas em volta da pupila
OlharTempestade.Sage = 6 -- os olhos do Modo Sábio (SabioCliente), no desenho do dono do jogo (OlhosSabio): dourados, pupila deitada e pintura laranja; estes piscam
OlharTempestade.Sun = 7 -- o mesmo desenho no Modo Rikudou: acesos, com a luz dourada em volta
OlharTempestade.War = 5 -- os olhos do poder GuerraIndigo: de um lado o Sol de Brasa, do outro o Eclipse violeta
-- o desenho de cada olho em cada fase: { lado esquerdo de quem olha, lado direito }
local PAIRS = { { 1, 1 }, { 2, 2 }, { 3, 3 }, { 4, 4 }, { 5, 6 }, { 7, 7 }, { 7, 7 } }
OlharTempestade.Step = { New = 0.5, Fade = 1.15, Time = 1.4 } -- ganhar uma gota: quando ela nasce, quando os olhos somem da tela e o fim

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
-- Em ordem: a mão direita cobre um olho; o corpo se torce; a cabeça é jogada para trás num grito; a outra mão vem e ele se encolhe até quase o chão, tremendo; os braços
-- se abrem no estouro, com o peito para cima; de pé, cabeça baixa; e a cabeça sobe de uma vez quando os olhos abrem
function OlharTempestade.pose(t: number): Pose
	local O = OlharTempestade
	local free = 1 - smooth((t - O.Burst + 0.06) / 0.12)
	local first, second = smooth((t - 0.45) / 0.35) * free, smooth((t - 1.75) / 0.3) * free -- a mão direita e, depois, a esquerda
	local hands = (first + second) / 2
	local howl = bump(t, 2.95, 0.55) -- o grito: peito e cabeça para trás, as mãos se afastam do rosto
	local fold = max(bump(t, 1.5, 0.6) * 0.6, smooth((t - 3.4) / 0.45) * free) -- dobra o corpo
	local lean = bump(t, 1.3, 0.6) - bump(t, 2.2, 0.6) * 0.8
	local burst = smooth((t - O.Burst + 0.04) / 0.1) * (1 - smooth((t - O.Burst - 0.42) / 0.45))
	local tired = smooth((t - O.Burst - 0.3) / 0.4) * (1 - smooth((t - O.Open + 0.05) / 0.09)) -- de cabeça baixa, até os olhos abrirem
	local snap = exp(-max(0, t - O.Open) * 6) * (if t > O.Open then 1 else 0) -- a cabeça passa um pouco do ponto
	local shiver = sin(t * 51) * hands * (0.8 + 1.4 * fold)
	local breath = sin(t * 5.2) * hands * (1 - fold) + sin(t * 3.1) * 0.6 * tired
	local p: Pose = {}
	stand(p, 5 + 8 * hands + 34 * fold + 8 * howl + 6 * burst, 6 + 7 * hands + 10 * burst)
	p.Root = V(0, 26 * lean, 8 * lean + breath * 2)
	p.Waist = V(-2 - 12 * hands - 40 * fold + 30 * howl + 26 * burst - 8 * tired + shiver * 0.6, 24 * lean, 16 * lean + breath * 3)
	p.Neck = V(-3 - 10 * hands - 24 * fold + 44 * howl + 26 * burst - 32 * tired + 12 * snap + shiver, -10 * lean + 7 * howl * sin(t * 13), 12 * lean)
	for side, s in pairs({ Right = 1, Left = -1 }) do
		local up = if s > 0 then first else second
		local lag = sin(t * 6.1 + s) * 5 * up
		p[side .. "Shoulder"] = V(2 + 138 * up - 34 * howl + lag * 0.6 + 80 * burst + 3 * tired - 8 * lean * s, 0, s * (9 - 49 * up + 46 * howl + 84 * burst + 9 * tired))
		p[side .. "Elbow"] = V(8 + 4 * up + 14 * howl + 12 * burst + 6 * tired, 0, 0)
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
	return if thick <= 0 then 0 else clamp((thick - abs(d)) / px + 0.5, 0, 1) * math.min(1, thick * 2 / px) -- mais fino que um ponto: some aos poucos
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
		stroke(v - up - 0.02, (0.036 + 0.05 * smooth((u + 0.9) / 1.1)) * wing(u, 0.16, 0.07), px),
		stroke(v - low, (0.02 + 0.024 * smooth((u + 0.3) / 1.2)) * wing(u, 0.06, 0.05), px),
		stroke(v - up - 0.17 - 0.05 * u, 0.013 * smooth((0.95 - abs(u - 0.1)) / 0.5), px) * 0.6,
		stroke(v - low + 0.12 - 0.04 * u, 0.01 * smooth((0.55 - abs(u - 0.15)) / 0.4), px) * 0.75 -- a linha embaixo do olho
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
	return INK[1], INK[2], INK[3], stroke(v - (0.32 + 0.6 * t ^ 0.86), 0.082 * smooth(t / 0.42) ^ 0.8 * (1 - 0.25 * t), px) * clamp((2.42 - (u + 1.2) + (v - 0.9) * 0.5) / px, 0, 1) -- ponta fina por dentro, cortada reta por fora
end

-- ECLIPSE (desenho 6): toma o olho inteiro. Uma lua escura com a coroa de luz em volta, dois braços de espiral que abrem até os cantos e estrelas espalhadas.
-- Devolve quanto há de tinta e a cor de base; x e y em raios da íris
local STARS = { { -0.72, 0.42, 0.05 }, { 0.86, 0.3, 0.06 }, { 0.55, -0.62, 0.045 }, { -0.95, -0.35, 0.05 }, { 1.45, -0.1, 0.05 }, { -1.5, 0.05, 0.045 }, { 0.2, 0.78, 0.04 }, { -0.36, -0.7, 0.04 }, { 1.2, 0.55, 0.035 } }
local function eclipse(x: number, y: number, px: number): (number, number, number, number)
	local r = sqrt(x * x + y * y)
	local moon = clamp((0.2 - r) / px + 0.5, 0, 1)
	local a = math.atan2(y, x)
	local dusk = 1 - 0.3 * smooth((r - 0.5) / 1.4)
	local rays = 0.5 + 0.5 * sin(a * 23 + sin(a * 7) * 2) -- fios de luz que saem da coroa
	local crown = exp(-max(0, r - 0.2) * 7) * (0.75 + 0.25 * rays) + 0.16 * rays * exp(-max(0, r - 0.2) * 1.6)
	local red, green, blue = (132 + 40 * rays * 0.4) * dusk, 66 * dusk, 226 * dusk
	red, green, blue = red + (255 - red) * crown, green + (244 - green) * crown, blue + (255 - blue) * crown
	for _, star in ipairs(STARS) do -- estrelas de quatro pontas
		local dx, dy = abs(x - star[1]) / star[3], abs(y - star[2]) / star[3]
		local k = clamp(2 - (sqrt(dx) + sqrt(dy)) * 1.15, 0, 1)
		red, green, blue = red + (255 - red) * k, green + (240 - green) * k, blue + (255 - blue) * k
	end
	local arm = 0
	if r > 0.36 and r < 1.75 then
		local turn = (a - 2.1 * math.log(r / 0.36)) % math.pi -- dois braços iguais, um de cada lado
		local off = math.min(turn, math.pi - turn) * r
		arm = clamp((0.035 + 0.075 * smooth((r - 0.36) / 0.9) - off) / px + 0.5, 0, 1) * 0.86 * smooth((r - 0.36) / 0.12) * smooth((1.75 - r) / 0.3)
	end
	return max(moon, arm), red, green, blue
end
local NIGHT = { 34, 12, 74 } -- a tinta do Eclipse
-- quanto de tinta preta há no ponto da íris (-1 a 1) em cada fase. 0: olho comum; 1 a 3: faíscas em volta da pupila; 4: a Estrela de Raio; 5: o Sol de Brasa
local function hexagon(x: number, y: number): number -- distância até o meio, medida em hexágono
	x, y = abs(x), abs(y)
	return max(y, x * 0.866 + y * 0.5)
end
local function ink(x: number, y: number, kind: number): boolean
	local r = sqrt(x * x + y * y)
	if kind == 5 then
		-- SOL DE BRASA: dez línguas de fogo, uma longa e uma curta, que se curvam para o mesmo lado e lambem a borda escura
		if r > 0.94 or r < 0.13 then
			return true
		end
		local turn = (math.atan2(y, x) / (2 * math.pi) * 10 + 1.5 * r * r) % 2
		local tip = 1 - abs((turn % 1) * 2 - 1)
		return r > 0.44 + (if turn < 1 then 0.5 else 0.27) * tip ^ 1.25
	elseif kind == 4 then
		-- ESTRELA DE RAIO: três raios em ziguezague que saem de uma pupila de seis lados, com três faíscas curtas entre eles
		local six = hexagon(x, y)
		if six < 0.26 then
			return six < 0.13 or six > 0.215
		elseif r > 0.95 then
			return true
		end
		for i = 0, 5 do
			local a = math.pi / 2 + i * math.pi / 3
			local along, across = x * cos(a) + y * sin(a), y * cos(a) - x * sin(a)
			local far = if i % 2 == 0 then 0.95 else 0.66
			if along > 0.24 and along < far then
				local u = (along - 0.24) / (far - 0.24)
				local wave = (u * (if i % 2 == 0 then 2.5 else 1.5)) % 1
				local zig = (if wave < 0.62 then wave / 0.62 else (1 - wave) / 0.38) - 0.5
				if abs(across - zig * 0.2 * (1 - 0.4 * u)) < (if i % 2 == 0 then 0.2 else 0.11) * (1 - u) ^ 0.75 + 0.008 then
					return false
				end
			end
		end
		return true
	elseif r > 0.93 or r < (if kind == 0 then 0.4 else 0.1) then
		return true
	elseif kind == 0 then
		return false
	end
	if hexagon(x, y) < 0.22 then
		return true
	end
	for i = 0, kind - 1 do -- cada faísca é uma estrela de quatro pontas, comprida no rumo em que corre, com um risco atrás
		local a = math.pi / 2 + i * 2 * math.pi / kind
		local out, along = x * cos(a) + y * sin(a) - 0.57, abs(y * cos(a) - x * sin(a))
		if sqrt(abs(out) / 0.24) + sqrt(along / 0.33) < 1 then
			return true
		end
		local turn = (math.atan2(y, x) - a) % (2 * math.pi) / 1.1
		if turn < 1 and abs(r - 0.57) < 0.05 * (1 - turn) then
			return true
		end
	end
	return false
end
-- a cor da íris acesa: quase branca de quente em volta da pupila, vermelho vivo, escura na borda
local function ember(r: number, kind: number): (number, number, number)
	local hot = (if kind == 5 then 0.95 else 0.5) * exp(-r * r * 7)
	local far = 1 - 0.34 * smooth((r - 0.55) / 0.45)
	return 246 * far, (24 + 176 * hot) * far, (38 + 128 * hot) * far
end
-- reflexo de vidro: um ponto de luz e um risco deitado, parados enquanto o desenho gira
local function glass(x: number, y: number): number
	local dot = clamp((0.15 - sqrt((x + 0.3) ^ 2 + (y - 0.36) ^ 2)) / 0.07, 0, 1)
	return max(dot * 0.95, 0.6 * exp(-((y - 0.1) / 0.045) ^ 2) * exp(-((x - 0.25) / 0.6) ^ 2), 0.2 * exp(-((y - 0.1) / 0.16) ^ 2) * exp(-((x - 0.25) / 0.7) ^ 2))
end
-- desenho chapado e limpo, só um pouco mais aceso no meio. O olho comum é cinza-escuro, sem vermelho
local function iris(x: number, y: number, px: number, kind: number): (number, number, number, number)
	if kind == 6 then
		local k, a, b, c = eclipse(x, y, px)
		return a * (1 - k) + NIGHT[1] * k, b * (1 - k) + NIGHT[2] * k, c * (1 - k) + NIGHT[3] * k, clamp((1 - sqrt(x * x + y * y)) / px + 0.5, 0, 1)
	end
	local red, alpha = 0, 0
	for s = 0, 8 do -- nove amostras por ponto: borda lisa
		local sx, sy = (x + ((s % 3) - 1) / 3 * px) * 1.02, (y + ((s // 3) - 1) / 3 * px) * 1.02
		if sx * sx + sy * sy < 1 then
			alpha += 1 / 9
			red += if ink(sx, sy, kind) then 0 else 1 / 9
		end
	end
	if alpha == 0 then
		return 0, 0, 0, 0
	end
	local r, k = sqrt(x * x + y * y), red / alpha
	if kind == 0 then
		return 66 * k + 8 * (1 - k), 62 * k + 6 * (1 - k), 72 * k + 10 * (1 - k), alpha
	end
	local a, b, c = ember(r, kind)
	return a * k + 12 * (1 - k), b * k + 3 * (1 - k), c * k + 8 * (1 - k), alpha
end
-- o olho aberto da tela tomado por um desenho: o Eclipse (6) ou o vermelho escuro em volta do Sol de Brasa (5)
local RING = 0.9 -- largura da íris, em meias larguras do olho
local BLAZE = { 128, 6, 22 } -- o que era branco, no olho do Sol de Brasa
local function rings(u: number, v: number, px: number, kind: number): (number, number, number, number)
	local r, g, b, a = open(u, v, px)
	local white = clamp((r - INK[1]) / 200, 0, 1) -- 0 em cima dos traços
	local shade = r / 255
	local x, y, z
	if kind == 6 then
		local k, c1, c2, c3 = eclipse(u / (RING / 2), (v + 0.05) / (RING / 2), px / (RING / 2))
		x, y, z = c1 * (1 - k) + NIGHT[1] * k, c2 * (1 - k) + NIGHT[2] * k, c3 * (1 - k) + NIGHT[3] * k
	else
		local near = 1 + 0.7 * exp(-max(0, sqrt(u * u + (v + 0.05) ^ 2) / (RING / 2) - 1) * 4)
		x, y, z = BLAZE[1] * near, BLAZE[2] * near, BLAZE[3] * near
	end
	return r * (1 - white) + x * shade * white, g * (1 - white) + y * shade * white, b * (1 - white) + z * shade * white, a
end
-- parado por cima da íris: só a sombra da pálpebra. O desenho gira por baixo dela
local function gloss(x: number, y: number): (number, number, number, number)
	if x * x + y * y >= 1 then
		return 0, 0, 0, 0
	end
	local light, shade = glass(x, y), 0.32 * smooth((y - 0.45) / 0.5)
	return if light > shade then 255 else 6, if light > shade then 246 else 0, if light > shade then 250 else 8, max(light, shade)
end
-- brilho redondo macio
local function glow(x: number, y: number): (number, number, number, number)
	return 255, 255, 255, max(0, 1 - sqrt(x * x + y * y)) ^ 2.2
end
-- a borda da tela, que escurece para fora
local function edge(x: number, y: number): (number, number, number, number)
	return 255, 255, 255, smooth((sqrt((x * 0.8) ^ 2 + y ^ 2) - 0.62) / 0.55)
end
-- riscos de velocidade: agulhas brancas que vêm da borda e deixam o meio livre
local function streaks(x: number, y: number): (number, number, number, number)
	local r, a = sqrt(x * x + y * y), math.atan2(y, x) / (2 * math.pi) * 64
	local lane = a // 1
	local luck = (sin(lane * 91.7) * 43758.5) % 1
	local from = 0.55 + 0.75 * luck
	local thick = (0.12 + 0.3 * ((luck * 7) % 1)) * smooth((r - from) / 0.9)
	return 255, 255, 255, if thick <= 0 then 0 else clamp((thick - abs(a - lane - 0.5)) * r * 9, 0, 1) * smooth((r - from) / 0.35)
end
-- caco de vidro preto que voa pela tela no estouro: um lado aceso
local function shard(n: number): Paint
	local a, b, c = 0.7 + 0.2 * n, 2.5 + 0.35 * n, 4.5 + 0.2 * n
	return function(x: number, y: number, px: number)
		local inner, near = 9, 9
		for _, side in ipairs({ { a, 0.24 }, { b, 0.3 + 0.05 * n }, { c, 0.42 } }) do
			local d = side[2] - (x * cos(side[1]) + y * sin(side[1]))
			inner = math.min(inner, d)
			near = if side[1] == a then d else near
		end
		local rim = clamp(1 - near / 0.07, 0, 1)
		return 20 + 220 * rim, 6 + 60 * rim, 12 + 66 * rim, clamp(inner / px + 0.5, 0, 1)
	end
end
-- o ROSTO de quem chamou (x de -1 a 1, y de FACE[3] a FACE[4]; y = 0 fica no meio dos olhos). `patch` = pele por cima dos olhos de uma cabeça sem rosto separado
local FACE = { -1, 1, -1.08, 0.92 } -- quadrado, como o desenho de rosto do Roblox: vai colado na própria cabeça
local function patch(x: number, y: number): (number, number, number, number)
	return 255, 255, 255, max(smooth((1 - sqrt(((abs(x) - 0.4) / 0.46) ^ 2 + ((y - 0.1) / 0.42) ^ 2)) / 0.3), smooth((1 - sqrt((x / 0.4) ^ 2 + ((y + 0.6) / 0.34) ^ 2)) / 0.3))
end
-- só a boca, fechada: o risco entre os lábios, mais grosso no meio, e a sombra do lábio de baixo. Sem nariz nem riscos na pele: na cabeça lisa do Roblox eles pareciam sujeira
local MOUTH = { 92, 44, 40 }
local function mouth(x: number, y: number, px: number): number
	local line = 0.95 * stroke(y + 0.54 + 0.5 * x * x, 0.0125 * sqrt(max(0, 1 - (x / 0.19) ^ 2)), px * 1.4)
	return max(line, 0.42 * stroke(y + 0.625 + 0.3 * x * x, 0.011 * sqrt(max(0, 1 - (x / 0.1) ^ 2)), px * 3))
end
-- sobrancelha do Modo Sábio: um traço só, que nasce fino, engorda e termina em ponta; `drop` = quanto ela desce
local function bar(side: number, y: number, drop: number, px: number): number
	local t = (side - 0.1) / 0.62
	if t <= 0 or t >= 1 then
		return 0
	end
	return stroke(y - 0.25 - 0.17 * t - 0.035 * sin(t * math.pi) + drop, 0.036 * smooth(t / 0.35) ^ 0.7 * (1 - t ^ 3) ^ 0.6, px)
end
-- sobrancelha dos olhos acesos: grossa, ponta afiada perto do nariz e cortada de viés do lado de fora
local function slab(side: number, y: number, drop: number, px: number): number
	local t = (side - 0.09) / 0.66
	if t <= 0 or t >= 1.1 then
		return 0
	end
	local middle = 0.268 + 0.23 * t - 0.055 * t * t + 0.03 * sin(clamp(t, 0, 1) * math.pi) - drop
	local half = 0.052 * smooth(t / 0.5) ^ 0.75
	return clamp((half - abs(y - middle)) / px + 0.5, 0, 1) * clamp((0.735 + (y - middle) * 0.55 - side) / px + 0.5, 0, 1)
end
-- os riscos da pele: a dobra entre a sobrancelha e o olho, duas linhas embaixo e o nariz. Devolve a força (0 a 1); a dobra é só uma sombra
local function creases(x: number, y: number, px: number): number
	local side = abs(x)
	local function line(from: number, to: number, y0: number, y1: number, bow: number, thick: number): number
		local t = (side - from) / (to - from)
		if t <= 0 or t >= 1 then
			return 0
		end
		return stroke(y - (y0 + (y1 - y0) * t + bow * sin(t * math.pi)), thick * sin(t * math.pi) ^ 0.6, px)
	end
	local ink = max(line(0.36, 0.62, -0.268, -0.232, 0.018, 0.0085), 0.8 * line(0.58, 0.71, -0.188, -0.146, -0.012, 0.007))
	ink = max(ink, 0.2 * line(0.24, 0.73, 0.165, 0.278, 0.075, 0.021))
	-- nariz: um risco que desce engrossando e dobra para um lado só
	if x > -0.02 and x < 0.12 and y < -0.2 and y > -0.4 then
		local t = (-0.2 - y) / 0.165
		if t < 1 then
			ink = max(ink, clamp((0.013 * t ^ 1.3 - abs(x - 0.012 - 0.022 * t)) / px + 0.5, 0, 1) * smooth(t * 8))
		end
		local q = (x - 0.022) / 0.085
		if q > 0 and q < 1 then
			ink = max(ink, stroke(y + 0.366 + 0.012 * q, 0.011 * (1 - q) ^ 0.7, px))
		end
	end
	return ink
end
-- olhos fechados: a pálpebra descida, grossa, e as sobrancelhas franzidas
local function shut(x: number, y: number, px: number): (number, number, number, number)
	local side = abs(x)
	local t = (side - 0.1) / 0.62
	local lid = stroke(y + 0.1 - 0.12 * t + 0.085 * sin(clamp(t, 0, 1) * math.pi), 0.03 * smooth(t / 0.35) * smooth((1.08 - t) / 0.16), px)
	local line, lip = max(lid, slab(side, y, 0.05, px), creases(x, y, px)), mouth(x, y, px)
	if lip > line then
		return MOUTH[1], MOUTH[2], MOUTH[3], lip
	end
	return 14, 9, 14, line
end
-- olhos acesos: angulosos e zangados. O canto de dentro é uma ponta que desce para o nariz; o de fora é cortado de viés; a pálpebra de cima é uma faixa preta pesada
local IRIS = { x = 0.425, y = 0.012, r = 0.17 }
local IN, OUT = 0.1, 0.725 -- os cantos
local function lids(side: number): (number, number)
	local t = clamp((side - IN) / (OUT - IN), 0, 1)
	local up = -0.16 + 0.325 * sin(math.min(t / 0.66, 1) * math.pi / 2) ^ 0.95 - 0.055 * smooth((t - 0.66) / 0.34)
	local low = max(-0.16 + 0.055 * t, -0.115 + (side - 0.668) * 3.9)
	return up, math.min(low, up)
end
-- a beira de fora da tinta: a faixa de cima engrossa, passa do canto e termina numa asa curta
local function rimOf(side: number): (number, number)
	local t = (side - 0.07) / 0.7
	local up, low = lids(clamp(side, IN, OUT))
	local floor = if side > 0.668 then -0.16 + 0.055 * (0.668 - IN) / (OUT - IN) else low
	return up + 0.004 + 0.062 * smooth(t / 0.4) - 0.17 * max(0, side - OUT) - 0.3 * max(0, IN - side), max(floor - 0.006 - 0.022 * smooth(t / 0.5) + 0.3 * max(0, IN - side), -0.137 + (side - 0.69) * 2.9)
end
-- devolve a cor e, por último, quanto da íris aparece ali (o resto é pálpebra)
local function lit(x: number, y: number, px: number): (number, number, number, number, number)
	local side = abs(x)
	local step = 0.003 -- a inclinação da beira ali: a borda fica lisa mesmo onde ela sobe a pique
	local up, low = lids(side)
	local u2, l2 = lids(side + step)
	local top, bottom = rimOf(side)
	local t2, b2 = rimOf(side + step)
	local function under(edge: number, next: number): number
		return clamp((edge - y) / sqrt(1 + ((next - edge) / step) ^ 2) / px + 0.5, 0, 1)
	end
	local inside = if side > IN and side < OUT then under(up, u2) * (1 - under(low, l2)) else 0
	local shell = if side > 0.07 and side < 0.8 and top > bottom then under(top, t2) * (1 - under(bottom, b2)) else 0
	local line = max(shell * (1 - inside), slab(side, y, 0, px), creases(x, y, px))
	local lip = mouth(x, y, px)
	if lip > line then
		return MOUTH[1], MOUTH[2], MOUTH[3], lip, 0
	end
	local alpha = max(inside, line)
	if alpha == 0 then
		return 0, 0, 0, 0, 0
	end
	local k = line / alpha
	local r = sqrt((side - IRIS.x) ^ 2 + (y - IRIS.y) ^ 2) / IRIS.r
	local shade = 0.66 + 0.34 * clamp((up - y) / 0.1, 0, 1) -- a sombra da pálpebra
	local flush = 0.3 * exp(-max(0, r - 1) * 5) + 0.2 * smooth((0.24 - side) / 0.12) -- avermelhado em volta da íris e no canto de dentro
	local red, green, blue = 255 * shade, 250 * shade * (1 - flush), 248 * shade * (1 - flush)
	return red * (1 - k) + 14 * k, green * (1 - k) + 8 * k, blue * (1 - k) + 12 * k, alpha, inside
end
-- SANGUE. Cada fio nasce na pálpebra, serpenteia pela bochecha e engrossa na gota da ponta. `w` = meia grossura do fio naquela altura
type Run = { x: number, lean: number, top: number, stop: number, wide: number, seed: number, from: number, till: number } -- from/till = quando corre (0 a 1)
local RUNS: { Run } = {
	{ x = 0.355, lean = 0.05, top = -0.1, stop = -0.99, wide = 0.044, seed = 1.7, from = 0.08, till = 0.72 }, -- os principais, um de cada lado
	{ x = -0.375, lean = 0.02, top = -0.1, stop = -1.01, wide = 0.041, seed = 4.4, from = 0.12, till = 0.84 },
	{ x = 0.5, lean = -0.02, top = -0.08, stop = -0.62, wide = 0.026, seed = 8.1, from = 0.26, till = 0.75 }, -- mais curtos, do lado de fora
	{ x = -0.505, lean = -0.03, top = -0.08, stop = -0.78, wide = 0.028, seed = 2.9, from = 0.34, till = 1 },
	{ x = -0.215, lean = -0.05, top = -0.13, stop = -0.5, wide = 0.019, seed = 6.3, from = 0.42, till = 0.85 }, -- rente ao nariz
	{ x = 0.235, lean = -0.045, top = -0.13, stop = -0.7, wide = 0.021, seed = 9.6, from = 0.3, till = 0.95 },
	{ x = 0.605, lean = 0.03, top = -0.04, stop = -0.36, wide = 0.015, seed = 3.3, from = 0.5, till = 0.9 }, -- do canto de fora
	{ x = -0.6, lean = 0.02, top = -0.04, stop = -0.42, wide = 0.016, seed = 7.2, from = 0.56, till = 0.96 },
}
local function meander(run: Run, y: number): number
	local d, s = run.top - y, run.seed
	return run.x + (if run.x > 0 then 1 else -1) * run.lean * d + (0.014 * sin(d * 9 + s) + 0.007 * sin(d * 23 + s * 2)) * smooth(d / 0.15)
end
-- cor, força e o momento (0 a 1) em que o sangue chega a esse ponto
local function blood(x: number, y: number, px: number): (number, number, number, number, number)
	local best, where, body, when = 0, 0, 0, 1
	for _, run in ipairs(RUNS) do
		if y < run.top and y > run.stop - 0.05 and abs(x - run.x) < 0.16 then
			local down = (run.top - y) / (run.top - run.stop)
			local s = run.seed
			local swell = 0.5 + 0.5 * sin(y * 17 + s) * sin(y * 41 + s * 2.3)
			local w = run.wide * (0.5 + 0.5 * swell + 0.35 * smooth((0.12 - down) / 0.12) + 0.75 * smooth((down - 0.86) / 0.1)) -- largo onde nasce e na gota
			if down > 0.97 then
				w *= sqrt(max(0, 1 - ((down - 0.97) / 0.075) ^ 2))
			end
			local d = x - meander(run, y)
			local cover = if w > 0 then clamp((w - abs(d)) / px + 0.5, 0, 1) else 0
			if cover > best then
				best, where, body, when = cover, d / w, 0.62 + 0.38 * max(swell, smooth((down - 0.86) / 0.1)), run.from + (run.till - run.from) * clamp(down, 0, 1) ^ 1.15
			end
		end
	end
	-- a poça: enche a pálpebra de baixo e transborda com a beira rasgada; em volta, a pele fica manchada
	local side, s = abs(x), if x > 0 then 1 else -1
	local t = (side - 0.13) / 0.5
	local stain = 0
	if t > 0 and t < 1 then
		local _, low = lids(side)
		local deep = 0.1 * sin(t * math.pi) ^ 0.6 * (0.62 + 0.38 * sin(side * 47 + s * 2) * sin(side * 21 + s))
		local cover = clamp((low + 0.02 - y) / px + 0.5, 0, 1) * clamp((y - low + deep) / px + 0.5, 0, 1)
		if cover > best then
			best, where, body, when = cover, clamp((low - deep * 0.45 - y) / max(deep, 0.01) * 1.5, -1, 1), 0.8, 0.12 * abs(t - 0.5) * 2
		end
		stain = 0.52 * smooth((y - low + deep + 0.15) / 0.15) * (if y < low + 0.02 then 1 else 0) * (0.6 + 0.4 * sin(x * 60) * sin(y * 52)) * sin(t * math.pi)
	end
	if best <= 0 then
		return 112, 12, 14, stain, 0.2
	end
	-- grosso = quase preto; fino = vermelho vivo que deixa ver a pele. A beira seca é mais escura e um filete de luz corre de um lado
	local dome = sqrt(max(0, 1 - clamp(where, -1, 1) ^ 2))
	local thick = dome * body
	local rim = smooth((abs(where) - 0.6) / 0.4) * 0.5 -- a beira seca primeiro e escurece
	local clot = smooth((sin(x * 71 + y * 13) * sin(y * 37 - x * 29) - 0.35) / 0.4) * body -- partes grossas, coaguladas
	local shine = 0.42 * clamp(1 - abs(where + 0.4) / 0.13, 0, 1) * body * smooth(0.9 * sin(y * 27 + s * 2) - 0.1) * (1 - clot) -- só reflexos curtos, de coisa molhada
	local red, green, blue = (158 - 82 * thick) * (1 - 0.4 * clot), 9 - 6 * thick, 11 - 6 * thick
	red, green, blue = red * (1 - rim), green * (1 - rim), blue * (1 - rim)
	return red + 150 * shine, green + 128 * shine, blue + 128 * shine, best * (0.8 + 0.19 * thick), when
end
-- respingo no chão: bolhas redondas que se fundem numa poça lisa, com braços curtos e pingos em volta (x e y de -1 a 1)
local function splat(seed: number): Paint
	local function luck(i: number): number -- 0 a 1, sempre igual para o mesmo desenho
		return (sin(i * 12.9898 + seed * 78.233) * 43758.5453) % 1
	end
	local blobs: { { number } } = { { 0, 0, 0.36 } } -- x, y, raio
	for i = 1, 7 do -- em volta do meio: a beira ondula sem ficar pontuda
		local a, far = i * 0.9 + luck(i) * 0.7, 0.2 + 0.2 * luck(i + 20)
		table.insert(blobs, { cos(a) * far, sin(a) * far, 0.12 + 0.12 * luck(i + 40) })
	end
	for i = 1, 3 do -- os braços: uma fila de gotas cada vez menores
		local a = i * 2.1 + luck(i + 60) * 1.4
		for k = 1, 4 do
			blobs[#blobs + 1] = { cos(a) * (0.36 + 0.095 * k), sin(a) * (0.36 + 0.095 * k), 0.078 - 0.013 * k }
		end
	end
	local drops: { { number } } = {} -- pingos soltos, esticados para fora
	for i = 1, 12 do
		drops[i] = { luck(i + 80) * 6.283, 0.62 + 0.3 * luck(i + 100), 0.014 + 0.045 * luck(i + 120) ^ 2 }
	end
	return function(x: number, y: number, px: number)
		local sum = 0
		for _, b in ipairs(blobs) do
			sum += exp(((sqrt((x - b[1]) ^ 2 + (y - b[2]) ^ 2) - b[3])) * -26)
		end
		local inner = math.log(sum + 1e-9) / 26
		for _, d in ipairs(drops) do
			local c, z = cos(d[1]), sin(d[1])
			local along, off = x * c + y * z - d[2], y * c - x * z
			inner = max(inner, d[3] - sqrt((along * 0.6) ^ 2 + off * off))
		end
		if inner <= -px then
			return 0, 0, 0, 0
		end
		local deep = smooth(inner / 0.26)
		local a = math.atan2(y, x)
		local shine = 0.75 * clamp(1 - abs(inner - 0.07) / 0.028, 0, 1) * smooth((cos(a - 2.2) - 0.35) / 0.4) + 0.3 * smooth(1 - sqrt((x + 0.1) ^ 2 + (y - 0.13) ^ 2 * 5) / 0.2)
		return 96 - 58 * deep + 62 * shine, 4 - 2 * deep + 46 * shine, 6 - 3 * deep + 46 * shine, clamp(inner / px + 0.5, 0, 1) * (0.88 + 0.1 * deep)
	end
end

local images: { [string]: Content } = {}
local sheets: { [string]: buffer } = {} -- os desenhos do rosto, para tirar deles a boca ou a sobrancelha (fitted)
local state: { [string]: string } = {} -- "Rosto" e "Tela": pintando, pronto, falhou
local function paint(name: string, wide: number, high: number, box: { number }, how: Paint, twin: string?, rows: { { number } }?): (buffer, EditableImage)
	local pixels = buffer.create(wide * high * 4)
	local other = if twin then buffer.create(wide * high * 4) else nil
	local px = (box[2] - box[1]) / wide
	local since = os.clock()
	for j = 0, high - 1 do
		local y = box[4] - (j + 0.5) / high * (box[4] - box[3])
		local used = rows == nil
		for _, row in ipairs(rows or {}) do
			used = used or (y > row[1] and y < row[2]) -- o resto do desenho é vazio: nem calcula
		end
		for i = 0, if used then wide - 1 else -1 do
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
	local size, made: EditableImage? = Vector2.new(wide, high), nil
	for id, data in pairs({ [name] = pixels, [twin or name] = other or pixels }) do
		local img = AssetService:CreateEditableImage({ Size = size })
		if not img then
			error("sem memória para a imagem")
		end
		img:WritePixelsBuffer(Vector2.zero, size, data)
		images[id] = Content.fromObject(img)
		made = if id == name then img else made
	end
	return pixels, made :: EditableImage
end
local EYE = { -1.25, 1.35, -0.72, 1.12 } -- o quadro de um olho, nas medidas dele
local function make(group: string, how: () -> ())
	if state[group] == nil then
		state[group] = "pintando"
		state[group] = if pcall(how) then "pronto" else "falhou"
	end
end
local FACE_SIZE = 768
local function pause(since: number): number -- divide o trabalho em pedaços de 4 ms
	if os.clock() - since > 0.004 then
		task.wait()
		return os.clock()
	end
	return since
end
-- O DESENHO QUE GIRA NO ROSTO. Cada olho tem uma imagem pequena e bem fina (UNIT pontos por medida do rosto), já recortada pela pálpebra, por cima do
-- rosto parado. A volta é pronta em quadros, feitos só quando alguém usa aquela fase; `turnFace` só troca o quadro. O desenho se repete a cada
-- `Sweep` graus (três faíscas: 120; a estrela: 120; o sol: 72), então basta esse pedaço da volta
local UNIT = 480
type Loop = { Sweep: number, Count: number, Sides: { string }, Box: { number } } -- Box = pedaço do rosto: x de dentro, x de fora, y de baixo, y de cima
local AROUND = { IRIS.x - 0.19, IRIS.x + 0.19, IRIS.y - 0.19, IRIS.y + 0.19 }
local BOTH = { "E", "D" }
local SAGE: { number }
do -- o par de olhos do arquivo, com a mesma distância entre eles, do tamanho do rosto
	local box, unit, middle = OlhosSabio.Box, 0.84 / (OlhosSabio.Middle - OlhosSabio.Box[1]), 270
	SAGE = { (OlhosSabio.Middle - box[3]) * unit, (OlhosSabio.Middle - box[1]) * unit, IRIS.y + (middle - box[4]) * unit, IRIS.y + (middle - box[2]) * unit }
end
local WHOLE = { 0.06, 0.76, -0.2, 0.22 }
local LOOPS: { Loop } = {
	{ Sweep = 360, Count = 24, Sides = BOTH, Box = AROUND }, { Sweep = 180, Count = 18, Sides = BOTH, Box = AROUND },
	{ Sweep = 120, Count = 15, Sides = BOTH, Box = AROUND }, { Sweep = 120, Count = 15, Sides = BOTH, Box = AROUND },
	{ Sweep = 72, Count = 12, Sides = { "E" }, Box = WHOLE }, { Sweep = 360, Count = 1, Sides = { "D" }, Box = WHOLE }, -- o Sol de Brasa e o Eclipse tomam o olho todo
	{ Sweep = 360, Count = 1, Sides = BOTH, Box = SAGE }, -- Modo Sábio: o desenho inteiro do olho, parado
}
type Spin = { map: buffer?, spots: { { number } }, frames: { [string]: { buffer } }, images: { [string]: EditableImage }, size: Vector2, shown: number, baking: boolean }
local spins: { Spin } = {}
local MAP = 224 -- quanto há de tinta em cada ponto da íris parada; os quadros são lidos daqui, misturando os quatro pontos vizinhos
local function inkMap(kind: number): buffer
	local map, since = buffer.create((MAP + 1) * (MAP + 1)), os.clock()
	for j = 0, MAP do
		for i = 0, MAP do
			local sum = 0
			for s = 0, 3 do -- quatro amostras em losango
				local x = (i + ({ -0.125, 0.375, 0.125, -0.375 })[s + 1]) / MAP * 2.04 - 1.02
				local y = (j + ({ -0.375, -0.125, 0.375, 0.125 })[s + 1]) / MAP * 2.04 - 1.02
				sum += if ink(x * 1.02, y * 1.02, kind) then 1 else 0
			end
			buffer.writeu8(map, j * (MAP + 1) + i, sum * 63.75 // 1)
		end
		since = pause(since)
	end
	return map
end
-- o quadro `n` da volta, um para cada lado
local function bake(kind: number, n: number)
	local spin, loop = spins[kind], LOOPS[kind]
	local a = rad((n - 1) / loop.Count * loop.Sweep)
	local c, s = cos(a), sin(a)
	local since, bytes = os.clock(), spin.size.X * spin.size.Y * 4
	local out: { buffer } = {}
	for i in ipairs(loop.Sides) do
		out[i] = buffer.create(bytes)
	end
	local map = spin.map
	for i, p in ipairs(spin.spots) do
		local k = p[5] -- Eclipse, e o vermelho em volta do Sol de Brasa: a tinta já vem pronta
		if map and k < 0 then
			local u, v = clamp((p[3] * c + p[4] * s + 1.02) / 2.04 * MAP, 0, MAP - 0.001), clamp((p[4] * c - p[3] * s + 1.02) / 2.04 * MAP, 0, MAP - 0.001)
			local ui, vi = u // 1, v // 1
			local fu, fv, at = u - ui, v - vi, vi * (MAP + 1) + ui
			k = ((buffer.readu8(map, at) * (1 - fu) + buffer.readu8(map, at + 1) * fu) * (1 - fv) + (buffer.readu8(map, at + MAP + 1) * (1 - fu) + buffer.readu8(map, at + MAP + 2) * fu) * fv) / 255
		end
		local word = p[6] + (p[7] * (1 - k) + p[10] * k) // 1 + (p[8] * (1 - k) + p[11] * k) // 1 * 256 + (p[9] * (1 - k) + p[12] * k) // 1 * 65536
		for q, side in ipairs(loop.Sides) do
			buffer.writeu32(out[q], if side == "D" then p[1] else p[2], word)
		end
		if i % 256 == 0 then
			since = pause(since)
		end
	end
	for q, side in ipairs(loop.Sides) do
		spin.frames[side][n] = out[q]
	end
end
-- prepara o olho de uma fase, parado no primeiro quadro
local function paintSpin(kind: number)
	local loop = LOOPS[kind]
	local box = loop.Box
	local wide, high = math.round((box[2] - box[1]) * UNIT), math.round((box[4] - box[3]) * UNIT)
	local spin: Spin = { map = nil, spots = {}, frames = {}, images = {}, size = Vector2.new(wide, high), shown = 1, baking = false }
	local since, px = os.clock(), 1 / UNIT
	for j = 0, high - 1 do
		local y = box[4] - (j + 0.5) * px
		for i = 0, wide - 1 do
			local x = box[1] + (i + 0.5) * px
			local dx, dy = (x - IRIS.x) / IRIS.r, (y - IRIS.y) / IRIS.r
			local r = sqrt(dx * dx + dy * dy)
			local whole = kind == 5 and r >= 1
			local cover = if kind >= 5 then 1 else clamp((1 - r) * IRIS.r / px + 0.5, 0, 1)
			if cover > 0 then
				local _, _, _, _, seen = lit(x, y, px)
				if seen > 0 then
					local up = lids(x)
					local alpha = (seen * cover * 255) // 1 * 16777216
					local light = glass(dx, dy) -- parado por cima do desenho que gira
					local function add(k: number, a: number, b: number, c: number, a2: number, b2: number, c2: number, shade: number)
						local function mix(v: number, white: number): number
							return clamp(v * shade * (1 - light) + white * light, 0, 255)
						end
						table.insert(spin.spots, { (j * wide + i) * 4, (j * wide + wide - 1 - i) * 4, dx, dy, k, alpha, mix(a, 255), mix(b, 246), mix(c, 252), mix(a2, 255), mix(b2, 246), mix(c2, 252) })
					end
					local lid = 0.6 + 0.4 * clamp((up - y) / 0.11, 0, 1) -- a sombra da pálpebra
					if kind == 6 then
						local k, a, b, c = eclipse(dx, dy, px / IRIS.r)
						add(k, a, b, c, NIGHT[1], NIGHT[2], NIGHT[3], lid)
					elseif whole then
						local near = 1 + 0.7 * exp(-(r - 1) * 4)
						local rim = clamp((r - 1) * IRIS.r / px, 0, 1) -- emenda lisa com a borda escura da íris
						add(0, 10 + (BLAZE[1] * near - 10) * rim, 4 + (BLAZE[2] * near - 4) * rim, 8 + (BLAZE[3] * near - 8) * rim, 0, 0, 0, lid)
					else
						local a, b, c = ember(r, kind)
						add(-1, a, b, c, 12, 3, 8, lid)
					end
				end
			end
		end
		since = pause(since)
	end
	if kind < 6 then
		spin.map = inkMap(kind)
	end
	for _, side in ipairs(loop.Sides) do
		spin.frames[side] = {}
	end
	spins[kind] = spin
	bake(kind, 1)
	for _, side in ipairs(loop.Sides) do
		local img = AssetService:CreateEditableImage({ Size = spin.size })
		if not img then
			error("sem memória para a imagem")
		end
		img:WritePixelsBuffer(Vector2.zero, spin.size, spin.frames[side][1])
		spin.images[side], images["Olho" .. kind .. side] = img, Content.fromObject(img)
	end
end
-- os olhos do Modo Sábio: o desenho aberto, a pálpebra na metade e fechada, um de cada lado
local LIDS = { 0, 0.55, 1 }
local function paintSage()
	local wide = 620
	local high = math.round(wide * (SAGE[4] - SAGE[3]) / (SAGE[2] - SAGE[1]))
	local size, since = Vector2.new(wide, high), os.clock()
	for n, shut in ipairs(LIDS) do
		local left = OlhosSabio.paint(wide, high, shut, function()
			since = pause(since)
		end)
		local right = buffer.create(wide * high * 4)
		for j = 0, high - 1 do
			for i = 0, wide - 1 do
				buffer.writeu32(right, (j * wide + wide - 1 - i) * 4, buffer.readu32(left, (j * wide + i) * 4))
			end
			since = pause(since)
		end
		for side, data in pairs({ E = left, D = right }) do
			local img = AssetService:CreateEditableImage({ Size = size })
			if not img then
				error("sem memória para a imagem")
			end
			img:WritePixelsBuffer(Vector2.zero, size, data)
			images["Sabio" .. n .. side] = Content.fromObject(img)
			if n == 1 then
				images["Olho7" .. side] = images["Sabio1" .. side]
			end
		end
	end
end
local function turnFace(kind: number, angle: number) -- graus
	local loop, spin = LOOPS[kind], spins[kind]
	if not spin or loop.Count == 1 then
		return
	end
	if not spin.baking then
		spin.baking = true
		task.spawn(function()
			for n = 2, loop.Count do
				bake(kind, n)
			end
		end)
	end
	local n = math.floor(angle / loop.Sweep * loop.Count) % loop.Count + 1
	if n ~= spin.shown and spin.frames[loop.Sides[#loop.Sides]][loop.Count] then -- só gira com a volta inteira pronta
		spin.shown = n
		for side, img in pairs(spin.images) do
			img:WritePixelsBuffer(Vector2.zero, spin.size, spin.frames[side][n])
		end
	end
end
-- o giro de anime: um arranco rápido que vai freando, um respiro, e de novo. `fresh` = segundos desde que os olhos abriram ou mudaram de fase
local function whirl(clock: number, fresh: number): number -- graus por segundo
	return 30 + 620 * exp(-(clock % 2.4) * 2.8) + 1100 * exp(-fresh * 3)
end
-- o sangue é pintado uma vez e separado por momentos: cada olhar que sangra vai recebendo os pedaços, e os fios correm de verdade
local FLOW = 60
local flow: { { number } } = {} -- por momento: lugar, cor, lugar, cor...
local function paintBlood()
	local px, since = 2 / FACE_SIZE, os.clock()
	for n = 1, FLOW do
		flow[n] = {}
	end
	for j = 0, FACE_SIZE - 1 do
		local y = FACE[4] - (j + 0.5) * px
		if y < 0.06 then
			for i = 0, FACE_SIZE - 1 do
				local r, g, b, a, when = blood((i + 0.5) * px - 1, y, px)
				if a > 0.004 then
					local list = flow[clamp(math.ceil(when * FLOW), 1, FLOW)]
					table.insert(list, (j * FACE_SIZE + i) * 4)
					table.insert(list, clamp(r, 0, 255) // 1 + clamp(g, 0, 255) // 1 * 256 + clamp(b, 0, 255) // 1 * 65536 + clamp(a, 0, 1) * 255 // 1 * 16777216)
				end
			end
			since = pause(since)
		end
	end
end
-- o rosto serve para qualquer jogador; os dois olhos grandes, só para quem tem o poder
function OlharTempestade.preload(mine: boolean?)
	make("Rosto", function()
		paint("Pele", 128, 128, FACE, patch)
		sheets.Fechados = paint("Fechados", FACE_SIZE, FACE_SIZE, FACE, shut, nil, { { -0.42, 0.52 }, { -0.7, -0.5 } })
		sheets.Acesos = paint("Acesos", FACE_SIZE, FACE_SIZE, FACE, lit, nil, { { -0.42, 0.56 }, { -0.7, -0.5 } })
		for kind = 1, #LOOPS - 1 do
			paintSpin(kind)
		end
		paintSage()
		sheets.SabioBoca = paint("SabioBoca", FACE_SIZE, FACE_SIZE, FACE, function(x: number, y: number, px: number) -- as sobrancelhas sobem para dar lugar à pintura
			local brow, lip = bar(abs(x), y, -0.13, px), mouth(x, y, px)
			if lip > brow then
				return MOUTH[1], MOUTH[2], MOUTH[3], lip
			end
			return 14, 9, 14, brow
		end, nil, { { 0.2, 0.75 }, { -0.7, -0.5 } })
		paint("Halo", 160, 160, { -1, 1, -1, 1 }, function(x: number, y: number) -- a luz em volta da íris: fraca no meio, para o desenho continuar à vista
			local r = sqrt(x * x + y * y)
			return 255, 255, 255, if r < 0.41 then 0.04 + 0.5 * (r / 0.41) ^ 4 else 0.54 * max(0, 1 - (r - 0.41) / 0.59) ^ 1.7
		end)
		paintBlood()
		paint("Conta", 40, 64, { -1, 1, -1.6, 1.6 }, function(x: number, y: number, px: number) -- a gota que escorre pelo fio: ponta fina em cima, barriga embaixo
			local w = if y > -0.7 then 0.8 * smooth((1.5 - y) / 2.2) ^ 0.8 else 0.8 * sqrt(max(0, 1 - ((y + 0.7) / 0.85) ^ 2))
			local d = if w > 0 then abs(x) / w else 9
			local light = clamp(1 - sqrt((x + 0.28) ^ 2 * 3 + (y + 0.55) ^ 2) / 0.42, 0, 1)
			return 150 - 60 * d ^ 3 + 105 * light, 8 + 130 * light, 14 + 130 * light, clamp((w - abs(x)) / px + 0.5, 0, 1) * (if d < 9 then 0.96 else 0)
		end)
		for i = 1, 3 do
			paint("Respingo" .. i, 160, 160, { -1, 1, -1, 1 }, splat(i * 1.9))
		end
	end)
	if mine then
		make("Tela", function()
			paint("AbertoD", 800, 566, EYE, open, "AbertoE")
			paint("FechadoD", 800, 566, EYE, closed, "FechadoE")
			paint("TracoD", 800, 566, EYE, brow, "TracoE")
			paint("AbertoR", 800, 566, EYE, function(u: number, v: number, px: number)
				return rings(u, v, px, 6)
			end)
			paint("AbertoB", 800, 566, { -EYE[2], -EYE[1], EYE[3], EYE[4] }, function(u: number, v: number, px: number) -- do lado esquerdo: espelhado
				return rings(-u, v, px, 5)
			end)
			for kind = 0, 6 do
				paint("Iris" .. kind, 384, 384, { -1, 1, -1, 1 }, function(x: number, y: number, px: number)
					return iris(x, y, px, kind)
				end)
			end
			paint("Reflexo", 96, 96, { -1, 1, -1, 1 }, gloss)
			paint("Brilho", 96, 96, { -1, 1, -1, 1 }, glow)
			paint("Borda", 160, 160, { -1, 1, -1, 1 }, edge)
			paint("Riscos", 512, 288, { -1.78, 1.78, -1, 1 }, streaks)
			for i = 1, 3 do
				paint("Caco" .. i, 96, 96, { -1, 1, -1, 1 }, shard(i))
			end
		end)
	end
end
function OlharTempestade.ready(): boolean
	return state.Tela == "pronto" and state.Rosto == "pronto"
end

--------------------------------------------------------------------------------
-- O ROSTO: desenhado na cabeça. Primeiro olhos fechados, depois acesos, com o sangue descendo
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
-- O ROSTO é uma casca de tiras finas dobrada em volta da cabeça, rente a ela: cada tira mostra o seu pedaço do desenho por um SurfaceGui, o mesmo
-- caminho dos olhos grandes da tela (ImageLabel + EditableImage). O Decal com EditableImage não aparecia no jogo: não voltar para ele.
-- Cabeça que não é a clássica (rosto dentro da textura, malha própria): enquanto os olhos estão acesos ela fica escondida e no lugar entra uma cabeça
-- padrão, na mesma cor de pele. Máscaras e óculos também saem da frente
type Layer = { ImageLabel }
type Mask = { brow: boolean, lips: boolean, head: BasePart, sheet: Part?, shell: Model, guis: { SurfaceGui }, tall: number, hidden: { { any } }, lid: number?, shut: Layer, lit: Layer, blood: Layer, iris: { [string]: Layer }, beads: { Layer }, bled: number, lamp: PointLight, halo: { [string]: Layer }, sparks: { [string]: ParticleEmitter }, red: EditableImage?, wet: number, stage: number, bornAt: number, openAt: number }
local masks: { [Model]: Mask } = {}
local RADIUS, OVER = 0.6, 0.012 -- a cabeça clássica é um cilindro de 1,2 de lado a lado; a casca fica um fio acima dela
-- as duas voltas da casca: altura e raio em cima e embaixo (a de baixo entra com a curva do queixo), quantas tiras e até que lado vai (seno)
local ROWS = { { 0.42, RADIUS, -0.4, RADIUS, 10, 0.9 }, { -0.4, RADIUS, -0.57, 0.53, 6, 0.62 } }
local SHARP = 2 -- pontos da tela de cada tira por ponto do desenho
local FULL = FACE_SIZE * SHARP
-- quem escolheu boca ou sobrancelha na página APARÊNCIA continua com as suas: o desenho do rosto entra sem elas. Cada versão é feita uma vez, quando alguém precisa
local BROWS: { [string]: number } = { Fechados = 0.1, Acesos = 0.238, SabioBoca = 0.2 } -- daqui para cima só há sobrancelha
local LIPS = -0.4 -- daqui para baixo só há boca
local function fitted(name: string, brow: boolean, lips: boolean): Content?
	local pixels = sheets[name]
	if not pixels or not (brow or lips) then
		return images[name]
	end
	local key = name .. (if brow then "B" else "") .. (if lips then "L" else "")
	if not images[key] then
		local copy = buffer.create(buffer.len(pixels))
		local from = if brow then math.ceil((FACE[4] - BROWS[name]) / 2 * FACE_SIZE) else 0
		local to = if lips then math.floor((FACE[4] - LIPS) / 2 * FACE_SIZE) else FACE_SIZE
		buffer.copy(copy, from * FACE_SIZE * 4, pixels, from * FACE_SIZE * 4, (to - from) * FACE_SIZE * 4)
		if lips then -- o nariz do desenho sai junto com a boca: quem escolheu o rosto já tem o dele
			local left, wide = math.floor(0.42 * FACE_SIZE), math.ceil(0.16 * FACE_SIZE)
			for row = math.floor((FACE[4] + 0.17) / 2 * FACE_SIZE), to - 1 do
				buffer.fill(copy, (row * FACE_SIZE + left) * 4, 0, wide * 4)
			end
		end
		local ok, img = pcall(function()
			return AssetService:CreateEditableImage({ Size = Vector2.new(FACE_SIZE, FACE_SIZE) })
		end)
		if not ok or not img then
			return images[name]
		end
		img:WritePixelsBuffer(Vector2.zero, Vector2.new(FACE_SIZE, FACE_SIZE), copy)
		images[key] = Content.fromObject(img)
	end
	return images[key]
end
local HALO = 0.44 -- até onde vai a luz em volta da íris
local LAP = 2 -- cada tira passa este tanto por cima das vizinhas: sem fresta entre elas
-- põe um desenho pequeno no lugar certo do rosto, na tira em que ele está
local function spot(l: ImageLabel, x: number, y: number, wide: number, high: number)
	l.Position = UDim2.fromOffset((x + 1) / 2 * FULL - (l:GetAttribute("X") :: number), (FACE[4] - y) / 2 * FULL - (l:GetAttribute("Y") :: number))
	l.Size = UDim2.fromOffset(wide / 2 * FULL, high / 2 * FULL)
end
local function shellOf(carrier: BasePart, tall: number): (Model, { SurfaceGui }, { [string]: Layer })
	local shell, guis, layers = Instance.new("Model"), {}, { Fechados = {}, Sangue = {}, Acesos = {}, IrisE = {}, IrisD = {}, Conta1 = {}, Conta2 = {}, HaloE = {}, HaloD = {} } :: { [string]: Layer }
	shell.Name = "OlharFolha"
	local full = FULL
	for _, row in ipairs(ROWS) do
		local y0, r0, y1, r1, count, reach = row[1], row[2], row[3], row[4], row[5], row[6]
		local tilt, high = math.atan2(r0 - r1, y0 - y1), sqrt((y0 - y1) ^ 2 + (r0 - r1) ^ 2)
		local middle = (r0 + r1) / 2 + OVER
		local edge = math.asin(reach)
		local top, bottom = math.round((0.5 - y0 / (2 * RADIUS)) * full), math.round((0.5 - y1 / (2 * RADIUS)) * full)
		for i = 1, count do
			local a0, a1 = edge * (2 * (i - 1) / count - 1), edge * (2 * i / count - 1) -- da esquerda para a direita de quem olha
			local left, right = math.round((0.5 + sin(a0) / 2) * full) - LAP, math.round((0.5 + sin(a1) / 2) * full) + LAP
			local at = CFrame.new(0, (y0 + y1) / 2 * tall, 0) * CFrame.Angles(0, (a0 + a1) / 2, 0) * CFrame.new(0, 0, -(middle * cos((a1 - a0) / 2) + 0.004) * tall) * CFrame.Angles(-tilt, 0, 0)
			local strip = Instance.new("Part")
			strip.Name, strip.Transparency = "Tira", 1
			strip.Size = V(2 * middle * sin((a1 - a0) / 2) * tall * (right - left) / (right - left - 2 * LAP), high * tall, 0.05)
			strip.CanCollide, strip.CanTouch, strip.CanQuery, strip.CastShadow, strip.Massless = false, false, false, false, true
			at *= CFrame.new(0, 0, 0.025) -- a face da frente é que fica rente
			strip.CFrame = carrier.CFrame * at
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = carrier, strip, at
			weld.Parent = strip
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.CanvasSize, gui.ClipsDescendants, gui.LightInfluence = Enum.NormalId.Front, Vector2.new(right - left, bottom - top), true, 1
			gui.Parent = strip
			table.insert(guis, gui)
			for order, name in ipairs({ "Fechados", "Sangue", "Acesos" }) do
				local l = picture(gui, name, order + 1)
				l.Name = "Olhar" .. name
				l.AnchorPoint, l.Position, l.Size = Vector2.zero, UDim2.fromOffset(-left, -top), UDim2.fromOffset(full, full)
				l.Visible = name == "Fechados"
				table.insert(layers[name], l)
			end
			local from, to = left / full * 2 - 1, right / full * 2 - 1 -- que pedaço do rosto esta tira mostra
			for name, near in pairs({ IrisE = { -0.78, -0.04 }, IrisD = { 0.04, 0.78 }, HaloE = { -IRIS.x - HALO, -IRIS.x + HALO }, HaloD = { IRIS.x - HALO, IRIS.x + HALO }, Conta1 = { RUNS[1].x - 0.15, RUNS[1].x + 0.18 }, Conta2 = { RUNS[2].x - 0.18, RUNS[2].x + 0.15 } }) do
				if to > near[1] and from < near[2] and (y0 > 0 or string.sub(name, 1, 4) ~= "Iris") then
					local halo = string.sub(name, 1, 4) == "Halo"
					local l = picture(gui, if string.sub(name, 1, 5) == "Conta" then "Conta" elseif halo then "Halo" else name, if halo then 6 elseif string.sub(name, 1, 4) == "Iris" then 5 else 3)
					l.Name, l.AnchorPoint, l.Visible = "Olhar" .. name, Vector2.zero, false
					l:SetAttribute("X", left)
					l:SetAttribute("Y", top)
					table.insert(layers[name], l)
				end
			end
			strip.Parent = shell
		end
	end
	shell.Parent = carrier
	return shell, guis, layers
end
local function put(layer: Layer, content: Content?, seen: boolean)
	for _, l in ipairs(layer) do
		if content then
			l.ImageContent = content
		end
		l.Visible = seen
	end
end
-- a cabeça padrão que entra no lugar da cabeça da skin
local function newHead(model: Model, head: BasePart): Part
	local tall = if head:IsA("MeshPart") then math.clamp(head.Size.Y / 1.2, 0.5, 3) else 1 -- a cabeça do R6 tem sempre a mesma altura
	local colors = model:FindFirstChildOfClass("BodyColors")
	local p = Instance.new("Part")
	p.Name = "OlharRosto"
	p.Size = V(2, 1, 1) * tall
	p.Color, p.Material = if colors then colors.HeadColor3 else head.Color, Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
	p.CFrame = head.CFrame
	local shape = Instance.new("SpecialMesh")
	shape.MeshType, shape.Scale = Enum.MeshType.Head, V(1.25, 1.25, 1.25)
	shape.Parent = p
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = head, p
	weld.Parent = p
	p.Parent = head
	return p
end
-- a cabeça clássica do Roblox (malha "Head"); qualquer outra tem formato ou rosto próprio
local function classic(head: BasePart): boolean
	local shape = head:FindFirstChildOfClass("SpecialMesh")
	return not head:IsA("MeshPart") and shape ~= nil and shape.MeshType == Enum.MeshType.Head
end
local COVERS = { [Enum.AccessoryType.Face] = true, [Enum.AccessoryType.Eyebrow] = true, [Enum.AccessoryType.Eyelash] = true }
-- tudo o que ficaria por cima dos olhos: o rosto da skin, máscaras, óculos, sobrancelhas
local function covering(model: Model, head: BasePart): { any }
	local list: { any } = {}
	local function mine(d: Instance) -- da página APARÊNCIA só saem os olhos: boca, nariz e sobrancelha são dela mesmo com o olhar aceso
		if (d:IsA("Decal") or d:IsA("BasePart")) and string.sub(d.Name, 1, 14) == "AparenciaOlhos" then
			table.insert(list, d)
		end
	end
	for _, d in ipairs(head:GetChildren()) do
		mine(d)
		if d.Name == "AparenciaRosto" then -- a cabeça clássica da página APARÊNCIA, com o rosto escolhido
			for _, x in ipairs(d:GetChildren()) do
				mine(x)
			end
		elseif d:IsA("Decal") and string.sub(d.Name, 1, 9) ~= "Aparencia" then
			table.insert(list, d)
		end
	end
	for _, item in ipairs(model:GetChildren()) do
		local handle = item:IsA("Accessory") and item:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") and not item:GetAttribute("RoupaSabio") and (COVERS[(item :: Accessory).AccessoryType] or handle:FindFirstChild("FaceFrontAttachment") or handle:FindFirstChild("FaceCenterAttachment")) then
			table.insert(list, handle)
			for _, d in ipairs(handle:GetDescendants()) do
				if d:IsA("Decal") or d:IsA("BasePart") then
					table.insert(list, d)
				end
			end
		end
	end
	return list
end
-- tira da frente o rosto da skin (e a cabeça inteira, se ela não for a clássica) e diz em que cabeça a casca vai: { o que ficou escondido }, a cabeça, a cabeça padrão criada, a altura
local function bare(model: Model, head: BasePart): ({ { any } }, BasePart, Part?, number)
	local hidden: { { any } } = {}
	for _, thing in ipairs(covering(model, head)) do
		table.insert(hidden, { thing, thing.Transparency })
		thing.Transparency = 1
	end
	local carrier: BasePart, sheet: Part? = head, nil
	local classicFace = head:FindFirstChild("AparenciaRosto")
	if classicFace and classicFace:IsA("BasePart") then
		carrier = classicFace -- a cabeça da página APARÊNCIA já é a clássica
	elseif not classic(head) then
		table.insert(hidden, { head, head.Transparency })
		head.Transparency = 1
		sheet = newHead(model, head)
		carrier = sheet :: Part
	end
	local shape = carrier:FindFirstChildOfClass("SpecialMesh")
	local tall = carrier.Size.Y * (if shape then shape.Scale.Y / 1.25 else 1)
	return hidden, carrier, sheet, tall
end
function OlharTempestade.unmask(model: Model)
	local m = masks[model]
	if m then
		masks[model] = nil
		m.shell:Destroy()
		m.lamp:Destroy()
		for _, e in pairs(m.sparks) do
			(e.Parent :: Attachment):Destroy()
		end
		if m.sheet then
			m.sheet:Destroy()
		end
		if m.red then
			(m.red :: EditableImage):Destroy()
		end
		for _, h in ipairs(m.hidden) do
			h[1].Transparency = h[2]
		end
	end
end
function OlharTempestade.masked(model: Model): boolean
	local m = masks[model]
	return m ~= nil and m.shell.Parent ~= nil and m.head.Parent == model
end
-- o que está no rosto agora: olhos acesos?, e quanto do sangue já desceu (0 a 1)
function OlharTempestade.look(model: Model): (boolean, number)
	local m = masks[model]
	if not m then
		return false, 0
	end
	return m.stage > 0, m.wet
end
-- a imagem pintada com esse nome (manchas do chão, fotos e testes)
function OlharTempestade.image(name: string): Content?
	return images[name]
end
-- em que fase estão os olhos deste rosto: 0 = fechados ou sem nada, 1 a 3 = gotas, 4 = a estrela
function OlharTempestade.stage(model: Model): number
	local m = masks[model]
	return if m then m.stage else 0
end
local SHINE: { [number]: Color3 } = { [4] = rgb(255, 34, 44), [5] = rgb(255, 34, 44), [6] = rgb(190, 130, 255), [7] = rgb(255, 190, 60) } -- a cor do brilho de cada desenho (o último, dos anéis lilases)
-- os olhos da última fase brilham: um clarão quando acendem, depois uma luz que respira devagar
local function shine(m: Mask, now: number)
	local age = now - m.openAt
	local flash = exp(-age * 2.2)
	local power = 0.72 + 0.1 * sin(now * 2.6) + 0.18 * flash
	for _, layer in pairs(m.halo) do
		for _, l in ipairs(layer) do
			l.ImageTransparency = 1 - power
		end
	end
	m.lamp.Brightness = 1.3 + 0.25 * sin(now * 2.6) + 2.4 * flash
end
local function drawn(stage: number): boolean -- os olhos do desenho do dono: vêm inteiros e piscam
	return stage == OlharTempestade.Sage or stage == OlharTempestade.Sun
end
local function shines(stage: number): boolean
	return stage == OlharTempestade.Star or stage == OlharTempestade.War or stage == OlharTempestade.Sun
end
local function light(m: Mask, stage: number)
	put(m.lit, fitted(if drawn(stage) then "SabioBoca" else "Acesos", m.brow, m.lips), true) -- os olhos do Sábio vêm inteiros no desenho: embaixo fica só a boca
	m.lamp.Color = if drawn(stage) then rgb(255, 184, 92) else rgb(255, 120, 110)
	for i, side in ipairs(BOTH) do
		local kind = PAIRS[stage][i]
		local box = LOOPS[kind].Box
		put(m.iris[side], images["Olho" .. kind .. side], true)
		for _, l in ipairs(m.iris[side]) do
			spot(l, if side == "D" then box[1] else -box[2], box[4], box[2] - box[1], box[4] - box[3])
		end
	end
	put(m.shut, nil, false)
	m.lid = 1
	for _, g in ipairs(m.guis) do
		g.LightInfluence = 0.35 -- acesos: no escuro continuam à vista
	end
	local last = shines(stage)
	m.lamp.Range = if last then 6 else 4
	m.stage, m.lamp.Brightness, m.openAt = stage, 0.7, os.clock()
	for i, side in ipairs(BOTH) do
		put(m.halo[side], nil, last)
		local tone = SHINE[PAIRS[stage][i]]
		m.sparks[side].Enabled = last
		if last and tone then
			m.sparks[side].Color = ColorSequence.new(tone)
			m.sparks[side]:Emit(4)
		end
		for _, l in ipairs(m.halo[side]) do
			l.ImageColor3 = SHINE[PAIRS[stage][i]] or rgb(255, 34, 44)
			spot(l, (if side == "D" then IRIS.x else -IRIS.x) - HALO, IRIS.y + HALO, 2 * HALO, 2 * HALO)
		end
	end
	if last then
		shine(m, m.openAt)
	end
end
-- enquanto o sangue está fresco, uma gota grossa escorre de tempos em tempos por cada fio principal
local BLEED = 24 -- segundos sangrando
local function runBeads(m: Mask, now: number)
	for i, layer in ipairs(m.beads) do
		local run = RUNS[i]
		local age = now - m.bled
		local wait = 1.5 + 0.12 * age -- cada vez mais espaçadas
		local t = (age + i * 0.7) % wait / 1.3
		local y = run.top - (run.top - run.stop - 0.06) * t ^ 1.6
		local seen = t < 1 and age > 0 and age < BLEED
		for _, l in ipairs(layer) do
			l.Visible = seen
			if seen then
				local wide = run.wide * (1.9 + 0.5 * t)
				spot(l, meander(run, y) - wide / 2, y + wide * 1.2, wide, wide * 1.6)
			end
		end
	end
end
-- PISCAR (Modo Sábio): de tempos em tempos as pálpebras fecham por um instante; às vezes, duas vezes seguidas
local BLINKS = { 2.6, 5.9, 6.22 }
local function blink(m: Mask, now: number)
	local beat, lid = (now - m.openAt) % 7.4, 1
	for _, at in ipairs(BLINKS) do
		local t = beat - at
		if t > 0 and t < 0.24 then
			lid = if t > 0.05 and t < 0.16 then 3 else 2 -- desce, fecha, sobe
		end
	end
	if lid ~= m.lid then
		m.lid = lid
		for side, layer in pairs(m.iris) do
			put(layer, images["Sabio" .. lid .. side], true)
		end
	end
end
-- um laço só para todos os rostos acesos: gira o desenho e para sozinho quando ninguém está com os olhos abertos
local spinning = false
local function spinFaces()
	if spinning then
		return
	end
	spinning = true
	task.spawn(function()
		local angle, before = 0, os.clock()
		while next(masks) do
			task.wait(1 / 30)
			local now, fresh = os.clock(), 99
			local near: { [number]: boolean } = {} -- só gira a fase que alguém perto está usando
			local eye = workspace.CurrentCamera
			for _, m in pairs(masks) do
				if m.sheet and m.head.Transparency < 1 then
					m.head.Transparency = 1 -- outro efeito devolveu a cabeça da skin: os olhos continuam no lugar dela
				end
				if m.stage > 0 then
					fresh = math.min(fresh, now - m.openAt)
					if eye ~= nil and (eye.CFrame.Position - m.head.Position).Magnitude < 90 then
						for _, kind in ipairs(PAIRS[m.stage]) do
							near[kind] = true
						end
						if drawn(m.stage) then
							blink(m, now)
						end
						if shines(m.stage) then
							shine(m, now)
						end
						if m.bled > 0 then
							runBeads(m, now)
						end
					end
				end
			end
			angle += whirl(now, fresh) * (now - before)
			before = now
			for kind in pairs(near) do
				if not GuiService.ReducedMotionEnabled then -- quem pediu menos movimento no aparelho vê parado
					turnFace(kind, angle)
				end
			end
		end
		spinning = false
	end)
end
-- O MESMO ROSTO DE TIRAS para a cena de outro módulo (CenaQuatroCaudas): três folhas, uma por cima da outra, que quem chamou pinta. A terceira é a dos olhos, e pisca.
-- Os desenhos têm de ser quadrados, no enquadramento `OlharTempestade.Face`
OlharTempestade.Face = FACE
export type Paper = {
	head: BasePart,
	put: (sheet: number, content: Content?, seen: boolean, clear: number?) -> (), -- clear = transparência
	lid: (open: number, line: number) -> (), -- 1 = olho aberto, 0 = fechado; `line` = altura em que a pálpebra se fecha
	glow: (amount: number) -> (), -- 0 = pintura comum, 1 = acesa no escuro
	done: () -> (),
}
function OlharTempestade.paper(model: Model): Paper?
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return nil
	end
	OlharTempestade.unmask(model)
	local hidden, carrier, sheet, tall = bare(model, head)
	local shell, guis, layers = shellOf(carrier, tall)
	local rows = { layers.Fechados, layers.Sangue, layers.Acesos }
	local top: { number } = {}
	for i, l in ipairs(layers.Acesos) do
		top[i] = l.Position.Y.Offset
	end
	return {
		head = carrier,
		put = function(n, content, seen, clear)
			put(rows[n], content, seen)
			for _, l in ipairs(rows[n]) do
				l.ImageTransparency = clear or 0
			end
		end,
		lid = function(open, line)
			local k = clamp(open, 0.02, 1)
			local y = (FACE[4] - line) / 2 * FULL * (1 - k)
			for i, l in ipairs(rows[3]) do
				l.Position, l.Size = UDim2.fromOffset(l.Position.X.Offset, math.round(top[i] + y)), UDim2.fromOffset(FULL, math.round(FULL * k))
			end
		end,
		glow = function(amount)
			for _, g in ipairs(guis) do
				g.LightInfluence = 1 - amount
			end
		end,
		done = function()
			shell:Destroy()
			if sheet then
				sheet:Destroy()
			end
			for _, h in ipairs(hidden) do
				h[1].Transparency = h[2]
			end
		end,
	}
end
-- `scene` = true: começa de olhos fechados e segue os tempos da cena até a fase `stage`. Sem ela: já acesos, na fase `stage` (sem dizer = a estrela). Fica no rosto até `unmask`
function OlharTempestade.mask(model: Model, scene: boolean, stage: number?)
	local worn = masks[model]
	if not scene and worn and worn.stage > 0 and OlharTempestade.masked(model) then
		light(worn, stage or OlharTempestade.Star) -- só muda de fase, sem piscar o rosto
		return
	end
	local head = model:FindFirstChild("Head")
	if state.Rosto ~= "pronto" or not head or not head:IsA("BasePart") then
		return
	end
	OlharTempestade.unmask(model)
	local hidden, carrier, sheet, tall = bare(model, head)
	local shell, guis, layers = shellOf(carrier, tall)
	local own = { Boca = carrier:FindFirstChild("AparenciaBoca") ~= nil, Sobrancelha = carrier:FindFirstChild("AparenciaSobrancelha") ~= nil }
	if own.Boca or own.Sobrancelha then
		put(layers.Fechados, fitted("Fechados", own.Sobrancelha, own.Boca), true)
	end
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = rgb(255, 120, 110), 4, 0, false
	lamp.Parent = carrier
	local sparks: { [string]: ParticleEmitter } = {} -- a luz que sai de cada olho na última fase: um clarão macio preso ao rosto, que se vê de longe
	for side, s in pairs({ E = 1, D = -1 }) do -- a frente da cabeça é -Z: o lado esquerdo de quem olha é o +X dela
		local spot = Instance.new("Attachment")
		spot.Name = "OlharLuz" .. side
		spot.Position = V(s * IRIS.x * RADIUS, (IRIS.y + 0.08) * RADIUS, -sqrt(1 - IRIS.x ^ 2) * RADIUS - 0.06) * tall
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Texture, e.Enabled, e.LockedToPart = "Luz", "rbxasset://textures/particles/explosion01_implosion_main.dds", false, true
		e.Rate, e.Lifetime, e.Speed = 6, NumberRange.new(0.5, 0.7), NumberRange.new(0)
		e.LightEmission, e.LightInfluence, e.ZOffset, e.Rotation = 1, 0, 0.05, NumberRange.new(0, 360)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55 * tall), NumberSequenceKeypoint.new(0.5, 0.8 * tall), NumberSequenceKeypoint.new(1, 0.55 * tall) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.86), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = spot
		spot.Parent = carrier
		sparks[side] = e
	end
	local m: Mask = { brow = own.Sobrancelha, lips = own.Boca, head = head, sheet = sheet, shell = shell, guis = guis, tall = tall, hidden = hidden, shut = layers.Fechados, lit = layers.Acesos, blood = layers.Sangue, iris = { E = layers.IrisE, D = layers.IrisD }, beads = { layers.Conta1, layers.Conta2 }, bled = 0, lamp = lamp, halo = { E = layers.HaloE, D = layers.HaloD }, sparks = sparks, red = nil, wet = 0, stage = 0, bornAt = os.clock(), openAt = 0 }
	masks[model] = m
	spinFaces()
	if not scene then
		light(m, stage or OlharTempestade.Star)
		return
	end
	local function still(): boolean
		return masks[model] == m
	end
	for kind, at in pairs({ [3] = OlharTempestade.Open, [stage or OlharTempestade.Star] = OlharTempestade.Evolve }) do
		task.delay(at, function()
			if still() then
				light(m, kind)
			end
		end)
	end
	task.delay(OlharTempestade.Bleed, function() -- enche a pálpebra, transborda e desce devagar até o queixo; bem mais tarde, seca e some
		if not still() then
			return
		end
		local ok, img = pcall(function()
			return AssetService:CreateEditableImage({ Size = Vector2.new(FACE_SIZE, FACE_SIZE) })
		end)
		if not ok or not img then
			return -- sem memória: os olhos ficam, só não escorre
		end
		m.red = img
		put(m.blood, Content.fromObject(img), true)
		local from = math.floor((FACE[4] - 0.06) * FACE_SIZE / 2) -- só da pálpebra para baixo
		local size = Vector2.new(FACE_SIZE, FACE_SIZE - from)
		local pixels = buffer.create(FACE_SIZE * (FACE_SIZE - from) * 4)
		local skip = from * FACE_SIZE * 4
		for n = 1, FLOW do
			local list = flow[n]
			for i = 1, #list, 2 do
				buffer.writeu32(pixels, list[i] - skip, list[i + 1])
			end
			img:WritePixelsBuffer(Vector2.new(0, from), size, pixels)
			m.wet = n / FLOW
			if n == FLOW // 2 then
				m.bled = os.clock()
			end
			task.wait(1.7 / FLOW)
			if not still() then
				return
			end
		end
		task.wait(BLEED)
		if still() then
			for _, l in ipairs(m.blood) do
				TweenService:Create(l, TweenInfo.new(4), { ImageTransparency = 1 }):Play()
			end
		end
	end)
end
-- por onde o sangue pinga: a ponta dos dois fios, no queixo
function OlharTempestade.chin(model: Model, side: number): Vector3?
	local m = masks[model]
	if not m then
		return nil
	end
	local tall = m.tall * 1.2
	return m.head.CFrame * V(side * tall * 0.19, -tall * 0.5, -tall * 0.42)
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
	local star, shine = picture(hold, "Iris3", 7), picture(hold, "Reflexo", 8)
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

-- põe no olho da tela o desenho de uma fase
local function draw(e: Eye, kind: number)
	local content = images["Iris" .. kind]
	if content and e.star:GetAttribute("Fase") ~= kind then
		e.star:SetAttribute("Fase", kind)
		e.star.ImageContent = content
	end
end
-- lugar e tamanho dos dois olhos na tela, conforme o formato dela
local function measure(): (number, number)
	local camera = workspace.CurrentCamera
	local screen = if camera then camera.ViewportSize else Vector2.zero
	local ratio = if screen.X > 0 and screen.Y > 0 then screen.X / screen.Y else 16 / 9
	local wide = if ratio < 1 then 0.5 else WIDE
	return wide, wide * ratio * (EYE[4] - EYE[3]) / (EYE[2] - EYE[1])
end
local function canvas(home: Instance): ScreenGui
	local old = home:FindFirstChild("OlharTempestade")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "OlharTempestade"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = true, false, 72
	return gui
end

local playing = 0
-- GANHAR UMA GOTA (fase 1, 2 ou 3): os dois olhos se abrem um instante nos lados da tela, as gotas disparam e, no estalo, nasce mais uma. Não prende
-- o jogador nem escurece o jogo. Quem pediu menos movimento vê só o desenho trocar
function OlharTempestade.awaken(stage: number)
	local me = Players.LocalPlayer
	local home = me and me:FindFirstChild("PlayerGui")
	if not home or not OlharTempestade.ready() then
		return
	end
	playing += 1
	local mine = playing
	local gui = canvas(home)
	local eyes = { eye(gui, -1), eye(gui, 1) }
	gui.Parent = home
	local calm, S = GuiService.ReducedMotionEnabled, OlharTempestade.Step
	local started = os.clock()
	local spin, before = 0, started
	while gui.Parent and mine == playing do
		local now = os.clock()
		local t, dt = now - started, now - before
		before = now
		if t >= S.Time then
			break
		end
		local new = t - S.New
		local lift = smooth(t / 0.14) * (1 - smooth((t - S.Fade) / (S.Time - S.Fade)))
		local pop = if new > 0 and not calm then 0.16 * exp(-new * 9) else 0
		local spark = if new > 0 then exp(-new * 4) else 0
		local wide, high = measure()
		wide, high = wide * 0.74, high * 0.74
		spin += (if new < 0 then 1500 * (t / S.New) ^ 2 else 40 + 1300 * exp(-new * 4.5)) * (if calm then 0 else 1) * dt
		for i, e in ipairs(eyes) do
			local side = i * 2 - 3
			e.box.Position, e.box.Size = UDim2.fromScale(0.5 + side * (0.5 - wide * 0.46), 0.36), UDim2.fromScale(wide, high)
			e.sweep.Offset, e.sweep2.Offset = Vector2.new(0.55, 0), Vector2.new(0.55, 0)
			e.shut.ImageTransparency = 1 - (1 - smooth(lift * 2)) * (if t < S.Fade then 1 else 1 - (t - S.Fade) / (S.Time - S.Fade))
			e.brow.ImageTransparency = 1 - smooth(lift * 2)
			e.open.Size = UDim2.fromScale(1, max(0.05, lift))
			e.open.ImageTransparency = 1 - smooth(lift * 3)
			draw(e, if new < 0 then stage - 1 else stage)
			e.star.Rotation = side * spin
			e.star.ImageTransparency, e.shine.ImageTransparency = 1 - smooth(lift * 3), 1 - smooth(lift * 3)
			e.iris.Size = UDim2.fromScale(RING / (EYE[2] - EYE[1]) * (1 + pop), RING / (EYE[4] - EYE[3]) * (1 + pop) * max(0.05, lift))
			e.halo.ImageTransparency, e.glint.ImageTransparency = 1 - 0.7 * spark * lift, 1 - spark * lift
		end
		task.wait()
	end
	gui:Destroy()
end

-- toca a cena e espera ela acabar. Uma nova cena substitui a anterior
function OlharTempestade.scene(final: number?)
	local me = Players.LocalPlayer
	local home = me and me:FindFirstChild("PlayerGui")
	if not home then
		return
	end
	playing += 1
	local mine = playing
	local started = os.clock()
	local gui = canvas(home)
	local dark, red = frame(gui, rgb(8, 4, 8), 1, 1), frame(gui, rgb(190, 26, 30), 1, 2)
	local border = picture(gui, "Borda", 3)
	border.ImageTransparency = 1
	local lines = picture(gui, "Riscos", 4)
	lines.ImageTransparency = 1
	local calm = GuiService.ReducedMotionEnabled
	local eyes = if OlharTempestade.ready() then { eye(gui, -1), eye(gui, 1) } else {}
	local O = OlharTempestade
	local last = PAIRS[final or O.Star]
	-- o clarão de cada olho: um risco de luz que atravessa a tela inteira na altura dele
	local flares: { ImageLabel }, cores: { ImageLabel } = {}, {}
	for i = 1, #eyes do
		flares[i], cores[i] = picture(gui, "Brilho", 20), picture(gui, "Brilho", 21)
		flares[i].ImageTransparency, cores[i].ImageTransparency = 1, 1
	end
	local shards: { { label: ImageLabel, angle: number, speed: number, turn: number } } = {}
	if #eyes > 0 and not calm then
		for i = 1, 16 do
			local l = picture(gui, "Caco" .. i % 3 + 1, 12)
			l.Visible, l.SizeConstraint = false, Enum.SizeConstraint.RelativeYY
			local size = 0.07 + 0.13 * math.random()
			l.Size = UDim2.fromScale(size, size)
			shards[i] = { label = l, angle = (i + math.random() * 0.7) / 16 * 2 * math.pi, speed = 0.75 + 0.7 * math.random(), turn = math.random(-500, 500) }
		end
	end
	local flash = frame(gui, rgb(255, 255, 255), 1, 30)
	gui.Parent = home

	local spin, before = 0, started
	while gui.Parent and mine == playing do
		local now = os.clock()
		local t, dt = now - started, now - before
		before = now
		if t >= O.Time then
			break
		end
		-- a dor: o vermelho vai fechando a tela da borda para o meio, um passo a cada batida do coração; no encolher escurece; no estouro, um clarão
		local pain = clamp((t - O.Hands) / (O.Burst - O.Hands), 0, 1)
		local out = 1 - smooth((t - O.Burst) / 0.35)
		local beat = if calm then 0.3 else exp(-((t - O.Hands - 0.25) % 0.55) * 7) * (if pain > 0 then 1 else 0)
		local curl = smooth((t - O.Burst + 0.75) / 0.5) * (1 - smooth((t - O.Burst) / 0.06))
		local boom, after, star = t - O.Burst, t - O.Open, t - O.Evolve
		local seen = 1 - smooth((t - O.Fade) / 0.3)
		local stare = smooth((t - O.Lines + 0.1) / 0.35) * seen
		red.BackgroundTransparency = 1 - (0.3 * smooth(pain) + 0.08 * beat * pain) * out
		dark.BackgroundTransparency = 1 - max(curl * 0.55, stare * 0.4)
		border.ImageColor3 = rgb(150, 14, 22):Lerp(rgb(20, 4, 10), 0.75 * curl)
		border.ImageTransparency = 1 - max(clamp(pain * 1.5, 0, 1) * (0.72 + 0.28 * beat) * out, stare * 0.7)
		local spread = 1.5 - 0.5 * smooth(pain) - 0.05 * beat -- a borda vem de fora e aperta
		border.Size = if t < O.Burst then UDim2.fromScale(spread, spread) else UDim2.fromScale(1, 1)
		-- riscos de velocidade no estouro, em cada olho que abre e na mudança do desenho
		local rush = (if boom > 0 then exp(-boom * 5) else 0) + (if after > 0 then 0.5 * exp(-after * 7) else 0) + (if star > 0 then 0.8 * exp(-star * 4.5) else 0)
		lines.ImageTransparency = if calm then 1 else 1 - 0.75 * math.min(1, rush)
		lines.ImageColor3 = if star > 0 or boom < 0.8 then rgb(255, 232, 228) else rgb(255, 120, 120)
		local grow = 1.05 + 0.25 * (if star > 0 then smooth(star * 3) elseif boom > 0 then smooth(boom * 2) else 0)
		lines.Size, lines.Rotation = UDim2.fromScale(grow, grow), (t * 24 // 1) % 2 * 180
		for _, c in ipairs(shards) do
			c.label.Visible = boom > 0 and boom < 0.7
			if c.label.Visible then
				local far = c.speed * (1 - exp(-boom * 5)) * 0.75
				c.label.Position = UDim2.fromScale(0.5 + cos(c.angle) * far, 0.52 + sin(c.angle) * far + 0.3 * boom * boom)
				c.label.Rotation = c.turn * boom
				c.label.ImageTransparency = smooth((boom - 0.3) / 0.4)
			end
		end
		flash.BackgroundTransparency = 1 - (if boom > 0 then 0.75 * exp(-boom * 9) else 0) - (if star > 0 then 0.35 * exp(-star * 12) else 0)
		flash.BackgroundColor3 = if star > 0 then rgb(255, 170, 170) else rgb(255, 236, 232)

		local wide, high = measure()
		local drawn = smooth((t - O.Lines) / 0.3)
		-- as três faíscas disparam até se fundirem na estrela, que gira freando; e os olhos avançam na direção de quem joga
		local ramp = clamp(after / (O.Evolve - O.Open), 0, 1)
		spin += (if star > 0 then 24 + 1500 * exp(-star * 4) elseif after > 0 then 260 + 2100 * ramp * ramp else 0) * (if calm then 0.15 else 1) * dt
		local push = if star > 0 and not calm then 0.16 * exp(-star * 5) + 0.05 * smooth(star) else 0
		for i, e in ipairs(eyes) do
			local side = i * 2 - 3
			local own = after - (i - 1) * O.Second -- o segundo olho abre um instante depois do primeiro
			-- fecha um pouco mais antes de abrir de uma vez, passa do ponto e assenta
			local squeeze = smooth((own + 0.16) / 0.14)
			local lift = if own > 0 then 1 + (if calm then 0 else 0.24 * exp(-own * 11) * cos(own * 30)) - exp(-own * 40) else 0
			local shake = if own > 0 and not calm then 0.007 * exp(-own * 9) * sin(own * 90) else 0
			local size = 1 + push
			local x, y = 0.5 + side * (0.5 - wide * 0.42 + push * 0.12), 0.42 + shake
			e.box.Visible = t >= O.Lines and seen > 0
			e.box.Position, e.box.Size = UDim2.fromScale(x, y), UDim2.fromScale(wide * size, high * size)
			e.sweep.Offset, e.sweep2.Offset = Vector2.new(drawn * 1.15 - 0.6, 0), Vector2.new(drawn * 1.15 - 0.6, 0)
			e.shut.ImageTransparency = if own > 0 then 1 else 0
			e.brow.ImageTransparency = 1 - seen
			e.brow.Position = UDim2.fromScale(0.5, 0.5 + 0.1 * (1 - max(0, lift)) + 0.06 * squeeze * (if own > 0 then 0 else 1))
			e.open.Visible, e.iris.Visible = own > 0, own > 0
			e.open.Size, e.open.ImageTransparency = UDim2.fromScale(1, max(0.05, lift)), 1 - seen
			e.star.ImageTransparency, e.shine.ImageTransparency = 1 - seen, 1 - seen
			local kind = if star > 0 then last[i] else 3
			draw(e, kind)
			e.star.Rotation = if kind == 6 then 0 else side * spin
			local full = if kind == 6 then images.AbertoR elseif kind == 5 then images.AbertoB else nil
			local tone = if kind == 6 then rgb(190, 140, 255) else rgb(255, 60, 66)
			if full and not e.box:GetAttribute("Cheio") then -- o desenho passa da íris e toma o olho inteiro
				e.box:SetAttribute("Cheio", true)
				e.open.ImageContent = full
			end
			e.halo.ImageColor3, e.glint.ImageColor3 = tone, tone:Lerp(rgb(255, 255, 255), 0.25)
			local pop = max(0.05, math.min(lift, 1.08)) * (if star > 0 and not calm then 1 + 0.2 * exp(-star * 8) else 1)
			e.iris.Size = UDim2.fromScale(RING / (EYE[2] - EYE[1]) * pop, RING / (EYE[4] - EYE[3]) * pop)
			local spark = if star > 0 then exp(-star * 2.2) elseif own > 0 then 0.9 * exp(-own * 5) else 0
			e.halo.ImageTransparency, e.glint.ImageTransparency = 1 - 0.7 * spark * seen, 1 - spark * seen
			e.glint.Size = UDim2.fromScale(2.6 + 1.2 * spark, 0.05 + 0.07 * spark)
			local at = UDim2.fromScale(x - side * wide * 0.02, y + high * ((EYE[4] + 0.05) / (EYE[4] - EYE[3]) - 0.5))
			for n, l in ipairs({ flares[i], cores[i] }) do
				l.Position, l.ImageTransparency = at, 1 - (if n == 1 then 0.8 else 1) * spark * seen
				l.ImageColor3 = if n == 1 then tone else rgb(255, 240, 240)
				l.Size = UDim2.fromScale((if n == 1 then 2.6 else 1.3) * (0.4 + 0.6 * smooth(own * 9)), (if n == 1 then 0.09 else 0.022) * (0.3 + spark))
			end
		end
		task.wait()
	end
	gui:Destroy()
end

return OlharTempestade
