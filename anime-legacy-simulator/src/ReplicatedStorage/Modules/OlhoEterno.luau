--!strict
-- OlhoEterno (ModuleScript) — ReplicatedStorage > Modules > OlhoEterno
-- Os olhos do poder Madaro Utchira: a íris vermelha é pintada aqui mesmo, por conta (desenho original), e serve para o rosto do
-- avatar e para a cena de ativação. Quem liga e desliga é o servidor (atributo "Olho" do jogador). Roda só no CLIENTE.

local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local OlhoEterno = {}
local SIDE = 128
local RED, DEEP, INK = Color3.fromRGB(226, 22, 30), Color3.fromRGB(104, 4, 12), Color3.fromRGB(10, 4, 8)
local rgb = Color3.fromRGB

-- quanto há de tinta preta no ponto (x, y), de -1 a 1. `open` = false: três gotas; true: a forma aberta, com lâminas vazadas
local function ink(x: number, y: number, open: boolean): boolean
	local r = math.sqrt(x * x + y * y)
	if r > 0.93 or r < (if open then 0.13 else 0.17) then
		return true
	end
	if not open and math.abs(r - 0.56) < 0.018 then
		return true -- o fio por onde correm as gotas
	end
	for k = 0, 2 do
		local a = k * 2 * math.pi / 3 + 0.5
		local cx, cy = math.cos(a) * 0.56, math.sin(a) * 0.56
		local d = math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2)
		local big = if open then 0.24 else 0.155
		if d < big then
			return not (open and d < 0.125) -- na forma aberta a gota é um anel
		end
		-- cauda: segue o giro e afina até a ponta; na forma aberta ela vai até a borda e volta ao centro
		local turn = (math.atan2(y, x) - a) % (2 * math.pi)
		local reach = if open then 1.75 else 0.95
		if turn < reach then
			local t = turn / reach
			local path = 0.56 + (if open then 0.3 * math.sin(t * math.pi * 0.62) else 0.17 * t)
			if math.abs(r - path) < (if open then 0.15 else 0.13) * (1 - t) then
				return true
			end
		end
	end
	return false
end

