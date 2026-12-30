--!strict
-- VfxGolpes (ModuleScript) — ReplicatedStorage > Modules > VfxGolpes
-- Os efeitos do pacote do dono do jogo (ReplicatedStorage > Modelos > Golpes, feito por tools/modelos) nos ATAQUES dos lutadores de anime.
-- PLANO diz, golpe por golpe, qual efeito aparece em cada momento: `voa` (junto do que anda), `bate` (em cada acerto) e `fim` (no último ou no fim do caminho).
-- O desenho de cada lutador (LutasMarcas) continua o mesmo; aqui entra o efeito por cima, nos mesmos tempos do servidor. O Gear 5 não usa o pacote.
-- Só desenho, no CLIENTE: o dano é do servidor (Combat.Elementos). Tudo se apaga sozinho e há um limite de efeitos ao mesmo tempo.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local Modelos = require(script.Parent:WaitForChild("Modelos"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)

local VfxGolpes = {}
VfxGolpes.Big = 1.35 -- aumento geral, por cima dos tamanhos do plano
VfxGolpes.Most = 16 -- efeitos do pacote ao mesmo tempo, somando todos os jogadores à vista

-- diâmetro do que se vê de cada efeito no arquivo, em studs. O número é o da folha de teste do pacote
local WIDE: { [string]: number } = {
	BolaDeFogo = 12, -- 77
	Hiken = 13, -- 5
	Chama = 8, -- 57
	Choque = 5, -- 27
	FogoGrande = 26, -- 11
	AcertoFogo = 10, -- 67
	GiroFogo = 5, -- 78
	Riscos = 4.6, -- 12
	Corte = 8.4, -- 72
	Aneis = 8, -- 44
	Faisca = 8, -- 13
	Estrela = 10, -- 14
	Soco = 6, -- 71
	SocoForte = 6.5, -- 70
	Azul = 10, -- 41
	Escuro = 30, -- 58
	Impacto = 9, -- 95
	Estilhaco = 22, -- 24
	Redemoinho = 13, -- 56
	Puxao = 7, -- 4
	Bolha = 7, -- 47
	Raios = 6, -- 26
	Tempestade = 14, -- 19
	EstilhacoRoxo = 22, -- 23
}

-- { efeito, tamanho em raios do golpe, cor? }. Sem cor, o efeito fica como veio no arquivo
type Look = { [number]: any }
type Plan = { voa: Look?, bate: Look?, outro: Look?, fim: Look? } -- `outro` se reveza com `bate` nos golpes de vários acertos
local RED, GREEN, WATER, PURPLE, JADE, AZURE = rgb(255, 44, 40), rgb(110, 255, 90), rgb(70, 170, 255), rgb(170, 80, 255), rgb(70, 240, 170), rgb(90, 170, 255)
local PLANO: { [string]: Plan } = {
	-- NARUTO: os Rasengans já são o arquivo dele; aqui, os socos dos clones e os estouros
	VendavalBaseZ = { bate = { "Faisca", 1.7 } }, VendavalBaseX = { bate = { "Soco", 0.9 }, outro = { "Faisca", 0.7 } }, VendavalBaseC = { bate = { "Faisca", 1.6 } },
	VendavalBaseV = { bate = { "Soco", 0.5 }, fim = { "SocoForte", 0.8 } }, VendavalBaseF = { bate = { "Soco", 1 } },
	VendavalAltaZ = { bate = { "Azul", 1.6 } }, VendavalAltaX = { bate = { "SocoForte", 0.8 }, outro = { "Soco", 0.8 } }, VendavalAltaC = { bate = { "Faisca", 2 } },
	VendavalAltaV = { bate = { "Faisca", 0.5 }, fim = { "Azul", 1 } }, VendavalAltaF = { bate = { "SocoForte", 0.8 } },
	VendavalSenninZ = { bate = { "Azul", 1.4 } }, VendavalSenninX = { bate = { "SocoForte", 0.9 }, outro = { "Soco", 1 } }, VendavalSenninC = { bate = { "Faisca", 1.2 } },
	VendavalSenninV = { voa = { "Hiken", 0.22 }, bate = { "FogoGrande", 0.4 } }, VendavalRikudouZ = { fim = { "AcertoFogo", 1.8 } },
	-- SASUKE: a Bola de Fogo é o efeito do arquivo; o fogo negro usa a bomba escura. O Chidori, o Kirin e o Susanoo são de raio de verdade e ficam como estão
	ArcoVoltaicoBaseX = { voa = { "BolaDeFogo", 0.8 }, bate = { "FogoGrande", 1.9 }, fim = { "AcertoFogo", 1.5 } },
	ArcoVoltaicoBaseC = { bate = { "Faisca", 0.9 }, fim = { "Choque", 0.9 } }, ArcoVoltaicoBaseV = { bate = { "Riscos", 1.2, AZURE } }, ArcoVoltaicoBaseF = { bate = { "Faisca", 1 } },
	ArcoVoltaicoAltaZ = { fim = { "Faisca", 1.8 } }, ArcoVoltaicoAltaX = { bate = { "Escuro", 1.7 } },
	-- ITIGO: cortes vermelhos e a energia que se parte em cacos
	UmbralBaseZ = { fim = { "Corte", 1.9, RED } }, UmbralBaseX = { bate = { "Corte", 1.3, RED } }, UmbralBaseC = { bate = { "Riscos", 1, RED }, outro = { "Aneis", 0.9, RED }, fim = { "Corte", 1.6, RED } },
	UmbralBaseV = { bate = { "Estilhaco", 1.2 } }, UmbralBaseF = { bate = { "Corte", 1, RED } },
	UmbralAltaZ = { fim = { "Corte", 2, RED } }, UmbralAltaX = { bate = { "Corte", 1.6, RED } }, UmbralAltaC = { bate = { "Estilhaco", 1.5 } },
	UmbralAltaV = { bate = { "Corte", 1, RED }, fim = { "Estilhaco", 1.9 } },
	-- ZORO: cortes, riscos cruzados e anéis de lâmina, no verde dele
	MoncaoBaseZ = { bate = { "Riscos", 1.3, GREEN }, fim = { "Corte", 1.6, GREEN } }, MoncaoBaseX = { bate = { "Aneis", 1.5, GREEN } }, MoncaoBaseC = { fim = { "Corte", 1.9, GREEN } },
	MoncaoBaseV = { bate = { "Riscos", 1.8, GREEN } }, MoncaoBaseF = { bate = { "Faisca", 0.9, GREEN } },
	MoncaoAltaZ = { fim = { "Corte", 2, GREEN } }, MoncaoAltaX = { bate = { "Aneis", 1.6, GREEN }, fim = { "Riscos", 1.2, GREEN } }, MoncaoAltaC = { bate = { "Riscos", 2, GREEN } },
	MoncaoAltaV = { bate = { "Riscos", 1.6, GREEN }, outro = { "Aneis", 1.8, GREEN }, fim = { "Corte", 2.4, GREEN } }, MoncaoAltaF = { bate = { "Corte", 1, GREEN } },
	-- LUFFY sem despertar: só o impacto do punho. O Gear 5 (Alta) não entra aqui
	MolaRubraBaseZ = { fim = { "Soco", 1.4 } }, MolaRubraBaseX = { bate = { "Soco", 0.8 }, fim = { "SocoForte", 1 } }, MolaRubraBaseC = { bate = { "Soco", 1.5 } }, MolaRubraBaseV = { bate = { "SocoForte", 1 } },
	-- SHINRA: chamas nos pés e chutes que giram em fogo
	RastroSolarBaseZ = { voa = { "Chama", 0.7 }, bate = { "AcertoFogo", 1.9 } }, RastroSolarBaseX = { voa = { "Chama", 0.8 }, bate = { "GiroFogo", 1.7 } },
	RastroSolarBaseC = { bate = { "GiroFogo", 0.9 }, fim = { "AcertoFogo", 1.5 } }, RastroSolarBaseV = { voa = { "Chama", 0.7 }, bate = { "FogoGrande", 1.8 } },
	RastroSolarAltaZ = { voa = { "Hiken", 0.8 }, bate = { "FogoGrande", 1.8 } }, RastroSolarAltaX = { bate = { "AcertoFogo", 1 }, outro = { "GiroFogo", 1 }, fim = { "FogoGrande", 1.6 } },
	RastroSolarAltaC = { bate = { "GiroFogo", 1.5 } }, RastroSolarAltaV = { bate = { "FogoGrande", 1.3 } },
	-- BENIMARU: labaredas, a roda e as bolas de fogo
	FornalhaBaseZ = { voa = { "Hiken", 0.12 }, bate = { "AcertoFogo", 0.17 } }, FornalhaBaseX = { bate = { "GiroFogo", 1.3 } }, FornalhaBaseC = { bate = { "FogoGrande", 1.4 } },
	FornalhaBaseV = { voa = { "BolaDeFogo", 0.36 }, bate = { "FogoGrande", 1.4 } }, FornalhaBaseF = { bate = { "AcertoFogo", 1 } },
	FornalhaAltaZ = { voa = { "BolaDeFogo", 0.55 }, bate = { "FogoGrande", 1.7 } }, FornalhaAltaX = { bate = { "AcertoFogo", 0.8 } }, FornalhaAltaC = { bate = { "FogoGrande", 1.6 } },
	FornalhaAltaV = { bate = { "FogoGrande", 1.4 }, fim = { "AcertoFogo", 0.9 } }, FornalhaAltaF = { bate = { "FogoGrande", 1.1 } },
	-- GOKU: socos e explosões azuis de energia. O Kamehameha é o arquivo dele e fica como está
	ZeniteBaseZ = { bate = { "Azul", 1.5 } }, ZeniteBaseX = { bate = { "Soco", 0.8 }, fim = { "SocoForte", 1.1 } }, ZeniteBaseC = { bate = { "Faisca", 1.3 } },
	ZeniteAltaX = { bate = { "Soco", 0.9 }, outro = { "Faisca", 0.8 }, fim = { "SocoForte", 1.2 } }, ZeniteAltaC = { bate = { "Azul", 1.9 } }, ZeniteAltaV = { bate = { "Azul", 1.4 } },
	-- TANJIRO: água nos cortes comuns; no Despertar, o Sol
	EstuarioBaseZ = { fim = { "Riscos", 1.9, WATER } }, EstuarioBaseX = { bate = { "Riscos", 1.8, WATER } }, EstuarioBaseC = { bate = { "Aneis", 1.5, WATER } }, EstuarioBaseV = { bate = { "Corte", 1.8, WATER } },
	EstuarioBaseF = { bate = { "Corte", 1, WATER } }, EstuarioAltaZ = { voa = { "Chama", 0.6 }, fim = { "AcertoFogo", 1.8 } }, EstuarioAltaX = { bate = { "GiroFogo", 1 }, outro = { "AcertoFogo", 1 }, fim = { "FogoGrande", 1.6 } },
	EstuarioAltaC = { voa = { "Chama", 0.8 }, bate = { "AcertoFogo", 1.8 } }, EstuarioAltaV = { voa = { "Hiken", 0.6 }, fim = { "FogoGrande", 1.8 } },
	-- GOJO: o azul, o vermelho e o Vazio Roxo chamam o pacote de dentro da própria cena (VfxInfinito e VfxVazio); o domínio continua como era
	ParalaxeBaseC = { bate = { "Bolha", 1.6 }, fim = { "Azul", 0.8 } }, ParalaxeBaseV = { voa = { "Redemoinho", 0.8 }, bate = { "Azul", 1.5 } }, ParalaxeBaseF = { bate = { "Bolha", 1.2 }, fim = { "Azul", 0.7 } }, ParalaxeAltaF = { bate = { "Bolha", 1.4 }, fim = { "Azul", 0.8 } },
	-- SUKUNA: cortes vermelhos e a flecha de fogo
	RupturaBaseZ = { fim = { "Corte", 1.9, RED } }, RupturaBaseX = { bate = { "Riscos", 1.4, RED } }, RupturaBaseC = { bate = { "SocoForte", 0.8 }, outro = { "Riscos", 0.9, RED } },
	RupturaBaseV = { voa = { "Hiken", 0.32 }, bate = { "FogoGrande", 1.4 } }, RupturaBaseF = { bate = { "Riscos", 1, RED } },
	RupturaAltaZ = { fim = { "Riscos", 2.1, RED } }, RupturaAltaX = { bate = { "SocoForte", 0.9 }, outro = { "Corte", 1, RED } }, RupturaAltaC = { voa = { "Hiken", 0.5 }, bate = { "FogoGrande", 1.8 } },
	RupturaAltaV = { bate = { "Riscos", 0.7, RED }, outro = { "Aneis", 0.8, RED } },
	-- SUNG JINWOO: impacto roxo, estrela e a bomba de sombra
	PenumbraBaseZ = { fim = { "Estrela", 1.9, PURPLE } }, PenumbraBaseX = { bate = { "Impacto", 1.8, PURPLE } }, PenumbraBaseC = { bate = { "Impacto", 1.4, PURPLE } }, PenumbraBaseV = { bate = { "Escuro", 1.3 }, fim = { "Impacto", 0.8, PURPLE } },
	PenumbraBaseF = { bate = { "Impacto", 1, PURPLE } }, PenumbraAltaZ = { bate = { "Impacto", 0.6, PURPLE }, outro = { "Estrela", 0.6, PURPLE } }, PenumbraAltaX = { bate = { "Estrela", 1.8, PURPLE } },
	PenumbraAltaC = { bate = { "Escuro", 1.6 } }, PenumbraAltaV = { bate = { "Estrela", 0.5, PURPLE }, outro = { "Impacto", 0.5, PURPLE } }, PenumbraAltaF = { bate = { "Impacto", 1, PURPLE } },
	-- KAKASHI: raio no corpo e faísca no acerto
	TrovoadaBaseZ = { voa = { "Choque", 0.8 }, bate = { "Faisca", 1.8 } }, TrovoadaBaseX = { bate = { "Faisca", 1.1 } }, TrovoadaBaseC = { bate = { "Faisca", 1.5 } }, TrovoadaBaseV = { bate = { "Faisca", 0.45 } },
	TrovoadaBaseF = { bate = { "Faisca", 1 } }, TrovoadaAltaZ = { fim = { "Faisca", 1.8 } }, TrovoadaAltaX = { bate = { "Faisca", 1.1 } }, TrovoadaAltaC = { voa = { "Choque", 0.7 }, bate = { "Faisca", 1.6 } },
	TrovoadaAltaV = { bate = { "Azul", 1.3 } }, TrovoadaAltaF = { bate = { "Faisca", 1 } },
	-- SHISUI: os mesmos cortes, em jade
	MiragemBaseZ = { bate = { "Riscos", 1.6, JADE } }, MiragemBaseX = { bate = { "Riscos", 0.9, JADE }, outro = { "Aneis", 1, JADE }, fim = { "Corte", 1.5, JADE } }, MiragemBaseC = { bate = { "Riscos", 1, JADE } },
	MiragemBaseV = { fim = { "Aneis", 1.6, JADE } }, MiragemBaseF = { bate = { "Corte", 1, JADE } }, MiragemAltaZ = { bate = { "Riscos", 1.6, JADE } },
	MiragemAltaX = { bate = { "Riscos", 0.8, JADE }, outro = { "Corte", 0.9, JADE }, fim = { "Aneis", 1.3, JADE } }, MiragemAltaC = { bate = { "Riscos", 1, JADE } }, MiragemAltaV = { fim = { "Faisca", 1.6, JADE } },
	-- ITUCHI: fogo no sopro, sombra nos corvos e corte vermelho
	CorvosBaseX = { bate = { "Escuro", 1.6 } }, CorvosBaseC = { voa = { "BolaDeFogo", 0.1 }, bate = { "FogoGrande", 0.24 } }, CorvosBaseV = { bate = { "Escuro", 1.3 } }, CorvosBaseF = { bate = { "Escuro", 1.1 } },
	CorvosAltaZ = { fim = { "Corte", 1.9, RED } }, CorvosAltaX = { bate = { "Escuro", 1.8 } }, CorvosAltaC = { bate = { "Aneis", 1.4, RED } }, CorvosAltaV = { bate = { "Escuro", 0.55 } }, CorvosAltaF = { bate = { "Estilhaco", 1.2 } },
}
VfxGolpes.Plano, VfxGolpes.Wide = PLANO, WIDE

-- os lutadores em que o efeito do pacote faz o papel da fumaça e da forma genéricas do acerto (LutasMarcas)
local COVER: { [number]: boolean } = { [3] = true, [4] = true, [6] = true, [7] = true, [8] = true, [9] = true, [10] = true, [11] = true, [12] = true, [13] = true, [14] = true, [15] = true }
function VfxGolpes.covers(index: number): boolean
	return COVER[index] == true and VfxGolpes.ready()
end

-- a defesa do Gojo, quando devolve o golpe: só a bolha do pacote, sem a nuvem do elemento
function VfxGolpes.clean(a: any): boolean
	return a.Marca == 10 and VfxGolpes.ready()
end

local shelf: Instance? = nil
function VfxGolpes.ready(): boolean
	if not shelf then
		shelf = Modelos.find("Golpes", 0.05)
	end
	return shelf ~= nil
end

type Item = { e: ParticleEmitter, size: NumberSequence, speed: NumberRange, push: Vector3, z: number }
type Point = { a: Attachment, at: CFrame }
local function scaled(seq: NumberSequence, k: number): NumberSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		list[i] = NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)
	end
	return NumberSequence.new(list)
