--!strict
-- PowerConfig (ModuleScript) — ReplicatedStorage > Modules > PowerConfig
-- Habilidades dos poderes por TECLA: Z (rápida), X (movimento), C (área), V (suprema) e F (utilitária).
-- PARA CRIAR UM PODER NOVO: 1) copie um bloco de PowerConfig.Powers e troque Id, nome, raridade, chance, cores e as cinco habilidades;
-- 2) tire a chance dele de outro poder em GameConfig.Powers (a soma precisa dar 100). O servidor (Elementos), os efeitos
-- (VfxElementos) e os botões da tela leem tudo daqui, sem código novo.
--
-- FORMAS (Shape) e o que cada número quer dizer:
--   Bolt     projéteis que explodem: Hits = quantos, Interval = entre eles, Size = raio da explosão, Range = alcance, Speed
--   Dash     avança Range studs acertando quem estiver a Size do caminho
--   Blink    some e reaparece Range studs à frente, acertando o caminho
--   Burst    área de raio Size, Range studs à frente (0 = em volta de quem usa): Hits pulsos, um a cada Interval
--   Lane     onda reta: Range = comprimento, Size = metade da largura
--   Cone     leque: Range = alcance, Size = abertura em graus
--   Chain    raio que salta por até Hits inimigos: Range = alcance do primeiro, Size = alcance de cada salto
--   Strikes  Hits golpes do céu nos inimigos a Size do ponto Range à frente
--   Orb      esfera carregada (CastTime) que voa em linha e explode com raio Size
--   Fly      voo por Duration segundos      Shield  segura Hits golpes por Duration      Counter  o primeiro golpe recebido volta em área

local PowerConfig = {}

export type Slot = "Z" | "X" | "C" | "V" | "F"
export type Element = "Fogo" | "Gelo" | "Raio" | "Energia"
export type Ability = {
	Id: string, Slot: Slot, Name: string, Label: string, Icon: string, Shape: string,
	Cost: number, -- fôlego
	Cooldown: number, -- segundos
	Damage: number, -- dano do golpe normal x este valor (em cada acerto)
	Scaling: number, -- +% por nível do jogador (0.01 = +1%)
	CastTime: number, -- segundos parado antes de sair
	HyperArmor: boolean, -- enquanto conjura não é interrompido e leva metade
	Range: number, Size: number, Speed: number,
	Hits: number, Interval: number, Push: number, Duration: number,
	Status: string?, -- efeito de MoveConfig.Status
}
export type Kit = { Element: Element, Abilities: { Ability } }

PowerConfig.Keys = { Z = Enum.KeyCode.Z, X = Enum.KeyCode.X, C = Enum.KeyCode.C, V = Enum.KeyCode.V, F = Enum.KeyCode.F } :: { [string]: Enum.KeyCode }
PowerConfig.Order = { "Z", "X", "C", "V", "F" }
-- desperto: as habilidades ficam maiores, com mais projéteis e mais baratas
PowerConfig.Awake = { Size = 1.25, Bolts = 2, Cost = 0.5 }

local BASE = { Cost = 20, Cooldown = 6, Damage = 5, Scaling = 0.01, CastTime = 0.15, HyperArmor = false, Range = 0, Size = 10, Speed = 90, Hits = 1, Interval = 0.2, Push = 0, Duration = 0 }
local function ability(slot: Slot, id: string, name: string, label: string, icon: string, shape: string, values: { [string]: any }): Ability
	local a: any = table.clone(BASE)
	a.Slot, a.Id, a.Name, a.Label, a.Icon, a.Shape = slot, id, name, label, icon, shape
	for k, v in pairs(values) do
		a[k] = v
	end
	return a
end

