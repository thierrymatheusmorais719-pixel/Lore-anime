--!strict
-- Medidor (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > Medidor
-- Tecla F8: mostra ou esconde quantos quadros por segundo o jogo faz e o que está pesando (vídeo, física, scripts). Escondido, não custa nada.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Modules = game:GetService("ReplicatedStorage"):WaitForChild("Modules")
local Graphics = require(Modules:WaitForChild("Graphics"))
local Ui = require(Modules:WaitForChild("FantasyUi"))

local EVERY = 0.5
local gui: ScreenGui? = nil
local link: RBXScriptConnection? = nil

local function read(name: string): number
	local ok, value = pcall(function()
		return (StatsService :: any)[name]
	end)
	return if ok and type(value) == "number" then value else 0
end
local function ms(name: string): string -- o Roblox dá alguns tempos em segundos e outros em milésimos
	local v = read(name)
	return string.format("%.1f", if v < 0.5 then v * 1000 else v)
end
local function thousands(name: string): string
	return string.format("%.0f mil", read(name) / 1000)
end

local function open()
	local screen = Instance.new("ScreenGui")
	screen.Name = "MedidorHUD"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 50
	local box = Instance.new("Frame")
	box.AnchorPoint, box.Position, box.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 64), UDim2.fromOffset(330, 150)
	box.BackgroundColor3, box.BackgroundTransparency, box.BorderSizePixel = Ui.C.panel, 0.2, 0
	Ui.corner(box, 8)
	box.Parent = screen
	local label = Ui.label(box, "Numeros", "Medindo...", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 1, -16), 16, Enum.TextXAlignment.Left)
	label.TextScaled, label.TextSize, label.TextWrapped, label.TextYAlignment = false, 16, true, Enum.TextYAlignment.Top
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
	local frames, since, worst = 0, os.clock(), 0
	link = RunService.RenderStepped:Connect(function(dt: number)
		frames += 1
		worst = math.max(worst, dt)
		local passed = os.clock() - since
		if passed < EVERY then
			return
		end
		label.Text = string.format("FPS %.0f   (pior quadro %.0f ms)\nVídeo: processador %s ms, placa %s ms\nFísica %s ms   Tarefas %s ms\nTriângulos %s, desenhos %.0f\nSombras %s, desenhos %.0f\nPeças %s   Gráficos: %s",
			frames / passed, worst * 1000, ms("RenderCPUFrameTime"), ms("RenderGPUFrameTime"), ms("PhysicsStepTime"), ms("HeartbeatTime"),
			thousands("SceneTriangleCount"), read("SceneDrawcallCount"), thousands("ShadowsTriangleCount"), read("ShadowsDrawcallCount"),
			thousands("InstanceCount"), Graphics.name())
		frames, since, worst = 0, os.clock(), 0
	end)
end

UserInputService.InputBegan:Connect(function(input: InputObject)
	if input.KeyCode ~= Enum.KeyCode.F8 then
		return
	end
	if gui then
		if link then
			link:Disconnect()
		end
		gui:Destroy()
		gui, link = nil, nil
	else
		open()
	end
end)
