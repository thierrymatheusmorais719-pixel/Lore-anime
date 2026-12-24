--!strict
-- StatusBars (ModuleScript) — ReplicatedStorage > Modules > StatusBars
-- Barras de VIDA e STAMINA: moldura de ferro e ouro com brasão, e energia líquida que corre lá dentro. Roda só no CLIENTE.
-- A arte é original e vem dos módulos BarArt (gerados por tools/barras); é montada na hora com EditableImage, sem nenhum upload.
-- Se o Roblox não liberar a criação de imagens, as barras aparecem com peças simples de interface e continuam funcionando.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local Ui = require(script.Parent:WaitForChild("FantasyUi"))

local StatusBars = {}

local W, H = 640, 164 -- medidas do desenho
local LEFT, RIGHT, TOP, TALL = 118, 568, 58, 48 -- a janela por onde se vê a energia
local EMPTY = 24 -- pedaço escondido atrás do brasão
local FLUID = 320 -- largura do desenho da energia, que se repete
local WIDTH = 380 -- largura na tela
local HEIGHT = WIDTH * H / W
local PITCH = HEIGHT - 6

local images: { [string]: Content } = {}
local function picture(name: string): Content
	if images[name] then
		return images[name]
	end
	local module = script.Parent:WaitForChild("BarArt"):WaitForChild(name)
	local data = CarMesh.decode((require :: any)(module))
	local w, h, colors = buffer.readu16(data, 0), buffer.readu16(data, 2), buffer.readu16(data, 4)
	local pixels = buffer.create(w * h * 4)
	local start = 6 + colors * 4
	for i = 0, w * h - 1 do
		buffer.writeu32(pixels, i * 4, buffer.readu32(data, 6 + buffer.readu8(data, start + i) * 4))
	end
	local size = Vector2.new(w, h)
	local image = AssetService:CreateEditableImage({ Size = size })
	if not image then
		error("sem memória para a imagem da barra")
	end
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	local content = Content.fromObject(image)
	images[name] = content
	return content
end

local function part(class: string, name: string, x: number, y: number, w: number, h: number, parent: Instance, z: number): any
	local f = Instance.new(class) :: any
	f.Name = name
	f.Position, f.Size = UDim2.fromScale(x / W, y / H), UDim2.fromScale(w / W, h / H)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

type Bar = { frame: Frame, clip: Frame, flow: Frame, ghost: Frame, value: TextLabel, shown: number, late: number, goal: number, speed: number }

local function make(kind: string, title: string, tint: Color3, order: number, parent: Instance): Bar
	local frame = Instance.new("Frame")
	frame.Name = kind .. "Bar"
	frame.Position, frame.Size = UDim2.fromOffset(0, (order - 1) * PITCH), UDim2.fromOffset(WIDTH, HEIGHT)
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	local track = part("Frame", "Track", LEFT, TOP, RIGHT - LEFT, TALL, frame, 1)
	track.BackgroundTransparency = 0
	track.BackgroundColor3 = tint:Lerp(Color3.new(0, 0, 0), 0.92)
	local ghost = part("Frame", "Ghost", LEFT, TOP, RIGHT - LEFT, TALL, frame, 2) -- o que acabou de ser perdido, em claro
	ghost.BackgroundTransparency = 0.35
	ghost.BackgroundColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.65)
	local clip = part("Frame", "Fill", LEFT, TOP, RIGHT - LEFT, TALL, frame, 3)
	clip.ClipsDescendants = true
	local flow = Instance.new("Frame")
	flow.Name = "Flow"
	flow.Size = UDim2.fromOffset(FLUID * 3 * WIDTH / W, TALL * HEIGHT / H)
	flow.BackgroundTransparency = 1
	flow.Parent = clip
	local value = part("TextLabel", "Value", 246, 113, 74, 20, frame, 6) :: TextLabel
	local name = part("TextLabel", "Title", 166, 113, 70, 20, frame, 6) :: TextLabel
	for _, t in ipairs({ name, value }) do
		Ui.text(t, 11.5)
		t.Font = Ui.BODY
		t.TextColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.55)
		t.TextXAlignment = if t == name then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	end
	name.Text, value.Text = title, ""

	local ok = pcall(function()
		local fluid, border, tip = picture("Energia" .. kind), picture("Moldura" .. kind), picture("Ponta")
		for i = 0, 2 do
			local l = Instance.new("ImageLabel")
			l.Name = "Liquid"
			l.BackgroundTransparency = 1
			l.Position, l.Size = UDim2.fromScale(i / 3, 0), UDim2.fromScale(1 / 3, 1)
			l.ImageContent = fluid
			l.Parent = flow
		end
		local cap = Instance.new("ImageLabel") -- a ponta curva e brilhante, sempre no fim da energia
		cap.Name = "Tip"
		cap.AnchorPoint = Vector2.new(1, 0)
		cap.Position, cap.Size = UDim2.new(1, 0, 0, 0), UDim2.fromOffset(16 * WIDTH / W, TALL * HEIGHT / H)
		cap.BackgroundTransparency = 1
		cap.ImageContent = tip
		cap.ImageColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.8)
		cap.ZIndex = 2
		cap.Parent = clip
		local art = part("ImageLabel", "Art", 0, 0, W, H, frame, 5)
		art.ImageContent = border
	end)
	if not ok then
		clip.BackgroundTransparency = 0
		clip.BackgroundColor3 = tint
		Ui.gradient(clip, Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 140))
		Ui.gild(track, 3)
		Ui.gem(frame, UDim2.fromScale(LEFT / W, 0.5), 30, tint)
	end
	return { frame = frame, clip = clip, flow = flow, ghost = ghost, value = value, shown = 0, late = 0, goal = 0, speed = if kind == "Vida" then 13 else 21 }
