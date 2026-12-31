--!strict
-- VigiaAlado (ModuleScript) — ReplicatedStorage > Modules > VigiaAlado
-- Vigia da Tempestade: o guardião do Sasuke de corpo inteiro: magro, de quimono, dois braços, duas asas de demônio e duas espadas de energia (malhas de
-- tools/fauna/vigia.py). Sobe do chão em volta do dono e FICA em campo até o Despertar acabar: acompanha, anda pisando no chão, corta e crava as
-- duas lâminas. As espadas NÃO ficam sempre na mão: `arm` acende e apaga (tecla 7) e, sem elas, o clique é soco; os golpes que precisam de
-- lâmina acendem as duas só enquanto duram. Sem as malhas, quem aparece é o guardião de ossos (GuardiaoOsso). Só desenho, só no CLIENTE: tempo e dano são do servidor
-- (GameConfig.Vigia); quem liga isto ao jogador é o VigiaCliente.

local RunService = game:GetService("RunService")

local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local HeroMoves = require(script.Parent:WaitForChild("HeroMoves"))
local HeroPose = require(script.Parent:WaitForChild("HeroPose"))
local GuardiaoForma = require(script.Parent:WaitForChild("GuardiaoForma"))
local kit = Vfx.kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin = math.rad, math.sin

local VfxFormas = require(script.Parent:WaitForChild("VfxFormas"))

local VigiaAlado = {}
VigiaAlado.step = nil :: ((pos: Vector3, power: number, rider: Model) -> ())? -- chamado a cada pisada
VigiaAlado.Height = 10.94 -- até o alto do crânio, na medida da escultura
VigiaAlado.Lilac, VigiaAlado.Pale, VigiaAlado.Deep = Color3.fromRGB(146, 88, 238), Color3.fromRGB(214, 180, 255), Color3.fromRGB(84, 36, 176)
local BLADES = { -- uma espada em cada mão. Raio = a energia de fora, Nucleo = o miolo claro, Cabo = o punho
	{ name = "ERaio", hand = "EMao", grip = V(-2.386, 5.73, -0.155) },
	{ name = "DRaio", hand = "DMao", grip = V(2.386, 5.73, -0.155) },
}
local VEIL: { [string]: number } = { ERaio = 0.25, DRaio = 0.25 } -- a energia de fora é meio transparente
local ANKLE = 0.62
-- a cabeça inteira (rosto, cabelo e olhos) tem 86% do tamanho da escultura, encolhida em volta do pescoço
local HEAD, NECK = 0.86, V(0, 9.95, 0.08)
local SMALL: { [string]: boolean } = { Cabeca = true, Cabelo = true, Olhos = true, Glow = true }
-- 45 metros até o alto do cabelo (1 stud = 0,28 m, medida do Roblox): de pé, com essa cabeça, ele tem 11,93 unidades
VigiaAlado.Meters = 45
VigiaAlado.Scale = VigiaAlado.Meters / 0.28 / 11.93
VigiaAlado.Reach = 7.6 -- distância, em unidades, do meio dos pés até onde as lâminas batem
VigiaAlado.Core = NECK + (V(0, 11.36, -0.9) - NECK) * HEAD
local CORE = VigiaAlado.Core -- na testa: ali fica quem usou, e acompanha a cabeça
VigiaAlado.Focus = 8.6 -- altura para onde a câmera de quem usou olha
-- AS DUAS KATANAS moram dentro das asas: a ponta de cada asa É o cabo da espada, e a lâmina só aparece quando a mão puxa (lado direito; o esquerdo é espelho)
local SHEATH, SHEATH_WAY = V(2.012, 12.856, 1.237), V(0.214, -0.974, 0.078)
local BLADE: { [string]: boolean } = { ERaio = true, DRaio = true, ENucleo = true, DNucleo = true }
-- A SAIA são seis abas presas na cintura: cada uma abre só o quanto a perna precisa, então a perna nunca atravessa o pano
local FLAPS: { [string]: boolean } = { Aba = true, Lado = true, Rabo = true }
local FLAP_REST, LEG_FAT = rad(11), 0.74 -- inclinação da aba parada e grossura da perna com a folga do pano
local GRAB = 0.52 -- segundos até as mãos chegarem nos punhos
local CLEAR = 0 -- corpo sólido, como na folha: meio transparente, o peito e a saia sumiam contra o céu

type Pose = { [string]: Vector3 }
type Key = { at: number, pose: Pose, cut: boolean? }
type Limb = { part: BasePart, name: string, parent: string?, joint: Vector3, center: Vector3, size: Vector3 }
type Leg = { side: number, hip: Vector3, knee: Vector3, ankle: Vector3, thigh: number, shin: number, y: number, goal: number, seen: number, down: boolean }
type Giant = {
	forge: GuardiaoForma.Forge?,
	model: Model, host: BasePart, limbs: { Limb }, parts: { BasePart }, frames: { CFrame }, trails: { Trail }, rim: Highlight, mist: ParticleEmitter, halos: { ParticleEmitter }, legs: { Leg },
	where: () -> CFrame?, scale: number, born: number, rise: number, finish: number, leaveAt: number?, base: CFrame, yaw: number, speed: number, turning: number, stride: number, core: Vector3, shown: number,
	arrive: number?, wait: number, grown: number, face: CFrame, glow: { BasePart }, red: number, ember: PointLight?, lend: { from: number, back: number }?, lent: number, flare: { Part },
	armed: boolean, borrow: { from: number, till: number }, grab: number, stance: number, aside: number, flaps: { [string]: number }, drawn: number, fists: { Trail }, shines: { PointLight }, bare: boolean, lamp: PointLight?, owner: Player?, block: number,
	pose: Pose, start: Pose, keys: { Key }?, moveAt: number, last: number, hits: { number }, blades: { number }, done: number, low: boolean, sweep: boolean?, onHit: ((number, Vector3) -> ())?, rider: Model?,
}
local giants: { [Model]: Giant } = {}

-- os dois lados com os mesmos números: o esquerdo é o espelho do direito. Graus: X = para a frente, Y = girar, Z = para o lado
local function both(p: Pose): Pose
	local out: Pose = {}
	for name, a in pairs(p) do
		out[name] = a
		if string.sub(name, 1, 1) == "D" then
			local other = "E" .. string.sub(name, 2)
			out[other] = p[other] or V(a.X, -a.Y, -a.Z)
		end
	end
	return out
end
-- o mesmo golpe com o outro lado do corpo
local function swap(p: Pose): Pose
	local out: Pose = {}
	for name, a in pairs(p) do
		local side = string.sub(name, 1, 1)
		out[if side == "D" then "E" .. string.sub(name, 2) elseif side == "E" then "D" .. string.sub(name, 2) else name] = V(a.X, -a.Y, -a.Z)
	end
	return out
end
-- aponta a lâmina de uma mão ("D" ou "E") para uma direção do corpo dele (X = direita, Y = cima, -Z = frente), seja qual for a dobra do braço
local function aimed(p: Pose, hand: string, dir: Vector3): Pose
	local turn = CFrame.identity
	for _, name in ipairs({ "Tronco", hand .. "Braco", hand .. "Mao" }) do
		local a = p[name] or Vector3.zero
		turn *= ANG(0, rad(a.Y), 0) * ANG(rad(a.X), 0, 0) * ANG(0, 0, rad(a.Z))
	end
	local d = turn:VectorToObjectSpace(dir.Unit)
	p[hand .. "Raio"] = V(math.deg(math.asin(math.clamp(d.Y, -1, 1))), math.deg(math.atan2(-d.X, -d.Z)), 0)
	return p
end
local function blades(p: Pose, right: Vector3, left: Vector3): Pose
	return aimed(aimed(p, "D", right), "E", left)
