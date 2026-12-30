--!strict
-- LobbyUi (ModuleScript) — ReplicatedStorage > Modules > LobbyUi
-- A tela do menu inicial, por cima da cena do LobbyCena: logo, JOGAR, Personalizar, Loja, Configurações, Novidades e Agora no mundo.
-- Só desenha e anima; o que cada botão faz vem do MainMenu. Os desenhos são do LobbyArte; sem eles, letras do Roblox no lugar.
-- Duas arrumações: a grande (computador e tablet) e a compacta (celular deitado), escolhidas pelo tamanho da tela.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Modules = script.Parent
local Audio = require(Modules:WaitForChild("Audio"))
local AparenciaConfig = require(Modules:WaitForChild("AparenciaConfig"))
local CrewConfig = require(Modules:WaitForChild("CrewConfig"))
local DayCycle = require(Modules:WaitForChild("DayCycle"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local LobbyArte = require(Modules:WaitForChild("LobbyArte"))
local LobbyConfig = require(Modules:WaitForChild("LobbyConfig"))
local SeaConfig = require(Modules:WaitForChild("SeaConfig"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Modelos = require(Modules:WaitForChild("Modelos"))
local WeatherConfig = require(Modules:WaitForChild("WeatherConfig"))

local LobbyUi = {}
local rgb, U2 = Color3.fromRGB, UDim2.fromOffset
local C = LobbyConfig.Colors
local TITLE, BOLD, BODY = Enum.Font.Bangers, Enum.Font.GothamBold, Enum.Font.GothamMedium
local OUT, IN = Enum.EasingDirection.Out, Enum.EasingDirection.In

export type Actions = {
	play: () -> (),
	hero: (index: number) -> (),
	color: (index: number) -> (),
	look: (id: string, index: number) -> (), -- escolha da página APARÊNCIA; "Limpar" volta tudo ao avatar
	turn: (back: boolean) -> (), -- personagem de costas, para ver a capa
	option: (key: string, value: string) -> (), -- opção guardada no servidor (Graphics, Music)
	toggle: (attribute: string) -> (), -- opção só desta tela (FxLow, SomOff)
	buy: (pass: CrewConfig.Pass, say: (text: string) -> ()) -> (),
	page: (name: string) -> (), -- mudou de página: a câmera acompanha
}
export type Tela = {
	step: (dt: number) -> (),
	refresh: () -> (), -- um atributo do jogador mudou
	open: (name: string) -> (),
	page: () -> string,
	leave: () -> (), -- tudo sai voando da tela
	flash: (on: boolean, time: number) -> (),
	destroy: () -> (),
	first: () -> GuiButton, -- para o controle de videogame
}

local function tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(if GuiService.ReducedMotionEnabled then math.min(time, 0.12) else time, style or Enum.EasingStyle.Quad, dir or OUT), goal)
	t:Play()
	return t
end
local function clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
local function make(class: string, parent: Instance, name: string, x: number, y: number, w: number, h: number): any
	local f = Instance.new(class) :: any
	f.Name = name
	f.Position, f.Size = U2(x, y), U2(w, h)
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.Parent = parent
	return f
end
local function round(f: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = f
end
local function stroke(f: GuiObject, color: Color3, thickness: number, alpha: number): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color, s.Thickness, s.Transparency = color, thickness, alpha
	s.Parent = f
	return s
end
local function blend(f: Instance, colors: ColorSequence, turn: number, alpha: NumberSequence?): UIGradient
	local g = Instance.new("UIGradient")
	g.Color, g.Rotation = colors, turn
	if alpha then
		g.Transparency = alpha
	end
	g.Parent = f
	return g
end
local function text(parent: Instance, name: string, x: number, y: number, w: number, h: number, value: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local t = make("TextLabel", parent, name, x, y, w, h) :: TextLabel
	t.Text, t.TextSize, t.TextColor3, t.Font = value, size, color, font or BODY
	t.TextXAlignment = Enum.TextXAlignment.Left
	return t
end
local function outline(t: TextLabel, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness, s.Transparency = C.Night, thickness, 0.15
	s.Parent = t
end

-- os desenhos entram um por quadro, para a abertura não engasgar
local function paint(label: ImageLabel, get: () -> Content?, missing: (() -> ())?)
	local found = get()
	if found then
		label.ImageContent = found
	elseif missing then
		missing()
	end
end
local function icon(parent: Instance, x: number, y: number, size: number, name: string, color: Color3): ImageLabel
	local i = make("ImageLabel", parent, "Icone", x, y, size, size) :: ImageLabel
	i.ImageColor3 = color
	i.ZIndex = 3
	paint(i, function()
		return LobbyArte.icon(name)
	end, function()
		i.Image = ""
	end)
	return i
end

local borders: { UIGradient } = {}
-- vidro escuro com borda de energia, filete de dentro e um losango em cada canto
local function glass(parent: Instance, name: string, x: number, y: number, w: number, h: number): Frame
	local f = make("Frame", parent, name, x, y, w, h) :: Frame
	f.BackgroundColor3, f.BackgroundTransparency = C.White, 0.14
	f.Active = true
	blend(f, ColorSequence.new(rgb(9, 20, 42), rgb(16, 48, 74)), 68)
	round(f, 12)
	local s = stroke(f, C.White, 2, 0.05)
	table.insert(borders, blend(s, ColorSequence.new({ ColorSequenceKeypoint.new(0, C.Gold), ColorSequenceKeypoint.new(0.35, rgb(120, 84, 58)), ColorSequenceKeypoint.new(0.62, C.Teal), ColorSequenceKeypoint.new(1, rgb(24, 82, 112)) }), 30))
	local inner = make("Frame", f, "Filete", 6, 6, 0, 0) :: Frame
	inner.Size = UDim2.new(1, -12, 1, -12)
	round(inner, 8)
	stroke(inner, C.Teal, 1, 0.82)
	for i = 0, 3 do
		local d = make("Frame", f, "Losango", 0, 0, 8, 8) :: Frame
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.fromScale(i % 2, i // 2)
		d.Rotation = 45
		d.BackgroundColor3, d.BackgroundTransparency = C.Gold, 0
		d.ZIndex = 4
		stroke(d, C.Night, 1.5, 0)
	end
	return f
end
local function heading(parent: Instance, w: number, title: string, art: string, small: boolean)
	local size = if small then 20 else 26
	icon(parent, 14, if small then 8 else 12, size, art, C.Gold)
	local t = text(parent, "Titulo", 22 + size, if small then 5 else 9, w - 60, size + 6, title, if small then 21 else 28, C.White, TITLE)
	blend(t, ColorSequence.new(C.White, C.Gold), 90)
	local line = make("Frame", parent, "Linha", 14, if small then 34 else 46, w - 28, 2) :: Frame
	line.BackgroundColor3, line.BackgroundTransparency = C.White, 0
	blend(line, ColorSequence.new(C.Gold, C.Teal), 0, NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.55, 0.4), NumberSequenceKeypoint.new(1, 1) }))
end

-- reação ao mouse, ao toque e ao controle, igual em todos os botões
local function react(b: GuiButton, grow: number, over: ((on: boolean) -> ())?): UIScale
	local s = Instance.new("UIScale")
	s.Scale = 1
	s.Parent = b
	b.AutoButtonColor = false
	local inside = false
	local function set(on: boolean)
		if inside == on then
			return
		end
		inside = on
		tween(s, 0.18, { Scale = if on then grow else 1 }, Enum.EasingStyle.Back)
		if on then
			Audio.play("BotaoPassa", 0.4)
		end
		if over then
			over(on)
		end
	end
	b.MouseEnter:Connect(function()
		set(true)
	end)
	b.MouseLeave:Connect(function()
		set(false)
	end)
	b.SelectionGained:Connect(function()
		set(true)
	end)
	b.SelectionLost:Connect(function()
		set(false)
	end)
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			tween(s, 0.07, { Scale = 0.94 })
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			tween(s, 0.2, { Scale = if inside then grow else 1 }, Enum.EasingStyle.Back)
		end
	end)
	return s
end

type Look = { title: string, note: string?, art: string?, color: Color3 }
-- botão de vidro: ícone num disco, título grande, linha de apoio e um brilho que atravessa quando o mouse chega
local function button(parent: Instance, name: string, x: number, y: number, w: number, h: number, look: Look, run: () -> ()): TextButton
	local b = make("TextButton", parent, name, x + w / 2, y + h / 2, w, h) :: TextButton
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Text = ""
	b.BackgroundColor3, b.BackgroundTransparency = C.White, 0.06
	local paper = blend(b, ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(14, 34, 62)), ColorSequenceKeypoint.new(0.5, rgb(18, 50, 80)), ColorSequenceKeypoint.new(1, rgb(10, 26, 50)) }), 14)
	round(b, 11)
	local edge = stroke(b, look.color, 2, 0.35)
	local bar = make("Frame", b, "Barra", 0, 9, 4, h - 18) :: Frame
	bar.BackgroundColor3, bar.BackgroundTransparency = look.color, 0
	round(bar, 2)
	local left = 16
	local art: ImageLabel? = nil
	if look.art then
		local size = math.min(h - 18, 40)
		local disc = make("Frame", b, "Disco", 13, (h - size) / 2, size, size) :: Frame
		disc.BackgroundColor3, disc.BackgroundTransparency = look.color, 0.78
		round(disc, size)
		stroke(disc, look.color, 1.5, 0.3)
		art = icon(disc, size * 0.18, size * 0.18, size * 0.64, look.art, C.White)
		left = 13 + size + 10
	end
	local big = math.clamp(h * 0.42, 17, 27)
	local t = text(b, "Titulo", left, if look.note then h / 2 - big * 0.98 else 0, w - left - 8, if look.note then big + 4 else h, look.title, big, C.White, TITLE)
	t.TextScaled = true
	local most = Instance.new("UITextSizeConstraint")
	most.MaxTextSize, most.MinTextSize = big, 9
	most.Parent = t
	outline(t, 1.5)
	if look.note then
		text(b, "Nota", left, h / 2 + big * 0.22, w - left - 8, 15, look.note, math.clamp(h * 0.19, 10, 12), C.Dim, BODY)
	end
	react(b, 1.05, function(on: boolean)
		tween(edge, 0.2, { Transparency = if on then 0 else 0.35, Thickness = if on then 3 else 2 })
		tween(bar, 0.2, { Size = U2(if on then 7 else 4, h - 18) })
		if on then
			paper.Offset = Vector2.new(-0.8, 0)
			tween(paper, 0.45, { Offset = Vector2.zero })
		end
		if art then
			tween(art, 0.3, { Rotation = if on then -12 else 0 }, Enum.EasingStyle.Back)
		end
	end)
	b.Activated:Connect(function()
		Audio.play("BotaoTroca", 0.6)
		run()
	end)
	return b
