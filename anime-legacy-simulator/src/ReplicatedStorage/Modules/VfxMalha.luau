--!strict
-- VfxMalha (ModuleScript) — ReplicatedStorage > Modules > VfxMalha
-- Formas de energia esculpidas (malha "Energia") para qualquer poder. Roda só no CLIENTE. Raio 1 na origem:
--   Nucleo massa fervendo · Rede / Redemoinho fitas soltas em volta de uma esfera · Vortice espiral deitada · Onda aro partido, deitado
--   Labareda línguas de fogo em pé (altura 1, base na origem) · Chama parede de fogo já pintada, do amarelo ao vermelho (largura 2 em X; use cor branca)
--   Coroa explosão de pontas · Cauda casca que se abre em fitas para trás (a frente é o LookVector) · Disco matéria girando · Cosmo / Estrelas céu
-- E gelo (malha "Glaciar"): Cristal1..3 cachos em pé (altura 1, base na origem) · Lanca comprida (ponta no LookVector) · Placa cacos no chão
-- E a casca dos domínios (malha "Cupula": Caco1..32 que se encaixam numa meia esfera, e Trinca nas emendas) o céu e os juncos (malha "Santuario") e o templo (malha "Templo").
-- E a nuvem de explosão em estilo de desenho (malha "Nuvem"): Nuvem1..3 é o corpo e Miolo1..3 as manchas claras por cima dele.
-- E o corte de espada (malha "Corte"): meia-lua deitada de raio 1 que avança para +ângulo, com o meio em +X; Luz é a faixa clara do fio.
-- E o raio de verdade (malha "Faisca", usada pelo VfxFaisca): Fio1..3 vai de um ponto a outro, Estalo1..3 sai para todos os lados.
-- E a cúpula da Bijudama (malha "EstouroLuz", usada pelo VfxDomoLuz): Luz1 e Luz2 línguas e fios em volta de uma esfera de raio 1, Luz3 a franja no chão.
-- E a onda de ar de um rugido (malha "Sopro"): Sopro1..2, cone de raio 1 com a frente no LookVector e a parte de trás rasgada.
-- E as formas do instante do acerto (malha "Estouro", usadas pelo VfxVaria): estrela, coroa, redemoinho e corte que atravessa.
-- E a fera de raio do Sasuke (malha "Fera", usada pelo VfxKirin) e o inchaço do braço de borracha (malha "Borracha", usada pelo módulo Borracha).
-- E as peças dos lutadores (malha "Lutas"): folha, pétala, pena, espada, punho, lanterna... comprimento 2, com a ponta no LookVector.
-- E o fogo e a onda do Shinra (malha "Rastro"): Fogo1..3 língua em pé (altura 1, base na origem) e FogoLuz1..3 o miolo dela; Cometa (ponta no LookVector) e Mare, a onda que dobra para a frente.
-- Enquanto a malha não chega (ou se o Roblox não liberar), ready() é false, new() devolve nil e o poder usa só as partículas e fitas dele.

