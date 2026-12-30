--!strict
-- Camera (ModuleScript) — ReplicatedStorage > Vfx > Camera. Só no CLIENTE.
-- Tremor somado por cima da câmera normal, câmera de cena e os efeitos de tela. Tudo volta ao que era no fim.
-- Quem ligou "Reduzir movimento" no aparelho não recebe tremor nem clarão.

local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Curvas = require(script.Parent:WaitForChild("Curvas"))

local Camera = {}

local PASSO = "VfxCamera"
local tremores: { { forca: number, dura: number, t: number, semente: number } } = {}
local cena: ((dt: number) -> (CFrame?, number?))? = nil
local tipoAntes: Enum.CameraType? = nil
local fovAntes = 70
local ligado = false

function Camera.calmo(): boolean
	return GuiService.ReducedMotionEnabled
end

local function passo(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if cena then
		local onde, fov = cena(dt)
		if onde then
			cam.CFrame = onde
		end
		if fov then
			cam.FieldOfView = fov
		end
	end
	local soma = 0
	local x, y, z = 0, 0, 0
	for i = #tremores, 1, -1 do
		local s = tremores[i]
		s.t += dt
		if s.t >= s.dura then
			table.remove(tremores, i)
		else
			local k = s.forca * (1 - s.t / s.dura) ^ 2
			soma += k
			x += k * Curvas.ruido(s.t * 22, s.semente)
			y += k * Curvas.ruido(s.t * 22, s.semente + 1)
			z += k * Curvas.ruido(s.t * 16, s.semente + 2)
		end
	end
	if soma > 0 then -- limite: vários golpes juntos não podem jogar a tela longe
		local corte = math.min(1, 1.6 / soma)
		cam.CFrame *= CFrame.new(x * corte * 0.4, y * corte * 0.4, 0) * CFrame.Angles(math.rad(y * corte), math.rad(x * corte), math.rad(z * corte * 1.2))
	end
	if not cena and #tremores == 0 then
		RunService:UnbindFromRenderStep(PASSO)
		ligado = false
	end
end

local function liga()
	if not ligado then
		ligado = true
		RunService:BindToRenderStep(PASSO, Enum.RenderPriority.Camera.Value + 1, passo) -- depois da câmera do Roblox
	end
end

-- forca 0.3 = golpe leve, 1 = explosão
function Camera.treme(forca: number, dura: number)
	if Camera.calmo() then
		return
	end
	table.insert(tremores, { forca = forca, dura = dura, t = 0, semente = math.random(1, 500) })
	liga()
end

-- Toma a câmera. `quadro(dt)` devolve o lugar e o campo de visão. Devolve a função que devolve a câmera ao jogador.
function Camera.toma(quadro: (dt: number) -> (CFrame?, number?)): () -> ()
	local cam = workspace.CurrentCamera
	if cena or not cam then
		return function() end -- já tem uma cena: a primeira manda
	end
	tipoAntes, fovAntes = cam.CameraType, cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	cena = quadro
	liga()
	local solto = false
	return function()
		if solto then
			return
		end
		solto = true
		cena = nil
		local agora = workspace.CurrentCamera
		if agora then
			agora.CameraType, agora.FieldOfView = tipoAntes or Enum.CameraType.Custom, fovAntes
		end
	end
end

-- Tela: cor, brilho, faixas de cinema e clarão. Devolve o controle e a função de limpeza.
export type Tela = { cor: ColorCorrectionEffect, bloom: BloomEffect, faixas: (x: number) -> (), clarao: (x: number, cor: Color3?) -> () }
function Camera.tela(): (Tela, () -> ())
	local cor = Instance.new("ColorCorrectionEffect")
	cor.Name = "VfxCor"
	cor.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name, bloom.Intensity, bloom.Size, bloom.Threshold = "VfxBloom", 0, 24, 1.1
	bloom.Parent = Lighting
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "VfxTela", true, 50, false
	local function quadro(nome: string, c: Color3): Frame
		local f = Instance.new("Frame")
		f.Name, f.BackgroundColor3, f.BorderSizePixel, f.Size = nome, c, 0, UDim2.fromScale(1, 0)
		f.Parent = gui
		return f
	end
	local branco = quadro("Clarao", Color3.new(1, 1, 1))
	branco.Size, branco.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	local cima, baixo = quadro("Cima", Color3.new(0, 0, 0)), quadro("Baixo", Color3.new(0, 0, 0))
	baixo.AnchorPoint, baixo.Position = Vector2.new(0, 1), UDim2.fromScale(0, 1)
	local jogador = Players.LocalPlayer
	local casa = jogador and jogador:FindFirstChildOfClass("PlayerGui")
	if casa then
		gui.Parent = casa
	end
	return {
		cor = cor, bloom = bloom,
		faixas = function(x: number)
			cima.Size = UDim2.fromScale(1, 0.11 * x)
			baixo.Size = UDim2.fromScale(1, 0.11 * x)
		end,
		clarao = function(x: number, c: Color3?)
			branco.BackgroundTransparency = 1 - math.clamp(x, 0, 1) * (if Camera.calmo() then 0.15 else 0.8) -- nunca 100% branco: evita ofuscar
			if c then
				branco.BackgroundColor3 = c
			end
		end,
	}, function()
		cor:Destroy()
		bloom:Destroy()
		gui:Destroy()
	end
end

function Camera.ligada(): boolean
	return ligado
end

return Camera
