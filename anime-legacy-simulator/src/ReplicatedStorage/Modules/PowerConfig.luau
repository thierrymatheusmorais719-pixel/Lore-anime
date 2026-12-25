--!strict
-- PowerConfig (ModuleScript) — ReplicatedStorage > Modules > PowerConfig
-- Habilidades dos poderes por TECLA: Z (rápida), X (movimento), C (área), V (suprema) e F (utilitária).
-- PARA CRIAR UM LUTADOR NOVO: um módulo em Lutadores (ficha), um em LutadoresArte (desenho) e o nome dele em PowerConfig.Fighters.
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
export type Element = "Fogo" | "Gelo" | "Raio" | "Energia" | "Sombra" | "Vento"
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
	Breaks: boolean?, -- quebra a guarda de quem bloqueia
	Awake: boolean?, -- só existe com o poder desperto (Habilidades/Despertar)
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
-- OS PODERES COMPLETOS (cada tecla com a sua habilidade)
--------------------------------------------------------------------------------
PowerConfig.Powers = {
	{
		Id = "ImperadorChamas", Name = "Imperador das Chamas", Rarity = "Épico", Chance = 4, KiMultiplier = 3,
		AuraColor = Color3.fromRGB(255, 104, 28), SecondaryColor = Color3.fromRGB(255, 214, 90), Element = "Fogo",
		Abilities = {
			ability("Z", "PunhoIncandescente", "Punho Incandescente", "Punho", "🔥", "Burst", { Cost = 18, Cooldown = 4, Damage = 7, CastTime = 0.28, HyperArmor = true, Range = 7, Size = 9, Push = 10, Status = "Queimadura" }),
			ability("X", "ArranqueIgneo", "Propulsão Flamejante", "Propulsão", "☄️", "Dash", { Cost = 28, Cooldown = 8, Damage = 5, Range = 46, Size = 7, Speed = 130, Push = 8, Status = "Queimadura" }),
			ability("C", "ChuteExplosivo", "Chute Explosivo", "Chute", "🦵", "Burst", { Cost = 40, Cooldown = 11, Damage = 11, CastTime = 0.34, HyperArmor = true, Range = 8, Size = 13, Push = 22, Status = "Queimadura", Breaks = true }),
			ability("V", "PilarFogo", "Coluna de Fogo", "Coluna", "🌋", "Burst", { Cost = 70, Cooldown = 24, Damage = 3.4, CastTime = 0.55, HyperArmor = true, Range = 22, Size = 14, Hits = 6, Interval = 0.22, Status = "Queimadura" }),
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
	{
		Id = "LaminaVentania", Name = "Lâmina da Ventania", Rarity = "Lendário", Chance = 1.5, KiMultiplier = 4.5, Weapon = "Espada",
		AuraColor = Color3.fromRGB(112, 226, 196), SecondaryColor = Color3.fromRGB(236, 255, 248), Element = "Vento",
		Abilities = {
			ability("Z", "CorteVeloz", "Corte Veloz", "Corte", "🗡️", "Dash", { Cost = 18, Cooldown = 4, Damage = 6.5, Range = 30, Size = 7, Speed = 190, Push = 4, Status = "Sangramento" }),
			ability("X", "InvestidaVento", "Investida do Vento", "Investida", "💨", "Dash", { Cost = 28, Cooldown = 7, Damage = 7, Range = 54, Size = 7, Speed = 150, Push = 12, HyperArmor = true }),
			ability("C", "DancaLaminas", "Sequência de Lâminas", "Lâminas", "⚔️", "Burst", { Cost = 42, Cooldown = 12, Damage = 1.7, CastTime = 0.18, HyperArmor = true, Range = 7, Size = 14, Hits = 8, Interval = 0.11, Push = 1, Status = "Sangramento" }),
			ability("V", "OndaLamina", "Onda de Energia", "Onda", "🌊", "Lane", { Cost = 85, Cooldown = 26, Damage = 26, CastTime = 0.75, HyperArmor = true, Range = 100, Size = 14, Speed = 190, Push = 20, Breaks = true }),
			ability("F", "ReflexoAco", "Reflexo de Aço", "Reflexo", "🌀", "Counter", { Cost = 38, Cooldown = 14, Damage = 9, Size = 18, Push = 14, Duration = 1.3, Status = "Atordoado" }),
		},
	},
	{
		Id = "CoracaoSombrio", Name = "Coração Sombrio", Rarity = "Mítico", Chance = 0.9, KiMultiplier = 7,
		AuraColor = Color3.fromRGB(206, 26, 48), SecondaryColor = Color3.fromRGB(70, 18, 60), Element = "Sombra",
		Abilities = {
			ability("Z", "CorteSombrio", "Corte Sombrio", "Corte", "🌘", "Lane", { Cost = 18, Cooldown = 4, Damage = 9, CastTime = 0.16, Range = 60, Size = 8, Speed = 170, Push = 6, Status = "Sangramento" }),
			ability("X", "ImpactoAmaldicoado", "Impacto Amaldiçoado", "Impacto", "👊", "Burst", { Cost = 28, Cooldown = 7, Damage = 12, CastTime = 0.26, HyperArmor = true, Range = 7, Size = 9, Push = 14, Status = "Atordoado" }),
			ability("C", "SequenciaDestrutiva", "Sequência Destrutiva", "Sequência", "💢", "Burst", { Cost = 45, Cooldown = 12, Damage = 1.9, CastTime = 0.15, HyperArmor = true, Range = 8, Size = 13, Hits = 9, Interval = 0.1, Push = 1 }),
			ability("V", "Ruptura", "Ruptura", "Ruptura", "🌑", "Burst", { Cost = 90, Cooldown = 28, Damage = 34, CastTime = 1.1, HyperArmor = true, Size = 34, Push = 32, Status = "Repulsao", Breaks = true }),
			ability("F", "PeleSombria", "Pele Sombria", "Pele", "🛡️", "Shield", { Cost = 40, Cooldown = 20, Damage = 6, Size = 18, Hits = 6, Duration = 5, Push = 16 }),
		},
	},
} :: { any }

--------------------------------------------------------------------------------
-- OS LUTADORES: um módulo por lutador em Modules.Lutadores. São livres (Free): todo jogador já tem, sem sorteio
--------------------------------------------------------------------------------
PowerConfig.Fighters = { "EcoJade", "FioCobre", "PenaPrata", "MilLaminas", "BarroVivo", "LanternaFesta", "PunhoCometa", "TintaViva" }
local fighterAwake: { [string]: { Ability } } = {}
local fighterTexts: { [string]: string } = {}
for _, id in ipairs(PowerConfig.Fighters) do
	local f = (require :: any)(script.Parent:WaitForChild("Lutadores"):WaitForChild(id))(ability)
	f.Free, f.Chance, f.KiMultiplier = true, 0, 1
	fighterAwake[id] = f.Awake
	for skill, text in pairs(f.Texts) do
		fighterTexts[skill] = text
	end
	table.insert(PowerConfig.Powers, f)
end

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
	InfinitoCeleste = { Element = "Energia", Abilities = {
		ability("C", "Deslocamento", "Deslocamento", "Deslocar", "💨", "Blink", { Cost = 26, Cooldown = 6, Damage = 8, CastTime = 0, Range = 60, Size = 8 }), shield("EscudoInfinito", "Barreira Celeste") } },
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

-- as especiais do Despertar: mesma tecla, mas só valem com o poder desperto
local awakeSlot: { [string]: { [string]: Ability } } = {}
local awakeLists = require(script.Parent:WaitForChild("Habilidades"):WaitForChild("Despertar"))(ability)
for id, list in pairs(fighterAwake) do
	awakeLists[id] = list
end
for id, list in pairs(awakeLists) do
	awakeSlot[id] = {}
	for _, a in ipairs(list) do
		a.Awake = true
		awakeSlot[id][a.Slot] = a
		byId[id][a.Id] = a
	end
end
PowerConfig.AwakeKits = awakeSlot

function PowerConfig.kit(powerId: any): Kit?
	return if type(powerId) == "string" then kits[powerId] else nil
end
-- `awake` = com o poder desperto, a especial entra no lugar da normal
function PowerConfig.slot(powerId: any, slot: string, awake: boolean?): Ability?
	local special = if awake and type(powerId) == "string" then awakeSlot[powerId] else nil
	if special and special[slot] then
		return special[slot]
	end
	local list = if type(powerId) == "string" then bySlot[powerId] else nil
	return list and list[slot]
end
-- esta habilidade pode ser usada agora? A normal some no Despertar e a especial só existe nele
function PowerConfig.allowed(powerId: string, a: Ability, awake: boolean): boolean
	return PowerConfig.slot(powerId, a.Slot, awake) == a
end

-- frase da habilidade e os números dela, sempre tirados da própria configuração
local Textos = require(script.Parent:WaitForChild("Habilidades"):WaitForChild("Textos"))
local FORMS: { [string]: string } = {
	Bolt = "Dispara projéteis que explodem ao acertar.", Dash = "Avança acertando quem estiver no caminho.", Blink = "Some e reaparece à frente, acertando o caminho.",
	Burst = "Acerta todos dentro da área.", Lane = "Uma onda que corre reto pelo chão.", Cone = "Acerta em leque tudo o que está à frente.",
	Chain = "Um raio que salta de inimigo em inimigo.", Strikes = "Golpes que caem do céu sobre os inimigos.", Orb = "Carrega uma esfera e a lança para explodir.",
	Fly = "Voa por alguns segundos.", Shield = "Segura golpes; se quebrar, estoura em volta.", Counter = "O primeiro golpe recebido volta contra quem bateu.",
}
function PowerConfig.describe(a: Ability): (string, string)
	local facts = {}
	if a.Damage > 0 then
		table.insert(facts, if a.Hits > 1 and a.Shape ~= "Shield" then string.format("Dano %gx por acerto, %d acertos", a.Damage, a.Hits) else string.format("Dano %gx", a.Damage))
	end
	table.insert(facts, string.format("Recarga %g s", a.Cooldown))
	if a.Range > 0 or a.Shape == "Burst" then
		table.insert(facts, string.format("Alcance %d", math.floor(math.max(a.Range + (if a.Shape == "Burst" then a.Size else 0), 1))))
	end
	if a.Breaks then
		table.insert(facts, "Quebra a guarda")
	end
	return Textos[a.Id] or fighterTexts[a.Id] or FORMS[a.Shape] or "", table.concat(facts, "  ·  ")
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
			Id = p.Id, Name = p.Name, Rarity = p.Rarity, Chance = p.Chance, KiMultiplier = p.KiMultiplier, AuraColor = p.AuraColor, SecondaryColor = p.SecondaryColor, Weapon = p.Weapon, Free = p.Free, Style = p.Style,
			SkillName = z.Name, SkillCooldown = z.Cooldown, SkillDamageMultiplier = z.Damage, SkillRadius = z.Size,
			UltimateName = v.Name, UltimateCooldown = v.Cooldown, UltimateDamageMultiplier = v.Damage, UltimateLength = math.max(v.Range, v.Size), UltimateWidth = v.Size,
		})
	end
	return list
end

return PowerConfig