--------------------------------------------------------------------------------
-- OS QUATRO PODERES ELEMENTAIS (completos)
--------------------------------------------------------------------------------
PowerConfig.Powers = {
	{
		Id = "ImperadorChamas", Name = "Imperador das Chamas", Rarity = "Épico", Chance = 4, KiMultiplier = 3,
		AuraColor = Color3.fromRGB(255, 104, 28), SecondaryColor = Color3.fromRGB(255, 214, 90), Element = "Fogo",
		Abilities = {
			ability("Z", "BalaFogo", "Rajada Incandescente", "Rajada", "🔥", "Bolt", { Cost = 18, Cooldown = 4, Damage = 2.6, Range = 80, Size = 8, Speed = 120, Hits = 3, Interval = 0.14, Push = 5, Status = "Queimadura" }),
			ability("X", "ArranqueIgneo", "Arranque Ígneo", "Arranque", "☄️", "Dash", { Cost = 28, Cooldown = 8, Damage = 5, Range = 46, Size = 7, Speed = 130, Push = 8, Status = "Queimadura" }),
			ability("C", "PilarFogo", "Pilar do Inferno", "Pilar", "🌋", "Burst", { Cost = 45, Cooldown = 13, Damage = 2.6, CastTime = 0.55, HyperArmor = true, Range = 22, Size = 14, Hits = 6, Interval = 0.22, Status = "Queimadura" }),
			ability("V", "Supernova", "Supernova Carmesim", "Supernova", "🌞", "Burst", { Cost = 90, Cooldown = 32, Damage = 21, CastTime = 1.3, HyperArmor = true, Size = 44, Push = 30, Status = "Queimadura" }),
			ability("F", "AsasBrasa", "Asas de Brasa", "Voar", "🪽", "Fly", { Cost = 40, Cooldown = 18, Damage = 0, Speed = 74, Duration = 7 }),
		},
	},
	{
		Id = "ZeroAbsoluto", Name = "Zero Absoluto", Rarity = "Épico", Chance = 4, KiMultiplier = 3,
		AuraColor = Color3.fromRGB(120, 214, 255), SecondaryColor = Color3.fromRGB(226, 248, 255), Element = "Gelo",
		Abilities = {
			ability("Z", "LancasGelo", "Lanças Glaciais", "Lanças", "🧊", "Bolt", { Cost = 18, Cooldown = 4.5, Damage = 2.2, Range = 90, Size = 6, Speed = 150, Hits = 4, Interval = 0.11, Push = 2, Status = "Congelamento" }),
			ability("X", "TrilhaGlacial", "Trilha Glacial", "Trilha", "⛸️", "Dash", { Cost = 28, Cooldown = 8, Damage = 4.5, Range = 50, Size = 8, Speed = 120, Status = "Congelamento" }),
			ability("C", "CampoCongelante", "Campo Congelante", "Campo", "❄️", "Burst", { Cost = 45, Cooldown = 14, Damage = 9, CastTime = 0.5, HyperArmor = true, Size = 27, Status = "Congelamento" }),
			ability("V", "EraGlacial", "Era Glacial", "Era Glacial", "🏔️", "Lane", { Cost = 90, Cooldown = 32, Damage = 22, CastTime = 1.1, HyperArmor = true, Range = 115, Size = 18, Speed = 150, Status = "Congelamento" }),
			ability("F", "ArmaduraGelo", "Armadura de Gelo", "Armadura", "🛡️", "Shield", { Cost = 40, Cooldown = 18, Damage = 4, Size = 16, Hits = 5, Duration = 5, Status = "Congelamento" }),
		},
	},
	{
		Id = "SenhorTrovao", Name = "Senhor do Trovão", Rarity = "Lendário", Chance = 2, KiMultiplier = 4.5,
		AuraColor = Color3.fromRGB(96, 150, 255), SecondaryColor = Color3.fromRGB(255, 240, 150), Element = "Raio",
		Abilities = {
			ability("Z", "FaiscaCadeia", "Relâmpago em Cadeia", "Cadeia", "⚡", "Chain", { Cost = 20, Cooldown = 4.5, Damage = 6, Range = 60, Size = 26, Hits = 5, Interval = 0.09, Status = "Eletrificado" }),
			ability("X", "PassoRelampago", "Passo Relâmpago", "Passo", "💨", "Blink", { Cost = 28, Cooldown = 6, Damage = 6, CastTime = 0, Range = 48, Size = 7, Status = "Eletrificado" }),
			ability("C", "ChuvaRaios", "Chuva de Raios", "Raios", "🌩️", "Strikes", { Cost = 45, Cooldown = 13, Damage = 6, CastTime = 0.45, HyperArmor = true, Range = 18, Size = 30, Hits = 8, Interval = 0.13, Status = "Eletrificado" }),
			ability("V", "JulgamentoCeu", "Julgamento do Céu", "Julgamento", "🔱", "Burst", { Cost = 90, Cooldown = 30, Damage = 28, CastTime = 1.2, HyperArmor = true, Range = 34, Size = 30, Push = 22, Status = "Atordoado" }),
			ability("F", "ContraChoque", "Contra-Choque", "Contra", "🌀", "Counter", { Cost = 40, Cooldown = 14, Damage = 10, Size = 24, Push = 18, Duration = 1.3, Status = "Atordoado" }),
		},
	},
	{
		Id = "BestaInterior", Name = "Besta Interior", Rarity = "Mítico", Chance = 0.9, KiMultiplier = 7,
		AuraColor = Color3.fromRGB(255, 72, 44), SecondaryColor = Color3.fromRGB(150, 40, 210), Element = "Energia",
		Abilities = {
			ability("Z", "CorteDistancia", "Garra Cortante", "Garra", "🐾", "Lane", { Cost = 18, Cooldown = 3.5, Damage = 8, CastTime = 0.12, Range = 85, Size = 9, Speed = 170, Push = 6, Status = "Sangramento" }),
			ability("X", "InvestidaBesta", "Investida Selvagem", "Investida", "🦊", "Dash", { Cost = 28, Cooldown = 7, Damage = 9, Range = 55, Size = 8, Speed = 150, Push = 14, HyperArmor = true, Status = "Sangramento" }),
			ability("C", "RugidoBesta", "Rugido da Besta", "Rugido", "💢", "Cone", { Cost = 45, Cooldown = 12, Damage = 14, CastTime = 0.5, HyperArmor = true, Range = 44, Size = 130, Push = 24, Status = "Atordoado" }),
			ability("V", "EsferaBesta", "Esfera da Besta", "Esfera", "🌑", "Orb", { Cost = 90, Cooldown = 30, Damage = 40, CastTime = 2, HyperArmor = true, Range = 130, Size = 38, Speed = 120, Push = 34, Status = "Repulsao" }),
			ability("F", "MantoBesta", "Manto da Besta", "Manto", "👹", "Shield", { Cost = 40, Cooldown = 20, Damage = 7, Size = 20, Hits = 8, Duration = 6, Push = 20, Status = "Repulsao" }),
		},
	},
} :: { any }

