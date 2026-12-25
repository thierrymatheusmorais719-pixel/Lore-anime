--!strict
-- HudArte (ModuleScript) — ReplicatedStorage > Modules > HudArte
-- Os desenhos da interface: ícones dos menus, sinal de cada golpe e a moldura redonda da barra de habilidades. Roda só no CLIENTE.
-- São originais, feitos por tools/hud/desenhar.py, guardados em HudArt e montados na hora com EditableImage (nada para subir no Roblox).
-- Cada desenho é branco e o jogo pinta com ImageColor3. Se o Roblox não liberar a criação de imagens, entra um símbolo de texto.

local AssetService = game:GetService("AssetService")
local CarMesh = require(script.Parent:WaitForChild("CarMesh"))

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
	Repulsao = "repulsao", Dominio = "dominio", Lanterna = "flecha", Colheita = "santuario", Estrela = "meteoro", Colosso = "guerreiro", OlhoEterno = "despertar",
	Legiao = "guerreiro", Soberania = "santuario", ChamarVesper = "luaCorte", Cerco = "contra", CortePoente = "garra", QuedaMeioDia = "sol", MantoPenumbra = "escudo",
	PunhoIncandescente = "punhos", ChuteExplosivo = "choque", Deslocamento = "passo",
	CorteSombrio = "luaCorte", ImpactoAmaldicoado = "punhos", SequenciaDestrutiva = "cortes", Ruptura = "choque", PeleSombria = "escudo",
	CorteVeloz = "CorteHorizontal", InvestidaVento = "Investida", DancaLaminas = "cortes", OndaLamina = "CorteVertical", ReflexoAco = "contra",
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

local made: { [string]: Content | boolean } = {}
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
		local e = entries[name]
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