end
-- troca a cor e guarda o branco: o miolo claro do efeito continua claro
local function tinted(seq: ColorSequence, color: Color3): ColorSequence
	local list = {}
	for i, p in ipairs(seq.Keypoints) do
		local c = p.Value
		local top, low = math.max(c.R, c.G, c.B), math.min(c.R, c.G, c.B)
		list[i] = ColorSequenceKeypoint.new(p.Time, Color3.new(0, 0, 0):Lerp(color:Lerp(WHITE, low * 0.4), top))
	end
	return ColorSequence.new(list)
end

local BLAZE = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 226, 130)), ColorSequenceKeypoint.new(0.35, rgb(255, 146, 40)), ColorSequenceKeypoint.new(1, rgb(255, 62, 16)) })
local FLAMES = { "6571027709", "6706234595", "400367266" }
local alive = 0
function VfxGolpes.count(): number
	return alive
end
type Copy = { host: Part, items: { Item }, scale: (k: number) -> (), done: () -> () }
local function copy(name: string, cf: CFrame, color: Color3?): Copy?
	if not VfxGolpes.ready() or alive >= VfxGolpes.Most or Graphics.Current.Effects <= 0 or not kit.visible(cf.Position) then
		return nil
	end
	local found = (shelf :: Instance):FindFirstChild(name)
	if not found then
		return nil
	end
	local host = found:Clone() :: Part
	host.Name = "Golpe" .. name
	host.CFrame = cf
	local items: { Item }, points: { Point } = {}, {}
	for _, d in ipairs(host:GetDescendants()) do
		if d:IsA("ParticleEmitter") then
			if color then
				d.Color = tinted(d.Color, color)
			elseif name == "FogoGrande" and d.Name ~= "Wave" then -- no arquivo ela é toda vermelha: aqui nasce amarela e vai ficando laranja, como fogo
				d.Color = BLAZE
			end
			for _, id in ipairs(FLAMES) do -- as chamas de fundo transparente: na frente do céu claro, toda somada à luz, a chama virava branco
				if string.find(d.Texture, id, 1, true) then
					d.LightEmission *= 0.45
				end
			end
			table.insert(items, { e = d, size = d.Size, speed = d.Speed, push = d.Acceleration, z = d.ZOffset })
		elseif d:IsA("Attachment") then
			table.insert(points, { a = d, at = d.CFrame })
		end
	end
	alive += 1
	local over = false
	return {
		host = host, items = items,
		scale = function(k)
			for _, q in ipairs(points) do
				q.a.CFrame = CFrame.new(q.at.Position * k) * q.at.Rotation
			end
			for _, q in ipairs(items) do
				q.e.Size, q.e.Speed = scaled(q.size, k), NumberRange.new(q.speed.Min * k, q.speed.Max * k)
				q.e.Acceleration, q.e.ZOffset = q.push * k, q.z * k
			end
		end,
		done = function()
			if not over then
				over = true
				alive -= 1
				host:Destroy()
			end
		end,
	}
