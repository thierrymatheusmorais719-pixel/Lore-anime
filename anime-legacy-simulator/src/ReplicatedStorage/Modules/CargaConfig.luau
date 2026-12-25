--!strict
-- CargaConfig (ModuleScript) — ReplicatedStorage > Modules > CargaConfig
-- ATAQUE CARREGADO: segurar a tecla (ou o botão) de um golpe aumenta o tamanho dele. Um toque rápido solta o golpe normal.
-- O tempo de carga é medido pelo SERVIDOR (Combat.Carga); o cliente só avisa quando começou a segurar e quando soltou.

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))

local CargaConfig = {
	Tap = 0.16, -- segundos: menos que isto é um toque, e sai o golpe normal
	Full = 1.6, -- segundos até a carga máxima
	Rest = 1.4, -- com a carga cheia, o golpe sai sozinho depois disto
	Limit = 6, -- o servidor esquece uma carga mais velha que isto
	Size = 1, -- a carga cheia soma isto ao tamanho (1 = o dobro)
	Damage = 0.5, -- e isto ao dano (0.5 = metade a mais)
	Slow = 0.55, -- velocidade de quem está carregando
}

local SHAPES: { [string]: boolean } = { Bolt = true, Burst = true, Lane = true, Cone = true, Orb = true, Strikes = true }

function CargaConfig.size(k: number): number
	return 1 + CargaConfig.Size * k
end
function CargaConfig.damage(k: number): number
	return 1 + CargaConfig.Damage * k
end

-- este golpe pode ser carregado? Avanço, teleporte, escudo, domínio, gigante e meteoro não
function CargaConfig.allows(powerId: any, id: any, awake: boolean?): boolean
	local power = if type(powerId) == "string" then GameConfig.getPower(powerId) else nil
	if not power or type(id) ~= "string" then
		return false
	end
	local ability = PowerConfig.ability(power.Id, id)
	if ability then
		return SHAPES[ability.Shape] == true and PowerConfig.allowed(power.Id, ability, awake == true)
	end
	if power.Id == "RegenteCrepusculo" then
		return false -- a legião tem o ritmo dela
	elseif id == "Skill" then
		return power.SkillWindup == nil and PowerConfig.slot(power.Id, "Z", awake) == nil
	elseif id == "Ultimate" then
		return PowerConfig.slot(power.Id, "V", awake) == nil
	end
	for _, tech in ipairs(power.Techniques or {}) do
		if tech.Id == id then
			return tech.Kind == "Repel" and tech.Fall == nil
		end
	end
	return false
end

-- cópia da habilidade com o tamanho da carga (no cone, o tamanho é o alcance; o ângulo não muda)
function CargaConfig.grown(ability: PowerConfig.Ability, k: number): PowerConfig.Ability
	if k <= 0 then
		return ability
	end
	local copy = table.clone(ability) :: any
	if ability.Shape == "Cone" then
		copy.Range = ability.Range * CargaConfig.size(k)
	else
		copy.Size = ability.Size * CargaConfig.size(k)
	end
	return copy
end

return CargaConfig
