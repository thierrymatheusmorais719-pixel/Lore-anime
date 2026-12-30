--!strict
-- Graphics (ModuleScript) — ReplicatedStorage > Modules > Graphics
-- Qualidade dos gráficos DESTE jogo na tela de cada um: Automático, Baixo, Médio, Alto ou Ultra. Mexe na distância dos enfeites
-- (SceneryLod), na quantidade de efeitos (Vfx), nas sombras e nos efeitos de luz. No Automático, mede os quadros por segundo e
-- desce um degrau se o jogo pesar. Roda só no CLIENTE.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Graphics = {}
Graphics.Options = { { Id = "Auto", Name = "Automático" }, { Id = "Baixo", Name = "Baixo" }, { Id = "Medio", Name = "Médio" }, { Id = "Alto", Name = "Alto" }, { Id = "Ultra", Name = "Ultra" } }

export type Level = { Range: number, Effects: number, Far: number, Lights: boolean, Shadows: boolean, Bloom: boolean, Rays: boolean, Depth: boolean }
local LEVELS: { [string]: Level } = {
	-- Range: distância dos enfeites; Effects: quantidade de partículas; Far: até onde os golpes são desenhados
	Baixo = { Range = 0.55, Effects = 0.4, Far = 220, Lights = false, Shadows = false, Bloom = false, Rays = false, Depth = false },
	Medio = { Range = 0.8, Effects = 0.7, Far = 320, Lights = true, Shadows = true, Bloom = true, Rays = true, Depth = false },
	Alto = { Range = 1, Effects = 1, Far = 420, Lights = true, Shadows = true, Bloom = true, Rays = true, Depth = true },
	Ultra = { Range = 1.3, Effects = 1.3, Far = 560, Lights = true, Shadows = true, Bloom = true, Rays = true, Depth = true }, -- só para computador forte
}
Graphics.Current = table.clone(LEVELS.Alto)
local LADDER = { "Baixo", "Medio", "Alto", "Ultra" }
local SLOW, FAST = 45, 56 -- quadros por segundo
local step = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 2 else 3 -- celular começa no Médio
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local top = if touch then 3 else 4 -- até onde o Automático sobe
local drops = 0
local WINDOW, SETTLE = 3, 25 -- segundos de cada medida; no começo o mapa ainda está chegando e a medida não vale

-- VÁLVULA: quando muita gente solta poder ao mesmo tempo, a quantidade de enfeites de cada golpe novo diminui aos poucos e volta sozinha
-- quando a tela esvazia. Uma luta comum nem chega perto. Nunca passa de 0,6 para baixo: aí mudaria o desenho, e isso é escolha do nível
local FULL, PACKED, FLOOR = 380, 1100, 0.6 -- peças de efeito na tela: até aqui nada muda; daqui em diante, o mínimo
local base, pieces, stair = 1, 0, 0
Graphics.Busy = 0 -- 0 = folgado, 1 = lotado
local function valve()
	Graphics.Busy = math.clamp((pieces - FULL) / (PACKED - FULL), 0, 1)
	Graphics.Current.Effects = if base <= FLOOR then base else math.max(FLOOR, base + (FLOOR - base) * Graphics.Busy)
end
function Graphics.watch(folder: Instance) -- a pasta onde os efeitos moram
	local function count(change: number)
		pieces += change
		if pieces // 40 ~= stair then
			stair = pieces // 40
			valve()
		end
	end
	folder.ChildAdded:Connect(function()
		count(1)
	end)
	folder.ChildRemoved:Connect(function()
		count(-1)
	end)
end

local shown = "Alto"
local function apply(id: string)
	local level = LEVELS[id]
	local some = Players.LocalPlayer:GetAttribute("Particles") -- janela Ajustes > Partículas
	level = table.clone(level)
	level.Effects *= if some == "Poucas" then 0.35 elseif some == "Metade" then 0.65 else 1
	Graphics.Current, base = level, level.Effects
	valve()
	shown = id
	Lighting.GlobalShadows = level.Shadows
	for name, on in pairs({ AnimeBloom = level.Bloom, AnimeSunRays = level.Rays, AnimeDepth = level.Depth }) do
		local fx = Lighting:FindFirstChild(name)
		if fx and fx:IsA("PostEffect") then
			fx.Enabled = on
		end
	end
end

-- nome do nível que está valendo agora (no Automático, o que ele escolheu)
function Graphics.name(): string
	for _, option in ipairs(Graphics.Options) do
		if option.Id == shown then
			return option.Name
		end
	end
	return shown
end

function Graphics.start()
	local player = Players.LocalPlayer
	local function read(): string
		local v = player:GetAttribute("Graphics")
		return if type(v) == "string" and (LEVELS[v] or v == "Auto") then v else "Auto"
	end
	local function refresh()
		local want = read()
		apply(if want == "Auto" then LADDER[step] else want)
	end
	player:GetAttributeChangedSignal("Graphics"):Connect(refresh)
	player:GetAttributeChangedSignal("Particles"):Connect(refresh)
	refresh()
	local frames, since, good = 0, os.clock(), 0
	local born = os.clock()
	RunService.RenderStepped:Connect(function()
		frames += 1
		local passed = os.clock() - since
		if passed < WINDOW then
			return
		end
		local fps = frames / passed
		frames, since = 0, os.clock()
		if read() ~= "Auto" or os.clock() - born < SETTLE then
			return
		end
		if fps < SLOW and step > 1 then
			step -= 1
			drops += 1
			good = 0
			refresh()
		elseif fps > FAST and step < top and drops < 2 then -- já caiu duas vezes: não fica subindo e descendo
			good += 1
			if good >= 10 then
				step += 1
				good = 0
				refresh()
			end
		else
			good = 0
		end
	end)
end

return Graphics
