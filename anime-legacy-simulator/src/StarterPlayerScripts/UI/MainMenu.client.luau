--!strict
-- MainMenu (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > MainMenu
-- Quem manda na tela inicial: abre a cena 3D (LobbyCena) e a tela (LobbyUi), liga cada botão ao que ele faz e leva o jogador para
-- dentro do jogo. Volta com F2 ou pelo Menu > Início. Enquanto está aberta, o resto da tela some e o boneco não anda. O servidor é
-- avisado para ninguém atacar quem acabou de entrar (só na primeira vez); reabrindo no meio de uma luta, levar dano fecha a tela.
-- Para testar no Studio sem ela: ReplicatedStorage, atributo PularMenu = true.

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Audio = require(Modules:WaitForChild("Audio"))
local CrewConfig = require(Modules:WaitForChild("CrewConfig"))
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local LobbyCena = require(Modules:WaitForChild("LobbyCena"))
local LobbyConfig = require(Modules:WaitForChild("LobbyConfig"))
local LobbyUi = require(Modules:WaitForChild("LobbyUi"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CrewRequest = Remotes:WaitForChild("CrewRequest") :: RemoteEvent
local AparenciaRequest = Remotes:WaitForChild("AparenciaRequest") :: RemoteEvent
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local NAME = "Início"

local gui = Instance.new("ScreenGui")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Name = "MainMenuHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 110
gui.Parent = playerGui

local started = false -- já entrou no jogo alguma vez
local leaving = false -- a entrada no portal está em andamento
local cena: LobbyCena.Cena? = nil
local tela: LobbyUi.Tela? = nil
local links: { RBXScriptConnection } = {}

--------------------------------------------------------------------------------
-- O RESTO DA TELA E O ANDAR DO BONECO
--------------------------------------------------------------------------------
local hidden: { [ScreenGui]: boolean } = {}
local controls: any = nil
local function hide(child: Instance)
	if child:IsA("ScreenGui") and child ~= gui and child.Enabled then
		hidden[child] = true
		child.Enabled = false
	end
end
playerGui.ChildAdded:Connect(function(child)
	if cena then
		hide(child)
	end
end)
local function walk(on: boolean)
	if controls then
		if on then
			controls:Enable()
		else
			controls:Disable()
		end
	end
end
local CORE = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.EmotesMenu }
local coreWas: { [Enum.CoreGuiType]: boolean } = {}
local function core(on: boolean) -- lista de jogadores e chat do Roblox ficariam por cima dos painéis
	for _, kind in ipairs(CORE) do
		pcall(function()
			if on then
				StarterGui:SetCoreGuiEnabled(kind, coreWas[kind] ~= false)
			else
				coreWas[kind] = StarterGui:GetCoreGuiEnabled(kind)
				StarterGui:SetCoreGuiEnabled(kind, false)
			end
		end)
	end
end

--------------------------------------------------------------------------------
-- O QUE CADA BOTÃO FAZ
--------------------------------------------------------------------------------
local function buy(pass: CrewConfig.Pass, say: (text: string) -> ())
	if pass.Id <= 0 then
		say("Este passe ainda não está à venda.")
		return
	end
	say("Falando com o Roblox...")
	local ok, owned = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
	end)
	if ok and owned then
		say("Você já tem este passe.")
	elseif ok then
		say("")
		MarketplaceService:PromptGamePassPurchase(player, pass.Id)
	else
		say("O Roblox não respondeu. Tente de novo.")
	end
end

local function finish()
	RunService:UnbindFromRenderStep("TelaInicial")
	for _, link in ipairs(links) do
		link:Disconnect()
	end
	table.clear(links)
	cena = nil
	HudWindows.Lock = nil
	if tela then
		tela.destroy()
		tela = nil
	end
	for child in pairs(hidden) do
		if child.Parent then
			child.Enabled = true
		end
	end
	table.clear(hidden)
	core(true)
	player:SetAttribute("MenuLocal", false)
	walk(true)
	if not started then
		started = true
		CrewRequest:FireServer("Play")
	end
	leaving = false
end

-- JOGAR: a tela sai voando, o personagem corre para o portal e a câmera desce na ilha
local function play()
	local c, t = cena, tela
	if not c or not t or leaving then
		return
	end
	leaving = true
	local entered = false
	HudWindows.Lock = nil
	HudWindows.close() -- só tira o nome da janela aberta; quem fecha de verdade é o finish
	HudWindows.Lock = NAME -- os atalhos do jogo esperam a chegada
	GuiService.SelectedObject = nil
	t.leave()
	Audio.play("Dash", 0.5, 0.8)
	local plan = LobbyConfig.Leave
	local quick = GuiService.ReducedMotionEnabled
	if not quick then
		task.delay(plan.Jump, Audio.play, "Energia", 0.5, 1)
	end
	task.delay(if quick then 0.1 else plan.Inside - 0.3, function()
		-- quem ainda está carregando espera olhando o redemoinho, nunca uma tela lisa
		local late = os.clock() + 0.5
		while cena == c and not (player.Character and player.Character:FindFirstChild("HumanoidRootPart")) and not entered do
			task.wait()
		end
		if not entered then
			t.flash(true, if quick or os.clock() > late then 0.14 else 0.36)
		end
	end)
	c.leave(function() -- dentro do clarão: por trás dele já é a ilha
		entered = true
		t.flash(false, 0.75)
		Audio.play("Ultimate", 0.25, 1.2)
	end, finish)
end

local function begin()
	hidden = {}
	player:SetAttribute("MenuLocal", true)
	HudWindows.Lock = NAME
	walk(false)
	core(false)
	for _, child in ipairs(playerGui:GetChildren()) do
		hide(child)
	end
	if not started then
		CrewRequest:FireServer("Menu")
	end
	local c = LobbyCena.open(player)
	cena = c
	local t = LobbyUi.create(gui, {
		play = play,
		hero = function(index: number)
			CrewRequest:FireServer("Hero", index)
		end,
		color = function(index: number)
			CrewRequest:FireServer("Cor", index)
		end,
		look = function(id: string, index: number)
			AparenciaRequest:FireServer(id, index)
		end,
		turn = c.turn,
		option = function(key: string, value: string)
			(Remotes:WaitForChild("SetOption") :: RemoteEvent):FireServer(key, value)
		end,
		toggle = function(attribute: string)
			player:SetAttribute(attribute, player:GetAttribute(attribute) ~= true)
		end,
		buy = buy,
		page = c.shot,
	}, started)
	tela = t
	for _, name in ipairs({ "Graphics", "Music", "FxLow", "SomOff", "Hero", "Cor", "Level", "Aparencia" }) do
		table.insert(links, player:GetAttributeChangedSignal(name):Connect(t.refresh)) -- mostra o que o servidor aceitou
	end
	table.insert(links, player:GetAttributeChangedSignal("Hero"):Connect(function()
		c.hero(true)
	end))
	table.insert(links, player:GetAttributeChangedSignal("Cor"):Connect(function()
		c.hero(false)
	end))
	table.insert(links, player:GetAttributeChangedSignal("AparenciaVez"):Connect(function()
		c.hero(false)
	end))
	if started then -- a proteção do servidor é só da primeira vez: apanhou, volta para o jogo
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local life = if hum then hum.Health else 0
		if hum then
			table.insert(links, hum.HealthChanged:Connect(function(new: number)
				if new < life then
					play()
				end
				life = new
			end))
		end
	end
	if UserInputService.GamepadEnabled and not UserInputService.MouseEnabled then
		GuiService.SelectedObject = t.first()
	end
	RunService:BindToRenderStep("TelaInicial", Enum.RenderPriority.Camera.Value + 10, function(dt: number)
		c.step(dt)
		if tela == t then
			t.step(dt)
		end
	end)
end

HudWindows.register(NAME, function(open: boolean)
	if open and not cena then
		begin()
	end
end)
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or input.KeyCode ~= Enum.KeyCode.F2 then
		return
	end
	if cena then
		play()
	else
		HudWindows.toggle(NAME)
	end
end)

if ReplicatedStorage:GetAttribute("PularMenu") == true then
	started = true
else
	HudWindows.toggle(NAME)
end
-- o andar do Roblox: desligado enquanto a tela está aberta
task.spawn(function()
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:WaitForChild("PlayerModule", 15)
	if module then
		controls = (require :: any)(module):GetControls()
		if cena then
			walk(false)
		end
	end
end)
