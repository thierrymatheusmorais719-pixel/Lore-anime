--!strict
-- MainMenu (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > MainMenu
-- Tela inicial: JOGAR, Personagem (Tripulação), Configurações e Loja, com a Vila passando atrás. Volta com F2 ou pelo Menu > Início.
-- Enquanto ela está aberta o resto da tela some e o boneco não anda. O servidor é avisado para ninguém atacar quem acabou de entrar.
-- Para testar no Studio sem ela: ReplicatedStorage, atributo PularMenu = true.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local CrewConfig = require(Modules:WaitForChild("CrewConfig"))
local Graphics = require(Modules:WaitForChild("Graphics"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CrewRequest = Remotes:WaitForChild("CrewRequest") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local rgb = Color3.fromRGB
local INK, NAVY, GOLD, WHITE, MINT = rgb(11, 23, 36), rgb(22, 43, 60), rgb(255, 202, 119), rgb(247, 242, 219), rgb(116, 235, 213)

local gui = Instance.new("ScreenGui")
gui.Name = "MainMenuHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 110
gui.Parent = playerGui
local overlay = Instance.new("Frame")
overlay.Name = "TelaInicial"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3, overlay.BorderSizePixel = INK, 0
overlay.Active = true
overlay.Visible = false
overlay.Parent = gui
local fade = Instance.new("UIGradient")
fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, 0.08), NumberSequenceKeypoint.new(0.76, 0.91), NumberSequenceKeypoint.new(1, 0.97) })
fade.Parent = overlay
local panel = Instance.new("Frame")
panel.Name = "Painel"
panel.AnchorPoint = Vector2.new(0, 0.5)
panel.Position, panel.Size = UDim2.fromScale(0.071, 0.51), UDim2.fromOffset(484, 540)
panel.BackgroundTransparency = 1
panel.Parent = overlay
local scale = Instance.new("UIScale")
scale.Parent = panel
local function resize()
	local size = gui.AbsoluteSize
	scale.Scale = math.clamp(math.min(size.Y / 643, size.X / 590), 0.35, 1.25)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()

