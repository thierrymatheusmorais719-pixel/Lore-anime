--!strict
-- HudArte (ModuleScript) — ReplicatedStorage > Modules > HudArte
-- Os desenhos da interface: ícones dos menus, sinal de cada golpe e a moldura redonda da barra de habilidades. Roda só no CLIENTE.
-- São originais, feitos por tools/hud/desenhar.py, guardados em HudArt e montados na hora com EditableImage (nada para subir no Roblox).
-- Cada desenho é branco e o jogo pinta com ImageColor3. Se o Roblox não liberar a criação de imagens, entra um símbolo de texto.

local AssetService = game:GetService("AssetService")
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))
local PowerConfig = require(script.Parent:WaitForChild("PowerConfig"))

local HudArte = {}
local SHEETS = { "Sinais1", "Sinais2", "Sinais3", "Sinais4" }

-- golpe (Id) -> desenho
HudArte.Skills = {
	Skill = "aura", Ultimate = "estrelas",
	BalaFogo = "bala", ArranqueIgneo = "cometa", PilarFogo = "pilar", Supernova = "sol", AsasBrasa = "asas",
	LancasGelo = "lancas", TrilhaGlacial = "trilha", CampoCongelante = "floco", EraGlacial = "picos", ArmaduraGelo = "escudo",
	FaiscaCadeia = "cadeia", PassoRelampago = "passo", ChuvaRaios = "chuva", JulgamentoCeu = "tridente", ContraChoque = "contra",
	CorteDistancia = "garra", InvestidaBesta = "fera", RugidoBesta = "rugido", EsferaBesta = "esfera", MantoBesta = "mascara",
	AvancoKi = "cometa", OndaKi = "choque", EscudoKi = "escudo", SaltoCeruleo = "cometa", PilarAzul = "pilar", AsasAzuis = "asas",
	PassoVioleta = "passo", RaiosVioleta = "chuva", ContraVioleta = "contra", PassoPrateado = "esquiva", CemGolpes = "punhos", ContraPrateado = "contra",
	InvestidaCarmesim = "cometa", EsferaRuina = "esfera", EscudoCarmesim = "escudo", DobraEstelar = "orbita", ChuvaEstelar = "meteoro", EscudoEstelar = "escudo",
	EscudoInfinito = "escudo", EscudoLunar = "escudo", VooIndigo = "asas",
	Repulsao = "repulsao", Dominio = "dominio", Lanterna = "flecha", Colheita = "santuario", Estrela = "meteoro", Colosso = "guerreiro", OlhoEterno = "despertar", OlharTempestade = "despertar", GuardiaoImperfeito = "guerreiro",
	QuedaEclipse = "vazio",
	Legiao = "guerreiro", Soberania = "santuario", ChamarVesper = "luaCorte", Cerco = "contra", CortePoente = "garra", QuedaMeioDia = "sol", MantoPenumbra = "escudo",
	PunhoIncandescente = "punhos", ChuteExplosivo = "choque", Deslocamento = "passo",
	CorteSombrio = "luaCorte", ImpactoAmaldicoado = "punhos", SequenciaDestrutiva = "cortes", Ruptura = "choque", PeleSombria = "escudo",
	CorteVeloz = "CorteHorizontal", InvestidaVento = "Investida", DancaLaminas = "cortes", OndaLamina = "CorteVertical", ReflexoAco = "contra",
	CruzTormenta = "cortes", PisadaTrovao = "choque", VendavalAsas = "asas", LancaRelampago = "tridente", MergulhoAlado = "cometa", JuizoTempestade = "chuva", LaminasTormenta = "espada", -- golpes do Vigia
	-- especiais do Despertar
	RajadaKi = "bala", PassoKi = "passo", ColunaKi = "pilar", EstrelaKi = "estrelas", FogosFatuos = "bala", VooCeruleo = "cometa", SoproAzul = "chama", SolAzul = "sol",
	CadeiaVioleta = "cadeia", RelampagoVivo = "passo", LancaVioleta = "tridente", CeuRachado = "raio", PalmaVazia = "repulsao", SemRastro = "esquiva", MilGolpes = "punhos", SilencioPrata = "aura",
	RajadaRuina = "bala", AriteCarmesim = "cometa", CampoRuina = "choque", FimCarmesim = "esfera", PoeiraEstelar = "estrelas", BuracoMinhoca = "orbita", ChuvaCometas = "meteoro", ColisaoGalaxias = "vazio",
	CometaIgneo = "cometa", SoproInferno = "chama", ChuvaLancas = "lancas", Avalanche = "picos", SoproPolar = "geada", InvernoEterno = "floco",
	TeiaTrovao = "cadeia", CorpoTrovao = "raio", MarteloTrovao = "tridente", TempestadeFinal = "chuva", GarrasLoucas = "garra", BoteFera = "fera", UivoRubro = "rugido", LuaDevorada = "esfera",
	LuasNegras = "luaCorte", AbracoNoite = "esquiva", FomeSombria = "mascara", EclipseSombrio = "dominio",
	TresVentos = "CorteHorizontal", PassoSemSom = "passo", JardimLaminas = "prisma", HorizontePartido = "CorteColossal",
} :: { [string]: string }
-- Z (Skill) e V (Golpe Final) dos poderes antigos usam sempre os mesmos Ids: aqui o desenho certo de cada poder
HudArte.ByPower = {
	AuraIniciante = { Skill = "aura", Ultimate = "feixe" },
	ChamaAzul = { Skill = "chama", Ultimate = "sol" },
	RelampagoRoxo = { Skill = "raio", Ultimate = "tridente" },
	InstintoSuperior = { Skill = "choque", Ultimate = "feixe" },
	EnergiaDestruidora = { Skill = "choque", Ultimate = "feixe" },
	VazioCeleste = { Skill = "estrelas", Ultimate = "vazio" },
	InfinitoCeleste = { Skill = "atracao", Ultimate = "vazio" },
	CeifaLunar = { Skill = "cortes", Ultimate = "luaCorte" },
	RegenteCrepusculo = { Skill = "garra", Ultimate = "sol" },
	GuerraIndigo = { Skill = "chama", Ultimate = "CorteColossal" },
} :: { [string]: { [string]: string } }
HudArte.Emblem = { ImperadorChamas = "chama", ZeroAbsoluto = "floco", SenhorTrovao = "tridente", BestaInterior = "fera", LaminaVentania = "CorteVertical", CoracaoSombrio = "mascara" } :: { [string]: string }
-- as duas artes de cada personagem (J e U)
HudArte.ByHero = { { Arte = "orbita", Final = "sol" }, { Arte = "prisma", Final = "geada" }, { Arte = "raio", Final = "chuva" } } :: { { [string]: string } }
-- símbolos de texto usados pelos módulos de dados -> desenho
HudArte.FromText = {
	["👊"] = "treino", ["🌀"] = "espirito", ["❤️"] = "vida", ["💨"] = "esquiva", ["🛡️"] = "defesa", ["⚡"] = "ki", ["¥"] = "yen", ["💀"] = "mascara", ["🐾"] = "garra",
	["🔥"] = "chama", ["❄️"] = "floco", ["🩸"] = "cortes", ["💫"] = "estrelas", ["☠️"] = "mascara", ["💥"] = "choque",
} :: { [string]: string }
-- o que aparece quando não dá para criar imagens
local PLAIN: { [string]: string } = {
	festa = "👥", cla = "🏯", arvore = "🌳", personagem = "🥷", menu = "☰", loja = "🏪", mapa = "🧭", barco = "⛵", montaria = "🐋", ilha = "🏝️", treino = "👊",
	autoTreino = "🔥", autoFarm = "🏹", pvp = "⚔️", graficos = "✨", adm = "🛡️", inicio = "🏠", girar = "🔮", rebirth = "👑", correr = "👟", esquiva = "💨", defesa = "🛡️",
	ki = "⚡", yen = "¥", despertar = "👁️", fechar = "X", vida = "❤️", missao = "📜", espirito = "🌀", seta = "›", certo = "✓",
}