end

--------------------------------------------------------------------------------
-- AGORA NO MUNDO: só o que está mesmo acontecendo no servidor
--------------------------------------------------------------------------------
type Row = { art: string, title: string, note: string, hot: boolean, color: Color3 }
local ABOUT: { [string]: string } = {
	Sol = "Mar calmo, bom para navegar", Nublado = "O céu fechou e o vento aumentou", Chuva = "O mar está mais agitado", Tempestade = "Raios e ondas gigantes no mar", Neblina = "Pouca visão: cuidado na água",
}
local function islandName(id: string): string
	for _, island in ipairs(GameConfig.Islands) do
		if island.Id == id then
			return island.Name
		end
	end
	local isle = SeaConfig.get(id)
	return if isle then isle.Name else "mar aberto"
end
function LobbyUi.world(): { Row }
	local rows: { Row } = {}
	local hour = DayCycle.clock()
	local day = hour >= 6 and hour < 18
	local left = if day then (18 - hour) / 12 * DayCycle.DayMinutes * 60 else ((6 - hour) % 24) / 12 * DayCycle.NightMinutes * 60
	table.insert(rows, if day then { art = "Sol", title = "Dia nas ilhas", note = "Anoitece em " .. clock(left), hot = false, color = C.Gold } else { art = "Lua", title = "Noite nas ilhas", note = "Amanhece em " .. clock(left), hot = false, color = rgb(150, 176, 255) })
	local weather = WeatherConfig.get(workspace:GetAttribute("Weather"))
	table.insert(rows, { art = if weather.Id == "Sol" then "Sol" else "Nuvem", title = weather.Name, note = ABOUT[weather.Id] or "", hot = weather.Lightning > 0, color = C.Teal })
	-- chefes: primeiro os que estão de pé
	local folder = workspace:FindFirstChild("Enemies")
	local up: { Row }, down: { Row } = {}, {}
	local seen: { [string]: boolean } = {}
	for _, m in ipairs(if folder then folder:GetChildren() else {}) do
		local id = m:GetAttribute("EnemyId")
		if m:GetAttribute("IsBoss") == true and type(id) == "string" and not seen[id] then
			for _, enemy in ipairs(GameConfig.Enemies) do
				if enemy.Id == id then
					seen[id] = true
					local name = string.gsub(string.match(enemy.Name, "^[^,]+") or enemy.Name, "^Boss ", "")
					if m:GetAttribute("Alive") ~= true then
						table.insert(down, { art = "Chefe", title = name, note = "Derrotado: volta em breve", hot = false, color = C.Dim })
					elseif m:GetAttribute("Risen") == 0 then
						table.insert(up, { art = "Chefe", title = name, note = if enemy.IslandId == "Mar" then "Dorme no mar, ao norte da vila" else "Adormecido: " .. islandName(enemy.IslandId), hot = false, color = C.Coral })
					else
						local life = m:GetAttribute("Life")
						local hurt = type(life) == "number" and life < 0.99
						table.insert(up, 1, { art = "Chefe", title = name, note = (if hurt then "Em combate: " else "Desafio aberto: ") .. (if enemy.IslandId == "Mar" then "mar do norte" else islandName(enemy.IslandId)), hot = true, color = C.Coral })
					end
				end
			end
		end
	end
	for _, r in ipairs(up) do
		table.insert(rows, r)
	end
	for _, r in ipairs(down) do
		table.insert(rows, r)
	end
	return rows