end
local BORN = both({ Tronco = V(-34, 0, 0), Cabeca = V(-24, 0, 0), DBraco = V(34, 24, 6), DMao = V(66, 0, 0), DRaio = V(-70, 0, 0), DCoxa = V(62, 0, 8), DCanela = V(-88, 0, 0), DAsaAlta = V(0, -72, -34) })
local WIND = { Tronco = V(10, 36, 0), Cabeca = V(-4, -28, 0), EBraco = V(138, 0, -34), EMao = V(46, 0, 0), ERaio = V(-8, 0, 0), DBraco = V(24, 0, 40), DMao = V(40, 0, 0), DRaio = V(-95, 0, 0), ECoxa = V(-8, 0, -6), ECanela = V(-16, 0, 0), DCoxa = V(24, 0, 6), DCanela = V(-26, 0, 0), DAsaAlta = V(0, 10, 8), EAsaAlta = V(0, -10, -8) } :: Pose
local SLASH = { Tronco = V(-6, -38, 0), Cabeca = V(10, 26, 0), EBraco = V(56, -24, -26), EMao = V(-1, 0, 0), ERaio = V(-131, -26, 0), DBraco = V(-20, 0, 58), DMao = V(24, 0, 0), DRaio = V(-45, 0, 0), ECoxa = V(34, 0, -6), ECanela = V(-40, 0, 0), DCoxa = V(-20, 0, 6), DCanela = V(-14, 0, 0), EAsaAlta = V(0, 34, 6), DAsaAlta = V(0, -18, 0) } :: Pose
local RAISE = both({ Tronco = V(15, 0, 0), Cabeca = V(-6, 0, 0), DBraco = V(158, 0, 22), DMao = V(34, 0, 0), DRaio = V(-14, 0, 0), DCoxa = V(-6, 0, 7), DCanela = V(-14, 0, 0), DAsaAlta = V(0, 16, 12) })
local SLAM = both({ Tronco = V(-21, 0, 0), Cabeca = V(22, 0, 0), DBraco = V(56, 14, 4), DMao = V(18, 0, 0), DRaio = V(-104, -11, 0), DCoxa = V(54, 0, 10), DCanela = V(-76, 0, 0), ECoxa = V(-16, 0, -10), ECanela = V(-41, 0, 0), DAsaAlta = V(0, -46, -10) })
local STAND = both({ Tronco = V(0, 0, 0), Cabeca = V(-4, 0, 0), DBraco = V(8, 0, 28), DMao = V(30, 0, 0), DRaio = V(-66, 14, 0), DCoxa = V(4, 0, 5), DCanela = V(-6, 0, 0), ECoxa = V(-4, 0, -5), ECanela = V(-4, 0, 0), DAsaAlta = V(0, 4, 2), EBraco = V(0, 0, -70), EMao = V(0, 90, -4), ERaio = V(0, 0, 0) }) -- a pose da folha
-- PARADO, em guarda: o corpo fica de lado, com a perna esquerda lançada à frente e o peso na direita, dobrada (quem põe os pés no lugar é o `stance`, em
-- update). O rosto continua para a frente e os braços caem abertos ao lado, de punho fechado
local CALM = both({ Tronco = V(-7, 4, 0), Cabeca = V(4, 18, 0), DBraco = V(2, 0, 17), DMao = V(38, 0, 0), DRaio = V(-62, 16, 0), DCoxa = V(5, 0, 5), DCanela = V(-8, 0, 0), ECoxa = V(-3, 0, -5), ECanela = V(-6, 0, 0), DAsaAlta = V(0, -4, 3), EBraco = V(8, 0, -17), EMao = V(42, 0, 0) })
-- com as katanas: a mesma guarda, com as lâminas para cima. Elas balançam devagar entre ARMED (em pé) e ARMED2 (deitadas para fora e para a frente)
local HELD = both({ Tronco = V(-7, 4, 0), Cabeca = V(4, 18, 0), DBraco = V(4, 0, 24), DMao = V(44, 0, 0), EBraco = V(10, 0, -24), EMao = V(48, 0, 0), DCoxa = V(4, 0, 7), DCanela = V(-7, 0, 0), ECoxa = V(-2, 0, -7), ECanela = V(-6, 0, 0), DAsaAlta = V(0, -2, 6) })
local ARMED = blades(table.clone(HELD), V(0.42, 0.88, -0.2), V(-0.04, 1, -0.06))
local ARMED2 = blades(table.clone(HELD), V(0.86, 0.12, -0.5), V(-0.16, 0.62, -0.77))
local CARRY = blades(both({ DBraco = V(-4, 0, 16), DMao = V(26, 0, 0) }), V(0.3, -0.3, -0.9), V(-0.3, -0.3, -0.9)) -- andando: as pontas baixas, para a frente
-- os pés da guarda (medidas da escultura): atrás, embaixo do corpo e virado para fora; à frente, longe e apontado para onde ele olha
local PLANTS = { { at = V(1.95, 0, 1.15), knee = V(0.95, 0, -0.45), turn = -58 }, { at = V(-2.35, 0, -1.95), knee = V(-0.5, 0, -1), turn = -4 } }
local SIDEWAYS = rad(-27) -- quanto o quadril fica de lado
-- defesa: a espada direita em pé na frente do rosto e a esquerda atravessada na altura do peito
local GUARD = blades({ Tronco = V(-5, 12, 0), Cabeca = V(-2, -10, 0), DBraco = V(60, 34, 4), DMao = V(72, 0, 0), EBraco = V(52, -22, -30), EMao = V(48, 0, 0), DAsaAlta = V(0, 14, 16), EAsaAlta = V(0, -14, -16) }, V(0.04, 1, -0.12), V(-1, 0.05, -0.2))
-- o corte da outra espada (cliques alternados)
local WINDB = swap(WIND)
local SLASHB = swap(SLASH)
-- os mesmos cortes para o clique: com as pernas em pé, é o tronco que se dobra até a ponta tocar o chão
local function with(p: Pose, more: Pose): Pose
	local out = table.clone(p)
	for name, a in pairs(more) do
		out[name] = a
	end
	return out