end

-- ESTOURA: solta tudo de uma vez. `size` = diâmetro em studs
function VfxGolpes.hit(name: string, cf: CFrame, size: number, color: Color3?): boolean
	local c = copy(name, cf, color)
	if not c then
		return false
	end
	c.scale(size / (WIDE[name] or 8))
	c.host.Parent = kit.folder()
	local last, few = 0.2, math.clamp(Graphics.Current.Effects, 0.3, 1)
	for _, q in ipairs(c.items) do
		last = math.max(last, q.e.Lifetime.Max)
		q.e:Emit(math.max(1, math.round(q.e.Rate * few)))
		if name == "FogoGrande" or name == "Escuro" then -- a explosão tem corpo: uma segunda leva sai logo atrás da primeira
			task.delay(0.09, function()
				if c.host.Parent then
					q.e:Emit(math.max(1, math.round(q.e.Rate * few * (if q.speed.Max > 0 then 1.6 else 0))))
				end
			end)
		end
	end
	task.delay(last + 0.1, c.done)
	return true
end

-- FICA: ligado por `time` segundos no lugar que `at` disser a cada quadro (t de 0 a 1); no fim, as últimas partículas terminam sozinhas
function VfxGolpes.ride(name: string, at: (t: number) -> CFrame, size: number, time: number, color: Color3?): boolean
	local c = copy(name, at(0), color)
	if not c then
		return false
	end
	c.scale(size / (WIDE[name] or 8))
	local few, tail = math.clamp(Graphics.Current.Effects, 0.3, 1) * 0.55, 0.2 -- no jogo passa depressa: metade das partículas já enche
	for _, q in ipairs(c.items) do
		q.e.Rate *= few
		q.e.Enabled = true
		tail = math.max(tail, q.e.Lifetime.Max)
	end
	c.host.Parent = kit.folder()
	task.delay(time + tail + 1, c.done) -- aconteça o que acontecer, não fica nada para trás
	task.spawn(function()
		local born = os.clock()
		while os.clock() - born < time and c.host.Parent do
			c.host.CFrame = at((os.clock() - born) / time)
			task.wait()
		end
		for _, q in ipairs(c.items) do
			q.e.Enabled = false
		end
		task.wait(tail)
		c.done()
	end)
	return true
