--!strict
-- Ajustes (ModuleScript) — ReplicatedStorage > Modules > Ajustes
-- As escolhas da janela Ajustes na tela de cada um: volumes, tremor, clarões, câmera dos golpes, partículas, tamanho da interface e mouse.
-- O servidor só guarda (LevelConfig.Options); quem desenha pergunta aqui. Roda só no CLIENTE.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local LevelConfig = require(script.Parent:WaitForChild("LevelConfig"))
local Audio = require(script.Parent:WaitForChild("Audio"))

local Ajustes = {}
export type Row = { Key: string, Name: string, Labels: { [string]: string }?, Mouse: boolean? }
-- linhas da janela, na ordem; as opções vêm de LevelConfig.Options (Labels troca só o texto do botão)
Ajustes.Rows = {
	{ Key = "Graphics", Name = "Gráficos", Labels = { Medio = "Médio" } },
	{ Key = "Particles", Name = "Partículas" },
	{ Key = "Music", Name = "Música" },
	{ Key = "Effects", Name = "Efeitos sonoros" },
	{ Key = "Shake", Name = "Tremor da câmera" },
	{ Key = "Flash", Name = "Clarões na tela" },
	{ Key = "Scenes", Name = "Câmera dos golpes" },
	{ Key = "HudSize", Name = "Tamanho da interface" },
	{ Key = "Mouse", Name = "Sensibilidade do mouse", Mouse = true },
} :: { Row }

local player = Players.LocalPlayer
function Ajustes.get(key: string): string
	local v = player:GetAttribute(key)
	return if type(v) == "string" then v else LevelConfig.Options[key][1]
end

-- menos movimento: pelo ajuste do jogo ou pelo do próprio aparelho. Sem cenas de câmera nem zoom; o golpe continua igual
function Ajustes.calm(): boolean
	return GuiService.ReducedMotionEnabled or Ajustes.get("Scenes") == "Simples"
end
-- força dos clarões que cobrem a tela
function Ajustes.flash(): number
	local v = Ajustes.get("Flash")
	return if v == "Zero" then 0 elseif v == "Fracos" then 0.35 else 1
end
function Ajustes.hud(): number
	local v = Ajustes.get("HudSize")
	return if v == "Pequena" then 0.85 elseif v == "Grande" then 1.15 else 1
end

local VOLUME: { [string]: number } = { Alto = 1, Medio = 0.6, Baixo = 0.3, Mudo = 0 }
local MOUSE: { [string]: number } = { Normal = 1, Baixa = 0.6, Alta = 1.5 }
function Ajustes.start()
	local function sound()
		local v = VOLUME[Ajustes.get("Effects")] or 1
		Audio.Buses.Efeitos.Volume, Audio.Buses.Graves.Volume = v, v
	end
	local function mouse()
		UserInputService.MouseDeltaSensitivity = MOUSE[Ajustes.get("Mouse")] or 1
	end
	player:GetAttributeChangedSignal("Effects"):Connect(sound)
	player:GetAttributeChangedSignal("Mouse"):Connect(mouse)
	sound()
	mouse()
end

return Ajustes