--------------------------------------------------------------------------------
-- OS PODERES ANTIGOS: Z continua a Skill, V o Golpe Final, e X/C as técnicas de quem já tem. Aqui entram só as teclas que faltavam
--------------------------------------------------------------------------------
local function shield(id: string, name: string): Ability
	return ability("F", id, name, "Escudo", "🛡️", "Shield", { Cost = 40, Cooldown = 18, Damage = 3, Size = 14, Hits = 4, Duration = 4, Push = 14 })
end
PowerConfig.Extra = {
	AuraIniciante = { Element = "Energia", Abilities = {
		ability("X", "AvancoKi", "Avanço de Ki", "Avanço", "💨", "Dash", { Cost = 25, Cooldown = 8, Damage = 2.5, Range = 34, Size = 6, Speed = 110, Push = 6 }),
		ability("C", "OndaKi", "Onda de Choque", "Onda", "💥", "Burst", { Cost = 40, Cooldown = 13, Damage = 4, CastTime = 0.3, Size = 17, Push = 16 }), shield("EscudoKi", "Escudo de Ki") } },
	ChamaAzul = { Element = "Fogo", Abilities = {
		ability("X", "SaltoCeruleo", "Arranque Cerúleo", "Arranque", "☄️", "Dash", { Cost = 26, Cooldown = 8, Damage = 3.5, Range = 40, Size = 7, Speed = 120, Push = 6, Status = "Queimadura" }),
		ability("C", "PilarAzul", "Pilar Azul", "Pilar", "🌋", "Burst", { Cost = 42, Cooldown = 13, Damage = 1.7, CastTime = 0.5, HyperArmor = true, Range = 20, Size = 12, Hits = 5, Interval = 0.22, Status = "Queimadura" }),
		ability("F", "AsasAzuis", "Asas Azuis", "Voar", "🪽", "Fly", { Cost = 40, Cooldown = 20, Damage = 0, Speed = 66, Duration = 5 }) } },
	RelampagoRoxo = { Element = "Raio", Abilities = {
		ability("X", "PassoVioleta", "Passo Violeta", "Passo", "💨", "Blink", { Cost = 26, Cooldown = 7, Damage = 4.5, CastTime = 0, Range = 40, Size = 6, Status = "Eletrificado" }),
		ability("C", "RaiosVioleta", "Tempestade Violeta", "Raios", "🌩️", "Strikes", { Cost = 42, Cooldown = 13, Damage = 4, CastTime = 0.4, HyperArmor = true, Range = 16, Size = 26, Hits = 6, Interval = 0.14, Status = "Eletrificado" }),
		ability("F", "ContraVioleta", "Contra-Choque Violeta", "Contra", "🌀", "Counter", { Cost = 40, Cooldown = 15, Damage = 7, Size = 20, Push = 14, Duration = 1.2, Status = "Atordoado" }) } },
	InstintoSuperior = { Element = "Energia", Abilities = {
		ability("X", "PassoPrateado", "Passo Prateado", "Passo", "💨", "Blink", { Cost = 26, Cooldown = 6, Damage = 5, CastTime = 0, Range = 44, Size = 7 }),
		ability("C", "CemGolpes", "Cem Golpes", "Golpes", "👊", "Burst", { Cost = 42, Cooldown = 12, Damage = 1.3, CastTime = 0.2, HyperArmor = true, Range = 9, Size = 13, Hits = 10, Interval = 0.09 }),
		ability("F", "ContraPrateado", "Reflexo Prateado", "Contra", "🌀", "Counter", { Cost = 35, Cooldown = 12, Damage = 9, Size = 18, Push = 16, Duration = 1.6, Status = "Atordoado" }) } },
	EnergiaDestruidora = { Element = "Energia", Abilities = {
		ability("X", "InvestidaCarmesim", "Investida Carmesim", "Investida", "☄️", "Dash", { Cost = 28, Cooldown = 7, Damage = 8, Range = 50, Size = 8, Speed = 140, Push = 12, HyperArmor = true }),
		ability("C", "EsferaRuina", "Esfera da Ruína", "Esfera", "🔴", "Orb", { Cost = 45, Cooldown = 13, Damage = 15, CastTime = 0.6, HyperArmor = true, Range = 80, Size = 18, Speed = 120, Push = 18, Status = "Sangramento" }), shield("EscudoCarmesim", "Escudo Carmesim") } },
	VazioCeleste = { Element = "Energia", Abilities = {
		ability("X", "DobraEstelar", "Dobra Estelar", "Dobra", "🌠", "Blink", { Cost = 28, Cooldown = 6, Damage = 10, CastTime = 0, Range = 55, Size = 9 }),
		ability("C", "ChuvaEstelar", "Chuva Estelar", "Estrelas", "✨", "Strikes", { Cost = 45, Cooldown = 12, Damage = 7, CastTime = 0.4, HyperArmor = true, Range = 20, Size = 32, Hits = 9, Interval = 0.12 }), shield("EscudoEstelar", "Escudo Estelar") } },
	InfinitoCeleste = { Element = "Energia", Abilities = { shield("EscudoInfinito", "Barreira Celeste") } },
	CeifaLunar = { Element = "Energia", Abilities = { shield("EscudoLunar", "Véu da Lua") } },
	GuerraIndigo = { Element = "Fogo", Abilities = { ability("F", "VooIndigo", "Voo do Sussanô", "Voar", "🪽", "Fly", { Cost = 40, Cooldown = 20, Damage = 0, Speed = 74, Duration = 6 }) } },
	RegenteCrepusculo = { Element = "Energia", Abilities = {
		ability("Z", "CortePoente", "Corte do Poente", "Poente", "🌒", "Lane", { Cost = 20, Cooldown = 4, Damage = 15, CastTime = 0.2, Range = 90, Size = 9, Speed = 170, Push = 8 }),
		ability("V", "QuedaMeioDia", "Queda do Meio-Dia", "Meio-Dia", "🌞", "Burst", { Cost = 90, Cooldown = 24, Damage = 40, CastTime = 1.1, HyperArmor = true, Range = 22, Size = 32, Push = 26, Status = "Atordoado" }),
		shield("MantoPenumbra", "Manto da Penumbra") } },
} :: { [string]: Kit }

