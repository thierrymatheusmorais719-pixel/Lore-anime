--!strict
-- LightingSetup (Script) — ServerScriptService > World > LightingSetup
-- Visual do jogo: tarde dourada de anime (Atmosphere, Bloom, SunRays, ColorCorrection, profundidade de campo leve),
-- nuvens dinâmicas e um oceano de Terrain Water em volta das ilhas.
-- Tudo aqui é configuração de propriedades nativas do Roblox (sem IDs de assets).
-- Lighting.Technology NÃO pode ser mudado por script: no Studio, selecione Lighting e escolha "Future".
-- Para desligar algo, apague a linha correspondente ou mude o valor.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SeaConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SeaConfig"))

local function ensure(parent: Instance, className: string, name: string): Instance
	local found = parent:FindFirstChild(name)
	if found and found.ClassName == className then
		return found
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = parent
	return inst
end

--------------------------------------------------------------------------------
-- LUZ: sol baixo e quente, sombras macias, ambiente azulado nas sombras
--------------------------------------------------------------------------------
Lighting.ClockTime = 16.2
Lighting.GeographicLatitude = 35
Lighting.Brightness = 3
Lighting.ExposureCompensation = 0.15
Lighting.Ambient = Color3.fromRGB(70, 60, 90)
Lighting.OutdoorAmbient = Color3.fromRGB(135, 140, 175)
Lighting.EnvironmentDiffuseScale = 1
Lighting.EnvironmentSpecularScale = 1
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.25

local atmosphere = ensure(Lighting, "Atmosphere", "AnimeAtmosphere") :: Atmosphere
atmosphere.Density = 0.3
atmosphere.Offset = 0.12
atmosphere.Color = Color3.fromRGB(255, 214, 190)
atmosphere.Decay = Color3.fromRGB(120, 100, 170)
atmosphere.Glare = 0.6
atmosphere.Haze = 0.9

local bloom = ensure(Lighting, "BloomEffect", "AnimeBloom") :: BloomEffect
bloom.Intensity = 0.9
bloom.Size = 32
bloom.Threshold = 1.3

local sunRays = ensure(Lighting, "SunRaysEffect", "AnimeSunRays") :: SunRaysEffect
sunRays.Intensity = 0.09
sunRays.Spread = 0.7

local grade = ensure(Lighting, "ColorCorrectionEffect", "AnimeGrade") :: ColorCorrectionEffect
grade.Brightness = 0.02
grade.Contrast = 0.12
grade.Saturation = 0.22
grade.TintColor = Color3.fromRGB(255, 246, 236)

local dof = ensure(Lighting, "DepthOfFieldEffect", "AnimeDepth") :: DepthOfFieldEffect
dof.FarIntensity = 0.12
dof.FocusDistance = 60
dof.InFocusRadius = 90
dof.NearIntensity = 0

--------------------------------------------------------------------------------
-- CÉU E NUVENS: nuvens volumétricas do próprio Roblox (objeto Clouds), que andam com o vento, recebem a luz do sol e
-- ficam cinza quando nubla (Scenery.clouds). Em qualidade gráfica muito baixa o Roblox não desenha nuvens.
--------------------------------------------------------------------------------
local terrain = workspace.Terrain
local clouds = ensure(terrain, "Clouds", "AnimeClouds") :: Clouds
clouds.Cover = 0.6
clouds.Density = 0.42
clouds.Color = Color3.fromRGB(255, 245, 240)
clouds.Enabled = true
local dome = ensure(Lighting, "Sky", "AnimeSky") :: Sky
dome.CelestialBodiesShown = true
dome.SunAngularSize = 13
dome.StarCount = 4000

--------------------------------------------------------------------------------
-- OCEANO: água do Terrain cobrindo a região das ilhas (ondas e reflexo nativos)
--------------------------------------------------------------------------------
terrain.WaterColor = SeaConfig.Deep:Lerp(SeaConfig.Mid, 0.45) -- o mesmo azul do mar 3D
terrain.WaterReflectance = 0.35
terrain.WaterTransparency = 0.05
terrain.WaterWaveSize = SeaConfig.Ripple -- perto da costa; em mar aberto as ondas grandes são do OceanClient
terrain.WaterWaveSpeed = 12

if workspace:GetAttribute("OceanBuilt") ~= true then
	workspace:SetAttribute("OceanBuilt", true)
	-- tamanho e altura da água: SeaConfig. Fica 34 studs abaixo do chão das ilhas principais.
	local WATER_TOP = SeaConfig.Water
	local DEPTH = SeaConfig.Depth
	local half = SeaConfig.Half + 300 -- passa um pouco do limite dos barcos
	local minX, maxX, minZ, maxZ = -half, half, -half, half
	local CHUNK, count = 500, 0 -- em pedaços, para não travar o servidor num único FillBlock gigante
	for x = minX, maxX - 1, CHUNK do
		for z = minZ, maxZ - 1, CHUNK do
			local sx = math.min(CHUNK, maxX - x)
			local sz = math.min(CHUNK, maxZ - z)
			terrain:FillBlock(CFrame.new(x + sx / 2, WATER_TOP - DEPTH / 2, z + sz / 2), Vector3.new(sx, DEPTH, sz), Enum.Material.Water)
			count += 1
			if count % 4 == 0 then
				task.wait()
			end
		end
	end
end
workspace:SetAttribute("OceanReady", true) -- o SeaService espera isto para erguer as ilhas
