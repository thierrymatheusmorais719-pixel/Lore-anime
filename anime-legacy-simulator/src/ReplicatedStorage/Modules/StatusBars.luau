--!strict
-- StatusBars (ModuleScript) — ReplicatedStorage > Modules > StatusBars
-- O canto do jogador: VIDA em vermelho, ENERGIA (o fôlego) em verde, o caminho até o próximo Rebirth num fio roxo, e os sinais do que está
-- acontecendo com ele (queimadura, congelamento, PvP, automáticos). O nível, a barra de XP e o dinheiro entram aqui também, montados por
-- quem cuida deles. No computador fica embaixo, à esquerda; no toque, em cima, porque embaixo é o lugar do polegar. Roda só no CLIENTE.
-- A energia que corre dentro das barras é desenho original (BarArt, feito por tools/barras); sem ela a barra fica lisa e funciona igual.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local HudArte = require(script.Parent:WaitForChild("HudArte"))
local MoveConfig = require(script.Parent:WaitForChild("MoveConfig"))
local Ui = require(script.Parent:WaitForChild("FantasyUi"))

local StatusBars = {}
local WHITE = Color3.new(1, 1, 1)

-- lugares, em pontos de desenho (quem monta encolhe tudo junto)
StatusBars.Width, StatusBars.Height = 366, 122
StatusBars.BarWidth = 326
StatusBars.MoneyAt = UDim2.fromOffset(0, 0)
StatusBars.LevelAt = UDim2.fromOffset(0, 29)
local BAR = StatusBars.BarWidth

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

type Bar = { frame: Frame, clip: Frame, flow: Frame, ghost: Frame, value: TextLabel, line: UIStroke, shown: number, late: number, goal: number, speed: number, last: string }

