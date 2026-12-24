--!strict
-- DayService (Script) — ServerScriptService > World > Weather > DayService
-- Acerta o relógio do mundo quando o servidor abre. Depois a hora corre sozinha (ver DayCycle) e o DayClient desenha.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DayCycle = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("DayCycle"))

if DayCycle.Enabled then
	DayCycle.set(DayCycle.Start)
end