local images: { [boolean]: Content } = {}
local failed = false
local function image(open: boolean): Content?
	if images[open] or failed then
		return images[open]
	end
	local ok = pcall(function()
		local pixels = buffer.create(SIDE * SIDE * 4)
		for j = 0, SIDE - 1 do
			for i = 0, SIDE - 1 do
				local dark, alpha = 0, 0
				for s = 0, 3 do -- quatro amostras por ponto: borda lisa
					local x, y = ((i + 0.25 + (s % 2) * 0.5) / SIDE * 2 - 1) * 1.02, ((j + 0.25 + (s // 2) * 0.5) / SIDE * 2 - 1) * 1.02
					if x * x + y * y < 1 then
						alpha += 0.25
						dark += if ink(x, y, open) then 0.25 else 0
					end
				end
				local x, y = i / SIDE * 2 - 1, j / SIDE * 2 - 1
				local c = RED:Lerp(DEEP, math.clamp((x * x + y * y) * 0.75, 0, 1)):Lerp(INK, if alpha > 0 then dark / alpha else 0)
				local at = (j * SIDE + i) * 4
				buffer.writeu8(pixels, at, c.R * 255 // 1)
				buffer.writeu8(pixels, at + 1, c.G * 255 // 1)
				buffer.writeu8(pixels, at + 2, c.B * 255 // 1)
				buffer.writeu8(pixels, at + 3, alpha * 255 // 1)
			end
		end
		local size = Vector2.new(SIDE, SIDE)
		local img = AssetService:CreateEditableImage({ Size = size })
		if not img then
			error("sem memória para a imagem")
		end
		img:WritePixelsBuffer(Vector2.zero, size, pixels)
		images[open] = Content.fromObject(img)
	end)
	failed = not ok
	return images[open]
end

local function round(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = parent
end
-- a íris: imagem pintada ou, se o Roblox não liberar imagens, um disco vermelho com pupila
local function iris(parent: Instance, open: boolean): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name = "Iris"
	l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Rotation = 0
	l.BorderSizePixel = 0
	local content = image(open)
	if content then
		l.ImageContent = content
	else
		l.BackgroundTransparency, l.BackgroundColor3 = 0, RED
		round(l)
		local pupil = Instance.new("Frame")
		pupil.AnchorPoint, pupil.Position, pupil.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.34, 0.34)
		pupil.BackgroundColor3, pupil.BorderSizePixel = INK, 0
		round(pupil)
		pupil.Parent = l
	end
	l.Parent = parent
	return l
end

--------------------------------------------------------------------------------
-- NO ROSTO DO AVATAR
--------------------------------------------------------------------------------
type Worn = { head: BasePart, items: { Instance }, irises: { ImageLabel } }
local worn: { [Player]: Worn } = {}

local function remove(player: Player)
	local w = worn[player]
	worn[player] = nil
	for _, item in ipairs(if w then w.items else {}) do
		item:Destroy()
	end
end

local function wear(player: Player, head: BasePart)
	local items: { Instance }, irises: { ImageLabel } = {}, {}
	local size = head.Size
	local center = head:FindFirstChild("FaceCenterAttachment")
	local front = head:FindFirstChild("FaceFrontAttachment")
	local y = if center and center:IsA("Attachment") then center.Position.Y + size.Y * 0.08 else size.Y * 0.1
	local z = if front and front:IsA("Attachment") then front.Position.Z - 0.02 else -size.Z * 0.5 - 0.02
	for side = -1, 1, 2 do
		local plate = Instance.new("Part")
		plate.Name = "OlhoEterno"
		plate.Size = Vector3.new(size.Y * 0.17, size.Y * 0.17, 0.02)
		plate.Transparency = 1
		plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.CastShadow, plate.Massless = false, false, false, false, true
		local spot = CFrame.new(side * size.X * 0.165, y, z) * CFrame.Angles(0, -side * 0.16, 0) -- acompanha a curva do rosto
		plate.CFrame = head.CFrame * spot
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = head, plate, spot
		weld.Parent = plate
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(128, 128)
		gui.LightInfluence, gui.Brightness = 0, 1.6
		gui.Parent = plate
		table.insert(irises, iris(gui, true))
		-- o rastro vermelho que fica no ar quando a cabeça se mexe
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, 0.05, -0.02), Vector3.new(0, -0.05, -0.02)
		a.Parent, b.Parent = plate, plate
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Color = ColorSequence.new(rgb(255, 60, 50), rgb(150, 0, 14))
		trail.Transparency = NumberSequence.new(0.15, 1)
		trail.Lifetime, trail.LightEmission, trail.FaceCamera = 0.28, 1, true
		trail.Parent = plate
		plate.Parent = head
		table.insert(items, plate)
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = rgb(255, 40, 40), 6, 1.1, false
	light.Parent = head
	table.insert(items, light)
	worn[player] = { head = head, items = items, irises = irises }
end

--------------------------------------------------------------------------------
-- CENA DE ATIVAÇÃO: faixa escura com o olhar de perto; as gotas giram, se juntam e a forma aberta aparece num estalo
--------------------------------------------------------------------------------
local playing = 0
function OlhoEterno.scene(title: string)
	local me = Players.LocalPlayer
	local home = me and me:FindFirstChild("PlayerGui")
	if not home then
		return
	end
	playing += 1
	local mine = playing
	local old = home:FindFirstChild("OlhoEternoCena")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "OlhoEternoCena"
	gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = true, false, 70
	local band = Instance.new("CanvasGroup")
	band.AnchorPoint, band.Position, band.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.4), UDim2.fromScale(1, 0)
	band.BackgroundColor3, band.BorderSizePixel = rgb(16, 8, 12), 0
	band.Parent = gui
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(20, 6, 10)), ColorSequenceKeypoint.new(0.5, rgb(196, 150, 128)), ColorSequenceKeypoint.new(1, rgb(20, 6, 10)) })
	shade.Rotation = 90
	shade.Parent = band
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	local eyes = {}
	for side = -1, 1, 2 do
		local white = Instance.new("Frame") -- o branco do olho, em forma de folha
		white.Name = "Olho"
		white.AnchorPoint, white.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5 + side * 0.2, 0.52)
		white.Size = UDim2.fromScale(0.24, 0.44)
		white.BackgroundColor3, white.BorderSizePixel, white.ClipsDescendants = rgb(238, 230, 228), 0, true
		white.Rotation = side * 5
		round(white)
		white.Parent = band
		local holder = Instance.new("Frame")
		holder.AnchorPoint, holder.Position, holder.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.46), UDim2.fromScale(1.08, 1.08)
		holder.BackgroundTransparency = 1
		local square = Instance.new("UIAspectRatioConstraint")
		square.Parent = holder
		holder.Parent = white
		local lid = Instance.new("Frame") -- pálpebra pesada: o olhar fica sério
		lid.AnchorPoint, lid.Position, lid.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, -0.12), UDim2.fromScale(1.3, 0.3)
		lid.BackgroundColor3, lid.BorderSizePixel, lid.Rotation, lid.ZIndex = rgb(52, 26, 26), 0, side * 5, 4
		lid.Parent = white
		table.insert(eyes, { holder = holder, first = iris(holder, false), last = iris(holder, true) })
	end
	local label = Instance.new("TextLabel")
	label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.98), UDim2.fromScale(0.7, 0.16)
	label.BackgroundTransparency, label.Font, label.TextScaled = 1, Enum.Font.GothamBlack, true
	label.TextColor3, label.TextStrokeColor3, label.TextStrokeTransparency = rgb(255, 72, 62), rgb(20, 0, 4), 0
	label.Text, label.TextTransparency = title, 1
	label.Parent = band
	gui.Parent = home
	TweenService:Create(band, TweenInfo.new(0.16, Enum.EasingStyle.Quart), { Size = UDim2.fromScale(1, 0.34) }):Play()
	local calm = GuiService.ReducedMotionEnabled
	local started = os.clock()
	local opened = false
	while gui.Parent and mine == playing do
		local t = os.clock() - started
		if t > 1.75 then
			break
		end
		local spin = if t < 0.75 then 900 * (t / 0.75) ^ 2.4 else 900 + 40 * (t - 0.75)
		local open = t >= 0.75
		for _, e in ipairs(eyes) do
			e.first.Rotation, e.last.Rotation = spin, spin
			e.first.Visible, e.last.Visible = not open, open
			local pulse = if open and not calm then 1.08 + 0.3 * math.exp(-(t - 0.75) * 9) else 1.08
			e.holder.Size = UDim2.fromScale(pulse, pulse)
		end
		if open and not opened then
			opened = true
			TweenService:Create(label, TweenInfo.new(0.15), { TextTransparency = 0 }):Play()
		end
		if t > 1.5 then
			band.Size = UDim2.fromScale(1, 0.34 * (1 - (t - 1.5) / 0.25))
		end
		task.wait()
	end
	gui:Destroy()
