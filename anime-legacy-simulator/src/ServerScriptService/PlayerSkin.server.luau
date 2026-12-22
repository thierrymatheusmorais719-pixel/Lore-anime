--!strict
-- PlayerSkin (Script, OPCIONAL) — ServerScriptService > PlayerSkin
-- Todos jogam com a skin "Heroi" se ela estiver em ServerStorage > PlayerSkins > Heroi (importada de modelos/Heroi.glb).
-- Sem essa pasta, cada um joga com o próprio avatar e este script não faz nada.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local EnemyRig = require(script.Parent:WaitForChild("EnemyRig"))

local folder = ServerStorage:FindFirstChild("PlayerSkins")
local template = folder and folder:FindFirstChild("Heroi")
if template and not StarterPlayer:FindFirstChild("StarterCharacter") then
	local character = EnemyRig.assemble(template, 1)
	if character then
		character.Name = "StarterCharacter"
		character.Parent = StarterPlayer
		-- quem entrou antes da skin ficar pronta renasce já com ela
		for _, player in ipairs(Players:GetPlayers()) do
			if player.Character then
				task.spawn(function()
					player:LoadCharacter()
				end)
			end
		end
	end
end
