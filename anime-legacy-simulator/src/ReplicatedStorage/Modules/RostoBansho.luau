--!strict
-- RostoBansho (ModuleScript) — ReplicatedStorage > Modules > RostoBansho
-- A BOCA QUE SE MEXE do Shinra Banshoman. O rosto é o da loja do Roblox (GameConfig.RoupaLutadores.RastroSolar, "Rosto"), que é uma peça parada; aqui entram quatro desenhos
-- 2D de boca (fechada, meia, aberta e o sorriso), pintados na hora, um de cada vez por cima da boca dele, e só enquanto ele fala.
-- Com a voz do dono do jogo, a abertura segue o volume do áudio (PlaybackLoudness): grito abre mais, pausa fecha. Sem voz, segue sílabas marcadas. Roda só no CLIENTE.

local AssetService = game:GetService("AssetService")

local RostoBansho = {}
local WIDE, HIGH = 160, 96 -- pontos de cada desenho
local SKIN = Color3.fromRGB(58, 67, 69) -- a cor do rosto da loja em volta da boca
RostoBansho.Frames = { "Fechada", "Meia", "Aberta", "Sorriso" }
-- quanto abre para baixo, quanto os cantos sobem e a largura (0 a 1)
local SHAPE: { [string]: { number } } = { Fechada = { 0.03, 0.05, 0.6 }, Meia = { 0.24, 0.1, 0.62 }, Aberta = { 0.52, 0.12, 0.6 }, Sorriso = { 0.2, 0.26, 0.8 } }
local images: { [string]: Content } = {}
local painted = false

-- o ponto (x de -1 a 1, y de 0 em cima a 1 embaixo): cor e quanto cobre
local function mouth(name: string, x: number, y: number): (number, number, number, number)
	local open, lift, wide = SHAPE[name][1], SHAPE[name][2], SHAPE[name][3]
	local u = x / wide
	local cover = math.clamp((1 - math.abs(x)) * 2.6, 0, 1) ^ 0.7 * math.clamp(math.min(y * 5, (1 - y) * 6), 0, 1) -- a pele em volta tapa a boca parada da loja e some na borda
	local shade = 1.1 - 0.34 * y + 0.08 * x -- o rosto da loja escurece para o queixo e para a esquerda
	local r, g, b = SKIN.R * 255 * shade, SKIN.G * 255 * shade, SKIN.B * 255 * shade
	if math.abs(u) >= 1.06 then
		return r, g, b, cover
	end
	local bend = 1 - math.min(1, u * u)
	local top = 0.4 - lift * (1 - bend) + 0.02 * math.cos(u * 9)
	local bottom = top + open * math.sqrt(bend)
	local line = 0.028 + 0.014 * bend
	if y > top - line and y < bottom + line then
		if y > top and y < bottom and math.abs(u) < 1 then
			local tooth = math.abs((u * 4.5) % 1 - 0.5) * 2 -- dentes em ponta, em cima e embaixo
			local size = math.min(0.13, open * 0.5) * (0.6 + 0.4 * bend)
			if name == "Sorriso" then -- cerrados: uma linha em zigue-zague no meio
				local middle = (top + bottom) / 2 + (tooth - 0.5) * open * 0.34
				if math.abs(y - middle) < 0.016 then
					return 18, 14, 18, 1
				end
				return 244, 242, 236, 1
			end
			if y < top + size * (1 - tooth) + 0.02 or y > bottom - size * 0.8 * tooth - 0.012 then
				return 244, 242, 236, 1
			end
			local tongue = (u / 0.62) ^ 2 + ((y - bottom) / (open * 0.52 + 0.001)) ^ 2
			if tongue < 1 then
				return 214, 44, 60, 1
			end
			return 74, 8, 18, 1
		end
		return 14, 11, 14, 1
	end
	return r, g, b, cover
end
RostoBansho.mouth = mouth

function RostoBansho.preload()
	if painted then
		return
	end
	painted = true
	local ok, why = pcall(function()
		for _, name in ipairs(RostoBansho.Frames) do
			local pixels = buffer.create(WIDE * HIGH * 4)
			for j = 0, HIGH - 1 do
				for i = 0, WIDE - 1 do
					local r, g, b, a = mouth(name, (i + 0.5) / WIDE * 2 - 1, (j + 0.5) / HIGH)
					buffer.writeu32(pixels, (j * WIDE + i) * 4, math.floor(r) + math.floor(g) * 256 + math.floor(b) * 65536 + math.floor(a * 255) * 16777216)
				end
			end
			task.wait() -- um desenho por quadro, sem travar
			local size = Vector2.new(WIDE, HIGH)
			local img = AssetService:CreateEditableImage({ Size = size })
			assert(img, "sem memória para a imagem"):WritePixelsBuffer(Vector2.zero, size, pixels)
			images[name] = Content.fromObject(img)
		end
	end)
	if not ok then
		table.clear(images)
		warn("[Rosto] a boca não pôde ser desenhada, fica a parada da loja: " .. tostring(why))
	end
