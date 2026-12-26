--!strict
-- OlhoEterno (ModuleScript) — ReplicatedStorage > Modules > OlhoEterno
-- O Olho do Eclipse: íris vermelha de borda escura, pintada aqui mesmo (desenho original deste jogo): cinco luas crescentes
-- correm em volta da pupila e se juntam num sol de oito raios. Serve para o rosto do avatar e para a cena de ativação. Quem liga e desliga é o servidor (atributo "Olho" do jogador). Roda só no CLIENTE.

local AssetService = game:GetService("AssetService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local OlhoEterno = {}
local SIDE = 256
local RED, DEEP, INK = Color3.fromRGB(226, 22, 30), Color3.fromRGB(104, 4, 12), Color3.fromRGB(10, 4, 8)
local rgb = Color3.fromRGB

type Kind = "Comum" | "Luas" | "Sol"
-- há tinta escura no ponto (x, y), de -1 a 1? Comum: íris normal; Luas: cinco luas crescentes; Sol: estrela de oito raios
local function ink(x: number, y: number, kind: Kind): boolean
	local r, a = math.sqrt(x * x + y * y), math.atan2(y, x)
	if r > 0.94 then
		return true
	elseif kind == "Comum" then
		return r < 0.3
	elseif kind == "Luas" then
		if r < 0.2 then
			return true
		end
		for k = 0, 4 do
			local at = k * 2 * math.pi / 5
			local ox, oy = x - math.cos(at) * 0.6, y - math.sin(at) * 0.6
			local cut = math.sqrt((ox + math.cos(at) * 0.09) ^ 2 + (oy + math.sin(at) * 0.09) ^ 2) -- a mordida da lua, virada para a pupila
			if ox * ox + oy * oy < 0.17 * 0.17 and cut > 0.15 then
				return true
			end
		end
		return false
	end
	-- sol: raios longos e curtos alternados em volta de um anel claro; pontinhos entre as pontas
	if r < 0.1 then
		return true
	elseif r < 0.24 then
		return false
	end
	local turn = a / (math.pi / 4)
	local ray = math.floor(turn + 0.5)
	local tip = if ray % 2 == 0 then 0.86 else 0.6
	if math.abs(turn - ray) * r < 0.36 * math.max(0, tip - r) / (tip - 0.24) * 0.62 then
		return true
	end
	local gap = (math.floor(turn) + 0.5) * math.pi / 4
	return (x - math.cos(gap) * 0.76) ^ 2 + (y - math.sin(gap) * 0.76) ^ 2 < 0.045 ^ 2
end

-- cor da íris no ponto: fibras finas do centro para a borda, mais clara em volta da pupila e escura no fim
local function flesh(x: number, y: number, kind: Kind): Color3
	local r, a = math.sqrt(x * x + y * y), math.atan2(y, x)
	local thread = 0.5 + 0.5 * math.sin(a * 46 + math.sin(a * 7) * 3 + r * 5) * math.sin(a * 19 - r * 9)
	local light = math.clamp(1.12 - math.abs(r - 0.42) * 1.35, 0, 1) * (0.72 + 0.28 * thread)
	if kind == "Comum" then
		return rgb(22, 14, 16):Lerp(rgb(92, 62, 52), light)
	end
	return DEEP:Lerp(RED, light):Lerp(rgb(255, 96, 70), math.max(0, light - 0.82) * 1.6)
end

local images: { [string]: Content } = {}
local painting: { [string]: boolean } = {}
local failed = false
local function image(kind: Kind): Content?
	while painting[kind] do
		task.wait()
	end
	if images[kind] or failed then
		return images[kind]
	end
	painting[kind] = true
	local ok = pcall(function()
		local pixels = buffer.create(SIDE * SIDE * 4)
		for j = 0, SIDE - 1 do
			for i = 0, SIDE - 1 do
				local dark, alpha = 0, 0
				for s = 0, 3 do -- quatro amostras por ponto: borda lisa
					local x, y = ((i + 0.25 + (s % 2) * 0.5) / SIDE * 2 - 1) * 1.02, ((j + 0.25 + (s // 2) * 0.5) / SIDE * 2 - 1) * 1.02
					if x * x + y * y < 1 then
						alpha += 0.25
						dark += if ink(x, y, kind) then 0.25 else 0
					end
				end
				if alpha > 0 then
					local c = flesh(i / SIDE * 2 - 1, j / SIDE * 2 - 1, kind):Lerp(INK, dark / alpha)
					local at = (j * SIDE + i) * 4
					buffer.writeu8(pixels, at, c.R * 255 // 1)
					buffer.writeu8(pixels, at + 1, c.G * 255 // 1)
					buffer.writeu8(pixels, at + 2, c.B * 255 // 1)
					buffer.writeu8(pixels, at + 3, alpha * 255 // 1)
				end
			end
			if j % 24 == 23 then
				task.wait() -- pinta aos poucos, sem travar a tela
			end
		end
		local size = Vector2.new(SIDE, SIDE)
		local img = AssetService:CreateEditableImage({ Size = size })
		if not img then
			error("sem memória para a imagem")
		end
		img:WritePixelsBuffer(Vector2.zero, size, pixels)
		images[kind] = Content.fromObject(img)
	end)
	failed = not ok
	painting[kind] = false
	return images[kind]
end
-- deixa as três íris prontas antes do primeiro uso
function OlhoEterno.preload()
	image("Sol")
	image("Luas")
	image("Comum")
end

local function round(parent: Instance)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = parent
end
-- a íris: imagem pintada ou, se o Roblox não liberar imagens, um disco vermelho com pupila
local function iris(parent: Instance, kind: Kind): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name = "Iris"
	l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Rotation = 0
	l.BorderSizePixel = 0
	local content = image(kind)
	if content then
		l.ImageContent = content
	else
		l.BackgroundTransparency, l.BackgroundColor3 = 0, if kind == "Comum" then rgb(70, 48, 42) else RED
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
type Worn = { head: BasePart, items: { Instance }, irises: { ImageLabel }, since: number }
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
		table.insert(irises, iris(gui, "Sol"))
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
	worn[player] = { head = head, items = items, irises = irises, since = os.clock() }
end

--------------------------------------------------------------------------------
-- CENA DE ATIVAÇÃO: só a íris, bem de perto. Começa como um olho normal, o vermelho toma conta, as cinco luas giram cada vez
-- mais rápido e, no estalo, viram o sol
--------------------------------------------------------------------------------
OlhoEterno.Snap = 0.95 -- segundo em que o sol aparece (o som e o tremor usam o mesmo tempo)
local LAST = 2.05
local playing = 0
local function disc(parent: Instance, size: number, color: Color3, clear: number, order: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(size, size)
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel, f.ZIndex = color, clear, 0, order
	round(f)
	f.Parent = parent
	return f
end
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
	local started = os.clock()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "OlhoEternoCena"
	gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = true, false, 70
	local dark = Instance.new("Frame") -- o jogo escurece em volta, mas continua visível
	dark.Size, dark.BackgroundColor3, dark.BackgroundTransparency, dark.BorderSizePixel = UDim2.fromScale(1, 1), rgb(8, 0, 4), 1, 0
	dark.Parent = gui
	local all = Instance.new("CanvasGroup")
	all.Size, all.BackgroundTransparency, all.GroupTransparency = UDim2.fromScale(1, 1), 1, 1
	all.Parent = gui
	local eye = Instance.new("Frame")
	eye.AnchorPoint, eye.Position, eye.Size, eye.BackgroundTransparency = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.45), UDim2.fromScale(0.56, 0.56), 1
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = eye
	eye.Parent = all
	local halos = {}
	for i = 1, 5 do -- brilho vermelho que vaza em volta da íris
		halos[i] = disc(eye, 1.04 + i * 0.09, RED, 0.78 + i * 0.035, 1)
	end
	local ripple = disc(eye, 1, RED, 1, 2) -- onda que sai no estalo
	local line = Instance.new("UIStroke")
	line.Color, line.Thickness, line.Transparency = rgb(255, 110, 84), 5, 1
	line.Parent = ripple
	local plain, drops, open = iris(eye, "Comum"), iris(eye, "Luas"), iris(eye, "Sol")
	plain.ZIndex, drops.ZIndex, open.ZIndex = 4, 5, 6
	open.Visible = false
	for i, g in ipairs({ { 0.34, 0.3, 0.13 }, { 0.64, 0.66, 0.05 } }) do -- reflexos parados: a íris gira por baixo deles
		local shine = disc(eye, g[3], Color3.new(1, 1, 1), if i == 1 then 0.12 else 0.45, 9)
		shine.Position = UDim2.fromScale(g[1], g[2])
	end
	local label = Instance.new("TextLabel")
	label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.8), UDim2.fromScale(0.7, 0.075)
	label.BackgroundTransparency, label.Font, label.TextScaled = 1, Enum.Font.GothamBlack, true
	label.TextColor3, label.TextStrokeColor3, label.TextStrokeTransparency = rgb(255, 72, 62), rgb(20, 0, 4), 0
	label.Text, label.TextTransparency = title, 1
	label.Parent = all
	gui.Parent = home
	local calm = GuiService.ReducedMotionEnabled
	local snap = OlhoEterno.Snap
	local spin = 0
	local before = os.clock()
	while gui.Parent and mine == playing do
		local now = os.clock()
		local t, dt = now - started, now - before
		before = now
		if t > LAST then
			break
		end
		local shown = math.clamp(t / 0.14, 0, 1) * math.clamp((LAST - t) / 0.28, 0, 1)
		all.GroupTransparency, dark.BackgroundTransparency = 1 - shown, 1 - 0.62 * shown
		local red = math.clamp((t - 0.22) / 0.2, 0, 1) -- o vermelho toma a íris comum
		plain.ImageTransparency, drops.ImageTransparency = 0, 1 - red
		plain.BackgroundTransparency, drops.BackgroundTransparency = if plain:FindFirstChildOfClass("Frame") then 0 else 1, if drops:FindFirstChildOfClass("Frame") then 1 - red else 1
		for i, h in ipairs(halos) do
			h.BackgroundTransparency = 1 - (0.22 - i * 0.035) * red * (0.85 + 0.15 * math.sin(t * 21))
		end
		-- gira devagar, dispara até o estalo e depois vai freando
		local speed = if t < 0.25 then 0 elseif t < snap then 1500 * ((t - 0.25) / (snap - 0.25)) ^ 2 else 60 + 900 * math.exp(-(t - snap) * 4.5)
		spin += speed * (if calm then 0.25 else 1) * dt
		drops.Rotation, open.Rotation = spin, spin
		local after = t - snap
		open.Visible = after >= 0
		plain.Visible, drops.Visible = after < 0, after < 0
		local size = 0.5 + 0.05 * math.min(t / snap, 1)
		if after >= 0 then
			local hit = if calm then 0 else math.exp(-after * 9)
			size += 0.13 * hit
			ripple.Size = UDim2.fromScale(1 + after * 3.2, 1 + after * 3.2)
			line.Transparency = math.clamp(0.1 + after * 2.4, 0, 1)
			label.TextTransparency = 1 - math.clamp(after / 0.15, 0, 1)
			label.TextStrokeTransparency = label.TextTransparency
		end
		eye.Size = UDim2.fromScale(size, size)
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
		if player:GetAttribute("Olho") == true and player:GetAttribute("EquippedPower") ~= "ArcoVoltaico" then -- o ArcoVoltaico tem os próprios olhos (OlharCena)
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
			l.Rotation = (l.Rotation + dt * (26 + 1100 * math.exp(-(os.clock() - w.since) * 1.6))) % 360 -- gira rápido ao acender e vai acalmando
		end
	end
	vision(Players.LocalPlayer:GetAttribute("Olho") == true and Players.LocalPlayer:GetAttribute("EquippedPower") ~= "ArcoVoltaico")
end

return OlhoEterno
