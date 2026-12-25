--!strict
-- JanelasClient (LocalScript) — StarterPlayer > StarterPlayerScripts > UI > JanelasClient
-- Monta as janelas Festa, Clã, Habilidades (K), Personagem (L), Poderes e Jornada (O) e registra cada uma no HudWindows, que deixa só uma aberta por vez.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local HudWindows = require(Modules:WaitForChild("HudWindows"))
local JornadaConfig = require(Modules:WaitForChild("JornadaConfig"))
local LevelConfig = require(Modules:WaitForChild("LevelConfig"))
local Ui = require(Modules:WaitForChild("FantasyUi"))
local Janelas = Modules:WaitForChild("Janelas")

local gui = Instance.new("ScreenGui")
gui.Name = "JanelasHUD"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 6
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

type Module = { Name: string, Width: number, Height: number, create: (gui: Instance) -> (Frame, () -> ()) }
for _, file in ipairs({ "Festa", "Cla", "Arvore", "Personagem", "Poderes", "Jornada" }) do
	local module: Module = (require :: any)(Janelas:WaitForChild(file))
	local frame, refresh = module.create(gui)
	local close = frame:FindFirstChild("Close")
	if close and close:IsA("TextButton") then
		close.Activated:Connect(HudWindows.close)
	end
	HudWindows.register(module.Name, function(open: boolean)
		if open then
			refresh()
		end
		Ui.show(frame, open, Ui.fit(module.Width, module.Height))
	end)
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	elseif input.KeyCode == LevelConfig.Key then
		HudWindows.toggle("Habilidades")
	elseif input.KeyCode == Enum.KeyCode.L then
		HudWindows.toggle("Personagem")
	elseif input.KeyCode == JornadaConfig.Key then
		HudWindows.toggle("Jornada")
	end
end)