end
local CUTA = with(SLASH, { Tronco = V(-15, -38, 0), EBraco = V(53, -24, -26), ERaio = V(-119, -28, 0) })
local CUTB = swap(CUTA)
-- preparando os cortes: o corpo inteiro torce e as duas lâminas ficam para trás, do mesmo lado
local DRAWA = blades(with(WIND, { Tronco = V(6, 58, 0), Cabeca = V(-4, -46, 0), EBraco = V(104, 0, -62), EMao = V(40, 0, 0), DBraco = V(48, 34, 6), DMao = V(66, 0, 0), EAsaAlta = V(0, -26, -14), DAsaAlta = V(0, 30, 16) }), V(-0.75, 0.25, 0.6), V(-0.5, 0.45, 0.75))
local DRAWB = swap(DRAWA)
-- o terceiro corte: gira o corpo inteiro com as duas espadas abertas (o anel) e desce com elas. "Giro" = graus que o corpo todo roda
local COIL = blades(both({ Tronco = V(-14, 0, 0), Cabeca = V(6, 0, 0), DBraco = V(30, 40, 6), DMao = V(60, 0, 0), DAsaAlta = V(0, -40, -10) }), V(-0.8, 0.1, 0.4), V(0.8, 0.1, 0.4))
local RING = blades(both({ Tronco = V(-4, 0, 0), Cabeca = V(4, 0, 0), DBraco = V(18, 0, 78), DMao = V(8, 0, 0), DAsaAlta = V(0, 6, 4), Giro = V(0, 200, 0), Voo = V(0, 0.45, 0) }), V(1, -0.05, 0.12), V(-1, -0.05, 0.12))
local CUTC = with(SLAM, both({ Tronco = V(-31, 0, 0), DRaio = V(-100, -8, 0), DBraco = V(59, 14, 4), DMao = V(19, 0, 0) }))
-- SEM ESPADAS: dois socos que empurram o ar até o chão lá na frente e, no terceiro, as duas mãos descem juntas com um joelho no chão
local COCK = { Tronco = V(8, 36, 0), Cabeca = V(-4, -30, 0), EBraco = V(-44, 0, -20), EMao = V(116, 0, 0), DBraco = V(58, -18, 14), DMao = V(62, 0, 0), ECoxa = V(-14, 0, -7), ECanela = V(-18, 0, 0), DCoxa = V(26, 0, 7), DCanela = V(-30, 0, 0), DAsaAlta = V(0, 14, 8), EAsaAlta = V(0, -14, -8) } :: Pose
local PUNCH = { Tronco = V(-24, -34, 0), Cabeca = V(16, 28, 0), EBraco = V(74, 0, 6), EMao = V(4, 0, 0), DBraco = V(-40, 0, 24), DMao = V(108, 0, 0), ECoxa = V(42, 0, -8), ECanela = V(-46, 0, 0), DCoxa = V(-24, 0, 8), DCanela = V(-22, 0, 0), EAsaAlta = V(0, 36, 6), DAsaAlta = V(0, -28, -6) } :: Pose
local COCKB, PUNCHB = swap(COCK), swap(PUNCH)
local HAMMER = both({ Tronco = V(-70, 0, 0), Cabeca = V(34, 0, 0), DBraco = V(68, 0, -14), DMao = V(10, 0, 0), DCoxa = V(92, 0, 14), DCanela = V(-100, 0, 0), ECoxa = V(-6, 0, -10), ECanela = V(-100, 0, 0), DAsaAlta = V(0, -58, -14) })
-- PUXANDO AS KATANAS: as mãos sobem por trás dos ombros até os punhos, nas pontas das asas (ângulos resolvidos para a mão encostar no punho),
-- arrancam as duas para cima e descem cortando o ar. Para guardar, o mesmo caminho até as asas
local SEEK = both({ Tronco = V(4, 0, 0), Cabeca = V(-4, 0, 0), DBraco = V(183.1, -4.8, 5.5), DMao = V(5.4, 0, 0), DAsaAlta = V(-7.1, 4.7, -10.4) })
SEEK = blades(SEEK, V(0.052, -0.979, 0.196), V(-0.052, -0.979, 0.196))
local PULL = blades(both({ Tronco = V(10, 0, 0), Cabeca = V(-8, 0, 0), DBraco = V(168, 0, 30), DMao = V(20, 0, 0), DAsaAlta = V(0, 10, 10) }), V(0.5, 0.75, 0.45), V(-0.5, 0.75, 0.45))
local DRAWN = blades(both({ Tronco = V(-12, 0, 0), Cabeca = V(8, 0, 0), DBraco = V(20, 0, 52), DMao = V(16, 0, 0), DAsaAlta = V(0, 24, 14) }), V(0.8, -0.35, -0.5), V(-0.8, -0.35, -0.5))
-- acordando: cabeça erguida, peito aberto e asas abertas (chegada em campo)
local BOW = both({ Tronco = V(-14, 0, 0), Cabeca = V(-26, 0, 0), DBraco = V(16, 0, 20), DMao = V(20, 0, 0), DRaio = V(-50, 0, 0), DCoxa = V(10, 0, 7), DCanela = V(-18, 0, 0), DAsaAlta = V(0, -62, -20) })
local OPENED = both({ Tronco = V(-26, 0, 0), Cabeca = V(-6, 0, 0), DBraco = V(38, 34, 0), DMao = V(72, 0, 0), DRaio = V(-50, 0, 0), DCoxa = V(20, 0, 8), DCanela = V(-34, 0, 0), DAsaAlta = V(0, -78, -26) })
local WAKE = both({ Tronco = V(8, 0, 0), Cabeca = V(-10, 0, 0), DBraco = V(-14, 0, 58), DMao = V(40, 0, 0), DRaio = V(-50, 0, 0), DCoxa = V(4, 0, 7), DCanela = V(-10, 0, 0), DAsaAlta = V(0, 22, 14) })
-- GOLPES PRÓPRIOS (GameConfig.VigiaArsenal). "Voo" não é osso: é quanto o corpo inteiro sai do lugar, nas medidas da escultura
local CROSS = both({ Tronco = V(-20, 0, 0), Cabeca = V(16, 0, 0), DRaio = V(-116, 30, 0), DBraco = V(60, 44, 10), DMao = V(4, 0, 0), DCoxa = V(34, 0, 9), DCanela = V(-46, 0, 0), ECoxa = V(-16, 0, -9), ECanela = V(-24, 0, 0), DAsaAlta = V(0, -34, -4) })
local LIFT = both({ Tronco = V(8, 0, 5), Cabeca = V(12, 0, 0), DBraco = V(10, 0, 84), DMao = V(30, 0, 0), DRaio = V(-40, 0, 0), DCoxa = V(86, 0, 10), DCanela = V(-78, 0, 0), ECoxa = V(-4, 0, -5), ECanela = V(-10, 0, 0), DAsaAlta = V(0, 20, 12) })
local STOMP = both({ Tronco = V(-24, 0, 0), Cabeca = V(18, 0, 0), DBraco = V(-24, 0, 50), DMao = V(26, 0, 0), DRaio = V(-58, 0, 0), DCoxa = V(56, 0, 14), DCanela = V(-62, 0, 0), ECoxa = V(-10, 0, -12), ECanela = V(-46, 0, 0), DAsaAlta = V(0, -30, -10) })
local OPEN = both({ Tronco = V(-10, 0, 0), Cabeca = V(8, 0, 0), DBraco = V(44, 34, 6), DMao = V(70, 0, 0), DRaio = V(-40, 0, 0), DAsaAlta = V(0, 46, 24) })
local GUST = both({ Tronco = V(6, 0, 0), Cabeca = V(-6, 0, 0), DBraco = V(-20, 0, 66), DMao = V(20, 0, 0), DRaio = V(-60, 0, 0), DAsaAlta = V(0, -78, -12) })
-- CRUZ: agacha de lado com as lâminas para trás, juntando raio, e avança cortando com as duas
local HOARD = blades(with(WIND, { Tronco = V(-16, 64, 0), Cabeca = V(4, -56, 0), EBraco = V(58, 20, -26), EMao = V(44, 0, 0), DBraco = V(30, 44, 10), DMao = V(58, 0, 0), DCoxa = V(44, 0, 12), DCanela = V(-62, 0, 0), ECoxa = V(-18, 0, -12), ECanela = V(-42, 0, 0), DAsaAlta = V(0, 18, 12), EAsaAlta = V(0, -34, -8), Voo = V(0, 0, 0.5) }), V(-0.95, 0.1, 0.35), V(-0.8, 0.3, 0.6))
local LUNGE = with(CROSS, { DCoxa = V(58, 0, 10), DCanela = V(-58, 0, 0), ECoxa = V(-34, 0, -10), ECanela = V(-22, 0, 0), Voo = V(0, 0, -0.9) })
local AIM = with(WINDB, { Tronco = V(12, -40, 0), DBraco = V(112, 0, 74), DMao = V(58, 0, 0), DRaio = V(-60, 0, 0), EBraco = V(64, 0, -20), EMao = V(12, 0, 0), ERaio = V(-60, 0, 0), DAsaAlta = V(0, 26, 20), EAsaAlta = V(0, -26, -20), DCoxa = V(26, 0, 9), DCanela = V(-64, 0, 0), ECoxa = V(-10, 0, -8), ECanela = V(-38, 0, 0), Voo = V(0, 2.2, 0.3) })
local GATHER = with(AIM, { DAsaAlta = V(0, -46, -20), EAsaAlta = V(0, 46, 20), Voo = V(0, 0, 0), DCoxa = V(56, 0, 10), DCanela = V(-90, 0, 0), ECoxa = V(46, 0, -10), ECanela = V(-88, 0, 0) })
local THROW = with(SLASHB, { DCoxa = V(-14, 0, 8), DCanela = V(-40, 0, 0), ECoxa = V(34, 0, -8), ECanela = V(-58, 0, 0), DAsaAlta = V(0, -20, 6), EAsaAlta = V(0, 20, -6), Voo = V(0, 2, -0.5), Tronco = V(-18, 38, 0), DBraco = V(72, 18, 12), DMao = V(6, 0, 0), DRaio = V(-60, 0, 0) })
local CROUCH = with(STOMP, { Tronco = V(-30, 0, 0), DAsaAlta = V(0, 40, 26), EAsaAlta = V(0, -40, -26), DCoxa = V(50, 0, 10), DCanela = V(-84, 0, 0), ECoxa = V(44, 0, -10), ECanela = V(-84, 0, 0) })
local SOAR = with(RAISE, { DAsaAlta = V(0, -40, -20), EAsaAlta = V(0, 40, 20), DCoxa = V(20, 0, 8), DCanela = V(-60, 0, 0), ECoxa = V(-6, 0, -8), ECanela = V(-40, 0, 0), Voo = V(0, 3.4, -1) })
local HANG = with(SOAR, { DAsaAlta = V(0, 30, 22), EAsaAlta = V(0, -30, -22), Voo = V(0, 3.9, -1.5) })
local FALL = with(SLAM, { Voo = V(0, 0, -2.35) })
-- MERGULHO: sobe rodando com as lâminas abertas, para no alto com as duas para cima e desce
local WHIRL = with(RING, { DCoxa = V(20, 0, 8), DCanela = V(-60, 0, 0), ECoxa = V(-6, 0, -8), ECanela = V(-40, 0, 0), Giro = V(0, 250, 0), Voo = V(0, 2.6, -0.6) })
local TOP = blades(with(HANG, { Giro = V(0, 360, 0), Tronco = V(16, 0, 0) }), V(0.08, 1, 0.25), V(-0.08, 1, 0.25))
FALL = with(FALL, { Giro = V(0, 360, 0) })
-- JUÍZO: no ar, uma espada só apontada para o céu e a outra baixa, aberta para o lado; os raios caem nela
local CALLSKY = blades(with(SOAR, { Tronco = V(8, -22, 6), Cabeca = V(16, 14, 0), DBraco = V(172, 0, 10), DMao = V(6, 0, 0), EBraco = V(-6, 0, -42), EMao = V(12, 0, 0), DAsaAlta = V(0, 30, 22), EAsaAlta = V(0, -8, -4), Voo = V(0, 1.7, 0) }), V(0.06, 1, -0.05), V(-1, -0.35, 0))
local ARTS: { [string]: (hit: number) -> { Key } } = {
	CruzTormenta = function(h) return { { at = h * 0.3, pose = HOARD }, { at = h - 0.5, pose = HOARD }, { at = h - 0.24, pose = RING, cut = true }, { at = h - 0.04, pose = with(LUNGE, { Giro = V(0, 360, 0) }), cut = true }, { at = h + 0.4, pose = with(LUNGE, { Giro = V(0, 360, 0) }) } } end, -- gira inteiro com as duas lâminas abertas e fecha a cruz
	PisadaTrovao = function(h) return { { at = h * 0.66, pose = LIFT }, { at = h, pose = STOMP, cut = true }, { at = h + 0.4, pose = STOMP } } end,
	VendavalAsas = function(h) return { { at = h * 0.7, pose = OPEN }, { at = h, pose = GUST, cut = true }, { at = h + 0.28, pose = OPEN }, { at = h + 0.5, pose = GUST, cut = true }, { at = h + 0.62, pose = GUST } } end,
	LancaRelampago = function(h) return { { at = 0.26, pose = GATHER }, { at = h * 0.52, pose = AIM }, { at = h - 0.14, pose = AIM }, { at = h, pose = THROW, cut = true }, { at = h + 0.35, pose = THROW } } end,
	MergulhoAlado = function(h) return { { at = 0.34, pose = CROUCH }, { at = h * 0.42, pose = WHIRL }, { at = h * 0.62, pose = TOP }, { at = h * 0.8, pose = TOP }, { at = h - 0.06, pose = FALL, cut = true }, { at = h + 0.45, pose = FALL } } end,
	JuizoTempestade = function(h) return { { at = 0.35, pose = CROUCH }, { at = 0.85, pose = CALLSKY }, { at = h - 0.45, pose = CALLSKY }, { at = h - 0.07, pose = SLAM, cut = true }, { at = h + 0.8, pose = SLAM } } end,
}
local STEELY: { [string]: boolean } = { CruzTormenta = true, MergulhoAlado = true, JuizoTempestade = true } -- estes precisam das espadas
local GROUNDED: { [string]: boolean } = { VendavalAsas = true } -- nestes as pernas ficam livres
VigiaAlado.Poses = { ARMED = ARMED, ARMED2 = ARMED2, SEEK = SEEK, GUARD = GUARD, HOARD = HOARD, CALLSKY = CALLSKY, TOP = TOP, CUTA = CUTA, CUTB = CUTB, CUTC = CUTC, BORN = BORN, WIND = WIND, SLASH = SLASH, RAISE = RAISE, SLAM = SLAM, STAND = STAND, CALM = CALM, PUNCH = PUNCH, HAMMER = HAMMER, WINDB = WINDB, SLASHB = SLASHB }
-- a ponta chega depois do corpo: as asas e as lâminas seguem com atraso
local LATE: { [string]: number } = { Cabeca = 0.02, Mao = 0.02, Raio = 0.035, AsaAlta = 0.09 }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
local function heading(cf: CFrame): number
	return math.atan2(-cf.LookVector.X, -cf.LookVector.Z)
