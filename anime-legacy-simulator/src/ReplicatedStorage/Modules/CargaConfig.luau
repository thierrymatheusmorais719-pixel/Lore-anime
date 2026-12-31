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
	-- golpe que ARRASTA enquanto é segurado (PowerConfig: Arrasta): a esfera anda junto com a pessoa, puxa quem está perto e quebra o cenário
	Drag = {
		Slow = 0.9, -- com ele na mão quase não perde velocidade: dá para andar de um lado para o outro
		Every = 0.4, -- segundos entre um puxão e outro
		Ahead = 7, -- studs à frente do corpo
		Radius = 11, -- alcance do puxão no começo
		Grow = 9, -- e quanto ele aumenta até a carga cheia
		Scenery = 0.62, -- parte do alcance em que árvores, pedras e enfeites são arrancados
		Widest = 26, -- objeto mais largo que isto (casa, prédio) fica de pé
		Damage = 0.07, -- parte do dano do golpe a cada puxão
	},
}

local SHAPES: { [string]: boolean } = { Bolt = true, Burst = true, Lane = true, Cone = true, Orb = true, Strikes = true }

function CargaConfig.size(k: number, ability: PowerConfig.Ability?): number
	return 1 + ((ability and ability.Cresce) or CargaConfig.Size) * k
end
-- quantas vezes maior a pessoa VÊ o golpe (a Bijudama cresce mais do que o raio do estouro)
function CargaConfig.shown(k: number, ability: PowerConfig.Ability?): number
	return if ability and ability.Esfera then 1 + (ability.Esfera - 1) * k else CargaConfig.size(k, ability)
end
-- o caminho de volta: a carga de uma cópia feita por `grown`
function CargaConfig.chargeOf(ability: PowerConfig.Ability, base: PowerConfig.Ability): number
	return math.clamp((ability.Size / base.Size - 1) / (base.Cresce or CargaConfig.Size), 0, 1)
end
function CargaConfig.damage(k: number): number
	return 1 + CargaConfig.Damage * k
end

-- velocidade de quem segura o golpe
function CargaConfig.slow(powerId: any, id: any): number
	local ability: any = PowerConfig.ability(powerId, id)
	return if ability and ability.Arrasta then CargaConfig.Drag.Slow else CargaConfig.Slow
end

-- este golpe pode ser carregado? Avanço, teleporte, escudo, domínio, gigante e meteoro não
-- segundos até a carga máxima deste golpe (PowerConfig: Cheia); o normal é Full
function CargaConfig.full(powerId: any, id: any): number
	local ability: any = PowerConfig.ability(powerId, id)
	return if ability and ability.Cheia then ability.Cheia else CargaConfig.Full
end

-- segundos até o servidor esquecer a carga: sempre sobra tempo depois de cheia
function CargaConfig.limit(powerId: any, id: any): number
	return math.max(CargaConfig.Limit, CargaConfig.full(powerId, id) + CargaConfig.Rest + 1.5)
end

-- `mode` = o modo ligado (GameConfig.kitOf)
function CargaConfig.allows(powerId: any, id: any, awake: boolean?, mode: string?): boolean
	local power = if type(powerId) == "string" then GameConfig.getPower(powerId) else nil
	if not power or type(id) ~= "string" then
		return false
	end
	if power.SemGolpes then
		return false
	end
	local ability = PowerConfig.ability(power.Id, id)
	if ability then
		if (ability :: any).Sage and not (ability :: any).Segura then
			return false -- os golpes dos modos do Vendaval saem na hora, menos as Bijudamas
		end
		return (SHAPES[ability.Shape] == true or (ability :: any).Segura == true) and PowerConfig.allowed(power.Id, ability, awake == true, mode)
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
		copy.Range = ability.Range * CargaConfig.size(k, ability)
	else
		copy.Size = ability.Size * CargaConfig.size(k, ability)
	end
	return copy
end

return CargaConfig
