--!strict
-- Poderes (ModuleScript) — ReplicatedStorage > Modules > Janelas > Poderes
-- Escolha do personagem de luta (janela Personagem, tecla L > Ver golpes): cartões dos lutadores e dos poderes, o boneco vestido como cada um, o jeito de lutar, as habilidades explicadas e as
-- especiais do Despertar. Escolher pede a troca ao servidor (EquipPower), que recusa poder que o jogador não tem ou troca em hora errada.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local Modules = script.Parent.Parent
local Lutas = require(Modules:WaitForChild("Lutas"))
local Espada = require(Modules:WaitForChild("Espada"))
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local HudArte = require(Modules:WaitForChild("HudArte"))
local PowerConfig = require(Modules:WaitForChild("PowerConfig"))
local CargaConfig = require(Modules:WaitForChild("CargaConfig"))
local Retrato = require(script.Parent:WaitForChild("Retrato"))
local Ui = require(Modules:WaitForChild("FantasyUi"))

local Poderes = {}
Poderes.Name, Poderes.Width, Poderes.Height = "Poderes", 980, 500

-- jeito de lutar e uma frase sobre cada um
local STYLE: { [string]: { string } } = {
	AuraIniciante = { "Punhos  ·  equilíbrio", "O começo de tudo: golpes simples, um avanço e um escudo." },
	ChamaAzul = { "Punhos  ·  área", "Chamas azuis que queimam em volta e asas para voar." },
	RelampagoRoxo = { "Punhos  ·  velocidade", "Teleporta, chama raios e devolve o golpe de quem bater." },
	InstintoSuperior = { "Punhos  ·  esquiva", "Luta sem esforço: desliza, espera e responde." },
	EnergiaDestruidora = { "Punhos  ·  força", "Tudo é explosão. Lento para soltar, difícil de aguentar." },
	VazioCeleste = { "Distância  ·  cosmos", "Estrelas que caem, dobras no espaço e um feixe final." },
	InfinitoCeleste = { "Distância  ·  espaço", "Puxa, empurra e junta os dois num golpe só." },
	CeifaLunar = { "Cortes  ·  domínio", "Cortes invisíveis, uma flecha de fogo e um santuário." },
	GuerraIndigo = { "Gigante  ·  arsenal", "Fogo, meteoros e um guerreiro colossal em volta do corpo." },
	RegenteCrepusculo = { "Invocação  ·  comando", "Ergue uma legião e luta junto com ela." },
	ImperadorChamas = { "Punhos e chutes  ·  fogo", "Curta distância: queima, arremessa e fecha com uma coluna de fogo." },
	ZeroAbsoluto = { "Controle  ·  gelo", "Prende o inimigo no gelo e quebra o chão embaixo dele." },
	SenhorTrovao = { "Velocidade  ·  raio", "Raios que saltam de um inimigo para outro." },
	BestaInterior = { "Garras  ·  fúria", "Pula em cima, rasga e ruge." },
	LaminaVentania = { "Espada  ·  corte", "Uma lâmina e o vento: combate e golpes próprios de espadachim." },
	CoracaoSombrio = { "Punhos  ·  energia sombria", "Golpes curtos e pesados, com faíscas negras e vermelhas." },
}

