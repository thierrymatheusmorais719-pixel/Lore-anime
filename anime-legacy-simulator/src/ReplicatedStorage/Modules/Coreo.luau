--!strict
-- Coreo (ModuleScript) — ReplicatedStorage > Modules > Coreo
-- A conta do caminho dos GOLPES COREOGRAFADOS (forma "Coreo" do PowerConfig): em cada segundo, quanto o corpo já avançou e quanto está acima do chão.
-- O servidor usa para saber onde bater e o cliente para andar; por isso ela mora num lugar só.
-- Passos = { { De, Ate, Frente = studs para a frente, Sobe = studs para cima (negativo desce), Modo = "Sai" (rápido e assenta) | "Entra" (arranca) } }

local Coreo = {}
export type Passo = { De: number, Ate: number, Frente: number?, Sobe: number?, Modo: string? }
export type Batida = { Em: number, Raio: number, Frente: number?, Fila: number?, Parte: number?, Empurra: number?, Quebra: boolean? }
-- Batida: `Em` = segundo; `Raio` = tamanho; `Frente` = studs à frente do corpo; `Fila` = em vez de um círculo, uma faixa reta deste comprimento; `Parte` = vezes o dano

local function ease(kind: string?, u: number): number
	return if kind == "Sai" then 1 - (1 - u) ^ 2 elseif kind == "Entra" then u * u else u
end
-- quanto avançou, a altura e se está no ar por conta do golpe
function Coreo.at(ability: any, t: number): (number, number, boolean)
	local ahead, up, flying = 0, 0, false
	for _, p in ipairs(ability.Passos or {}) do
		local u = ease(p.Modo, math.clamp((t - p.De) / math.max(0.01, p.Ate - p.De), 0, 1))
		ahead += (p.Frente or 0) * u
		up += (p.Sobe or 0) * u
		flying = flying or (p.Sobe ~= nil and p.Sobe ~= 0 and t >= p.De and t <= p.Ate)
	end
	return ahead, up, flying or up > 0.3
end
function Coreo.far(ability: any): number -- o avanço inteiro
	local sum = 0
	for _, p in ipairs(ability.Passos or {}) do
		sum += p.Frente or 0
	end
	return sum
end
function Coreo.length(ability: any): number -- segundos até o último passo e a última batida
	local last = ability.Dura or 0
	for _, p in ipairs(ability.Passos or {}) do
		last = math.max(last, p.Ate)
	end
	for _, b in ipairs(ability.Batidas or {}) do
		last = math.max(last, b.Em)
	end
	return last
end

return Coreo
