--!strict
-- Laboratorio (LocalScript) — StarterPlayer > StarterPlayerScripts. Liga o painel, o servidor e o Tocador.
-- Teclas: T toca/veste o efeito escolhido · Y para tudo. No celular e no controle, use os botões do painel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local Vfx = ReplicatedStorage:WaitForChild("Vfx")
local Config = require(Vfx:WaitForChild("Config"))
local Malhas = require(Vfx:WaitForChild("Malhas"))
local Qualidade = require(Vfx:WaitForChild("Qualidade"))
local Tocador = require(Vfx:WaitForChild("Tocador"))
local Painel = require(Vfx:WaitForChild("Painel"))
local remoto = ReplicatedStorage:WaitForChild("VfxRemote") :: RemoteEvent

local eu = Players.LocalPlayer
local escolhido, cor, quem = "GelecaPop", 1, 1
local ajustes: { [string]: number } = {}
for _, a in Config.Ajustes do
	ajustes[a.Nome] = a.Padrao
end
local livreEm: { [string]: number } = {} -- recarga no aparelho, só para o botão não mentir; quem vale é a do servidor
local meuGolpe: { [string]: Tocador.Vivo } = {}
local tela: Painel.Tela

local function ator(): Model?
	if quem == 1 then
		return eu.Character
	end
	local pasta = workspace:FindFirstChild("Bonecos")
	return (pasta and pasta:FindFirstChild(if quem == 2 then "Boneco R6" else "Boneco R15")) :: Model?
end
local function parametros(id: string, qualCor: number): { [string]: any }
	local p: { [string]: any } = { Cores = Config.Efeitos[id].Cores[qualCor].Lista }
	for nome, v in ajustes do
		p[nome] = v
	end
	return p
end
local function atualiza()
	local a = ator()
	local viva = a and Tocador.aura(a)
	tela.mostra(escolhido, cor, viva ~= nil and viva.id == escolhido)
	tela.valores(string.format("%s: Tamanho = %.2f, Intensidade = %.2f, Velocidade = %.2f, Cores[%d]", escolhido, ajustes.Tamanho, ajustes.Intensidade, ajustes.Velocidade, cor))
end

-- alvo de treino mais no centro da frente (nem colado, nem além do alcance); sem nenhum, 20 studs adiante
local function mira(raiz: BasePart, alcance: number): Vector3
	local melhor, certo = raiz.Position + raiz.CFrame.LookVector * 20, 0.5
	local pasta = workspace:FindFirstChild("Bonecos")
	for _, m in if pasta then pasta:GetChildren() else {} do
		local r = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and string.sub(m.Name, 1, 4) == "Alvo" then
			local reto = r.Position - raiz.Position
			local reta = raiz.CFrame.LookVector:Dot(reto.Unit)
			if reto.Magnitude < alcance and reto.Magnitude > 10 and reta > certo then
				melhor, certo = r.Position, reta
			end
		end
	end
	return melhor
end

local function toca()
	local a = ator()
	local raiz = a and a:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not a or not raiz then
		return
	end
	local ficha = Config.Efeitos[escolhido]
	if ficha.Tipo == "Aura" then
		local viva = Tocador.aura(a)
		local tira = viva ~= nil and viva.id == escolhido
		if quem == 1 then
			remoto:FireServer("veste", if tira then "" else escolhido, cor) -- volta como atributo do personagem
		else
			Tocador.veste(a, if tira then nil else escolhido, parametros(escolhido, cor), true)
			atualiza()
		end
		return
	end
	local agora, chave = os.clock(), escolhido .. quem
	if agora < (livreEm[chave] or 0) then
		return
	end
	local antigo = meuGolpe[chave]
	if antigo then
		antigo.para(true)
	end
	livreEm[chave] = agora + (if quem == 1 then (ficha.Recarga or 1) / math.min(1, ajustes.Velocidade) else 0.3)
	local alvo = mira(raiz, ficha.Alcance or 45)
	local vivo = Tocador.toca(escolhido, a, { p = parametros(escolhido, cor), meu = true, alvo = alvo }) -- desenha já, sem esperar a internet
	if vivo then
		meuGolpe[chave] = vivo
		if quem == 1 then
			remoto:FireServer("toca", escolhido, alvo, cor, ajustes.Velocidade)
		end
	end
end

local function para()
	Tocador.paraTudo()
	table.clear(meuGolpe)
	if eu.Character and eu.Character:GetAttribute("Aura") then
		remoto:FireServer("veste", "")
	end
	atualiza()
end