end

local function width(f: GuiObject, k: number)
	local span = if k <= 0.001 then 0 else (EMPTY + (RIGHT - LEFT - EMPTY) * k) / W
	f.Size = UDim2.fromScale(span, TALL / H)
end

export type Hud = { frame: Frame, sprint: ImageButton }
-- cria as duas barras dentro de `gui`. `sprint` é o brasão da bota: tocar nele liga e desliga a corrida (útil no celular)
function StatusBars.mount(gui: Instance): Hud
	local player = Players.LocalPlayer
	local holder = Instance.new("Frame")
	holder.Name = "StatusBars"
	holder.Position = UDim2.fromOffset(6, 0)
	holder.Size = UDim2.fromOffset(WIDTH, PITCH + HEIGHT)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local life = make("Vida", "VIDA", Color3.fromRGB(240, 30, 60), 1, holder)
	local breath = make("Stamina", "STAMINA", Color3.fromRGB(40, 220, 95), 2, holder)
	local sprint = part("ImageButton", "SprintButton", 17, 22, 120, 120, breath.frame, 7) :: ImageButton
	task.spawn(function()
		for _ = 1, 20 do -- a vida padrão do Roblox some; às vezes o CoreGui ainda não está pronto
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false) then
				return
			end
			task.wait(0.5)
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local hp, top = if hum then hum.Health else 0, if hum then math.max(1, hum.MaxHealth) else 100
		local stamina = player:GetAttribute("Stamina")
		local air = if type(stamina) == "number" then stamina else GameConfig.Stamina.Max
		local lungs = player:GetAttribute("StaminaMax")
		local full = if type(lungs) == "number" then lungs else GameConfig.Stamina.Max
		life.goal, breath.goal = math.clamp(hp / top, 0, 1), math.clamp(air / full, 0, 1)
		life.value.Text = string.format("%d/%d", math.ceil(hp), top)
		breath.value.Text = string.format("%d/%d", air, full)
		for _, b in ipairs({ life, breath }) do
			b.shown += (b.goal - b.shown) * math.min(1, dt * 14)
			b.late = if b.late > b.shown then math.max(b.shown, b.late - dt * 0.4) else b.shown
			width(b.clip, b.shown)
			width(b.ghost, b.late)
			b.flow.Position = UDim2.fromOffset(-(os.clock() * b.speed % FLUID) * WIDTH / W, 0)
		end
	end)
	return { frame = holder, sprint = sprint }
end

StatusBars.Height = PITCH + HEIGHT
return StatusBars
