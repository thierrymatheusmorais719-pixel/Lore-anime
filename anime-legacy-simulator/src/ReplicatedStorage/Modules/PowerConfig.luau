--!strict
-- PowerConfig (ModuleScript) — ReplicatedStorage > Modules > PowerConfig
-- Habilidades dos poderes por TECLA: Z (rápida), X (movimento), C (área), V (suprema) e F (utilitária).
-- PARA CRIAR UM LUTADOR NOVO: um bloco em `novos` (Base = o jeito de lutar no clique, de EstilosLuta), o Id na lista logo depois dele e o desenho em LutasMarcas.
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
--   Surra    avança até o inimigo mais perto à frente (Range), lança, bate Hits vezes no ar e crava no chão num raio de Size
--   Coreo    golpe coreografado: o corpo segue `Passos` e acerta nas `Batidas` (ver o módulo Coreo); `Bencao` = fortalece quem usa por um tempo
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
	Corre: { Time: number, Touch: number }?, -- em Dash: em vez de avançar em linha reta, a pessoa corre por `Time` segundos para onde quiser (Speed = studs/s) e o golpe estoura no primeiro alvo a `Touch` studs
	Boca: { From: number, Range: number, Speed: number }?, -- em Orb: com o guardião em campo sai da boca dele, passa por cima de quem está perto (acertando) e só estoura entre From e Range (From maior que o Range normal)
	Cheia: number?, -- segundos segurando até a carga cheia (o normal é CargaConfig.Full)
	Esfera: number?, -- quantas vezes a esfera desenhada cresce com a carga cheia
	Cresce: number?, -- quanto a carga cheia soma ao raio do golpe (3 = quatro vezes); o normal é CargaConfig.Size
	Queda: { Wait: number, Range: number, Size: number, Share: number }?, -- em Lane: `Wait` segundos depois de sair, o golpe cai a `Range` studs num raio de `Size`, com `Share` vezes o dano
	Firma: number?, -- em Lane e Burst: segundos plantado no lugar depois de soltar (o feixe sai das mãos)
	Esmaga: { Wait: number, Size: number, Share: number }?, -- em Lane: para no primeiro que pega e, `Wait` segundos depois, esmaga ali num raio de `Size`, com `Share` vezes o dano
	Prende: boolean?, -- em Burst: quem está na área fica preso até a última pancada
	Fecha: { Share: number, Push: number }?, -- em Burst e Surra: a última pancada, com `Share` vezes o dano e outro empurrão
	Cena: { After: number, Evade: boolean?, Rivals: number? }?, -- em Burst e Strikes: cena longa (CastTime até bater + After); quem está na área fica preso até a batida (outro jogador, só nos últimos `Rivals` segundos). Evade = quem usa não apanha durante a cena
	Reto: boolean?, -- em Burst: em vez de em volta, bate numa faixa reta de Range studs para a frente, Size para cada lado
	Gigante: boolean?, -- em Burst: chama o Vigia da Tempestade (GameConfig.Vigia) e bate em tudo da frente dele até a ponta das lâminas
	Preso: number?, -- no domínio: segundos em que outro jogador fica preso (sem isto, o tempo todo)
	Dominio: boolean?, -- em Burst: cúpula de Duration segundos que prende quem está dentro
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
PowerConfig.Fighters = {} :: { string } -- a ordem em que aparecem; cheia mais abaixo
local novos: any = {
Vendaval={Id="Vendaval", Bare=true, Name="Naruto", Despertar="Chakra Desperto", Base="EcoJade",Index=1, Element="Vento", Rarity="Raro", Symbol="folha", Sound="Vento", AuraColor=Color3.fromHex("ff9624"),SecondaryColor=Color3.fromHex("fff2ac"),Style={"Mobilidade · Vento","Ctrl · Chakra Desperto. Concentre energia na mão e combine golpes com cópias."},
Abilities={
ability("Z","VendavalBaseZ","Rasengan","Rasengan","✹","Dash",{Cost=18,Cooldown=5,Damage=9,CastTime=0.4,Range=39,Size=9,Speed=50,Segura=true,Corre={Time=5,Touch=5},Hits=1,Duration=0,Interval=0.09,Push=14,HyperArmor=true,Breaks=false,Marca=1}),
ability("X","VendavalBaseX","Jutsu Clones das Sombras","Clones","✹","Burst",{Cost=28,Cooldown=8,Damage=2,CastTime=0.42,Range=7,Size=11,Speed=110,Hits=5,Duration=0,Interval=0.15,Push=1,HyperArmor=false,Breaks=false,Marca=1}),
ability("C","VendavalBaseC","Rasen Shuriken","Shuriken","✹","Orb",{Cost=45,Cooldown=13,Damage=6,CastTime=0.75,Range=95,Size=17,Speed=120,Hits=1,Cortes=6,Duration=0,Interval=0.12,Push=3,HyperArmor=true,Breaks=false,Marca=1,Status="Sangramento"}),
ability("V","VendavalBaseV","Jutsu Multiclones das Sombras","Multiclones","✹","Burst",{Cost=80,Cooldown=26,Damage=2.9,CastTime=0.95,Range=9,Size=24,Speed=148,Hits=10,Duration=0,Interval=0.13,Push=2,HyperArmor=true,Breaks=true,Marca=1}),
ability("F","VendavalBaseF","Jutsu de Substituição","Troca","⛨","Counter",{Cost=38,Cooldown=17,Damage=7,CastTime=0.15,Range=0,Size=16,Speed=95,Hits=1,Duration=1.4,Interval=0.09,Push=8,HyperArmor=false,Breaks=false,Marca=1})}, Awake={
ability("Z","VendavalAltaZ","Rasengan Gigante","Gigante","☀","Orb",{Cost=18,Cooldown=3.5,Damage=8,CastTime=0.4,Range=82,Size=19,Speed=127,Hits=1,Duration=0,Interval=0.09,Push=12,HyperArmor=true,Breaks=false,Marca=1}),
ability("X","VendavalAltaX","Barragem de Clones","Barragem","✹","Burst",{Cost=28,Cooldown=6,Damage=2.2,CastTime=0.4,Range=7,Size=12,Speed=122,Hits=6,Duration=0,Interval=0.13,Push=1,HyperArmor=false,Breaks=false,Marca=1}),
ability("C","VendavalAltaC","Rasengan Duplo","Duplo","➤","Dash",{Cost=40,Cooldown=10,Damage=15,CastTime=0.14,Range=39,Size=10,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=1,Status="Sangramento"}),
ability("V","VendavalAltaV","Chuva de Rasengans","Chuva","✹","Burst",{Cost=80,Cooldown=25,Damage=4.2,CastTime=1.15,Range=9,Size=32,Speed=122,Hits=8,Duration=0,Interval=0.13,Push=4,HyperArmor=true,Breaks=true,Marca=1,Status="Sangramento"}),
ability("F","VendavalAltaF","Revide dos Clones","Revide","↺","Counter",{Cost=38,Cooldown=16,Damage=10,CastTime=0.15,Range=0,Size=21,Speed=107,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=1})}, Texts={VendavalBaseZ="A esfera de vento gira na palma: corra com ela para onde quiser por 5 segundos. Estoura no primeiro inimigo ou parede que tocar.",VendavalBaseX="Cinco clones correm de todos os lados, cada um com um golpe.",VendavalBaseC="Um disco de vento que voa, abre uma cúpula e continua cortando lá dentro.",VendavalBaseV="Uma multidão de clones cerca a área e ataca em ondas.",VendavalBaseF="O próximo golpe acerta um tronco no seu lugar, e você revida.",VendavalAltaZ="Uma esfera enorme cresce acima da cabeça e é atirada.",VendavalAltaX="Os clones chutam para o alto, um atrás do outro, e o último desce.",VendavalAltaC="Avança com uma esfera em cada mão e um clone de cada lado.",VendavalAltaV="Os clones saltam para o céu e caem, cada um com uma esfera.",VendavalAltaF="O golpe defendido estoura em clones que saem socando."}},
ArcoVoltaico={Id="ArcoVoltaico", Bare=true, Saque=true, Name="Sasuke", Despertar="Poder Ocular", Base="FioCobre",Index=2, Element="Raio", Rarity="Raro", Symbol="bobina", Sound="Raio", AuraColor=Color3.fromHex("6958fa"),SecondaryColor=Color3.fromHex("b7faff"),Style={"Descarga · Raio","Ctrl · Poder Ocular. Una descargas, chamas e deslocamento."},
Abilities={
ability("Z","ArcoVoltaicoBaseZ","Chidori","Chidori","➤","Dash",{Cost=18,Cooldown=6,Damage=10,CastTime=0.45,Range=39,Size=9,Speed=54,Hits=1,Duration=0,Interval=0.09,Push=20,HyperArmor=false,Breaks=false,Marca=2,Segura=true,Status="Eletrificado",Corre={Time=4,Touch=5}}),
ability("X","ArcoVoltaicoBaseX","Fireball","Fireball","☀","Orb",{Cost=28,Cooldown=7,Damage=9,CastTime=0.85,Range=82,Size=17,Speed=115,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=2,Status="Queimadura"}),
ability("C","ArcoVoltaicoBaseC","Lightning Combo","Lightning","✹","Burst",{Cost=40,Cooldown=11,Damage=2.6,CastTime=0.43,Range=4,Size=10,Speed=110,Hits=5,Duration=0,Interval=0.13,Push=1,HyperArmor=true,Breaks=false,Marca=2,Status="Eletrificado"}),
ability("V","ArcoVoltaicoBaseV","Shadow Step","Shadow","✦","Blink",{Cost=80,Cooldown=26,Damage=28,CastTime=0.16,Range=32,Size=11,Speed=100,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=2,Status="Eletrificado"}),
ability("F","ArcoVoltaicoBaseF","Retorno","Retorno","↺","Counter",{Cost=38,Cooldown=17,Damage=9,CastTime=0.15,Range=0,Size=19,Speed=95,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=2})}, Awake={
ability("Z","ArcoVoltaicoAltaZ","Lightning Spear","Lightning","⚔","Lane",{Cost=18,Cooldown=3,Damage=7,CastTime=0.21,Range=68,Size=11,Speed=154,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=2}),
ability("X","ArcoVoltaicoAltaX","Infernal Flames","Infernal","☀","Orb",{Cost=28,Cooldown=6,Damage=11,CastTime=0.3,Range=82,Size=19,Speed=127,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=2,Status="Queimadura"}),
ability("C","ArcoVoltaicoAltaC","Spectral Warrior","Spectral","✹","Burst",{Cost=40,Cooldown=11,Damage=8,CastTime=0.9,Range=284,Size=18,Gigante=true,Speed=122,Hits=2,Duration=0,Interval=0.62,Push=9,HyperArmor=true,Breaks=false,Marca=2,Status="Eletrificado"}),
ability("V","ArcoVoltaicoAltaV","Final Lightning Strike","Final","☄","Strikes",{Cost=80,Cooldown=45,Damage=62,CastTime=20,Cena={After=2.4,Evade=true,Rivals=3.5},Range=34,Size=34,Speed=122,Hits=1,Duration=0,Interval=0.14,Push=26,HyperArmor=true,Breaks=true,Marca=2,Status="Eletrificado"}),
ability("F","ArcoVoltaicoAltaF","Gaiola de luz","Gaiola","⛨","Shield",{Cost=38,Cooldown=16,Damage=6,CastTime=0.15,Range=0,Size=18,Speed=107,Hits=5,Duration=5,Interval=0.09,Push=2,HyperArmor=false,Breaks=false,Marca=2})}, Texts={ArcoVoltaicoBaseZ="Junta os raios na mão e corre com eles: você guia a corrida por 4 segundos e o golpe explode no primeiro alvo que tocar. Segure a tecla para carregar.",ArcoVoltaicoBaseX="Faz os sinais de mão e sopra uma bola de fogo que explode.",ArcoVoltaicoBaseC="Bate a mão no chão e solta a corrente em volta: 5 descargas.",ArcoVoltaicoBaseV="Some e aparece do outro lado, com a espada: quem ficou no caminho é cortado.",ArcoVoltaicoBaseF="Devolve um ataque durante a guarda.",ArcoVoltaicoAltaZ="Os raios da mão viram uma lança comprida que atravessa todos na frente.",ArcoVoltaicoAltaX="Dispara um núcleo explosivo.",ArcoVoltaicoAltaC="Precisa dos olhos acesos (tecla Y). Ergue um guardião alado de 90 metros que fica em campo por 2 minutos e meio. Ele chega de mãos vazias: clique para socar, 7 puxa ou guarda as katanas das asas; C de novo crava as duas lâminas.",ArcoVoltaicoAltaV="O céu fecha, as nuvens se abrem e o Kirin desce lá do alto. A cena dura 20 segundos e acaba numa explosão de energia.",ArcoVoltaicoAltaF="Ergue uma barreira temporária."}},
Umbral={Id="Umbral", Loja=true, Name="Ichigo", Despertar="Bankai", Base="PenaPrata",Index=3, Element="Sombra", Rarity="Raro", Symbol="pena", Sound="Lamina", Weapon="Espada",AuraColor=Color3.fromHex("ef122d"),SecondaryColor=Color3.fromHex("ffb8a3"),CorNormal={Color3.fromHex("1e76ff"),Color3.fromHex("cef2ff")},Style={"Espada · Energia azul","Ctrl · Bankai. Getsuga rubro, grito e Cero."},
Abilities={
ability("Z","UmbralBaseZ","Getsuga Tensho","Getsuga","⚔","Lane",{Cost=18,Cooldown=4,Damage=8,CastTime=0.98,Firma=0.27,Range=75,Size=7,Speed=190,Hits=1,Duration=0,Interval=0.09,Push=20,HyperArmor=false,Breaks=false,Marca=3}),
ability("X","UmbralBaseX","Zangetsu Combo","Combo","✹","Burst",{Cost=28,Cooldown=9,Damage=1.5,CastTime=0.4,Firma=1.5,Fecha={Share=2.6,Push=18},Range=4,Size=12,Speed=110,Hits=6,Duration=0,Interval=0.24,Push=1,HyperArmor=true,Breaks=false,Marca=3}),
ability("C","UmbralBaseC","Flash Step","Flash","✦","Blink",{Cost=28,Cooldown=7,Damage=9,CastTime=0.16,Range=32,Size=11,Speed=100,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=3}),
ability("V","UmbralBaseV","Great Getsuga","Getsuga","☄","Lane",{Cost=80,Cooldown=26,Damage=30,CastTime=1.6,Firma=0.5,Range=130,Size=16,Speed=170,Hits=1,Duration=0,Interval=0.09,Push=30,HyperArmor=true,Breaks=true,Marca=3}),
ability("F","UmbralBaseF","Zangetsu Guard","Guarda","↺","Counter",{Cost=38,Cooldown=17,Damage=9,CastTime=0.15,Range=0,Size=19,Speed=95,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=3})}, Awake={
ability("Z","UmbralAltaZ","Getsuga","Getsuga","⚔","Lane",{Cost=18,Cooldown=3,Damage=10,CastTime=0.98,Firma=0.27,Range=75,Size=7,Speed=300,Hits=1,Duration=0,Interval=0.09,Push=24,HyperArmor=true,Breaks=false,Marca=3}),
ability("X","UmbralAltaX","Scream","Scream","✹","Burst",{Cost=28,Cooldown=9,Damage=1.1,CastTime=1.15,Firma=2.6,Fecha={Share=1.5,Push=18},Range=0,Size=20,Speed=110,Hits=12,Duration=0,Interval=0.2,Push=1,HyperArmor=true,Breaks=false,Marca=3}),
ability("C","UmbralAltaC","Flash Assault","Flash","➤","Dash",{Cost=28,Cooldown=6,Damage=11,CastTime=0.14,Range=39,Size=10,Speed=160,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=3}),
ability("V","UmbralAltaV","Cero","Cero","☄","Burst",{Cost=80,Cooldown=25,Damage=2.7,CastTime=1.82,Firma=2.5,Fecha={Share=2,Push=36},Reto=true,Range=260,Size=12.5,Speed=110,Hits=12,Duration=0,Interval=0.2,Push=2,HyperArmor=true,Breaks=true,Marca=3}),
ability("F","UmbralAltaF","Manto lunar","Manto","⛨","Shield",{Cost=38,Cooldown=16,Damage=6,CastTime=0.15,Range=0,Size=18,Speed=107,Hits=5,Duration=5,Interval=0.09,Push=2,HyperArmor=false,Breaks=false,Marca=3})}, Texts={UmbralBaseZ="A espada acende, desce e solta uma lua de energia azul que corre rente ao chão.",UmbralBaseX="Gira a Zangetsu cortando tudo em volta, sobe a lâmina e termina com uma pancada que racha o chão.",UmbralBaseC="Some e aparece lá na frente. Os cortes só se abrem depois que ele já passou.",UmbralBaseV="Solta toda a pressão da energia, ergue as pedras do chão e corta com um Getsuga do tamanho de uma casa.",UmbralBaseF="Segura a lâmina larga na frente do corpo. Quem bater nela leva quatro luas azuis de volta.",UmbralAltaZ="Corta com a espada e solta uma onda rubra maior.",UmbralAltaX="Um grito que machuca tudo em volta sem parar e joga longe no fim.",UmbralAltaC="Avança atingindo alvos no trajeto.",UmbralAltaV="Junta a energia na frente do rosto e solta um raio ainda maior.",UmbralAltaF="Ergue uma barreira temporária."}},
Moncao={Id="Moncao", Loja=true, Name="Zoro", Despertar="Mestre das Espadas", Base="MilLaminas",Index=4, Element="Vento", Rarity="Raro", Symbol="espada", Sound="Lamina", Weapon="Espada",AuraColor=Color3.fromHex("27ce6b"),SecondaryColor=Color3.fromHex("dbff9d"),Style={"Lâminas · Vento","Ctrl · Mestre das Espadas. Gire as lâminas e avance cortando."},
Abilities={
ability("Z","MoncaoBaseZ","Triple Slash","Triple","✹","Burst",{Cost=18,Cooldown=4,Damage=2,CastTime=0.21,Range=4,Size=10,Speed=110,Hits=3,Duration=0,Interval=0.13,Push=1,HyperArmor=false,Breaks=false,Marca=4}),
ability("X","MoncaoBaseX","Tornado Blade","Tornado","✹","Burst",{Cost=28,Cooldown=7,Damage=9,CastTime=0.3,Range=4,Size=16,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=4}),
ability("C","MoncaoBaseC","Flying Slash","Flying","⚔","Lane",{Cost=40,Cooldown=11,Damage=13,CastTime=0.43,Range=68,Size=9,Speed=142,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=4,Status="Sangramento"}),
ability("V","MoncaoBaseV","Sword Rush","Sword","➤","Dash",{Cost=80,Cooldown=26,Damage=28,CastTime=0.14,Range=39,Size=8,Speed=148,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=4,Status="Sangramento"}),
ability("F","MoncaoBaseF","Guarda de ferro","Guarda","⛨","Shield",{Cost=38,Cooldown=17,Damage=5,CastTime=0.15,Range=0,Size=16,Speed=95,Hits=5,Duration=5,Interval=0.09,Push=2,HyperArmor=false,Breaks=false,Marca=4})}, Awake={
ability("Z","MoncaoAltaZ","Demon Slash","Demon","⚔","Lane",{Cost=18,Cooldown=3,Damage=7,CastTime=0.21,Range=68,Size=11,Speed=154,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=4}),
ability("X","MoncaoAltaX","Blade Cyclone","Blade","✹","Burst",{Cost=28,Cooldown=6,Damage=11,CastTime=0.3,Range=4,Size=18,Speed=122,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=4}),
ability("C","MoncaoAltaC","Supreme Sword Rush","Supreme","➤","Dash",{Cost=40,Cooldown=10,Damage=15,CastTime=0.14,Range=39,Size=10,Speed=160,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=4,Status="Sangramento"}),
ability("V","MoncaoAltaV","Final Three-Sword Strike","Final","✹","Burst",{Cost=80,Cooldown=25,Damage=10.67,CastTime=1.15,Range=4,Size=10,Speed=122,Hits=3,Duration=0,Interval=0.13,Push=1,HyperArmor=true,Breaks=true,Marca=4,Status="Sangramento"}),
ability("F","MoncaoAltaF","Rebote","Rebote","↺","Counter",{Cost=38,Cooldown=16,Damage=10,CastTime=0.15,Range=0,Size=21,Speed=107,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=4})}, Texts={MoncaoBaseZ="Sequência de 3 impactos na área frontal.",MoncaoBaseX="Libera uma onda de pressão ao redor.",MoncaoBaseC="Varre uma faixa à frente.",MoncaoBaseV="Avança atingindo alvos no trajeto.",MoncaoBaseF="Ergue uma barreira temporária.",MoncaoAltaZ="Varre uma faixa à frente.",MoncaoAltaX="Libera uma onda de pressão ao redor.",MoncaoAltaC="Avança atingindo alvos no trajeto.",MoncaoAltaV="Sequência de 3 impactos na área frontal.",MoncaoAltaF="Devolve um ataque durante a guarda."}},
MolaRubra={Id="MolaRubra", Loja=true, Name="Luffy", Despertar="Gear 5", Base="BarroVivo",Index=5, Element="Energia", Rarity="Raro", Symbol="treino", Sound="Slam", AuraColor=Color3.fromHex("ea303d"),SecondaryColor=Color3.fromHex("ffe7bf"),Style={"Alcance · Energia","Ctrl · Gear 5. Salte para esticar o chão e aterrisse para afundá-lo."},
Abilities={
ability("Z","MolaRubraBaseZ","Stretch Punch","Stretch","⚔","Lane",{Cost=18,Cooldown=4,Damage=6,CastTime=0.21,Range=68,Size=9,Speed=142,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=5}),
ability("X","MolaRubraBaseX","Rapid Fists","Rapid","✹","Burst",{Cost=28,Cooldown=7,Damage=1.8,CastTime=0.3,Range=4,Size=10,Speed=110,Hits=5,Duration=0,Interval=0.13,Push=1,HyperArmor=false,Breaks=false,Marca=5}),
ability("C","MolaRubraBaseC","Elastic Rush","Elastic","➤","Dash",{Cost=40,Cooldown=11,Damage=13,CastTime=0.14,Range=39,Size=8,Speed=148,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=5}),
ability("V","MolaRubraBaseV","Ground Smash","Ground","✹","Burst",{Cost=80,Cooldown=26,Damage=28,CastTime=1.15,Range=4,Size=34,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=5}),
ability("F","MolaRubraBaseF","Rebote","Rebote","↺","Counter",{Cost=38,Cooldown=17,Damage=9,CastTime=0.15,Range=0,Size=19,Speed=95,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=5})}, Awake={
ability("Z","MolaRubraAltaZ","Catavento","Catavento","✹","Lane",{Cost=18,Cooldown=5,Damage=5.5,Queda={Wait=1,Range=24,Size=19,Share=1.6},CastTime=0.5,Range=48,Size=9,Speed=320,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=5}),
ability("X","MolaRubraAltaX","Tempestade de Punhos","Tempestade","✹","Burst",{Cost=28,Cooldown=6,Damage=1.5,CastTime=0.34,Range=5,Size=11,Speed=122,Hits=8,Duration=0,Interval=0.1,Push=1,HyperArmor=false,Breaks=false,Marca=5}),
ability("C","MolaRubraAltaC","Estilingue","Estilingue","➤","Dash",{Cost=40,Cooldown=10,Damage=15,CastTime=0.24,Range=44,Size=11,Speed=165,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=5}),
ability("V","MolaRubraAltaV","Trovão Gigante","Trovão","⚔","Burst",{Cost=80,Cooldown=28,Damage=34,Cena={After=1.5},CastTime=4.3,Range=24,Size=26,Speed=154,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=5}),
ability("F","MolaRubraAltaF","Corpo de Nuvem","Nuvem","⛨","Shield",{Cost=38,Cooldown=16,Damage=6,CastTime=0.15,Range=0,Size=18,Speed=107,Hits=5,Duration=5,Interval=0.09,Push=2,HyperArmor=false,Breaks=false,Marca=5})}, Texts={MolaRubraBaseZ="Varre uma faixa à frente.",MolaRubraBaseX="Sequência de 5 impactos na área frontal.",MolaRubraBaseC="Avança atingindo alvos no trajeto.",MolaRubraBaseV="Libera uma onda de pressão ao redor.",MolaRubraBaseF="Devolve um ataque durante a guarda.",MolaRubraAltaZ="O braço gira como um cata-vento e solta um soco gigante; depois um pé enorme cai de dentro de uma nuvem.",MolaRubraAltaX="Uma nuvem abre na sua frente e dela saem punhos sem parar; o último golpe é com as duas mãos.",MolaRubraAltaC="As mãos agarram lá na frente e o corpo é atirado como um estilingue.",MolaRubraAltaV="Sobe numa nuvem, agarra um raio no céu e o crava no chão com o punho gigante.",MolaRubraAltaF="Nuvens giram em volta e seguram os golpes; quando quebram, os braços varrem tudo em volta."}},
RastroSolar={Id="RastroSolar", Loja=true, Name="Shinra", Despertar="Pressão da Morte", Base="EcoJade",Index=6, Element="Fogo", Rarity="Raro", Symbol="estrela5", Sound="Fogo", AuraColor=Color3.fromHex("ff4b14"),SecondaryColor=Color3.fromHex("ffff9d"),Style={"Chute aéreo · Fogo","Ctrl · Adolla Burst. Chutes com propulsão e voo."},
Abilities={
ability("Z","RastroSolarBaseZ","Chute a Jato","Jato","➤","Dash",{Cost=18,Cooldown=4,Damage=6.5,CastTime=0.16,Range=42,Size=9,Speed=150,Hits=1,Duration=0,Interval=0.09,Push=10,HyperArmor=false,Breaks=false,Marca=6,Status="Queimadura"}),
ability("X","RastroSolarBaseX","Perseguição em Brasa","Perseguição","✹","Surra",{Cost=30,Cooldown=8,Damage=1.7,CastTime=0.26,Range=34,Size=12,Speed=150,Hits=5,Duration=0,Interval=0.13,Push=0,Fecha={Share=2.4,Push=14},HyperArmor=true,Breaks=false,Marca=6,Status="Queimadura"}),
ability("C","RastroSolarBaseC","Subida Ardente","Subida","✹","Burst",{Cost=40,Cooldown=11,Damage=2.4,CastTime=0.45,Range=3,Size=14,Speed=110,Hits=4,Duration=0,Interval=0.12,Push=0,Fecha={Share=3,Push=18},Firma=0.4,HyperArmor=true,Breaks=false,Marca=6,Status="Queimadura"}),
ability("V","RastroSolarBaseV","Mergulho Infernal","Mergulho","✹","Burst",{Cost=80,Cooldown=26,Damage=29,CastTime=1.2,Range=6,Size=30,Speed=148,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=6,Status="Queimadura"}),
ability("F","RastroSolarBaseF","Ignição","Ignição","↑","Fly",{Cost=38,Cooldown=17,Damage=0,CastTime=0.15,Range=0,Size=10,Speed=73,Hits=1,Duration=6,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=6})}, Awake={
ability("Z","RastroSolarAltaZ","Rastro Azul","Rastro","➤","Dash",{Cost=18,Cooldown=3,Damage=8,CastTime=0.14,Range=50,Size=11,Speed=190,Hits=1,Duration=0,Interval=0.09,Push=10,HyperArmor=true,Breaks=false,Marca=6,Status="Queimadura"}),
ability("X","RastroSolarAltaX","Caçada Azul","Caçada","✹","Surra",{Cost=30,Cooldown=7,Damage=1.5,CastTime=0.22,Range=44,Size=14,Speed=190,Hits=9,Duration=0,Interval=0.1,Push=0,Fecha={Share=4,Push=18},HyperArmor=true,Breaks=false,Marca=6,Status="Queimadura"}),
ability("C","RastroSolarAltaC","Prece de Fogo","Prece","✹","Burst",{Cost=40,Cooldown=11,Damage=2.2,CastTime=0.6,Range=0,Size=20,Speed=112,Hits=6,Duration=0,Interval=0.13,Push=0,Pull=true,Fecha={Share=4.5,Push=20},Firma=0.7,HyperArmor=true,Breaks=true,Marca=6,Status="Queimadura"}),
ability("V","RastroSolarAltaV","Pressão da Morte","Pressão","✹","Burst",{Cost=80,Cooldown=26,Damage=34,CastTime=1.25,Range=6,Size=34,Speed=122,Hits=1,Duration=0,Interval=0.09,Push=30,HyperArmor=true,Breaks=true,Marca=6,Status="Queimadura"}),
ability("F","RastroSolarAltaF","Ascensão","Ascensão","↑","Fly",{Cost=38,Cooldown=16,Damage=0,CastTime=0.15,Range=0,Size=10,Speed=85,Hits=1,Duration=6,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=6})}, Texts={RastroSolarBaseZ="Os pés explodem em chamas: um chute que atravessa quem estiver na frente.", RastroSolarBaseX="Persegue o inimigo, joga ele para o alto e chuta cinco vezes no ar antes de cravar no chão.", RastroSolarBaseC="Gira num anel de fogo e sobe com um chute que lança todos em volta.", RastroSolarBaseV="Sobe em jato, mira e mergulha: a queda abre o chão em brasas.", RastroSolarBaseF="Os pés viram motores: voa por alguns segundos.", RastroSolarAltaZ="Tão rápido que só o risco azul aparece.", RastroSolarAltaX="Nove chutes azuis no ar, um de cada lado, e a queda.", RastroSolarAltaC="Junta o fogo de volta para o corpo, puxando todos, e solta uma coluna azul até o céu.", RastroSolarAltaV="O mundo escurece por um instante e a chama azul esmaga tudo em volta.", RastroSolarAltaF="Voa mais rápido, com chamas azuis nos pés."}},
Fornalha={Id="Fornalha", Loja=true, Name="Benimaru", Despertar="Rei das Chamas", Base="LanternaFesta",Index=7, Element="Fogo", Rarity="Raro", Symbol="lanternaPapel", Sound="Fogo", AuraColor=Color3.fromHex("db1424"),SecondaryColor=Color3.fromHex("ff9829"),Style={"Área · Fogo","Ctrl · Rei das Chamas. Palmas e erupções de fogo."},
Abilities={
ability("Z","FornalhaBaseZ","Crimson Strike","Crimson","◢","Cone",{Cost=18,Cooldown=4,Damage=6,CastTime=0.21,Range=32,Size=94,Speed=100,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=7}),
ability("X","FornalhaBaseX","Fire Wheel","Fire","✹","Burst",{Cost=28,Cooldown=7,Damage=9,CastTime=0.3,Range=4,Size=16,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=7,Status="Queimadura"}),
ability("C","FornalhaBaseC","Explosive Palm","Explosive","✹","Burst",{Cost=40,Cooldown=11,Damage=13,CastTime=0.43,Range=4,Size=16,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=7,Status="Queimadura"}),
ability("V","FornalhaBaseV","Flame Burst","Flame","☀","Orb",{Cost=80,Cooldown=26,Damage=28,CastTime=1.15,Range=124,Size=33,Speed=115,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=7,Status="Queimadura"}),
ability("F","FornalhaBaseF","Muralha quente","Muralha","⛨","Shield",{Cost=38,Cooldown=17,Damage=5,CastTime=0.15,Range=0,Size=16,Speed=95,Hits=5,Duration=5,Interval=0.09,Push=2,HyperArmor=false,Breaks=false,Marca=7})}, Awake={
ability("Z","FornalhaAltaZ","Crimson Moon","Crimson","☀","Orb",{Cost=18,Cooldown=3,Damage=7,CastTime=0.21,Range=82,Size=19,Speed=127,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=7}),
ability("X","FornalhaAltaX","Infernal Barrage","Infernal","☄","Strikes",{Cost=28,Cooldown=6,Damage=2.75,CastTime=0.3,Range=20,Size=21,Speed=122,Hits=4,Duration=0,Interval=0.14,Push=2,HyperArmor=false,Breaks=false,Marca=7}),
ability("C","FornalhaAltaC","Flame Dominion","Flame","✹","Burst",{Cost=40,Cooldown=10,Damage=15,CastTime=0.43,Range=4,Size=18,Speed=122,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=7,Status="Queimadura"}),
ability("V","FornalhaAltaV","Final Crimson Explosion","Final","✹","Burst",{Cost=80,Cooldown=25,Damage=32,CastTime=1.15,Range=4,Size=36,Speed=122,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=7,Status="Queimadura"}),
ability("F","FornalhaAltaF","Estouro","Estouro","↺","Counter",{Cost=38,Cooldown=16,Damage=10,CastTime=0.15,Range=0,Size=21,Speed=107,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=7})}, Texts={FornalhaBaseZ="Golpe amplo em leque.",FornalhaBaseX="Libera uma onda de pressão ao redor.",FornalhaBaseC="Libera uma onda de pressão ao redor.",FornalhaBaseV="Dispara um núcleo explosivo.",FornalhaBaseF="Ergue uma barreira temporária.",FornalhaAltaZ="Dispara um núcleo explosivo.",FornalhaAltaX="Bombardeia uma zona em sequência.",FornalhaAltaC="Libera uma onda de pressão ao redor.",FornalhaAltaV="Libera uma onda de pressão ao redor.",FornalhaAltaF="Devolve um ataque durante a guarda."}},
Zenite={Id="Zenite", Modelo="Goku", Name="Goku", Despertar="Transformação Suprema", Base="PunhoCometa",Index=8, Element="Energia", Rarity="Raro", Symbol="estrela5", Sound="Energia", AuraColor=Color3.fromHex("25baff"),SecondaryColor=Color3.fromHex("f5ffff"),Style={"Energia · Energia","Ctrl · Transformação Suprema. Reúna energia e canalize um feixe."},
Abilities={
ability("Z","ZeniteBaseZ","Energy Blast","Energy","✧","Bolt",{Cost=18,Cooldown=4,Damage=1.5,CastTime=0.21,Range=84,Size=6,Speed=145,Hits=4,Duration=0,Interval=0.09,Push=2,HyperArmor=false,Breaks=false,Marca=8}),
ability("X","ZeniteBaseX","Martial Arts Combo","Martial","✹","Burst",{Cost=28,Cooldown=7,Damage=1.8,CastTime=0.3,Range=4,Size=10,Speed=110,Hits=5,Duration=0,Interval=0.13,Push=1,HyperArmor=false,Breaks=false,Marca=8}),
ability("C","ZeniteBaseC","Instant Movement","Instant","✦","Blink",{Cost=40,Cooldown=11,Damage=13,CastTime=0.16,Range=32,Size=11,Speed=100,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=8}),
ability("V","ZeniteBaseV","Energy Wave","Energy","⚔","Lane",{Cost=80,Cooldown=26,Damage=28,CastTime=1.6,Firma=1.3,Range=108,Size=16,Speed=142,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=8}),
ability("F","ZeniteBaseF","Levitar","Levitar","↑","Fly",{Cost=38,Cooldown=17,Damage=0,CastTime=0.15,Range=0,Size=10,Speed=73,Hits=1,Duration=6,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=8})}, Awake={
ability("Z","ZeniteAltaZ","Ultimate Energy Wave","Ultimate","⚔","Lane",{Cost=18,Cooldown=3,Damage=7,CastTime=0.21,Range=68,Size=11,Speed=154,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=8}),
ability("X","ZeniteAltaX","Rapid Combat","Rapid","✹","Burst",{Cost=28,Cooldown=6,Damage=2.2,CastTime=0.3,Range=4,Size=10,Speed=122,Hits=5,Duration=0,Interval=0.13,Push=1,HyperArmor=false,Breaks=false,Marca=8}),
ability("C","ZeniteAltaC","Meteor Rush","Meteor","➤","Dash",{Cost=40,Cooldown=10,Damage=15,CastTime=0.14,Range=39,Size=10,Speed=160,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=8}),
ability("V","ZeniteAltaV","Final Energy Explosion","Final","✹","Burst",{Cost=80,Cooldown=25,Damage=32,CastTime=1.15,Range=4,Size=36,Speed=122,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=8}),
ability("F","ZeniteAltaF","Órbita livre","Órbita","↑","Fly",{Cost=38,Cooldown=16,Damage=0,CastTime=0.15,Range=0,Size=10,Speed=85,Hits=1,Duration=6,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=8})}, Texts={ZeniteBaseZ="Dispara uma sequência de projéteis.",ZeniteBaseX="Sequência de 5 impactos na área frontal.",ZeniteBaseC="Deslocamento instantâneo que atinge o trajeto.",ZeniteBaseV="Varre uma faixa à frente.",ZeniteBaseF="Ativa voo temporário.",ZeniteAltaZ="Varre uma faixa à frente.",ZeniteAltaX="Sequência de 5 impactos na área frontal.",ZeniteAltaC="Avança atingindo alvos no trajeto.",ZeniteAltaV="Libera uma onda de pressão ao redor.",ZeniteAltaF="Ativa voo temporário."}},
Estuario={Id="Estuario", Loja=true, Name="Tanjiro", Despertar="Dança Solar", Base="TintaViva",Index=9, Element="Gelo", Rarity="Raro", Symbol="carpa", Sound="Lamina", Weapon="Espada",AuraColor=Color3.fromHex("009ff8"),SecondaryColor=Color3.fromHex("c6ffff"),Style={"Duas fases · Gelo","Ctrl · Dança Solar. Troque água por fogo no despertar."},
Abilities={
ability("Z","EstuarioBaseZ","Water Slash","Water","⚔","Lane",{Cost=18,Cooldown=4,Damage=6,CastTime=0.21,Range=68,Size=9,Speed=142,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=9}),
ability("X","EstuarioBaseX","Flowing Dance","Flowing","➤","Dash",{Cost=28,Cooldown=7,Damage=9,CastTime=0.14,Range=39,Size=8,Speed=148,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=9}),
ability("C","EstuarioBaseC","Water Wheel","Water","✹","Burst",{Cost=40,Cooldown=11,Damage=13,CastTime=0.43,Range=4,Size=16,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=9}),
ability("V","EstuarioBaseV","Sword Dash","Sword","➤","Dash",{Cost=80,Cooldown=26,Damage=28,CastTime=0.14,Range=39,Size=8,Speed=148,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=9}),
ability("F","EstuarioBaseF","Espelho","Espelho","↺","Counter",{Cost=38,Cooldown=17,Damage=9,CastTime=0.15,Range=0,Size=19,Speed=95,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=9})}, Awake={
ability("Z","EstuarioAltaZ","Solar Slash","Solar","⚔","Lane",{Cost=18,Cooldown=3,Damage=7,CastTime=0.21,Range=68,Size=11,Speed=154,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=9}),
ability("X","EstuarioAltaX","Flame Dance","Flame","✹","Burst",{Cost=28,Cooldown=6,Damage=2.2,CastTime=0.3,Range=4,Size=10,Speed=122,Hits=5,Duration=0,Interval=0.13,Push=1,HyperArmor=false,Breaks=false,Marca=9,Status="Queimadura"}),
ability("C","EstuarioAltaC","Blazing Rush","Blazing","➤","Dash",{Cost=40,Cooldown=10,Damage=15,CastTime=0.14,Range=39,Size=10,Speed=160,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=9,Status="Queimadura"}),
ability("V","EstuarioAltaV","Final Sun Strike","Final","⚔","Lane",{Cost=80,Cooldown=25,Damage=32,CastTime=1.15,Range=108,Size=18,Speed=154,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=9,Status="Queimadura"}),
ability("F","EstuarioAltaF","Véu de vapor","Véu","⛨","Shield",{Cost=38,Cooldown=16,Damage=6,CastTime=0.15,Range=0,Size=18,Speed=107,Hits=5,Duration=5,Interval=0.09,Push=2,HyperArmor=false,Breaks=false,Marca=9})}, Texts={EstuarioBaseZ="Varre uma faixa à frente.",EstuarioBaseX="Avança atingindo alvos no trajeto.",EstuarioBaseC="Libera uma onda de pressão ao redor.",EstuarioBaseV="Avança atingindo alvos no trajeto.",EstuarioBaseF="Devolve um ataque durante a guarda.",EstuarioAltaZ="Varre uma faixa à frente.",EstuarioAltaX="Sequência de 5 impactos na área frontal.",EstuarioAltaC="Avança atingindo alvos no trajeto.",EstuarioAltaV="Varre uma faixa à frente.",EstuarioAltaF="Ergue uma barreira temporária."}},
Paralaxe={Id="Paralaxe", Bare=true, Name="Gojo", Despertar="Expansão Espacial", Base="FioCobre",Index=10, Element="Energia", Rarity="Raro", Symbol="bobina", Sound="Energia", AuraColor=Color3.fromHex("398fff"),SecondaryColor=Color3.fromHex("e2faff"),Style={"Espaço · Energia","Ctrl · Expansão Espacial. Alterne atração e repulsão antes de abrir o domínio."},
Abilities={
ability("Z","ParalaxeBaseZ","Blue","Blue","✹","Burst",{Cost=18,Cooldown=4,Damage=6,CastTime=0.21,Range=18,Size=19,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=0,HyperArmor=false,Breaks=false,Marca=10,Pull=true,Arrasta=true,Arrasa=1}),
ability("X","ParalaxeBaseX","Red","Red","✹","Burst",{Cost=28,Cooldown=7,Damage=9,CastTime=0.3,Range=4,Size=16,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=32,HyperArmor=false,Breaks=false,Marca=10,Arrasa=1}),
ability("C","ParalaxeBaseC","Infinity Defense","Infinity","⛨","Shield",{Cost=40,Cooldown=11,Damage=13,CastTime=0.43,Range=0,Size=16,Speed=95,Hits=5,Duration=5,Interval=0.09,Push=2,HyperArmor=true,Breaks=false,Marca=10}),
ability("V","ParalaxeBaseV","Spatial Rush","Spatial","➤","Dash",{Cost=80,Cooldown=26,Damage=28,CastTime=0.14,Range=39,Size=8,Speed=148,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=10}),
ability("F","ParalaxeBaseF","Reflexo","Reflexo","↺","Counter",{Cost=38,Cooldown=17,Damage=9,CastTime=0.15,Range=0,Size=19,Speed=95,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=10})}, Awake={
ability("Z","ParalaxeAltaZ","Maximum Blue","Maximum","✹","Burst",{Cost=18,Cooldown=3,Damage=7,CastTime=0.21,Range=18,Size=26,Speed=122,Hits=1,Duration=0,Interval=0.09,Push=0,HyperArmor=false,Breaks=false,Marca=10,Pull=true,Arrasta=true,Arrasa=1}),
ability("X","ParalaxeAltaX","Maximum Red","Maximum","✹","Burst",{Cost=28,Cooldown=6,Damage=11,CastTime=0.3,Range=4,Size=18,Speed=122,Hits=1,Duration=0,Interval=0.09,Push=42,HyperArmor=false,Breaks=false,Marca=10,Arrasa=1}),
ability("C","ParalaxeAltaC","Hollow Purple","Hollow","☀","Lane",{Cost=40,Cooldown=16,Damage=26,CastTime=2,Range=92,Size=13,Speed=80,Hits=1,Duration=0,Interval=0.09,Push=14,HyperArmor=true,Breaks=true,Marca=10,Arrasa=1}),
ability("V","ParalaxeAltaV","Infinite Domain","Infinite","✹","Burst",{Cost=80,Cooldown=25,Damage=4,CastTime=1.25,Range=0,Size=36,Speed=122,Hits=8,Duration=5,Interval=0.6,Push=0,HyperArmor=true,Breaks=true,Marca=10,Dominio=true}),
ability("F","ParalaxeAltaF","Reflexo maior","Reflexo","↺","Counter",{Cost=38,Cooldown=16,Damage=10,CastTime=0.15,Range=0,Size=21,Speed=107,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=10})}, Texts={ParalaxeBaseZ="Atrai os inimigos para o centro.",ParalaxeBaseX="Libera uma onda de pressão ao redor.",ParalaxeBaseC="Ergue uma barreira temporária.",ParalaxeBaseV="Avança atingindo alvos no trajeto.",ParalaxeBaseF="Devolve um ataque durante a guarda.",ParalaxeAltaZ="Atrai os inimigos para o centro.",ParalaxeAltaX="Libera uma onda de pressão ao redor.",ParalaxeAltaC="Junta o azul e o vermelho numa esfera roxa que apaga tudo no caminho.",ParalaxeAltaV="Expansão de domínio: por 5 segundos, quem está dentro fica preso e leva dano.",ParalaxeAltaF="Devolve um ataque durante a guarda."}},
Ruptura={Id="Ruptura", Loja=true, Name="Sukuna", Despertar="Rei das Maldições", Base="MilLaminas",Index=11, Element="Sombra", Rarity="Raro", Symbol="espada", Sound="Lamina",AuraColor=Color3.fromHex("bf1027"),SecondaryColor=Color3.fromHex("ff7862"),Style={"Cortes · Sombra","Ctrl · Rei das Maldições. Cortes de curta e longa distância com uma flecha de fogo."},
Abilities={
ability("Z","RupturaBaseZ","Dismantle","Dismantle","⚔","Lane",{Cost=18,Cooldown=4,Damage=6,CastTime=0.55,Range=68,Size=9,Speed=142,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=11,Firma=0.3}),
ability("X","RupturaBaseX","Cleave","Cleave","✹","Burst",{Cost=28,Cooldown=7,Damage=9,CastTime=0.45,Range=4,Size=16,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=11}),
ability("C","RupturaBaseC","Cursed Combo","Cursed","✹","Burst",{Cost=40,Cooldown=11,Damage=2.6,CastTime=0.43,Range=4,Size=10,Speed=110,Hits=5,Duration=0,Interval=0.13,Push=1,HyperArmor=true,Breaks=false,Marca=11}),
ability("V","RupturaBaseV","Flame Arrow","Flame","☀","Orb",{Cost=80,Cooldown=26,Damage=28,CastTime=1.15,Range=124,Size=33,Speed=115,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=11,Status="Queimadura"}),
ability("F","RupturaBaseF","Guarda","Guarda","⛨","Shield",{Cost=38,Cooldown=17,Damage=5,CastTime=0.15,Range=0,Size=16,Speed=95,Hits=5,Duration=5,Interval=0.09,Push=2,HyperArmor=false,Breaks=false,Marca=11})}, Awake={
ability("Z","RupturaAltaZ","Enhanced Cleave","Enhanced","⚔","Lane",{Cost=18,Cooldown=3,Damage=7,CastTime=0.35,Range=68,Size=11,Speed=154,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=11}),
ability("X","RupturaAltaX","Cursed Barrage","Cursed","✹","Burst",{Cost=28,Cooldown=6,Damage=2.2,CastTime=0.3,Range=4,Size=10,Speed=122,Hits=5,Duration=0,Interval=0.13,Push=1,HyperArmor=false,Breaks=false,Marca=11}),
ability("C","RupturaAltaC","Infernal Arrow","Infernal","☀","Orb",{Cost=40,Cooldown=10,Damage=15,CastTime=0.43,Range=82,Size=19,Speed=127,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=11,Status="Queimadura"}),
ability("V","RupturaAltaV","Malevolent Domain","Malevolent","✹","Burst",{Cost=80,Cooldown=75,Damage=1.2,CastTime=1.15,Range=0,Size=36,Speed=122,Hits=46,Duration=47,Interval=1,Push=0,HyperArmor=true,Breaks=true,Marca=11,Dominio=true,Preso=6}),
ability("F","RupturaAltaF","Guarda maior","Guarda","⛨","Shield",{Cost=38,Cooldown=16,Damage=6,CastTime=0.15,Range=0,Size=18,Speed=107,Hits=5,Duration=5,Interval=0.09,Push=2,HyperArmor=false,Breaks=false,Marca=11})}, Texts={RupturaBaseZ="Salta de costas e solta cortes que voam pela faixa à frente.",RupturaBaseX="Um corte abre tudo em volta.",RupturaBaseC="Cinco cortes seguidos na área frontal.",RupturaBaseV="Uma flecha de fogo que explode e queima.",RupturaBaseF="Ergue uma barreira temporária.",RupturaAltaZ="O corte maior atravessa a faixa à frente.",RupturaAltaX="Cinco cortes maiores na área frontal.",RupturaAltaC="Uma flecha de fogo rápida.",RupturaAltaV="Expansão de domínio: por 47 segundos, corta sem parar quem está dentro.",RupturaAltaF="Ergue uma barreira temporária."}},
Penumbra={Id="Penumbra", Loja=true, Name="Sung Jinwoo", Despertar="Monarca das Sombras", Base="TintaViva",Index=12, Element="Sombra", Rarity="Raro", Symbol="carpa", Sound="Sombra", AuraColor=Color3.fromHex("733ad9"),SecondaryColor=Color3.fromHex("c89cff"),Style={"Sombras · Sombra","Ctrl · Monarca das Sombras. Aproxime-se com uma investida e convoque sombras temporárias."},
Abilities={
ability("Z","PenumbraBaseZ","Shadow Slash","Shadow","⚔","Lane",{Cost=18,Cooldown=4,Damage=6,CastTime=0.21,Range=68,Size=9,Speed=142,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=12}),
ability("X","PenumbraBaseX","Assassin Rush","Assassin","➤","Dash",{Cost=28,Cooldown=7,Damage=9,CastTime=0.14,Range=39,Size=8,Speed=148,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=12}),
ability("C","PenumbraBaseC","Shadow Strike","Shadow","✦","Blink",{Cost=40,Cooldown=11,Damage=13,CastTime=0.16,Range=32,Size=11,Speed=100,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=12}),
ability("V","PenumbraBaseV","Dark Impact","Dark","✹","Burst",{Cost=80,Cooldown=26,Damage=28,CastTime=1.15,Range=4,Size=34,Speed=110,Hits=1,Duration=0,Interval=0.09,Push=26,HyperArmor=true,Breaks=true,Marca=12}),
ability("F","PenumbraBaseF","Parada","Parada","↺","Counter",{Cost=38,Cooldown=17,Damage=9,CastTime=0.15,Range=0,Size=19,Speed=95,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=12})}, Awake={
ability("Z","PenumbraAltaZ","Shadow Army","Shadow","✹","Burst",{Cost=18,Cooldown=3,Damage=1.4,CastTime=0.21,Range=4,Size=19,Speed=122,Hits=5,Duration=0,Interval=0.13,Push=1,HyperArmor=false,Breaks=false,Marca=12}),
ability("X","PenumbraAltaX","Monarch Rush","Monarch","➤","Dash",{Cost=28,Cooldown=6,Damage=11,CastTime=0.14,Range=39,Size=10,Speed=160,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=12}),
ability("C","PenumbraAltaC","Dark Dominion","Dark","✹","Burst",{Cost=40,Cooldown=10,Damage=15,CastTime=0.43,Range=4,Size=18,Speed=122,Hits=1,Duration=0,Interval=0.09,Push=9,HyperArmor=true,Breaks=false,Marca=12}),
ability("V","PenumbraAltaV","Final Shadow Assault","Final","☄","Strikes",{Cost=80,Cooldown=25,Damage=4,CastTime=1.15,Range=20,Size=34,Speed=122,Hits=8,Duration=0,Interval=0.14,Push=26,HyperArmor=true,Breaks=true,Marca=12}),
ability("F","PenumbraAltaF","Reverso","Reverso","↺","Counter",{Cost=38,Cooldown=16,Damage=10,CastTime=0.15,Range=0,Size=21,Speed=107,Hits=1,Duration=1.25,Interval=0.09,Push=9,HyperArmor=false,Breaks=false,Marca=12})}, Texts={PenumbraBaseZ="Varre uma faixa à frente.",PenumbraBaseX="Avança atingindo alvos no trajeto.",PenumbraBaseC="Deslocamento instantâneo que atinge o trajeto.",PenumbraBaseV="Libera uma onda de pressão ao redor.",PenumbraBaseF="Devolve um ataque durante a guarda.",PenumbraAltaZ="Sequência de 5 impactos na área frontal.",PenumbraAltaX="Avança atingindo alvos no trajeto.",PenumbraAltaC="Libera uma onda de pressão ao redor.",PenumbraAltaV="Bombardeia uma zona em sequência.",PenumbraAltaF="Devolve um ataque durante a guarda."}},
Trovoada={Id="Trovoada", Bare=true, Name="Kakashi", Despertar="Guardião Celeste", Base="FioCobre",Index=13, Element="Raio", Rarity="Raro", Symbol="bobina", Sound="Raio", AuraColor=Color3.fromHex("4aa8ff"),SecondaryColor=Color3.fromHex("d2f6ff"),Style={"Matilha · Raio","Ctrl · Guardião Celeste. Lobos de raio na frente e um guardião alado nas costas."},
Abilities={
ability("Z","TrovoadaBaseZ","Presa Elétrica","Presa","⚡","Dash",{Cost=18,Speed=160,Hits=1,Duration=0,Interval=0.1,Push=9,Marca=13,Cooldown=4,Damage=6,CastTime=0.12,Range=36,Size=8,Status="Eletrificado"}),
ability("X","TrovoadaBaseX","Matilha","Matilha","🐺","Bolt",{Cost=28,Speed=125,Hits=3,Duration=0,Interval=0.13,Push=3,Marca=13,Cooldown=7,Damage=2.8,CastTime=0.24,Range=76,Size=8}),
ability("C","TrovoadaBaseC","Bote da Fera","Bote","✦","Blink",{Cost=40,Speed=120,Hits=1,Duration=0,Interval=0.1,Push=9,Marca=13,Cooldown=11,Damage=13,CastTime=0.14,Range=36,Size=11,HyperArmor=true,Status="Atordoado"}),
ability("V","TrovoadaBaseV","Uivo da Tempestade","Uivo","🌩","Strikes",{Cost=80,Speed=120,Hits=8,Duration=0,Interval=0.13,Push=4,Marca=13,Cooldown=26,Damage=4,CastTime=0.9,Range=24,Size=30,HyperArmor=true,Breaks=true,Status="Eletrificado"}),
ability("F","TrovoadaBaseF","Contra-Trovão","Contra","↺","Counter",{Cost=38,Speed=120,Hits=1,Duration=1.25,Interval=0.1,Push=9,Marca=13,Cooldown=17,Damage=9,CastTime=0.15,Range=0,Size=19,Status="Atordoado"})}, Awake={
ability("Z","TrovoadaAltaZ","Caçada Celeste","Caçada","⚡","Lane",{Cost=18,Speed=150,Hits=1,Duration=0,Interval=0.1,Push=9,Marca=13,Cooldown=3,Damage=7,CastTime=0.2,Range=84,Size=13,Status="Eletrificado"}),
ability("X","TrovoadaAltaX","Matilha Celeste","Matilha","🐺","Bolt",{Cost=28,Speed=140,Hits=5,Duration=0,Interval=0.1,Push=3,Marca=13,Cooldown=6,Damage=2.5,CastTime=0.22,Range=90,Size=10}),
ability("C","TrovoadaAltaC","Rasante","Rasante","🪽","Dash",{Cost=40,Speed=170,Hits=1,Duration=0,Interval=0.1,Push=9,Marca=13,Cooldown=10,Damage=15,CastTime=0.14,Range=52,Size=13,HyperArmor=true}),
ability("V","TrovoadaAltaV","Juízo Alado","Juízo","🌩","Burst",{Cost=80,Speed=120,Hits=1,Duration=0,Interval=0.1,Push=28,Marca=13,Cooldown=25,Damage=33,CastTime=1.1,Range=26,Size=36,HyperArmor=true,Breaks=true,Status="Atordoado"}),
ability("F","TrovoadaAltaF","Contra-Tormenta","Contra","↺","Counter",{Cost=38,Speed=120,Hits=1,Duration=1.25,Interval=0.1,Push=9,Marca=13,Cooldown=16,Damage=10,CastTime=0.15,Range=0,Size=22,Status="Atordoado"})}, Texts={TrovoadaBaseZ="Avança com um lobo de raio que morde quem estiver no caminho.",TrovoadaBaseX="Três lobos de raio saem correndo e estouram no alvo.",TrovoadaBaseC="Some num raio e reaparece à frente, no meio da mordida.",TrovoadaBaseV="O uivo chama uma chuva de raios e lobos sobre a área.",TrovoadaBaseF="O primeiro golpe recebido volta em forma de raio.",TrovoadaAltaZ="Três lobos correm lado a lado e varrem uma faixa.",TrovoadaAltaX="Cinco lobos maiores caçam o alvo.",TrovoadaAltaC="O guardião abre as asas e atravessa o campo.",TrovoadaAltaV="As duas mãos do guardião descem junto com um raio só, enorme.",TrovoadaAltaF="Devolve o golpe com um raio em volta."}},
Miragem={Id="Miragem", Bare=true, Name="Shisui", Despertar="Guardião Esmeralda", Base="EcoJade",Index=14, Element="Vento", Rarity="Raro", Symbol="folha", Sound="Vento", AuraColor=Color3.fromHex("12c46a"),SecondaryColor=Color3.fromHex("b8ffd9"),Style={"Velocidade · Jade","Ctrl · Guardião Esmeralda. Some, corta e fura antes de o rival virar."},
Abilities={
ability("Z","MiragemBaseZ","Passo de Jade","Passo","💨","Blink",{Cost=18,Speed=120,Hits=1,Duration=0,Interval=0.1,Push=9,Marca=14,Cooldown=3.6,Damage=6,CastTime=0.05,Range=34,Size=8,Status="Sangramento"}),
ability("X","MiragemBaseX","Corte Miragem","Miragem","⚔","Burst",{Cost=28,Speed=120,Hits=5,Duration=0,Interval=0.11,Push=1,Marca=14,Cooldown=7,Damage=1.9,CastTime=0.24,Range=5,Size=11}),
ability("C","MiragemBaseC","Folhas Cortantes","Folhas","🍃","Bolt",{Cost=40,Speed=165,Hits=5,Duration=0,Interval=0.08,Push=2,Marca=14,Cooldown=10,Damage=2.8,CastTime=0.2,Range=80,Size=7,Status="Sangramento"}),
ability("V","MiragemBaseV","Broca de Jade","Broca","🌀","Lane",{Cost=80,Speed=165,Hits=1,Duration=0,Interval=0.1,Push=24,Marca=14,Cooldown=26,Damage=28,CastTime=0.85,Range=96,Size=15,HyperArmor=true,Breaks=true}),
ability("F","MiragemBaseF","Reflexo de Jade","Reflexo","↺","Counter",{Cost=38,Speed=120,Hits=1,Duration=1.25,Interval=0.1,Push=9,Marca=14,Cooldown=17,Damage=9,CastTime=0.12,Range=0,Size=19})}, Awake={
ability("Z","MiragemAltaZ","Passo Esmeralda","Passo","💨","Blink",{Cost=18,Speed=120,Hits=1,Duration=0,Interval=0.1,Push=9,Marca=14,Cooldown=2.8,Damage=7,CastTime=0.05,Range=44,Size=11,Status="Sangramento"}),
ability("X","MiragemAltaX","Cem Miragens","Miragens","⚔","Burst",{Cost=28,Speed=120,Hits=7,Duration=0,Interval=0.1,Push=1,Marca=14,Cooldown=6,Damage=2,CastTime=0.22,Range=6,Size=16,HyperArmor=true}),
ability("C","MiragemAltaC","Agulhas do Guardião","Agulhas","📌","Bolt",{Cost=40,Speed=190,Hits=8,Duration=0,Interval=0.07,Push=2,Marca=14,Cooldown=10,Damage=2.1,CastTime=0.45,Range=100,Size=9,HyperArmor=true,Status="Sangramento"}),
ability("V","MiragemAltaV","Lança Esmeralda","Lança","🌀","Lane",{Cost=80,Speed=175,Hits=1,Duration=0,Interval=0.1,Push=28,Marca=14,Cooldown=25,Damage=33,CastTime=1,Range=120,Size=21,HyperArmor=true,Breaks=true}),
ability("F","MiragemAltaF","Casulo de Jade","Casulo","⛨","Shield",{Cost=38,Speed=120,Hits=5,Duration=5,Interval=0.1,Push=4,Marca=14,Cooldown=16,Damage=6,CastTime=0.15,Range=0,Size=18})}, Texts={MiragemBaseZ="Some e reaparece à frente, cortando no caminho.",MiragemBaseX="Cinco cortes seguidos, cada um de um lado.",MiragemBaseC="Cinco folhas afiadas abrem e fecham no alvo.",MiragemBaseV="Uma broca de vento e jade que fura tudo em linha reta.",MiragemBaseF="O golpe acerta só a miragem, e a resposta vem por trás.",MiragemAltaZ="Um passo mais longo, com cortes mais largos.",MiragemAltaX="Sete cortes em volta quase ao mesmo tempo.",MiragemAltaC="O peito do guardião se abre e dispara oito agulhas de jade.",MiragemAltaV="O guardião crava a lança, e a broca atravessa o campo.",MiragemAltaF="Folhas giram em volta e seguram os golpes."}},
Corvos={Id="Corvos", Bare=true, Name="Ituchi", Despertar="Guardião Rubro", Base="PenaPrata",Index=15, Element="Fogo", Rarity="Raro", Symbol="pena", Sound="Fogo", AuraColor=Color3.fromHex("e8321c"),SecondaryColor=Color3.fromHex("ffb866"),Style={"Corvos · Fogo rubro","Ctrl · Guardião Rubro. Corvos que cegam, fogo que fica e a espada do guardião."},
Abilities={
ability("Z","CorvosBaseZ","Bando Negro","Bando","🐦","Bolt",{Cost=18,Speed=130,Hits=5,Duration=0,Interval=0.08,Push=1,Marca=15,Cooldown=4,Damage=1.7,CastTime=0.18,Range=78,Size=6}),
ability("X","CorvosBaseX","Asa Negra","Asa","✦","Blink",{Cost=28,Speed=120,Hits=1,Duration=0,Interval=0.1,Push=9,Marca=15,Cooldown=7,Damage=9,CastTime=0.1,Range=36,Size=9}),
ability("C","CorvosBaseC","Sopro Rubro","Sopro","🔥","Cone",{Cost=40,Speed=120,Hits=1,Duration=0,Interval=0.1,Push=10,Marca=15,Cooldown=11,Damage=13,CastTime=0.4,Range=42,Size=110,HyperArmor=true,Status="Queimadura"}),
ability("V","CorvosBaseV","Redemoinho de Corvos","Redemoinho","🌪","Orb",{Cost=80,Speed=112,Hits=1,Duration=0,Interval=0.1,Push=24,Marca=15,Cooldown=26,Damage=28,CastTime=1.05,Range=118,Size=32,HyperArmor=true,Breaks=true,Status="Queimadura"}),
ability("F","CorvosBaseF","Véu de Penas","Véu","↺","Counter",{Cost=38,Speed=120,Hits=1,Duration=1.25,Interval=0.1,Push=9,Marca=15,Cooldown=17,Damage=9,CastTime=0.15,Range=0,Size=19,Status="Queimadura"})}, Awake={
ability("Z","CorvosAltaZ","Corte Rubro","Corte","⚔","Lane",{Cost=18,Speed=150,Hits=1,Duration=0,Interval=0.1,Push=9,Marca=15,Cooldown=3,Damage=7,CastTime=0.2,Range=80,Size=13,Status="Queimadura"}),
ability("X","CorvosAltaX","Revoada","Revoada","🐦","Dash",{Cost=28,Speed=155,Hits=1,Duration=0,Interval=0.1,Push=9,Marca=15,Cooldown=6,Damage=11,CastTime=0.14,Range=44,Size=11}),
ability("C","CorvosAltaC","Espiral Rubra","Espiral","🌀","Burst",{Cost=40,Speed=120,Hits=1,Duration=0,Interval=0.1,Push=14,Marca=15,Cooldown=10,Damage=15,CastTime=0.42,Range=4,Size=20,HyperArmor=true,Status="Queimadura"}),
ability("V","CorvosAltaV","Noite dos Corvos","Noite","🌑","Strikes",{Cost=80,Speed=120,Hits=8,Duration=0,Interval=0.14,Push=4,Marca=15,Cooldown=25,Damage=4.2,CastTime=1.05,Range=24,Size=36,HyperArmor=true,Breaks=true,Status="Queimadura"}),
ability("F","CorvosAltaF","Escudo Rubro","Escudo","⛨","Shield",{Cost=38,Speed=120,Hits=5,Duration=5,Interval=0.1,Push=6,Marca=15,Cooldown=16,Damage=6,CastTime=0.15,Range=0,Size=18})}, Texts={CorvosBaseZ="Cinco corvos voam até o alvo e estouram em fogo.",CorvosBaseX="O corpo se desfaz em corvos e se junta à frente.",CorvosBaseC="Uma rajada de fogo e penas em leque.",CorvosBaseV="Um redemoinho de corvos e fogo que explode onde chega.",CorvosBaseF="Quem bate acerta só penas, e o bando responde.",CorvosAltaZ="A espada do guardião solta uma onda de fogo e corvos.",CorvosAltaX="Avança dentro do bando e queima o caminho.",CorvosAltaC="Fogo e corvos abrem em espiral em volta.",CorvosAltaV="O bando inteiro mergulha em chamas sobre a área.",CorvosAltaF="O escudo do guardião cobre você e estoura se quebrar."}},
-- Guts e Toji: só o personagem e a roupa. SemGolpes = ainda sem habilidade nenhuma (o dono do jogo vai mandar): nenhuma tecla de poder nem Despertar.
-- Para ligar: preencha Abilities, Awake e Texts como nos outros, dê uma Base (EstilosLuta) e apague o SemGolpes.
Berserque={Id="Berserque", Loja=true, Name="Guts", Despertar="Armadura do Berserker", Base="MilLaminas", Index=19, Element="Energia", Weapon="Espada", Rarity="Raro", Symbol="CorteColossal", Sound="Lamina", AuraColor=Color3.fromHex("9c1a22"),SecondaryColor=Color3.fromHex("e8d8d0"),Style={"Espadão · corpo a corpo","O Espadachim Negro e o Matador de Dragões."},
-- V é o golpe do arquivo GutsSlam do dono do jogo, nos segundos dele; os outros usam as mesmas peças. Desenho no VfxGuts, corpo no GutsPack e no KatanaPack
Abilities={
ability("Z","BerserqueBaseZ","Corte do Matador de Dragões","Corte","⚔","Coreo",{Cost=20,Cooldown=5,Damage=14,CastTime=0.45,Range=14,Size=11,Push=18,Marca=19,Breaks=true,Dura=0.95,
	Passos={{De=0.3,Ate=0.5,Frente=8,Modo="Sai"}},Batidas={{Em=0.46,Raio=11,Frente=5}}}),
ability("X","BerserqueBaseX","Três Cortes Pesados","Cortes","✦","Coreo",{Cost=30,Cooldown=9,Damage=7,CastTime=0.35,Range=20,Size=11,Push=2,Marca=19,Dura=1.6,
	Passos={{De=0.24,Ate=0.4,Frente=5,Modo="Sai"},{De=0.64,Ate=0.8,Frente=5,Modo="Sai"},{De=1.08,Ate=1.24,Frente=6,Modo="Sai"}},Batidas={{Em=0.35,Raio=10,Frente=4},{Em=0.75,Raio=10,Frente=4},{Em=1.2,Raio=12,Frente=5,Parte=1.8,Empurra=20,Quebra=true}}}),
ability("C","BerserqueBaseC","Canhão do Braço","Canhão","💥","Coreo",{Cost=36,Cooldown=14,Damage=12,CastTime=0.5,Range=45,Size=13,Push=20,Marca=19,Breaks=true,Status="Queimadura",Dura=0.95,
	Batidas={{Em=0.5,Raio=5,Fila=10,Parte=0.6},{Em=0.74,Raio=13,Frente=40,Quebra=true}}}),
ability("V","BerserqueBaseV","Queda do Espadão","Queda","☄","Coreo",{Cost=80,Cooldown=26,Damage=30,CastTime=0.9,Range=14,Size=17,Push=30,Marca=19,Breaks=true,Status="Atordoado",Dura=1.6,
	Batidas={{Em=0.12,Raio=9,Parte=0.2,Empurra=4},{Em=0.917,Raio=17,Frente=6.5,Quebra=true}}}),
ability("F","BerserqueBaseF","Fúria","Fúria","🔥","Coreo",{Cost=38,Cooldown=22,Damage=5,CastTime=0.8,Range=0,Size=13,Push=14,Marca=19,Dura=1.3,
	Batidas={{Em=0.8,Raio=13}},Bencao={Em=0.8,Tempo=12,Dano=1.3,Guarda=0.85}})}, Awake={
ability("Z","BerserqueAltaZ","Lâmina do Berserker","Corte","⚔","Coreo",{Cost=20,Cooldown=4,Damage=17.5,CastTime=0.45,Range=14,Size=11,Push=18,Marca=19,Breaks=true,Dura=0.95,
	Passos={{De=0.3,Ate=0.5,Frente=8,Modo="Sai"}},Batidas={{Em=0.46,Raio=11,Frente=5}}}),
ability("X","BerserqueAltaX","Cortes sem Dor","Cortes","✦","Coreo",{Cost=30,Cooldown=7,Damage=8.75,CastTime=0.35,Range=20,Size=11,Push=2,Marca=19,Dura=1.6,
	Passos={{De=0.24,Ate=0.4,Frente=5,Modo="Sai"},{De=0.64,Ate=0.8,Frente=5,Modo="Sai"},{De=1.08,Ate=1.24,Frente=6,Modo="Sai"}},Batidas={{Em=0.35,Raio=10,Frente=4},{Em=0.75,Raio=10,Frente=4},{Em=1.2,Raio=12,Frente=5,Parte=1.8,Empurra=20,Quebra=true}}}),
ability("C","BerserqueAltaC","Canhão à Queima-Roupa","Canhão","💥","Coreo",{Cost=36,Cooldown=11,Damage=15,CastTime=0.5,Range=45,Size=13,Push=20,Marca=19,Breaks=true,Status="Queimadura",Dura=0.95,
	Batidas={{Em=0.5,Raio=5,Fila=10,Parte=0.6},{Em=0.74,Raio=13,Frente=40,Quebra=true}}}),
ability("V","BerserqueAltaV","Matador de Dragões","Queda","☄","Coreo",{Cost=80,Cooldown=26,Damage=37.5,CastTime=0.9,Range=14,Size=17,Push=30,Marca=19,Breaks=true,Status="Atordoado",Dura=1.6,
	Batidas={{Em=0.12,Raio=9,Parte=0.2,Empurra=4},{Em=0.917,Raio=17,Frente=6.5,Quebra=true}}}),
ability("F","BerserqueAltaF","Armadura do Berserker","Fúria","🔥","Coreo",{Cost=38,Cooldown=18,Damage=6.25,CastTime=0.8,Range=0,Size=13,Push=14,Marca=19,Dura=1.3,
	Batidas={{Em=0.8,Raio=13}},Bencao={Em=0.8,Tempo=16,Dano=1.4,Guarda=0.75}})}, Texts={BerserqueBaseZ="Prepara o espadão e corta tudo na frente de uma vez só.",BerserqueBaseX="Avança com três cortes, um para cada lado. O último racha o chão.",BerserqueBaseC="O braço de ferro abre, dispara uma bala de canhão e ela explode longe.",BerserqueBaseV="Salta e desce o Matador de Dragões com tudo: o chão racha em volta.",BerserqueBaseF="Entra em fúria: por um tempo bate mais forte e sente menos os golpes.",BerserqueAltaZ="Prepara o espadão e corta tudo na frente de uma vez só.",BerserqueAltaX="Avança com três cortes, um para cada lado. O último racha o chão.",BerserqueAltaC="O braço de ferro abre, dispara uma bala de canhão e ela explode longe.",BerserqueAltaV="Salta e desce o Matador de Dragões com tudo: o chão racha em volta.",BerserqueAltaF="Entra em fúria: por um tempo bate mais forte e sente menos os golpes."}},
Algoz={Id="Algoz", Loja=true, SemGolpes=true, Name="Toji", Despertar="", Index=20, Element="Energia", Rarity="Raro", Symbol="garra", Sound="Lamina", AuraColor=Color3.fromHex("5b7f74"),SecondaryColor=Color3.fromHex("d8e8e0"),Style={"Armas · velocidade","O caçador sem energia. As habilidades ainda vão chegar."}, Abilities={}, Awake={}, Texts={}},
Cavaleira={Id="Cavaleira", Loja=true, Name="Saber", Despertar="Luz da Excalibur", Base="MilLaminas", Index=21, Element="Energia", Weapon="Espada", Rarity="Raro", Symbol="CorteVertical", Sound="Lamina", AuraColor=Color3.fromHex("2f6fe0"),SecondaryColor=Color3.fromHex("ffe08a"),Style={"Espada sagrada · luz","A dona da Excalibur."},
-- os golpes são os dos arquivos do dono do jogo (day1 a day4): corpo no SaberPack, efeitos em Modelos > Saber e desenho no VfxSaber. Os segundos abaixo são os dos arquivos
Abilities={
ability("Z","CavaleiraBaseZ","Corte do Dragão","Dragão","⚔","Coreo",{Cost=20,Cooldown=5,Damage=13,CastTime=0.875,Range=28,Size=9,Speed=133,Push=12,Marca=21,Breaks=true,Dura=1.2,
	Passos={{De=0.4,Ate=0.68,Frente=8,Sobe=5,Modo="Sai"},{De=0.8,Ate=0.98,Sobe=-5,Modo="Entra"}},Batidas={{Em=0.9,Raio=9,Fila=30,Quebra=true}}}),
ability("X","CavaleiraBaseX","Machados de Luz","Machados","✦","Coreo",{Cost=30,Cooldown=9,Damage=3.4,CastTime=0.57,Range=50,Size=9,Push=2,Marca=21,Status="Eletrificado",Dura=1.42,Esquiva={0.25,0.6},
	Passos={{De=0.395,Ate=0.57,Frente=20,Modo="Sai"},{De=0.87,Ate=1.4,Frente=30,Modo="Sai"}},Batidas={{Em=0.58,Raio=10},{Em=0.92,Raio=9},{Em=1.02,Raio=9},{Em=1.14,Raio=9},{Em=1.4,Raio=11,Parte=1.8,Empurra=16}}}),
ability("C","CavaleiraBaseC","Chama da Força","Chama","🔥","Coreo",{Cost=36,Cooldown=18,Damage=9,CastTime=1.25,Range=0,Size=16,Push=16,Marca=21,Status="Queimadura",Dura=1.7,
	Batidas={{Em=1.25,Raio=16}},Bencao={Em=1.25,Tempo=12,Dano=1.25,Status="Queimadura"}}),
ability("V","CavaleiraBaseV","Estocada de Luz","Estocada","☄","Coreo",{Cost=80,Cooldown=26,Damage=9,CastTime=0.9,Range=45,Size=13,Push=10,Marca=21,Breaks=true,Status="Atordoado",Dura=2.4,Esquiva={0.3,1.5},
	Passos={{De=0.25,Ate=0.7,Sobe=7,Modo="Sai"},{De=0.9,Ate=1.45,Frente=45,Sobe=-6,Modo="Entra"},{De=1.45,Ate=1.8,Frente=7,Sobe=4,Modo="Sai"},{De=1.8,Ate=2.15,Frente=7,Sobe=-5,Modo="Entra"}},
	Batidas={{Em=0.14,Raio=11,Parte=0.6,Empurra=0},{Em=1.2,Raio=11,Empurra=0},{Em=1.35,Raio=12,Empurra=0},{Em=1.45,Raio=17,Frente=6,Parte=2,Empurra=26,Quebra=true}}}),
ability("F","CavaleiraBaseF","Voto Dourado","Voto","☀","Coreo",{Cost=38,Cooldown=24,Damage=0,CastTime=1.475,Range=0,Size=16,Marca=21,Dura=1.9,Bencao={Em=1.475,Tempo=14,Dano=1.12,Guarda=0.7}})}, Awake={
ability("Z","CavaleiraAltaZ","Garra do Dragão","Dragão","⚔","Coreo",{Cost=20,Cooldown=4,Damage=16.25,CastTime=0.875,Range=28,Size=9,Speed=133,Push=12,Marca=21,Breaks=true,Dura=1.2,
	Passos={{De=0.4,Ate=0.68,Frente=8,Sobe=5,Modo="Sai"},{De=0.8,Ate=0.98,Sobe=-5,Modo="Entra"}},Batidas={{Em=0.9,Raio=9,Fila=30,Quebra=true}}}),
ability("X","CavaleiraAltaX","Tempestade de Machados","Machados","✦","Coreo",{Cost=30,Cooldown=7,Damage=4.25,CastTime=0.57,Range=50,Size=9,Push=2,Marca=21,Status="Eletrificado",Dura=1.42,Esquiva={0.25,0.6},
	Passos={{De=0.395,Ate=0.57,Frente=20,Modo="Sai"},{De=0.87,Ate=1.4,Frente=30,Modo="Sai"}},Batidas={{Em=0.58,Raio=10},{Em=0.92,Raio=9},{Em=1.02,Raio=9},{Em=1.14,Raio=9},{Em=1.4,Raio=11,Parte=1.8,Empurra=16}}}),
ability("C","CavaleiraAltaC","Chama Eterna","Chama","🔥","Coreo",{Cost=36,Cooldown=15,Damage=11.25,CastTime=1.25,Range=0,Size=16,Push=16,Marca=21,Status="Queimadura",Dura=1.7,
	Batidas={{Em=1.25,Raio=16}},Bencao={Em=1.25,Tempo=16,Dano=1.35,Status="Queimadura"}}),
ability("V","CavaleiraAltaV","Excalibur: Estocada Celeste","Estocada","☄","Coreo",{Cost=80,Cooldown=26,Damage=11.25,CastTime=0.9,Range=45,Size=13,Push=10,Marca=21,Breaks=true,Status="Atordoado",Dura=2.4,Esquiva={0.3,1.5},
	Passos={{De=0.25,Ate=0.7,Sobe=7,Modo="Sai"},{De=0.9,Ate=1.45,Frente=45,Sobe=-6,Modo="Entra"},{De=1.45,Ate=1.8,Frente=7,Sobe=4,Modo="Sai"},{De=1.8,Ate=2.15,Frente=7,Sobe=-5,Modo="Entra"}},
	Batidas={{Em=0.14,Raio=11,Parte=0.6,Empurra=0},{Em=1.2,Raio=11,Empurra=0},{Em=1.35,Raio=12,Empurra=0},{Em=1.45,Raio=17,Frente=6,Parte=2,Empurra=26,Quebra=true}}}),
ability("F","CavaleiraAltaF","Voto da Rainha","Voto","☀","Coreo",{Cost=38,Cooldown=20,Damage=0,CastTime=1.475,Range=0,Size=16,Marca=21,Dura=1.9,Bencao={Em=1.475,Tempo=18,Dano=1.18,Guarda=0.6}})}, Texts={CavaleiraBaseZ="Salta e a lâmina solta um corte de dragão que atravessa tudo à frente.",CavaleiraBaseX="Some num raio, reaparece à frente e gira com um machado de luz em cada mão.",CavaleiraBaseC="Junta fogo na mão e espalha em volta. Por um tempo seus golpes doem mais e queimam.",CavaleiraBaseV="Sobe com a espada carregada e mergulha girando dentro da luz.",CavaleiraBaseF="Ergue a mão e o céu responde: por um tempo você leva menos dano e bate mais forte.",CavaleiraAltaZ="Salta e a lâmina solta um corte de dragão que atravessa tudo à frente.",CavaleiraAltaX="Some num raio, reaparece à frente e gira com um machado de luz em cada mão.",CavaleiraAltaC="Junta fogo na mão e espalha em volta. Por um tempo seus golpes doem mais e queimam.",CavaleiraAltaV="Sobe com a espada carregada e mergulha girando dentro da luz.",CavaleiraAltaF="Ergue a mão e o céu responde: por um tempo você leva menos dano e bate mais forte."}},
Hipnose={Id="Hipnose", Loja=true, Name="Aizen", Despertar="Fusão com a Hogyoku", Base="MilLaminas", Index=22, Element="Energia", Weapon="Espada", Rarity="Raro", Symbol="CorteVertical", Sound="Lamina", AuraColor=Color3.fromHex("843ee2"),SecondaryColor=Color3.fromHex("dec8ff"),Style={"Ilusão · espada e magia","O capitão que engana os cinco sentidos."},
-- a cena do Despertar é a do arquivo do dono do jogo (CenaAizen); os golpes têm desenho próprio (VfxAizen)
Abilities={
ability("Z","HipnoseBaseZ","Reflexo Quebrado","Reflexo","⚔","Coreo",{Cost=20,Cooldown=5,Damage=13,CastTime=0.34,Range=20,Size=9,Push=12,Marca=22,Breaks=true,Dura=0.8,Esquiva={0.05,0.34},
	Passos={{De=0.08,Ate=0.3,Frente=18,Modo="Sai"}},Batidas={{Em=0.35,Raio=12,Frente=-5}}}),
ability("X","HipnoseBaseX","Trovão Dourado","Trovão","⚡","Coreo",{Cost=30,Cooldown=9,Damage=12,CastTime=0.55,Range=46,Size=13,Push=16,Marca=22,Breaks=true,Status="Eletrificado",Dura=1.1,
	Batidas={{Em=0.56,Raio=5,Fila=30,Parte=0.6},{Em=0.68,Raio=13,Frente=32,Quebra=true}}}),
ability("C","HipnoseBaseC","Caixão Negro","Caixão","⬛","Coreo",{Cost=38,Cooldown=15,Damage=10,CastTime=0.8,Range=30,Size=11,Push=14,Marca=22,Breaks=true,Status="Atordoado",Dura=1.6,
	Batidas={{Em=0.4,Raio=11,Frente=16,Parte=0.2,Empurra=0},{Em=0.95,Raio=11,Frente=16,Parte=0.8,Empurra=0},{Em=1.45,Raio=12,Frente=16,Parte=1.4,Quebra=true}}}),
ability("V","HipnoseBaseV","Hipnose Completa","Hipnose","🌙","Coreo",{Cost=80,Cooldown=26,Damage=9,CastTime=0.7,Range=0,Size=20,Push=26,Marca=22,Breaks=true,Status="Atordoado",Dura=2.6,Esquiva={0.3,2.2},
	Batidas={{Em=0.7,Raio=18,Parte=0.5,Empurra=0},{Em=0.95,Raio=18,Parte=0.5,Empurra=0},{Em=1.2,Raio=18,Parte=0.5,Empurra=0},{Em=1.45,Raio=18,Parte=0.5,Empurra=0},{Em=1.7,Raio=18,Parte=0.5,Empurra=0},{Em=2.2,Raio=20,Parte=2.2,Quebra=true}}}),
ability("F","HipnoseBaseF","Muralha de Luz","Muralha","🛡","Coreo",{Cost=38,Cooldown=24,Damage=0,CastTime=0.6,Range=0,Size=12,Marca=22,Dura=1.1,Bencao={Em=0.6,Tempo=12,Dano=1.1,Guarda=0.7}})}, Awake={
ability("Z","HipnoseAltaZ","Ilusão Perfeita","Ilusão","⚔","Coreo",{Cost=20,Cooldown=4,Damage=16.25,CastTime=0.34,Range=20,Size=9,Push=12,Marca=22,Breaks=true,Dura=0.8,Esquiva={0.05,0.34},
	Passos={{De=0.08,Ate=0.3,Frente=18,Modo="Sai"}},Batidas={{Em=0.35,Raio=12,Frente=-5}}}),
ability("X","HipnoseAltaX","Fragor","Fragor","⚡","Coreo",{Cost=30,Cooldown=7,Damage=15,CastTime=0.55,Range=46,Size=13,Push=16,Marca=22,Breaks=true,Status="Eletrificado",Dura=1.1,
	Batidas={{Em=0.56,Raio=5,Fila=30,Parte=0.6},{Em=0.68,Raio=13,Frente=32,Quebra=true}}}),
ability("C","HipnoseAltaC","Caixão Negro Completo","Caixão","⬛","Coreo",{Cost=38,Cooldown=12,Damage=12.5,CastTime=0.8,Range=30,Size=11,Push=14,Marca=22,Breaks=true,Status="Atordoado",Dura=1.6,
	Batidas={{Em=0.4,Raio=11,Frente=16,Parte=0.2,Empurra=0},{Em=0.95,Raio=11,Frente=16,Parte=0.8,Empurra=0},{Em=1.45,Raio=12,Frente=16,Parte=1.4,Quebra=true}}}),
ability("V","HipnoseAltaV","Hipnose Absoluta","Hipnose","🌙","Coreo",{Cost=80,Cooldown=26,Damage=11.25,CastTime=0.7,Range=0,Size=20,Push=26,Marca=22,Breaks=true,Status="Atordoado",Dura=2.6,Esquiva={0.3,2.2},
	Batidas={{Em=0.7,Raio=18,Parte=0.5,Empurra=0},{Em=0.95,Raio=18,Parte=0.5,Empurra=0},{Em=1.2,Raio=18,Parte=0.5,Empurra=0},{Em=1.45,Raio=18,Parte=0.5,Empurra=0},{Em=1.7,Raio=18,Parte=0.5,Empurra=0},{Em=2.2,Raio=20,Parte=2.2,Quebra=true}}}),
ability("F","HipnoseAltaF","Vontade da Hogyoku","Vontade","🛡","Coreo",{Cost=38,Cooldown=20,Damage=0,CastTime=0.6,Range=0,Size=12,Marca=22,Dura=1.1,Bencao={Em=0.6,Tempo=14,Dano=1.2,Guarda=0.6}})}, Texts={HipnoseBaseZ="Deixa um reflexo no lugar e passa cortando. O reflexo quebra quando o corte acerta.",HipnoseBaseX="Junta luz na palma e solta um trovão que estoura lá na frente.",HipnoseBaseC="Um caixão preto sobe do chão em volta do inimigo, fecha, e as lanças entram.",HipnoseBaseV="O mundo em volta vira espelho. Os reflexos cortam de todos os lados até o espelho quebrar.",HipnoseBaseF="Placas de luz giram em volta do corpo: você sente menos e bate um pouco mais forte.",HipnoseAltaZ="Deixa um reflexo no lugar e passa cortando. O reflexo quebra quando o corte acerta.",HipnoseAltaX="Junta luz na palma e solta um trovão que estoura lá na frente.",HipnoseAltaC="Um caixão preto sobe do chão em volta do inimigo, fecha, e as lanças entram.",HipnoseAltaV="O mundo em volta vira espelho. Os reflexos cortam de todos os lados até o espelho quebrar.",HipnoseAltaF="Placas de luz giram em volta do corpo: você sente menos e bate um pouco mais forte."}},
}
PowerConfig.Expansao = novos
for _, id in ipairs({"Vendaval","ArcoVoltaico","Umbral","Moncao","MolaRubra","RastroSolar","Fornalha","Zenite","Estuario","Paralaxe","Ruptura","Penumbra","Trovoada","Miragem","Corvos","Berserque","Algoz","Cavaleira","Hipnose"}) do table.insert(PowerConfig.Fighters,id) end
local fighterAwake: { [string]: { Ability } } = {}
local fighterTexts: { [string]: string } = {}
for _, id in ipairs(PowerConfig.Fighters) do
	local f = novos[id]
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
-- as especiais do Modo Sábio (GameConfig.ModoSabio, tecla Y do Vendaval): entram no lugar das cinco teclas enquanto ele durar
local sageSlot: { [string]: { [string]: { [string]: Ability } } } = { Sabio = {}, Gamabunta = {}, Rikudou = {}, QuatroCaudas = {}, Banshoman = {} } -- modo -> poder -> tecla
PowerConfig.SageKits = {
	Vendaval = {
		ability("Z", "VendavalSenninZ", "Grande Rasengan Sábio", "Rasengan", "🌀", "Dash", { Cost = 22, Cooldown = 6, Damage = 14, CastTime = 0.5, Range = 48, Size = 18, Speed = 58, Push = 24, HyperArmor = true, Marca = 16, Corre = { Time = 5, Touch = 8 } }),
		ability("X", "VendavalSenninX", "Punho do Sapo", "Punho", "👊", "Burst", { Cost = 26, Cooldown = 6, Damage = 3.2, CastTime = 0.24, Range = 9, Size = 12, Hits = 6, Interval = 0.11, Push = 5, HyperArmor = true, Marca = 16 }),
		ability("C", "VendavalSenninC", "Rasen Shuriken Sábio", "Shuriken", "✹", "Orb", { Cost = 46, Cooldown = 15, Damage = 11, CastTime = 0.9, Range = 135, Size = 27, Speed = 130, Hits = 1, Cortes = 8, Interval = 0.12, Push = 4, HyperArmor = true, Breaks = true, Status = "Sangramento", Marca = 16 }),
		ability("V", "VendavalSenninV", "Óleo, Vento e Fogo", "Óleo", "🔥", "Cone", { Cost = 78, Cooldown = 24, Damage = 34, CastTime = 0.9, Range = 66, Size = 64, Push = 18, HyperArmor = true, Breaks = true, Status = "Queimadura", Marca = 16 }),
		ability("F", "VendavalSenninF", "Canto dos Sapos", "Canto", "🐸", "Burst", { Cost = 38, Cooldown = 18, Damage = 2.6, CastTime = 0.6, Range = 0, Size = 34, Hits = 4, Interval = 0.32, Push = 0, HyperArmor = true, Status = "Atordoado", Marca = 16 }),
	},
}
-- com o Gamabunta em campo (tecla G), Z, X e C são os golpes da natureza, dados junto com ele; V e F continuam os do Modo Sábio
PowerConfig.ToadKits = {
	Vendaval = {
		ability("Z", "VendavalSabioZ", "Punho de Tronco", "Tronco", "👊", "Lane", { Cost = 18, Cooldown = 3.5, Damage = 8, CastTime = 0.24, Range = 64, Size = 11, Speed = 130, Push = 14, HyperArmor = true, Marca = 16 }),
		ability("X", "VendavalSabioX", "Jardim de Espinhos", "Espinhos", "🌿", "Strikes", { Cost = 28, Cooldown = 8, Damage = 2.6, CastTime = 0.4, Range = 26, Size = 24, Hits = 7, Interval = 0.1, Push = 4, HyperArmor = true, Status = "Sangramento", Marca = 16 }),
		ability("C", "VendavalSabioC", "Queda da Montanha", "Montanha", "⛰", "Burst", { Cost = 44, Cooldown = 14, Damage = 22, CastTime = 0.95, Range = 28, Size = 24, Push = 24, HyperArmor = true, Breaks = true, Status = "Atordoado", Marca = 16 }),
	},
}
-- e as do Modo Rikudou (GameConfig.ModoRikudou, tecla P)
PowerConfig.SunKits = {
	Vendaval = {
		ability("Z", "VendavalRikudouZ", "Garras do Sol", "Garras", "🦊", "Lane", { Cost = 18, Cooldown = 3.2, Damage = 10, CastTime = 0.26, Range = 84, Size = 15, Speed = 165, Push = 16, HyperArmor = true, Marca = 17 }),
		ability("X", "VendavalRikudouX", "Nove Caudas", "Caudas", "🔥", "Strikes", { Cost = 30, Cooldown = 9, Damage = 3.1, CastTime = 0.45, Range = 34, Size = 30, Hits = 9, Interval = 0.11, Push = 6, HyperArmor = true, Status = "Queimadura", Marca = 17 }),
		ability("C", "VendavalRikudouC", "Bijudama", "Bijudama", "🌑", "Orb", { Cost = 50, Cooldown = 15, Damage = 32, CastTime = 1.5, Range = 230, Boca = { From = 300, Range = 520, Speed = 260 }, Size = 44, Speed = 130, Push = 34, Segura = true, Cheia = 5, Esfera = 10, Cresce = 3, HyperArmor = true, Breaks = true, Status = "Repulsao", Marca = 17 }),		ability("V", "VendavalRikudouV", "Rasen Shuriken Bijudama", "Shuriken", "✹", "Orb", { Cost = 80, Cooldown = 24, Damage = 14, CastTime = 1.1, Range = 140, Size = 32, Speed = 135, Hits = 1, Cortes = 7, Interval = 0.12, Push = 5, HyperArmor = true, Breaks = true, Status = "Queimadura", Marca = 17 }),
		ability("F", "VendavalRikudouF", "Muralha das Orbes", "Orbes", "⛨", "Shield", { Cost = 38, Cooldown = 18, Damage = 9, Size = 20, Hits = 9, Duration = 6, Push = 14, Marca = 17 }),
	},
}
-- e as da forma de Quatro Caudas (GameConfig.ModoQuatroCaudas, tecla 4)
PowerConfig.TailKits = {
	Vendaval = {
		ability("Z", "VendavalCaudasZ", "Mãos da Fera", "Mãos", "🐾", "Lane", { Cost = 18, Cooldown = 4, Damage = 5, CastTime = 0.24, Range = 68, Size = 9, Speed = 165, Push = 0, Esmaga = { Wait = 0.32, Size = 10, Share = 1.1 }, HyperArmor = true, Marca = 18 }),
		ability("X", "VendavalCaudasX", "Martelo de Concreto", "Concreto", "🧱", "Burst", { Cost = 32, Cooldown = 10, Damage = 6, CastTime = 1.1, Range = 13, Size = 12, Hits = 3, Interval = 0.62, Push = 0, Prende = true, Firma = 1.35, Fecha = { Share = 1.8, Push = 26 }, HyperArmor = true, Breaks = true, Marca = 18 }),
		ability("C", "VendavalCaudasC", "Bijudama", "Bijudama", "🌑", "Orb", { Cost = 46, Cooldown = 13, Damage = 27, CastTime = 1.2, Range = 190, Size = 30, Speed = 150, Push = 30, Segura = true, Cheia = 4, Esfera = 4, Cresce = 1.6, HyperArmor = true, Breaks = true, Status = "Repulsao", Marca = 18 }),
		ability("V", "VendavalCaudasV", "Fúria da Fera", "Fúria", "🦊", "Surra", { Cost = 70, Cooldown = 22, Damage = 1.5, CastTime = 0.32, Range = 46, Size = 15, Speed = 130, Hits = 12, Interval = 0.12, Push = 0, Fecha = { Share = 9, Push = 24 }, HyperArmor = true, Breaks = true, Marca = 18 }),
		ability("F", "VendavalCaudasF", "Broca Carmesim", "Broca", "🌀", "Burst", { Cost = 36, Cooldown = 14, Damage = 1.3, CastTime = 0.4, Range = 0, Size = 14, Hits = 9, Interval = 0.12, Push = 0, Pull = true, Firma = 1.1, Fecha = { Share = 6, Push = 28 }, HyperArmor = true, Marca = 18 }),
	},
}
-- e as do segundo Despertar do Shinra (GameConfig.Banshoman, tecla Ctrl já desperto)
PowerConfig.BanshoKits = {
	RastroSolar = {
		ability("Z", "RastroSolarBanshoZ", "Maré Viva", "Maré", "🌊", "Lane", { Cost = 18, Cooldown = 4, Damage = 12, CastTime = 0.35, Range = 78, Size = 18, Speed = 120, Push = 22, HyperArmor = true, Marca = 6 }),
		ability("X", "RastroSolarBanshoX", "Pilares do Mundo", "Pilares", "🗿", "Strikes", { Cost = 32, Cooldown = 9, Damage = 3.4, CastTime = 0.5, Range = 28, Size = 24, Hits = 10, Interval = 0.13, Push = 5, HyperArmor = true, Status = "Atordoado", Marca = 6 }),
		ability("C", "RastroSolarBanshoC", "Queda das Estrelas", "Queda", "🌠", "Surra", { Cost = 44, Cooldown = 12, Damage = 1.9, CastTime = 0.24, Range = 56, Size = 22, Speed = 200, Hits = 11, Interval = 0.09, Push = 0, Fecha = { Share = 8, Push = 26 }, HyperArmor = true, Breaks = true, Marca = 6 }),
		ability("V", "RastroSolarBanshoV", "Horizonte Rasgado", "Horizonte", "✂", "Burst", { Cost = 78, Cooldown = 26, Damage = 44, CastTime = 1.3, Range = 26, Size = 40, Push = 30, HyperArmor = true, Breaks = true, Marca = 6 }),
		ability("F", "RastroSolarBanshoF", "Jardim da Criação", "Jardim", "🌸", "Burst", { Cost = 40, Cooldown = 18, Damage = 1.7, CastTime = 0.55, Range = 0, Size = 30, Hits = 14, Interval = 0.3, Push = 0, HyperArmor = true, Marca = 6 }),
	},
}
for mode, kitsOf in pairs({ Banshoman = PowerConfig.BanshoKits, Sabio = PowerConfig.SageKits, Gamabunta = PowerConfig.ToadKits, Rikudou = PowerConfig.SunKits, QuatroCaudas = PowerConfig.TailKits } :: { [string]: { [string]: { Ability } } }) do
	for id, list in pairs(kitsOf) do
		sageSlot[mode][id] = {}
		for _, a in ipairs(list) do
			(a :: any).Sage = true
			sageSlot[mode][id][a.Slot] = a
			byId[id][a.Id] = a
		end
	end