end
local FLAT, BACK = V(1, 0, 1), V(0, 0, 1)
-- eixos de um osso da perna: Y vai da ponta para a raiz, Z para trás
local function bone(dir: Vector3): CFrame
	local up = -dir.Unit
	local right = up:Cross(BACK).Unit
	return CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
end

local ready = false
function VigiaAlado.preload()
	local pieces = SeaMesh.pieces("Vigia")
	local trunk = pieces.Tronco
	ready = trunk ~= nil and trunk.part:IsA("MeshPart")
end
function VigiaAlado.ready(): boolean
	return ready
end
function VigiaAlado.active(rider: Model?): boolean
	local g = rider and giants[rider]
	return g ~= nil and g.leaveAt == nil
end
function VigiaAlado.core(rider: Model?): Vector3?
	local g = rider and giants[rider]
	return if g then g.core else nil
end

-- o rosto agora (LookVector = para onde ele olha) e o tamanho atual dele, para a câmera da chegada
function VigiaAlado.face(rider: Model?): (CFrame?, number)
	local g = rider and giants[rider]
	if g then
		return g.face, g.scale * g.grown
	end
	return nil, 0
end
-- lugar de uma peça (mão, ponta da asa...); nil sem gigante
function VigiaAlado.spot(rider: Model?, name: string): Vector3?
	local g = rider and giants[rider]
	if g then
		for i, l in ipairs(g.limbs) do
			if l.name == name then
				return g.frames[i].Position
			end
		end
	end
	return nil
end

function VigiaAlado.body(rider: Model): Model?
	local g = giants[rider]
	return if g then g.model else nil
end

-- quem chamou fica na testa do gigante, com o próprio avatar. Só o DESENHO sobe (HeroMoves, igual ao Colosso): para o servidor o
-- corpo continua no chão, então distância, colisão e dano não mudam. O avatar repete com os braços o golpe do gigante
local MIMIC = { Tronco = "Waist", Cabeca = "Neck", DBraco = "RightShoulder", DMao = "RightElbow", EBraco = "LeftShoulder", EMao = "LeftElbow" }
local function board(rider: Model, g: Giant)
	local root = rider:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	HeroMoves.play(rider, function(t)
		local now = os.clock()
		local down = if g.leaveAt then smooth((now - g.leaveAt) / 0.5) else 0
		local lift = if now < g.born then 0 else smooth((now - g.born) / math.max(0.5, g.rise * 0.7)) -- antes de ele nascer, só flutua um pouco
		local goal = root.CFrame:PointToObjectSpace(g.core) / (root.Size.Y / 2)
		local pose = HeroPose.hover(t * 1.6, V(0, if g.wait > 0 then 0.9 * (1 - lift) else 0, 0):Lerp(goal, lift) * (1 - down))
		if g.model.Parent == nil then
			pose.Move = Vector3.zero
		end
		for side, s in pairs({ Right = 1, Left = -1 }) do -- braços soltos junto do corpo
			pose[side .. "Shoulder"] = V(-10, 0, s * 9)
		end
		if g.keys then
			for from, to in pairs(MIMIC) do
				pose[to] = (g.pose[from] or Vector3.zero) * (if from == "Tronco" then 0.5 else 0.85)
			end
		end
		return pose
	end, math.huge, true, "Vigia")
end

local function drop(rider: Model, g: Giant)
	if giants[rider] == g then
		giants[rider] = nil
		HeroMoves.stop(rider, "Vigia")
	end
	g.model:Destroy()
	g.mist.Enabled = false
	game:GetService("Debris"):AddItem(g.host, 1.2)
end