--------------------------------------------------------------------------------
-- BUSCAS
--------------------------------------------------------------------------------
local kits: { [string]: Kit } = {}
local bySlot: { [string]: { [string]: Ability } } = {}
local byId: { [string]: { [string]: Ability } } = {}
local function index(powerId: string, kit: Kit)
	kits[powerId] = kit
	bySlot[powerId], byId[powerId] = {}, {}
	for _, a in ipairs(kit.Abilities) do
		bySlot[powerId][a.Slot] = a
		byId[powerId][a.Id] = a
	end
end
for id, kit in pairs(PowerConfig.Extra) do
	index(id, kit)
end
for _, power in ipairs(PowerConfig.Powers) do
	index(power.Id, power)
end

function PowerConfig.kit(powerId: any): Kit?
	return if type(powerId) == "string" then kits[powerId] else nil
end
function PowerConfig.slot(powerId: any, slot: string): Ability?
	local list = if type(powerId) == "string" then bySlot[powerId] else nil
	return list and list[slot]
end
function PowerConfig.ability(powerId: any, id: any): Ability?
	local list = if type(powerId) == "string" and type(id) == "string" then byId[powerId] else nil
	return list and list[id]
end

-- os quatro poderes no formato do GameConfig.Powers (a Skill é o Z e o Golpe Final é o V)
function PowerConfig.asPowers(): { any }
	local list = {}
	for _, p in ipairs(PowerConfig.Powers) do
		local z, v = bySlot[p.Id].Z, bySlot[p.Id].V
		table.insert(list, {
			Id = p.Id, Name = p.Name, Rarity = p.Rarity, Chance = p.Chance, KiMultiplier = p.KiMultiplier, AuraColor = p.AuraColor, SecondaryColor = p.SecondaryColor,
			SkillName = z.Name, SkillCooldown = z.Cooldown, SkillDamageMultiplier = z.Damage, SkillRadius = z.Size,
			UltimateName = v.Name, UltimateCooldown = v.Cooldown, UltimateDamageMultiplier = v.Damage, UltimateLength = math.max(v.Range, v.Size), UltimateWidth = v.Size,
		})
	end
	return list
end

return PowerConfig
