--!strict
-- Modelos (ModuleScript) — ReplicatedStorage > Modules > Modelos
-- Entrega os modelos prontos do dono do jogo que moram em ReplicatedStorage > Modelos (gerados por tools/modelos/converter.py).
-- Cada pedido devolve uma cópia nova, fora do mundo; quem pede põe no lugar e apaga depois.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modelos = {}

-- o modelo original, para ler medidas sem copiar. Só espera na primeira vez (a pasta chega junto com o jogo)
function Modelos.find(name: string, patience: number?): Instance?
	local shelf = ReplicatedStorage:FindFirstChild("Modelos") or ReplicatedStorage:WaitForChild("Modelos", patience or 10)
	return if shelf then shelf:FindFirstChild(name) or shelf:WaitForChild(name, patience or 10) else nil
end

function Modelos.copy(name: string, patience: number?): Instance?
	local model = Modelos.find(name, patience)
	return if model then model:Clone() else nil
end

return Modelos