local function reveste() -- tamanho e cor são usados na montagem: a aura é montada de novo
	local a = ator()
	local viva = a and Tocador.aura(a)
	if a and viva and viva.id == escolhido then
		Tocador.veste(a, escolhido, parametros(escolhido, cor), true)
	end
end

local noite = Lighting.ClockTime
tela = Painel.monta(eu:WaitForChild("PlayerGui"), {
	escolhe = function(id)
		if id ~= escolhido then
			escolhido, cor = id, 1
		end
		atualiza()
	end,
	toca = toca,
	para = para,
	ajusta = function(nome, valor, soltou)
		ajustes[nome] = valor
		local a = ator()
		local viva = a and Tocador.aura(a)
		if viva and nome == "Velocidade" then
			viva.ctx.p.Velocidade = valor
		elseif soltou then
			reveste()
		end
		if soltou then
			atualiza()
		end
	end,
	cor = function(i)
		cor = i
		if quem == 1 and eu.Character and eu.Character:GetAttribute("Aura") == escolhido then
			remoto:FireServer("veste", escolhido, cor)
		else
			reveste()
		end
		atualiza()
	end,
	quem = function(i)
		quem = i
		tela.quem(i)
		atualiza()
	end,
	qualidade = function(nome)
		Qualidade.escolhe(nome)
		tela.qualidade(nome)
		reveste()
	end,
	fundo = function()
		Lighting.ClockTime = if Lighting.ClockTime == noite then 13 else noite
	end,
})
Qualidade.inicia()
tela.quem(1)
tela.qualidade("Auto")
atualiza()

-- auras de todo mundo, pelo atributo que só o servidor escreve
local function acompanha(player: Player)
	local function personagem(c: Model)
		local function muda()
			local id = c:GetAttribute("Aura") :: string?
			local n = (c:GetAttribute("AuraCor") :: number?) or 1
			local ficha = if id then Config.Efeitos[id] else nil
			if player == eu then
				Tocador.veste(c, if ficha then id else nil, if ficha and id then parametros(id, n) else nil, true)
				atualiza()
			else
				Tocador.veste(c, if ficha then id else nil, if ficha then { Cores = ficha.Cores[n].Lista } else nil, false)
			end
		end
		c:GetAttributeChangedSignal("Aura"):Connect(muda)
		c:GetAttributeChangedSignal("AuraCor"):Connect(function()
			if c:GetAttribute("Aura") and Tocador.aura(c) then
				muda()
			end
		end)
		if c:GetAttribute("Aura") then
			c:WaitForChild("HumanoidRootPart", 10)
			muda()
		end
	end
	player.CharacterAdded:Connect(personagem)
	if player.Character then
		personagem(player.Character)
	end
end

remoto.OnClientEvent:Connect(function(tipo: string, a: any, b: any, c: any, d: any)
	if tipo == "toca" and typeof(a) == "Instance" and Config.Efeitos[b] then
		Tocador.toca(b, a, { p = { Cores = Config.Efeitos[b].Cores[d].Lista }, meu = false, alvo = c })
	elseif tipo == "nao" then
		local vivo = meuGolpe[a .. 1]
		if vivo then
			vivo.para(true) -- o servidor não aceitou: o desenho sai na hora
		end
	elseif tipo == "dano" and typeof(a) == "Instance" then
		local onde = a:FindFirstChild("Head") :: BasePart?
		if onde then
			tela.dano(onde, b)
		end
	end
end)

UserInputService.InputBegan:Connect(function(entrada: InputObject, usado: boolean)
	if usado then
		return
	end
	if entrada.KeyCode == Enum.KeyCode.T then
		toca()
	elseif entrada.KeyCode == Enum.KeyCode.Y then
		para()
	end
end)

-- números do rodapé (4 vezes por segundo) e qualidade automática
local soma, quadros = 0, 0
RunService.Heartbeat:Connect(function(dt: number)
	Qualidade.mede(dt)
	soma += dt
	quadros += 1
	if soma >= 0.25 then
		local n = Tocador.conta()
		tela.numeros(string.format("%d FPS · %s · efeitos %d · peças %d · emissores %d · raios %d · luzes %d%s", math.round(quadros / soma), Qualidade.modo(), n.Efeitos, n.Pecas or 0, n.Emissores or 0, n.Feixes or 0, n.Luzes or 0, if Malhas.pronto() then "" else " · preparando malhas"))
		soma, quadros = 0, 0
	end
end)

-- as malhas são criadas uma vez, em segundo plano; só depois as auras de quem já estava no servidor são ligadas
task.spawn(function()
	Malhas.prepara()
	for _, p in Players:GetPlayers() do
		acompanha(p)
	end
	Players.PlayerAdded:Connect(acompanha)
end)