end

local function aim(p: Vector3, dir: Vector3): CFrame
	return CFrame.lookAt(p, p + dir)
end
local LOOP: { [string]: boolean } = { BolaDeFogo = true, Hiken = true, Chama = true, Choque = true, Redemoinho = true, Puxao = true, Raios = true, Tempestade = true }
-- um momento do plano; os que ficam ligados aparecem por um instante
local function show(look: Look?, p: Vector3, dir: Vector3, radius: number)
	if not look then
		return
	end
	local name: string, size = look[1], math.clamp(radius * look[2] * VfxGolpes.Big, 2, 80)
	if LOOP[name] then
		VfxGolpes.ride(name, function() return aim(p, dir) end, size, 0.3, look[3])
	else
		VfxGolpes.hit(name, aim(p, dir), size, look[3])
	end
end

-- acompanha um golpe do começo ao fim. É o VfxElementos quem chama, junto com o desenho do lutador: `s` é a mesma cena, e os tempos são as mesmas contas do LutaKit
function VfxGolpes.play(s: any)
	local a = s.ability
	local plan = PLANO[a.Id]
	if not plan or not (s.mine or kit.visible(s.pos)) then
		return
	end
	local dir: Vector3 = if s.dir.Magnitude > 0.01 then s.dir.Unit else Vector3.new(0, 0, -1)
	local shape: string, pos: Vector3 = a.Shape, s.pos
	local cast = if type(s.time) == "number" then s.time else a.CastTime
	local size = if type(s.more) == "number" then s.more else a.Size
	local function fly(from: Vector3, dist: number, time: number)
		local look = plan.voa
		if look then
			VfxGolpes.ride(look[1], function(t) return aim(from + dir * dist * t, dir) end, math.clamp(a.Size * look[2] * VfxGolpes.Big, 2, 40), time, look[3])
		end
	end
	local function last(p: Vector3)
		show(plan.bate, p, dir, a.Size)
		show(plan.fim, p, dir, a.Size)
	end
	if s.more == "bate" or s.more == "quebra" then -- a investida que acertou, ou o escudo que devolveu o golpe
		last(pos)
	elseif s.more == "golpe" then -- um dos vários que caem do alto
		show(if plan.outro and math.random() < 0.5 then plan.outro else plan.bate, pos + Vector3.new(0, 1.5, 0), dir, a.Size)
	elseif s.more == "tiro" then
		local dist = if type(s.time) == "number" then s.time else a.Range
		local time = dist / a.Speed
		fly(pos + dir * 3 + Vector3.new(0, 1, 0), dist - 3, time)
		task.wait(time)
		last(pos + dir * dist)
	elseif type(s.more) == "string" or a.Corre or shape == "Shield" or shape == "Counter" or shape == "Fly" or shape == "Orb" or shape == "Strikes" then
		return -- o começo desses golpes não tem efeito do pacote
	elseif shape == "Burst" then
		task.wait(cast)
		for i = 1, a.Hits do
			local many = a.Hits > 1
			local off = if many then (dir * math.random() * 0.4 + dir:Cross(Vector3.yAxis) * (math.random() - 0.5) * 0.7) * size + Vector3.new(0, math.random() * 2, 0) else Vector3.zero
			show(if plan.outro and i % 2 == 0 then plan.outro else plan.bate, pos + off, dir, size)
			if i < a.Hits then
				task.wait(a.Interval)
			end
		end
		show(plan.fim, pos, dir, size)
	elseif shape == "Lane" then
		task.wait(cast)
		local time = a.Range / a.Speed
		show(plan.bate, pos + dir * 5, dir, size)
		fly(pos, a.Range, time)
		task.wait(time)
		show(plan.fim, pos + dir * a.Range, dir, size)
	elseif shape == "Dash" then
		local dist = if type(s.more) == "number" then s.more else a.Range
		local time = if type(s.time) == "number" then s.time else dist / a.Speed
		fly(pos, dist, time)
		task.wait(time)
		last(pos + dir * dist)
	elseif shape == "Blink" then
		last(pos + dir * (if type(s.more) == "number" then s.more else a.Range))
	elseif shape == "Cone" then
		task.wait(cast)
		local reach = a.Range * 0.7
		fly(pos + dir * 3 + Vector3.new(0, 1, 0), reach, 0.4)
		task.wait(0.22)
		last(pos + dir * reach * 0.75)
	elseif shape == "Bolt" then
		local dist = if type(s.more) == "number" then s.more else a.Range
		local n = if type(s.time) == "number" then s.time else a.Hits
		task.wait(a.CastTime + dist / a.Speed)
		for i = 1, n do
			show(plan.bate, pos + dir * dist, dir, a.Size)
			if i < n then
				task.wait(a.Interval)
			end
		end
	end
