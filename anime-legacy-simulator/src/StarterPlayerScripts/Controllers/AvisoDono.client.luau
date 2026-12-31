--!strict
-- AvisoDono (LocalScript) — StarterPlayerScripts > Controllers > AvisoDono
-- Só para o DONO do jogo: publicar um jogo novo deixa duas configurações da experiência desligadas, e sem elas somem efeitos, ícones, animais e as
-- animações. Este aviso diz qual falta e onde ligar. Os outros jogadores nunca veem.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
if game.CreatorType ~= Enum.CreatorType.User or game.CreatorId ~= player.UserId then
	return
end
local function tell(title: string, text: string)
	warn("[AvisoDono] " .. title .. ": " .. text)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = title, Text = text, Duration = 25 })
	end)
end

task.wait(6) -- a tela de entrada já passou
local ok, mesh = pcall(function()
	return AssetService:CreateEditableMesh()
end)
if ok and mesh then
	mesh:Destroy()
else
	tell("Malhas desligadas", "Studio: Configurações da experiência > Segurança > ligue Allow Mesh / Image APIs e salve.")
end
local char = player.Character or player.CharacterAdded:Wait()
local human = char:WaitForChild("Humanoid", 10)
if human and human:IsA("Humanoid") and human.RigType ~= Enum.HumanoidRigType.R6 then
	tell("Avatar em R15", "Studio: Configurações da experiência > Avatar > escolha R6 e salve.")
end