-- `where` = o corpo de quem chamou (nil: saiu ou caiu, e o gigante se desfaz). `life` = segundos em campo. `size` muda só a escala (fotos e testes). `arrive` = segundos
-- da chegada com cena: ele cresce, os olhos acendem vermelhos e voltam a ser pretos antes do primeiro golpe. `wait` = segundos até ele nascer
function VigiaAlado.summon(rider: Model, where: () -> CFrame?, life: number, size: number?, rise: number?, arrive: number?, wait: number?)
	local at = where()
	if not at then
		return
	end
	local scale = size or VigiaAlado.Scale
	local old = giants[rider]
	if old then
		drop(rider, old)
	end
	local pieces = SeaMesh.pieces("Vigia")
	local low = Graphics.Current.Effects < 0.6
	local yaw = heading(at)
	local base = CF(at.Position + kit.GROUND) * ANG(0, yaw, 0)
	local model = Instance.new("Model")
	model.Name = "Vigia"
	local host = kit.anchor(base * CF(0, 6 * scale, 0), life + 4)
	local limbs: { Limb } = {}
	local function add(piece: SeaMesh.Piece, name: string, parent: string?, joint: Vector3, center: Vector3)
		local fit = if SMALL[name] then HEAD else 1
		local part = SeaMesh.clone(piece, scale * fit, model)
		part.Name, part.CastShadow, part.Transparency = name, not low, 1 -- a sombra no chão dá peso
		table.insert(limbs, { part = part, name = name, parent = parent, joint = joint, center = joint + (center - joint) * fit, size = piece.size * fit })
	end
	local order: { { name: string, piece: SeaMesh.Piece } } = {}
	for name, piece in pairs(pieces) do
		if name ~= "Raio" and name ~= "Nucleo" and name ~= "Cabo" then
			table.insert(order, { name = name, piece = piece })
		end
	end
	table.sort(order, function(a, b)
		return a.piece.order < b.piece.order
	end)
	for _, o in ipairs(order) do
		add(o.piece, o.name, o.piece.parent, o.piece.joint, o.piece.center)
	end
	local trails: { Trail }, fists: { Trail }, shines: { PointLight } = {}, {}, {}
	for _, l in ipairs(limbs) do
		if l.name == "EMao" or l.name == "DMao" then -- o rastro do soco
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = kit.at(l.part, V(0, -l.size.Y * 0.5, -0.4) * scale), kit.at(l.part, V(0, -l.size.Y * 0.1, 0.4) * scale)
			trail.Color, trail.Transparency = ColorSequence.new(VigiaAlado.Pale, VigiaAlado.Deep), kit.seq(0, 0.35, 0.5, 0.7, 1, 1)
			trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.FaceCamera, trail.Enabled = 0.24, 0.7, 0, false, false
			trail.Parent = l.part
			fists[if l.name == "EMao" then 1 else 2] = trail
		end
	end
	for _, b in ipairs(BLADES) do
		local blade = pieces.Raio
		add(blade, b.name, b.hand, b.grip, b.grip + blade.center)
		local part = limbs[#limbs].part
		part.CastShadow = false
		for _, extra in ipairs({ "Nucleo", "Cabo" }) do
			add(pieces[extra], string.sub(b.name, 1, 1) .. extra, b.name, b.grip, b.grip + pieces[extra].center)
		end
		if not low then
			local shine = Instance.new("PointLight")
			shine.Color, shine.Range, shine.Brightness, shine.Shadows = VigiaAlado.Lilac, 60, 1.6, false
			shine.Enabled = false
			shine.Parent = part
			table.insert(shines, shine)
		end
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = kit.at(part, V(0, 0, -blade.size.Z * 0.47) * scale), kit.at(part, V(0, 0, -blade.size.Z * 0.04) * scale)
		trail.Color = ColorSequence.new(VigiaAlado.Pale, VigiaAlado.Deep)
		trail.Transparency = kit.seq(0, 0.3, 0.4, 0.62, 1, 1)
		trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.FaceCamera, trail.Enabled = 0.26, 0.8, 0, false, false
		trail.Parent = part
		table.insert(trails, trail)
	end
	local rim = Instance.new("Highlight") -- contorno aceso: a silhueta aparece mesmo de noite
	rim.FillColor, rim.FillTransparency, rim.OutlineColor, rim.OutlineTransparency = VigiaAlado.Deep, 1, VigiaAlado.Pale, 1
	rim.DepthMode, rim.Adornee = Enum.HighlightDepthMode.Occluded, model
	rim.Parent = model
	model.Parent = host.Parent
	local lamp = kit.light(host, VigiaAlado.Lilac, math.min(14 * scale, 60), life + 3, true)
	lamp.Brightness = 0.8
	lamp.Enabled = not wait
	local mist = kit.emitter(host, kit.TEX.energy, VigiaAlado.Lilac, { Rate = if low then 5 else 14, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(3, 9), Acceleration = V(0, 10, 0), SpreadAngle = Vector2.new(180, 180),
		Size = kit.seq(0, math.min(scale, 6) * 0.6, 0.4, math.min(scale, 6) * 1.5, 1, 0), Transparency = kit.seq(0, 1, 0.25, 0.7, 1, 1) })
	-- O BRILHO: um halo branco-violeta em volta de cada asa e do corpo, e pontos de luz que se soltam delas
	local halos: { ParticleEmitter } = {}
	for _, l in ipairs(limbs) do
		local wing = l.name == "EAsaAlta" or l.name == "DAsaAlta"
		if wing or l.name == "Tronco" then
			local wide = scale * (if wing then 2.6 else 3.4)
			local halo = kit.emitter(l.part, kit.TEX.glow, VigiaAlado.Lilac, { Rate = if low then 4 else 6, Lifetime = NumberRange.new(0.9, 1.3), Speed = NumberRange.new(0), LockedToPart = true,
				Size = kit.seq(0, wide * 0.8, 0.5, wide, 1, wide * 0.8), Transparency = kit.seq(0, 1, 0.3, 0.9, 0.7, 0.9, 1, 1), ZOffset = -0.5 * scale })
			table.insert(halos, halo)
			if wing and not low then
				table.insert(halos, kit.emitter(l.part, kit.TEX.glow, VigiaAlado.Pale, { Rate = 9, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(4, 14), SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, 9, 0),
					Size = kit.seq(0, scale * 0.09, 0.4, scale * 0.16, 1, 0), Transparency = kit.seq(0, 0.1, 0.7, 0.3, 1, 1) }))
				local shine = Instance.new("PointLight")
				shine.Color, shine.Range, shine.Brightness, shine.Shadows = VigiaAlado.Lilac, 60, 1.4, false
				shine.Parent = l.part
			end
		end
	end
	for _, halo in ipairs(halos) do
		halo.Enabled = false
	end
	local glow: { BasePart } = {}
	for _, l in ipairs(limbs) do
		if l.name == "Glow" then
			table.insert(glow, l.part)
		end
	end
	local ember: PointLight? = nil
	if arrive and glow[1] and not low then
		local lamp2 = Instance.new("PointLight") -- a luz vermelha no rosto enquanto os olhos estão acesos
		lamp2.Color, lamp2.Range, lamp2.Brightness, lamp2.Shadows = Color3.fromRGB(255, 30, 40), 60, 0, false
		lamp2.Parent = glow[1]
		ember = lamp2
	end
	local legs: { Leg } = {}
	for i, m in ipairs({ "D", "E" }) do
		local hip, knee, ankle = pieces[m .. "Coxa"].joint, pieces[m .. "Canela"].joint, pieces[m .. "Garra"].joint
		legs[i] = { side = 3 - 2 * i, hip = hip, knee = knee, ankle = ankle, thigh = (knee - hip).Magnitude, shin = (ankle - knee).Magnitude, y = 0, goal = 0, seen = 0, down = true }
	end
	local parts = table.create(#limbs)
	for i, l in ipairs(limbs) do
		parts[i] = l.part
	end
	local now = os.clock() + (wait or 0)
	local forge: GuardiaoForma.Forge? = nil
	if arrive then -- a primeira vez de cada Despertar: ele se forma peça a peça
		local centers: { Vector3 }, names: { string } = {}, {}
		for i, l in ipairs(limbs) do
			centers[i], names[i] = if VEIL[l.name] or string.sub(l.name, 2) == "Cabo" then V(0, 13, 0) else l.center, l.name -- as espadas, presas nas asas, por último
		end
		forge = GuardiaoForma.begin({ host = host, rim = rim, parts = parts, centers = centers, names = names, color = VigiaAlado.Lilac, pale = VigiaAlado.Pale, tall = 12 * scale, blow = rise or 1.7, low = low, wait = wait })
	end
	local g: Giant = {
		model = model, host = host, limbs = limbs, parts = parts, frames = table.create(#limbs, CFrame.identity), trails = trails, rim = rim, mist = mist, legs = legs, where = where, scale = scale, born = now, rise = rise or 0.8, finish = os.clock() + life,
		forge = forge, base = base, yaw = yaw, speed = 0, turning = 0, stride = 0, core = (base * CF(CORE * scale)).Position, shown = -1, arrive = arrive, wait = wait or 0, grown = 0.18,
		armed = false, borrow = { from = 0, till = 0 }, grab = 0, stance = 0, aside = 0, flaps = {}, drawn = 0, fists = fists, shines = shines, bare = true, lamp = lamp, owner = game:GetService("Players"):GetPlayerFromCharacter(rider), block = 0, face = base, glow = glow, red = 0, ember = ember, lend = nil, lent = 0, halos = halos, flare = {}, pose = table.clone(BORN), start = table.clone(BORN), keys = { { at = 0.9, pose = CALM } }, moveAt = now, last = 0.9, hits = {}, blades = {}, done = 0, low = false,
	}
	giants[rider] = g
	board(rider, g)
end

-- some em pedaços de luz
function VigiaAlado.finish(rider: Model?)
	local g = rider and giants[rider]
	if not g or g.leaveAt then
		return
	end
	g.leaveAt = os.clock()
	kit.embers(g.core, VigiaAlado.Pale, 90, 90, 14)
	kit.energy(g.core, VigiaAlado.Lilac, 26, 70, 14, 12)
end

local function begin(g: Giant, keys: { Key }, dir: Vector3, hits: { number }, blades: { number }, low: boolean, onHit: ((number, Vector3) -> ())?)
	g.start = table.clone(g.pose) -- sai da pose em que estiver, mesmo no meio de outro golpe
	g.sweep = false
	for _, key in ipairs(keys) do -- nos giros o rastro das lâminas desenha o anel inteiro
		g.sweep = g.sweep or key.pose.Giro ~= nil
	end
	g.keys, g.moveAt, g.last, g.hits, g.blades, g.done, g.low, g.onHit = keys, os.clock(), keys[#keys].at, hits, blades, 0, low, onHit
	if (dir * FLAT).Magnitude > 0.05 then
		g.yaw = math.atan2(-dir.X, -dir.Z)
	end
end
-- ESPADAS: `on` = nas mãos. `show` = faz o gesto (sem ele, já aparecem assim). Quem decide é o servidor (atributo "VigiaLaminas")
function VigiaAlado.arm(rider: Model?, on: boolean, show: boolean?)
	local g = rider and giants[rider]
	if not g or g.leaveAt or g.armed == on then
		return
	end
	g.armed = on
	if show and not g.keys then
		begin(g, if on then { { at = GRAB - 0.06, pose = SEEK }, { at = GRAB + 0.2, pose = SEEK }, { at = GRAB + 0.42, pose = PULL }, { at = GRAB + 0.62, pose = DRAWN, cut = true }, { at = GRAB + 0.9, pose = DRAWN } }
			else { { at = GRAB, pose = SEEK }, { at = GRAB + 0.28, pose = SEEK } }, Vector3.zero, {}, {}, false)
		g.grab = if on then os.clock() + GRAB else 0 -- só saem da asa quando a mão fecha no punho
		g.borrow = if on then { from = 0, till = 0 } else { from = 0, till = os.clock() + GRAB + 0.04 }
	elseif not show then
		g.drawn = if on then 1 else 0
	end
end
function VigiaAlado.armed(rider: Model?): boolean
	local g = rider and giants[rider]
	return g ~= nil and g.drawn > 0.5
end
local function borrow(g: Giant, from: number, till: number) -- acende as espadas só para este golpe
	g.borrow = { from = os.clock() + from, till = os.clock() + till }
end
-- UM GOLPE PRÓPRIO: `id` do GameConfig.VigiaArsenal; `hit` = segundo da batida
function VigiaAlado.perform(rider: Model?, id: string, dir: Vector3, hit: number, onHit: ((number, Vector3) -> ())?)
	local g = rider and giants[rider]
	local make = ARTS[id]
	if g and make and not g.leaveAt then
		begin(g, make(hit), dir, { hit }, { 1 }, not GROUNDED[id], onHit)
		if STEELY[id] then
			borrow(g, 0.1, hit + 0.75)
		end
		if id == "LancaRelampago" then
			g.lend = { from = os.clock(), back = os.clock() + hit + 0.5 }
		end
	end
end
-- O GOLPE DA TECLA C: corte e depois as duas lâminas cravadas. `hits` = segundos de cada um; `onHit(i, ponta da lâmina)`
function VigiaAlado.strike(rider: Model?, dir: Vector3, hits: { number }, onHit: ((number, Vector3) -> ())?)
	local g = rider and giants[rider]
	if not g or g.leaveAt then
		return
	end
	local first, last = hits[1], hits[#hits]
	local keys: { Key } = { { at = first * 0.7, pose = WIND }, { at = first - 0.05, pose = SLASH, cut = true } }
	local ready = first * 0.3
	if g.arrive and os.clock() - g.born < 0.2 then -- a chegada: nasce encolhido, ergue o corpo de cabeça baixa, encara, abre as asas de uma vez e só então pega as espadas
		local w, span = g.wait, first - g.wait
		keys = { { at = w + g.rise * 0.45, pose = BORN }, { at = w + g.rise * 1.05, pose = BOW }, { at = w + span * 0.47, pose = BOW }, { at = w + span * 0.62, pose = OPENED }, { at = w + span * 0.67, pose = WAKE, cut = true },
			{ at = w + span * 0.76, pose = WAKE }, { at = w + span * 0.83, pose = SEEK }, { at = w + span * 0.86, pose = SEEK }, { at = w + span * 0.94, pose = WIND }, { at = first - 0.05, pose = SLASH, cut = true } }
		ready = w + span * 0.83
	end
	borrow(g, ready, last + 1)
	if #hits > 1 then
		table.insert(keys, { at = first + (last - first) * 0.68, pose = RAISE })
		table.insert(keys, { at = last - 0.07, pose = SLAM, cut = true }) -- as lâminas seguem com atraso: saem antes para cravar na hora certa
	end
	table.insert(keys, { at = last + 0.45, pose = keys[#keys].pose }) -- segura a batida
	begin(g, keys, dir, hits, { 1, 1 }, true, onHit)
end
-- O CLIQUE: `step` 1 = a espada de cima, 2 = a de baixo, 3 = as duas. `hit` = segundo em que bate. As pernas continuam livres para andar.
-- `bare` = sem espadas: soco, soco e as duas mãos no chão
function VigiaAlado.slash(rider: Model?, step: number, dir: Vector3, hit: number, onHit: ((number, Vector3) -> ())?, bare: boolean?)
	local g = rider and giants[rider]
	if not g or g.leaveAt then
		return
	end
	if bare then
		local cock, blow = if step == 1 then COCK elseif step == 2 then COCKB else RAISE, if step == 1 then PUNCH elseif step == 2 then PUNCHB else HAMMER
		begin(g, { { at = hit * 0.6, pose = cock }, { at = hit - 0.04, pose = blow, cut = true }, { at = hit + 0.24, pose = blow } }, dir, { hit }, { if step == 2 then 2 else 1 }, true, onHit)
		return
	end
	if not g.armed then -- o aviso da espada ainda não chegou neste aparelho
		borrow(g, 0, hit + 0.6)
	end
	if step == 3 then -- encolhe, roda com as lâminas abertas e crava as duas
		begin(g, { { at = hit * 0.24, pose = COIL }, { at = hit * 0.62, pose = RING }, { at = hit - 0.05, pose = with(CUTC, { Giro = V(0, 360, 0) }), cut = true }, { at = hit + 0.26, pose = with(CUTC, { Giro = V(0, 360, 0) }) } }, dir, { hit }, { 1 }, false, onHit)
		return
	end
	local wind, cut = if step == 1 then DRAWA else DRAWB, if step == 1 then CUTA else CUTB
	begin(g, { { at = hit * 0.58, pose = wind }, { at = hit - 0.05, pose = cut, cut = true }, { at = hit + 0.22, pose = cut } }, dir, { hit }, { if step == 2 then 2 else 1 }, false, onHit)
end

local RETURN = 0.8 -- segundos para voltar à pose de descanso
local LEGS = { DCoxa = true, ECoxa = true, DCanela = true, ECanela = true }
local function acting(g: Giant, name: string, base: Vector3, clock: number): Vector3
	local keys = g.keys
	if not keys or (LEGS[name] and not g.low) then
		return base
	end
	local t = clock - (LATE[name] or LATE[string.sub(name, 2)] or 0)
	if t >= g.last then
		return (keys[#keys].pose[name] or base):Lerp(base, smooth((t - g.last) / RETURN))
	end
	local from, before, cut = g.start[name] or base, 0, false
	for _, key in ipairs(keys) do
		local to = key.pose[name] or base
		if t < key.at then
			local u = math.clamp((t - before) / math.max(0.01, key.at - before), 0, 1)
			return from:Lerp(to, if key.cut then u * u * u elseif cut then 1 - (1 - u) ^ 3 else smooth(u))
		end
		from, before, cut = to, key.at, key.cut == true
	end
	return from
end

-- cada olho: um raio comprido deitado, um em pé e dois curtos cruzados, vermelhos, com o miolo quase branco
local RAYS = { { 1.5, 0 }, { 0.8, 90 }, { 0.42, 45 }, { 0.42, -45 } } -- comprimento e giro
local function flares(model: Model): { Part }
	local list = {}
	for _ = 1, 2 do
		for k = 1, #RAYS * 2 do
			local p = Instance.new("Part")
			p.Name, p.Shape, p.Material = "Brilho", Enum.PartType.Ball, Enum.Material.Neon
			p.Color = if k > #RAYS then Color3.fromRGB(255, 226, 220) else Color3.fromRGB(255, 24, 36)
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			local round = Instance.new("SpecialMesh") -- bola esticada: vira uma agulha de luz
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = p
			p.Parent = model
			table.insert(list, p)
		end
	end
	return list
end
local function twinkle(g: Giant, t: number, now: number)
	local camera = workspace.CurrentCamera
	local glow = g.glow[1]
	if not camera or not glow then
		return
	end
	local unit = g.scale * g.grown
	local open = if t < 0.18 then 1 - (1 - t / 0.18) ^ 3 else (1 - (t - 0.18) / 0.82) ^ 1.4
	open *= 1 + 0.12 * sin(now * 38)
	for eye = 0, 1 do
		local at = glow.CFrame * V((eye * 2 - 1) * glow.Size.X * 0.3, 0, 0)
		at += (camera.CFrame.Position - at).Unit * 0.24 * unit -- um pouco à frente do rosto
		local facing = CFrame.lookAt(at, camera.CFrame.Position, camera.CFrame.UpVector)
		for k = 1, #RAYS * 2 do
			local p = g.flare[eye * #RAYS * 2 + k]
			local ray, inner = RAYS[(k - 1) % #RAYS + 1], k > #RAYS
			local long, thick = ray[1] * unit * open * (if inner then 0.62 else 1), 0.05 * unit * open * (if inner then 0.6 else 1)
			p.Size = V(math.max(long, 0.05), math.max(thick, 0.05), math.max(thick, 0.05))
			p.CFrame = facing * ANG(0, 0, rad(ray[2] + t * 24)) * CF(0, 0, if inner then -thick else 0)
		end
	end
end

-- quanto esta aba da saia abre: o bastante para o joelho e o meio da coxa, vistos da cintura dela, ficarem embaixo do pano
local function skirt(g: Giant, l: Limb, world: { [string]: CFrame }, body: CFrame, dt: number, swing: number): CFrame
	local trunk = world.Tronco or body
	local out = V(l.joint.X, 0, l.joint.Z).Unit
	local along = V(-out.Z, 0, out.X)
	local need = rad(2 + 2 * math.abs(swing))
	for _, leg in ipairs(g.legs) do
		local thigh = world[if leg.side == 1 then "DCoxa" else "ECoxa"]
		if thigh then
			for k = 1, 2 do
				local r = trunk:PointToObjectSpace(thigh * leg.hip:Lerp(leg.knee, if k == 1 then 0.55 else 0.95)) - l.joint
				local far = V(r:Dot(out), r.Y, 0).Magnitude
				local inside = math.clamp((0.95 + LEG_FAT - math.abs(r:Dot(along))) / 0.6, 0, 1) -- só conta a perna que está embaixo desta aba
				local open = math.atan2(r:Dot(out), -r.Y) + math.asin(math.clamp(LEG_FAT / math.max(far, 0.01), 0, 1)) - FLAP_REST
				need = math.max(need, open * inside)
			end
		end
	end
	local now = g.flaps[l.name] or need
	now += (math.min(need, rad(125)) - now) * (1 - math.exp(-dt * (if need > now then 30 else 7))) -- sobe com a perna e cai devagar, como pano
	g.flaps[l.name] = now
	return trunk * CF(l.joint) * CFrame.fromAxisAngle(V(0, -1, 0):Cross(out), now) * CF(-l.joint)
end

local DUTY = 0.62 -- parte da passada em que o pé fica no chão
local function update(rider: Model, g: Giant, dt: number, now: number)
	local spot = g.where()
	if not g.leaveAt and (not spot or now > g.finish) then
		VigiaAlado.finish(rider)
	end
	local gone = if g.leaveAt then (now - g.leaveAt) / 0.85 else 0
	if gone >= 1 or not g.host.Parent or not rider.Parent then
		drop(rider, g)
		return
	end
	local age = now - g.born
	local want = (g.armed and now >= g.grab) or (now >= g.borrow.from and now < g.borrow.till)
	local drawn = math.clamp(g.drawn + (if want then dt * 4.5 else -dt * 5), 0, 1) -- 0 = na ponta da asa, 1 = na mão
	if (drawn > 0) == g.bare then
		g.bare = drawn == 0
		for _, shine in ipairs(g.shines) do
			shine.Enabled = drawn > 0
		end
	end
	if g.lamp and age >= 0 and not g.lamp.Enabled then
		g.lamp.Enabled = true
	end
	local rise = if g.arrive then smooth(age / g.rise) else 1 - (1 - math.clamp(age / g.rise, 0, 1)) ^ 3
	local forge = g.forge
	local grown = if forge then 0.72 + 0.28 * rise else 0.18 + 0.82 * rise -- cresce enquanto sobe
	local scale = g.scale * grown
	if grown ~= g.grown then
		g.grown = grown
		for _, l in ipairs(g.limbs) do
			l.part.Size = l.size * scale
		end
	end
	local clock = now - g.moveAt
	if g.keys and clock > g.last + RETURN + 0.12 then
		g.keys, g.low = nil, false
	end

	-- ACOMPANHA O DONO: anda com ele e vira devagar, com o peso de um gigante
	if spot and not g.leaveAt then
		local target = spot.Position + kit.GROUND
		local before = g.base.Position
		local at = if (target - before).Magnitude > 120 then target else before:Lerp(target, 1 - math.exp(-dt * 10))
		local travelled = ((at - before) * FLAT).Magnitude
		g.speed += (math.min(travelled / math.max(dt, 1e-3), 60) - g.speed) * (1 - math.exp(-dt * 6))
		if not g.keys then
			g.yaw = heading(spot)
		end
		local facing = heading(g.base)
		local turn = wrap(g.yaw - facing) * (1 - math.exp(-dt * (if g.keys and clock < g.last then 9 else 2.4)))
		g.turning += (math.clamp(math.abs(turn) / math.max(dt, 1e-3) / 0.8, 0, 1) - g.turning) * (1 - math.exp(-dt * 6))
		g.base = CF(at) * ANG(0, facing + turn, 0)
		local reach = 0.86 + 0.42 * math.clamp((g.speed - 16) / 12, 0, 1)
		local cycle = 2 * reach / DUTY * scale -- em contato, o pé anda para trás na mesma medida em que o corpo vai para a frente: não desliza
		local busy = math.max(math.clamp(g.speed / 6, 0, 1), g.turning)
		g.stride = if busy > 0.04 then (g.stride + (travelled + g.turning * dt * 14) / cycle) % 1 else g.stride
	end
	local walk, moving = math.clamp(g.speed / 6, 0, 1), math.max(math.clamp(g.speed / 6, 0, 1), g.turning)
	local half = (0.86 + 0.42 * math.clamp((g.speed - 16) / 12, 0, 1)) * walk
	local wave = g.stride * 2 * math.pi
	local s, c2 = sin(wave), math.cos(wave * 2)
	local breath, slow = sin(now * 1.3), sin(now * 0.45)

	-- com as espadas a postura é outra; na defesa (atributo "Blocking" de quem chamou), as lâminas se cruzam
	local blocking = g.owner ~= nil and g.owner:GetAttribute("Blocking") == true
	g.block += ((if blocking then 1 else 0) - g.block) * (1 - math.exp(-dt * 11))
	local steel, block = smooth(drawn), g.block
	-- a guarda de quem está parado: pés longe um do outro e joelhos dobrados. Fecha para andar e quase fecha para golpear
	g.stance += ((1 - moving) * (if g.keys and clock < g.last then 0.6 else 1) * rise - g.stance) * (1 - math.exp(-dt * 4.5))
	local wide = g.stance
	g.aside += ((if g.keys and clock < g.last then 0 else wide) - g.aside) * (1 - math.exp(-dt * 7)) -- de lado só parado: no golpe o quadril volta para a frente
	local aside = g.aside
	local sway = 0.5 + 0.5 * sin(now * 2.28) -- o balanço das lâminas de quem espera
	local pose = g.pose
	for _, l in ipairs(g.limbs) do
		local name = l.name
		local rest = CALM[name] or Vector3.zero
		if steel > 0 and ARMED[name] then
			rest = rest:Lerp(ARMED[name]:Lerp(ARMED2[name], sway):Lerp(CARRY[name] or ARMED[name], walk), steel)
		end
		if block > 0.01 and GUARD[name] then
			rest = rest:Lerp(GUARD[name], block)
		end
		if name == "Tronco" then
			rest += V(breath * 1.2 - 1 * walk + c2 * 1.8 * moving, s * 10 * walk + slow * 3 * (1 - walk), s * 4 * moving)
		elseif name == "Cabeca" then
			rest += V(-breath - c2 * 1.2 * moving + 2 * walk, slow * 7 * (1 - walk) - s * 9 * walk - rest.Y * (1 - aside), -s * 3 * moving)
		elseif name == "DBraco" then
			rest += V(-s * 20 * walk + breath * 1.4, 0, breath + 5 * walk)
		elseif name == "EBraco" then
			rest += V(s * 20 * walk + breath * 1.4, 0, -breath - 5 * walk)
		end
		pose[name] = acting(g, name, rest, clock)
	end
	local flap = sin(now * 1.5) * (if g.keys then 1 else 5) + c2 * 5 * walk
	pose.DAsaAlta += V(0, flap, flap * 0.5)
	pose.EAsaAlta -= V(0, flap, flap * 0.5)
	for i, m in ipairs({ "D", "E" }) do -- a ombreira acompanha só uma parte do braço
		local arm = pose[m .. "Braco"]
		pose[m .. "Ombro"] = V(arm.X * 0.12, 0, (arm.Z - (3 - 2 * i) * 60) * 0.35)
	end

	-- PERNAS: nos golpes da tecla C quem manda é a pose; andando ou parado, cada tornozelo segue a passada e o joelho dobra sozinho
	local plant = if g.low and g.keys then 1 - math.max(moving * 0.8, smooth((clock - g.last) / RETURN)) else 0
	local ankles, deep = {}, 0
	local posed, low = {}, math.huge
	for i, leg in ipairs(g.legs) do
		local m = if i == 1 then "D" else "E"
		local a, b = pose[m .. "Coxa"], pose[m .. "Canela"]
		local rel = CF(leg.hip) * ANG(rad(a.X), 0, 0) * ANG(0, 0, rad(a.Z)) * CF(-leg.hip) * CF(leg.knee) * ANG(rad(b.X), 0, 0) * CF(-leg.knee)
		posed[i] = rel * leg.ankle
		low = math.min(low, posed[i].Y)
	end
	for i, leg in ipairs(g.legs) do
		local phase = (g.stride + (i - 1) * 0.5) % 1
		local swing = 1 - DUTY
		local z, lift
		if phase < swing then -- no ar: de trás para a frente
			local u = phase / swing
			z, lift = half - 2 * half * smooth(u), sin(u * math.pi) ^ 0.8 * (0.36 + 0.42 * walk) * moving
			leg.down = false
		else
			z, lift = -half + 2 * half * (phase - swing) / DUTY, 0
			if not leg.down then
				leg.down = true
				if VigiaAlado.step and age > 1.2 and not g.leaveAt and moving > 0.3 then
					VigiaAlado.step((g.base * CF(V(leg.ankle.X, 0, z) * scale)).Position, 0.45 + 0.4 * walk, rider)
				end
			end
		end
		if now >= leg.seen then -- a altura do chão embaixo de cada pé (ladeira, calçada, beira do cais)
			leg.seen = now + 0.2
			local foot = (g.base * CF(V(leg.ankle.X, 0, z) * scale)).Position
			local floor = VfxFormas.land(foot, 26)
			leg.goal = math.clamp((floor.Y - foot.Y) / scale, -0.7, 0.7)
		end
		leg.y += (leg.goal - leg.y) * (1 - math.exp(-dt * 6))
		local plan = PLANTS[i]
		local home = V(leg.ankle.X * 1.06, 0, z):Lerp(V(leg.ankle.X * 2, 0, 0):Lerp(plan.at, if wide > 0.01 then math.min(1, aside / wide) else 0), wide) + V(0, ANKLE + lift + leg.y * (1 - lift), 0)
		local held = posed[i] + V(0, ANKLE - low, 0)
		ankles[i] = home:Lerp(held, plant)
		deep = math.max(deep, -leg.y)
	end
	local sink = (0.1 + 0.05 * moving + (1.42 + 0.06 * breath) * wide + deep + (0.04 + 0.05 * c2) * walk) * (1 - plant) + (low - ANKLE) * plant
	local body = CF(-s * 0.16 * moving * (1 - plant) + (0.3 * aside + slow * 0.12 * wide) * (1 - plant), -sink, 0.25 * aside * (1 - plant)) * ANG(0, SIDEWAYS * aside * (1 - plant), 0) -- parado, o peso passa devagar de uma perna para a outra
	local world: { [string]: CFrame } = {}
	for i, leg in ipairs(g.legs) do
		local m = if i == 1 then "D" else "E"
		local hip = body * leg.hip
		local rel = ankles[i] - hip
		local far = math.clamp(rel.Magnitude, 0.8, leg.thigh + leg.shin - 0.015)
		local way = rel.Unit
		local along = (leg.thigh ^ 2 - leg.shin ^ 2 + far * far) / (2 * far)
		local bend = V(leg.side * (0.2 + 0.5 * wide), 0, -1):Lerp(PLANTS[i].knee, aside) -- joelho para a frente e um pouco para fora
		bend = (bend - way * bend:Dot(way)).Unit
		local knee = hip + way * along + bend * math.sqrt(math.max(0, leg.thigh ^ 2 - along * along))
		local ankle = hip + way * far
		world[m .. "Coxa"] = CF(hip) * bone(knee - hip) * bone(leg.knee - leg.hip):Inverse() * CF(-leg.hip)
		world[m .. "Canela"] = CF(knee) * bone(ankle - knee) * bone(leg.ankle - leg.knee):Inverse() * CF(-leg.knee)
		local phase = (g.stride + (i - 1) * 0.5) % 1
		local tilt = if phase < 1 - DUTY then -sin(math.min(1, phase / (1 - DUTY) * 1.5) * math.pi) * 20 * walk * (1 - plant) else 0
		world[m .. "Garra"] = CF(ankle) * ANG(0, rad(-leg.side * 18 * (wide - aside) + PLANTS[i].turn * aside) * (1 - plant), 0) * ANG(rad(tilt), 0, 0) * CF(-leg.ankle) -- a sola fica reta no chão
	end

	-- encaixa peça por peça, da cintura para as pontas
	local fly = acting(g, "Voo", Vector3.zero, clock)
	local spin = if g.keys and clock < g.last then acting(g, "Giro", Vector3.zero, clock).Y else 0 -- termina sempre numa volta inteira
	local base = g.base * CF(fly.X * scale, (fly.Y - (if forge then 0 else 4) * (1 - rise) + gone * gone * 0.6) * scale, fly.Z * scale) * ANG(0, rad(spin), 0)
	for i, l in ipairs(g.limbs) do
		local rel = world[l.name]
		if not rel and FLAPS[string.sub(l.name, 2)] then
			rel = skirt(g, l, world, body, dt, s * walk)
			world[l.name] = rel
		elseif not rel then
			local a = pose[l.name] or Vector3.zero
			rel = (if l.parent then world[l.parent] or body else body) * CF(l.joint) * ANG(0, rad(a.Y), 0) * ANG(rad(a.X), 0, 0) * ANG(0, 0, rad(a.Z)) * CF(-l.joint)
			if VEIL[l.name] and drawn < 1 then -- a katana na asa (ou no caminho entre a asa e a mão)
				local side = if l.name == "DRaio" then 1 else -1
				local wing = (world[(if side == 1 then "D" else "E") .. "AsaAlta"] or body) * CFrame.lookAt(SHEATH * V(side, 1, 1), (SHEATH + SHEATH_WAY) * V(side, 1, 1))
				rel = wing:Lerp(rel * CF(l.joint), smooth(drawn)) * CF(-l.joint)
			end
			world[l.name] = rel
		end
		if VEIL[l.name] then -- a energia treme: a lâmina engrossa e afina sem parar
			local beat = 1 + 0.1 * sin(now * 23 + i) + 0.06 * sin(now * 41 + i * 2)
			l.part.Size = V(l.size.X * beat, l.size.Y * (0.7 + 0.3 * beat), l.size.Z) * scale
		end
		local mid = rel * CF(l.center)
		g.frames[i] = base * (CF(mid.Position * scale) * mid.Rotation)
		if l.name == "Cabeca" then
			g.face = g.frames[i]
		end
	end
	g.core = (base * CF(((world.Cabeca or body) * CORE) * scale)).Position
	g.host.CFrame = base * CF(0, 6 * scale, 0)
	workspace:BulkMoveTo(g.parts, g.frames, Enum.BulkMoveMode.FireCFrameChanged)
	local shown = smooth(age / (if g.arrive then 0.3 else g.rise * 0.7)) * (1 - smooth(gone))
	-- na Lança Relâmpago a espada da direita se desfaz e a energia dela vira a lança; depois acende de novo
	local lent = if g.lend then smooth((now - g.lend.from) / 0.2) * (1 - smooth((now - g.lend.back) / 0.4)) else 0
	local forging = forge ~= nil and not forge.done()
	if forging or shown ~= g.shown or lent ~= g.lent or drawn ~= g.drawn then
		g.shown, g.lent, g.drawn = shown, lent, drawn
		for i, p in ipairs(g.parts) do
			if p.Name ~= "Glow" then
				local here = if p.Name == "DRaio" or p.Name == "DNucleo" then 1 - lent else 1
				p.Transparency = 1 - (1 - (VEIL[p.Name] or CLEAR)) * shown * here * (if forging and forge then forge.seen(i) else 1) * (if BLADE[p.Name] then steel else 1) -- guardada na asa, a lâmina não aparece
			end
		end
		g.rim.FillTransparency, g.rim.OutlineTransparency = 1, 1 - 0.4 * shown
	end
	if forge then
		forge.step(g.base)
	end

	-- OLHOS: pretos. Só na chegada acendem em vermelho, e apagam antes do primeiro golpe
	local red = if g.arrive then smooth((age - g.arrive * 0.4) / (g.arrive * 0.06)) * (1 - smooth((age - g.arrive * 0.61) / (g.arrive * 0.1))) else 0
	if red ~= g.red then
		g.red = red
		for _, p in ipairs(g.glow) do
			p.Transparency = 1 - red
		end
		if g.ember then
			g.ember.Brightness = red * 3
		end
	end

	-- o BRILHO: uma estrela vermelha em cada olho, que abre de uma vez, cintila girando e some
	if g.arrive and g.glow[1] then
		local t = (age - g.arrive * 0.42) / (g.arrive * 0.24)
		if t > 0 and t < 1 then
			if #g.flare == 0 then
				g.flare = flares(g.model)
			end
			twinkle(g, t, now)
		elseif t >= 1 and #g.flare > 0 then
			for _, p in ipairs(g.flare) do
				p:Destroy()
			end
			g.flare = {}
		end
	end

	local cutting = false
	for i, hit in ipairs(g.hits) do
		cutting = cutting or (clock > hit - (if g.sweep then 0.42 else 0.2) and clock < hit + 0.1)
		if clock >= hit and g.done < i and not g.leaveAt then
			g.done = i
			if g.onHit then
				local which = g.blades[i] or 1
				local blade, hand = g.trails[which].Parent :: BasePart, g.fists[which].Parent :: BasePart
				task.spawn(g.onHit, i, if drawn > 0.5 then blade.CFrame * V(0, 0, -blade.Size.Z * 0.42) else hand.CFrame * V(0, -hand.Size.Y * 0.45, 0))
			end
		end
	end
	for _, trail in ipairs(g.trails) do
		trail.Enabled = cutting and gone == 0 and drawn > 0.5
	end
	for _, trail in ipairs(g.fists) do
		trail.Enabled = cutting and gone == 0 and drawn <= 0.5
	end
	g.mist.Enabled = gone == 0 and age >= 0
	local bright = gone == 0 and shown > 0.6
	if g.halos[1].Enabled ~= bright then
		for _, halo in ipairs(g.halos) do
			halo.Enabled = bright
		end
	end
end

-- a mesma peça serve para vários donos; sem ninguém em campo o laço não faz nada
RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	for rider, g in pairs(giants) do
		update(rider, g, math.min(dt, 0.1), now)
	end
end)

return VigiaAlado