type Line = { slot: string, name: string, icon: string, text: string, facts: string }
-- as habilidades de um poder, na ordem das teclas
function Poderes.skills(power: GameConfig.Power, awake: boolean): { Line }
	local list: { Line } = {}
	if power.SemGolpes then
		return list
	end
	for _, slot in ipairs(PowerConfig.Order) do
		local a = PowerConfig.slot(power.Id, slot, awake)
		if a then
			local text, facts = PowerConfig.describe(a)
			table.insert(list, { slot = slot, name = a.Name, icon = HudArte.skill(a.Id, power.Id), text = text, facts = facts })
		elseif slot == "Z" then
			table.insert(list, { slot = slot, name = power.SkillName, icon = HudArte.skill("Skill", power.Id), text = "Golpe em área, em volta de quem usa.",
				facts = string.format("Dano %gx  ·  Recarga %g s  ·  Alcance %d", power.SkillDamageMultiplier, power.SkillCooldown, power.SkillRadius) })
		elseif slot == "V" then
			table.insert(list, { slot = slot, name = power.UltimateName, icon = HudArte.skill("Ultimate", power.Id), text = "O golpe final deste poder.", facts = string.format("Recarga %g s", power.UltimateCooldown) })
		end
	end
	for i, tech in ipairs(power.Techniques or {}) do
		table.insert(list, { slot = tech.Key.Name, name = tech.Name, icon = HudArte.skill(tech.Id, power.Id), text = "Arte própria deste poder.", facts = string.format("Recarga %g s", tech.Cooldown) })
		if #list >= 8 or i >= 8 then
			break
		end
	end
	local ids = { Z = "Skill", V = "Ultimate" }
	for _, line in ipairs(list) do -- avisa quais golpes crescem ao segurar
		local a = PowerConfig.slot(power.Id, line.slot, awake)
		local id = if a then a.Id else ids[line.slot]
		for _, tech in ipairs(power.Techniques or {}) do
			if not a and tech.Name == line.name then
				id = tech.Id
			end
		end
		if CargaConfig.allows(power.Id, id, awake) then
			line.facts ..= "  ·  Segure: até 2x maior"
		end
	end
	return list
end

