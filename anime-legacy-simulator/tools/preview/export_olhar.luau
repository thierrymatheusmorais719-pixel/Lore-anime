-- Fotos dos dois olhos que abrem a chegada do Vigia da Tempestade: o módulo REAL OlharTempestade no simulador. Uso: tools/preview/olhar.py
local RS = game:GetService("ReplicatedStorage")
local Olhar = require(RS.Modules.OlharTempestade)
local p = SIM.addPlayer("Dono", 1)
SIM.run(1)
local pg = SIM.setupClient(p, 1600, 900)
local VW, VH = 1600, 900
local function frames() end
--#LAYOUT
task.spawn(Olhar.preload)
for _ = 1, 4000 do
	if Olhar.ready() or SIM.errors[1] then break end
	SIM.frames(1)
end
print("PRONTO " .. tostring(Olhar.ready()) .. " " .. tostring(SIM.errors[1]))
task.spawn(Olhar.scene)
local gone = 0
for i, t in ipairs({ 0.36, 0.7, 1.05, 1.74, 2.0, 2.42 }) do
	SIM.frames(math.round(t * 60) - gone)
	gone = math.round(t * 60)
	local hold = pg.OlharTempestade:FindFirstChild("Faixa", true).Parent
	hold.Size = UDim2.fromScale(1, VW / (16 / 7) / VH) -- a prévia não conhece o UIAspectRatioConstraint
	snapshot("olhar_" .. i)
end
for _, e in ipairs(SIM.errors) do print("ERRO " .. tostring(e)) end