end

--------------------------------------------------------------------------------
-- A TELA
--------------------------------------------------------------------------------
function LobbyUi.create(gui: ScreenGui, actions: Actions, again: boolean): Tela
	local player = Players.LocalPlayer
	table.clear(borders)
	local screen = make("Frame", gui, "TelaInicial", 0, 0, 0, 0) :: Frame
	screen.Size = UDim2.fromScale(1, 1)
	screen.ClipsDescendants = true
	-- sombra nos lados: o texto sempre se lê, e o meio da cena fica limpo
	local shade = make("Frame", screen, "Sombra", 0, 0, 0, 0) :: Frame
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3, shade.BackgroundTransparency = rgb(4, 10, 24), 0
	blend(shade, ColorSequence.new(C.White), 0, NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(0.34, 0.95), NumberSequenceKeypoint.new(0.68, 0.98), NumberSequenceKeypoint.new(1, 0.35) }))
	local flash = make("Frame", gui, "Clarao", 0, 0, 0, 0) :: Frame
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = C.White
	flash.ZIndex = 50
	blend(flash, ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(150, 246, 238)), ColorSequenceKeypoint.new(0.5, C.White), ColorSequenceKeypoint.new(1, rgb(150, 246, 238)) }), 90)

	type Group = { frame: Frame, scale: UIScale, home: UDim2, away: UDim2 }
	local groups: { Group } = {}
	local sweeps: { { g: UIGradient, period: number, phase: number } } = {}
	local floats: { { inst: GuiObject, home: UDim2, x: number, y: number, turn: number, speed: number } } = {}
	local drops: { { inst: Frame, x: number, y: number, rise: number, speed: number, phase: number } } = {}
	local pulse: UIScale? = nil
	local overPlay = false
	local dead, leaving = false, false
	local now, page = 0, "Inicio"
	local newsAt, newsClock = 1, 0
	local showNews: ((index: number, way: number) -> ())? = nil
	local showWorld: (() -> ())? = nil
	local home: { GuiButton } = {}

	local function group(name: string, anchor: Vector2, at: UDim2, w: number, h: number, k: number, away: UDim2): Frame
		local f = make("Frame", screen, name, 0, 0, w, h) :: Frame
		f.AnchorPoint, f.Position = anchor, away
		local s = Instance.new("UIScale")
		s.Scale = k
		s.Parent = f
		table.insert(groups, { frame = f, scale = s, home = at, away = away })
		return f
	end
	local enterAt = 0 -- quando a entrada começa: se algo mudar no meio dela, a tela é refeita sem pular a animação
	local function enter(delay: number)
		enterAt = os.clock() + delay
		for i, g in ipairs(groups) do
			g.frame.Position = g.away
			task.delay(delay + (i - 1) * 0.09, function()
				if g.frame.Parent and not leaving then
					tween(g.frame, 0.7, { Position = g.home }, Enum.EasingStyle.Quint)
				end
			end)
		end
	end
	local function clear()
		for _, g in ipairs(groups) do
			g.frame:Destroy()
		end
		table.clear(groups)
		table.clear(sweeps)
		table.clear(floats)
		table.clear(drops)
		table.clear(borders)
		table.clear(home)
		pulse, showNews, showWorld = nil, nil, nil
	end
	local function measure(): (boolean, number, number, number)
		local size = gui.AbsoluteSize
		local w, h = math.max(1, size.X), math.max(1, size.Y)
		local small = h < 560 or w < 900 or w < h
		local k = if w < h then math.clamp(math.min((h - 170) / 392, w / 380), 0.45, 1.8) elseif small then math.clamp(math.min((h - 14) / 392, w / 760), 0.45, 1.5) else math.clamp(math.min(h / 720, w / 1240), 0.6, 2)
		return small, k, w, h
	end
	local function number(name: string): number
		local v = player:GetAttribute(name)
		return if type(v) == "number" then v else 1
	end
	local open: (name: string) -> ()

	------------------------------------------------------------ página inicial
	local function newsPanel(parent: Instance, y: number, w: number, h: number, small: boolean)
		local box = glass(parent, "Novidades", 0, y, w, h)
		heading(box, w, "NOVIDADES", "Noticias", small)
		local top = if small then 40 else 56
		local window = make("Frame", box, "Janela", 12, top, w - 24, h - top - (if small then 20 else 28)) :: Frame
		window.ClipsDescendants = true
		round(window, 8)
		local cw, ch = w - 24, h - top - (if small then 20 else 28)
		local dots: { Frame } = {}
		local total = #LobbyConfig.News
		for i = 1, total do
			local d = make("TextButton", box, "Ponto" .. i, w / 2 + (i - (total + 1) / 2) * 20 - 9, h - (if small then 19 else 24), 18, 18) :: TextButton
			d.Text = ""
			local dot = make("Frame", d, "Bola", 5, 5, 8, 8) :: Frame
			dot.BackgroundColor3, dot.BackgroundTransparency = C.Teal, 0.6
			dot.Rotation = 45
			dots[i] = dot
			d.Activated:Connect(function()
				if showNews and i ~= newsAt then
					showNews(i, if i > newsAt then 1 else -1)
				end
			end)
		end
		local card: GuiButton? = nil
		local function show(index: number, way: number)
			newsAt, newsClock = index, 0
			local item = LobbyConfig.News[index]
			local old = card
			local c = make("TextButton", window, "Cartao", cw * way, 0, cw, ch) :: TextButton
			c.Text = ""
			c.AutoButtonColor = false
			c.BackgroundColor3, c.BackgroundTransparency = C.White, 0
			blend(c, ColorSequence.new({ ColorSequenceKeypoint.new(0, item.Color:Lerp(C.White, 0.12)), ColorSequenceKeypoint.new(0.55, item.Color:Lerp(C.Night, 0.45)), ColorSequenceKeypoint.new(1, C.Night) }), 62)
			round(c, 8)
			local mark = icon(c, cw - ch * 0.78, -ch * 0.12, ch * 0.95, item.Icon, C.White) -- o ícone grande, como marca d'água
			mark.ImageTransparency = 0.8
			mark.Rotation = 10
			table.insert(floats, { inst = mark, home = mark.Position, x = 2, y = 5, turn = 5, speed = 0.8 })
			local tag = text(c, "Selo", 12, if small then 8 else 14, 14 + #item.Tag * (if small then 8 else 9), if small then 17 else 21, item.Tag, if small then 11 else 13, C.Night, BOLD)
			tag.BackgroundColor3, tag.BackgroundTransparency = C.Gold, 0
			tag.TextXAlignment = Enum.TextXAlignment.Center
			round(tag, 5)
			local body = if small then 32 else 58
			local title = text(c, "Nome", 12, ch - body - (if small then 30 else 48), cw - 24, if small then 26 else 40, item.Title, if small then 22 else 30, C.White, TITLE)
			title.TextScaled = true
			local most = Instance.new("UITextSizeConstraint")
			most.MaxTextSize, most.MinTextSize = if small then 22 else 30, 10
			most.Parent = title
			outline(title, 2)
			local about = text(c, "Texto", 12, ch - body - 4, cw - 24, body, item.Text, if small then 11 else 14, C.Foam, BODY)
			about.TextWrapped = true
			about.TextYAlignment = Enum.TextYAlignment.Top
			c.Activated:Connect(function() -- tocar no cartão mostra o próximo
				if showNews and card == c then
					Audio.play("BotaoTroca", 0.5)
					showNews(newsAt % total + 1, 1)
				end
			end)
			card = c
			tween(c, if way == 0 then 0 else 0.45, { Position = U2(0, 0) }, Enum.EasingStyle.Quint)
			if old then
				tween(old, 0.45, { Position = U2(-cw * way, 0) }, Enum.EasingStyle.Quint)
				task.delay(0.5, function()
					for n = #floats, 1, -1 do
						if floats[n].inst:IsDescendantOf(old) then
							table.remove(floats, n)
						end
					end
					old:Destroy()
				end)
			end
			for i, dot in ipairs(dots) do
				tween(dot, 0.25, { BackgroundTransparency = if i == index then 0 else 0.6, BackgroundColor3 = if i == index then C.Gold else C.Teal, Size = if i == index then U2(10, 10) else U2(8, 8) })
			end
		end
		showNews = show
		show(newsAt, 0)
	end

	local function worldPanel(parent: Instance, y: number, w: number, h: number, small: boolean)
		local box = glass(parent, "Agora", 0, y, w, h)
		heading(box, w, "AGORA NO MUNDO", "Mundo", small)
		local top, tall = if small then 39 else 54, if small then 38 else 47
		local count = math.floor((h - top - 4) / tall)
		local lines = {}
		for i = 1, count do
			local line = make("Frame", box, "Linha" .. i, 12, top + (i - 1) * tall, w - 24, tall - 5) :: Frame
			line.BackgroundColor3, line.BackgroundTransparency = C.Teal, if i % 2 == 1 then 0.92 else 0.97
			round(line, 7)
			local size = tall - 15
			local art = make("ImageLabel", line, "Icone", 7, 5, size, size) :: ImageLabel
			local title = text(line, "Nome", size + 16, 2, w - 24 - size - 34, tall / 2 - 3, "", if small then 14 else 17, C.White, TITLE)
			title.TextScaled = true
			local most = Instance.new("UITextSizeConstraint")
			most.MaxTextSize, most.MinTextSize = if small then 14 else 17, 8
			most.Parent = title
			local note = text(line, "Nota", size + 16, tall / 2 - 2, w - 24 - size - 34, tall / 2 - 5, "", if small then 10 else 12, C.Dim, BODY)
			local dot = make("Frame", line, "Aceso", w - 24 - 16, (tall - 5) / 2 - 4, 8, 8) :: Frame
			dot.BackgroundColor3 = C.Coral
			round(dot, 4)
			lines[i] = { frame = line, art = art, title = title, note = note, dot = dot, last = "" }
		end
		local start = 0
		local since = 0
		showWorld = function()
			local rows = LobbyUi.world()
			since += 1
			if #rows > count and since % 6 == 0 then -- mais chefes que linhas: eles se revezam
				start = (start + 1) % (#rows - 2)
			end
			for i, line in ipairs(lines) do
				local at = if i <= 2 then i else 3 + (i - 3 + start) % math.max(1, #rows - 2)
				local row = if i - 2 <= math.max(0, #rows - 2) then rows[at] else nil
				line.frame.Visible = row ~= nil
				if row then
					line.title.Text, line.note.Text = row.title, row.note
					line.art.ImageColor3 = row.color
					line.dot.Visible = row.hot
					line.dot.BackgroundTransparency = if since % 2 == 0 then 0.55 else 0
					if line.last ~= row.art then
						line.last = row.art
						paint(line.art, function()
							return LobbyArte.icon(row.art)
						end)
					end
				end
			end
		end
		showWorld()
	end

	local function startPage()
		local small, k, w, h = measure()
		local margin = if small then 40 else 54
		local tallScreen = w < h -- celular em pé: só a coluna principal
		local lw, lh = if small then 312 else 440, if small then 392 else 690
		local left = group("Esquerda", Vector2.new(0, 0.5), UDim2.new(0, margin * k, 0.5, 0), lw, lh, k, UDim2.new(0, -(lw + 40) * k, 0.5, 0))

		-- logo
		local gw = if small then 252 else 430
		local logo = make("Frame", left, "Logo", 0, if small then 34 else 34, gw, gw * 300 / 640) :: Frame
		local art = make("ImageLabel", logo, "Desenho", 0, 0, 0, 0) :: ImageLabel
		art.Size = UDim2.fromScale(1, 1)
		art.AnchorPoint, art.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		table.insert(sweeps, { g = blend(art, ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(232, 236, 240)), ColorSequenceKeypoint.new(0.45, rgb(232, 236, 240)), ColorSequenceKeypoint.new(0.5, C.White), ColorSequenceKeypoint.new(0.55, rgb(232, 236, 240)), ColorSequenceKeypoint.new(1, rgb(232, 236, 240)) }), 20), period = 5, phase = 0 })
		paint(art, LobbyArte.logo, function()
			for i, word in ipairs({ "ANIME", "LEGACY" }) do
				local t = text(logo, "Letras" .. i, gw * 0.05, gw * (if i == 1 then 0.03 else 0.17), gw * 0.95, gw * (if i == 1 then 0.17 else 0.28), word, gw * (if i == 1 then 0.17 else 0.29), C.White, TITLE)
				blend(t, if i == 1 then ColorSequence.new(C.White, C.Teal) else ColorSequence.new(rgb(255, 244, 200), rgb(255, 168, 66)), 90)
				outline(t, if small then 2 else 4)
			end
		end)
		table.insert(floats, { inst = art, home = art.Position, x = 0, y = if small then 2 else 4, turn = 0.7, speed = 0.9 })
		local line = text(left, "Subtitulo", 6, if small then 156 else 240, lw, if small then 20 else 28, "A LENDA DAS NOVE MARÉS", if small then 17 else 24, C.Foam, TITLE)
		outline(line, 1.5)

		-- JOGAR
		local pw = if small then 296 else 400
		local ph = pw * 150 / 460
		local py = if small then 188 else 408
		if not small then
			text(left, "Jogador", 8, 366, lw, 24, string.format("%s   •   NÍVEL %d   •   %s", string.upper(player.DisplayName or player.Name), number("Level"), CrewConfig.hero(number("Hero")).Name), 15, C.Gold, BOLD).TextTruncate = Enum.TextTruncate.AtEnd
		end
		local play = make("TextButton", left, "Jogar", pw / 2, py + ph / 2, pw, ph) :: TextButton
		play.AnchorPoint = Vector2.new(0.5, 0.5)
		play.Text = ""
		for i = 1, 9 do -- gotas que sobem do botão
			local size = 3 + i % 3 * 2
			local d = make("Frame", play, "Gota", 0, 0, size, size) :: Frame
			d.BackgroundColor3 = if i % 2 == 0 then C.Gold else C.Teal
			round(d, size)
			table.insert(drops, { inst = d, x = pw * (0.06 + i * 0.095), y = ph * 0.5, rise = ph * 0.75, speed = 0.22 + i % 4 * 0.05, phase = i * 0.37 })
		end
		local shape = make("ImageLabel", play, "Desenho", 0, 0, 0, 0) :: ImageLabel
		shape.Size = UDim2.fromScale(1, 1)
		shape.ZIndex = 2
		local shine = blend(shape, ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(226, 226, 226)), ColorSequenceKeypoint.new(0.4, rgb(226, 226, 226)), ColorSequenceKeypoint.new(0.5, C.White), ColorSequenceKeypoint.new(0.6, rgb(226, 226, 226)), ColorSequenceKeypoint.new(1, rgb(226, 226, 226)) }), 18)
		table.insert(sweeps, { g = shine, period = 2.6, phase = 0.6 })
		paint(shape, LobbyArte.play, function()
			local plate = make("Frame", play, "Placa", 0, ph * 0.12, pw, ph * 0.76) :: Frame
			plate.BackgroundColor3, plate.BackgroundTransparency = C.White, 0
			blend(plate, ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 226, 150)), ColorSequenceKeypoint.new(0.5, rgb(255, 164, 76)), ColorSequenceKeypoint.new(1, rgb(206, 74, 66)) }), 90)
			round(plate, 26)
			stroke(plate, C.Night, 4, 0)
			local word = text(plate, "Palavra", 0, 0, pw, ph * 0.76, "JOGAR", ph * 0.6, C.White, TITLE)
			word.TextXAlignment = Enum.TextXAlignment.Center
			outline(word, 3)
		end)
		pulse = react(play, 1.07, function(on: boolean)
			overPlay = on
		end)
		play.Activated:Connect(actions.play)
		table.insert(home, play)
		if again then
			local t = text(left, "Volta", 10, py + ph - 6, pw, 18, "VOLTAR PARA ONDE VOCÊ PAROU", if small then 11 else 13, C.Foam, BOLD)
			outline(t, 1.5)
		end

		-- os dois botões de baixo
		local by, bw, bh = if small then 306 else 566, (pw - 12) / 2, if small then 52 else 68
		table.insert(home, button(left, "Personagem", 0, by, bw, bh, { title = "PERSONALIZAR", note = "Herói e faixa", art = "Heroi", color = C.Teal }, function()
			open("Personagem")
		end))
		table.insert(home, button(left, "Loja", bw + 12, by, bw, bh, { title = "LOJA", note = "Só enfeites", art = "Loja", color = C.Gold }, function()
			open("Loja")
		end))
		if not small and UserInputService.KeyboardEnabled then
			text(left, "Dica", 6, 648, lw, 18, "F2 abre esta tela durante o jogo", 12, C.Dim, BODY)
		end

		-- coluna da direita
		local rw, rh = if small then 258 else 344, if small then 392 else 690
		if tallScreen then
			rh = 60
		end
		local right = group("Direita", Vector2.new(1, if tallScreen then 0 else 0.5), if tallScreen then UDim2.new(1, -12, 0, 60) else UDim2.new(1, -margin * k, 0.5, 0), rw, rh, k, UDim2.new(1, (rw + 40) * k, if tallScreen then 0 else 0.5, if tallScreen then 60 else 0))
		local s = if small then 38 else 48
		local function small_(name: string, slot: number, art_: string, run: () -> ()): (TextButton, ImageLabel)
			local b = make("TextButton", right, name, rw - s / 2 - slot * (s + 10), s / 2, s, s) :: TextButton
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.Text = ""
			b.BackgroundColor3, b.BackgroundTransparency = rgb(12, 32, 58), 0.1
			round(b, s)
			local edge = stroke(b, C.Teal, 2, 0.35)
			local i = icon(b, s * 0.22, s * 0.22, s * 0.56, art_, C.White)
			react(b, 1.12, function(on: boolean)
				tween(edge, 0.2, { Transparency = if on then 0 else 0.35 })
				tween(i, 0.4, { Rotation = if on and art_ == "Ajustes" then 90 else 0 }, Enum.EasingStyle.Back)
			end)
			b.Activated:Connect(run)
			table.insert(home, b)
			return b, i
		end
		small_("Configuracoes", 0, "Ajustes", function()
			open("Ajustes")
		end)
		local _, note = small_("Som", 1, "Som", function()
			actions.option("Music", if player:GetAttribute("Music") == "Muda" then "Baixa" else "Muda")
		end)
		note.ImageTransparency = if player:GetAttribute("Music") == "Muda" then 0.65 else 0
		if not tallScreen then
			newsPanel(right, if small then 46 else 62, rw, if small then 168 else 316, small)
			worldPanel(right, if small then 222 else 392, rw, if small then 160 else 250, small)
		end
	end

	------------------------------------------------------------ páginas de dentro
	local tab = "Cabelo" -- aba aberta na página APARÊNCIA
	local redraw: () -> ()
	local PW, PH = 460, 452
	local function inner(name: string, title: string, art: string, back: string?): Frame
		local small, k, w, h = measure()
		if small then
			k = math.clamp(math.min((h - 16) / (PH + 6), (w - 20) / (PW + 20)), 0.4, 1.4)
		end
		local f = group("Pagina", Vector2.new(0, 0.5), UDim2.new(0, (if small then 44 else 64) * math.min(k, 1), 0.5, if small then 4 else 0), PW, PH, k, UDim2.new(0, -(PW + 60) * k, 0.5, 0))
		local box = glass(f, name, 0, 0, PW, PH)
		heading(box, PW, title, art, false)
		local b = button(box, "Voltar", 14, PH - 60, 150, 46, { title = "VOLTAR", art = "Voltar", color = C.Teal }, function()
			open(back or "Inicio")
		end)
		table.insert(home, b)
		return box
	end

	local function heroPage()
		local box = inner("Personalizar", "PERSONALIZAR", "Heroi")
		local mine, sash = number("Hero"), number("Cor")
		for i, hero in ipairs(CrewConfig.Heroes) do
			local on = i == mine
			local b = make("TextButton", box, "Hero" .. i, PW / 2, 62 + (i - 1) * 80 + 36, PW - 28, 72) :: TextButton
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.Text = ""
			b.BackgroundColor3, b.BackgroundTransparency = C.White, 0
			blend(b, ColorSequence.new({ ColorSequenceKeypoint.new(0, hero.Color:Lerp(C.Night, if on then 0.25 else 0.66)), ColorSequenceKeypoint.new(0.6, C.Deep), ColorSequenceKeypoint.new(1, C.Night) }), 8)
			round(b, 10)
			local edge = stroke(b, if on then C.Gold else hero.Color, if on then 3 else 1.5, if on then 0 else 0.5)
			text(b, "Nome", 16, 7, 170, 32, hero.Name, 30, C.White, TITLE)
			text(b, "Estilo", 16, 42, 170, 18, hero.Style, 13, C.Foam, BOLD)
			for n, art in ipairs(CrewConfig.Arts) do -- as duas artes dele
				local y = 9 + (n - 1) * 28
				local key = text(b, "Tecla", 190, y + 1, 24, 24, art.Slot, 14, C.Night, BOLD)
				key.BackgroundColor3, key.BackgroundTransparency = C.Gold, 0
				key.TextXAlignment = Enum.TextXAlignment.Center
				round(key, 6)
				text(b, "Arte", 222, y, 150, 26, hero.Moves[art.Id].Name, 15, C.White, BOLD)
			end
			if on then
				local seal = make("Frame", b, "Escolhido", PW - 28 - 48, 20, 32, 32) :: Frame
				seal.BackgroundColor3, seal.BackgroundTransparency = C.Gold, 0
				round(seal, 16)
				icon(seal, 6, 6, 20, "Certo", C.Night)
			end
			react(b, 1.025, function(over: boolean)
				if not on then
					tween(edge, 0.15, { Transparency = if over then 0 else 0.5 })
				end
			end)
			b.Activated:Connect(function()
				if number("Hero") ~= i then
					Audio.play("Train", 0.35, 0.9 + i * 0.12)
					actions.hero(i)
				end
			end)
			table.insert(home, b)
		end
		text(box, "Faixa", 18, 306, 130, 24, "COR DA FAIXA", 15, C.Gold, BOLD)
		for i, color in ipairs(CrewConfig.Colors) do
			local b = make("TextButton", box, "Cor" .. i, 18 + (i - 1) * 74 + 32, 356, 64, 38) :: TextButton
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.Text = ""
			b.BackgroundColor3, b.BackgroundTransparency = C.White, 0
			blend(b, ColorSequence.new(color:Lerp(C.White, 0.35), color:Lerp(C.Night, 0.2)), 70)
			round(b, 9)
			stroke(b, if i == sash then C.White else C.Night, if i == sash then 3 else 2, if i == sash then 0 else 0.3)
			if i == sash then
				icon(b, 22, 9, 20, "Certo", C.Night)
			end
			react(b, 1.08)
			b.Activated:Connect(function()
				if number("Cor") ~= i then
					Audio.play("Train", 0.3, 1.2)
					actions.color(i)
				end
			end)
			table.insert(home, b)
		end
		text(box, "Aviso", 150, 306, PW - 164, 24, "O herói muda as artes J e U. Poderes e nível não mudam.", 10, C.Dim, BODY)
		table.insert(home, button(box, "Aparencia", 178, PH - 60, PW - 192, 46, { title = "APARÊNCIA", art = "Heroi", color = C.Gold }, function()
			open("Aparencia")
		end))
	end

	-- a própria peça dentro do botão, enquadrada pelo tamanho dela
	local LIMB_AT: { [string]: CFrame } = { ["Right Arm"] = CFrame.new(1.5, 0, 0), ["Left Arm"] = CFrame.new(-1.5, 0, 0), ["Right Leg"] = CFrame.new(0.5, -2, 0), ["Left Leg"] = CFrame.new(-0.5, -2, 0) }
	local function showcase(parent: Instance, slot: AparenciaConfig.Slot, name: string, hair: Color3)
		local shelf = Modelos.find("Aparencia", 0)
		local box = shelf and shelf:FindFirstChild(slot.Id)
		local source = box and box:FindFirstChild(name)
		if not source then
			return
		end
		local view = make("ViewportFrame", parent, "Peca", 3, 3, 52, 52) :: ViewportFrame
		view.Ambient, view.LightColor, view.LightDirection = Color3.fromRGB(150, 150, 160), C.White, Vector3.new(0.4, -1, 0.8)
		local model = Instance.new("Model")
		for _, piece in ipairs(source:GetChildren()) do
			if piece:IsA("BasePart") then
				local part = piece:Clone()
				part.CFrame = (LIMB_AT[piece.Name] or CFrame.identity) * piece.CFrame
				part.Anchored = true
				if slot.Id == "Cabelo" or slot.Id == "Barba" then
					part.Color = hair:Lerp(C.White, 0.12)
				end
				part.Parent = model
			end
		end
		model.Parent = view
		local at, size = model:GetBoundingBox()
		local far = math.max(size.Magnitude, 0.6) * 1.12
		local lens = Instance.new("Camera")
		lens.FieldOfView = 50
		-- a frente do corpo é -Z; a capa se vê por trás
		lens.CFrame = CFrame.lookAt(at.Position + Vector3.new(0.45, 0.22, if slot.Id == "Costas" then 1 else -1).Unit * far, at.Position)
		lens.Parent = view
		view.CurrentCamera = lens
	end

	-- um relevo do rosto dentro do botão, visto de frente. A malha pode ainda estar vindo do servidor: o botão já funciona e ela entra quando chegar
	local FLESH = Color3.fromRGB(237, 194, 158)
	local function carved(parent: Instance, name: string, iris: Color3?, tint: Color3?)
		local view = make("ViewportFrame", parent, "Peca", 3, 3, 52, 52) :: ViewportFrame
		view.Ambient, view.LightColor, view.LightDirection = Color3.fromRGB(190, 190, 195), Color3.fromRGB(120, 120, 120), Vector3.new(0.3, -1, 1)
		view:SetAttribute("Relevo", name)
		task.spawn(function()
			local pieces = SeaMesh.pieces(AparenciaConfig.Relief)
			local main = pieces[name]
			if not view.Parent or not main or not main.part:IsA("MeshPart") then
				return
			end
			for suffix, color in pairs({ [""] = tint or C.White, Iris = iris or C.White }) do
				local piece = pieces[name .. suffix]
				if piece then
					local part, at = SeaMesh.clone(piece, 1, view)
					part.Anchored, part.Color, part.CFrame = true, color, at
				end
			end
			local lens = Instance.new("Camera")
			lens.FieldOfView = 20
			lens.CFrame = CFrame.lookAt(Vector3.new(0, main.center.Y, -0.6 - math.max(main.size.X, main.size.Y, 0.3) * 0.56 / math.tan(math.rad(10))), Vector3.new(0, main.center.Y, 0))
			lens.Parent = view
			view.CurrentCamera = lens
		end)
	end

	-- APARÊNCIA: abas em cima, uma fileira por tipo de peça (ou uma grade, quando há muitas opções). O personagem da cena muda na hora em que o servidor aceita
	local rolls: { [string]: number } = {} -- onde cada fileira estava, para não voltar ao começo a cada toque
	local function lookPage()
		local box = inner("Aparencia", "APARÊNCIA", "Heroi", "Personagem")
		local look = AparenciaConfig.decode(player:GetAttribute("Aparencia"))
		local letters, x = 0, 14 -- cada aba tem a largura do nome dela
		for _, g in ipairs(AparenciaConfig.Groups) do
			letters += utf8.len(g.Name) :: number
		end
		local pad = (PW - 28 - 4 * (#AparenciaConfig.Groups - 1) - letters * 10) / #AparenciaConfig.Groups
		for _, g in ipairs(AparenciaConfig.Groups) do
			local tw = (utf8.len(g.Name) :: number) * 10 + pad
			local on = g.Id == tab
			local b = make("TextButton", box, "Aba" .. g.Id, x + tw / 2, 74, tw, 32) :: TextButton
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.Text, b.Font, b.TextSize, b.TextColor3 = g.Name, TITLE, 12, if on then C.Night else C.Foam
			b.BackgroundColor3, b.BackgroundTransparency = if on then C.Gold else C.Deep, if on then 0 else 0.2
			round(b, 8)
			stroke(b, C.Gold, 1.5, if on then 0 else 0.6)
			react(b, 1.05)
			b.Activated:Connect(function()
				if tab ~= g.Id then
					tab = g.Id
					Audio.play("BotaoTroca", 0.6)
					actions.page(tab)
					actions.turn(false)
					redraw()
				end
			end)
			table.insert(home, b)
			x += tw + 4
		end
		local y = 98
		local tint = (AparenciaConfig.slot("CorCabelo") :: any).Colors[look.CorCabelo or 0] or AparenciaConfig.Dark
		for _, slot in ipairs(AparenciaConfig.Slots) do
			if slot.Group == tab then
				local mine = look[slot.Id] or AparenciaConfig.default(slot.Id)
				local order = AparenciaConfig.order(slot)
				local place = (table.find(order, mine) or 1) - 1
				local columns = if slot.Grid then 6 else #order
				text(box, "Tipo" .. slot.Id, 18, y, PW - 36, 20, slot.Name, 14, C.Gold, BOLD)
				local tall = slot.Grid or 74
				local strip = make("ScrollingFrame", box, "Fileira" .. slot.Id, 14, y + 20, PW - 28, tall) :: ScrollingFrame
				y += tall + 23
				strip.ScrollingDirection = if slot.Grid then Enum.ScrollingDirection.Y else Enum.ScrollingDirection.X
				strip.ScrollBarThickness, strip.ScrollBarImageColor3 = 5, C.Teal
				strip.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
				if slot.Grid then
					strip.CanvasSize = U2(0, math.ceil(#order / columns) * 66 + 6)
					strip.CanvasPosition = Vector2.new(0, rolls[slot.Id] or math.max(0, math.floor(place / columns) * 66 - tall / 2 + 34))
				else
					strip.CanvasSize = U2(#order * 66 + 6, 0)
					strip.CanvasPosition = Vector2.new(rolls[slot.Id] or math.max(0, place * 66 - 180), 0)
				end
				strip:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
					rolls[slot.Id] = if slot.Grid then strip.CanvasPosition.Y else strip.CanvasPosition.X
				end)
				for n, i in ipairs(order) do
					local on = i == mine
					local b = make("TextButton", strip, slot.Id .. i, (if slot.Grid then 14 else 6) + (n - 1) % columns * 66 + 29, 34 + math.floor((n - 1) / columns) * 66, 58, 58) :: TextButton
					b.AnchorPoint = Vector2.new(0.5, 0.5)
					b.Text = ""
					b.BackgroundColor3, b.BackgroundTransparency = if slot.Colors and i > 0 then slot.Colors[i] else C.Deep:Lerp(C.White, 0.16), 0
					round(b, 10)
					stroke(b, if on then C.Gold else C.Night, if on then 3 else 1.5, if on then 0 else 0.35)
					if i == 0 then
						local none = text(b, "Nenhum", 0, 0, 58, 58, slot.None :: string, 13, C.Foam, BOLD)
						none.TextXAlignment = Enum.TextXAlignment.Center
					elseif AparenciaConfig.mesh(slot, i) then
						b.BackgroundColor3 = FLESH
						carved(b, AparenciaConfig.mesh(slot, i) :: string, if slot.Id == "Olhos" then AparenciaConfig.iris(look, slot, i) else nil, if slot.Id == "Sobrancelha" then tint else nil)
					elseif slot.Icons then
						local pic = make("ImageLabel", b, "Peca", -9, if slot.Id == "Olhos" then 0 elseif slot.Id == "Boca" then -20 else -9, 76, 76) :: ImageLabel
						pic.Image = AparenciaConfig.icon(slot, i)
						b.BackgroundColor3 = FLESH -- o rosto é desenhado em preto fino: um fundo cor de pele deixa ver
						b.ClipsDescendants = true
					elseif AparenciaConfig.item(slot, i) then
						local pic = if slot.Id == "Camisa" then make("ImageLabel", b, "Peca", -22, -18, 98, 98) elseif slot.Id == "Calca" then make("ImageLabel", b, "Peca", -34, -64, 146, 146) else make("ImageLabel", b, "Peca", 2, 2, 54, 54) -- a foto da roupa traz o manequim inteiro: aqui só aparece a parte dela
						b.ClipsDescendants = slot.Id == "Camisa" or slot.Id == "Calca"
						pic.Image = string.format("rbxthumb://type=Asset&id=%d&w=420&h=420", AparenciaConfig.item(slot, i) :: number) -- a foto do item, na maior resolução que o Roblox dá
						pic.ScaleType = Enum.ScaleType.Fit
						b.BackgroundColor3 = Color3.fromRGB(150, 164, 182) -- claro o bastante para cabelo preto, escuro o bastante para branco
					elseif slot.Models then
						showcase(b, slot, slot.Models[i], tint)
					end
					if on and i > 0 then
						local seal = make("Frame", b, "Escolhido", 38, 2, 18, 18) :: Frame
						seal.BackgroundColor3, seal.BackgroundTransparency, seal.ZIndex = C.Gold, 0, 4
						round(seal, 9)
						icon(seal, 3, 3, 12, "Certo", C.Night).ZIndex = 5
					end
					react(b, 1.07)
					b.Activated:Connect(function()
						actions.turn(slot.Id == "Costas")
						if not on then
							Audio.play("Train", 0.3, 1.2)
							actions.look(slot.Id, i)
						end
					end)
					table.insert(home, b)
				end
			end
		end
		table.insert(home, button(box, "Limpar", 178, PH - 60, PW - 192, 46, { title = "VOLTAR AO MEU AVATAR", color = C.Coral }, function()
			actions.turn(false)
			actions.look("Limpar", 0)
		end))
	end

	local function shopPage()
		local box = inner("LojaPainel", "LOJA", "Loja")
		local say = text(box, "Aviso", 18, 328, PW - 36, 40, "", 14, C.Gold, BOLD)
		say.TextWrapped = true
		for i, pass in ipairs(CrewConfig.Passes) do
			local sale = pass.Id > 0
			local b = button(box, pass.Key, 14, 64 + (i - 1) * 92, PW - 28, 80, { title = string.upper(pass.Name), note = if sale then "Toque para ver o preço no Roblox" else "Em breve: ainda não está à venda", art = if pass.Key == "Coroa" then "Certo" else "Mundo", color = if sale then C.Gold else C.Dim }, function()
				actions.buy(pass, function(value: string)
					if say.Parent then
						say.Text = value
					end
				end)
			end)
			table.insert(home, b)
		end
		local t = text(box, "Regra", 18, 258, PW - 36, 56, "Tudo aqui é enfeite. Nenhum passe dá força: quem treina mais continua mais forte.", 14, C.Foam, BODY)
		t.TextWrapped = true
	end

	local MUSIC = { { Id = "Baixa", Name = "Baixa" }, { Id = "Alta", Name = "Alta" }, { Id = "Muda", Name = "Desligada" } }
	local function settingsPage()
		local box = inner("Ajustes", "CONFIGURAÇÕES", "Ajustes")
		local function cycle(row: number, key: string, title: string, options: { { Id: string, Name: string } })
			local value = player:GetAttribute(key)
			local index = 1
			for i, o in ipairs(options) do
				if o.Id == value then
					index = i
				end
			end
			table.insert(home, button(box, key, 14, 62 + (row - 1) * 80, PW - 28, 70, { title = title, note = options[index].Name, art = if key == "Graphics" then "Sol" else "Som", color = C.Teal }, function()
				actions.option(key, options[index % #options + 1].Id)
			end))
		end
		cycle(1, "Graphics", "GRÁFICOS", Graphics.Options)
		cycle(2, "Music", "MÚSICA", MUSIC)
		for i, o in ipairs({ { "FxLow", "EFEITOS EXTRAS", "Mundo" }, { "SomOff", "SOM DE COMBATE", "Som" } }) do
			local off = player:GetAttribute(o[1]) == true
			table.insert(home, button(box, o[1], 14, 62 + (i + 1) * 80, PW - 28, 70, { title = o[2], note = if off then "Desligado" else "Ligado", art = o[3], color = if off then C.Dim else C.Gold }, function()
				actions.toggle(o[1])
			end))
		end
	end

	local PAGES: { [string]: () -> () } = { Inicio = startPage, Personagem = heroPage, Aparencia = lookPage, Loja = shopPage, Ajustes = settingsPage }
	local function draw()
		clear()
		PAGES[page]()
		if os.clock() < enterAt + 0.6 then
			enter(math.max(0, enterAt - os.clock()))
		else
			for _, g in ipairs(groups) do
				g.frame.Position = g.home
			end
		end
	end
	redraw = draw
	open = function(name: string)
		if dead or leaving or name == page or not PAGES[name] then
			return
		end
		page = name
		actions.page(if name == "Aparencia" then tab else name)
		actions.turn(false)
		-- o que está na tela sai e o novo entra por cima
		local old = table.clone(groups)
		table.clear(groups)
		for _, g in ipairs(old) do
			for _, d in ipairs(g.frame:GetDescendants()) do
				if d:IsA("GuiButton") then
					d.Active, d.Interactable = false, false
				end
			end
			tween(g.frame, 0.28, { Position = g.away }, Enum.EasingStyle.Quad, IN)
			task.delay(0.32, function()
				g.frame:Destroy()
			end)
		end
		draw()
		enter(0.14)
	end

	local size = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if not dead and not leaving then
			draw()
		end
	end)
	draw()
	enter(if again or GuiService.ReducedMotionEnabled then 0.1 else 0.9) -- na chegada, primeiro a câmera sai do portal

	local tick = 0
	local still = GuiService.ReducedMotionEnabled
	return {
		step = function(dt: number)
			if dead then
				return
			end
			now += dt
			tick += dt
			if tick >= 1 then
				tick = 0
				if showWorld and not leaving then
					showWorld()
				end
			end
			if showNews and not leaving then
				newsClock += dt
				if newsClock >= LobbyConfig.NewsTime then
					showNews(newsAt % #LobbyConfig.News + 1, 1)
				end
			end
			if still then
				return
			end
			for i, g in ipairs(borders) do -- a energia corre pela borda dos painéis
				g.Rotation = (now * 24 + i * 70) % 360
			end
			for _, s in ipairs(sweeps) do -- brilho que atravessa a logo e o JOGAR
				local t = (now / s.period + s.phase) % 1
				s.g.Offset = Vector2.new(math.clamp(t * 3.2 - 1, -1, 1), 0)
			end
			for _, f in ipairs(floats) do
				local a = now * f.speed
				f.inst.Position = f.home + U2(math.sin(a * 0.8) * f.x, math.sin(a) * f.y)
				f.inst.Rotation = math.sin(a * 0.7 + 1) * f.turn
			end
			for _, d in ipairs(drops) do
				local t = (now * d.speed + d.phase) % 1
				d.inst.Position = U2(d.x + math.sin(t * 5 + d.phase * 9) * 7, d.y - t * d.rise)
				d.inst.BackgroundTransparency = 1 - math.sin(t * math.pi) * 0.85
			end
			if pulse and not overPlay and not leaving then -- o JOGAR respira para chamar o olho
				pulse.Scale += (1 + math.sin(now * 2.6) * 0.018 - pulse.Scale) * (1 - math.exp(-dt * 10))
			end
		end,
		refresh = function()
			if not dead and not leaving then
				draw()
			end
		end,
		open = open,
		page = function()
			return page
		end,
		leave = function()
			leaving = true
			for i, g in ipairs(groups) do
				tween(g.frame, 0.42 + i * 0.05, { Position = g.away }, Enum.EasingStyle.Back, IN)
			end
			tween(shade, 0.5, { BackgroundTransparency = 1 })
		end,
		flash = function(on: boolean, time: number)
			tween(flash, time, { BackgroundTransparency = if on then 0 else 1 }, Enum.EasingStyle.Sine)
		end,
		destroy = function()
			dead = true
			size:Disconnect()
			table.clear(borders)
			screen:Destroy()
			flash:Destroy()
		end,
		first = function()
			return home[1]
		end,
	}
end

return LobbyUi