function Poderes.create(gui: Instance): (Frame, () -> ())
	local C = Ui.C
	local player = Players.LocalPlayer
	local EquipPower = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("EquipPower") :: RemoteEvent
	local tall = Poderes.Height - 40
	local frame = Ui.window(gui, "PoderesFrame", "Poderes", Poderes.Width, Poderes.Height, C.orange)
	local chosen: GameConfig.Power = GameConfig.Powers[1]
	local special = false
	local paint: () -> ()

	local function scroller(parent: Instance, position: UDim2, size: UDim2): ScrollingFrame
		local list = Instance.new("ScrollingFrame")
		list.Name = "List"
		list.Position, list.Size = position, size
		list.BackgroundTransparency, list.BorderSizePixel = 1, 0
		list.ScrollBarThickness, list.ScrollBarImageColor3 = 4, C.muted
		list.CanvasSize, list.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
		list.Parent = parent
		local layout = Instance.new("UIListLayout")
		layout.Padding, layout.SortOrder = UDim.new(0, 6), Enum.SortOrder.LayoutOrder
		layout.Parent = list
		return list
	end
	local function owns(id: string): boolean
		return table.find(string.split(tostring(player:GetAttribute("OwnedPowers") or ""), ","), id) ~= nil
	end

	-- cartões: os lutadores (livres) e os poderes do gacha, em duas abas
	local left = Ui.card(frame, "Lista", UDim2.fromOffset(20, 20), UDim2.fromOffset(330, tall))
	local tabs: { [string]: TextButton } = {
		Lutadores = Ui.make(left, "TabLutadores", "Lutadores", C.orange, UDim2.fromOffset(10, 10), UDim2.fromOffset(150, 34), 16),
		Poderes = Ui.make(left, "TabPoderes", "Poderes", C.gray, UDim2.fromOffset(170, 10), UDim2.fromOffset(150, 34), 16),
	}
	local names = scroller(left, UDim2.fromOffset(10, 52), UDim2.new(1, -14, 1, -60))
	local column = names:FindFirstChildOfClass("UIListLayout")
	if column then
		column:Destroy()
	end
	local grid = Instance.new("UIGridLayout")
	grid.CellSize, grid.CellPadding = UDim2.fromOffset(148, 126), UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = names
	local pad = Instance.new("UIPadding") -- a borda do escolhido não é cortada
	pad.PaddingTop, pad.PaddingLeft, pad.PaddingBottom = UDim.new(0, 3), UDim.new(0, 3), UDim.new(0, 3)
	pad.Parent = names
	local tab = "Lutadores"
	local rows: { [string]: { button: TextButton, state: TextLabel, line: UIStroke, mark: TextLabel } } = {}
	for i, power in ipairs(GameConfig.Powers) do
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.AutoButtonColor = power.Id, "", false
		b.BackgroundColor3, b.BackgroundTransparency, b.BorderSizePixel = C.deep, 0.2, 0
		b.LayoutOrder = if PowerConfig.Expansao[power.Id] then i-1000 elseif power.Free then i else -i
		Ui.corner(b, 10)
		local line = Instance.new("UIStroke")
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		line.Color, line.Thickness, line.Enabled = power.AuraColor:Lerp(Color3.new(1, 1, 1), 0.2), 3, false
		line.Parent = b
		local glow = Instance.new("Frame") -- a cor do lutador sobe do chão do cartão
		glow.Name, glow.BorderSizePixel, glow.BackgroundColor3 = "Glow", 0, power.AuraColor
		glow.Size = UDim2.fromScale(1, 1)
		local shade = Instance.new("UIGradient")
		shade.Rotation, shade.Transparency = 90, NumberSequence.new(1, 0.45)
		shade.Parent = glow
		Ui.corner(glow, 10)
		glow.Parent = b
		Ui.medal(b, "Icon", HudArte.power(power.Id), 54, power.AuraColor).Position = UDim2.fromOffset(47, 7)
		local label = Ui.label(b, "PowerName", power.Name, UDim2.fromOffset(6, 64), UDim2.new(1, -12, 0, 20), 15, Enum.TextXAlignment.Center)
		label.TextTruncate = Enum.TextTruncate.AtEnd
		local kind = Ui.label(b, "Style", if PowerConfig.Expansao[power.Id] then PowerConfig.Expansao[power.Id].Despertar else (power.Style or STYLE[power.Id] or { "" })[1], UDim2.fromOffset(6, 84), UDim2.new(1, -12, 0, 16), 12, Enum.TextXAlignment.Center)
		kind.TextTruncate = Enum.TextTruncate.AtEnd
		local state = Ui.label(b, "State", "", UDim2.fromOffset(6, 102), UDim2.new(1, -12, 0, 16), 12, Enum.TextXAlignment.Center)
		local mark = Ui.label(b, "Mark", "✓", UDim2.fromOffset(120, 4), UDim2.fromOffset(22, 22), 18, Enum.TextXAlignment.Center)
		mark.TextColor3, mark.Visible = C.green, false
		local grow = Instance.new("UIScale")
		grow.Parent = b
		local function hover(on: boolean)
			if GuiService.ReducedMotionEnabled then
				return
			end
			TweenService:Create(grow, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = if on then 1.035 else 1 }):Play()
		end
		b.MouseEnter:Connect(function()
			hover(true)
		end)
		b.MouseLeave:Connect(function()
			hover(false)
		end)
		b.Parent = names
		b.Activated:Connect(function()
			chosen, special = power, false
			paint()
		end)
		rows[power.Id] = { button = b, state = state, line = line, mark = mark }
	end
	for name, button in pairs(tabs) do
		button.Activated:Connect(function()
			if tab ~= name then
				tab = name
				names.CanvasPosition = Vector2.zero
				paint()
			end
		end)
	end

	-- boneco
	local stage = Ui.card(frame, "Stage", UDim2.fromOffset(360, 20), UDim2.fromOffset(232, tall))
	local view = Retrato.view(stage, UDim2.fromOffset(6, 6), UDim2.new(1, -12, 0, 236), C.deep)
	Ui.corner(view, 8)
	local tint = Instance.new("UIGradient") -- a cor do poder sobe do chão
	tint.Rotation = 90
	tint.Parent = view
	local title = Ui.label(stage, "Title", "", UDim2.fromOffset(10, 246), UDim2.new(1, -20, 0, 26), 21, Enum.TextXAlignment.Center)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	local style = Ui.label(stage, "Style", "", UDim2.fromOffset(10, 272), UDim2.new(1, -20, 0, 18), 14, Enum.TextXAlignment.Center)
	local about = Ui.label(stage, "About", "", UDim2.fromOffset(12, 294), UDim2.new(1, -24, 0, 62), 14, Enum.TextXAlignment.Center)
	about.TextWrapped, about.TextColor3, about.TextYAlignment = true, C.muted, Enum.TextYAlignment.Top
	local bonus = Ui.label(stage, "Bonus", "", UDim2.new(0, 10, 1, -86), UDim2.new(1, -20, 0, 18), 14, Enum.TextXAlignment.Center)
	bonus.TextColor3 = C.gold
	local choose = Ui.make(stage, "Choose", "Escolher", C.green, UDim2.new(0, 14, 1, -58), UDim2.new(1, -28, 0, 44), 20)

	-- habilidades
	local right = Ui.card(frame, "Skills", UDim2.fromOffset(602, 20), UDim2.fromOffset(358, tall))
	local normal = Ui.make(right, "Normal", "Habilidades", C.accent, UDim2.fromOffset(12, 10), UDim2.fromOffset(162, 34), 16)
	local awake = Ui.make(right, "Awake", "No Despertar", C.gray, UDim2.fromOffset(184, 10), UDim2.fromOffset(162, 34), 16)
	local list = scroller(right, UDim2.fromOffset(10, 54), UDim2.new(1, -16, 1, -62))
	local note = Ui.label(right, "Note", "", UDim2.fromOffset(14, 54), UDim2.new(1, -28, 0, 60), 15)
	note.TextWrapped, note.TextColor3, note.TextYAlignment = true, C.muted, Enum.TextYAlignment.Top
	local cards: { any } = {}
	for i = 1, 8 do
		local card = Ui.card(list, "Skill" .. i, UDim2.new(), UDim2.new(1, -8, 0, 82))
		card.LayoutOrder = i
		local key = Ui.label(card, "Key", "", UDim2.fromOffset(8, 56), UDim2.fromOffset(44, 18), 14, Enum.TextXAlignment.Center)
		key.TextColor3 = C.gold
		local name = Ui.label(card, "SkillName", "", UDim2.fromOffset(60, 6), UDim2.new(1, -66, 0, 20), 16)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local text = Ui.label(card, "Text", "", UDim2.fromOffset(60, 27), UDim2.new(1, -68, 0, 34), 13)
		text.TextWrapped, text.TextColor3, text.TextYAlignment = true, C.muted, Enum.TextYAlignment.Top
		local facts = Ui.label(card, "Facts", "", UDim2.fromOffset(60, 61), UDim2.new(1, -66, 0, 16), 12)
		facts.TextTruncate = Enum.TextTruncate.AtEnd
		cards[i] = { card = card, key = key, name = name, text = text, facts = facts }
	end

	local shown = "" -- os ícones só são refeitos quando a lista muda
	local spin = 0
	-- o boneco dá uma volta quando a escolha muda
	local function turn()
		spin += 1
		local mine = spin
		local eye = view.CurrentCamera
		if not eye then
			return
		end
		task.spawn(function()
			local started, time = os.clock(), if GuiService.ReducedMotionEnabled then 0 else 0.7
			while mine == spin and frame.Visible do
				local u = if time > 0 then math.min(1, (os.clock() - started) / time) else 1
				local yaw = (1 - u) ^ 3 * math.pi * 1.6
				eye.CFrame = CFrame.Angles(0, yaw, 0) * CFrame.lookAt(Vector3.new(2.6, 0.9, -11.6), Vector3.new(0, -0.1, 0))
				if u >= 1 then
					break
				end
				task.wait()
			end
		end)
	end
	local dressed = ""
	local function dress(force: boolean?)
		if dressed == chosen.Id and not force then
			return
		end
		dressed = chosen.Id
		pcall(function()
			local copy = Retrato.fill(view)
			local sword = copy and copy:FindFirstChild("Katana")
			if sword then
				sword:Destroy() -- a do poder em uso; a prévia mostra a do poder escolhido
			end
			if copy then -- a roupa do lutador escolhido, ou nenhuma
				Lutas.dress(copy, chosen.Id, true)
			end
			if copy and chosen.Weapon == "Espada" then
				Espada.build(copy, GameConfig.cores(chosen, false))
			end
		end)
		turn()
	end

	function paint()
		local equipped = player:GetAttribute("EquippedPower")
		for id, row in pairs(rows) do
			local power = GameConfig.getPower(id) :: GameConfig.Power
			local has = owns(id)
			row.line.Enabled, row.mark.Visible = id == chosen.Id, id == equipped
			row.button.Visible = (power.Free == true) == (tab == "Lutadores")
			row.button.BackgroundColor3 = if chosen.Id==id then C.deep:Lerp(power.AuraColor,.28) else C.deep
			row.button.BackgroundTransparency = if has then 0.15 else 0.55
			row.state.Text = if id == equipped then "Em uso" elseif PowerConfig.Expansao[id] then "NOVO  ·  Livre" elseif power.Free then "Livre" elseif has then power.Rarity else string.format("Gacha  ·  %g%%", power.Chance)
			row.state.TextColor3 = if id == equipped then C.green elseif has then C.gold else C.muted
		end
		for name, button in pairs(tabs) do
			button.BackgroundColor3 = if name == tab then C.orange else C.gray
		end
		local words = chosen.Style or STYLE[chosen.Id] or { "", "" }
		title.Text, title.TextColor3 = chosen.Name, chosen.AuraColor:Lerp(Color3.new(1, 1, 1), 0.35)
		style.Text, about.Text = words[1], words[2]
		bonus.Text = if chosen.Free then "Livre para todos" else string.format("%s  ·  Ki x%g", chosen.Rarity, chosen.KiMultiplier)
		tint.Color = ColorSequence.new(Color3.new(1, 1, 1), chosen.AuraColor:Lerp(Color3.new(1, 1, 1), 0.25))
		local has = owns(chosen.Id)
		choose.Text = if chosen.Id == equipped then "Em uso" elseif has then "Escolher" else "Ainda não é seu"
		choose.BackgroundColor3 = if chosen.Id == equipped or not has then C.gray else C.green
		normal.BackgroundColor3, awake.BackgroundColor3 = if special then C.gray else C.accent, if special then C.orange else C.gray
		local own = PowerConfig.AwakeKits[chosen.Id] ~= nil
		local soon = chosen.SemGolpes == true -- lutador que ainda não tem habilidades
		normal.Visible, awake.Visible = not soon, not soon
		local empty = soon or (special and not own)
		note.Visible, list.Visible = empty, not empty
		note.Text = if soon then "As habilidades deste lutador ainda vão chegar. Por enquanto ele luta com os golpes comuns." else "No Despertar, este poder mantém as próprias artes, com o dobro do dano e metade da recarga no golpe final."
		local now = chosen.Id .. tostring(special)
		if not empty and now ~= shown then
			shown = now
			local skills = Poderes.skills(chosen, special)
			for i, c in ipairs(cards) do
				local s = skills[i]
				c.card.Visible = s ~= nil
				local old = c.card:FindFirstChild("Icon")
				if old then
					old:Destroy()
				end
				if s then
					Ui.medal(c.card, "Icon", s.icon, 40, chosen.AuraColor).Position = UDim2.fromOffset(10, 10)
					c.key.Text, c.name.Text, c.text.Text, c.facts.Text = s.slot, s.name, s.text, s.facts
				end
			end
			list.CanvasPosition = Vector2.zero
		end
		if frame.Visible then
			dress()
		end
	end
	normal.Activated:Connect(function()
		special = false
		paint()
	end)
	awake.Activated:Connect(function()
		special = true
		paint()
	end)
	choose.Activated:Connect(function()
		if owns(chosen.Id) and player:GetAttribute("EquippedPower") ~= chosen.Id then
			EquipPower:FireServer(chosen.Id)
		end
	end)
	player:GetAttributeChangedSignal("EquippedPower"):Connect(function()
		if frame.Visible then
			paint()
			if player:GetAttribute("EquippedPower") == chosen.Id then
				turn()
			end
		end
	end)
	player:GetAttributeChangedSignal("OwnedPowers"):Connect(function()
		if frame.Visible then
			paint()
		end
	end)
	return frame, function()
		chosen = GameConfig.getPower(player:GetAttribute("EquippedPower") :: any) or GameConfig.Powers[1]
		special, tab = false, if chosen.Free or chosen.Id == GameConfig.DefaultPowerId then "Lutadores" else "Poderes"
		paint()
		task.defer(dress, true)
	end
end

return Poderes