local Vfx = require(script.Parent:WaitForChild("Vfx"))
local SeaMesh = require(script.Parent:WaitForChild("SeaMesh"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local kit = Vfx.kit

local VfxMalha = {}

local BLACK = Color3.new(0, 0, 0)
local NAMES = { "Nucleo", "Rede", "Redemoinho", "Vortice", "Onda", "Coroa", "Cauda", "Labareda", "Chama", "Disco", "Cosmo", "Estrelas" }

export type Look = {
	Color: Color3,
	Life: number,
	Alpha: number?, -- transparência (padrão 0)
	Matte: boolean?, -- sem brilho próprio: para as cópias escuras que fazem a luz destacar no céu claro
}
export type Shape = { move: (cf: CFrame, size: Vector3) -> (), part: BasePart }

local ICE = { "Cristal1", "Cristal2", "Cristal3", "Lanca", "Placa" }

local EXTRA: { [string]: { string } } = { Templo = {}, Reflexo = {}, Santuario = { "Ceu", "Crescente", "Fio", "Tufo", "Espiga" }, Cupula = { "Trinca" }, Nuvem = { "Nuvem1", "Nuvem2", "Nuvem3", "Miolo1", "Miolo2", "Miolo3" },
	Corte = { "Largo", "LargoLuz", "Fino", "FinoLuz" },
	Faisca = { "Fio1", "Fio2", "Fio3", "Estalo1", "Estalo2", "Estalo3" },
	Estouro = { "EstouroPonta1", "EstouroPonta2", "EstouroCoroa1", "EstouroCoroa2", "EstouroGiro1", "EstouroRacha1" },
	Sopro = { "Sopro1", "Sopro2" },
	EstouroLuz = { "Luz1", "Luz2", "Luz3" },
	Nika = { "Gomo1", "Gomo2", "Gomo3", "Ponta", "Mecha1", "Mecha2", "Nuvem", "Raio", "RaioLuz", "Pe", "Sandalia" }, -- a nuvem, o cabelo e o raio do Gear 5 (tools/fauna/nika.py)
	Rastro = { "Fogo1", "Fogo2", "Fogo3", "FogoLuz1", "FogoLuz2", "FogoLuz3", "Cometa", "CometaLuz", "Mare", "MareEspuma", "Fenda", "Flor", "FlorMiolo", "Getsuga", "GetsugaLuz" },
	Duelos = { "Corvo", "Lobo", "PunhoTronco", "Espinho", "Rocha" },
	Lutas = { "Folha", "Petala", "Pena", "Lamina", "Punho", "Braco", "Lanterna", "Estrela", "Respingo1", "Respingo2", "Gota", "Carpa", "Bobina" },
	Fera = { "Cabeca", "Mandibula", "Galhada", "Crina", "Gomo", "GomoB", "Rabo", "Pata" },
	Borracha = { "Poente", "Funil" },
	Sabre = { "SabreLamina", "SabreCabo", "SabreBainha" },
	Vento = { "VentoJaqueta", "VentoManga", "VentoPerna", "VentoTouca", "VentoCacho1", "VentoCacho2", "VentoCacho3", "VentoCacho4", "VentoCacho5", "VentoCacho6", "VentoCacho7", "VentoCacho8", "VentoFita" } }
for i = 1, 32 do
	table.insert(EXTRA.Cupula, "Caco" .. i)
end
for i = 1, 40 do -- o Santuário Malevolente do arquivo do dono: uma malha só, em pedaços (todos com o meio do chão na origem e a frente em -Z)
	table.insert(EXTRA.Templo, "Templo" .. i)
	table.insert(EXTRA.Reflexo, "Reflexo" .. i) -- a fachada dele vista na água (VfxAgua)
end

local pieces: { [string]: SeaMesh.Piece } = {}
local prefix: { [string]: string } = {}
local frozen = false
local whole = false
task.defer(function() -- depois que o módulo inteiro existe: com as malhas já prontas nada aqui espera
	local found = SeaMesh.pieces("Energia")
	for _, name in ipairs(NAMES) do
		local piece = found[name]
		if not piece or not piece.part:IsA("MeshPart") then
			return
		end
		pieces[name] = piece
	end
	whole = true
	VfxMalha.lend()
	local ice = SeaMesh.pieces("Glaciar")
	for _, name in ipairs(ICE) do
		local piece = ice[name]
		if not piece or not piece.part:IsA("MeshPart") then
			return
		end
		pieces[name], prefix[name] = piece, "Glaciar"
	end
	frozen = true
	for species, names in pairs(EXTRA) do
		local found2 = SeaMesh.pieces(species)
		for _, name in ipairs(names) do
			local piece = found2[name]
			if piece and piece.part:IsA("MeshPart") then
				pieces[name], prefix[name] = piece, species
			end
		end
	end
end)

function VfxMalha.ready(): boolean
	return whole
end
function VfxMalha.icy(): boolean
	return frozen
end

-- esta forma já chegou? (as do domínio são as últimas da fila)
function VfxMalha.has(name: string): boolean
	return whole and pieces[name] ~= nil
end

-- todos os pedaços do templo do domínio já chegaram? devolve quantos são (0 = ainda não)
function VfxMalha.temple(): number
	local n = 0
	while pieces["Templo" .. (n + 1)] do
		n += 1
	end
	return if whole then n else 0
end

-- cópia da peça original de uma forma, para prender no corpo (roupa dos lutadores); nil se ainda não chegou
function VfxMalha.copy(name: string): (BasePart?, Vector3, Vector3)
	local piece = pieces[name]
	if not whole or not piece then
		return nil, Vector3.one, Vector3.zero
	end
	return piece.part:Clone(), piece.size, piece.center
end

-- uma forma parada, que o poder move a cada quadro com move(lugar, raio em cada eixo)
function VfxMalha.new(name: string, cf: CFrame, size: Vector3, look: Look): Shape?
	local piece = pieces[name]
	if not whole or not piece then
		return nil
	end
	local p = piece.part:Clone()
	p.Name = (prefix[name] or "Energia") .. name
	p.Material = if look.Matte then Enum.Material.SmoothPlastic else Enum.Material.Neon
	p.Color, p.Transparency = look.Color, look.Alpha or 0
	p.CastShadow = false
	p.Reflectance = if prefix[name] == "Glaciar" then 0.12 else 0
	local function move(to: CFrame, s: Vector3)
		p.Size = piece.size * s
		p.CFrame = to * CFrame.new(piece.center * s)
	end
	move(cf, size)
	p.Parent = kit.folder()
	kit.expire(p, look.Life)
	return { move = move, part = p }
end

export type Burst = {
	Color: Color3,
	Life: number,
	From: Vector3,
	To: Vector3,
	Turn: number?, -- quanto gira em torno do próprio eixo, em radianos
	Hold: number?, -- fração da vida antes de começar a afinar (padrão 0,35)
	Alpha: number?,
	Matte: boolean?, -- sem brilho próprio (sombras)
	Shade: boolean?, -- cópia escura por trás (some na qualidade baixa)
	Ease: ((t: number) -> number)?,
}
local alive = 0 -- quantas formas de `burst` existem agora
local function outQuint(t: number): number
	return 1 - (1 - t) ^ 5
end
-- a forma nasce, cresce e acaba AFINANDO e escurecendo (não fica só transparente). Não segura quem chama
function VfxMalha.burst(name: string, cf: CFrame, b: Burst): boolean
	if not whole then
		return false
	end
	local start = cf * CFrame.Angles(0, math.random() * 6.28, 0)
	local shape = VfxMalha.new(name, start, b.From, { Color = b.Color, Life = b.Life + 0.2, Alpha = b.Alpha, Matte = b.Matte }) :: Shape
	local shade = if b.Shade and Graphics.Current.Effects >= 0.6 then VfxMalha.new(name, start, b.From, { Color = b.Color:Lerp(BLACK, 0.88), Life = b.Life + 0.2, Alpha = 0.25, Matte = true }) else nil
	local hold, turn, ease = b.Hold or 0.35, b.Turn or 0, b.Ease or outQuint
	local dim = b.Color:Lerp(BLACK, 0.55)
	alive += 1
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local t = math.min(1, (os.clock() - t0) / b.Life)
			local fade = math.max(0, (t - hold) / (1 - hold))
			local spot = start * CFrame.Angles(0, turn * t, 0)
			local size = b.From:Lerp(b.To, ease(t))
			shape.move(spot, size)
			shape.part.Color = b.Color:Lerp(dim, fade)
			shape.part.Transparency = (b.Alpha or 0) + (1 - (b.Alpha or 0)) * fade * fade
			if shade then
				shade.move(spot * CFrame.Angles(0, 0.09, 0), size * 1.05)
				shade.part.Transparency = 0.25 + 0.75 * fade
			end
			if t >= 1 then
				break
			end
			task.wait()
		end
		alive -= 1
		shape.part:Destroy()
		if shade then
			shade.part:Destroy()
		end
	end)
	return true
end

-- empresta as formas para os anéis e as explosões de TODOS os poderes (Vfx.kit.ring e Vfx.kit.dome)
local CROWD = 26 -- acima disso, anéis e explosões voltam a ser só fitas e partículas, para não pesar
function VfxMalha.lend()
	local VfxDesenho = require(script.Parent:WaitForChild("VfxDesenho")) :: any -- só aqui: ele também precisa deste módulo
	Vfx.setSculpt({
		boom = VfxDesenho.boom, dust = VfxDesenho.dust, slash = VfxDesenho.slash,
		ring = function(center: CFrame, color: Color3, from: number, to: number, time: number, width: number): boolean
			local big = math.max(from, to)
			-- círculo que quase não muda de tamanho é aviso de área: continua uma linha limpa, fácil de ler
			if math.abs(to - from) < big * 0.2 or alive >= CROWD then
				return false
			end
			local tall = math.clamp(width * 2.4 + big * 0.12, 0.8, big)
			return VfxMalha.burst("Onda", center, { Color = color, Life = time * 1.15, From = Vector3.new(math.max(from, 0.1), tall * 0.5, math.max(from, 0.1)), To = Vector3.new(math.max(to, 0.1), tall, math.max(to, 0.1)),
				Turn = if to > from then 0.9 else -2.2, Hold = 0.3, Shade = big > 12 })
		end,
		dome = function(pos: Vector3, color: Color3, radius: number, time: number)
			if alive >= CROWD then
				return
			end
			local tilt = CFrame.new(pos) * CFrame.Angles(math.random() * 0.7 - 0.35, 0, math.random() * 0.7 - 0.35)
			local one = Vector3.one
			VfxMalha.burst("Coroa", tilt, { Color = color:Lerp(Color3.new(1, 1, 1), 0.35), Life = time * 0.75, From = one * radius * 0.2, To = one * radius * 0.95, Turn = 0.25, Hold = 0.1 })
			if radius < 12 then
				VfxMalha.burst("Rede", tilt, { Color = color, Life = time * 1.2, From = one * radius * 0.35, To = one * radius * 1.05, Turn = 1.4, Hold = 0.25 })
				return
			end
			-- explosão grande: as fitas ficariam grossas como canos. Duas frentes finas de choque, uma deitada e outra inclinada
			for i = 0, 1 do
				VfxMalha.burst("Onda", tilt * CFrame.Angles(i * 1.1, i * 2, i * 0.5), { Color = color, Life = time * 1.2, From = Vector3.new(0.3, 0.15, 0.3) * radius, To = Vector3.new(1.1 - i * 0.25, 0.5, 1.1 - i * 0.25) * radius, Turn = 1.2, Hold = 0.2, Shade = i == 0 })
			end
		end,
	})
end

return VfxMalha