end
for id, wise in pairs(sageSlot.Sabio) do
	for slot, a in pairs(wise) do
		sageSlot.Gamabunta[id][slot] = sageSlot.Gamabunta[id][slot] or a
	end
end
fighterTexts.RastroSolarBanshoZ = "Uma onda gigante corre pelo chão, com um cardume de luz saltando dentro dela."
fighterTexts.RastroSolarBanshoX = "Pilares de pedra brotam embaixo dos inimigos, um atrás do outro."
fighterTexts.RastroSolarBanshoC = "Leva o inimigo ao céu, bate onze vezes e cai com ele como uma estrela."
fighterTexts.RastroSolarBanshoV = "Um único gesto: o horizonte se parte em dois e o corte fica aberto no ar."
fighterTexts.RastroSolarBanshoF = "Um jardim nasce em volta, cercado de fogo: quem ficar dentro perde vida até ele murchar."
fighterTexts.VendavalSenninZ = "Uma esfera enorme na palma: corra com ela para onde quiser. Estoura no primeiro inimigo ou parede."
fighterTexts.VendavalSenninX = "Seis socos com a energia da natureza em volta do punho: acertam mesmo sem encostar."
fighterTexts.VendavalSenninC = "O disco de vento cresce, voa longe e corta oito vezes dentro da cúpula."
fighterTexts.VendavalSenninV = "Cospe óleo, sopra o vento e o fogo toma tudo à frente. Deixa queimando."
fighterTexts.VendavalSenninF = "Quatro ondas de som saem do corpo e atordoam quem está em volta."
fighterTexts.VendavalRikudouZ = "Três garras de luz dourada rasgam o chão em linha reta."
fighterTexts.VendavalRikudouX = "Nove caudas douradas descem do alto, uma atrás da outra."
fighterTexts.VendavalRikudouC = "Segure: a esfera negra cresce até 10 vezes. Solte para disparar; com a Kurama em campo, sai da boca dela."
fighterTexts.VendavalRikudouV = "O disco de vento com uma Bijudama no meio: voa, abre a cúpula e corta sete vezes."
fighterTexts.VendavalRikudouF = "Nove orbes negras giram em volta do corpo e seguram nove golpes; quando quebra, elas voam para fora."
fighterTexts.VendavalCaudasZ = "A mão de chakra se estica e agarra o primeiro que encontrar; outras duas brotam do chão e esmagam."
fighterTexts.VendavalCaudasX = "As caudas arrancam um bloco de concreto do chão e batem três vezes na cabeça do inimigo. Na última, o bloco se parte."
fighterTexts.VendavalCaudasC = "Segure: as caudas se juntam na frente da boca e a esfera negra cresce. Solte para disparar."
fighterTexts.VendavalCaudasV = "Avança, joga o inimigo para o alto, rasga doze vezes no ar e crava no chão."
fighterTexts.VendavalCaudasF = "A fera gira como uma broca, puxa quem está perto e estoura em volta."
fighterTexts.VendavalSabioZ = "Um punho de tronco cresce do braço e corre em linha reta."
fighterTexts.VendavalSabioX = "Raízes com espinhos brotam do chão embaixo dos inimigos."
fighterTexts.VendavalSabioC = "Uma rocha enorme cai do céu e racha o chão."