-- lutadores: cada um tem um símbolo e os golpes são montados com ele (símbolo + forma do golpe + especial), sem guardar um desenho por golpe
for _, id in ipairs(PowerConfig.Fighters) do
	local kit: any = PowerConfig.kit(id)
	HudArte.Emblem[id] = kit.Symbol
	for _, list in ipairs({ kit.Abilities, kit.Awake }) do
		local used: { [string]: number } = {}
		for _, a in ipairs(list) do
			-- o segundo e o terceiro golpes com a mesma forma usam outras montagens
			HudArte.Skills[a.Id] = kit.Symbol .. "@" .. a.Shape .. (if used[a.Shape] then tostring(used[a.Shape] + 1) else "") .. (if list == kit.Awake then "+" else "")
			used[a.Shape] = math.min(2, (used[a.Shape] or 0) + 1)
		end
	end
end

-- desenho que representa um poder nas listas: o do golpe supremo dele
function HudArte.power(powerId: string): string
	local mine = HudArte.ByPower[powerId]
	return (mine and mine.Ultimate) or HudArte.Emblem[powerId] or HudArte.Skills.Ultimate
end

-- desenho de um golpe; `hero` = número do personagem quando o golpe é uma arte dele
function HudArte.skill(id: string, powerId: string?, hero: number?): string
	local mine = if hero then HudArte.ByHero[hero] elseif powerId then HudArte.ByPower[powerId] else nil
	return (mine and mine[id]) or HudArte.Skills[id] or id
