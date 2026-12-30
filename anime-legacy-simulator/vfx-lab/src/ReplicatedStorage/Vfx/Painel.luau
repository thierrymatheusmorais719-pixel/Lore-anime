--!strict
-- Painel (ModuleScript) — ReplicatedStorage > Vfx > Painel. Só desenha a tela e avisa o que foi tocado.
-- Nenhum efeito é ligado aqui: quem decide é StarterPlayerScripts > Laboratorio.

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Config = require(script.Parent:WaitForChild("Config"))

local Painel = {}

local FUNDO, LINHA, TEXTO, FRACO = Color3.fromRGB(20, 22, 28), Color3.fromRGB(38, 42, 52), Color3.fromRGB(238, 240, 245), Color3.fromRGB(158, 165, 180)
local RAPIDO = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function novo(classe: string, props: { [string]: any }, filhos: { Instance }?): any
	local i = Instance.new(classe) :: any
	for k, v in props do
		if k ~= "Parent" then
			i[k] = v
		end
	end
	for _, f in filhos or {} do
		f.Parent = i
	end
	i.Parent = props.Parent
	return i
end
local function canto(px: number): Instance
	return novo("UICorner", { CornerRadius = UDim.new(0, px) })
end
local function texto(t: string, tam: number, cor: Color3, forte: boolean?, extra: { [string]: any }?): TextLabel
	local p: { [string]: any } = { BackgroundTransparency = 1, Text = t, TextSize = tam, TextColor3 = cor, Font = if forte then Enum.Font.BuilderSansBold else Enum.Font.BuilderSans, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Size = UDim2.new(1, 0, 0, tam + 4), AutomaticSize = Enum.AutomaticSize.Y }
	for k, v in extra or {} do
		p[k] = v
	end
	return novo("TextLabel", p)
end
local function botao(t: string, clique: () -> (), extra: { [string]: any }?): TextButton
	local p: { [string]: any } = { Text = t, TextSize = 15, TextColor3 = TEXTO, Font = Enum.Font.BuilderSansMedium, BackgroundColor3 = LINHA, AutoButtonColor = true, Size = UDim2.new(1, 0, 0, 36), BorderSizePixel = 0 }
	for k, v in extra or {} do
		p[k] = v
	end
	local b: TextButton = novo("TextButton", p, { canto(8) })
	b.Activated:Connect(clique)
	return b
end

export type Avisos = {
	escolhe: (id: string) -> (), toca: () -> (), para: () -> (), ajusta: (nome: string, valor: number, soltou: boolean) -> (), cor: (i: number) -> (),
	quem: (i: number) -> (), qualidade: (nome: string) -> (), fundo: () -> (),
}
export type Tela = { mostra: (id: string, cor: number, vestida: boolean) -> (), quem: (i: number) -> (), qualidade: (nome: string) -> (), numeros: (t: string) -> (), valores: (t: string) -> (), dano: (onde: BasePart, quanto: number) -> () }

