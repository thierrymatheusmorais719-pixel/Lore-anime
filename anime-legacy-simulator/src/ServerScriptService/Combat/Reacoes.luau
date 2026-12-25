--!strict
-- Reacoes (ModuleScript) — ServerScriptService > Combat > Reacoes
-- Um lugar só para o estado do corpo de quem apanha: "Lancado" (no ar) e "Caido" (no chão, levantando). O servidor marca o estado e a
-- hora em que ele acaba; o ReacaoClient anima. Nenhuma reação desliga a física ou o Humanoid, então ninguém fica preso no chão.

local Reacoes = {}
Reacoes.Longest = 3.5 -- segundos; nada passa disto
local serial: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local restUntil: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

function Reacoes.set(model: Model, kind: string, time: number)
	time = math.min(time, Reacoes.Longest)
	local id = (serial[model] or 0) + 1
	serial[model] = id
	model:SetAttribute("Reacao", kind)
	model:SetAttribute("ReacaoAte", workspace:GetServerTimeNow() + time)
	task.delay(time, function()
		if serial[model] == id then -- outra reação mais nova cuida do próprio fim
			model:SetAttribute("Reacao", nil)
		end
	end)
end

function Reacoes.clear(model: Model)
	serial[model] = (serial[model] or 0) + 1
	model:SetAttribute("Reacao", nil)
end

-- descanso: o mesmo corpo só é derrubado ou lançado de novo depois de `time` segundos
function Reacoes.ready(model: Model): boolean
	return os.clock() >= (restUntil[model] or 0)
end
function Reacoes.rest(model: Model, time: number)
	restUntil[model] = os.clock() + time
end

return Reacoes