function PowerConfig.kit(powerId: any): Kit?
	return if type(powerId) == "string" then kits[powerId] else nil
end
-- `awake` = com o poder desperto, a especial entra no lugar da normal; `mode` = o modo ligado (GameConfig.kitOf: "Sabio", "Gamabunta", "Rikudou" ou "QuatroCaudas"); as dele vêm antes de todas
function PowerConfig.slot(powerId: any, slot: string, awake: boolean?, mode: string?): Ability?
	local wise = if mode and type(powerId) == "string" then sageSlot[mode][powerId] else nil
	if wise and wise[slot] then
		return wise[slot]
	end
	local special = if awake and type(powerId) == "string" then awakeSlot[powerId] else nil
	if special and special[slot] then
		return special[slot]
	end
	local list = if type(powerId) == "string" then bySlot[powerId] else nil
	return list and list[slot]
end
-- esta habilidade pode ser usada agora? A normal some no Despertar e a especial só existe nele
function PowerConfig.allowed(powerId: string, a: Ability, awake: boolean, mode: string?): boolean
	return PowerConfig.slot(powerId, a.Slot, awake, mode) == a
end

-- frase da habilidade e os números dela, sempre tirados da própria configuração
local Textos = require(script.Parent:WaitForChild("Habilidades"):WaitForChild("Textos"))
local FORMS: { [string]: string } = {
	Bolt = "Dispara projéteis que explodem ao acertar.", Dash = "Avança acertando quem estiver no caminho.", Blink = "Some e reaparece à frente, acertando o caminho.",
	Burst = "Acerta todos dentro da área.", Lane = "Uma onda que corre reto pelo chão.", Cone = "Acerta em leque tudo o que está à frente.",
	Chain = "Um raio que salta de inimigo em inimigo.", Strikes = "Golpes que caem do céu sobre os inimigos.", Orb = "Carrega uma esfera e a lança para explodir.",
	Coreo = "Uma sequência de golpes em movimento.",
	Fly = "Voa por alguns segundos.", Shield = "Segura golpes; se quebrar, estoura em volta.", Counter = "O primeiro golpe recebido volta contra quem bateu.",
}
function PowerConfig.describe(a: Ability): (string, string)
	local facts = {}
	if a.Damage > 0 then
		table.insert(facts, if a.Hits > 1 and a.Shape ~= "Shield" then string.format("%d x dano %g", a.Hits, a.Damage) else string.format("Dano %g", a.Damage))
	end
	table.insert(facts, string.format("Recarga %g s", a.Cooldown))
	if a.Range > 0 or a.Shape == "Burst" or (a.Shape == "Coreo" and a.Damage > 0) then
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
		local none = { Name = "", Cooldown = 1, Damage = 0, Size = 0, Range = 0 } -- lutador que ainda não tem golpes (SemGolpes)
		local z, v = bySlot[p.Id].Z or none, bySlot[p.Id].V or none
		table.insert(list, {
			Id = p.Id, Name = p.Name, Rarity = p.Rarity, Chance = p.Chance, KiMultiplier = p.KiMultiplier, AuraColor = p.AuraColor, SecondaryColor = p.SecondaryColor, CorNormal = p.CorNormal, Weapon = p.Weapon, Saque = p.Saque, Free = p.Free, Style = p.Style, SemGolpes = p.SemGolpes,
			SkillName = z.Name, SkillCooldown = z.Cooldown, SkillDamageMultiplier = z.Damage, SkillRadius = z.Size,
			UltimateName = v.Name, UltimateCooldown = v.Cooldown, UltimateDamageMultiplier = v.Damage, UltimateLength = math.max(v.Range, v.Size), UltimateWidth = v.Size,
		})
	end
	return list
end

return PowerConfig
