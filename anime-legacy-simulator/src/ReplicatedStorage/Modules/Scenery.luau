--!strict
-- Scenery (ModuleScript) — ReplicatedStorage > Modules > Scenery
-- O que o servidor (MapWonders) e o cliente (SceneryLife) precisam saber igual: o caminho por onde o dragão e as
-- carpas espirituais voam, e o "clima" (luz, névoa e cores) de cada ilha.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Scenery = {}

local TAU = math.pi * 2

--------------------------------------------------------------------------------
-- CAMINHOS FECHADOS: posição em torno de `center` na fração `u` (0 a 1) do percurso
--------------------------------------------------------------------------------
type Path = { Length: number, Speed: number, Point: (u: number) -> Vector3 }
Scenery.Paths = {
	-- dá duas voltas no castelo: sobe numa e desce na outra
	Dragon = { Length = 690, Speed = 20, Point = function(u: number): Vector3
		local a = u * TAU
		local r = 52 + 8 * math.cos(a)
		return Vector3.new(math.cos(a * 2) * r, 52 + 13 * math.sin(a) + 3 * math.sin(a * 7), math.sin(a * 2) * r)
	end },
	-- círculo em volta do orbe do Templo
	SpiritKoi = { Length = 126, Speed = 9, Point = function(u: number): Vector3
		local a = u * TAU
		return Vector3.new(math.cos(a) * 20, 4 * math.sin(a * 2), math.sin(a) * 20)
	end },
} :: { [string]: Path }

-- CFrame no caminho, `studs` depois do começo, olhando para a frente (-Z)
function Scenery.pathCFrame(name: string, center: Vector3, studs: number): CFrame
	local path = Scenery.Paths[name]
	local u = studs / path.Length
	local here = center + path.Point(u % 1)
	return CFrame.lookAt(here, center + path.Point((u + 0.004) % 1))
end

--------------------------------------------------------------------------------
-- CLIMA DE CADA ILHA
--------------------------------------------------------------------------------
export type Mood = {
	Clock: number, -- hora do dia
	Haze: Color3, -- cor da névoa
	Decay: Color3, -- cor da névoa do lado oposto ao sol
	Density: number,
	Tint: Color3, -- filtro geral
	Shade: Color3, -- cor das sombras
	Cloud: Color3,
}
local rgb = Color3.fromRGB
Scenery.Moods = {
	-- fim de tarde dourado
	Vila = { Clock = 16.2, Haze = rgb(255, 214, 190), Decay = rgb(120, 100, 170), Density = 0.3, Tint = rgb(255, 246, 236), Shade = rgb(135, 140, 175), Cloud = rgb(255, 240, 232) },
	-- mata úmida e verde
	Floresta = { Clock = 15.2, Haze = rgb(196, 236, 208), Decay = rgb(70, 120, 130), Density = 0.36, Tint = rgb(240, 255, 240), Shade = rgb(112, 146, 142), Cloud = rgb(236, 252, 244) },
	-- azul sereno
	Templo = { Clock = 14.4, Haze = rgb(196, 216, 255), Decay = rgb(110, 110, 210), Density = 0.33, Tint = rgb(238, 244, 255), Shade = rgb(142, 154, 206), Cloud = rgb(240, 244, 255) },
	-- pôr do sol vermelho
	Palacio = { Clock = 17.4, Haze = rgb(255, 150, 116), Decay = rgb(112, 50, 112), Density = 0.36, Tint = rgb(255, 234, 226), Shade = rgb(146, 104, 146), Cloud = rgb(255, 188, 168) },
	-- cidade: hora azul, com as luzes já acesas
	PortoAurora = { Clock = 17.9, Haze = rgb(255, 184, 150), Decay = rgb(84, 82, 150), Density = 0.3, Tint = rgb(255, 242, 232), Shade = rgb(142, 138, 176), Cloud = rgb(255, 206, 190) },
} :: { [string]: Mood }

-- muda luz, névoa e nuvens aos poucos (chamado no cliente: cada jogador vê o clima de onde está)
function Scenery.applyMood(id: string)
	local mood = Scenery.Moods[id]
	if not mood then
		return
	end
	local info = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local function to(inst: Instance?, goal: { [string]: any })
		if inst then
			TweenService:Create(inst, info, goal):Play()
		end
	end
	to(Lighting, { ClockTime = mood.Clock, OutdoorAmbient = mood.Shade })
	to(Lighting:FindFirstChild("AnimeAtmosphere"), { Color = mood.Haze, Decay = mood.Decay, Density = mood.Density })
	to(Lighting:FindFirstChild("AnimeGrade"), { TintColor = mood.Tint })
	to(workspace.Terrain:FindFirstChild("AnimeClouds"), { Color = mood.Cloud })
end

return Scenery