--------------------------------------------------------------------------------
-- PEÇAS
--------------------------------------------------------------------------------
local function label(x: number, y: number, w: number, h: number, text: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position, t.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	t.Text, t.TextSize, t.TextColor3 = text, size, color
	t.Font = font or Enum.Font.GothamMedium
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Parent = panel
	return t
end
local function action(name: string, x: number, y: number, w: number, h: number, text: string, primary: boolean, run: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position, b.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	b.Text, b.TextSize, b.Font = text, if h > 43 then 17 else 14, Enum.Font.GothamBold
	b.TextColor3 = if primary then INK else WHITE
	b.BackgroundColor3, b.BackgroundTransparency = if primary then GOLD else NAVY, if primary then 0 else 0.09
	b.AutoButtonColor = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = b
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color, edge.Transparency = if primary then GOLD else rgb(96, 139, 157), 0.48
	edge.Parent = b
	b.Activated:Connect(run)
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = if primary then WHITE else rgb(35, 75, 92)
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = if primary then GOLD else NAVY
	end)
	b.Parent = panel
	return b
end
local function page(section: string, title: string?)
	for _, child in ipairs(panel:GetChildren()) do
		if child ~= scale then
			child:Destroy()
		end
	end
	local bar = Instance.new("Frame")
	bar.Position, bar.Size = UDim2.fromOffset(0, 4), UDim2.fromOffset(40, 3)
	bar.BackgroundColor3, bar.BorderSizePixel = MINT, 0
	bar.Parent = panel
	label(55, -7, 400, 24, "NOVE MARÉS     /     " .. section, 14, MINT, Enum.Font.GothamBold)
	if title then
		label(0, 34, 472, 75, title, 48, WHITE, Enum.Font.GothamBlack)
	end
end

--------------------------------------------------------------------------------
-- PÁGINAS
--------------------------------------------------------------------------------
local started = false -- já apertou JOGAR alguma vez
local home: () -> ()
local function back()
	action("Voltar", 0, 469, 175, 44, "‹    Voltar", false, home)
end
local function number(name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 1
end

local function crewPage(hero: number, color: number)
	page("TRIPULAÇÃO", "Personagem")
	for i, item in ipairs(CrewConfig.Heroes) do
		local b = action("Hero" .. i, 0, 133 + (i - 1) * 64, 411, 53, item.Name .. "    /    " .. item.Style, i == hero, function()
			CrewRequest:FireServer("Hero", i)
			crewPage(i, color)
		end)
		local mark = Instance.new("Frame")
		mark.Position, mark.Size = UDim2.fromOffset(10, 10), UDim2.fromOffset(5, 33)
		mark.BackgroundColor3, mark.BorderSizePixel = item.Color, 0
		mark.Parent = b
	end
	label(0, 334, 410, 26, "COR DA FAIXA", 13, MINT)
	for i, tone in ipairs(CrewConfig.Colors) do
		local b = action("Cor" .. i, (i - 1) * 75, 371, 61, 41, if color == i then "◆" else "", false, function()
			CrewRequest:FireServer("Cor", i)
			crewPage(hero, i)
		end)
		b.BackgroundColor3 = tone
	end
	local moves = CrewConfig.Heroes[hero].Moves
	label(0, 425, 445, 24, string.format("J   %s       U   %s", moves.Arte.Name, moves.Final.Name), 16, WHITE)
	back()
end

local function settingsPage()
	page("PREFERÊNCIAS", "Configurações")
	local level = player:GetAttribute("Graphics") or "Auto"
	local index = 1
	for i, option in ipairs(Graphics.Options) do
		if option.Id == level then
			index = i
		end
	end
	action("Graficos", 0, 132, 408, 58, "Gráficos      " .. Graphics.Options[index].Name, false, function()
		(Remotes:WaitForChild("SetOption") :: RemoteEvent):FireServer("Graphics", Graphics.Options[index % #Graphics.Options + 1].Id)
	end)
	for i, option in ipairs({ { "Efeitos extras", "FxLow" }, { "Som de combate", "SomOff" } }) do
		local off = player:GetAttribute(option[2]) == true
		action(option[2], 0, 132 + i * 76, 408, 58, option[1] .. "      " .. (if off then "DESLIGADO" else "LIGADO"), false, function()
			player:SetAttribute(option[2], not off)
			settingsPage()
		end)
	end
	back()
end

local function shopPage()
	page("LOJA", "Passes")
	local status = label(0, 372, 440, 40, "", 15, GOLD)
	for i, pass in ipairs(CrewConfig.Passes) do
		local b = action(pass.Key, 0, 142 + (i - 1) * 81, 412, 61, pass.Name .. (if pass.Id > 0 then "    •   Ver no Roblox" else "    •   Indisponível"), false, function()
			if pass.Id <= 0 then
				status.Text = "Este passe ainda não está à venda."
				return
			end
			local ok, owned = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if ok and owned then
				status.Text = "Você já tem este passe."
			elseif ok then
				MarketplaceService:PromptGamePassPurchase(player, pass.Id)
			else
				status.Text = "O Roblox não respondeu. Tente de novo."
			end
		end)
		if pass.Id <= 0 then
			b.TextColor3 = rgb(159, 176, 193)
		end
	end
	label(0, 326, 406, 46, "Só enfeites: nenhum passe dá força.", 15, MINT)
	back()
end

home = function()
	page("TEMPORADA  01")
	label(-4, 36, 492, 83, "ANIME LEGACY", 56, WHITE, Enum.Font.GothamBlack)
	label(0, 124, 428, 32, "A  L E N D A   D A S   M A R É S", 17, GOLD, Enum.Font.GothamBold)
	action("Jogar", 0, 204, 370, 66, if started then "VOLTAR AO JOGO" else "JOGAR     ›", true, HudWindows.close)
	action("Personagem", 0, 285, 370, 53, "Personagem", false, function()
		crewPage(number("Hero"), number("Cor"))
	end)
	action("Configuracoes", 0, 349, 370, 53, "Configurações", false, settingsPage)
	action("Loja", 0, 413, 370, 53, "Loja  •  Passes", false, shopPage)
	label(1, 493, 445, 30, "PERSONAGEM    /    " .. CrewConfig.hero(number("Hero")).Name, 13, MINT, Enum.Font.GothamBold)
end
player:GetAttributeChangedSignal("Graphics"):Connect(function()
	if overlay.Visible and panel:FindFirstChild("Graficos") then
		settingsPage()
	end
end)

--------------------------------------------------------------------------------
-- ABRIR E FECHAR
--------------------------------------------------------------------------------
local hidden: { [ScreenGui]: boolean } = {}
local controls: any = nil
local function hide(child: Instance)
	if child:IsA("ScreenGui") and child ~= gui and child.Enabled then
		hidden[child] = true
		child.Enabled = false
	end
end
local function panorama()
	local camera = workspace.CurrentCamera
	if camera then
		local t = os.clock() * 0.09
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(Vector3.new(-33 + math.sin(t) * 7, 39 + 2 * math.sin(t), 60), Vector3.new(-104, 14, -24))
	end
end
local function walk(on: boolean)
	if controls then
		if on then
			controls:Enable()
		else
			controls:Disable()
		end
	end
end
playerGui.ChildAdded:Connect(function(child)
	if overlay.Visible then
		hide(child)
	end
end)

HudWindows.register("Início", function(open: boolean)
	overlay.Visible = open
	player:SetAttribute("MenuLocal", open)
	walk(not open)
	if open then
		home()
		for _, child in ipairs(playerGui:GetChildren()) do
			hide(child)
		end
		if not started then
			CrewRequest:FireServer("Menu")
			RunService:BindToRenderStep("Panorama", Enum.RenderPriority.Camera.Value + 10, panorama)
		end
		return
	end
	if not started then
		started = true
		RunService:UnbindFromRenderStep("Panorama")
		CrewRequest:FireServer("Play")
		local camera, char = workspace.CurrentCamera, player.Character
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			camera.CameraSubject = char and char:FindFirstChildOfClass("Humanoid") or camera.CameraSubject
		end
	end
	for child in pairs(hidden) do
		if child.Parent then
			child.Enabled = true
		end
	end
	table.clear(hidden)
end)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.KeyCode == Enum.KeyCode.F2 then
		HudWindows.toggle("Início")
	end
end)

if ReplicatedStorage:GetAttribute("PularMenu") == true then
	started = true
else
	HudWindows.toggle("Início")
end
-- o andar do Roblox: desligado enquanto a tela está aberta
task.spawn(function()
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:WaitForChild("PlayerModule", 15)
	if module then
		controls = (require :: any)(module):GetControls()
		if overlay.Visible then
			walk(false)
		end
	end
end)