end

type Entry = { data: buffer, from: number, size: number }
local entries: { [string]: Entry } = {}
local ready = false
local function index()
	ready = true
	for _, name in ipairs(SHEETS) do
		local sheet = (require :: any)(script.Parent:WaitForChild("HudArt"):WaitForChild(name))
		local data = CarMesh.decode(sheet.Data)
		for i, id in ipairs(sheet.Names) do
			entries[id] = { data = data, from = (i - 1) * sheet.Size * sheet.Size, size = sheet.Size }
		end
	end
end

local function build(side: number, pixels: buffer): Content?
	local size = Vector2.new(side, side)
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = size })
	end)
	if not ok or not image then
		return nil
	end
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	return Content.fromObject(image)
end

-- montagem de cada forma: S = símbolos { x, y, tamanho, giro em graus, força }, L = riscos { x0, y0, x1, y1, grossura }, A = arcos { raio, de, até, grossura }
type Plan = { S: { { number } }, L: { { number } }?, A: { { number } }? }
local PLANS: { [string]: Plan } = {
	Bolt = { S = { { -0.1, 0.44, 0.46, -80, 1 }, { 0.38, 0, 0.56, -90, 1 }, { -0.1, -0.44, 0.46, -100, 1 } }, L = { { -0.9, 0.44, -0.56, 0.44, 0.07 }, { -0.8, 0, -0.2, 0, 0.09 }, { -0.9, -0.44, -0.56, -0.44, 0.07 } } },
	Dash = { S = { { 0.24, 0, 0.8, -90, 1 } }, L = { { -0.92, 0.42, -0.36, 0.42, 0.08 }, { -0.92, 0.14, -0.62, 0.14, 0.09 }, { -0.92, -0.14, -0.62, -0.14, 0.09 }, { -0.92, -0.42, -0.36, -0.42, 0.08 } } },
	Blink = { S = { { -0.5, -0.3, 0.42, 0, 0.45 }, { 0.36, 0.14, 0.72, 0, 1 } }, L = { { -0.24, -0.62, 0.06, -0.62, 0.07 }, { 0.2, -0.62, 0.32, -0.62, 0.07 } }, A = { { 0.92, 200, 250, 0.07 }, { 0.92, 20, 70, 0.07 } } },
	Burst = { S = { { 0, 0.52, 0.42, 0, 1 }, { 0.46, 0.26, 0.42, -60, 1 }, { 0.46, -0.26, 0.42, -120, 1 }, { 0, -0.52, 0.42, 180, 1 }, { -0.46, -0.26, 0.42, 120, 1 }, { -0.46, 0.26, 0.42, 60, 1 } }, A = { { 0.08, 0, 360, 0.16 } } },
	Lane = { S = { { 0.12, 0.12, 0.92, -45, 1 } }, L = { { -0.86, -0.4, -0.46, 0, 0.08 }, { -0.4, -0.86, 0, -0.46, 0.08 }, { -0.84, -0.84, -0.56, -0.56, 0.1 } } },
	Strikes = { S = { { -0.5, 0.22, 0.44, 180, 1 }, { 0, -0.06, 0.6, 180, 1 }, { 0.5, 0.3, 0.44, 180, 1 } }, L = { { -0.7, -0.82, 0.7, -0.82, 0.09 }, { 0, 0.62, 0, 0.92, 0.07 }, { -0.5, 0.74, -0.5, 0.94, 0.06 }, { 0.5, 0.82, 0.5, 0.96, 0.06 } } },
	Shield = { S = { { 0, 0, 0.6, 0, 1 } }, A = { { 0.8, 0, 360, 0.12 }, { 0.64, 0, 360, 0.04 } } },
	Counter = { S = { { 0, 0, 0.56, 0, 1 } }, A = { { 0.78, 20, 150, 0.16 }, { 0.78, 200, 330, 0.16 } } },
	Chain = { S = { { -0.58, -0.44, 0.4, 0, 1 }, { 0, 0.4, 0.46, 0, 1 }, { 0.58, -0.36, 0.4, 0, 1 } }, L = { { -0.42, -0.2, -0.18, 0.14, 0.07 }, { 0.18, 0.12, 0.42, -0.14, 0.07 } } },
	Orb = { S = { { 0, 0, 0.62, 0, 1 } }, A = { { 0.72, 0, 360, 0.05 }, { 0.9, 30, 110, 0.1 }, { 0.9, 150, 230, 0.1 }, { 0.9, 270, 350, 0.1 } } },
	Cone = { S = { { 0.4, 0, 0.5, -90, 1 }, { 0.24, 0.52, 0.44, -55, 1 }, { 0.24, -0.52, 0.44, -125, 1 } }, A = { { 0.12, 0, 360, 0.24 } }, L = { { -0.9, 0, -0.3, 0, 0.12 } } },
}
PLANS.Burst2 = { S = { { 0, 0.1, 0.66, 0, 1 } }, L = { { -0.86, -0.7, 0.86, -0.7, 0.1 }, { -0.6, -0.88, 0.6, -0.88, 0.07 } }, A = { { 0.88, 15, 60, 0.09 }, { 0.88, 120, 165, 0.09 } } }
PLANS.Lane2 = { S = { { -0.6, -0.36, 0.32, 0, 1 }, { -0.1, -0.16, 0.5, 0, 1 }, { 0.5, 0.12, 0.7, 0, 1 } }, L = { { -0.9, -0.84, 0.9, -0.84, 0.1 } } }
PLANS.Burst3 = { S = { { -0.36, -0.24, 0.5, 30, 1 }, { 0.36, -0.24, 0.5, -30, 1 }, { 0, 0.4, 0.52, 0, 1 } }, A = { { 0.92, 200, 340, 0.1 } } }
PLANS.Dash2 = { S = { { -0.42, -0.34, 0.4, -60, 0.6 }, { 0.3, 0.24, 0.68, -60, 1 } }, L = { { -0.92, -0.78, -0.2, -0.36, 0.08 }, { -0.5, -0.9, 0.24, -0.46, 0.08 } } }
PLANS.Dash3 = { S = { { 0.3, 0.34, 0.6, -90, 1 }, { 0.3, -0.42, 0.44, -90, 0.8 } }, L = { { -0.92, 0.34, -0.2, 0.34, 0.1 }, { -0.7, -0.42, -0.06, -0.42, 0.08 } } }
PLANS.Lane3, PLANS.Orb2, PLANS.Bolt2, PLANS.Cone2, PLANS.Blink2, PLANS.Strikes2 = PLANS.Burst3, PLANS.Shield, PLANS.Dash3, PLANS.Burst2, PLANS.Dash2, PLANS.Burst2
PLANS.Fly = { S = { { 0, 0.26, 0.72, 0, 1 } }, L = { { -0.42, -0.9, -0.42, -0.4, 0.08 }, { 0, -0.94, 0, -0.56, 0.09 }, { 0.42, -0.9, 0.42, -0.4, 0.08 } } }
-- desenha a montagem num bloco igual aos das folhas (4 bits de traço e 4 de brilho)
local function compose(name: string): Entry?
	local symbol, shape, awake = string.match(name, "^(%w+)@(%a+%d?)(%+?)$")
	local base, plan = if symbol then entries[symbol] else nil, if shape then PLANS[shape] else nil
	if not base or not plan then
		return nil
	end
	local n = base.size
	local out = buffer.create(n * n)
	local arcs = table.clone(plan.A or {})
	if awake == "+" then -- as especiais do Despertar ganham quatro cantoneiras
		for k = 0, 3 do
			table.insert(arcs, { 0.95, 30 + k * 90, 60 + k * 90, 0.09 })
		end
	end
	local pose = {}
	for i, s in ipairs(plan.S) do
		pose[i] = { s[1], s[2], math.cos(math.rad(s[4])) / s[3], math.sin(math.rad(s[4])) / s[3], s[5], s[3] * 1.05 }
	end
	for row = 0, n - 1 do
		for col = 0, n - 1 do
			local x, y = (col + 0.5) / n * 2 - 1, 1 - (row + 0.5) / n * 2
			local ink, glow = 0, 0
			for _, s in ipairs(pose) do
				local dx, dy = x - s[1], y - s[2]
				if math.abs(dx) < s[6] and math.abs(dy) < s[6] then
					local u, v = dx * s[3] + dy * s[4], -dx * s[4] + dy * s[3]
					local c, r = math.floor((u + 1) / 2 * n), math.floor((1 - v) / 2 * n)
					if c >= 0 and c < n and r >= 0 and r < n then
						local got = buffer.readu8(base.data, base.from + r * n + c)
						ink, glow = math.max(ink, got // 16 * s[5]), math.max(glow, got % 16 * s[5])
					end
				end
			end
			local near = 9 -- distância até o risco ou arco mais próximo, já descontada a grossura
			for _, l in ipairs(plan.L or {}) do
				local ex, ey = l[3] - l[1], l[4] - l[2]
				local k = math.clamp(((x - l[1]) * ex + (y - l[2]) * ey) / (ex * ex + ey * ey), 0, 1)
				near = math.min(near, math.sqrt((x - l[1] - ex * k) ^ 2 + (y - l[2] - ey * k) ^ 2) - l[5] / 2)
			end
			for _, a in ipairs(arcs) do
				local q = math.deg(math.atan2(y, x)) % 360
				if q >= a[2] and q <= a[3] then
					near = math.min(near, math.abs(math.sqrt(x * x + y * y) - a[1]) - a[4] / 2)
				end
			end
			ink = math.max(ink, math.clamp(0.5 - near * n / 2, 0, 1) * 15)
			glow = math.max(glow, math.clamp(1 - near / 0.16, 0, 1) * 9)
			buffer.writeu8(out, row * n + col, math.round(ink) * 16 + math.round(glow))
		end
	end
	return { data = out, from = 0, size = n }
end

local made: { [string]: Content | boolean } = {}

-- desenhos COLORIDOS dos golpes (HudArt/Cores1..N, feitos por tools/hud/icones_cor.py). Cada folha só é aberta quando um desenho dela aparece
type Painted = { sheet: any, at: number }
local painted: { [string]: Painted }? = nil
local opened: { [any]: buffer } = {}
local function catalog(): { [string]: Painted }
	local list = painted
	if not list then
		list = {}
		painted = list
		pcall(function()
			for _, module in ipairs(script.Parent:WaitForChild("HudArt"):GetChildren()) do
				if string.sub(module.Name, 1, 5) == "Cores" then
					local sheet = (require :: any)(module)
					for i, id in ipairs(sheet.Names) do
						(list :: any)[id] = { sheet = sheet, at = i - 1 }
					end
				end
			end
		end)
	end
	return list :: any
end
-- nome do desenho colorido de um golpe, ou nil (os poderes antigos continuam com o sinal branco)
function HudArte.color(id: string, powerId: string?, hero: number?): string?
	local list = catalog()
	local mine = if hero then "Tripulacao" .. hero .. "." .. id else (powerId or "") .. "." .. id
	return if list[mine] then mine elseif not hero and list[id] then id else nil
end
-- põe o desenho colorido na peça; false = não deu, e quem chama usa o sinal branco
function HudArte.paint(icon: GuiObject, name: string): boolean
	local key = "cor:" .. name
	if made[key] == nil then
		made[key] = false
		local e = catalog()[name]
		pcall(function()
			local sheet = e.sheet
			local data = opened[sheet] or CarMesh.decode(sheet.Data)
			opened[sheet] = data
			local n, colors = sheet.Size * sheet.Size, sheet.Colors
			local from = e.at * (n + colors * 3)
			local pixels = buffer.create(n * 4)
			for i = 0, n - 1 do -- 2 bits de borda e 6 da cor na paleta
				local v = buffer.readu8(data, from + colors * 3 + i)
				local c = from + (v % 64) * 3
				buffer.writeu32(pixels, i * 4, buffer.readu8(data, c) + buffer.readu8(data, c + 1) * 0x100 + buffer.readu8(data, c + 2) * 0x10000 + (v // 64) * 85 * 0x1000000)
			end
			made[key] = build(sheet.Size, pixels) or false
		end)
	end
	local image = made[key]
	if not image or not icon:IsA("ImageLabel") then
		return false
	end
	(icon :: any).ImageContent = image
	local plain = icon:FindFirstChild("Plain") :: TextLabel?
	if plain then
		plain.Text = ""
	end
	return true
end
-- `glow` = só o brilho em volta do traço
local function picture(name: string, glow: boolean): Content?
	local key = if glow then name .. "+" else name
	local known = made[key]
	if known ~= nil then
		return if known == false then nil else known :: Content
	end
	made[key] = false
	pcall(function()
		if not ready then
			index()
		end
		local e = entries[name] or compose(name)
		if e then
			local pixels = buffer.create(e.size * e.size * 4)
			for i = 0, e.size * e.size - 1 do
				local v = buffer.readu8(e.data, e.from + i)
				buffer.writeu32(pixels, i * 4, 0x00FFFFFF + (if glow then v % 16 else v // 16) * 17 * 0x1000000)
			end
			made[key] = build(e.size, pixels) or false
		end
	end)
	local done = made[key]
	return if done == false then nil else done :: Content
end

-- a moldura de ferro dos golpes, em cinza
function HudArte.ring(): Content?
	local known = made["#aro"]
	if known == nil then
		made["#aro"] = false
		pcall(function()
			local art = (require :: any)(script.Parent:WaitForChild("HudArt"):WaitForChild("Aro"))
			local data = CarMesh.decode(art.Data)
			local pixels = buffer.create(art.Size * art.Size * 4)
			for i = 0, art.Size * art.Size - 1 do
				buffer.writeu32(pixels, i * 4, buffer.readu8(data, i * 2) * 0x010101 + buffer.readu8(data, i * 2 + 1) * 0x1000000)
			end
			made["#aro"] = build(art.Size, pixels) or false
		end)
		known = made["#aro"]
	end
	return if known == false then nil else known :: Content
end

-- troca o desenho (ou o símbolo de reserva) de uma peça criada por HudArte.put
function HudArte.set(icon: GuiObject, name: string, glow: boolean?)
	local id = HudArte.FromText[name] or name
	local image = picture(id, glow == true)
	if icon:IsA("ImageLabel") then
		(icon :: any).ImageContent = image or Content.none
		local plain = icon:FindFirstChild("Plain") :: TextLabel?
		if plain then
			plain.Text = if image or glow then "" else PLAIN[id] or (if #name <= 12 and not name:match("^%w+$") then name else "✦")
		end
	end
end

-- cria o desenho `name` dentro de `parent`, no meio, ocupando `size` da peça
function HudArte.put(parent: Instance, name: string, size: number, color: Color3?, glow: boolean?): ImageLabel
	local l = Instance.new("ImageLabel")
	l.Name = if glow then "Glow" else "Icon"
	l.AnchorPoint, l.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	l.Size = UDim2.fromScale(size, size)
	l.BackgroundTransparency = 1
	l.ScaleType = Enum.ScaleType.Fit -- em botão largo o desenho não estica
	l.ImageColor3 = color or Color3.new(1, 1, 1)
	l.ZIndex = 3
	if not glow then
		local plain = Instance.new("TextLabel")
		plain.Name = "Plain"
		plain.Size = UDim2.fromScale(1, 1)
		plain.BackgroundTransparency = 1
		plain.Font = Enum.Font.GothamBold
		plain.TextScaled = true
		plain.TextColor3 = Color3.new(1, 1, 1)
		plain.Text = ""
		plain.ZIndex = 3
		plain.Parent = l
	end
	HudArte.set(l, name, glow)
	l.Parent = parent
	return l
end

return HudArte
