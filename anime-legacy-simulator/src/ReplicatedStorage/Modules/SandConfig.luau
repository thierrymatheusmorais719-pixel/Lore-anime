--!strict
-- SandConfig (ModuleScript) — ReplicatedStorage > Modules > SandConfig
-- Cores e medidas da praia: areia seca, areia molhada, água rasa e pegadas.
-- A areia usa os materiais nativos do Terrain (Sand e Mud), que já têm relevo e rugosidade. Texturas PBR próprias só podem ser
-- postas pelo Studio (o Roblox não deixa um script do jogo criar MaterialVariant): o passo a passo está no README, seção 4.7.

local SandConfig = {}

SandConfig.Dry = Color3.fromRGB(240, 214, 150) -- dourada
SandConfig.Wet = Color3.fromRGB(168, 134, 88) -- molhada, escura
SandConfig.WetHeight = 1.7 -- studs acima da água até onde a onda molha
SandConfig.Shallow = Color3.fromRGB(38, 176, 186) -- turquesa do raso; o mar aberto continua azul-escuro
SandConfig.ShallowReach = 78 -- studs da beira até sumir o turquesa
SandConfig.ShallowAlpha = 0.72

SandConfig.Steps = { Every = 3.1, Max = 70, DryLife = 11, WetLife = 3.5, Near = 90 } -- pegadas

return SandConfig
