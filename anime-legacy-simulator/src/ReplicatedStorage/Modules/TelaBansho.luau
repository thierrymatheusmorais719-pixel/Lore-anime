--!strict
-- TelaBansho (ModuleScript) — ReplicatedStorage > Modules > TelaBansho
-- O que aparece POR CIMA da câmera na cena do Shinra Banshoman, só para quem despertou: as faixas pretas de cinema, a tela dividida em três rostos (Sho, Shinra e a
-- mãe), os quadros de tinta e o sorriso aceso no preto. Nenhum texto. Os rostos são os MODELOS DO ROBLOX (AtoresBansho),
-- filmados de perto em três ViewportFrames; o sorriso, a tinta e a divisa são desenhos de tools/shinra/desenhos.py (ArteBansho), pintados na hora em EditableImage.
-- Roda só no CLIENTE.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local AtoresBansho = require(script.Parent:WaitForChild("AtoresBansho"))
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))
local Art = script.Parent:WaitForChild("ArteBansho")

local TelaBansho = {}
TelaBansho.Names = { "Tinta1", "Tinta2", "Risca", "SorrisoRubro", "SorrisoCiano" }
local BAR = 0.1 -- altura de cada faixa preta
local ORDER = 95 -- por cima do jogo e por baixo do menu inicial
local STRIPES = 14
local YELLOW, WARM, CYAN, WHITE = Color3.fromRGB(255, 240, 60), Color3.fromRGB(255, 252, 170), Color3.fromRGB(150, 246, 255), Color3.new(1, 1, 1)
local images: { [string]: Content } = {}
local painting = false

-- paleta de 64 cores (RGBA) e depois corridas de dois bytes: cor e tamanho
function TelaBansho.unpack(name: string): (buffer, Vector2)
	local sheet = require(Art:WaitForChild(name)) :: any
	local data = CarMesh.decode(sheet.Data)
	local out, at = buffer.create(sheet.Wide * sheet.High * 4), 0
	for i = 256, buffer.len(data) - 2, 2 do
		local color, run = buffer.readu32(data, buffer.readu8(data, i) * 4), buffer.readu8(data, i + 1)
		for _ = 1, run do
			buffer.writeu32(out, at, color)
			at += 4
		end
	end
	return out, Vector2.new(sheet.Wide, sheet.High)
end
function TelaBansho.preload()
	if painting then
		return
	end
	painting = true
	for _, name in ipairs(TelaBansho.Names) do
		local ok, why = pcall(function()
			local pixels, size = TelaBansho.unpack(name)
			local img = AssetService:CreateEditableImage({ Size = size })
			assert(img, "sem memória para a imagem"):WritePixelsBuffer(Vector2.zero, size, pixels)
			images[name] = Content.fromObject(img)
		end)
		if not ok then
			warn("[Tela] o desenho " .. name .. " não pôde ser pintado: " .. tostring(why))
		end
		task.wait() -- um desenho por quadro, sem travar
	end
end

-- de onde cada um é filmado: graus para o lado (o Sho e a mãe olham para o meio da tela), para onde a lente puxa e quanto cabe nela (studs)
TelaBansho.Lens = { Sho = { 32, Vector3.new(0.16, -0.02, 0), 1.3 }, Shinra = { 0, Vector3.new(0, -0.02, 0), 1.16 }, Mae = { -32, Vector3.new(-0.16, 0.02, 0), 1.36 } } :: { [string]: { any } }
local FAR = 5
local SHADE = Color3.fromRGB(74, 70, 86) -- antes do grito os três estão na sombra

export type Screen = { faces: (shout: boolean) -> (), smile: (cold: boolean) -> (), ink: (n: number) -> (), clear: () -> (), close: () -> () }