end

-- frente do rosto, medida na cabeça: a peça da loja ou, se ela não veio, a própria cabeça
local function front(char: Model, head: BasePart): (number, number, number)
	local suit = char:FindFirstChild("Traje")
	local mask = suit and suit:FindFirstChild("Rosto")
	local weld = mask and mask:FindFirstChildOfClass("Weld")
	if mask and mask:IsA("BasePart") and weld then
		local at, half = weld.C0, mask.Size / 2
		local function reach(axis: Vector3): number
			return math.abs(at.RightVector:Dot(axis)) * half.X + math.abs(at.UpVector:Dot(axis)) * half.Y + math.abs(at.LookVector:Dot(axis)) * half.Z
		end
		return at.Y - reach(Vector3.yAxis) * 0.69, at.Z - reach(Vector3.zAxis), reach(Vector3.xAxis) * 2 -- na peça, a boca fica a 84% da altura
	end
	return -0.32, -0.62, 1.2
end

-- `line` = trechos falados { começo, fim }; `voice` = o Sound que está tocando (nil = sem voz)
type Talk = { stop: () -> () }
function RostoBansho.speak(char: Model, time: number, line: { { number } }, voice: Sound?): Talk?
	RostoBansho.preload()
	local head = char:FindFirstChild("Head")
	if not images.Fechada or not head or not head:IsA("BasePart") then
		return nil
	end
	local host: BasePart = head
	local old = char:FindFirstChild("BocaBansho")
	if old then
		old:Destroy()
	end
	local y, z, wide = front(char, host)
	local lips = Instance.new("Part")
	lips.Name, lips.Transparency = "BocaBansho", 1
	lips.Size = Vector3.new(wide * 0.46, wide * 0.46 * HIGH / WIDE, 0.05)
	lips.CanCollide, lips.CanTouch, lips.CanQuery, lips.CastShadow, lips.Massless = false, false, false, false, true
	local at = CFrame.new(0, y, z + 0.018)
	lips.CFrame = host.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = host, lips, at
	weld.Parent = lips
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize, gui.LightInfluence = Enum.NormalId.Front, Vector2.new(WIDE * 2, HIGH * 2), 1
	gui.Parent = lips
	local frames: { [string]: ImageLabel } = {}
	for _, name in ipairs(RostoBansho.Frames) do -- os quatro já prontos: trocar é só mostrar outro, sem piscar
		local l = Instance.new("ImageLabel")
		l.Name, l.Size, l.BackgroundTransparency, l.Visible = name, UDim2.fromScale(1, 1), 1, name == "Fechada"
		l.ImageContent = images[name]
		l.Parent = gui
		frames[name] = l
	end
	lips.Parent = char
	local over = false
	local function stop()
		over = true
		lips:Destroy()
	end
	task.spawn(function()
		local born, shown, changed = os.clock(), "Fechada", 0
		while not over and lips.Parent and os.clock() - born < time do
			local t = os.clock() - born
			local want = RostoBansho.shape(t, line, if voice and voice.IsPlaying then voice.PlaybackLoudness else nil)
			if want ~= shown and t - changed > 0.05 then -- no máximo 20 trocas por segundo, como desenho animado
				frames[shown].Visible, frames[want].Visible = false, true
				shown, changed = want, t
			end
			task.wait()
		end
		stop()
	end)
	return { stop = stop }
end

-- qual boca aparece no segundo `t`
function RostoBansho.shape(t: number, line: { { number } }, loud: number?): string
	if loud then
		return if loud > 210 then "Aberta" elseif loud > 60 then "Meia" else "Fechada"
	end
	for i, part in ipairs(line) do
		if t >= part[1] and t < part[2] then
			local beat = math.floor((t - part[1]) / 0.085)
			local k = (beat * 7 + i * 3) % 5
			return if k == 0 then "Fechada" elseif k == 1 or k == 3 then "Meia" else "Aberta"
		end
	end
	local last = line[#line]
	return if last and t >= last[2] then "Sorriso" else "Fechada"
end

return RostoBansho
