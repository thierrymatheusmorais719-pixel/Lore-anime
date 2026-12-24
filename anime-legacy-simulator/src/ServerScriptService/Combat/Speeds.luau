--!strict
-- Speeds (ModuleScript) — ServerScriptService > Combat > Speeds
-- Uma conta só para a velocidade do personagem: corrida, bloqueio, gelo e veneno multiplicam a velocidade sem apagar um ao outro.
-- Se outra coisa (menu ADM, nível) mudar WalkSpeed no meio, a mudança é respeitada: aqui só se multiplica e se divide.

local Speeds = {}
type Entry = { product: number, factors: { [string]: number } }
local all: { [Humanoid]: Entry } = setmetatable({}, { __mode = "k" }) :: any

-- factor = 1 tira o efeito `name`
function Speeds.set(humanoid: Humanoid, name: string, factor: number)
	local entry = all[humanoid]
	if not entry then
		entry = { product = 1, factors = {} }
		all[humanoid] = entry
	end
	local e = entry :: Entry
	factor = math.max(factor, 0.02) -- nunca zero, senão não dá para voltar
	if (e.factors[name] or 1) == factor then
		return
	end
	if factor == 1 then
		e.factors[name] = nil
	else
		e.factors[name] = factor
	end
	local product = 1
	for _, f in pairs(e.factors) do
		product *= f
	end
	humanoid.WalkSpeed = humanoid.WalkSpeed / e.product * product
	e.product = product
end

return Speeds