function TelaBansho.open(): Screen?
	local home = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not home then
		return nil
	end
	local old = home:FindFirstChild("TelaBansho")
	if old then
		old:Destroy()
	end
	task.spawn(TelaBansho.preload)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "TelaBansho", true, false, ORDER
	local function frame(name: string, at: UDim2, size: UDim2, color: Color3, z: number, parent: Instance): Frame
		local f = Instance.new("Frame")
		f.Name, f.Position, f.Size, f.BackgroundColor3, f.BorderSizePixel, f.ZIndex = name, at, size, color, 0, z
		f.Parent = parent
		return f
	end
	local band = frame("Quadro", UDim2.fromScale(0, BAR), UDim2.fromScale(1, 1 - BAR * 2), YELLOW, 1, gui)
	band.ClipsDescendants, band.Visible = true, false
	frame("Cima", UDim2.new(), UDim2.fromScale(1, BAR), Color3.new(0, 0, 0), 5, gui)
	frame("Baixo", UDim2.fromScale(0, 1 - BAR), UDim2.fromScale(1, BAR), Color3.new(0, 0, 0), 5, gui)
	local stripes: { Frame } = {}
	for i = 1, STRIPES do
		stripes[i] = frame("Luz" .. i, UDim2.fromScale((i - 1) / STRIPES, 0), UDim2.fromScale(1.1 / STRIPES, 1), YELLOW, 1, band)
	end
	local function picture(name: string, x: number, wide: number, z: number, crop: boolean): ImageLabel
		local l = Instance.new("ImageLabel")
		l.Name, l.BackgroundTransparency, l.BorderSizePixel, l.ZIndex = name, 1, 0, z
		l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(x, 0.5), UDim2.fromScale(wide, 1)
		l.ScaleType = if crop then Enum.ScaleType.Crop else Enum.ScaleType.Stretch
		l.Parent = band
		return l
	end
	-- cada rosto na sua janela, que corta o que passa da divisa
	local cells: { { box: Frame, face: ViewportFrame } } = {}
	for i, who in ipairs({ "Sho", "Shinra", "Mae" }) do
		local box = frame("Janela" .. who, UDim2.fromScale((i - 1) / 3, 0), UDim2.fromScale(1 / 3, 1), YELLOW, 2, band)
		box.BackgroundTransparency, box.ClipsDescendants = 1, true
		local face = Instance.new("ViewportFrame")
		face.Name, face.BackgroundTransparency, face.ZIndex = who, 1, 2
		face.AnchorPoint, face.Position, face.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
		face.Ambient, face.LightColor, face.LightDirection = Color3.fromRGB(196, 190, 200), Color3.fromRGB(150, 146, 150), Vector3.new(0.35, -0.5, 1)
		face.Parent = box
		local actor = (AtoresBansho :: any)[string.lower(who)](face) :: AtoresBansho.Actor
		local head = actor.model:FindFirstChild("Head") :: BasePart
		local lens = TelaBansho.Lens[who]
		local turn = math.rad(lens[1])
		local eye = Instance.new("Camera")
		local at = head.Position + lens[2]
		eye.FieldOfView = math.deg(2 * math.atan(lens[3] / 2 / FAR))
		eye.CFrame = CFrame.lookAt(at + Vector3.new(math.sin(turn), 0.03, -math.cos(turn)) * FAR, at)
		eye.Parent, face.CurrentCamera = face, eye
		cells[i] = { box = box, face = face }
	end
	local cuts = { picture("Risca1", 1 / 3, 0.034, 4, false), picture("Risca2", 2 / 3, 0.034, 4, false) }
	local whole = picture("Inteiro", 0.5, 1, 3, true)
	whole.BackgroundTransparency, whole.BackgroundColor3 = 0, Color3.new(0, 0, 0)

	-- o jogo some da tela enquanto a cena passa, e volta como estava
	local hidden: { ScreenGui } = {}
	for _, g in ipairs(home:GetChildren()) do
		if g:IsA("ScreenGui") and g.Enabled and g.DisplayOrder < ORDER and g.Name ~= "TouchGui" then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
	local mode, since, beat = "", 0, 0
	local function put(l: ImageLabel, name: string)
		if images[name] then
			l.ImageContent = images[name]
		end
		l.Visible = images[name] ~= nil
	end
	local function show(what: string)
		mode, since, beat = what, os.clock(), -1
		band.Visible = what ~= ""
		local faces = what == "Vulto" or what == "Grito"
		for _, c in ipairs(cells) do
			c.box.Visible = faces
			if faces then
				c.face.ImageColor3 = if what == "Grito" then WHITE else SHADE
			end
		end
		for _, l in ipairs(cuts) do
			put(l, "Risca")
			l.Visible = l.Visible and faces
		end
		whole.Visible = false
		if what ~= "" and not faces then
			put(whole, what)
			band.Visible = whole.Visible -- desenho que não veio: a câmera continua aparecendo
		end
	end
	show("")
	local tick = RunService.RenderStepped:Connect(function()
		if mode == "" then
			return
		end
		local t = os.clock() - since
		local now = math.floor(t * 22)
		if now == beat then
			return
		end
		beat = now -- 22 quadros por segundo, como desenho animado
		local r = Random.new(now * 31 + 7)
		if mode == "Vulto" or mode == "Grito" then
			for i, s in ipairs(stripes) do
				local k = (i * 5 + now * 3) % 11
				s.BackgroundColor3 = if k < 5 then YELLOW elseif k < 8 then WARM elseif k == 8 then CYAN else WHITE
				s.Position = UDim2.fromScale((i - 1) / STRIPES + r:NextNumber(-0.02, 0.02), 0)
			end
			local shout = mode == "Grito"
			local burst = if shout then math.max(0, 1 - t / 0.16) else 0 -- o grito entra num tranco e continua tremendo
			local size = 1.06 + burst * 0.34 + (if shout then t * 0.05 else t * 0.03)
			local shake = if shout then 0.012 + burst * 0.03 else 0.003
			for _, c in ipairs(cells) do
				c.face.Size = UDim2.fromScale(size, size)
				c.face.Position = UDim2.fromScale(0.5 + r:NextNumber(-shake, shake), 0.5 + r:NextNumber(-shake, shake))
			end
			for i, l in ipairs(cuts) do
				l.Rotation = if (now + i) % 2 == 0 then 0 else 180
				l.Position = UDim2.fromScale(i / 3 + r:NextNumber(-0.002, 0.002), 0.5)
			end
		else
			local ink = string.sub(mode, 1, 5) == "Tinta"
			local size = if ink then 1.1 + t * 1.6 else 1.02 + t * 0.12
			whole.Size = UDim2.fromScale(size, size)
			whole.Position = UDim2.fromScale(0.5 + r:NextNumber(-0.006, 0.006), 0.5 + r:NextNumber(-0.006, 0.006))
		end
	end)
	local open = true
	gui.Parent = home
	return {
		faces = function(shout)
			show(if shout then "Grito" else "Vulto")
		end,
		smile = function(cold)
			show(if cold then "SorrisoCiano" else "SorrisoRubro")
		end,
		ink = function(n)
			show("Tinta" .. n)
		end,
		clear = function()
			show("")
		end,
		close = function()
			if not open then
				return
			end
			open = false
			tick:Disconnect()
			gui:Destroy()
			for _, g in ipairs(hidden) do
				if g.Parent then
					g.Enabled = true
				end
			end
		end,
	}
end

return TelaBansho