end

-- o mundo visto por quem está com os olhos ligados: um pouco mais de contraste e vermelho
local grade: ColorCorrectionEffect? = nil
local function vision(on: boolean)
	if on and not grade then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name = "OlhoEternoVisao"
		g.Parent = Lighting
		grade = g
		TweenService:Create(g, TweenInfo.new(0.6), { Contrast = 0.07, Saturation = 0.05, TintColor = rgb(255, 240, 238) }):Play()
	elseif not on and grade then
		grade:Destroy()
		grade = nil
	end
end

-- chame a cada quadro: põe e tira os olhos de todos conforme o atributo do servidor
function OlhoEterno.step(dt: number)
	for player, w in pairs(worn) do
		if not player.Parent or player:GetAttribute("Olho") ~= true or not w.head.Parent then
			remove(player)
		end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("Olho") == true then
			local head = player.Character and player.Character:FindFirstChild("Head")
			local w = worn[player]
			if w and w.head ~= head then
				remove(player)
				w = nil :: any
			end
			if not w and head and head:IsA("BasePart") then
				wear(player, head)
			end
		end
	end
	for _, w in pairs(worn) do
		for _, l in ipairs(w.irises) do
			l.Rotation = (l.Rotation + dt * 26) % 360
		end
	end
	vision(Players.LocalPlayer:GetAttribute("Olho") == true)
end

return OlhoEterno
