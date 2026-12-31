--!strict
-- QuadrosDominio (ModuleScript) — ReplicatedStorage > Modules > QuadrosDominio
-- OS QUADROS DE IMPACTO DA EXPANSÃO DE DOMÍNIO do Sukuna: as 18 imagens do arquivo do dono do jogo (Frames.rbxm), na ordem e no ritmo dele, em tela cheia. Enquanto elas passam
-- a cúpula se fecha por trás; quando somem, a pessoa já está lá dentro. Quem desligou os clarões, o tremor ou pediu menos movimento vê só a tela escurecer uma vez.
-- Roda só no CLIENTE.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Ajustes = require(script.Parent:WaitForChild("Ajustes"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local AudioConfig = require(script.Parent:WaitForChild("AudioConfig"))

local QuadrosDominio = {}
QuadrosDominio.Images = {
	"79604709526283", "136073971699011", "129250728514754", "100760064517384", "80320397676234", "70545608345560", "104254260527626", "82433986439669", "111677682037994",
	"93031447305391", "71374715831825", "99755825127736", "79362479183431", "87091070420270", "113936717522828", "110210942488395", "111253868966060", "120090624422475",
}
QuadrosDominio.Step = 0.05 -- segundos de cada quadro (o tempo do arquivo)
QuadrosDominio.Fade = 0.15 -- o último some
QuadrosDominio.Lead = 0.3 -- começa este tanto antes de a cúpula abrir
QuadrosDominio.Count = 0 -- quantas vezes já passou nesta tela
function QuadrosDominio.length(): number
	return #QuadrosDominio.Images * QuadrosDominio.Step + QuadrosDominio.Fade
end

local screen: { gui: ScreenGui, back: Frame, labels: { ImageLabel } }? = nil
local function setup()
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "QuadrosDominio", true, false, 90, false
	local back = Instance.new("Frame")
	back.Name, back.Size, back.BackgroundColor3, back.BorderSizePixel = "Fundo", UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0
	back.Parent = gui
	local labels = {}
	for i, id in ipairs(QuadrosDominio.Images) do
		local l = Instance.new("ImageLabel")
		l.Name, l.Image, l.Size, l.BackgroundTransparency = "Quadro" .. i, "rbxassetid://" .. id, UDim2.fromScale(1, 1), 1
		l.ScaleType, l.Visible = Enum.ScaleType.Crop, false
		l.Parent = back
		labels[i] = l
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local made = { gui = gui, back = back, labels = labels }
	screen = made
	return made
end

-- baixa as imagens antes, para não piscar em branco na hora
local loaded = false
function QuadrosDominio.preload()
	if loaded then
		return
	end
	loaded = true
	local s = screen or setup()
	pcall(function()
		ContentProvider:PreloadAsync(s.labels)
	end)
end

function QuadrosDominio.calm(): boolean
	return Ajustes.calm() or Ajustes.flash() < 1 or Players.LocalPlayer:GetAttribute("Shake") == "Zero"
end

local turn = 0
-- espera os quadros passarem. `still` diz se o domínio continua valendo (o golpe pode ser cancelado no meio)
function QuadrosDominio.play(still: () -> boolean)
	local s = screen or setup()
	turn += 1
	local mine = turn
	QuadrosDominio.Count += 1
	Audio.play("SantuarioDominio", 0.9)
	s.back.BackgroundTransparency = 0
	for _, l in ipairs(s.labels) do
		l.Visible, l.ImageTransparency = false, 0
	end
	local last: ImageLabel? = nil
	if QuadrosDominio.calm() then
		s.back.BackgroundTransparency = 1
		s.gui.Enabled = true
		TweenService:Create(s.back, TweenInfo.new(0.35), { BackgroundTransparency = 0 }):Play()
		task.wait(0.75)
	else
		s.gui.Enabled = true
		for _, l in ipairs(s.labels) do
			if turn ~= mine or not still() then
				break
			end
			l.Visible = true
			if last then
				last.Visible = false
			end
			last = l
			task.wait(QuadrosDominio.Step)
		end
	end
	if turn ~= mine then
		return
	end
	local info = TweenInfo.new(QuadrosDominio.Fade)
	TweenService:Create(s.back, info, { BackgroundTransparency = 1 }):Play()
	if last then
		TweenService:Create(last, info, { ImageTransparency = 1 }):Play()
	end
	task.wait(QuadrosDominio.Fade + 0.02)
	if turn == mine then
		s.gui.Enabled = false
		if last then
			last.Visible = false
		end
	end
end

-- A MÚSICA enquanto o domínio está de pé: só para quem está dentro (quem sai deixa de ouvir). `still` diz se ele continua valendo
function QuadrosDominio.song(center: Vector3, radius: number, time: number, still: () -> boolean)
	local function inside(): boolean
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		return root ~= nil and root:IsA("BasePart") and (root.Position - center).Magnitude <= radius + 4
	end
	local stop: (() -> ())? = nil
	local level: ((number) -> ())? = nil
	local born = os.clock()
	while still() and os.clock() - born < time - 0.1 do
		local now = inside()
		if now and not stop then
			stop, level = Audio.song(AudioConfig.Dominio)
		elseif level then
			level(if now then 1 else 0)
		end
		task.wait(0.1)
	end
	if stop then
		stop()
	end
end

return QuadrosDominio