local function make(kind: string, title: string, tint: Color3, y: number, tall: number, parent: Instance): Bar
	local frame = Instance.new("Frame")
	frame.Name = kind .. "Bar"
	frame.Position, frame.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(BAR, tall)
	Ui.trough(frame, 6)
	Ui.shadow(frame, 10, 0.35)
	frame.Parent = parent
	local function strip(name: string, color: Color3, clear: number, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3, f.BackgroundTransparency = color, clear
		f.BorderSizePixel = 0
		f.ZIndex = z
		Ui.corner(f, 6)
		f.Parent = frame
		return f
	end
	local ghost = strip("Ghost", tint:Lerp(WHITE, 0.7), 0.3, 1) -- o que acabou de ser perdido, em claro
	local clip = strip("Fill", tint, 0, 2)
	clip.ClipsDescendants = true
	Ui.gradient(clip, tint:Lerp(WHITE, 0.82), Color3.fromRGB(128, 122, 130))
	local flow = Instance.new("Frame")
	flow.Name = "Flow"
	flow.Size = UDim2.new(0, BAR * 1.5, 1, 0)
	flow.BackgroundTransparency = 1
	flow.Parent = clip
	pcall(function()
		local fluid = picture("Energia" .. kind)
		for i = 0, 2 do
			local l = Instance.new("ImageLabel")
			l.Name = "Liquid"
			l.BackgroundTransparency = 1
			l.Position, l.Size = UDim2.fromScale(i / 3, 0), UDim2.fromScale(1 / 3, 1)
			l.ImageContent = fluid
			l.ImageTransparency = 0.45
			l.Parent = flow
		end
	end)
	local shine = Instance.new("Frame") -- reflexo na metade de cima
	shine.Name = "Shine"
	shine.Position, shine.Size = UDim2.new(0, 3, 0, 2), UDim2.new(1, -6, 0.32, 0)
	shine.BackgroundColor3, shine.BackgroundTransparency = WHITE, 0.74
	shine.BorderSizePixel = 0
	shine.ZIndex = 3
	Ui.corner(shine, 4)
	shine.Parent = clip
	for i = 1, 3 do -- marcas de um quarto
		local mark = Instance.new("Frame")
		mark.Name = "Mark" .. i
		mark.Position, mark.Size = UDim2.fromScale(i / 4, 0.62), UDim2.new(0, 1, 0.38, 0)
		mark.BackgroundColor3, mark.BackgroundTransparency = Ui.C.deep, 0.45
		mark.BorderSizePixel = 0
		mark.ZIndex = 4
		mark.Parent = frame
	end
	local name = Ui.label(frame, "Title", title, UDim2.new(0, 10, 0, 1), UDim2.new(0.4, 0, 1, -2), tall * 0.58)
	local value = Ui.label(frame, "Value", "", UDim2.new(0.4, 0, 0, 1), UDim2.new(0.6, -10, 1, -2), tall * 0.72, Enum.TextXAlignment.Right)
	name.TextTransparency = 0.15
	for _, t in ipairs({ name, value }) do
		t.TextStrokeTransparency = 0.35
		t.ZIndex = 5
	end
	return { frame = frame, clip = clip, flow = flow, ghost = ghost, value = value, line = frame:FindFirstChild("Gold") :: UIStroke, shown = 0, late = 0, goal = 0, speed = if kind == "Vida" then 13 else 21, last = "" }
end

type Sign = { frame: Frame, clock: TextLabel, left: (now: number) -> number? }

export type Hud = { frame: Frame, sprint: ImageButton, rebirth: (part: number, text: string) -> (), running: (on: boolean) -> () }
-- cria o canto dentro de `parent`. `sprint` = botão da bota: tocar nele liga e desliga a corrida (útil no celular)
function StatusBars.mount(parent: Instance, touch: boolean): Hud
	local player = Players.LocalPlayer
	local holder = Instance.new("Frame")
	holder.Name = "StatusBars"
	holder.Size = UDim2.fromOffset(StatusBars.Width, StatusBars.Height)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local life = make("Vida", "VIDA", Color3.fromRGB(232, 40, 58), 56, 27, holder)
	local breath = make("Stamina", "ENERGIA", Color3.fromRGB(44, 196, 98), 87, 18, holder)

	local thin = Instance.new("Frame")
	thin.Name = "RebirthMini"
	thin.Position, thin.Size = UDim2.fromOffset(0, 109), UDim2.fromOffset(BAR, 13)
	Ui.trough(thin, 5)
	thin.Parent = holder
	local thinFill = Instance.new("Frame")
	thinFill.Name = "Fill"
	thinFill.Size = UDim2.fromScale(0, 1)
	thinFill.BackgroundColor3 = Ui.C.rebirth
	thinFill.BorderSizePixel = 0
	Ui.corner(thinFill, 5)
	Ui.gradient(thinFill, WHITE, Color3.fromRGB(150, 140, 170))
	thinFill.Parent = thin
	local thinText = Ui.label(thin, "Value", "", UDim2.new(0, 10, 0, 0), UDim2.new(1, -20, 1, 0), 11, Enum.TextXAlignment.Right)
	thinText.ZIndex = 3
	thinText.TextStrokeTransparency = 0.3

	local sprint = Instance.new("ImageButton") -- a bota, na ponta da barra verde
	sprint.Name = "SprintButton"
	sprint.AnchorPoint = Vector2.new(0.5, 0.5)
	sprint.Position = UDim2.fromOffset(BAR + 21, 96)
	sprint.Size = UDim2.fromOffset(if touch then 42 else 34, if touch then 42 else 34)
	sprint.AutoButtonColor = false
	sprint.BackgroundColor3, sprint.BackgroundTransparency = Ui.C.panel, 0.15
	Ui.corner(sprint, UDim.new(0.5, 0))
	local boot = HudArte.put(sprint, "correr", 0.74)
	Ui.alive(sprint, Ui.gild(sprint, 2), 1.1)
	sprint.Parent = holder

	-- sinais: só existem enquanto valem
	local tray = Instance.new("Frame")
	tray.Name = "Efeitos"
	tray.BackgroundTransparency = 1
	tray.AnchorPoint = if touch then Vector2.zero else Vector2.new(0, 1)
	tray.Position = if touch then UDim2.fromOffset(StatusBars.Width + 8, 56) else UDim2.fromOffset(StatusBars.Width + 10, 122)
	tray.Size = if touch then UDim2.fromOffset(240, 34) else UDim2.fromOffset(34, 270)
	local list = Instance.new("UIListLayout")
	list.FillDirection = if touch then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	list.VerticalAlignment = if touch then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Bottom
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = tray
	tray.Parent = holder
	local signs: { Sign } = {}
	local function sign(id: string, icon: string, color: Color3, left: (now: number) -> number?)
		local f = Ui.medal(tray, id, icon, 32, color)
		f.LayoutOrder = #signs + 1
		f.Visible = false
		local clock = Ui.label(f, "Left", "", UDim2.new(0.5, -4, 1, -11), UDim2.fromOffset(24, 14), 12, Enum.TextXAlignment.Right)
		clock.TextStrokeTransparency = 0.1
		clock.ZIndex = 6
		table.insert(signs, { frame = f, clock = clock, left = left })
	end
	local function on(name: string): (number) -> number?
		return function()
			return if player:GetAttribute(name) == true then 0 else nil
		end
	end
	sign("PvP", "pvp", Ui.C.red, on("PvP"))
	sign("AutoFarm", "autoFarm", Ui.C.green, on("AutoFarm"))
	sign("AutoTrain", "autoTreino", Ui.C.green, on("AutoTrain"))
	local ids = {}
	for id in pairs(MoveConfig.Status) do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local status = MoveConfig.Status[id]
		sign(id, status.Icon, status.Color, function(now: number): number?
			local char = player.Character
			local untilTime = char and char:GetAttribute("FX_" .. id)
			local left = if type(untilTime) == "number" then untilTime - now else 0
			return if left > 0 then left else nil
		end)
	end

	task.spawn(function()
		for _ = 1, 20 do -- a vida padrão do Roblox some; às vezes o CoreGui ainda não está pronto
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Health, false) then
				return
			end
			task.wait(0.5)
		end
	end)
	local wait = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local hp, top = if hum then hum.Health else 0, if hum then math.max(1, hum.MaxHealth) else 100
		local stamina = player:GetAttribute("Stamina")
		local air = if type(stamina) == "number" then stamina else GameConfig.Stamina.Max
		local lungs = player:GetAttribute("StaminaMax")
		local full = if type(lungs) == "number" then lungs else GameConfig.Stamina.Max
		life.goal, breath.goal = math.clamp(hp / top, 0, 1), math.clamp(air / full, 0, 1)
		for i, b in ipairs({ life, breath }) do
			local words = if i == 1 then string.format("%d/%d", math.ceil(hp), top) else string.format("%d/%d", air, full)
			if words ~= b.last then
				b.last, b.value.Text = words, words
			end
			b.shown += (b.goal - b.shown) * math.min(1, dt * 14)
			b.late = if b.late > b.shown then math.max(b.shown, b.late - dt * 0.4) else b.shown
			b.clip.Size, b.ghost.Size = UDim2.fromScale(b.shown, 1), UDim2.fromScale(b.late, 1)
			b.flow.Position = UDim2.fromOffset(-(os.clock() * b.speed % (BAR / 2)), 0)
		end
		-- pouca vida: a borda da barra pulsa em vermelho
		local danger = life.goal < 0.25 and hp > 0
		life.line.Color = if danger then Color3.fromRGB(255, 70, 80) else WHITE
		life.line.Transparency = if danger then 0.5 + 0.5 * math.sin(os.clock() * 9) else 0.72
		wait -= dt
		if wait <= 0 then
			wait = 0.12
			local now = workspace:GetServerTimeNow()
			for _, s in ipairs(signs) do
				local left = s.left(now)
				local show = left ~= nil
				if show and not s.frame.Visible then
					Ui.pop(s.frame, 0.4)
				end
				s.frame.Visible = show
				s.clock.Text = if left and left > 0 then string.format("%.0f", math.ceil(left)) else ""
			end
		end
	end)
	return {
		frame = holder,
		sprint = sprint,
		rebirth = function(part: number, text: string)
			Ui.tween(thinFill, 0.3, { Size = UDim2.fromScale(part, 1) })
			thinText.Text = text
		end,
		running = function(yes: boolean)
			sprint.BackgroundColor3 = if yes then Ui.C.green else Ui.C.panel
			boot.ImageColor3 = if yes then WHITE else Ui.C.parchment
		end,
	}
end

return StatusBars
