-- Fotos da habilidade Olhar da Tempestade: o módulo REAL OlharTempestade no simulador. Uso: tools/preview/olhar.py
local RS = game:GetService("ReplicatedStorage")
local Olhar = require(RS.Modules.OlharTempestade)
local p = SIM.addPlayer("Dono", 1)
SIM.run(1)
local pg = SIM.setupClient(p, 1600, 900)
local VW, VH = 1600, 900
local function flat(root) for _, d in ipairs(root:GetDescendants()) do if d:IsA("ImageLabel") then d.ScaleType = Enum.ScaleType.Stretch end end end -- o padrão do Roblox
local function frames() end
--#LAYOUT
task.spawn(Olhar.preload, true)
for _ = 1, 4000 do
	if Olhar.ready() or SIM.errors[1] then break end
	SIM.frames(1)
end
for n = 1, 3 do -- as fases: a gota acabou de nascer
	task.spawn(Olhar.awaken, n)
	SIM.frames(48)
	flat(pg.OlharTempestade)
	snapshot("fase_" .. 20 + n)
	SIM.frames(80)
end
print("PRONTO " .. tostring(Olhar.ready()) .. " " .. tostring(SIM.errors[1]))
task.spawn(Olhar.scene)
local gone = 0
for i, t in ipairs({ 0.42, 1.5, 2.2, 2.8, 3.4, 4.3, 4.72, 5.75, 6.12, 7.05, 8.15, 8.7 }) do
	SIM.frames(math.round(t * 60) - gone)
	gone = math.round(t * 60)
	flat(pg.OlharTempestade)
	snapshot("olhar_" .. i)
end
SIM.frames(200)
task.spawn(Olhar.scene, Olhar.War) -- o outro final: a roda de um lado, os anéis do outro
gone = 0
for i, t in ipairs({ 4.3, 6.12, 7.05 }) do
	SIM.frames(math.round(t * 60) - gone)
	gone = math.round(t * 60)
	flat(pg.OlharTempestade)
	snapshot("guerra_" .. ({ 6, 9, 10 })[i])
end
for _, e in ipairs(SIM.errors) do print("ERRO " .. tostring(e)) end