end

-- SOCO, CHUTE E CORTE do clique, quando acerta: { comum, o quinto da sequência }
local PUNCH: { [string]: { Look } } = {
	Vendaval = { { "Soco", 4 }, { "SocoForte", 9 } }, ArcoVoltaico = { { "Riscos", 5, AZURE }, { "Faisca", 9 } }, Umbral = { { "Riscos", 5, RED }, { "Corte", 10, RED } },
	MolaRubra = { { "Soco", 4 }, { "SocoForte", 9 } }, RastroSolar = { { "GiroFogo", 4.5 }, { "AcertoFogo", 11 } }, Fornalha = { { "GiroFogo", 4.5 }, { "AcertoFogo", 11 } },
	Zenite = { { "Soco", 4.5 }, { "SocoForte", 10 } }, Estuario = { { "Riscos", 5, WATER }, { "Aneis", 10, WATER } }, Paralaxe = { { "Soco", 4.5, AZURE }, { "Azul", 10 } }, Ruptura = { { "SocoForte", 4 }, { "Riscos", 10, RED } },
	Penumbra = { { "Impacto", 4.5, PURPLE }, { "Impacto", 11, PURPLE } }, Trovoada = { { "Faisca", 4.5 }, { "Faisca", 10 } }, Miragem = { { "Riscos", 5, JADE }, { "Corte", 10, JADE } }, Corvos = { { "Riscos", 5, RED }, { "Corte", 10, RED } },
}
VfxGolpes.Punch = PUNCH
function VfxGolpes.punch(who: any, from: Vector3, target: Vector3, step: number, delay: number)
	local id = if typeof(who) == "Instance" then who:GetAttribute("EquippedPower") else nil
	local pair = if type(id) == "string" then PUNCH[id] else nil
	if not pair or (id == "MolaRubra" and who:GetAttribute("Awakened")) then -- o Gear 5 tem os golpes dele
		return
	end
	local look = pair[if step >= 5 then 2 else 1]
	local way = (target - from) * Vector3.new(1, 0.3, 1)
	task.delay(delay, function()
		VfxGolpes.hit(look[1], aim(target, if way.Magnitude > 0.1 then way.Unit else Vector3.new(0, 0, -1)), look[2], look[3])
	end)
end

return VfxGolpes