function Painel.monta(pai: Instance, avisos: Avisos): Tela
	local gui: ScreenGui = novo("ScreenGui", { Name = "VfxPainel", ResetOnSpawn = false, DisplayOrder = 20, Parent = pai })
	local caixa: Frame = novo("Frame", { Name = "Caixa", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.new(0.3, 0, 0.94, -56), BackgroundColor3 = FUNDO, BorderSizePixel = 0, Parent = gui }, {
		canto(12), novo("UISizeConstraint", { MinSize = Vector2.new(252, 200), MaxSize = Vector2.new(330, 820) }),
	})
	local lista: ScrollingFrame = novo("ScrollingFrame", { Name = "Lista", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -118), Position = UDim2.new(0, 0, 0, 8), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = FRACO, Parent = caixa }, {
		novo("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		novo("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) }),
	})
	local ordem = 0
	local function entra(g: any): any
		ordem += 1
		g.LayoutOrder = ordem
		g.Parent = lista
		return g
	end

	-- lista de efeitos
	local ids: { string } = {}
	for id in Config.Efeitos do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return Config.Efeitos[a].Ordem < Config.Efeitos[b].Ordem
	end)
	entra(texto("Efeitos", 20, TEXTO, true))
	local linhas: { [string]: TextButton } = {}
	for _, id in ids do
		local f = Config.Efeitos[id]
		linhas[id] = entra(botao("", function()
			avisos.escolhe(id)
		end, { Name = id, Size = UDim2.new(1, 0, 0, 44) }))
		texto(f.Nome, 16, TEXTO, true, { Position = UDim2.new(0, 14, 0, 4), Size = UDim2.new(1, -20, 0, 20), AutomaticSize = Enum.AutomaticSize.None, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Parent = linhas[id] })
		texto(f.Tipo .. " · " .. f.Categoria, 13, FRACO, false, { Position = UDim2.new(0, 14, 0, 23), Size = UDim2.new(1, -20, 0, 16), AutomaticSize = Enum.AutomaticSize.None, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Parent = linhas[id] })
		novo("Frame", { Name = "Cor", BackgroundColor3 = f.Cores[1].Lista[2], BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 8), Size = UDim2.new(0, 4, 1, -16), Parent = linhas[id] }, { canto(2) })
	end
	local frase = entra(texto("", 14, FRACO))

	local function escolhas(titulo: string, nomes: { string }, clique: (i: number) -> ()): (i: number) -> ()
		entra(texto(titulo, 14, FRACO, true))
		local faixa: Frame = entra(novo("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34) }, { novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) }))
		local bs: { TextButton } = {}
		for i, n in nomes do
			bs[i] = botao(n, function()
				clique(i)
			end, { LayoutOrder = i, TextSize = 14, Size = UDim2.new(1 / #nomes, -6 + 6 / #nomes, 1, 0), Parent = faixa })
		end
		return function(qual: number)
			for i, b in bs do
				b.BackgroundColor3 = if i == qual then TEXTO else LINHA
				b.TextColor3 = if i == qual then FUNDO else TEXTO
			end
		end
	end
	local NOMES = { "Auto", "Baixa", "Media", "Alta" }
	local marcaQuem = escolhas("Quem faz", { "Eu", "R6", "R15" }, avisos.quem)
	-- cores: os botões trocam de nome conforme o efeito
	entra(texto("Cores", 14, FRACO, true))
	local faixaCor: Frame = entra(novo("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34) }))
	local cores: { TextButton } = {}
	for i = 1, 2 do
		cores[i] = botao("", function()
			avisos.cor(i)
		end, { TextSize = 14, Position = UDim2.new((i - 1) / 2, if i == 1 then 0 else 3, 0, 0), Size = UDim2.new(0.5, -3, 1, 0), Parent = faixaCor })
	end

	-- controles deslizantes
	local arrasta: ((x: number, soltou: boolean) -> ())? = nil
	for _, a in Config.Ajustes do
		local rotulo = entra(texto("", 14, FRACO, true))
		local trilho: TextButton = entra(botao("", function() end, { Name = a.Nome, Size = UDim2.new(1, 0, 0, 26), AutoButtonColor = false }))
		local cheio: Frame = novo("Frame", { BackgroundColor3 = FRACO, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = trilho }, { canto(8) })
		local function mostra(v: number)
			rotulo.Text = string.format("%s  %.2f", a.Nome, v)
			cheio.Size = UDim2.fromScale((v - a.Min) / (a.Max - a.Min), 1)
		end
		mostra(a.Padrao)
		trilho.InputBegan:Connect(function(entrada: InputObject)
			if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
				local function anda(x: number, soltou: boolean)
					local f = math.clamp((x - trilho.AbsolutePosition.X) / math.max(1, trilho.AbsoluteSize.X), 0, 1)
					local v = math.round((a.Min + (a.Max - a.Min) * f) * 20) / 20
					mostra(v)
					avisos.ajusta(a.Nome, v, soltou)
				end
				arrasta = anda
				lista.ScrollingEnabled = false -- no celular o dedo arrasta o controle, não a lista
				anda(entrada.Position.X, false)
			end
		end)
	end
	UserInputService.InputChanged:Connect(function(entrada: InputObject)
		if arrasta and (entrada.UserInputType == Enum.UserInputType.MouseMovement or entrada.UserInputType == Enum.UserInputType.Touch) then
			arrasta(entrada.Position.X, false)
		end
	end)
	UserInputService.InputEnded:Connect(function(entrada: InputObject)
		if arrasta and (entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch) then
			local f = arrasta
			arrasta = nil
			lista.ScrollingEnabled = true
			f(entrada.Position.X, true)
		end
	end)

	local marcaQualidade = escolhas("Qualidade", { "Auto", "Baixa", "Média", "Alta" }, function(i)
		avisos.qualidade(NOMES[i])
	end)
	entra(botao("Trocar dia e noite", avisos.fundo))
	entra(texto("Valores para copiar no Config", 14, FRACO, true))
	local valores: TextBox = entra(novo("TextBox", { Text = "", TextSize = 13, TextColor3 = TEXTO, Font = Enum.Font.RobotoMono, BackgroundColor3 = LINHA, BorderSizePixel = 0, TextEditable = false, ClearTextOnFocus = false, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 58) }, { canto(8), novo("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }) }))

	-- rodapé fixo
	local numeros = texto("", 13, FRACO, false, { Position = UDim2.new(0, 12, 1, -106), Size = UDim2.new(1, -24, 0, 34), AutomaticSize = Enum.AutomaticSize.None, TextYAlignment = Enum.TextYAlignment.Center, Parent = caixa })
	local toca = botao("", avisos.toca, { Name = "Toca", TextSize = 18, Font = Enum.Font.BuilderSansBold, Position = UDim2.new(0, 12, 1, -62), Size = UDim2.new(0.66, -15, 0, 50), Parent = caixa })
	botao("Parar", avisos.para, { Name = "Para", Position = UDim2.new(0.66, 3, 1, -62), Size = UDim2.new(0.34, -15, 0, 50), Parent = caixa })
	local abre = botao("VFX", function() end, { Name = "Abre", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -150), Size = UDim2.fromOffset(56, 44), Parent = gui })
	abre.Activated:Connect(function()
		caixa.Visible = not caixa.Visible
	end)

	caixa.Visible = UserInputService.KeyboardEnabled or not UserInputService.TouchEnabled -- no celular começa fechado, para não cobrir o direcional

	local tela = {} :: Tela
	function tela.mostra(id: string, cor: number, vestida: boolean)
		local f = Config.Efeitos[id]
		local viva = f.Cores[cor].Lista[2]
		for i, linha in linhas do
			linha.BackgroundColor3 = if i == id then Color3.fromRGB(62, 68, 84) else LINHA
		end
		frase.Text = f.Frase
		for i, b in cores do
			b.Text = f.Cores[i].Nome
			b.BackgroundColor3 = if i == cor then f.Cores[i].Lista[2] else LINHA
			b.TextColor3 = if i == cor then FUNDO else TEXTO
		end
		toca.Text = if f.Tipo ~= "Aura" then "Tocar" elseif vestida then "Tirar" else "Vestir"
		toca.TextColor3 = FUNDO
		TweenService:Create(toca, RAPIDO, { BackgroundColor3 = viva:Lerp(Color3.new(1, 1, 1), 0.25) }):Play()
	end
	tela.quem = marcaQuem
	function tela.qualidade(nome: string)
		marcaQualidade(table.find(NOMES, nome) or 1)
	end
	function tela.numeros(t: string)
		numeros.Text = t
	end
	function tela.valores(t: string)
		valores.Text = t
	end
	function tela.dano(onde: BasePart, quanto: number)
		local placa: BillboardGui = novo("BillboardGui", { Adornee = onde, Size = UDim2.fromOffset(120, 44), StudsOffsetWorldSpace = Vector3.new(math.random(-10, 10) / 10, 2.2, 0), AlwaysOnTop = true, MaxDistance = 160, ResetOnSpawn = false, Parent = gui })
		local n = texto(tostring(quanto), if quanto >= 18 then 34 else 24, TEXTO, true, { Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.2, Parent = placa })
		TweenService:Create(placa, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = placa.StudsOffsetWorldSpace + Vector3.yAxis * 2.4 }):Play()
		TweenService:Create(n, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.45), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(0.8, function()
			placa:Destroy()
		end)
	end
	return tela
end

return Painel
